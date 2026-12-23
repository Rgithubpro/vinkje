-- New accounts start with the language and theme chosen before signing up.
create or replace function private.new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare chosen text := new.raw_user_meta_data ->> 'theme';
begin
  insert into public.profiles (id, username, language, theme)
  values (new.id, lower(new.raw_user_meta_data ->> 'username'),
    coalesce(new.raw_user_meta_data ->> 'language', 'en'),
    case when chosen in ('light', 'dark') then chosen else 'system' end);
  return new;
end $$;
