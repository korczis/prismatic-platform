# Elixir Umbrella App Patterns

This skill encodes the Prismatic Platform's Elixir umbrella conventions for creating, modifying, and maintaining apps within the 106-app umbrella.

## App Creation Pattern

When creating a new umbrella app:

```bash
cd apps && mix new prismatic_<name> --sup
```

Every new app MUST have:
1. `CLAUDE.md` in app root documenting purpose, modules, and usage
2. `.claude/quality-dna/current-state.json` tracking quality state
3. `warnings_as_errors: true` in `mix.exs` project config
4. `dialyzer: [plt_add_deps: :apps_direct]` in mix.exs
5. `test_coverage: [tool: ExCoveralls]` in mix.exs
6. Elixir version `~> 1.19` specified

## mix.exs Standard Template

```elixir
defmodule Prismatic<Name>.MixProject do
  use Mix.Project

  def project do
    [
      app: :prismatic_<name>,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_options: [warnings_as_errors: true],
      dialyzer: [plt_add_deps: :apps_direct],
      test_coverage: [tool: ExCoveralls],
      aliases: aliases()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {Prismatic<Name>.Application, []}
    ]
  end

  defp deps do
    []
  end

  defp aliases do
    [
      quality: ["compile --warnings-as-errors", "credo --strict", "dialyzer"]
    ]
  end
end
```

## Module Naming Convention

- Top-level: `Prismatic<Name>` (facade module)
- Internal: `Prismatic<Name>.<Domain>.<Component>`
- No Manager/Handler/Utils/Helper naming

## Return Value Convention

Always use tagged tuples:
```elixir
{:ok, result}
{:error, reason}
```

## Supervision Tree

Every stateful entity gets its own process. Document supervision tree before writing code.

## Key Paths

- App source: `apps/prismatic_<name>/lib/prismatic_<name>/`
- App tests: `apps/prismatic_<name>/test/`
- Mix tasks: `apps/prismatic_<name>/lib/mix/tasks/` or `apps/prismatic/lib/mix/tasks/`
- AIAD agent: `.aiad/agents/prismatic-<name>-*.agent.md`
- Quality DNA: `apps/prismatic_<name>/.claude/quality-dna/current-state.json`

## Quality Verification After Changes

```bash
mix compile --warnings-as-errors --force
mix credo --strict
mix test apps/prismatic_<name>/test/
```
