# Supabase Edge Functions for File Upload

This document provides the implementation details for the two required Edge Functions.

## Prerequisites

- Supabase project with Edge Functions enabled
- B2 Account with API credentials
- Backblaze B2 bucket created and configured

## Environment Variables

Set these in your Supabase Edge Functions secrets:

```bash
# B2 Credentials
B2_ACCOUNT_ID=your-b2-account-id
B2_APPLICATION_KEY=your-b2-app-key
B2_BUCKET_ID=your-b2-bucket-id
B2_PUBLIC_BUCKET_URL=https://your-b2-public-url.com

# Optional
B2_BUCKET_NAME=your-bucket-name
```

## Function 1: upload-to-b2

**Purpose**: Upload files to Backblaze B2 and return public URLs

**Endpoint**: `supabase.functions.invoke('upload-to-b2')`

**Request**: FormData with multipart/form-data
```
file: File
filename: string (full path like "tasks/123456-filename.ext")
contentType: string (MIME type)
```

**Response**: JSON
```json
{
  "publicUrl": "https://bucket.b2.example.com/tasks/123456-filename.ext",
  "fileId": "b2-file-id-123",
  "filename": "tasks/123456-filename.ext"
}
```

### Implementation

```typescript
// supabase/functions/upload-to-b2/index.ts

import { serve } from "https://deno.land/std@0.168.0/http/server.ts"

interface B2AuthResponse {
  authorizationToken: string
  apiUrl: string
}

interface B2GetUploadUrlResponse {
  uploadUrl: string
  authorizationToken: string
}

interface B2UploadResponse {
  fileId: string
  fileName: string
  action: string
}

// Get B2 authorization token
async function getB2AuthToken(): Promise<B2AuthResponse> {
  const accountId = Deno.env.get("B2_ACCOUNT_ID")
  const applicationKey = Deno.env.get("B2_APPLICATION_KEY")
  
  if (!accountId || !applicationKey) {
    throw new Error("Missing B2 credentials")
  }

  const credentials = btoa(`${accountId}:${applicationKey}`)
  
  const response = await fetch("https://api.backblazeb2.com/b2api/v3/auth/b2_authorize_account", {
    method: "POST",
    headers: {
      "Authorization": `Basic ${credentials}`,
    },
  })

  if (!response.ok) {
    throw new Error(`B2 auth failed: ${response.statusText}`)
  }

  return response.json()
}

// Get upload URL from B2
async function getB2UploadUrl(
  authToken: string,
  apiUrl: string,
  bucketId: string
): Promise<B2GetUploadUrlResponse> {
  const response = await fetch(`${apiUrl}/b2api/v3/b2_get_upload_url`, {
    method: "POST",
    headers: {
      "Authorization": authToken,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ bucketId }),
  })

  if (!response.ok) {
    throw new Error(`Failed to get upload URL: ${response.statusText}`)
  }

  return response.json()
}

// Upload file to B2
async function uploadFileToB2(
  uploadUrl: string,
  authToken: string,
  filename: string,
  contentType: string,
  fileData: Uint8Array
): Promise<B2UploadResponse> {
  // Calculate SHA1 hash
  const hashBuffer = await crypto.subtle.digest("SHA-1", fileData)
  const hashArray = Array.from(new Uint8Array(hashBuffer))
  const hashHex = hashArray.map(b => b.toString(16).padStart(2, "0")).join("")

  const response = await fetch(uploadUrl, {
    method: "POST",
    headers: {
      "Authorization": authToken,
      "X-Bz-File-Name": filename,
      "Content-Type": contentType,
      "X-Bz-Content-Sha1": hashHex,
    },
    body: fileData,
  })

  if (!response.ok) {
    throw new Error(`B2 upload failed: ${response.statusText}`)
  }

  return response.json()
}

serve(async (req) => {
  try {
    // Only allow POST
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: { "Content-Type": "application/json" },
      })
    }

    // Parse FormData
    const formData = await req.formData()
    const file = formData.get("file") as File
    const filename = formData.get("filename") as string
    const contentType = formData.get("contentType") as string

    if (!file || !filename || !contentType) {
      return new Response(JSON.stringify({ error: "Missing required fields" }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      })
    }

    // Get B2 auth token
    const authData = await getB2AuthToken()

    // Get upload URL
    const bucketId = Deno.env.get("B2_BUCKET_ID")
    if (!bucketId) {
      throw new Error("Missing B2_BUCKET_ID")
    }

    const uploadData = await getB2UploadUrl(
      authData.authorizationToken,
      authData.apiUrl,
      bucketId
    )

    // Read file data
    const fileData = await file.arrayBuffer()

    // Upload to B2
    const uploadResult = await uploadFileToB2(
      uploadData.uploadUrl,
      uploadData.authorizationToken,
      filename,
      contentType,
      new Uint8Array(fileData)
    )

    // Get public URL
    const publicUrl = `${Deno.env.get("B2_PUBLIC_BUCKET_URL")}/${filename}`

    return new Response(
      JSON.stringify({
        publicUrl,
        fileId: uploadResult.fileId,
        filename,
      }),
      {
        headers: { "Content-Type": "application/json" },
        status: 200,
      }
    )
  } catch (error) {
    console.error("Upload error:", error)
    return new Response(
      JSON.stringify({ error: error.message }),
      {
        status: 500,
        headers: { "Content-Type": "application/json" },
      }
    )
  }
})
```

## Function 2: delete-from-b2

**Purpose**: Delete files from Backblaze B2

**Endpoint**: `supabase.functions.invoke('delete-from-b2')`

**Request**: JSON
```json
{
  "filename": "tasks/123456-filename.ext",
  "fileId": "b2-file-id-123"
}
```

**Response**: JSON
```json
{
  "success": true,
  "action": "delete",
  "fileName": "tasks/123456-filename.ext"
}
```

### Implementation

```typescript
// supabase/functions/delete-from-b2/index.ts

import { serve } from "https://deno.land/std@0.168.0/http/server.ts"

interface B2AuthResponse {
  authorizationToken: string
  apiUrl: string
}

interface DeleteRequest {
  filename: string
  fileId: string
}

// Get B2 authorization token
async function getB2AuthToken(): Promise<B2AuthResponse> {
  const accountId = Deno.env.get("B2_ACCOUNT_ID")
  const applicationKey = Deno.env.get("B2_APPLICATION_KEY")
  
  if (!accountId || !applicationKey) {
    throw new Error("Missing B2 credentials")
  }

  const credentials = btoa(`${accountId}:${applicationKey}`)
  
  const response = await fetch("https://api.backblazeb2.com/b2api/v3/auth/b2_authorize_account", {
    method: "POST",
    headers: {
      "Authorization": `Basic ${credentials}`,
    },
  })

  if (!response.ok) {
    throw new Error(`B2 auth failed: ${response.statusText}`)
  }

  return response.json()
}

// Delete file from B2
async function deleteFileFromB2(
  authToken: string,
  apiUrl: string,
  bucketId: string,
  fileId: string,
  filename: string
): Promise<any> {
  const response = await fetch(`${apiUrl}/b2api/v3/b2_delete_file_version`, {
    method: "POST",
    headers: {
      "Authorization": authToken,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      fileId,
      fileName: filename,
    }),
  })

  if (!response.ok) {
    // File might already be deleted
    if (response.status === 400) {
      console.warn(`File already deleted or not found: ${filename}`)
      return { success: true, action: "delete", fileName: filename }
    }
    throw new Error(`Failed to delete file: ${response.statusText}`)
  }

  return response.json()
}

serve(async (req) => {
  try {
    // Only allow POST
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: { "Content-Type": "application/json" },
      })
    }

    // Parse request body
    const body: DeleteRequest = await req.json()
    const { filename, fileId } = body

    if (!filename || !fileId) {
      return new Response(JSON.stringify({ error: "Missing required fields" }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      })
    }

    // Get B2 auth token
    const authData = await getB2AuthToken()

    // Delete from B2
    const bucketId = Deno.env.get("B2_BUCKET_ID")
    if (!bucketId) {
      throw new Error("Missing B2_BUCKET_ID")
    }

    const result = await deleteFileFromB2(
      authData.authorizationToken,
      authData.apiUrl,
      bucketId,
      fileId,
      filename
    )

    return new Response(JSON.stringify(result), {
      headers: { "Content-Type": "application/json" },
      status: 200,
    })
  } catch (error) {
    console.error("Delete error:", error)
    return new Response(
      JSON.stringify({ error: error.message }),
      {
        status: 500,
        headers: { "Content-Type": "application/json" },
      }
    )
  }
})
```

## Deployment

### Deploy Functions

```bash
# Install Supabase CLI
npm install -g supabase

# Login
supabase login

# Link to project
supabase link --project-ref your-project-ref

# Deploy functions
supabase functions deploy upload-to-b2
supabase functions deploy delete-from-b2

# Set secrets
supabase secrets set \
  B2_ACCOUNT_ID=your-account-id \
  B2_APPLICATION_KEY=your-app-key \
  B2_BUCKET_ID=your-bucket-id \
  B2_PUBLIC_BUCKET_URL=https://your-bucket.b2.example.com
```

### Verify Deployment

```bash
# List deployed functions
supabase functions list

# Check function logs
supabase functions logs upload-to-b2
supabase functions logs delete-from-b2
```

## Testing

### Test upload-to-b2

```bash
# Create test file
echo "test content" > test.txt

# Upload with curl
curl -X POST \
  -F "file=@test.txt" \
  -F "filename=test/test.txt" \
  -F "contentType=text/plain" \
  https://your-project.supabase.co/functions/v1/upload-to-b2 \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

### Test delete-from-b2

```bash
curl -X POST \
  -H "Content-Type: application/json" \
  -d '{"filename":"test/test.txt","fileId":"b2-file-id"}' \
  https://your-project.supabase.co/functions/v1/delete-from-b2 \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

## Error Handling

### Common Errors

| Error | Cause | Solution |
|-------|-------|----------|
| "Missing B2 credentials" | Env vars not set | Set B2_ACCOUNT_ID and B2_APPLICATION_KEY in secrets |
| "B2 auth failed" | Invalid credentials | Verify B2 account ID and application key |
| "Bucket not found" | Wrong bucket ID | Check B2_BUCKET_ID in secrets |
| "File already deleted" | File doesn't exist | Handle gracefully - file is already gone |
| "Timeout" | Large file | Increase timeout or chunk upload |

## Best Practices

1. **Error Handling**: Always handle B2 API errors gracefully
2. **Logging**: Log all uploads/deletions for audit trail
3. **Validation**: Validate filename format before upload
4. **Security**: Never expose B2 credentials to client
5. **Retry**: Implement retry logic for transient failures
6. **Cleanup**: Periodically clean up orphaned files
7. **Monitoring**: Monitor function execution times and errors

## Performance Optimization

### Large Files
```typescript
// Implement chunked upload for files > 100MB
const chunkSize = 5 * 1024 * 1024; // 5MB chunks
for (let i = 0; i < fileData.length; i += chunkSize) {
  const chunk = fileData.slice(i, i + chunkSize);
  // Upload chunk
}
```

### Concurrent Uploads
- Limit concurrent uploads to 5-10 to avoid timeouts
- Use Promise.all() with concurrency control

### Caching
- Cache B2 auth tokens (valid for 24 hours)
- Cache upload URLs temporarily

## References

- [Backblaze B2 API](https://www.backblaze.com/b2/docs/b2_authorize_account.html)
- [Supabase Edge Functions](https://supabase.com/docs/guides/functions)
- [Deno Runtime](https://deno.land/manual)
