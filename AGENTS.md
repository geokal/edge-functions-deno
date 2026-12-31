# restful-tasks

- Deno Supabase Edge Function at `supabase/functions/restful-tasks/index.ts`;
  default export is `{ fetch }` wrapped with `withSupabase({ auth: "user" })`.
  Use `ctx.supabase` (RLS-scoped). Keep root `deno.json`,
  `supabase/functions/deno.json` (VS Code/shared functions import map), and
  `supabase/functions/restful-tasks/deno.json` (function deployment map) in
  sync.
- API: `GET`/`PUT`/`DELETE` `/restful-tasks/:id`, `POST` `/` create, `GET` `/`
  list; table `tasks`; body `{ "task": { "name": string, "status": number } }`;
  unmatched routes list all; errors `400 { "error": message }`.
- **Migrations are the schema source of truth** in `supabase/migrations/`; this
  project does not use declarative `supabase/schemas/`. Never edit applied
  migrations. Create with `deno x supabase migration new <name>`, apply locally
  with `deno x supabase migration up` or `deno x supabase db reset`, check with
  `deno x supabase db advisors`. Existing migrations:
  `20261230234229_create_tasks.sql` (tasks, RLS, policies, grants, `user_id`
  index) and `20261231091909_harden_rls_auto_enable.sql` (keeps `ensure_rls`
  event trigger; revokes RPC execute on `public.rls_auto_enable()` from PUBLIC,
  anon, authenticated, service_role).
- Tests: `deno task test` (mock Supabase, no DB) and `deno task test:db` (pgTAP
  `supabase/tests/tasks_rls_test.sql`; needs `deno x supabase start`).
  `--allow-env` is required because `@supabase/server` reads `NODE_ENV`.
  `deno task check`, `deno lint`, `deno fmt --check` pass. `.agents/` is
  excluded from formatting.
- Deno 2.9.9 is at `C:\Users\bigbu\.deno\bin\deno.exe`, but bash PATH omits it.
  Invoke `/c/Users/bigbu/.deno/bin/deno.exe <cmd>` or add `~/.deno/bin` to PATH.
- No `package.json`/`node_modules`; no `deno install`. Dependencies and pinned
  Supabase CLI (`supabase: npm:supabase@3.8.0`) live in `deno.json`/`deno.lock`.
  Run CLI via `deno x supabase <cmd>`, never `npx`.
- Local stack needs Docker Desktop running (`deno x supabase start` / `stop`);
  no login/link needed. Hosted project is linked: `edge-functions-deno`
  (`qehwhnrwuyabxcikqdsp`), both migrations applied, `restful-tasks` deployed
  (v1, `verify_jwt: true`). Login/link only for remote ops; preview with
  `deno x supabase db push --dry-run --remote` then push/deploy only after
  approval. `config diff` shows scaffold defaults; do not `config
  push`
  without intentional review.
- Hosted security advisors are clean; only info finding is unused
  `tasks_user_id_idx` (expected before traffic; keep for RLS). See `README.md`
  for daily commands, security baseline, and suggested CI/monitoring steps.
