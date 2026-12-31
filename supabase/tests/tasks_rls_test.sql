begin;

create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;

select plan(16);

-- Two authenticated users and one task each (inserted as postgres, bypassing RLS).
insert into auth.users (id, email)
values
  ('11111111-1111-4111-8111-111111111111', 'rls-a@example.com'),
  ('22222222-2222-4222-8222-222222222222', 'rls-b@example.com');

insert into public.tasks (id, user_id, name, status)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '11111111-1111-4111-8111-111111111111', 'User A task', 0),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', '22222222-2222-4222-8222-222222222222', 'User B task', 0);

-- Schema and privilege checks.
select ok(
  (select relrowsecurity from pg_class where oid = 'public.tasks'::regclass),
  'RLS is enabled on public.tasks'
);
select ok(
  not has_function_privilege('anon', 'public.rls_auto_enable()', 'execute'),
  'anon cannot execute rls_auto_enable'
);
select ok(
  not has_function_privilege('authenticated', 'public.rls_auto_enable()', 'execute'),
  'authenticated cannot execute rls_auto_enable'
);
select ok(
  has_table_privilege('authenticated', 'public.tasks', 'select'),
  'authenticated has select on public.tasks'
);
select ok(
  not has_table_privilege('anon', 'public.tasks', 'select'),
  'anon has no select on public.tasks'
);

-- User A context.
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '11111111-1111-4111-8111-111111111111', 'role', 'authenticated')::text,
  true
);
select set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111111', true);

select results_eq(
  $$ select name from public.tasks order by name $$,
  $$ values ('User A task'::text) $$,
  'User A sees only their own task'
);
select lives_ok(
  $$ insert into public.tasks (name, status) values ('User A second task', 1) $$,
  'User A can insert a task with the default user_id'
);
select throws_ok(
  $$ insert into public.tasks (user_id, name, status)
     values ('22222222-2222-4222-8222-222222222222', 'Spoofed task', 0) $$,
  '42501',
  'new row violates row-level security policy for table "tasks"',
  'User A cannot insert a task for User B'
);
select is_empty(
  $$ update public.tasks set name = 'Hacked'
     where id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' returning id $$,
  'User A cannot update User B task'
);
select is_empty(
  $$ delete from public.tasks
     where id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' returning id $$,
  'User A cannot delete User B task'
);
select results_eq(
  $$ select name from public.tasks order by name $$,
  $$ values ('User A second task'::text), ('User A task'::text) $$,
  'User A sees both of their tasks'
);

-- User B context.
reset role;
set local role authenticated;
select set_config(
  'request.jwt.claims',
  json_build_object('sub', '22222222-2222-4222-8222-222222222222', 'role', 'authenticated')::text,
  true
);
select set_config('request.jwt.claim.sub', '22222222-2222-4222-8222-222222222222', true);

select results_eq(
  $$ select name from public.tasks order by name $$,
  $$ values ('User B task'::text) $$,
  'User B sees only their own task'
);
select is_empty(
  $$ update public.tasks set name = 'Hacked B'
     where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' returning id $$,
  'User B cannot update User A task'
);
select is_empty(
  $$ delete from public.tasks
     where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' returning id $$,
  'User B cannot delete User A task'
);
select lives_ok(
  $$ update public.tasks set status = 2
     where id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb' $$,
  'User B can update their own task'
);

-- Confirm mutations stayed scoped after returning to the owner role.
reset role;
select is(
  (select name from public.tasks where id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
  'User B task',
  'User B task name was not changed by another user'
);

select * from finish();
rollback;
