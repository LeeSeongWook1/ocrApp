-- ReceiptFlow initial company-ready schema.
-- Run through Supabase CLI migrations or paste into the SQL editor once.

create extension if not exists pgcrypto;

create type public.member_role as enum ('owner', 'admin', 'member', 'viewer');
create type public.receipt_status as enum ('draft', 'review', 'confirmed', 'rejected');
create type public.image_kind as enum ('original', 'thumbnail');

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 120),
  slug text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,62}$'),
  allowed_email_domain text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  avatar_url text,
  email text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.organization_members (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role public.member_role not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

create table public.receipts (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  created_by uuid not null references public.profiles(id),
  merchant_name text not null default '',
  business_number varchar(12),
  address text,
  phone text,
  paid_at timestamptz not null,
  approval_number text,
  card_number_masked text,
  payment_method text,
  subtotal numeric(14, 2) not null default 0,
  tax numeric(14, 2) not null default 0,
  total numeric(14, 2) not null default 0 check (total >= 0),
  category text,
  department text,
  project_name text,
  memo text,
  status public.receipt_status not null default 'review',
  raw_ocr_text text,
  ocr_confidence real check (ocr_confidence between 0 and 1),
  latitude double precision,
  longitude double precision,
  client_id uuid not null,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (organization_id, client_id)
);

create table public.receipt_items (
  id uuid primary key default gen_random_uuid(),
  receipt_id uuid not null references public.receipts(id) on delete cascade,
  sort_order integer not null default 0,
  name text not null,
  quantity numeric(12, 3) not null default 1,
  unit_price numeric(14, 2) not null default 0,
  amount numeric(14, 2) not null default 0,
  created_at timestamptz not null default now()
);

create table public.receipt_images (
  id uuid primary key default gen_random_uuid(),
  receipt_id uuid not null references public.receipts(id) on delete cascade,
  kind public.image_kind not null,
  storage_path text not null unique,
  mime_type text not null,
  byte_size bigint not null check (byte_size >= 0),
  width integer,
  height integer,
  sha256 varchar(64),
  created_at timestamptz not null default now()
);

create table public.audit_logs (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  actor_id uuid references public.profiles(id),
  entity_type text not null,
  entity_id uuid not null,
  action text not null,
  before_data jsonb,
  after_data jsonb,
  created_at timestamptz not null default now()
);

create index receipts_org_paid_at_idx
  on public.receipts (organization_id, paid_at desc)
  where deleted_at is null;
create index receipts_org_status_idx
  on public.receipts (organization_id, status)
  where deleted_at is null;
create index receipts_created_by_idx on public.receipts (created_by);
create index receipt_items_receipt_idx on public.receipt_items (receipt_id, sort_order);
create index receipt_images_receipt_idx on public.receipt_images (receipt_id);
create index audit_logs_org_created_idx on public.audit_logs (organization_id, created_at desc);

create or replace function public.is_org_member(target_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_members membership
    where membership.organization_id = target_organization_id
      and membership.user_id = (select auth.uid())
  );
$$;

create or replace function public.has_org_role(
  target_organization_id uuid,
  allowed_roles public.member_role[]
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_members membership
    where membership.organization_id = target_organization_id
      and membership.user_id = (select auth.uid())
      and membership.role = any(allowed_roles)
  );
$$;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger organizations_set_updated_at
before update on public.organizations
for each row execute function public.set_updated_at();

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

create trigger receipts_set_updated_at
before update on public.receipts
for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name, avatar_url, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', ''),
    new.raw_user_meta_data ->> 'avatar_url',
    new.email
  )
  on conflict (id) do update
    set display_name = excluded.display_name,
        avatar_url = excluded.avatar_url,
        email = excluded.email,
        updated_at = now();
  return new;
end;
$$;

create trigger on_auth_user_created
after insert or update on auth.users
for each row execute function public.handle_new_user();

alter table public.organizations enable row level security;
alter table public.profiles enable row level security;
alter table public.organization_members enable row level security;
alter table public.receipts enable row level security;
alter table public.receipt_items enable row level security;
alter table public.receipt_images enable row level security;
alter table public.audit_logs enable row level security;

create policy "members can read their organizations"
on public.organizations for select
to authenticated
using (public.is_org_member(id));

create policy "authenticated users can create organizations"
on public.organizations for insert
to authenticated
with check (created_by = (select auth.uid()));

create policy "admins can update organizations"
on public.organizations for update
to authenticated
using (public.has_org_role(id, array['owner', 'admin']::public.member_role[]))
with check (public.has_org_role(id, array['owner', 'admin']::public.member_role[]));

create policy "users can read profiles in shared organizations"
on public.profiles for select
to authenticated
using (
  id = (select auth.uid())
  or exists (
    select 1
    from public.organization_members mine
    join public.organization_members theirs
      on theirs.organization_id = mine.organization_id
    where mine.user_id = (select auth.uid())
      and theirs.user_id = profiles.id
  )
);

create policy "users can update own profile"
on public.profiles for update
to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

create policy "members can read memberships"
on public.organization_members for select
to authenticated
using (public.is_org_member(organization_id));

create policy "admins can manage memberships"
on public.organization_members for all
to authenticated
using (public.has_org_role(organization_id, array['owner', 'admin']::public.member_role[]))
with check (public.has_org_role(organization_id, array['owner', 'admin']::public.member_role[]));

create policy "members can read receipts"
on public.receipts for select
to authenticated
using (public.is_org_member(organization_id));

create policy "members can create receipts"
on public.receipts for insert
to authenticated
with check (
  public.has_org_role(organization_id, array['owner', 'admin', 'member']::public.member_role[])
  and created_by = (select auth.uid())
);

create policy "editors can update receipts"
on public.receipts for update
to authenticated
using (
  public.has_org_role(organization_id, array['owner', 'admin']::public.member_role[])
  or (
    public.has_org_role(organization_id, array['member']::public.member_role[])
    and created_by = (select auth.uid())
  )
)
with check (public.is_org_member(organization_id));

create policy "admins can delete receipts"
on public.receipts for delete
to authenticated
using (public.has_org_role(organization_id, array['owner', 'admin']::public.member_role[]));

create policy "members can read receipt items"
on public.receipt_items for select
to authenticated
using (
  exists (
    select 1 from public.receipts receipt
    where receipt.id = receipt_items.receipt_id
      and public.is_org_member(receipt.organization_id)
  )
);

create policy "editors can manage receipt items"
on public.receipt_items for all
to authenticated
using (
  exists (
    select 1 from public.receipts receipt
    where receipt.id = receipt_items.receipt_id
      and (
        public.has_org_role(receipt.organization_id, array['owner', 'admin']::public.member_role[])
        or receipt.created_by = (select auth.uid())
      )
  )
)
with check (
  exists (
    select 1 from public.receipts receipt
    where receipt.id = receipt_items.receipt_id
      and public.is_org_member(receipt.organization_id)
  )
);

create policy "members can read receipt image metadata"
on public.receipt_images for select
to authenticated
using (
  exists (
    select 1 from public.receipts receipt
    where receipt.id = receipt_images.receipt_id
      and public.is_org_member(receipt.organization_id)
  )
);

create policy "editors can manage receipt image metadata"
on public.receipt_images for all
to authenticated
using (
  exists (
    select 1 from public.receipts receipt
    where receipt.id = receipt_images.receipt_id
      and (
        public.has_org_role(receipt.organization_id, array['owner', 'admin']::public.member_role[])
        or receipt.created_by = (select auth.uid())
      )
  )
)
with check (
  exists (
    select 1 from public.receipts receipt
    where receipt.id = receipt_images.receipt_id
      and public.is_org_member(receipt.organization_id)
  )
);

create policy "admins can read audit logs"
on public.audit_logs for select
to authenticated
using (public.has_org_role(organization_id, array['owner', 'admin']::public.member_role[]));

-- Private receipt image bucket. File paths follow:
-- organization-id/receipt-id/original.jpg and organization-id/receipt-id/thumb.jpg
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'receipt-images',
  'receipt-images',
  false,
  15728640,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

create policy "organization members can read receipt images"
on storage.objects for select
to authenticated
using (
  bucket_id = 'receipt-images'
  and public.is_org_member(((storage.foldername(name))[1])::uuid)
);

create policy "organization editors can upload receipt images"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'receipt-images'
  and public.has_org_role(
    ((storage.foldername(name))[1])::uuid,
    array['owner', 'admin', 'member']::public.member_role[]
  )
);

create policy "owners and admins can delete receipt images"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'receipt-images'
  and public.has_org_role(
    ((storage.foldername(name))[1])::uuid,
    array['owner', 'admin']::public.member_role[]
  )
);
