create or replace function public.create_organization(organization_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  existing_organization_id uuid;
  new_organization_id uuid;
  organization_slug text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  select membership.organization_id
  into existing_organization_id
  from public.organization_members membership
  where membership.user_id = (select auth.uid())
  order by membership.joined_at
  limit 1;

  if existing_organization_id is not null then
    return existing_organization_id;
  end if;

  organization_slug := 'org-' || replace(gen_random_uuid()::text, '-', '');

  insert into public.organizations (name, slug, created_by)
  values (
    coalesce(nullif(trim(organization_name), ''), '내 영수증'),
    organization_slug,
    (select auth.uid())
  )
  returning id into new_organization_id;

  insert into public.organization_members (organization_id, user_id, role)
  values (new_organization_id, (select auth.uid()), 'owner');

  return new_organization_id;
end;
$$;
