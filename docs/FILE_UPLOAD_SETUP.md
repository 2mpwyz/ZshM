# Production File Upload System

This document describes the production-ready file upload system implementation integrated with Backblaze B2 and Supabase.

## Overview

The system has been redesigned to:
- ✅ Replace local storage with production-grade B2 storage
- ✅ Record all file metadata in Supabase database
- ✅ Properly track attachments to tasks and complaints
- ✅ Enable file download and management
- ✅ Support multiple file types with appropriate icons
- ✅ Provide real-time upload progress feedback

## Architecture

### Database Schema

The system uses three main tables for attachment management:

#### 1. `attachments` - Main file registry
```sql
- id (UUID) - Primary key
- user_id (UUID) - Owner of the file
- filename (TEXT) - Full path in B2
- original_name (TEXT) - Original filename from upload
- file_size (INTEGER) - File size in bytes
- mime_type (TEXT) - MIME type
- b2_url (TEXT) - Public B2 URL
- b2_file_id (TEXT) - B2 internal file ID
- file_type (VARCHAR) - 'image', 'video', 'file', 'audio'
- is_public (BOOLEAN) - Public access flag
- created_at, updated_at - Timestamps
```

#### 2. `task_attachments` - Link tasks to attachments
```sql
- id (UUID) - Primary key
- task_id (UUID) - Reference to task
- attachment_id (UUID) - Reference to attachment
- created_at - Timestamp
- UNIQUE(task_id, attachment_id) - Prevent duplicates
```

#### 3. `complaint_attachments` - Link complaints to attachments
```sql
- id (UUID) - Primary key
- complaint_id (UUID) - Reference to complaint
- attachment_id (UUID) - Reference to attachment
- created_at - Timestamp
- UNIQUE(complaint_id, attachment_id) - Prevent duplicates
```

#### 4. `video_uploads` (Optional) - Mux video processing
```sql
- id (UUID) - Primary key
- user_id (UUID) - User who uploaded
- attachment_id (UUID) - Reference to attachment
- filename (TEXT) - Full path in B2
- b2_url (TEXT) - B2 URL
- asset_id (TEXT) - Mux asset ID
- playback_id (TEXT) - Mux playback ID
- status (VARCHAR) - pending, processing, ready, failed
```

## Setup Instructions

### 1. Run Database Migrations

Execute the SQL schema from `docs/SCHEMA.sql` in your Supabase SQL editor:

```bash
# Log into Supabase
# Go to SQL Editor
# Create new query
# Paste contents of docs/SCHEMA.sql
# Run the query
```

This will create:
- `attachments` table
- `task_attachments` table
- `complaint_attachments` table
- `video_uploads` table (if using Mux)
- Helper functions `get_task_attachments_with_details()` and `get_complaint_attachments_with_details()`
- Row Level Security policies

### 2. Configure Environment Variables

Add to your `.env.local`:

```env
# B2 Configuration
VITE_B2_PUBLIC_URL=https://your-b2-domain.com
VITE_SUPABASE_URL=https://your-project.supabase.co
VITE_SUPABASE_ANON_KEY=your-anon-key
```

### 3. Set Up Supabase Edge Functions

The system requires two Edge Functions:

#### `upload-to-b2` - Handles B2 file uploads
```typescript
// supabase/functions/upload-to-b2/index.ts
// Uploads file to B2 and returns public URL
// Receives: FormData with file, filename, contentType
// Returns: { publicUrl, fileId }
```

#### `delete-from-b2` - Handles B2 file deletion
```typescript
// supabase/functions/delete-from-b2/index.ts
// Deletes file from B2
// Receives: { filename, fileId }
// Returns: { success }
```

See `docs/EDGE_FUNCTIONS.md` for full implementation details.

## API Usage

### Client-Side Upload Hook

```typescript
import { useFileUpload } from '@/hooks/useFileUpload';

function MyComponent() {
  const {
    uploadFile,
    uploadMultipleFiles,
    linkToTask,
    getTaskAttachments,
    isUploading,
    progress,
    error
  } = useFileUpload();

  // Upload single file
  const result = await uploadFile(file, 'tasks');
  // Returns: { attachmentId, publicUrl, filename, ... }

  // Upload multiple files
  const results = await uploadMultipleFiles(files, 'complaints');

  // Link to task
  await linkToTask(attachmentId, taskId);

  // Get task attachments
  const attachments = await getTaskAttachments(taskId);
}
```

### B2 Upload Library

```typescript
import { uploadToB2, uploadFileWithMetadata, deleteAttachment } from '@/lib/b2Upload';

// Upload file to B2 only
const result = await uploadToB2(file, 'tasks');

// Upload file and store metadata
const result = await uploadFileWithMetadata(file, 'tasks', userId);

// Delete attachment and file
const result = await deleteAttachment(attachmentId);
```

## File Type Support

The system automatically detects and categorizes files:

### Images
- jpg, jpeg, png, gif, webp, svg, bmp

### Videos
- mp4, avi, mov, mkv, webm

### Audio
- mp3, wav, aac, flac, m4a

### Documents
- pdf, doc, docx, txt, xls, xlsx, ppt, pptx

### Archives
- zip, rar, 7z, tar, gz

## UI Components

### FileUploadZone
Drop zone for file uploads with real-time progress:

```typescript
<FileUploadZone
  attachments={attachments}
  onAddAttachments={handleAddFiles}
  onRemoveAttachment={handleRemoveFile}
  maxFiles={10}
  maxSizeMB={50}
  folderPath="tasks" // B2 folder path
/>
```

### AttachmentList
Display attachments with download buttons:

```typescript
<AttachmentList
  attachments={attachments}
  compact={true} // Compact mode for task cards
/>
```

## Task Attachment Workflow

### Creating a Task with Attachments

1. User uploads files in FileUploadZone
2. Files are uploaded to B2 via Edge Function
3. Metadata is stored in `attachments` table
4. User creates task
5. `handleCreateTask()` creates task record
6. `linkToTask()` creates records in `task_attachments` table

```typescript
// In TasksPage.tsx
const { data: createdTask } = await supabase
  .from("tasks")
  .insert([taskData])
  .select()
  .single();

// Link attachments
for (const attachment of fileAttachments) {
  await linkToTask(attachment.attachmentId, createdTask.id);
}
```

### Retrieving Task Attachments

```typescript
// Fetch from database
const attachments = await getTaskAttachments(taskId);

// Display in component
<AttachmentList attachments={attachments} />
```

## Security Considerations

1. **Row Level Security (RLS)**
   - Users can only view their own attachments by default
   - Task/complaint access control should be implemented

2. **File Validation**
   - File size limits enforced (default 50MB)
   - MIME type validation in FileUploadZone
   - Invalid URLs rejected in upload functions

3. **B2 Security**
   - API credentials stored in server-side Edge Functions
   - No direct B2 API access from client
   - All uploads proxied through Supabase

4. **Database**
   - Foreign key constraints prevent orphaned files
   - CASCADE delete removes associated records
   - Unique constraints prevent duplicate links

## Best Practices

### Do:
- ✅ Always use `uploadFileWithMetadata()` to maintain database sync
- ✅ Call `linkToTask()` immediately after upload
- ✅ Check `isUploading` status before allowing actions
- ✅ Validate file types before display
- ✅ Handle errors gracefully with toast notifications
- ✅ Clean up orphaned attachments periodically

### Don't:
- ❌ Don't store files directly in task/complaint JSON
- ❌ Don't use local storage for persistent data
- ❌ Don't assume uploads succeeded without checking errors
- ❌ Don't allow unlimited file size/quantity
- ❌ Don't delete attachments without cleaning B2

## Troubleshooting

### Files Not Uploading
1. Check B2 configuration in environment variables
2. Verify Supabase Edge Functions are deployed
3. Check browser console for error messages
4. Verify user is authenticated

### Files Not Showing in List
1. Check if `task_attachments` records were created
2. Run `get_task_attachments_with_details()` query manually
3. Verify attachment records exist in `attachments` table
4. Check RLS policies allow access

### Download Links Broken
1. Verify B2 URL is correct
2. Check file still exists in B2
3. Verify public access is enabled in B2

### Performance Issues
1. Limit number of concurrent uploads
2. Cache attachment lists in component state
3. Paginate attachment display for large tasks
4. Use compression for large files

## Migration from Old System

If migrating from old file storage:

```sql
-- Step 1: Create attachment records from old data
INSERT INTO public.attachments (user_id, filename, original_name, file_size, mime_type, b2_url, file_type)
SELECT 
  created_by,
  'migrated/' || old_id,
  name,
  size,
  type,
  url,
  CASE 
    WHEN type LIKE 'image%' THEN 'image'
    WHEN type LIKE 'video%' THEN 'video'
    WHEN type LIKE 'audio%' THEN 'audio'
    ELSE 'file'
  END
FROM old_attachments;

-- Step 2: Link to tasks
INSERT INTO public.task_attachments (task_id, attachment_id)
SELECT t.id, a.id
FROM public.tasks t
JOIN public.attachments a ON a.original_name = ANY(t.attachments_json->>'names')
WHERE t.attachments_json IS NOT NULL;
```

## Testing

### Manual Testing Checklist
- [ ] Upload single file
- [ ] Upload multiple files
- [ ] Create task with attachments
- [ ] View attachments in task card
- [ ] Download attachment
- [ ] Remove attachment from task
- [ ] Verify database records created
- [ ] Test each file type

### Unit Tests
```typescript
// Example test
describe('useFileUpload', () => {
  it('should upload file and create metadata', async () => {
    const { result } = renderHook(() => useFileUpload());
    const file = new File(['test'], 'test.txt', { type: 'text/plain' });
    
    const uploaded = await result.current.uploadFile(file, 'tasks');
    
    expect(uploaded).toBeDefined();
    expect(uploaded?.attachmentId).toBeDefined();
    expect(uploaded?.publicUrl).toBeTruthy();
  });
});
```

## Future Enhancements

- [ ] Implement drag-and-drop image preview
- [ ] Add compression for large images
- [ ] Implement video thumbnail generation
- [ ] Add full-text search for attachments
- [ ] Implement batch operations
- [ ] Add version history for documents
- [ ] Implement attachment sharing/permissions
- [ ] Add virus scanning for uploads

## Support

For issues or questions:
1. Check error messages in browser console
2. Review Supabase logs for Edge Function errors
3. Verify database records were created
4. Test B2 connectivity separately

## References

- [Supabase Documentation](https://supabase.com/docs)
- [Backblaze B2 API](https://www.backblaze.com/b2/docs/)
- [Edge Functions Guide](https://supabase.com/docs/guides/functions)
- [Database Schema](./SCHEMA.sql)
