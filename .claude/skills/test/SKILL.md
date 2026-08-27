---
name: test
description: Test generation and smart test execution for ExUnit — change-detection runs, coverage analysis, edge-case and property-test generation. Load for "write tests for X" or "run the tests that matter for this diff".
argument-hint: [generate | run | coverage] [SCOPE]
allowed-tools: Agent, Read, Grep, Glob, Write, Edit, Bash
version: 2.0.0
category: developer-experience
---

<command-name>test</command-name>

# /test — Test Generation & Smart Execution

Absorbs `test-sprint`. Parse the first argument:

- `/test generate [SCOPE]` → write a new test suite for a module/app
- `/test run [SCOPE]` → run only the tests affected by the current change (was `test-sprint`)
- `/test coverage [SCOPE]` → coverage report with uncovered lines

If no subcommand is given, infer from context: uncommitted changes with no test file → `generate`;
uncommitted changes with an existing test file → `run`.

---

## Mode: RUN (change-based, was `test-sprint`)

```bash
git diff --name-only HEAD                          # 1. find changed files
mix test <matching _test.exs paths>                  # 2. run only affected tests
mix test --cover                                     # + coverage delta if requested
mix test --stale                                     # alternative: mix's own staleness tracker
mix test --failed                                     # re-run only last failures
mix test --max-failures 5                             # stop early, fast feedback loop
```

Map each changed `apps/*/lib/**/*.ex` to its `apps/*/test/**/*_test.exs` counterpart before running;
fall back to the whole app's test dir if no 1:1 file exists (e.g. context modules tested via a
different file).

---

## Mode: GENERATE

1. Read the target module fully — public functions, `@spec`s, guards, and existing call sites.
2. Cover: happy path, error path (`{:error, reason}` branches), boundary/edge values, and any
   documented invariant.
3. Use `describe`/`test` blocks per function, `async: true` unless the module touches shared state
   (ETS tables, GenServers registered by name, the DB).
4. For pure functions with a wide input domain, prefer a StreamData property test over enumerating
   examples by hand.
5. Write the file under `apps/<app>/test/**/*_test.exs` mirroring the `lib/` path.
6. Run it immediately (`mix test <new file>`) — a generated suite that doesn't compile or pass is
   not done.

```elixir
defmodule MyApp.WidgetTest do
  use ExUnit.Case, async: true

  describe "put/2" do
    test "stores a value" do
      assert :ok = Widget.put("k", "v")
    end

    test "rejects a nil key" do
      assert {:error, :invalid_key} = Widget.put(nil, "v")
    end
  end
end
```

---

## Mode: COVERAGE

```bash
mix test --cover                       # repo/app-wide
mix coveralls.html 2>/dev/null || true  # if excoveralls is configured for this app — check mix.exs first
just coverage format="html"            # platform-wide coverage report
```

Report per-module coverage with uncovered line ranges; target 80%+ on business logic (not
generated code, not thin delegation wrappers).

---

## Key Paths

- Test files: `apps/*/test/**/*_test.exs`
- Test helpers: `apps/*/test/test_helper.exs`
- Shared support: `apps/*/test/support/**/*.ex`
- Adapter contract tests: `use PrismaticStorage.AdapterContractTest`

## Rules

- A generated test that doesn't compile and pass is not a deliverable — run it before reporting done.
- Tests must pass before any commit; this is enforced by `.githooks/pre-commit` (via
  `mix check.precommit`), not by this skill.
- Prefer `mix test --stale`/`--failed`/changed-file targeting over a full `mix test` run during
  iteration — the full suite is what CI (`mix check.ci`) is for.
