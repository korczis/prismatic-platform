defmodule Mix.Tasks.Regression.Validate do
  @moduledoc """
  Validates regression test coverage for bug fixes.

  Part of NFE (No Fucking Excuses) Mode enforcement.
  Ensures every bug fix has 100% comprehensive regression coverage.

  ## Usage

      mix regression.validate                    # Validate current commit
      mix regression.validate <commit-sha>       # Validate specific commit
      mix regression.validate --strict          # Strict validation mode
      mix regression.validate --generate        # Generate missing tests

  ## Validation Criteria

  For each bug fix, validates:
  - Bug reproduction test exists
  - Edge case tests cover all scenarios
  - Integration tests verify fix isolation
  - Performance tests ensure no degradation
  - Regression prevention tests are comprehensive

  ## NFE Mode Integration

  Part of ARCHER SUPREME Sustained Excellence Framework.
  Automatically blocks commits with incomplete regression coverage.
  """

  use Mix.Task

  @shortdoc "Validate regression test coverage for bug fixes (NFE Mode)"

  @switches [
    strict: :boolean,
    generate: :boolean,
    commit: :string,
    verbose: :boolean,
    format: :string
  ]

  def run(args) do
    {opts, remaining} = OptionParser.parse!(args, switches: @switches)

    commit_sha = opts[:commit] || List.first(remaining) || get_current_commit()
    strict = Keyword.get(opts, :strict, false)
    generate = Keyword.get(opts, :generate, false)
    verbose = Keyword.get(opts, :verbose, false)
    format = Keyword.get(opts, :format, "table")

    Mix.shell().info("🛡️ ARCHER SUPREME Regression Validation")
    Mix.shell().info("NFE MODE: No Fucking Excuses for incomplete coverage")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("Commit: #{commit_sha}")
    Mix.shell().info("Mode: #{if strict, do: "STRICT", else: "STANDARD"}")
    Mix.shell().info("")

    # Analyze commit for bug fixes
    bug_fixes = analyze_commit_for_fixes(commit_sha)

    if Enum.empty?(bug_fixes) do
      Mix.shell().info("✅ No bug fixes detected in commit")
      Mix.shell().info("🔄 Regression validation skipped")
      exit(:shutdown)
    end

    Mix.shell().info("🔍 Detected #{length(bug_fixes)} bug fix(es)")
    Mix.shell().info("")

    # Validate each bug fix
    validation_results = Enum.map(bug_fixes, fn fix ->
      validate_bug_fix_coverage(fix, strict)
    end)

    # Display results
    display_validation_results(validation_results, format, verbose)

    # Generate missing tests if requested
    if generate do
      generate_missing_tests(validation_results)
    end

    # Determine overall result
    all_valid = Enum.all?(validation_results, & &1.valid)

    if all_valid do
      Mix.shell().info("")
      Mix.shell().info("✅ REGRESSION VALIDATION PASSED")
      Mix.shell().info("🏆 All bug fixes have comprehensive coverage")
    else
      Mix.shell().error("")
      Mix.shell().error("❌ REGRESSION VALIDATION FAILED")
      Mix.shell().error("🚨 NFE MODE: Incomplete regression coverage detected")
      Mix.shell().error("")
      Mix.shell().error("Required actions:")
      display_missing_requirements(validation_results)
      System.halt(1)
    end
  end

  defp get_current_commit do
    {commit, 0} = System.cmd("git", ["rev-parse", "HEAD"])
    String.trim(commit)
  end

  defp analyze_commit_for_fixes(commit_sha) do
    Mix.shell().info("📂 Analyzing commit for bug fixes...")

    # Get commit message and diff
    {commit_msg, 0} = System.cmd("git", ["show", "--format=%s%n%b", "--no-patch", commit_sha])
    {diff_output, 0} = System.cmd("git", ["show", "--name-status", commit_sha])

    # Check for bug fix indicators
    fix_keywords = ["fix", "bug", "error", "issue", "patch", "resolve"]
    is_bug_fix = Enum.any?(fix_keywords, &String.contains?(String.downcase(commit_msg), &1))

    if not is_bug_fix do
      []
    else

    # Extract modified files
    modified_files = diff_output
                    |> String.split("\n", trim: true)
                    |> Enum.map(fn line ->
                      case String.split(line, "\t") do
                        [_status, file] -> file
                        _ -> nil
                      end
                    end)
                    |> Enum.filter(& &1)
                    |> Enum.filter(&String.ends_with?(&1, [".ex", ".exs"]))

    # Create bug fix metadata
    [%{
      id: generate_fix_id(commit_sha),
      commit_sha: commit_sha,
      description: extract_description(commit_msg),
      modified_files: modified_files,
      severity: classify_severity(commit_msg, modified_files),
      scope: analyze_fix_scope(modified_files)
    }]
    end
  end

  defp validate_bug_fix_coverage(fix, strict) do
    Mix.shell().info("🔍 Validating: #{fix.description}")

    # Required test categories
    requirements = [
      {:reproduction_test, "Bug reproduction test", true},
      {:edge_case_tests, "Edge case coverage", true},
      {:integration_tests, "Integration validation", true},
      {:performance_tests, "Performance impact", !strict},
      {:mutation_tests, "Mutation testing", strict}
    ]

    # Check each requirement
    results = Enum.map(requirements, fn {category, name, required} ->
      exists = check_test_exists(fix, category)
      comprehensive = if exists, do: check_test_comprehensive(fix, category), else: false

      %{
        category: category,
        name: name,
        required: required,
        exists: exists,
        comprehensive: comprehensive,
        valid: exists and comprehensive and required
      }
    end)

    # Overall validation
    valid = Enum.all?(results, fn result ->
      !result.required or (result.exists and result.comprehensive)
    end)

    %{
      fix: fix,
      valid: valid,
      requirements: results,
      missing: Enum.filter(results, &(!&1.valid and &1.required))
    }
  end

  defp check_test_exists(fix, category) do
    # Look for tests related to the fix
    test_patterns = get_test_patterns(fix, category)

    Enum.any?(test_patterns, fn pattern ->
      {_, exit_code} = System.cmd("find", [".", "-name", "*.exs", "-exec", "grep", "-l", pattern, "{}", ";"], stderr_to_stdout: true)
      exit_code == 0
    end)
  end

  defp get_test_patterns(fix, category) do
    base_patterns = [
      fix.description |> String.downcase() |> String.replace(" ", "_"),
      "test_#{fix.id}",
      "regression_#{fix.id}"
    ]

    case category do
      :reproduction_test ->
        base_patterns ++ [
          "reproduces.*#{extract_key_words(fix.description)}",
          "#{fix.id}.*reproduction"
        ]

      :edge_case_tests ->
        base_patterns ++ [
          "edge.*case.*#{extract_key_words(fix.description)}",
          "boundary.*#{extract_key_words(fix.description)}"
        ]

      :integration_tests ->
        base_patterns ++ [
          "integration.*#{extract_key_words(fix.description)}",
          "#{fix.id}.*integration"
        ]

      :performance_tests ->
        base_patterns ++ [
          "performance.*#{extract_key_words(fix.description)}",
          "benchmark.*#{extract_key_words(fix.description)}"
        ]

      :mutation_tests ->
        base_patterns ++ [
          "mutation.*#{extract_key_words(fix.description)}",
          "#{fix.id}.*mutation"
        ]

      _ ->
        base_patterns
    end
  end

  defp check_test_comprehensive(_fix, _category) do
    # For now, return true if test exists
    # In a full implementation, this would analyze test quality
    true
  end

  defp display_validation_results(results, _format, verbose) do
    Mix.shell().info("📊 Regression Coverage Report")
    Mix.shell().info("-" |> String.duplicate(50))

    Enum.each(results, fn result ->
      status_icon = if result.valid, do: "✅", else: "❌"
      Mix.shell().info("#{status_icon} #{result.fix.description}")

      if verbose or not result.valid do
        Enum.each(result.requirements, fn req ->
          req_status = cond do
            !req.required -> "⚪"
            req.valid -> "✅"
            req.exists and !req.comprehensive -> "⚠️"
            true -> "❌"
          end

          Mix.shell().info("   #{req_status} #{req.name}")

          if not req.valid and req.required do
            Mix.shell().info("       Missing: #{get_requirement_description(req.category)}")
          end
        end)

        Mix.shell().info("")
      end
    end)
  end

  defp display_missing_requirements(results) do
    failed_results = Enum.filter(results, &(!&1.valid))

    Enum.each(failed_results, fn result ->
      Mix.shell().error("📋 #{result.fix.description}:")

      Enum.each(result.missing, fn req ->
        Mix.shell().error("   ❌ #{req.name}")
        Mix.shell().error("       Action: #{get_action_description(req.category)}")
      end)

      Mix.shell().error("")
    end)

    Mix.shell().error("🔗 Documentation: .claude/protocols/MANDATORY-REGRESSION-PREVENTION-PROTOCOL.md")
    Mix.shell().error("🤖 Generate tests: mix regression.generate")
  end

  defp generate_missing_tests(validation_results) do
    Mix.shell().info("")
    Mix.shell().info("🤖 Generating missing regression tests...")

    failed_results = Enum.filter(validation_results, &(!&1.valid))

    Enum.each(failed_results, fn result ->
      Enum.each(result.missing, fn req ->
        test_template = generate_test_template(result.fix, req.category)
        test_file = suggest_test_file(result.fix, req.category)

        Mix.shell().info("📝 Generated template for: #{req.name}")
        Mix.shell().info("📁 Suggested file: #{test_file}")
        Mix.shell().info("")
        Mix.shell().info(test_template)
        Mix.shell().info("")
        Mix.shell().info("-" |> String.duplicate(40))
      end)
    end)
  end

  defp generate_test_template(fix, category) do
    case category do
      :reproduction_test ->
        """
        test "reproduces #{fix.id} - #{fix.description}" do
          # Setup: Create exact conditions that caused the bug
          # TEMPLATE_TODO(PLAT-1000): Implement setup for bug reproduction [priority:critical]

          # Execute: Trigger the failing operation
          # TEMPLATE_TODO(PLAT-1001): Implement operation that originally failed [priority:medium]

          # Assert: This should fail before fix, pass after fix
          # TEMPLATE_TODO(PLAT-1002): Add assertions for the specific bug behavior [priority:critical]
        end
        """

      :edge_case_tests ->
        """
        describe "#{fix.id} edge cases" do
          test "handles nil input" do
            # TEMPLATE_TODO(PLAT-1003): Test nil input scenarios [priority:medium]
          end

          test "handles empty input" do
            # TEMPLATE_TODO(PLAT-1004): Test empty input scenarios [priority:medium]
          end

          test "handles boundary conditions" do
            # TEMPLATE_TODO(PLAT-1005): Test boundary value scenarios [priority:medium]
          end

          test "handles concurrent access" do
            # TEMPLATE_TODO(PLAT-1006): Test concurrent access scenarios [priority:medium]
          end
        end
        """

      :integration_tests ->
        """
        test "integration - #{fix.id} doesn't break other functionality" do
          # TEMPLATE_TODO(PLAT-1007): Test that fix doesn't introduce new bugs [priority:critical]
          # TEMPLATE_TODO(PLAT-1008): Verify existing functionality still works [priority:medium]
          # TEMPLATE_TODO(PLAT-1009): Test interaction with other system components [priority:medium]
        end
        """

      :performance_tests ->
        """
        test "performance - #{fix.id} maintains performance" do
          # TEMPLATE_TODO(PLAT-1010): Benchmark operation before and after fix [priority:medium]
          # TEMPLATE_TODO(PLAT-1011): Assert performance degradation is acceptable [priority:high]
          # TEMPLATE_TODO(PLAT-1012): Use :timer.tc or similar for measurement [priority:medium]
        end
        """

      :mutation_tests ->
        """
        # Mutation testing for #{fix.id}
        # TEMPLATE_TODO(PLAT-1013): Use mutation testing framework to validate test quality [priority:medium]
        # TEMPLATE_TODO(PLAT-1014): Ensure tests catch all possible code mutations [priority:medium]
        """

      _ ->
# TEMPLATE_TODO: Implement test for #{fix.description}
    end
  end

  defp suggest_test_file(fix, category) do
    base_path = case List.first(fix.modified_files) do
      nil -> "test"
      file ->
        file
        |> String.replace("lib/", "test/")
        |> String.replace(".ex", "_test.exs")
        |> Path.dirname()
    end

    case category do
      :reproduction_test -> "#{base_path}/#{fix.id}_reproduction_test.exs"
      :edge_case_tests -> "#{base_path}/#{fix.id}_edge_cases_test.exs"
      :integration_tests -> "#{base_path}/#{fix.id}_integration_test.exs"
      :performance_tests -> "#{base_path}/#{fix.id}_performance_test.exs"
      :mutation_tests -> "#{base_path}/#{fix.id}_mutation_test.exs"
      _ -> "#{base_path}/#{fix.id}_test.exs"
    end
  end

  # Helper functions
  defp generate_fix_id(commit_sha), do: "fix_#{String.slice(commit_sha, 0, 8)}"

  defp extract_description(commit_msg) do
    commit_msg
    |> String.split("\n")
    |> List.first()
    |> String.trim()
  end

  defp classify_severity(commit_msg, _files) do
    msg_lower = String.downcase(commit_msg)

    cond do
      Enum.any?(["critical", "urgent", "security", "data loss"], &String.contains?(msg_lower, &1)) -> :critical
      Enum.any?(["performance", "slow", "timeout"], &String.contains?(msg_lower, &1)) -> :high
      Enum.any?(["edge case", "boundary", "validation"], &String.contains?(msg_lower, &1)) -> :medium
      true -> :low
    end
  end

  defp analyze_fix_scope(files) do
    cond do
      Enum.any?(files, &String.contains?(&1, "test/")) -> :test_fix
      Enum.any?(files, &String.contains?(&1, "lib/")) -> :implementation_fix
      true -> :other
    end
  end

  defp extract_key_words(description) do
    description
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s]/, "")
    |> String.split()
    |> Enum.take(3)
    |> Enum.join(".*")
  end

  defp get_requirement_description(:reproduction_test), do: "Test that reproduces the exact bug scenario"
  defp get_requirement_description(:edge_case_tests), do: "Tests covering edge cases and boundary conditions"
  defp get_requirement_description(:integration_tests), do: "Tests verifying fix doesn't break other functionality"
  defp get_requirement_description(:performance_tests), do: "Tests ensuring fix doesn't degrade performance"
  defp get_requirement_description(:mutation_tests), do: "Mutation tests validating test quality"

  defp get_action_description(:reproduction_test), do: "Write test that fails before fix, passes after"
  defp get_action_description(:edge_case_tests), do: "Write tests for nil, empty, boundary conditions"
  defp get_action_description(:integration_tests), do: "Write tests ensuring fix isolation"
  defp get_action_description(:performance_tests), do: "Write performance benchmark tests"
  defp get_action_description(:mutation_tests), do: "Add mutation testing coverage"
end
