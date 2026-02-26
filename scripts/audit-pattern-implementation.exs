#!/usr/bin/env elixir

defmodule PatternImplementationAudit do
  @moduledoc """
  Comprehensive audit script for identifying where fool-proof operation patterns
  should be implemented across the Prismatic Platform.

  Analyzes all 115+ umbrella apps for pattern implementation opportunities.
  """

  import Enum

  def run do
    IO.puts("\n🔍 FOOL-PROOF PATTERNS IMPLEMENTATION AUDIT")
    IO.puts("=" |> String.duplicate(60))
    IO.puts("Analyzing #{count_apps()} umbrella applications...")

    audit_results = %{
      defensive_service_calls: audit_defensive_service_calls(),
      multi_mode_startup: audit_multi_mode_startup(),
      secret_validation: audit_secret_validation(),
      idempotent_starts: audit_idempotent_starts(),
      ets_pre_init: audit_ets_pre_init(),
      content_diff: audit_content_diff()
    }

    generate_report(audit_results)
    generate_priority_matrix(audit_results)
    generate_implementation_plan(audit_results)
  end

  # Audit functions for each pattern

  defp audit_defensive_service_calls do
    IO.puts("\n1. 🛡️  DEFENSIVE SERVICE CALL PATTERN")

    risky_calls = []

    # Find Process.whereis calls without timeout protection
    risky_calls = risky_calls ++ find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/Process\.whereis\([^)]+\)/,
      "Process.whereis without defensive wrapper"
    )

    # Find direct GenServer.call without timeout
    risky_calls = risky_calls ++ find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/GenServer\.call\([^,]+\)(?!\s*,\s*\d+)/,
      "GenServer.call without explicit timeout"
    )

    # Find Task.async without Task.yield
    risky_calls = risky_calls ++ find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/Task\.async\([^)]+\)(?![^}]*Task\.yield)/,
      "Task.async without Task.yield"
    )

    %{
      total_files_scanned: count_elixir_files(),
      risky_patterns: risky_calls,
      priority: calculate_priority(risky_calls),
      implementation_effort: estimate_effort(length(risky_calls))
    }
  end

  defp audit_multi_mode_startup do
    IO.puts("\n2. 🚀 MULTI-MODE STARTUP PATTERN")

    _apps_needing_modes = []

    # Find Application.start/2 implementations
    apps_with_start = find_pattern(
      "apps/*/lib/*/application.ex",
      ~r/def start\(_type, _args\)/,
      "Application with start/2"
    )

    # Find hardcoded children lists
    hardcoded_children = find_pattern(
      "apps/*/lib/*/application.ex",
      ~r/children = \[/,
      "Hardcoded children list"
    )

    # Find environment-dependent logic
    env_dependent = find_pattern(
      "apps/*/lib/*/application.ex",
      ~r/Mix\.env\(\)/,
      "Environment-dependent startup logic"
    )

    %{
      applications_with_start: length(apps_with_start),
      hardcoded_children: length(hardcoded_children),
      env_dependent: length(env_dependent),
      apps_needing_modes: calculate_apps_needing_modes(),
      priority: :high,
      implementation_effort: :medium
    }
  end

  defp audit_secret_validation do
    IO.puts("\n3. 🔐 SECRET VALIDATION PATTERN")

    # Find System.get_env calls without validation
    unvalidated_env = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/System\.get_env\("[^"]+"\)(?!\s*\|\|)/,
      "Unvalidated environment variable access"
    )

    # Find Application.get_env without defaults
    unvalidated_app_env = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/Application\.get_env\([^,]+\)$/m,
      "Application env without default"
    )

    # Find config access in application start
    config_in_start = find_pattern(
      "apps/*/lib/*/application.ex",
      ~r/(System\.get_env|Application\.get_env)/,
      "Config access in Application.start/2"
    )

    %{
      unvalidated_env_vars: length(unvalidated_env),
      unvalidated_app_env: length(unvalidated_app_env),
      config_in_start: length(config_in_start),
      priority: :critical,
      implementation_effort: :low
    }
  end

  defp audit_idempotent_starts do
    IO.puts("\n4. 🔄 IDEMPOTENT START PATTERN")

    # Find start_link calls without error handling
    unsafe_starts = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/\.start_link\([^)]*\)(?!\s*case|\s*with|\s*\|>)/,
      "start_link without proper error handling"
    )

    # Find Supervisor.start_child without error handling
    unsafe_supervisor_starts = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/Supervisor\.start_child\([^)]+\)(?!\s*case|\s*with)/,
      "Supervisor.start_child without error handling"
    )

    # Find shared infrastructure starts
    shared_starts = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/(Registry|PubSub|ETS).*start_link/,
      "Shared infrastructure start"
    )

    %{
      unsafe_starts: length(unsafe_starts),
      unsafe_supervisor_starts: length(unsafe_supervisor_starts),
      shared_starts: length(shared_starts),
      priority: :high,
      implementation_effort: :medium
    }
  end

  defp audit_ets_pre_init do
    IO.puts("\n5. 📊 ETS PRE-INITIALIZATION PATTERN")

    # Find :ets.new calls
    ets_new_calls = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/:ets\.new\(/,
      "ETS table creation"
    )

    # Find :ets.lookup calls in init/1
    ets_in_init = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/def init.*:ets\.(lookup|insert|select)/,
      "ETS access in init/1"
    )

    # Find application.ex files with children
    apps_with_children = find_pattern(
      "apps/*/lib/*/application.ex",
      ~r/children = \[/,
      "Apps with supervised children"
    )

    %{
      ets_tables_created: length(ets_new_calls),
      ets_access_in_init: length(ets_in_init),
      apps_with_children: length(apps_with_children),
      priority: :medium,
      implementation_effort: :low
    }
  end

  defp audit_content_diff do
    IO.puts("\n6. 🔍 CONTENT DIFF DETECTION PATTERN")

    # Find periodic data processing
    periodic_processing = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/(Process\.send_after|:timer\.|schedule_work|handle_info.*:fetch)/,
      "Periodic processing pattern"
    )

    # Find external data fetching
    external_fetching = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/(HTTPoison|Tesla|Finch|Req)\.(get|post|request)/,
      "External data fetching"
    )

    # Find database upsert operations
    upsert_operations = find_pattern(
      "apps/*/lib/**/*.ex",
      ~r/(Repo\.(insert|update)|upsert)/,
      "Database upsert operations"
    )

    %{
      periodic_processing: length(periodic_processing),
      external_fetching: length(external_fetching),
      upsert_operations: length(upsert_operations),
      priority: :medium,
      implementation_effort: :high
    }
  end

  # Utility functions

  defp find_pattern(path_pattern, regex, description) do
    try do
      files = Path.wildcard(path_pattern)

      files
      |> map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            matches = Regex.scan(regex, content, return: :index)
            case matches do
              [] -> nil
              _ -> %{
                file: file,
                description: description,
                matches: length(matches),
                sample: extract_sample(content, regex)
              }
            end
          {:error, _} -> nil
        end
      end)
      |> filter(& &1)
    rescue
      _ -> []
    end
  end

  defp extract_sample(content, regex) do
    case Regex.run(regex, content, return: :binary) do
      [match | _] -> String.slice(match, 0, 80) <> "..."
      _ -> "No match"
    end
  end

  defp count_apps do
    case System.cmd("find", ["apps", "-maxdepth", "1", "-type", "d"]) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> filter(&(&1 != "" and &1 != "apps"))
        |> length()
      _ -> 0
    end
  end

  defp count_elixir_files do
    case System.cmd("find", ["apps", "-name", "*.ex", "-type", "f"]) do
      {output, 0} ->
        output
        |> String.split("\n")
        |> filter(&(&1 != ""))
        |> length()
      _ -> 0
    end
  end

  defp calculate_priority(risky_calls) when length(risky_calls) > 50, do: :critical
  defp calculate_priority(risky_calls) when length(risky_calls) > 20, do: :high
  defp calculate_priority(risky_calls) when length(risky_calls) > 5, do: :medium
  defp calculate_priority(_), do: :low

  defp estimate_effort(count) when count > 100, do: :very_high
  defp estimate_effort(count) when count > 50, do: :high
  defp estimate_effort(count) when count > 20, do: :medium
  defp estimate_effort(count) when count > 5, do: :low
  defp estimate_effort(_), do: :very_low

  defp calculate_apps_needing_modes do
    # Heuristic: apps with external dependencies or configuration complexity
    complex_apps = find_pattern(
      "apps/*/mix.exs",
      ~r/(Phoenix|Ecto|Tesla|HTTPoison)/,
      "Apps with external dependencies"
    )
    length(complex_apps)
  end

  # Report generation

  defp generate_report(audit_results) do
    IO.puts("\n📊 AUDIT SUMMARY")
    IO.puts("=" |> String.duplicate(40))

    total_issues = audit_results
    |> Map.values()
    |> map(fn
      %{risky_patterns: patterns} -> length(patterns)
      %{unsafe_starts: unsafe} -> unsafe
      %{unvalidated_env_vars: unvalidated} -> unvalidated
      %{ets_tables_created: tables} -> tables
      %{periodic_processing: periodic} -> periodic
      _ -> 0
    end)
    |> sum()

    IO.puts("Total Issues Found: #{total_issues}")
    IO.puts("Platform Reliability Score: #{calculate_reliability_score(total_issues)}/100")

    each(audit_results, fn {pattern, results} ->
      IO.puts("\n#{format_pattern_name(pattern)}:")
      format_pattern_results(results)
    end)
  end

  defp generate_priority_matrix(audit_results) do
    IO.puts("\n🎯 IMPLEMENTATION PRIORITY MATRIX")
    IO.puts("=" |> String.duplicate(40))

    critical_patterns = audit_results
    |> filter(fn {_pattern, %{priority: priority}} -> priority == :critical end)
    |> map(fn {pattern, _} -> pattern end)

    high_patterns = audit_results
    |> filter(fn {_pattern, %{priority: priority}} -> priority == :high end)
    |> map(fn {pattern, _} -> pattern end)

    IO.puts("🔴 CRITICAL (Implement First):")
    each(critical_patterns, &IO.puts("   • #{format_pattern_name(&1)}"))

    IO.puts("\n🟠 HIGH (Implement Next):")
    each(high_patterns, &IO.puts("   • #{format_pattern_name(&1)}"))
  end

  defp generate_implementation_plan(_audit_results) do
    IO.puts("\n📋 IMPLEMENTATION PLAN")
    IO.puts("=" |> String.duplicate(40))

    IO.puts("\nPHASE 1 (Week 1-2): Critical Foundations")
    IO.puts("• Deploy PrismaticPatterns to all apps")
    IO.puts("• Implement SecretValidation in production apps")
    IO.puts("• Add ETSPreInit to apps with ETS tables")

    IO.puts("\nPHASE 2 (Week 3-4): High-Risk Mitigations")
    IO.puts("• Replace risky service calls with SafeCall")
    IO.puts("• Implement IdempotentStart for shared services")
    IO.puts("• Add MultiModeStartup to complex applications")

    IO.puts("\nPHASE 3 (Week 5-6): Optimization")
    IO.puts("• Deploy ContentDiff in periodic pipelines")
    IO.puts("• Performance testing and optimization")
    IO.puts("• Documentation and team training")

    IO.puts("\nNEXT STEPS:")
    IO.puts("1. Run: mix deps.get && mix compile")
    IO.puts("2. Update deps.ex with {:prismatic_patterns, in_umbrella: true}")
    IO.puts("3. Start with apps/prismatic_web/lib/prismatic_web/application.ex")
    IO.puts("4. Use mix quality.gates to verify pattern implementation")
  end

  defp format_pattern_name(pattern) do
    pattern
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.upcase()
  end

  defp format_pattern_results(results) do
    case results do
      %{risky_patterns: patterns, priority: priority} ->
        IO.puts("   Risky patterns: #{length(patterns)}")
        IO.puts("   Priority: #{priority}")

      %{applications_with_start: apps, priority: priority} ->
        IO.puts("   Apps with start/2: #{apps}")
        IO.puts("   Priority: #{priority}")

      %{unvalidated_env_vars: env_vars, priority: priority} ->
        IO.puts("   Unvalidated env vars: #{env_vars}")
        IO.puts("   Priority: #{priority}")

      %{unsafe_starts: starts, priority: priority} ->
        IO.puts("   Unsafe starts: #{starts}")
        IO.puts("   Priority: #{priority}")

      %{ets_tables_created: tables, priority: priority} ->
        IO.puts("   ETS tables: #{tables}")
        IO.puts("   Priority: #{priority}")

      %{periodic_processing: periodic, priority: priority} ->
        IO.puts("   Periodic processes: #{periodic}")
        IO.puts("   Priority: #{priority}")

      _ ->
        IO.puts("   Pattern analysis incomplete")
    end
  end

  defp calculate_reliability_score(total_issues) do
    # Higher issues = lower reliability score
    base_score = 100
    penalty_per_issue = 0.5
    Kernel.max(0, round(base_score - (total_issues * penalty_per_issue)))
  end
end

# Run the audit
PatternImplementationAudit.run()