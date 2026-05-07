defmodule EvolutionTest.PatternLibraryTest do
  @moduledoc """
  Comprehensive tests for the Evolution Pattern Library system.

  Tests the pattern library integration created during the quality debt elimination:
  - Quality debt elimination patterns
  - Function refactoring templates
  - Pattern discovery and application
  - Cross-domain pattern propagation
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evolution.PatternLibrary

  setup do
    # Ensure pattern library files exist
    pattern_files = [
      ".claude/patterns/quality-debt-elimination-patterns.md",
      ".claude/patterns/function-refactoring-templates.md"
    ]

    for pattern_file <- pattern_files do
      if File.exists?(pattern_file) do
        :ok
      else
        File.mkdir_p!(Path.dirname(pattern_file))

        File.write!(pattern_file, """
        # Test Pattern

        ## Pattern Description
        Test pattern for verification

        ## Usage
        Apply this pattern for testing
        """)
      end
    end

    :ok
  end

  describe "pattern discovery" do
    test "discovers existing quality debt patterns" do
      patterns = PatternLibrary.discover_patterns("quality-debt-elimination")

      assert is_list(patterns)
      # Should find at least the parser error patterns
      assert not Enum.empty?(patterns)
    end

    test "discovers function refactoring patterns" do
      patterns = PatternLibrary.discover_patterns("function-refactoring")

      assert is_list(patterns)
      # Should find helper function extraction patterns
      assert not Enum.empty?(patterns)
    end

    test "returns empty list for non-existent pattern type" do
      patterns = PatternLibrary.discover_patterns("non-existent-pattern")
      assert patterns == []
    end
  end

  describe "pattern application" do
    test "validates pattern structure" do
      pattern = %{
        type: "regex-fix",
        description: "Fix invalid regex syntax",
        before: "/\\d+/",
        after: "~r/\\d+/",
        context: "test files"
      }

      assert PatternLibrary.validate_pattern(pattern) == :ok
    end

    test "rejects invalid pattern structure" do
      invalid_pattern = %{
        type: "incomplete-pattern"
        # Missing required fields
      }

      assert PatternLibrary.validate_pattern(invalid_pattern) == {:error, :invalid_structure}
    end

    test "applies regex fix pattern successfully" do
      source_code = """
      |> assert_has(css(".retry-delay", text: /\\d+ seconds/))
      """

      pattern = %{
        type: "regex-fix",
        find: ~r|text:\s*/([^/]+)/|,
        replace: "text: ~r/\\1/"
      }

      expected = """
      |> assert_has(css(".retry-delay", text: ~r/\\d+ seconds/))
      """

      result = PatternLibrary.apply_pattern(source_code, pattern)
      assert String.trim(result) == String.trim(expected)
    end

    test "applies map key fix pattern successfully" do
      source_code = """
      smtp-id: "test@example.com"
      """

      pattern = %{
        type: "map-key-fix",
        find: ~r/(\s+)([a-z-]+):\s/,
        replace: "\\1\"\\2\": "
      }

      expected = """
      "smtp-id": "test@example.com"
      """

      result = PatternLibrary.apply_pattern(source_code, pattern)
      assert String.trim(result) == String.trim(expected)
    end
  end

  describe "pattern metrics" do
    test "tracks pattern usage statistics" do
      pattern_id = "regex-fix-test-#{:rand.uniform(1000)}"

      # Record pattern usage
      PatternLibrary.record_usage(pattern_id, %{
        files_affected: 5,
        lines_changed: 12,
        success: true
      })

      stats = PatternLibrary.get_usage_stats(pattern_id)
      assert stats.files_affected == 5
      assert stats.lines_changed == 12
      assert stats.success == true
    end

    test "aggregates pattern success rates" do
      # Record multiple pattern applications
      for i <- 1..10 do
        PatternLibrary.record_usage("test-pattern-#{i}", %{
          files_affected: 1,
          lines_changed: i,
          success: i > 3  # 7/10 successful
        })
      end

      success_rate = PatternLibrary.calculate_success_rate("test-pattern-")
      assert success_rate == 0.7  # 70% success rate
    end
  end

  describe "cross-domain propagation" do
    test "identifies propagation candidates" do
      pattern = %{
        type: "syntax-fix",
        scope: "elixir",
        confidence: 0.95
      }

      candidates = PatternLibrary.find_propagation_candidates(pattern)
      assert is_list(candidates)

      # Should find Elixir files in multiple apps
      assert not Enum.empty?(candidates)
      assert Enum.all?(candidates, &String.ends_with?(&1, ".ex"))
    end

    test "validates cross-domain safety" do
      safe_pattern = %{
        type: "syntax-fix",
        risk_level: "low",
        scope: "syntax-only"
      }

      dangerous_pattern = %{
        type: "semantic-change",
        risk_level: "high",
        scope: "business-logic"
      }

      assert PatternLibrary.validate_cross_domain_safety(safe_pattern) == :safe
      assert PatternLibrary.validate_cross_domain_safety(dangerous_pattern) == :requires_review
    end

    test "simulates pattern propagation dry-run" do
      pattern = %{
        type: "comment-fix",
        find: ~r/# TODO:/,
        replace: "# TODO(PLAT-001):"
      }

      files = [
        "test/fixtures/sample.ex",
        "apps/sample/lib/sample.ex"
      ]

      # Create test files
      Enum.each(files, fn file ->
        File.mkdir_p!(Path.dirname(file))
        File.write!(file, "# TODO: Fix this\ndefmodule Sample do\nend\n")
      end)

      simulation = PatternLibrary.simulate_propagation(pattern, files)

      assert simulation.files_affected > 0
      assert simulation.lines_changed > 0
      assert simulation.estimated_success_rate > 0.0

      # Cleanup
      Enum.each(files, &File.rm_rf!(Path.dirname(&1)))
    end
  end

  describe "integration with evolution system" do
    test "registers patterns in evolution registry" do
      pattern = %{
        id: "test-evolution-pattern",
        type: "quality-improvement",
        description: "Test pattern for evolution",
        confidence: 0.8
      }

      assert PatternLibrary.register_evolution_pattern(pattern) == :ok

      registry = PatternLibrary.get_evolution_registry()
      assert Map.has_key?(registry, "test-evolution-pattern")
    end

    test "provides pattern recommendations based on codebase analysis" do
      # Mock codebase analysis results
      analysis = %{
        parser_errors: 5,
        long_functions: 3,
        regex_syntax_errors: 8,
        map_key_issues: 2
      }

      recommendations = PatternLibrary.recommend_patterns(analysis)

      assert is_list(recommendations)
      assert not Enum.empty?(recommendations)

      # Should recommend regex fix pattern for syntax errors
      regex_pattern = Enum.find(recommendations, &(&1.type == "regex-fix"))
      assert regex_pattern != nil
      assert regex_pattern.priority == "high"
    end
  end
end
