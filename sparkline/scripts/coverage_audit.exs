#!/usr/bin/env elixir
# Script to audit test coverage and identify gaps

defmodule CoverageAuditor do
  @moduledoc """
  Analyzes test coverage and identifies critical paths that need better testing
  """

  @critical_modules [
    "Auth",
    "Billing",
    "Payment",
    "Security",
    "Api",
    "Controller"
  ]

  @target_coverage %{
    critical: 95,
    standard: 80,
    optional: 60
  }

  def run do
    IO.puts("\n📊 Sparkline Test Coverage Audit")
    IO.puts("=" |> String.duplicate(80))

    # First, run tests with coverage
    IO.puts("\nRunning tests with coverage analysis...")
    System.cmd("mix", ["test", "--cover"], into: IO.stream(:stdio, :line))

    # Analyze coverage
    coverage_data = analyze_coverage()
    gaps = identify_gaps(coverage_data)

    print_summary(coverage_data)
    generate_report(coverage_data, gaps)
    generate_test_stubs(gaps)

    IO.puts("\n✅ Audit complete!")
    IO.puts("📄 Reports generated:")
    IO.puts("   - coverage_audit_report.md")
    IO.puts("   - test_stubs_generated/")
  end

  defp analyze_coverage do
    # Parse coverage data from mix test --cover output
    lib_files = Path.wildcard("lib/**/*.ex")
    test_files = Path.wildcard("test/**/*_test.exs")

    lib_files
    |> Enum.map(fn file ->
      module = extract_module_name(file)
      test_file = find_test_file(module, test_files)
      category = categorize_module(module)

      %{
        file: file,
        module: module,
        test_file: test_file,
        has_test: test_file != nil,
        category: category,
        target_coverage: @target_coverage[category],
        lines_of_code: count_lines(file)
      }
    end)
  end

  defp extract_module_name(file_path) do
    File.read!(file_path)
    |> String.split("\n")
    |> Enum.find(&String.starts_with?(&1, "defmodule"))
    |> case do
      nil -> Path.basename(file_path, ".ex")
      line ->
        line
        |> String.replace("defmodule ", "")
        |> String.replace(" do", "")
        |> String.trim()
    end
  end

  defp find_test_file(module, test_files) do
    module_snake = module
    |> String.split(".")
    |> List.last()
    |> Macro.underscore()

    Enum.find(test_files, fn test_file ->
      String.contains?(test_file, "#{module_snake}_test.exs")
    end)
  end

  defp categorize_module(module) do
    cond do
      Enum.any?(@critical_modules, &String.contains?(module, &1)) -> :critical
      String.contains?(module, "Web") -> :standard
      true -> :optional
    end
  end

  defp count_lines(file) do
    File.read!(file)
    |> String.split("\n")
    |> Enum.reject(&String.trim(&1) == "")
    |> Enum.reject(&String.starts_with?(String.trim(&1), "#"))
    |> length()
  end

  defp identify_gaps(coverage_data) do
    coverage_data
    |> Enum.filter(fn module ->
      !module.has_test || needs_more_coverage?(module)
    end)
    |> Enum.sort_by(& &1.category)
  end

  defp needs_more_coverage?(module) do
    # This would integrate with actual coverage data
    # For now, we flag modules without tests
    !module.has_test
  end

  defp print_summary(coverage_data) do
    total = length(coverage_data)
    with_tests = Enum.count(coverage_data, & &1.has_test)
    critical = Enum.count(coverage_data, & &1.category == :critical)
    critical_tested = coverage_data
    |> Enum.filter(& &1.category == :critical)
    |> Enum.count(& &1.has_test)

    IO.puts("\n📈 Coverage Summary:")
    IO.puts("-" |> String.duplicate(80))
    IO.puts("Total modules: #{total}")
    IO.puts("Modules with tests: #{with_tests} (#{percent(with_tests, total)}%)")
    IO.puts("Critical modules: #{critical}")
    IO.puts("Critical modules tested: #{critical_tested} (#{percent(critical_tested, critical)}%)")

    IO.puts("\n📊 By Category:")
    [:critical, :standard, :optional]
    |> Enum.each(fn category ->
      modules = Enum.filter(coverage_data, & &1.category == category)
      tested = Enum.count(modules, & &1.has_test)
      total = length(modules)

      emoji = case category do
        :critical -> "🔴"
        :standard -> "🟡"
        :optional -> "🟢"
      end

      IO.puts("#{emoji} #{String.upcase(to_string(category))}: #{tested}/#{total} modules tested (#{percent(tested, total)}%)")
    end)
  end

  defp percent(_, 0), do: 0
  defp percent(part, total), do: round(part / total * 100)

  defp generate_report(coverage_data, gaps) do
    content = """
    # Test Coverage Audit Report
    Generated: #{DateTime.utc_now() |> DateTime.to_string()}

    ## Summary
    Total Modules: #{length(coverage_data)}
    Modules with Tests: #{Enum.count(coverage_data, & &1.has_test)}
    Coverage Gaps: #{length(gaps)}

    ## Critical Gaps (Must Fix)
    #{format_gaps(gaps, :critical)}

    ## Standard Gaps (Should Fix)
    #{format_gaps(gaps, :standard)}

    ## Optional Gaps (Nice to Have)
    #{format_gaps(gaps, :optional)}

    ## Recommended Test Implementation Order

    1. **Phase 1 - Critical Path** (Before Production)
       #{format_implementation_plan(gaps, :critical)}

    2. **Phase 2 - Core Features** (Week 1)
       #{format_implementation_plan(gaps, :standard)}

    3. **Phase 3 - Full Coverage** (Week 2+)
       #{format_implementation_plan(gaps, :optional)}

    ## Test Coverage Targets

    | Category | Target | Current | Gap |
    |----------|--------|---------|-----|
    | Critical | 95% | TBD | TBD |
    | Standard | 80% | TBD | TBD |
    | Optional | 60% | TBD | TBD |

    ## Next Steps

    1. [ ] Implement tests for all critical modules
    2. [ ] Run `mix test --cover` to verify coverage
    3. [ ] Set up CI/CD coverage gates
    4. [ ] Configure coverage tracking (Codecov/Coveralls)
    """

    File.write!("coverage_audit_report.md", content)
  end

  defp format_gaps(gaps, category) do
    gaps
    |> Enum.filter(& &1.category == category)
    |> Enum.map(fn gap ->
      "- [ ] `#{gap.module}` (#{gap.lines_of_code} LOC) - #{gap.file}"
    end)
    |> Enum.join("\n")
    |> case do
      "" -> "*No gaps in this category*"
      formatted -> formatted
    end
  end

  defp format_implementation_plan(gaps, category) do
    gaps
    |> Enum.filter(& &1.category == category)
    |> Enum.take(5)
    |> Enum.map(fn gap ->
      "   - [ ] Write tests for `#{gap.module}`"
    end)
    |> Enum.join("\n")
    |> case do
      "" -> "   *No modules in this category*"
      formatted -> formatted
    end
  end

  defp generate_test_stubs(gaps) do
    File.mkdir_p!("test_stubs_generated")

    gaps
    |> Enum.each(fn gap ->
      generate_test_stub(gap)
    end)
  end

  defp generate_test_stub(gap) do
    module_parts = String.split(gap.module, ".")
    test_module = "#{gap.module}Test"

    content = """
    defmodule #{test_module} do
      use ExUnit.Case, async: true
      alias #{gap.module}

      describe "#{List.last(module_parts)}" do
        # CRITICAL: Add tests for authentication/authorization
        @tag :critical
        test "requires authentication" do
          # TODO: Implement
          assert true
        end

        # CRITICAL: Add input validation tests
        @tag :critical
        test "validates required parameters" do
          # TODO: Implement
          assert true
        end

        # CRITICAL: Add error handling tests
        @tag :critical
        test "handles errors gracefully" do
          # TODO: Implement
          assert true
        end

        # Standard functionality tests
        test "performs expected operation" do
          # TODO: Implement
          assert true
        end

        # Edge cases
        test "handles edge cases" do
          # TODO: Implement
          assert true
        end

        # Performance tests
        @tag :performance
        test "completes within acceptable time" do
          # TODO: Implement
          assert true
        end
      end
    end
    """

    filename = gap.module
    |> String.split(".")
    |> List.last()
    |> Macro.underscore()

    File.write!("test_stubs_generated/#{filename}_test.exs", content)
  end
end

# Run the audit
CoverageAuditor.run()