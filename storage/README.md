# Storage Setup & Policies (`storage/`)

This folder contains the Supabase Storage bucket configuration and Row Level Security (RLS) policies for Career Ace AI (EduAI).

## Buckets

| Bucket | Visibility | Max File Size | Allowed MIME Types | Path Convention |
| --- | --- | --- | --- | --- |
| `avatars` | Private (`public = false`) | 5 MB | `image/png`, `image/jpeg`, `image/webp`, `image/gif` | `{user_id}/avatar-{timestamp}.{ext}` |

## Setup Instructions

1. Open your Supabase project's **SQL Editor**.
2. Run `01_avatars_bucket_and_policies.sql` after running the database setup in `../database/`.
3. The profile page (`src/routes/_authenticated/profile.tsx`) uploads images to `avatars/{user_id}/avatar-{timestamp}.{ext}` and reads them via short-lived signed URLs (`createSignedUrl(path, 3600)`).

## Security Model

- The `avatars` bucket is **private**, so files are not publicly enumerable.
- All four `storage.objects` policies (`SELECT`, `INSERT`, `UPDATE`, `DELETE`) restrict access to authenticated users whose `auth.uid()::text` matches the first folder segment of the object path.
