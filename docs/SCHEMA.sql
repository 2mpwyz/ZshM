-- ============================================================================
-- FILE ATTACHMENTS SYSTEM
-- Production-ready schema for managing task and complaint attachments
-- ============================================================================

-- Main attachments table - stores all file metadata
-- This is the single source of truth for all attachments
CREATE TABLE IF NOT EXISTS public.attachments (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  filename TEXT NOT NULL,
  original_name TEXT NOT NULL,
  file_size INTEGER NOT NULL,
  mime_type TEXT NOT NULL,
  b2_url TEXT NOT NULL,
  b2_file_id TEXT,

  -- Metadata
  file_type VARCHAR(20) NOT NULL DEFAULT 'file', -- 'image', 'video', 'file', 'audio'
  is_public BOOLEAN DEFAULT FALSE,

  -- Timestamps
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

  -- Constraints
  CONSTRAINT attachments_pkey PRIMARY KEY (id),
  CONSTRAINT attachments_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE,
  CONSTRAINT attachments_file_size_check CHECK (file_size > 0),
  CONSTRAINT attachments_file_type_check CHECK (file_type IN ('image', 'video', 'file', 'audio'))
);

-- Enable Row Level Security
ALTER TABLE public.attachments ENABLE ROW LEVEL SECURITY;

-- Index for faster user lookups
CREATE INDEX IF NOT EXISTS idx_attachments_user_id ON public.attachments(user_id);
CREATE INDEX IF NOT EXISTS idx_attachments_created_at ON public.attachments(created_at DESC);

-- ============================================================================
-- TASK ATTACHMENTS - Join table linking tasks to attachments
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.task_attachments (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  task_id UUID NOT NULL,
  attachment_id UUID NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

  CONSTRAINT task_attachments_pkey PRIMARY KEY (id),
  CONSTRAINT task_attachments_task_id_fkey FOREIGN KEY (task_id) REFERENCES public.tasks (id) ON DELETE CASCADE,
  CONSTRAINT task_attachments_attachment_id_fkey FOREIGN KEY (attachment_id) REFERENCES public.attachments (id) ON DELETE CASCADE,
  CONSTRAINT task_attachments_unique UNIQUE (task_id, attachment_id)
);

-- Enable Row Level Security
ALTER TABLE public.task_attachments ENABLE ROW LEVEL SECURITY;

-- Indexes
CREATE INDEX IF NOT EXISTS idx_task_attachments_task_id ON public.task_attachments(task_id);
CREATE INDEX IF NOT EXISTS idx_task_attachments_attachment_id ON public.task_attachments(attachment_id);

-- ============================================================================
-- COMPLAINT ATTACHMENTS - Join table linking complaints to attachments
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.complaint_attachments (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  complaint_id UUID NOT NULL,
  attachment_id UUID NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

  CONSTRAINT complaint_attachments_pkey PRIMARY KEY (id),
  CONSTRAINT complaint_attachments_complaint_id_fkey FOREIGN KEY (complaint_id) REFERENCES public.complaints (id) ON DELETE CASCADE,
  CONSTRAINT complaint_attachments_attachment_id_fkey FOREIGN KEY (attachment_id) REFERENCES public.attachments (id) ON DELETE CASCADE,
  CONSTRAINT complaint_attachments_unique UNIQUE (complaint_id, attachment_id)
);

-- Enable Row Level Security
ALTER TABLE public.complaint_attachments ENABLE ROW LEVEL SECURITY;

-- Indexes
CREATE INDEX IF NOT EXISTS idx_complaint_attachments_complaint_id ON public.complaint_attachments(complaint_id);
CREATE INDEX IF NOT EXISTS idx_complaint_attachments_attachment_id ON public.complaint_attachments(attachment_id);

-- ============================================================================
-- VIDEO UPLOADS TABLE (if using Mux for video processing)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.video_uploads (
  id UUID NOT NULL DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  attachment_id UUID,
  filename TEXT NOT NULL,
  b2_url TEXT NOT NULL,
  asset_id TEXT,
  playback_id TEXT,
  status VARCHAR(20) NOT NULL DEFAULT 'pending', -- pending, processing, ready, failed
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

  CONSTRAINT video_uploads_pkey PRIMARY KEY (id),
  CONSTRAINT video_uploads_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users (id) ON DELETE CASCADE,
  CONSTRAINT video_uploads_attachment_id_fkey FOREIGN KEY (attachment_id) REFERENCES public.attachments (id) ON DELETE SET NULL
);

-- Enable Row Level Security
ALTER TABLE public.video_uploads ENABLE ROW LEVEL SECURITY;

-- Indexes
CREATE INDEX IF NOT EXISTS idx_video_uploads_user_id ON public.video_uploads(user_id);
CREATE INDEX IF NOT EXISTS idx_video_uploads_asset_id ON public.video_uploads(asset_id);
CREATE INDEX IF NOT EXISTS idx_video_uploads_status ON public.video_uploads(status);

-- ============================================================================
-- POLICIES - Row Level Security for attachments
-- ============================================================================

-- Policy 1: Users can view their own attachments or public attachments
CREATE POLICY "Users can view own or public attachments" ON public.attachments
  FOR SELECT
  USING (auth.uid() = user_id OR is_public = TRUE);

-- Policy 2: Users can create attachments for themselves
CREATE POLICY "Users can insert own attachments" ON public.attachments
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Policy 3: Users can update their own attachments
CREATE POLICY "Users can update own attachments" ON public.attachments
  FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Policy 4: Users can delete their own attachments
CREATE POLICY "Users can delete own attachments" ON public.attachments
  FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- POLICIES - Row Level Security for task_attachments
-- ============================================================================

-- Policy: Allow viewing task attachments (permit access - task table should have its own RLS)
CREATE POLICY "Allow viewing task attachments" ON public.task_attachments
  FOR SELECT
  USING (TRUE);

-- Policy: Allow inserting task attachments (task should be owned by user)
CREATE POLICY "Allow inserting task attachments" ON public.task_attachments
  FOR INSERT
  WITH CHECK (TRUE);

-- Policy: Allow deleting task attachments (task should be owned by user)
CREATE POLICY "Allow deleting task attachments" ON public.task_attachments
  FOR DELETE
  USING (TRUE);

-- ============================================================================
-- POLICIES - Row Level Security for complaint_attachments
-- ============================================================================

-- Policy: Allow viewing complaint attachments
CREATE POLICY "Allow viewing complaint attachments" ON public.complaint_attachments
  FOR SELECT
  USING (TRUE);

-- Policy: Allow inserting complaint attachments
CREATE POLICY "Allow inserting complaint attachments" ON public.complaint_attachments
  FOR INSERT
  WITH CHECK (TRUE);

-- Policy: Allow deleting complaint attachments
CREATE POLICY "Allow deleting complaint attachments" ON public.complaint_attachments
  FOR DELETE
  USING (TRUE);

-- ============================================================================
-- POLICIES - Row Level Security for video_uploads
-- ============================================================================

-- Policy: Users can only view their own video uploads
CREATE POLICY "Users can view own video uploads" ON public.video_uploads
  FOR SELECT
  USING (auth.uid() = user_id);

-- Policy: Users can insert their own video uploads
CREATE POLICY "Users can insert own video uploads" ON public.video_uploads
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Policy: Users can update their own video uploads
CREATE POLICY "Users can update own video uploads" ON public.video_uploads
  FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Policy: Users can delete their own video uploads
CREATE POLICY "Users can delete own video uploads" ON public.video_uploads
  FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- HELPER FUNCTION - Get task attachments with details
-- ============================================================================

CREATE OR REPLACE FUNCTION public.get_task_attachments_with_details(task_id UUID)
RETURNS TABLE (
  id UUID,
  filename TEXT,
  original_name TEXT,
  file_size INTEGER,
  mime_type TEXT,
  b2_url TEXT,
  file_type VARCHAR,
  created_at TIMESTAMP WITH TIME ZONE
) AS $$
  SELECT 
    a.id,
    a.filename,
    a.original_name,
    a.file_size,
    a.mime_type,
    a.b2_url,
    a.file_type,
    a.created_at
  FROM public.attachments a
  INNER JOIN public.task_attachments ta ON a.id = ta.attachment_id
  WHERE ta.task_id = $1
  ORDER BY a.created_at DESC;
$$ LANGUAGE SQL;

-- ============================================================================
-- HELPER FUNCTION - Get complaint attachments with details
-- ============================================================================

CREATE OR REPLACE FUNCTION public.get_complaint_attachments_with_details(complaint_id UUID)
RETURNS TABLE (
  id UUID,
  filename TEXT,
  original_name TEXT,
  file_size INTEGER,
  mime_type TEXT,
  b2_url TEXT,
  file_type VARCHAR,
  created_at TIMESTAMP WITH TIME ZONE
) AS $$
  SELECT 
    a.id,
    a.filename,
    a.original_name,
    a.file_size,
    a.mime_type,
    a.b2_url,
    a.file_type,
    a.created_at
  FROM public.attachments a
  INNER JOIN public.complaint_attachments ca ON a.id = ca.attachment_id
  WHERE ca.complaint_id = $1
  ORDER BY a.created_at DESC;
$$ LANGUAGE SQL;

-- ============================================================================
-- MIGRATION NOTES
-- ============================================================================
-- 
-- If migrating from old schema:
-- 1. The old "attachments" field in tasks/complaints was just a JSON array
-- 2. This new schema creates proper relations and audit trails
-- 3. To migrate existing data, use:
--
--    INSERT INTO public.attachments (user_id, filename, original_name, file_size, mime_type, b2_url, file_type)
--    SELECT created_by, ..., ... FROM tasks WHERE attachments IS NOT NULL
--
-- 4. Then link them via task_attachments join table
--
