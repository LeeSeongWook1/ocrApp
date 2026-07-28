create or replace function public.create_organization(organization_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_organization_id uuid;
  organization_slug text;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentication required';
  end if;

  if char_length(trim(organization_name)) < 1 or char_length(trim(organization_name)) > 120 then
    raise exception 'Organization name must be between 1 and 120 characters';
  end if;

  organization_slug := 'org-' || replace(gen_random_uuid()::text, '-', '');

  insert into public.organizations (name, slug, created_by)
  values (trim(organization_name), organization_slug, (select auth.uid()))
  returning id into new_organization_id;

  insert into public.organization_members (organization_id, user_id, role)
  values (new_organization_id, (select auth.uid()), 'owner');

  return new_organization_id;
end;
$$;

grant execute on function public.create_organization(text) to authenticated;
