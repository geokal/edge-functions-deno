# restful-tasks

- Deno Supabase Edge Function lives at
  `supabase/functions/restful-tasks/index.ts`; its default export is `{ fetch }`
  wrapped in `withSupabase({ auth: "user" })`. Use `ctx.supabase` for queries
  (user-scoped, RLS applies). Keep root `deno.json` and the function's
  `supabase/functions/restful-tasks/deno.json` import maps in sync.
- API: `GET`/`PUT`/`DELETE` `/restful-tasks/:id`, `POST` `/` to create, `GET`
  `/` to list. All queries hit the `tasks` table. `POST`/`PUT` bodies must be
  `{ "task": { "name": string, "status": number } }`. Unmatched methods/routes
  fall through to listing all tasks. Errors return `{ "error": message }` with
  status 400.
- Supabase CLI scaffold: `supabase/config.jsonc` (CLI 3.x JSONC), function
  config in `supabase/functions/restful-tasks/deno.json`, unit tests in
  `supabase/tests/restful-tasks_test.ts`, and migration
  `supabase/migrations/20261230234229_create_tasks.sql` creating `public.tasks`
  with `user_id` default `auth.uid()`, RLS policies, and authenticated grants.
  Create new migrations with `deno x supabase migration new <name>`; never
  invent migration filenames.
- Deno 2.9.9 is installed at `C:\Users\bigbu\.deno\bin\deno.exe`, but the bash
  shell PATH omits it. Invoke `/c/Users/bigbu/.deno/bin/deno.exe <cmd>` (or add
  `~/.deno/bin` to PATH).
- Dependencies live in `deno.json` `imports` (`@supabase/server`,
  `@supabase/supabase-js`, `@supabase/functions-js`, `@std/assert`, and pinned
  Supabase CLI `supabase: npm:supabase@3.8.0`) and `deno.lock`. There is no
  `package.json` or `node_modules`, and no `deno install` step is needed. Run
  the CLI via `deno x supabase <command>` (e.g. `deno x supabase --version`),
  not `npx`.
- Local Supabase commands (`init`, `start`, `migration new`, `functions serve`)
  need no login or linked project, but `start`/`functions serve` require Docker
  Desktop running. `deno x supabase start` is verified locally with the
  migration and a live authenticated request. `deno x supabase login` and
  `link --project-ref <ref>` are only needed for remote operations such as
  `functions deploy`. This checkout is linked to `qehwhnrwuyabxcikqdsp`
  (`edge-functions-deno`); migration `20261230234229` is applied and the
  `restful-tasks` function is deployed (v1, `verify_jwt` enabled).
- Tasks in `deno.json`: `deno task dev` (direct `deno serve` on port 8000),
  `deno task check`, and `deno task test` (`--allow-env` is required because
  importing `@supabase/server` reads `NODE_ENV`). `deno lint` and
  `deno fmt --check` pass; `.agents/` is excluded from formatting.
- `index.ts` exports `handler(req, supabaseClient)` for unit tests with a mocked
  client; its default export wires `handler` into `withSupabase`.
