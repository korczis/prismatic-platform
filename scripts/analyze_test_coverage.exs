#!/usr/bin/env elixir

Mix.install([
  {:jason, "~> 1.4"},
  {:table_rex, "~> 3.1"}
])

defmodule CoverageAnalyzer do
  @moduledoc """
  Comprehensive test coverage analysis for Prismatic Platform.

  Analyzes all 172 umbrella apps to identify coverage gaps and generate
  actionable remediation plans following NMND doctrine.
  """

  def run do
    IO.puts("🔍 STARTING COMPREHENSIVE TEST COVERAGE ANALYSIS")
    IO.puts("📊 Platform: #{get_platform_stats()}")
    IO.puts("⚡ Following NMND Doctrine: NO MERCY, NO DOUBTS + NO WAY BACK")
    IO.puts("")

    apps = discover_apps()
    IO.puts("📦 Found #{length(apps)} umbrella apps")

    results = apps
    |> Enum.map(&analyze_app/1)
    |> Enum.sort_by(& &1.priority, :desc)

    generate_summary_report(results)
    generate_detailed_reports(results)
    generate_remediation_plan(results)

    IO.puts("\n✅ Analysis complete. Check generated reports for detailed findings.")
  end

  defp get_platform_stats do
    case File.read("CLAUDE.md") do
      {:ok, content} ->
        cond do
          String.contains?(content, "172 apps") -> "172 apps, ~2.8M LOC"
          String.contains?(content, "135 apps") -> "135 apps, ~2.8M LOC"
          true -> "Multiple apps, Large codebase"
        end
      _ -> "Platform stats unavailable"
    end
  end

  defp discover_apps do
    "apps"
    |> File.ls!()
    |> Enum.map(&Path.join("apps", &1))
    |> Enum.filter(&File.dir?/1)
    |> Enum.filter(fn path ->
      File.exists?(Path.join(path, "mix.exs"))
    end)
    |> Enum.sort()
  end

  defp analyze_app(app_path) do
    app_name = Path.basename(app_path)

    IO.write("Analyzing #{app_name}... ")

    analysis = %{
      app_name: app_name,
      app_path: app_path,
      lib_files: count_lib_files(app_path),
      test_files: count_test_files(app_path),
      has_coverage_config: has_coverage_config?(app_path),
      has_quality_config: has_quality_config?(app_path),
      critical_modules: find_critical_modules(app_path),
      missing_tests: find_missing_tests(app_path),
      nmnd_compliance: check_nmnd_compliance(app_path),
      priority: calculate_priority(app_path)
    }

    IO.puts("✓")
    analysis
  end

  defp count_lib_files(app_path) do
    lib_path = Path.join(app_path, "lib")
    if File.exists?(lib_path) do
      count_elixir_files(lib_path)
    else
      0
    end
  end

  defp count_test_files(app_path) do
    test_path = Path.join(app_path, "test")
    if File.exists?(test_path) do
      count_elixir_files(test_path)
    else
      0
    end
  end

  defp count_elixir_files(path) do
    Path.wildcard(Path.join(path, "**/*.ex"))
    |> length()
  end

  defp has_coverage_config?(app_path) do
    mix_exs = Path.join(app_path, "mix.exs")
    case File.read(mix_exs) do
      {:ok, content} ->
        String.contains?(content, "test_coverage:") or
        String.contains?(content, "excoveralls") or
        String.contains?(content, "minimum_coverage")
      _ -> false
    end
  end

  defp has_quality_config?(app_path) do
    mix_exs = Path.join(app_path, "mix.exs")
    case File.read(mix_exs) do
      {:ok, content} ->
        String.contains?(content, "dialyxir") and
        String.contains?(content, "credo") and
        String.contains?(content, "warnings_as_errors")
      _ -> false
    end
  end

  defp find_critical_modules(app_path) do
    lib_path = Path.join(app_path, "lib")
    if File.exists?(lib_path) do
      Path.wildcard(Path.join(lib_path, "**/*.ex"))
      |> Enum.map(&extract_module_name/1)
      |> Enum.filter(&is_critical_module?/1)
    else
      []
    end
  end

  defp extract_module_name(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case Regex.run(~r/defmodule\s+([A-Za-z0-9_.]+)/, content) do
          [_, module_name] -> module_name
          _ -> nil
        end
      _ -> nil
    end
  end

  defp is_critical_module?(module_name) when is_binary(module_name) do
    critical_patterns = [
      "Controller", "GenServer", "Supervisor", "Application",
      "Registry", "Engine", "API", "Router", "Live", "Channel"
    ]

    Enum.any?(critical_patterns, &String.contains?(module_name, &1))
  end
  defp is_critical_module?(_), do: false

  defp find_missing_tests(app_path) do
    lib_files = if File.exists?(Path.join(app_path, "lib")) do
      Path.wildcard(Path.join([app_path, "lib", "**/*.ex"]))
    else
      []
    end

    test_files = if File.exists?(Path.join(app_path, "test")) do
      Path.wildcard(Path.join([app_path, "test", "**/*.ex"]))
      |> Enum.map(&Path.basename/1)
      |> Enum.map(&String.replace(&1, "_test.ex", ".ex"))
      |> MapSet.new()
    else
      MapSet.new()
    end

    lib_files
    |> Enum.map(&Path.basename/1)
    |> Enum.filter(fn file -> not MapSet.member?(test_files, file) end)
    |> Enum.reject(&String.starts_with?(&1, "."))
  end

  defp check_nmnd_compliance(app_path) do
    lib_path = Path.join(app_path, "lib")
    violations = []

    violations = if File.exists?(lib_path) do
      Path.wildcard(Path.join(lib_path, "**/*.ex"))
      |> Enum.flat_map(&check_file_nmnd_compliance/1)
      |> Kernel.++(violations)
    else
      violations
    end

    %{
      violations: violations,
      compliant: length(violations) == 0
    }
  end

  defp check_file_nmnd_compliance(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        violations = []

        violations = if String.contains?(content, "TODO") do
          ["TODO found in lib/" | violations]
        else
          violations
        end

        violations = if String.contains?(content, "FIXME") do
          ["FIXME found in lib/" | violations]
        else
          violations
        end

        violations = if String.contains?(content, "stub") do
          ["stub found in lib/" | violations]
        else
          violations
        end

        violations = if Regex.match?(~r/def\s+\w+.*do\s*:ok\s*end/, content) do
          ["Placeholder function found" | violations]
        else
          violations
        end

        violations
      _ -> []
    end
  end

  defp calculate_priority(app_path) do
    app_name = Path.basename(app_path)

    # High priority apps
    high_priority = [
      "prismatic", "prismatic_web", "prismatic_api", "prismatic_academy",
      "prismatic_agents", "prismatic_storage_core", "prismatic_osint_core",
      "prismatic_mcp", "prismatic_claude"
    ]

    # Medium priority apps
    medium_priority = [
      "prismatic_storage_ecto", "prismatic_storage_ets", "prismatic_blackboard",
      "prismatic_perimeter", "prismatic_hawkeye", "sparkline"
    ]

    cond do
      app_name in high_priority -> 10
      app_name in medium_priority -> 7
      String.contains?(app_name, "storage") -> 6
      String.contains?(app_name, "web") -> 5
      String.contains?(app_name, "api") -> 4
      true -> 3
    end
  end

  defp generate_summary_report(results) do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("📊 COVERAGE ANALYSIS SUMMARY REPORT")
    IO.puts(String.duplicate("=", 80))

    total_apps = length(results)
    apps_with_coverage = Enum.count(results, & &1.has_coverage_config)
    apps_with_quality = Enum.count(results, & &1.has_quality_config)
    apps_nmnd_compliant = Enum.count(results, & &1.nmnd_compliance.compliant)

    total_lib_files = Enum.sum(Enum.map(results, & &1.lib_files))
    total_test_files = Enum.sum(Enum.map(results, & &1.test_files))
    total_missing_tests = Enum.sum(Enum.map(results, &length(&1.missing_tests)))

    IO.puts("📈 Platform Statistics:")
    IO.puts("   • Total Apps: #{total_apps}")
    IO.puts("   • Total Lib Files: #{total_lib_files}")
    IO.puts("   • Total Test Files: #{total_test_files}")
    IO.puts("   • Missing Tests: #{total_missing_tests}")
    IO.puts("")

    IO.puts("🎯 Coverage Configuration:")
    IO.puts("   • Apps with Coverage Config: #{apps_with_coverage}/#{total_apps} (#{Float.round(apps_with_coverage/total_apps*100, 1)}%)")
    IO.puts("   • Apps with Quality Config: #{apps_with_quality}/#{total_apps} (#{Float.round(apps_with_quality/total_apps*100, 1)}%)")
    IO.puts("   • NMND Compliant Apps: #{apps_nmnd_compliant}/#{total_apps} (#{Float.round(apps_nmnd_compliant/total_apps*100, 1)}%)")
    IO.puts("")

    if total_lib_files > 0 do
      test_ratio = total_test_files / total_lib_files
      IO.puts("📊 Test Coverage Ratio: #{Float.round(test_ratio, 2)} (tests per lib file)")

      case test_ratio do
        ratio when ratio >= 1.0 -> IO.puts("   ✅ EXCELLENT: Strong test coverage")
        ratio when ratio >= 0.7 -> IO.puts("   ⚠️  GOOD: Adequate test coverage")
        ratio when ratio >= 0.5 -> IO.puts("   ⚠️  MODERATE: Room for improvement")
        _ -> IO.puts("   ❌ CRITICAL: Severe test coverage gaps")
      end
    end

    IO.puts("")
  end

  defp generate_detailed_reports(results) do
    IO.puts("🔍 DETAILED COVERAGE ANALYSIS")
    IO.puts(String.duplicate("-", 80))

    # Group by priority
    high_priority = Enum.filter(results, &(&1.priority >= 8))
    medium_priority = Enum.filter(results, &(&1.priority >= 5 and &1.priority < 8))
    low_priority = Enum.filter(results, &(&1.priority < 5))

    generate_priority_report("HIGH PRIORITY APPS", high_priority)
    generate_priority_report("MEDIUM PRIORITY APPS", medium_priority)
    generate_priority_report("LOW PRIORITY APPS", low_priority)

    # Critical issues
    critical_apps = Enum.filter(results, fn app ->
      app.lib_files > 10 and (length(app.missing_tests) / max(app.lib_files, 1)) > 0.5
    end)

    if length(critical_apps) > 0 do
      IO.puts("\n🚨 CRITICAL COVERAGE GAPS (>50% missing tests)")
      IO.puts(String.duplicate("-", 60))

      Enum.each(critical_apps, fn app ->
        missing_percentage = Float.round(length(app.missing_tests) / app.lib_files * 100, 1)
        IO.puts("   • #{app.app_name}: #{missing_percentage}% missing (#{length(app.missing_tests)}/#{app.lib_files})")
      end)
    end
  end

  defp generate_priority_report(title, apps) do
    if length(apps) > 0 do
      IO.puts("\n#{title} (#{length(apps)} apps)")
      IO.puts(String.duplicate("-", 40))

      Enum.each(apps, fn app ->
        coverage_icon = if app.has_coverage_config, do: "✅", else: "❌"
        quality_icon = if app.has_quality_config, do: "✅", else: "❌"
        nmnd_icon = if app.nmnd_compliance.compliant, do: "✅", else: "⚠️"

        missing_count = length(app.missing_tests)
        missing_text = if missing_count > 0, do: "#{missing_count} missing", else: "complete"

        IO.puts("   #{coverage_icon}#{quality_icon}#{nmnd_icon} #{app.app_name}")
        IO.puts("      Files: #{app.lib_files} lib, #{app.test_files} test (#{missing_text})")

        if not app.nmnd_compliance.compliant do
          IO.puts("      NMND Violations: #{Enum.join(app.nmnd_compliance.violations, ", ")}")
        end

        IO.puts("")
      end)
    end
  end

  defp generate_remediation_plan(results) do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("🛠️  REMEDIATION PLAN - NMND COMPLIANCE ROADMAP")
    IO.puts(String.duplicate("=", 80))

    critical_apps = Enum.filter(results, fn app ->
      app.priority >= 8 and (not app.has_coverage_config or length(app.missing_tests) > 5)
    end)

    moderate_apps = Enum.filter(results, fn app ->
      app.priority >= 5 and app.priority < 8 and (not app.has_coverage_config or length(app.missing_tests) > 2)
    end)

    IO.puts("PHASE 1: CRITICAL APPS (High Priority, Major Gaps)")
    IO.puts("Target: 100% coverage on core business logic")
    IO.puts("")

    Enum.each(critical_apps, fn app ->
      IO.puts("□ #{app.app_name}")

      unless app.has_coverage_config do
        IO.puts("  - Add coverage configuration (minimum_coverage: 100)")
      end

      unless app.has_quality_config do
        IO.puts("  - Add quality gates (dialyzer, credo, warnings_as_errors)")
      end

      if length(app.missing_tests) > 0 do
        IO.puts("  - Create #{length(app.missing_tests)} missing test files")

        # Show first few missing tests as examples
        app.missing_tests
        |> Enum.take(3)
        |> Enum.each(fn file ->
          test_name = String.replace(file, ".ex", "_test.ex")
          IO.puts("    • #{test_name}")
        end)

        if length(app.missing_tests) > 3 do
          IO.puts("    • ... and #{length(app.missing_tests) - 3} more")
        end
      end

      unless app.nmnd_compliance.compliant do
        IO.puts("  - Fix NMND violations: #{Enum.join(app.nmnd_compliance.violations, ", ")}")
      end

      IO.puts("")
    end)

    IO.puts("PHASE 2: MODERATE PRIORITY APPS")
    IO.puts("Target: 95% coverage, comprehensive test suites")
    IO.puts("")

    Enum.each(moderate_apps, fn app ->
      IO.puts("□ #{app.app_name} (#{length(app.missing_tests)} missing tests)")
    end)

    IO.puts("\nPHASE 3: ENFORCEMENT AUTOMATION")
    IO.puts("□ Update all mix.exs files with 100% coverage requirement")
    IO.puts("□ Add pre-commit hooks for coverage validation")
    IO.puts("□ Configure CI/CD pipeline to reject < 100% coverage")
    IO.puts("□ Implement coverage regression prevention")

    IO.puts("\nESTIMATED EFFORT:")
    total_missing = Enum.sum(Enum.map(results, &length(&1.missing_tests)))
    IO.puts("• #{total_missing} test files to create")
    IO.puts("• ~#{total_missing * 3} hours of test development")
    IO.puts("• ~#{length(critical_apps) + length(moderate_apps)} apps to update")

    IO.puts("\nSUCCESS METRICS:")
    IO.puts("• 100% test coverage across all lib/ code")
    IO.puts("• Zero NMND violations")
    IO.puts("• All apps with quality gates enabled")
    IO.puts("• Automated enforcement in CI/CD")
  end
end

# Run the analysis
CoverageAnalyzer.run()