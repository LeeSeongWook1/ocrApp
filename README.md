# ReceiptFlow

Company receipt management system with an offline-first Flutter mobile app,
on-device OCR, a Supabase backend, and a Next.js management web app.

## Repository layout

- `mobile/` Flutter Android app
- `web/` Next.js management app for Vercel
- `supabase/` PostgreSQL schema, RLS, and Storage policies

## Data flow

The mobile app captures and recognizes a receipt locally, saves it to SQLite,
then synchronizes structured data to PostgreSQL and images to the private
`receipt-images` Storage bucket. The web app reads the same organization-scoped
data after Google authentication.

Merchant location is optional. A failed geocoding lookup never blocks saving a
receipt; the user can register, edit, retry, or cancel after reviewing the result.
