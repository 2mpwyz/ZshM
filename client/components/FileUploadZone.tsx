import React, { useState } from "react";
import { Upload, X, File, Image, Video, FileText } from "lucide-react";
import { Button } from "./ui/button";
import { Badge } from "./ui/badge";

export interface FileAttachment {
  id: string;
  name: string;
  type: "image" | "video" | "file" | "voice";
  size: number;
  url?: string; // For existing attachments from database
}

interface FileUploadZoneProps {
  attachments: FileAttachment[];
  onAddAttachments: (files: FileAttachment[]) => void;
  onRemoveAttachment: (id: string) => void;
  maxFiles?: number;
  maxSizeMB?: number;
}

const FileUploadZone: React.FC<FileUploadZoneProps> = ({
  attachments,
  onAddAttachments,
  onRemoveAttachment,
  maxFiles = 10,
  maxSizeMB = 50,
}) => {
  const [isDragging, setIsDragging] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const getFileIcon = (type: "image" | "video" | "file" | "voice") => {
    switch (type) {
      case "image":
        return <Image className="h-4 w-4" />;
      case "video":
        return <Video className="h-4 w-4" />;
      case "voice":
        return <FileText className="h-4 w-4" />;
      default:
        return <File className="h-4 w-4" />;
    }
  };

  const formatFileSize = (bytes: number) => {
    if (bytes === 0) return "0 B";
    const k = 1024;
    const sizes = ["B", "KB", "MB"];
    const i = Math.floor(Math.log(bytes) / Math.log(k));
    return Math.round((bytes / Math.pow(k, i)) * 100) / 100 + " " + sizes[i];
  };

  const handleFiles = (files: FileList) => {
    setError(null);

    if (attachments.length + files.length > maxFiles) {
      setError(`Maximum ${maxFiles} files allowed`);
      return;
    }

    const newAttachments: FileAttachment[] = [];

    Array.from(files).forEach((file) => {
      // Check file size
      if (file.size > maxSizeMB * 1024 * 1024) {
        setError(
          `File "${file.name}" exceeds ${maxSizeMB}MB limit. Skipped.`
        );
        return;
      }

      let type: "image" | "video" | "file" | "voice" = "file";
      if (file.type.startsWith("image")) {
        type = "image";
      } else if (file.type.startsWith("video")) {
        type = "video";
      } else if (file.type.includes("audio")) {
        type = "voice";
      }

      newAttachments.push({
        id: `attach-${Date.now()}-${Math.random()}`,
        name: file.name,
        type,
        size: file.size,
      });
    });

    if (newAttachments.length > 0) {
      onAddAttachments(newAttachments);
    }
  };

  const handleDragOver = (e: React.DragEvent) => {
    e.preventDefault();
    e.stopPropagation();
    setIsDragging(true);
  };

  const handleDragLeave = (e: React.DragEvent) => {
    e.preventDefault();
    e.stopPropagation();
    setIsDragging(false);
  };

  const handleDrop = (e: React.DragEvent) => {
    e.preventDefault();
    e.stopPropagation();
    setIsDragging(false);

    if (e.dataTransfer.files) {
      handleFiles(e.dataTransfer.files);
    }
  };

  const handleFileInput = (e: React.ChangeEvent<HTMLInputElement>) => {
    if (e.target.files) {
      handleFiles(e.target.files);
    }
    // Reset input
    e.target.value = "";
  };

  return (
    <div className="space-y-4">
      {/* Upload Zone */}
      <div
        onDragOver={handleDragOver}
        onDragLeave={handleDragLeave}
        onDrop={handleDrop}
        className={`border-2 border-dashed rounded-lg p-6 transition-all ${
          isDragging
            ? "border-blue-500 bg-blue-50"
            : "border-gray-300 bg-gray-50 hover:border-gray-400"
        }`}
      >
        <input
          type="file"
          id="file-upload"
          multiple
          onChange={handleFileInput}
          className="hidden"
          accept="image/*,video/*,.pdf,.doc,.docx"
        />
        <label htmlFor="file-upload" className="flex flex-col items-center cursor-pointer">
          <Upload className="h-8 w-8 text-gray-400 mb-2" />
          <p className="text-sm font-medium text-gray-700">
            Drag files here or click to upload
          </p>
          <p className="text-xs text-gray-500 mt-1">
            Images, videos, and documents up to {maxSizeMB}MB
          </p>
        </label>
      </div>

      {/* Error Message */}
      {error && (
        <div className="p-3 bg-red-50 border border-red-200 rounded text-red-700 text-sm">
          {error}
        </div>
      )}

      {/* Attachments List */}
      {attachments.length > 0 && (
        <div className="space-y-2">
          <p className="text-sm font-medium text-gray-700">
            Attached Files ({attachments.length}/{maxFiles})
          </p>
          <div className="space-y-2">
            {attachments.map((attachment) => (
              <div
                key={attachment.id}
                className="flex items-center justify-between p-3 bg-white border rounded-lg hover:bg-gray-50"
              >
                <div className="flex items-center gap-3 flex-1 min-w-0">
                  <div className="text-gray-400">
                    {getFileIcon(attachment.type)}
                  </div>
                  <div className="flex-1 min-w-0">
                    <p className="text-sm text-gray-700 truncate">
                      {attachment.name}
                    </p>
                    <p className="text-xs text-gray-500">
                      {formatFileSize(attachment.size)}
                    </p>
                  </div>
                  <Badge variant="outline" className="capitalize text-xs flex-shrink-0">
                    {attachment.type}
                  </Badge>
                </div>
                <Button
                  type="button"
                  variant="ghost"
                  size="sm"
                  onClick={() => onRemoveAttachment(attachment.id)}
                  className="ml-2 text-gray-400 hover:text-gray-600"
                >
                  <X className="h-4 w-4" />
                </Button>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
};

export default FileUploadZone;
