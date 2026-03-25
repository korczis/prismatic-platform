---
name: code
description: Intelligent code generation command with agent-based requirement refinement and quality assurance
argument-hint: [CODE REQUEST or FEATURE]
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

# /code — Intelligent Code Generation

When invoked as `/code "description"`, execute these phases in order.

## Phase 1: UNDERSTAND the Request

Parse the user's description into concrete deliverables:

- **What** is being built (endpoint, module, LiveView, GenServer, mix task, etc.)
- **Where** it belongs in the umbrella (which app under `apps/`)
- **Inputs/outputs** — data shapes, return types, error cases
- If the request is ambiguous, ask ONE round of clarifying questions before proceeding. Do not guess domain logic.

## Phase 2: RESEARCH Existing Patterns

Before writing any code, find how the codebase already solves similar problems:

1. **Find the target app** — `ls apps/` and identify the correct umbrella app.
2. **Find similar modules** — Use Grep/Glob to locate analogous implementations:
   - REST endpoints: search `apps/prismatic_web/lib/prismatic_web/controllers/`
   - LiveViews: search `apps/prismatic_web/lib/prismatic_web/live/`
   - GenServers: grep for `use GenServer` in the target app
   - Context modules: search `lib/<app_name>/` for domain logic
   - Mix tasks: search `lib/mix/tasks/`
3. **Read 1-2 reference files** to extract the project's conventions:
   - Module structure, alias ordering, plug pipelines
   - How routes are organized in `router.ex`
   - Test file structure and assertion patterns
4. **Check for existing types** — search `types/` directories for reusable type definitions.

## Phase 3: PLAN the Implementation

Present a short plan to the user before writing code:

```
FILES TO CREATE/MODIFY:
  [C] lib/prismatic_web/controllers/user_controller.ex  — REST controller
  [C] lib/prismatic_web/controllers/user_json.ex        — JSON view
  [M] lib/prismatic_web/router.ex                       — add routes
  [C] test/prismatic_web/controllers/user_controller_test.exs
```

Use `[C]` for create, `[M]` for modify. Keep the plan under 10 lines. Proceed immediately unless the user objects.

## Phase 4: IMPLEMENT

Write code following these non-negotiable conventions:

### Module Structure
```elixir
defmodule PrismaticWeb.UserController do
  @moduledoc """
  REST controller for user management.
  """
  use PrismaticWeb, :controller

  # ... implementation
end
```

### Mandatory Standards
- Every module gets `@moduledoc` with a one-line summary
- Every public function gets `@doc`, `@spec`, and at minimum one `iex>` doctest where pure
- Use `String.to_existing_atom/1` never `String.to_atom/1`
- Use `rescue e in [SpecificError]` never bare `rescue`
- Parameterized queries only — never interpolate into `fragment()`
- Secrets from `System.get_env/1` — never hardcoded
- Add `limit()` to all `Repo.all` queries
- Use `list == []` not `length(list) == 0` for emptiness checks

### File Creation Order
1. **Domain/context module** (business logic, no web concerns)
2. **Controller/LiveView** (thin layer delegating to context)
3. **Router changes** (add routes, scope under correct pipeline)
4. **Tests** (mirror the lib/ structure under test/)

### Test Requirements
- One test file per source file created
- Test happy path, error path, and edge cases
- Use `describe` blocks grouped by function name
- Tag integration tests with `@tag :integration`

## Phase 5: VALIDATE

After implementation, run these checks:

```bash
# 1. Compile — must be zero warnings
mix compile --warnings-as-errors 2>&1 | tail -5

# 2. Format check
mix format --check-formatted

# 3. Run tests for the affected app
mix test apps/<app>/test/<path>_test.exs --trace
```

If compilation fails, fix the errors immediately. If tests fail, fix them. Do not deliver code that does not compile and pass tests.

## Output Format

After all phases complete, give a summary:

```
DONE: <one-line description>
  Created: <list of new files>
  Modified: <list of changed files>
  Tests: X passed, 0 failed
```
