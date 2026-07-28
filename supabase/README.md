# Supabase setup

1. Create a Supabase project.
2. Run `migrations/202607280001_initial_schema.sql` with the Supabase CLI or SQL editor.
3. Enable Google under Authentication > Providers.
4. Add the web and mobile redirect URLs.
5. Copy the project URL and publishable key into `web/.env.local`.

The `receipt-images` bucket is private. Never put a service-role or secret key in
the web browser or mobile app.
