begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', '{"username":"test_owner"}'),
  ('00000000-0000-0000-0000-00000000000b', '{"username":"test_editor"}'),
  ('00000000-0000-0000-0000-00000000000c', '{"username":"test_viewer"}'),
  ('00000000-0000-0000-0000-00000000000d', '{"username":"test_outsider"}');

create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-00000000000' || who, 'role', 'authenticated')::text, true);
$$;

set local role authenticated;
select pg_temp.login('a');
insert into public.lists (id, name) values ('10000000-0000-0000-0000-000000000000', 'Test');
insert into public.items (id, list_id, name) values ('20000000-0000-0000-0000-000000000000', '10000000-0000-0000-0000-000000000000', 'Milk');
select results_eq('select role::text from public.list_members', array['owner'], 'creator becomes owner');

reset role;
insert into public.list_members (list_id, user_id, role) values
  ('10000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-00000000000b', 'editor'),
  ('10000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-00000000000c', 'viewer');
set local role authenticated;

select pg_temp.login('d');
select is_empty('select * from public.lists', 'outsider sees no lists');
select is_empty('select * from public.items', 'outsider sees no items');
select results_eq('select username from public.profiles', array['test_outsider'::text], 'outsider sees only own profile');
select throws_ok($$insert into public.items (list_id, name) values ('10000000-0000-0000-0000-000000000000', 'x')$$, '42501', null, 'outsider cannot add');

select pg_temp.login('c');
select results_eq('select name from public.items', array['Milk'::text], 'viewer can read');
select throws_ok($$insert into public.items (list_id, name) values ('10000000-0000-0000-0000-000000000000', 'x')$$, '42501', null, 'viewer cannot add');
select is_empty('update public.items set name = ''x'' returning 1', 'viewer cannot edit');

select pg_temp.login('b');
update public.items set done_at = now();
select results_eq('select done_by from public.items', array['00000000-0000-0000-0000-00000000000b'::uuid], 'editor checks off, database records who');
select throws_ok('update public.items set done_by = null', '42501', null, 'who checked cannot be faked');
select is_empty('delete from public.lists returning 1', 'editor cannot delete the list');

select pg_temp.login('a');
update public.lists set deleted_at = now();
select pg_temp.login('b');
select is_empty('select * from public.items', 'trashed list is hidden from members');
select pg_temp.login('a');
delete from public.lists;
reset role;
select is_empty('select * from public.items', 'deleting a list removes its items');
select is_empty('select * from public.list_members', 'and its members');

select * from finish();
rollback;
