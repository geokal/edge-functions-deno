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
deno task test       # run unit tests with --allow-env
deno lint            # lint
deno fmt --check     # verify formatting
```

Tests mock the Supabase client, so they need no database, network, or
credentials. `--allow-env` is required because importing `@supabase/server`
reads `NODE_ENV` at module load time.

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
    │   └── restful-tasks/
    │       ├── .npmrc                 # Function-level npm config
    │       ├── deno.json              # Function import map
    │       └── index.ts               # Edge Function handler
    ├── migrations/
    │   └── 20261230234229_create_tasks.sql
    └── tests/
        └── restful-tasks_test.ts      # Unit tests with mocked client
```

## Supabase local workflow

The project is scaffolded using the official Supabase CLI workflow. The function
lives under `supabase/functions/restful-tasks/`, shares the repo-level Deno
tooling, and has a local database migration for `tasks` and its RLS policies.

What works without a Supabase account:

| Capability                                                   | Ready?     | Notes                                                           |
| ------------------------------------------------------------ | ---------- | --------------------------------------------------------------- |
| Deno start/check/test/lint/fmt                               | Yes        | No DB or credentials required for unit tests                    |
| Supabase CLI via Deno (`deno x supabase`)                    | Yes        | Pinned as `npm:supabase@3.8.0`                                  |
| Supabase config + function scaffold                          | Yes        | `supabase/config.jsonc` + `functions/restful-tasks/`            |
| Local DB migration + RLS policies                            | Yes        | `supabase/migrations/20261230234229_create_tasks.sql`           |
| `deno x supabase start` (local stack + function runtime)     | Yes        | Verified with migration, RLS, and a live authenticated request  |
| `deno x supabase functions serve` (hot reload)               | Not tested | Requires the local stack to be running                          |
| Remote link / deploy (`link`, `db push`, `functions deploy`) | Yes        | Linked to `edge-functions-deno`; migration and function v1 live |

### Local database changes

Migrations are declarative files applied when the local stack starts or resets:

```bash
deno x supabase migration new <migration-name>   # create a new empty SQL migration
deno x supabase start                            # apply migrations and start stack
deno x supabase db reset                         # rebuild local database from migrations
```

The initial migration creates `public.tasks`, enables RLS, grants table access
to `authenticated`, and adds policies scoping rows to `auth.uid()`.

### Hosted project

This checkout is linked to `edge-functions-deno` (`qehwhnrwuyabxcikqdsp`). The
`tasks` migration is applied and the `restful-tasks` function is deployed.
Remote commands require login:

```bash
deno x supabase login
deno x supabase db push --dry-run --remote
deno x supabase functions deploy restful-tasks
```

Local development does not require `login` or `link`.

Supabase CLI 3.x generates `supabase/config.jsonc` by default. If you prefer
TOML, run `deno x supabase config convert --to toml`.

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
