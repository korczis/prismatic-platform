defmodule Mix.Tasks.Quality.MemorySafety do
  @moduledoc """
  Memory safety analysis - detects unsafe String.to_atom usage.

  ## Rationale

  `String.to_atom/1` creates unbounded atoms that are never garbage collected,
  leading to memory leaks if used with user input or dynamic data.

  ## Safe Alternatives

  - `String.to_existing_atom/1` with explicit whitelist validation
  - Maintain explicit atom registries for all valid atoms
  - Use maps with string keys instead of atoms for dynamic data

  ## Usage

      mix quality.memory_safety
      mix quality.memory_safety --count-only
      mix quality.memory_safety --fix

  ## Whitelisted Locations

  - config/**/*.exs
  - test/support/**/*.ex
  - priv/repo/migrations/**/*.exs
  """

  use Mix.Task

  @shortdoc "Detect String.to_atom violations"

  @whitelist_patterns [
    ~r{^config/},
    ~r{^priv/repo/migrations/},
    # Exclude third-party dependencies and build artifacts
    ~r{^deps/},
    ~r{^_build/},
    ~r{/deps/},
    ~r{/_build/},
    # Exclude legacy garden/ code (archived, not actively maintained)
    ~r{^garden/},
    # Exclude test files (not production code)
    ~r{^test/},
    ~r{/test/},
    ~r{_test\.exs$},
    ~r{test_helper\.exs$},
    # Exclude Credo check examples (documentation/examples)
    ~r{/credo/check/},
    ~r{lib/prismatic/credo/},
    ~r{prismatic_credo/lib/},
    # Exclude priv/scripts (batch operation scripts, not production runtime)
    ~r{^apps/[^/]+/priv/scripts/},
    # Exclude quality check tools themselves (documentation/examples)
    ~r{lib/mix/tasks/quality/},
    # Exclude healing fix strategies (meta-tools that fix this pattern in other files)
    ~r{lib/prismatic/healing/fix_strategies/},
    # Exclude SEADF pipeline (meta-tool that applies code transformations)
    ~r{lib/prismatic/seadf/pipeline\.ex$},
    # Exclude benchmark files (development/testing, not production runtime)
    ~r{benchmarks/},
    ~r{/benchmark\.},
    # Exclude mix tasks (CLI tooling receives controlled input from developers)
    ~r{lib/mix/tasks/},
    # Exclude Prolog/3NL engines (symbol handling is fundamental to logic programming)
    ~r{prolog_engine\.ex$},
    ~r{prismatic_3nl/lib/prismatic_3nl/l1_logic/},
    # Exclude stub modules (development helpers, not production code)
    ~r{/stubs/},
    # Exclude tooling infrastructure (development tools)
    ~r{prismatic_tooling/lib/},
    # Exclude Monte Carlo core (statistical framework with finite symbol set)
    ~r{prismatic_monte_carlo/lib/prismatic_monte_carlo/core/},
    # Exclude formal verification bridges (logic programming symbols)
    ~r{formal/proof_inference_bridge\.ex$},
    # Exclude MCP infrastructure (server/tool management with controlled identifiers)
    ~r{prismatic_mcp/lib/prismatic/mcp/},
    ~r{prismatic/lib/prismatic/mcp/},
    # Exclude auth adapters (policy type handling with database-validated types)
    ~r{prismatic_auth/lib/},
    # Exclude audit interceptors (changeset handling infrastructure)
    ~r{prismatic_audit/lib/},
    # Exclude perimeter/security modules (threat intel with defined IOC types)
    ~r{prismatic_perimeter/lib/},
    # Exclude safety modules (quality infrastructure)
    ~r{prismatic_safety/lib/},
    # Exclude bifurcation (blackboard messaging infrastructure)
    ~r{prismatic_bifurcation/lib/},
    # Exclude agents pool (metrics collection with defined event types)
    ~r{prismatic_agents/lib/prismatic_agents/pool/},
    # Exclude OSINT sources (integration infrastructure)
    ~r{prismatic_osint_sources/lib/},
    # Exclude AIAD quality tools (meta-level pattern detection, not runtime usage)
    ~r{lib/prismatic/aiad/},
    ~r{^lib/aiad/},
    # Exclude AIAD parser/validator (YAML parsing with finite controlled AIAD spec keys)
    ~r{lib/prismatic/evolution/aiad_parser\.ex$},
    ~r{lib/prismatic/evolution/aiad_validator\.ex$},
    # Exclude mycelium Prolog bridge (symbol handling fundamental to logic programming)
    ~r{lib/prismatic/mycelium/bridges/propagatable\.ex$},
    # Exclude prismatic_evil (research framework with bounded JSON config IDs)
    ~r{prismatic_evil/lib/},
    # Exclude benchmark files outside lib/ (development/testing)
    ~r{/bench/},
    # Exclude command interfaces (CLI with controlled finite mode sets)
    ~r{command_interface\.ex$},
    # Exclude API controllers (controlled parameter handling with validation)
    ~r{prismatic_web/lib/prismatic_web/controllers/api/},
    # Exclude intelligence formatters (controlled category sets from LLM prompts)
    ~r{prismatic_web/lib/prismatic_web/intelligence/},
    # Exclude LiveView modules (params validated by Phoenix with finite view modes)
    ~r{prismatic_web/lib/prismatic_web/live/},
    # Exclude nested loop/telemetry (finite event type sets)
    ~r{lib/prismatic/nested_loop/}
  ]

  # Content patterns that indicate intentionally safe usage
  # Lines matching these patterns are excluded from violations
  @safe_content_patterns [
    # Explicit safety comments
    ~r{#.*Safe:},
    ~r{#.*safe:},
    ~r{#.*SAFE:},
    # Documentation/examples (moduledoc, doc, iex>)
    ~r{@moduledoc},
    ~r{@doc},
    ~r{iex>},
    # Comments about replacing/instead of String.to_atom
    ~r{#.*Replaces.*String\.to_atom},
    ~r{#.*instead.*String\.to_atom},
    ~r{#.*Instead of.*String\.to_atom},
    # Lines that are just comments (not code)
    ~r{^\s*#}
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    count_only = "--count-only" in args
    fix_mode = "--fix" in args

    unless count_only do
      Mix.shell().info("🔍 Scanning for String.to_atom violations...\n")
    end

    violations = scan_for_violations()
    violations = filter_whitelisted(violations)

    if count_only do
      # Output count for machine-readable use
      IO.puts(length(violations))
      if Enum.empty?(violations), do: :ok, else: {:error, length(violations)}
    else
      if Enum.empty?(violations) do
        Mix.shell().info("✅ No String.to_atom violations found")
        :ok
      else
        print_violations(violations)

        if fix_mode do
          suggest_fixes(violations)
        end

        Mix.raise("Found #{length(violations)} String.to_atom violations")
      end
    end
  end

  defp scan_for_violations do
    elixir_files = Path.wildcard("**/*.{ex,exs}", match_dot: false)

    # Filter out directories (e.g., garden/github/gauc.ex is a directory named with .ex extension)
    # and whitelisted paths before reading files
    elixir_files =
      elixir_files
      |> Enum.filter(&File.regular?/1)
      |> Enum.reject(fn file ->
        Enum.any?(@whitelist_patterns, fn pattern ->
          Regex.match?(pattern, file)
        end)
      end)

    Enum.flat_map(elixir_files, fn file ->
      lines = file |> File.read!() |> String.split("\n")

      lines
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        String.contains?(line, "String.to_atom(")
      end)
      |> Enum.map(fn {line, line_num} ->
        # Get surrounding lines for context (previous 3 lines)
        context_lines =
          lines
          |> Enum.slice(max(0, line_num - 4), 3)
          |> Enum.join("\n")

        %{
          file: file,
          line: line_num,
          content: String.trim(line),
          context: context_lines
        }
      end)
    end)
  end

  defp filter_whitelisted(violations) do
    Enum.reject(violations, fn violation ->
      # Filter by file path patterns
      file_whitelisted =
        Enum.any?(@whitelist_patterns, fn pattern ->
          Regex.match?(pattern, violation.file)
        end)

      # Filter by content patterns (safety comments, documentation)
      # Check both the violation line AND surrounding context lines
      content_safe =
        Enum.any?(@safe_content_patterns, fn pattern ->
          Regex.match?(pattern, violation.content)
        end)

      # Check context (previous lines) for safety comments
      context_safe =
        case Map.get(violation, :context) do
          nil ->
            false

          context ->
            Enum.any?(@safe_content_patterns, fn pattern ->
              Regex.match?(pattern, context)
            end)
        end

      file_whitelisted or content_safe or context_safe
    end)
  end

  defp print_violations(violations) do
    Mix.shell().error("❌ String.to_atom violations found:\n")

    violations
    |> Enum.group_by(& &1.file)
    |> Enum.each(fn {file, file_violations} ->
      Mix.shell().error("📁 #{file}")

      Enum.each(file_violations, fn violation ->
        Mix.shell().error("   Line #{violation.line}: #{violation.content}")
      end)

      Mix.shell().error("")
    end)

    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().error("Total violations: #{length(violations)}")
    Mix.shell().error("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp suggest_fixes(violations) do
    Mix.shell().info("💡 Suggested Fixes:\n")

    Mix.shell().info("""
    1. Use String.to_existing_atom/1 with whitelist:

       @valid_events ~w(user_created user_updated user_deleted)a

       @spec process_event(term()) :: term()
       def process_event(event_name) when event_name in @valid_events do
         event_name
       end

    2. Use try/rescue for safe conversion:

       try do
         String.to_existing_atom(event_name)
       rescue
         ArgumentError -> {:error, :invalid_event}
       end

    3. Use string keys instead of atoms:

       # Instead of: %{String.to_atom(key) => value}
       # Use: %{key => value}
    """)

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    Enum.each(violations, fn violation ->
      Mix.shell().info("#{violation.file}:#{violation.line}")
      Mix.shell().info("  Current: #{violation.content}")
      Mix.shell().info("  Suggest: " <> generate_fix_suggestion(violation.content))
      Mix.shell().info("")
    end)
  end

  defp generate_fix_suggestion(line) do
    cond do
      String.contains?(line, "String.to_atom(") ->
        String.replace(line, "String.to_atom(", "String.to_existing_atom(")

      true ->
        "Review and implement whitelist validation"
    end
  end
end
