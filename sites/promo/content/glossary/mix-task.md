+++
title = "Mix Task"
weight = 41
[extra]
description = "Elixir build tool command for development, testing, and platform workflows"
category = "elixir"
related_terms = ["otp", "quality-gates", "autoevolve", "autoheal", "git-trees", "elixir"]
+++

## Definition

A Mix Task is a command-line operation defined within the Elixir Mix build tool that provides a standardized mechanism for executing development workflows, build processes, code generation, testing, and custom platform operations. Tasks are implemented as Elixir modules that adopt the `Mix.Task` behaviour, requiring a `run/1` callback that receives command-line arguments as a list of strings. Mix tasks have full access to the compiled application runtime, can invoke other tasks for composition, and serve as the primary interface between developers, CI/CD pipelines, and the platform's operational infrastructure.

The Mix build tool itself is Elixir's equivalent of Make, npm scripts, or Gradle -- but with a critical difference: Mix tasks execute within the same BEAM virtual machine that hosts the application, giving them direct access to all compiled modules, OTP applications, and runtime state. This means a Mix task can start a supervision tree, query a database, invoke a GenServer, or introspect module metadata -- capabilities that external build tools achieve only through subprocesses and inter-process communication. This deep integration makes Mix tasks the natural mechanism for platform operations that bridge development tooling and application logic.

Mix includes approximately 40 built-in tasks covering compilation (`mix compile`), testing (`mix test`), dependency management (`mix deps.get`, `mix deps.update`), documentation (`mix docs`), release building (`mix release`), and code generation. The Elixir ecosystem extends this with tasks from libraries: Ecto provides `mix ecto.migrate`, Phoenix provides `mix phx.server`, and Credo provides `mix credo`. Custom tasks follow the same conventions, appearing seamlessly alongside built-in and library tasks in `mix help` output.

## Overview

### Task Lifecycle

```
Developer/CI invokes: mix quality.gates
         |
         v
    Mix resolves task module: Mix.Tasks.Quality.Gates
         |
         v
    Ensures dependencies compiled: mix compile (if needed)
         |
         v
    Starts required OTP applications
         |
         v
    Calls Quality.Gates.run(argv)
         |
         v
    Task executes with full runtime access
         |
         v
    Returns :ok or raises on failure (exit code 0 or 1)
```

### Task Categories

| Category | Examples | Purpose |
|----------|----------|---------|
| **Build** | `compile`, `clean`, `release` | Compilation and packaging |
| **Dependencies** | `deps.get`, `deps.update`, `hex.audit` | Dependency management |
| **Testing** | `test`, `test --cover` | Test execution and coverage |
| **Code quality** | `credo`, `dialyzer`, `format` | Static analysis and formatting |
| **Database** | `ecto.create`, `ecto.migrate`, `ecto.rollback` | Database schema management |
| **Code generation** | `phx.gen.live`, `phx.gen.context` | Scaffold generation |
| **Custom platform** | `quality.gates`, `autoheal.cycle`, `git_trees` | Platform-specific operations |

### Task Naming Convention

Mix tasks follow a dotted namespace convention that maps to Elixir module names:

| Command | Module | File Path |
|---------|--------|-----------|
| `mix compile` | `Mix.Tasks.Compile` | Built-in |
| `mix test` | `Mix.Tasks.Test` | Built-in |
| `mix quality.gates` | `Mix.Tasks.Quality.Gates` | `lib/mix/tasks/quality/gates.ex` |
| `mix autoheal.cycle` | `Mix.Tasks.Autoheal.Cycle` | `lib/mix/tasks/autoheal/cycle.ex` |
| `mix git_trees` | `Mix.Tasks.GitTrees` | `lib/mix/tasks/git_trees.ex` |

## Technical Details

### Task Implementation Structure

```elixir
defmodule Mix.Tasks.Quality.Gates do
  @moduledoc """
  Runs the complete quality gate pipeline, checking all 13 quality
  domains and reporting violations.

  ## Usage

      mix quality.gates              # Run all gates
      mix quality.gates --fast       # Quick check only
      mix quality.gates --json       # Output as JSON for CI

  ## Exit Codes

  - 0: All gates passed
  - 1: One or more gates failed
  """

  use Mix.Task

  @shortdoc "Run quality gate checks across all domains"

  @switches [fast: :boolean, json: :boolean, domain: :string]

  @impl Mix.Task
  def run(argv) do
    {opts, _args, _errors} = OptionParser.parse(argv, switches: @switches)

    # Ensure the application is started (loads all OTP apps)
    Mix.Task.run("app.start", ["--no-start"])
    Application.ensure_all_started(:prismatic_safety)

    results = run_quality_checks(opts)

    if Keyword.get(opts, :json) do
      output_json(results)
    else
      output_human(results)
    end

    if Enum.any?(results, &(&1.status == :failed)) do
      Mix.raise("Quality gates failed")
    end
  end

  defp run_quality_checks(opts) do
    domains = if opts[:domain], do: [opts[:domain]], else: all_domains()

    Enum.map(domains, fn domain ->
      %{
        domain: domain,
        status: check_domain(domain, opts),
        violations: count_violations(domain)
      }
    end)
  end
end
```

### Task Composition

Tasks can invoke other tasks, enabling complex multi-step workflows:

```elixir
defmodule Mix.Tasks.Quality.Full do
  @moduledoc "Run the complete quality pipeline."

  use Mix.Task

  @shortdoc "Run full quality pipeline (compile + credo + dialyzer + test + gates)"

  @impl Mix.Task
  def run(_argv) do
    # Tasks run in sequence, each ensuring prerequisites
    Mix.Task.run("compile", ["--warnings-as-errors", "--force"])
    Mix.Task.run("credo", ["--strict"])
    Mix.Task.run("dialyzer")
    Mix.Task.run("test", ["--cover"])
    Mix.Task.run("quality.gates")
  end
end
```

### Argument Parsing

| Parser | Use Case | Example |
|--------|----------|---------|
| **OptionParser** | Typed switches and flags | `--fast`, `--domain security` |
| **Simple argv** | Positional arguments | `mix git_trees find "pattern"` |
| **Mixed** | Both switches and positional | `mix test --cover test/specific_test.exs` |

### Task Dependencies and Ordering

```
mix quality.gates
  |
  +-- mix compile (prerequisite, ensures code is compiled)
  |     |
  |     +-- mix deps.compile (ensures dependencies are compiled)
  |
  +-- mix app.start (starts OTP applications for runtime access)
  |
  +-- Domain checks (Dialyzer, Credo, compilation warnings, etc.)
  |
  +-- Report generation
```

## Implementation in Prismatic Platform

The Prismatic Platform implements over 30 custom Mix tasks for platform operations, quality enforcement, and autonomous evolution:

```elixir
defmodule Mix.Tasks.Autoheal.Cycle do
  @moduledoc """
  Executes a complete self-healing cycle: scans for quality issues,
  applies automated fixes, verifies improvements, and reports results.

  Required at every session end per the Universal Autonomous
  Evolution Protocol.

  ## Usage

      mix autoheal.cycle           # Full healing cycle
      mix autoheal.cycle --quick   # Quick scan only
  """

  use Mix.Task

  @shortdoc "Run a complete self-healing cycle"

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} = OptionParser.parse(argv, switches: [quick: :boolean])

    Mix.Task.run("app.start")

    Mix.shell().info("Starting autoheal cycle...")

    with {:ok, baseline} <- capture_baseline(),
         {:ok, issues} <- scan_issues(opts),
         {:ok, fixes} <- apply_fixes(issues),
         {:ok, verification} <- verify_improvements(baseline) do
      report_results(baseline, verification, fixes)
    else
      {:error, reason} ->
        Mix.shell().error("Autoheal cycle failed: #{inspect(reason)}")
        Mix.raise("Autoheal failure")
    end
  end
end

defmodule Mix.Tasks.GitTrees do
  @moduledoc """
  Optimized codebase exploration using git ls-tree.
  ~100x faster than find/ls for the platform's 37,000+ files.

  ## Usage

      mix git_trees              # Repository statistics
      mix git_trees list [path]  # List files in path
      mix git_trees find <regex> # Find by pattern
      mix git_trees elixir       # Elixir files only
      mix git_trees apps         # List applications
  """

  use Mix.Task

  @shortdoc "Fast codebase exploration via git ls-tree"

  @impl Mix.Task
  def run(argv) do
    case argv do
      [] -> show_stats()
      ["list" | rest] -> list_files(List.first(rest))
      ["find", pattern | _] -> find_by_pattern(pattern)
      ["elixir" | _] -> list_elixir_files()
      ["apps" | _] -> list_applications()
      ["recent" | rest] -> show_recent(parse_count(rest))
      ["size" | _] -> show_largest()
      _ -> show_help()
    end
  end
end
```

### SessionLifecycle Integration

The SessionLifecycle GenServer executes Mix tasks with timeout protection and circuit breaker patterns:

```elixir
defmodule PrismaticClaude.SessionHooks do
  @moduledoc """
  Default session hooks that execute Mix tasks in isolated
  processes with timeout and circuit breaker protection.
  """

  @task_timeout_ms 60_000

  @spec execute_mix_task(String.t(), list(String.t())) :: :ok | {:error, term()}
  def execute_mix_task(task_name, args \\ []) do
    task = Task.async(fn ->
      Mix.Task.run(task_name, args)
    end)

    case Task.yield(task, @task_timeout_ms) || Task.shutdown(task) do
      {:ok, _result} -> :ok
      nil -> {:error, :timeout}
      {:exit, reason} -> {:error, reason}
    end
  end
end
```

## Comparison with Alternatives

| Feature | Mix Tasks | npm Scripts | Make | Gradle | Rake |
|---------|-----------|-------------|------|--------|------|
| **Language** | Elixir | JavaScript/Shell | Shell | Groovy/Kotlin | Ruby |
| **Runtime access** | Full BEAM runtime | Node.js process | Subprocess | JVM | Ruby runtime |
| **Type checking** | Dialyzer + @spec | TypeScript (optional) | None | Kotlin type system | None |
| **Composition** | `Mix.Task.run/2` | `&&` chaining | Dependencies | Task dependencies | Prerequisites |
| **Argument parsing** | OptionParser | yargs/commander | Positional | CLI options | OptionParser |
| **Discovery** | `mix help` | `npm run` | `make help` (convention) | `gradle tasks` | `rake -T` |
| **Ecosystem** | Hex packages provide tasks | npm packages | Community Makefiles | Plugin ecosystem | Gem-based |

## Best Practices

1. **Use `@shortdoc` and `@moduledoc`**: Every task should have a `@shortdoc` for `mix help` listings and comprehensive `@moduledoc` documenting usage, arguments, exit codes, and examples. Tasks without documentation are tasks that will not be used.

2. **Return Meaningful Exit Codes**: Use `Mix.raise/1` to signal failure (exit code 1) and normal return for success (exit code 0). CI/CD pipelines depend on exit codes to determine pipeline status.

3. **Start Only What You Need**: Use `Mix.Task.run("app.start")` only when runtime access is required. Tasks that only analyze source files (formatting, linting) should not start the full OTP application tree.

4. **Parse Arguments with OptionParser**: Use Elixir's `OptionParser` for consistent argument handling. Define `@switches` with types for type-safe parsing and automatic validation.

5. **Emit Telemetry**: Custom platform tasks should emit telemetry events for monitoring task execution duration, success/failure rates, and resource consumption. The SessionLifecycle system tracks task execution through telemetry.

6. **Handle Errors Gracefully**: Use `with` chains for multi-step tasks. Provide actionable error messages that help users fix the issue rather than just reporting failure.

## Use Cases

- **Quality Gate Enforcement**: `mix quality.gates` runs all 13 quality domain checks, blocking commits when violations are detected. The pre-commit hook and CI pipeline both invoke this task.

- **Self-Healing Operations**: `mix autoheal.cycle` and `mix autoheal.baseline` implement the platform's autonomous self-repair capability, scanning for quality issues and applying automated fixes.

- **Codebase Exploration**: `mix git_trees` provides optimized codebase navigation (~100x faster than `find`), essential for a platform with 37,000+ files across 90 umbrella applications.

- **Autonomous Evolution**: `mix autoevolve.mega` triggers the platform's autonomous improvement system, identifying and implementing enhancements across the entire codebase.

- **Content Enhancement**: `mix promo.enhance` analyzes and reports on the quality of promo site content across 1,052 markdown files.

## Related Concepts

- [Quality Gates](@/glossary/quality-gates.md) - Mix task-based quality enforcement pipeline
- [Elixir](@/glossary/elixir.md) - Language providing the Mix build tool
- [OTP](@/glossary/otp.md) - Framework providing application lifecycle that tasks interact with
- [SEADF](@/glossary/seadf.md) - Evolution framework accessed through Mix tasks
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) - Compilation policy enforced via Mix tasks
- [Autoheal](@/glossary/autoheal.md) - Self-healing operations implemented as Mix tasks
- [Autoevolve](@/glossary/autoevolve.md) - Autonomous evolution triggered through Mix tasks

## See Also

- [Technologies](@/technologies/_index.md) - Build tooling and development workflow technology
- [Architecture](@/architecture/_index.md) - Platform operations architecture
- [Commands](@/commands/_index.md) - Full command registry including Mix task-based commands

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)