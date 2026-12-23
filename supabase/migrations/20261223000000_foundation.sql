-- Vinkje foundation: profiles, lists, members, items.
create schema if not exists private;

create type public.member_role as enum ('owner', 'editor', 'viewer');

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9_.]{3,20}$'),
  language text not null default 'en',
  theme text not null default 'system' check (theme in ('system', 'light', 'dark')),
  color text,
  created_at timestamptz not null default now()
);

create table public.lists (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.profiles on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 80),
  kind text not null default 'shopping' check (kind in ('shopping', 'todo', 'packing', 'wishlist', 'recipe')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table public.list_members (
  list_id uuid not null references public.lists on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  role public.member_role not null default 'editor',
  joined_at timestamptz not null default now(),
  primary key (list_id, user_id)
);
create index on public.list_members (user_id);

create table public.items (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.lists on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 200),
  quantity numeric not null default 1 check (quantity > 0),
  position double precision not null default 0,
  done_at timestamptz,
  done_by uuid references public.profiles on delete set null,
  created_by uuid default auth.uid() references public.profiles on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index on public.items (list_id);

-- Role of the signed-in user. A list in the trash is visible to its owner only.
create function private.role_in(list uuid) returns public.member_role
language sql stable security definer set search_path = '' as $$
  select m.role from public.list_members m join public.lists l on l.id = m.list_id
  where m.list_id = list and m.user_id = auth.uid() and (l.deleted_at is null or m.role = 'owner')
$$;

create function private.new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- A taken or invalid username makes the whole sign-up fail, so no half accounts.
  insert into public.profiles (id, username, language)
  values (new.id, lower(new.raw_user_meta_data ->> 'username'), coalesce(new.raw_user_meta_data ->> 'language', 'en'));
  return new;
end $$;
create trigger on_user_created after insert on auth.users for each row execute function private.new_user();

create function private.new_list() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.list_members (list_id, user_id, role) values (new.id, new.owner_id, 'owner');
  return new;
end $$;
create trigger on_list_created after insert on public.lists for each row execute function private.new_list();

create function private.touch() returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at := now(); return new; end $$;
create trigger touch before update on public.lists for each row execute function private.touch();
create trigger touch before update on public.items for each row execute function private.touch();

create function private.stamp_done() returns trigger language plpgsql set search_path = '' as $$
begin new.done_by := case when new.done_at is null then null else auth.uid() end; return new; end $$;
create trigger stamp_done before insert or update of done_at on public.items for each row execute function private.stamp_done();

-- Permissions: nothing by default, then only the columns the app may write.
revoke all on public.profiles, public.lists, public.list_members, public.items from anon, authenticated;
grant usage on schema private to authenticated;
revoke execute on all functions in schema private from public;
grant execute on function private.role_in(uuid) to authenticated;

grant select on public.profiles, public.lists, public.list_members, public.items to authenticated;
grant update (username, language, theme, color) on public.profiles to authenticated;
grant insert (id, name, kind), update (name, kind, deleted_at), delete on public.lists to authenticated;
grant update (role), delete on public.list_members to authenticated;
grant insert (id, list_id, name, quantity, position, done_at),
      update (list_id, name, quantity, position, done_at, deleted_at), delete on public.items to authenticated;

alter table public.profiles enable row level security;
alter table public.lists enable row level security;
alter table public.list_members enable row level security;
alter table public.items enable row level security;

create policy read on public.profiles for select to authenticated using (
  id = auth.uid() or exists (select 1 from public.list_members m where m.user_id = profiles.id and private.role_in(m.list_id) is not null));
create policy edit_own on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

create policy read on public.lists for select to authenticated using (owner_id = auth.uid() or private.role_in(id) is not null);
create policy add on public.lists for insert to authenticated with check (owner_id = auth.uid());
create policy edit on public.lists for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy remove on public.lists for delete to authenticated using (owner_id = auth.uid());

-- Adding members happens through invites (phase 4), so there is no insert rule.
create policy read on public.list_members for select to authenticated using (private.role_in(list_id) is not null);
create policy change_role on public.list_members for update to authenticated
  using (private.role_in(list_id) = 'owner' and role <> 'owner') with check (role <> 'owner');
create policy leave_or_remove on public.list_members for delete to authenticated
  using (role <> 'owner' and (user_id = auth.uid() or private.role_in(list_id) = 'owner'));

create policy read on public.items for select to authenticated using (private.role_in(list_id) is not null);
create policy add on public.items for insert to authenticated with check (private.role_in(list_id) in ('owner', 'editor'));
create policy edit on public.items for update to authenticated
  using (private.role_in(list_id) in ('owner', 'editor')) with check (private.role_in(list_id) in ('owner', 'editor'));
create policy remove on public.items for delete to authenticated using (private.role_in(list_id) in ('owner', 'editor'));
