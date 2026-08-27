# prismatic_dev/lib/prismatic_dev/bench/scenarios

> Benchmark scenarios (letters follow the EPIC 7 design table §5). Every assertion
> is semantic — counts and exit statuses — never wall time.

| Letter | Module | Fixture (repo-relative) | Assertion |
|---|---|---|---|
| B | `WarmNoop` | none | `modules_compiled == 0` |
| C | `Leaf` | `apps/prismatic_resilience/lib/prismatic_resilience.ex` | `modules_compiled == 1` |
| D | `Core` | `apps/prismatic_web/lib/prismatic_web.ex` | `modules_compiled >= 658` (design prediction) |
| E | `TestOnly` | `apps/prismatic_resilience/test/prismatic_resilience_test.exs` | compile `== 0`; test phase exit 0 with `<= 3` tests |
| F | `Heex` | `apps/prismatic_web/lib/prismatic_web/components/layouts/app.html.heex` | `modules_compiled == 1` |
| J | `RuntimeConfig` | `config/runtime.exs` | `modules_compiled == 0` |

- `edit.ex` — shared steps for the edit family: apply fixture, run
  `mix compile --warnings-as-errors --verbose` at the repo root (phase `compile`),
  revert, `assert_compile/3`.

Scenarios A, G–I and K–O of the design depend on the cache substrate (`mix dev.cache`)
and the result-cache statuses that do not exist yet; they are not registered.

Parent: [`../README.md`](../README.md)
