# Restful Tasks

> A small, authenticated REST API for tasks, built with **Deno** and **Supabase
> Edge Functions** — with row-level security (RLS) built in.

![Deno](https://img.shields.io/badge/Deno-2.9%2B-000000?logo=deno&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Edge%20Function-3FCF8E?logo=supabase&logoColor=white)
![REST API](https://img.shields.io/badge/API-REST-2F81F7)

## Contents

- [What this is](#what-this-is)
- [API](#api)
- [Quick start](#quick-start)
- [Authentication and environment](#authentication-and-environment)
- [How it works](#how-it-works)
- [Testing and quality checks](#testing-and-quality-checks)
- [Project layout](#project-layout)
- [Supabase local workflow](#supabase-local-workflow)
- [Database expectations](#database-expectations)

## What this is

`restful-tasks` is a single-route-family Edge Function that exposes CRUD
operations over a `tasks` table in Supabase.

- **Authenticated by default** — every request goes through
  `withSupabase({ auth: "user" })`.
- **RLS-aware** — handlers only receive `ctx.supabase`, the caller-scoped
  client, so Postgres row-level security decides what each user can read or
  change.
- **Zero-build TypeScript** — Deno runs
  `supabase/functions/restful-tasks/index.ts` directly; no `package.json`, no
  `node_modules`, no `deno install`.
- **Unit-testable core** — `handler(req, supabaseClient)` is exported separately
  from the Supabase wiring, so tests use a lightweight mocked client.
- **Error-safe** — database and parsing errors return `400` with
  `{ "error": "<message>" }`.

## API

Two local base URLs are available:

- **Local Supabase stack:** `http://127.0.0.1:54321/functions/v1/restful-tasks`
- **Direct Deno serve (`deno task dev`):** `http://localhost:8000`

| Method   | Direct Deno path     | Local Supabase path               | Action             |
| -------- | -------------------- | --------------------------------- | ------------------ |
| `GET`    | `/`                  | `/functions/v1/restful-tasks`     | List all tasks     |
| `GET`    | `/restful-tasks/:id` | `/functions/v1/restful-tasks/:id` | Fetch task by `id` |
| `POST`   | `/`                  | `/functions/v1/restful-tasks`     | Create a task      |
| `PUT`    | `/restful-tasks/:id` | `/functions/v1/restful-tasks/:id` | Update a task      |
| `DELETE` | `/restful-tasks/:id` | `/functions/v1/restful-tasks/:id` | Delete a task      |

Request bodies and success responses:

| Method   | Request body          | Success response      |
| -------- | --------------------- | --------------------- |
| `GET`    | —                     | `{ "tasks": [...] }`  |
| `GET`    | —                     | `{ "task": ... }`     |
| `POST`   | `{ "task": { ... } }` | `{ "task": { ... } }` |
| `PUT`    | `{ "task": { ... } }` | `{ "task": { ... } }` |
| `DELETE` | —                     | `{}`                  |

A `task` body has this shape:

```json
{
  "name": "Write the README",
  "status": 1
}
```

Notes:

- `status` is a number, for example `0` for open and `1` for done.
- `POST` and `PUT` expect the payload nested under the `task` key.
- Any unmatched method or path falls through to listing all tasks.
- Errors return HTTP `400` with `{ "error": "message" }`.

### Example requests

The examples target the local Supabase stack. For direct Deno serve, set
`BASE=http://localhost:8000` and use the direct Deno paths from the table above.

```bash
BASE=http://127.0.0.1:54321/functions/v1/restful-tasks

# List tasks
curl "$BASE" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H "Authorization: Bearer $USER_JWT"

# Create a task
curl -X POST "$BASE" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H "Authorization: Bearer $USER_JWT" \
  -H "Content-Type: application/json" \
  -d '{"task":{"name":"Write the README","status":0}}'

# Fetch a task
curl "$BASE/42" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H "Authorization: Bearer $USER_JWT"

# Update a task
curl -X PUT "$BASE/42" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H "Authorization: Bearer $USER_JWT" \
  -H "Content-Type: application/json" \
  -d '{"task":{"name":"Ship it","status":1}}'

# Delete a task
curl -X DELETE "$BASE/42" \
  -H "apikey: $SUPABASE_PUBLISHABLE_KEY" \
  -H "Authorization: Bearer $USER_JWT"
```

When deployed as a Supabase Edge Function, replace the base URL with
`https://<project-ref>.supabase.co/functions/v1/restful-tasks`.

## Quick start

Requires **Deno 2.9+** and, for the local Supabase stack, a running Docker
Desktop (or Docker-compatible runtime).

### Option A — local Supabase stack (recommended)

```bash
# 1. Start Docker Desktop first
deno x supabase start

# 2. Optional: serve the function with hot reload
deno x supabase functions serve restful-tasks
```

`supabase start` applies the migration in `supabase/migrations/` and exposes the
function at:

```text
http://127.0.0.1:54321/functions/v1/restful-tasks
```

Local commands such as `init`, `start`, `migration new`, and `functions serve`
do **not** require a Supabase login or a linked remote project.

### Option B — run the handler directly with Deno

```bash
deno --version
deno task dev
```

`deno task dev` runs
`deno serve --watch --allow-net --allow-env supabase/functions/restful-tasks/index.ts`
and serves on port `8000`. It is useful for quick handler iteration, but it does
not start Postgres, Auth, or the local Supabase stack.

If `deno` is not on your shell `PATH`, invoke the installed binary directly or
add its `bin` directory to `PATH`.

No installation step is needed:

- Dependencies are mapped in `deno.json` and pinned in `deno.lock`.
- This is not a `package.json` project, so there is nothing to run with
  `deno install`.

### Supabase CLI without npm

The Supabase CLI is pinned in `deno.json` as the npm package `supabase@3.8.0`,
so you can run it through Deno without installing Node, `npx`, or a global CLI:

```bash
deno x supabase --help
deno x supabase --version
```

`deno x` executes the npm package's binary using Deno's npm compatibility. Deno
caches the CLI and its platform binary, while `deno.lock` keeps the version
consistent across machines.

## Authentication and environment

The default export is wrapped with `withSupabase({ auth: "user" })`. On Supabase
Edge Functions, the required environment variables are injected automatically.
For standalone local runs, export them yourself or launch with `--env-file`:

| Variable                                                 | Purpose                                                      |
| -------------------------------------------------------- | ------------------------------------------------------------ |
| `SUPABASE_URL`                                           | Your project URL, e.g. `https://<ref>.supabase.co`           |
| `SUPABASE_PUBLISHABLE_KEYS` / `SUPABASE_PUBLISHABLE_KEY` | Publishable key(s) used to resolve the Supabase client       |
| `SUPABASE_JWKS` / `SUPABASE_JWKS_URL`                    | Public keys used to verify user JWTs                         |
| `SUPABASE_SECRET_KEYS` / `SUPABASE_SECRET_KEY`           | Only needed if you add admin paths using `ctx.supabaseAdmin` |

See the
[`@supabase/server` documentation](https://github.com/supabase/server#environment-variables)
for the full resolution rules.

## How it works

```mermaid
sequenceDiagram
    participant Client
    participant Auth as withSupabase
    participant Handler as handler()
    participant DB as tasks (RLS)

    Client->>Auth: HTTP request + user JWT
    Auth->>Auth: Validate auth and create user-scoped client
    Auth->>Handler: req + ctx.supabase
    Handler->>DB: select / insert / update / delete
    DB-->>Handler: rows or error
    alt success
        Handler-->>Client: JSON response
    else error
        Handler-->>Client: 400 { error }
    end
```

`supabase/functions/restful-tasks/index.ts` contains two layers:

1. **`handler(req, supabaseClient)`** — URL matching (`URLPattern`), routing,
   JSON parsing, CRUD helpers, and error handling. Tests call this directly.
2. **Default export `{ fetch }`** — wraps `handler` with
   `withSupabase({ auth: "user" })` and passes `ctx.supabase`, which is scoped
   to the authenticated caller.

## Testing and quality checks

```bash
deno task check      # type-check the function and tests
deno task test       # unit tests with mocked Supabase client
deno task test:db    # pgTAP RLS integration tests (needs local stack running)
deno lint            # lint
deno fmt --check     # verify formatting
```

`deno task test` mocks the Supabase client, so it needs no database, network, or
credentials. `--allow-env` is required because importing `@supabase/server`
reads `NODE_ENV` at module load time.

`deno task test:db` runs `supabase/tests/tasks_rls_test.sql` against the local
database. It creates two users and tasks inside a rolled-back transaction and
verifies RLS isolation, grants, and the hardened auto-RLS trigger. Start the
local stack first with `deno x supabase start`.

## Project layout

```text
.
├── deno.json                          # Tasks, import map, fmt excludes
├── deno.lock                          # Pinned Deno/npm/JSR versions
├── README.md                          # This guide
├── AGENTS.md                          # Notes for coding agents
├── .agents/skills/                    # Project-local Deno + Supabase skills
├── .vscode/                           # Deno extension settings for functions
└── supabase/
    ├── config.jsonc                   # Supabase CLI local project config
    ├── README.md                      # Supabase directory notes
    ├── functions/
    │   ├── deno.json                  # Shared functions import map (VS Code)
    │   └── restful-tasks/
    │       ├── .npmrc                 # Function-level npm config
    │       ├── deno.json              # Function import map for deployment
    │       └── index.ts               # Edge Function handler
    ├── migrations/
    │   ├── 20261230234229_create_tasks.sql
    │   └── 20261231091909_harden_rls_auto_enable.sql
    └── tests/
        ├── restful-tasks_test.ts      # Unit tests with mocked client
        └── tasks_rls_test.sql         # pgTAP RLS integration tests
```

## Supabase workflow

The project uses the official Supabase CLI layout: config in
`supabase/config.jsonc`, function in `supabase/functions/restful-tasks/`,
migrations in `supabase/migrations/`, and Deno unit plus pgTAP integration
tests.

### Daily operation

```bash
# Local Supabase stack (Docker Desktop must be running)
deno x supabase start
deno x supabase functions serve restful-tasks   # optional hot reload
deno x supabase stop

# Direct Deno server (no local DB/Auth)
deno task dev
```

### Schema changes and migrations

**SQL migrations in `supabase/migrations/` are the source of truth.** This
project does not use declarative `supabase/schemas/`. Never edit an
already-applied migration; create a new one and apply it locally first.

```bash
deno x supabase migration new <migration-name>   # create a new empty SQL migration
# edit the new migration
deno x supabase migration up                     # apply pending migrations locally
deno x supabase db reset                         # rebuild local DB from all migrations
deno x supabase db advisors                      # local security/performance checks
```

After local changes:

```bash
deno task check
deno task test
deno task test:db
deno x supabase db advisors
```

### Hosted project

This checkout is linked to `edge-functions-deno` (`qehwhnrwuyabxcikqdsp`).
Migrations `20261230234229` and `20261231091909` are applied and `restful-tasks`
is deployed with `verify_jwt: true`. Remote commands require login:

```bash
deno x supabase login
deno x supabase migration list --remote
deno x supabase db push --dry-run --remote       # preview first
deno x supabase db push --yes --remote           # after approval
deno x supabase functions deploy restful-tasks   # after approval
deno x supabase functions list
```

Local development does not require `login` or `link`. Do not run `config push`
without reviewing `deno x supabase config diff`; local defaults differ from
hosted auth, pooler, and storage-vector settings.

Supabase CLI 3.x generates `supabase/config.jsonc` by default. If you prefer
TOML, run `deno x supabase config convert --to toml`.

### Security baseline

- `public.tasks` has RLS enabled with ownership policies for select, insert,
  update, and delete, plus explicit grants for `authenticated` and no `anon`.
- `20261230234229_create_tasks.sql` creates `tasks`;
  `20261231091909_harden_rls_auto_enable.sql` keeps the `ensure_rls` event
  trigger auto-enabling RLS on new `public` tables while revoking RPC `EXECUTE`
  on `public.rls_auto_enable()` from `PUBLIC`, `anon`, `authenticated`, and
  `service_role`.
- Hosted security advisors are clean after the hardening migration. The only
  remaining informational advisor is the unused `tasks_user_id_idx` index, which
  is expected until real traffic uses it (it supports the RLS `user_id` filter).

### CI and monitoring suggestions

These are recommended next steps, not yet wired into this repo:

1. **GitHub Actions CI on pull requests**
   - Install Deno and run `deno task check`, `deno task test`, `deno lint`, and
     `deno fmt --check`.
   - Run DB tests with Docker available: `deno x supabase start` then
     `deno task test:db`.
   - Run `deno x supabase db advisors --fail-on warn` against local DB.
2. **Controlled hosted deploy job**
   - Run only on `main` (or manual approval) with `SUPABASE_ACCESS_TOKEN` as a
     GitHub secret; link with `deno x supabase link --project-ref ...`.
   - Preview migrations with `deno x supabase db push --dry-run --remote` before
     pushing; deploy `functions deploy restful-tasks` after checks pass.
   - Keep `config push` manual and reviewed with `config diff` first.
3. **Monitoring and alerting**
   - Review Edge Function logs in Supabase Dashboard or via MCP `query_logs`
     after deploys; add structured request/error logging without secrets or PII.
   - Schedule/check project issues/security advisors periodically, and add
     alerting on function error rate/latency and database health.
   - Review backups/PITR and rotate publishable/secret keys on a schedule; keep
     `service_role`/secret keys server-side only.

## Database expectations

The initial migration creates:

| Column       | Type                   | Notes                                                 |
| ------------ | ---------------------- | ----------------------------------------------------- |
| `id`         | `uuid` primary key     | Defaults to `gen_random_uuid()`                       |
| `user_id`    | `uuid` not null        | Defaults to `auth.uid()`; references `auth.users(id)` |
| `name`       | `text` not null        | Task name                                             |
| `status`     | `integer` not null     | Numeric status flag, default `0`                      |
| `created_at` | `timestamptz` not null | Defaults to `now()`                                   |

RLS policies allow authenticated users to select, insert, update, and delete
only their own rows. Because `handler` always uses `ctx.supabase`, the database
— not application code — enforces which rows a user can access.
