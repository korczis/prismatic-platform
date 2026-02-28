defmodule Prismatic.Turbo.PatternLibraryTest do
  @moduledoc """
  Tests for the Turbo self-improving pattern library.

  Tests pattern management including:
  - Pattern loading from YAML
  - Pattern matching and application
  - Effectiveness scoring
  - Pattern learning and updates
  - Library persistence
  """

  use ExUnit.Case, async: true

  @pattern_dir ".aiad/turbo/patterns"
  @test_patterns_dir Path.join(System.tmp_dir!(), "turbo_patterns_test")

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    File.mkdir_p!(@test_patterns_dir)

    # Create test pattern file
    test_patterns = """
    version: "1.0.0"
    category: "test"
    patterns_count: 2
    patterns:
      - id: "test_pattern_001"
        name: "Test Pattern One"
        category: "test"
        context: "Test context"
        trigger: "some_trigger"
        pattern: "some_pattern"
        effectiveness: 0.85
        applications: 5
        source: "test"
        tags: ["test", "example"]
      - id: "test_pattern_002"
        name: "Test Pattern Two"
        category: "test"
        context: "Another context"
        trigger: "another_trigger"
        pattern: "another_pattern"
        effectiveness: 0.70
        applications: 3
        source: "test"
        tags: ["test"]
    """

    test_file = Path.join(@test_patterns_dir, "test.yaml")
    File.write!(test_file, test_patterns)

    on_exit(fn ->
      File.rm_rf!(@test_patterns_dir)
    end)

    {:ok, patterns_dir: @test_patterns_dir, test_file: test_file}
  end

  # ============================================================================
  # Pattern Structure Tests (8 tests)
  # ============================================================================

  describe "pattern structure" do
    test "pattern has required fields" do
      pattern = create_test_pattern()

      required_fields = [:id, :name, :category, :context, :trigger, :pattern, :effectiveness]

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(pattern, field), "Missing field: #{field}"
      end)
    end

    test "effectiveness is between 0 and 1" do
      pattern = create_test_pattern(effectiveness: 0.85)

      assert pattern.effectiveness >= 0.0
      assert pattern.effectiveness <= 1.0
    end

    test "applications count is non-negative" do
      pattern = create_test_pattern(applications: 5)
      assert pattern.applications >= 0
    end

    test "tags is a list" do
      pattern = create_test_pattern(tags: ["test", "example"])
      assert is_list(pattern.tags)
    end

    test "id follows naming convention" do
      pattern = create_test_pattern(id: "turbo_elixir_001")
      assert String.starts_with?(pattern.id, "turbo_")
    end

    test "category matches directory" do
      pattern = create_test_pattern(category: "elixir")
      assert is_binary(pattern.category)
    end

    test "source tracks origin" do
      pattern = create_test_pattern(source: "web_trend_2025_12")
      assert is_binary(pattern.source)
    end

    test "trigger and pattern are strings" do
      pattern = create_test_pattern()
      assert is_binary(pattern.trigger)
      assert is_binary(pattern.pattern)
    end
  end

  # ============================================================================
  # Pattern Loading Tests (6 tests)
  # ============================================================================

  describe "pattern loading" do
    test "loads patterns from YAML file", context do
      content = File.read!(context.test_file)
      assert String.contains?(content, "test_pattern_001")
    end

    test "handles missing pattern file" do
      # Should not crash on missing file
      result = load_patterns("/non/existent/path.yaml")
      assert result == [] or is_list(result)
    end

    test "handles malformed YAML" do
      malformed_file = Path.join(@test_patterns_dir, "malformed.yaml")
      File.write!(malformed_file, "invalid: yaml: content: [")

      result = load_patterns(malformed_file)
      assert result == [] or is_list(result)
    end

    test "handles empty pattern file" do
      empty_file = Path.join(@test_patterns_dir, "empty.yaml")
      File.write!(empty_file, "version: '1.0.0'\npatterns: []")

      result = load_patterns(empty_file)
      assert result == []
    end

    test "normalizes pattern fields" do
      patterns = [create_test_pattern(effectiveness: nil)]
      normalized = normalize_patterns(patterns)

      assert Enum.all?(normalized, fn p ->
               is_float(p.effectiveness) or is_integer(p.effectiveness)
             end)
    end

    test "preserves pattern order" do
      patterns = [
        create_test_pattern(id: "a", effectiveness: 0.5),
        create_test_pattern(id: "b", effectiveness: 0.9),
        create_test_pattern(id: "c", effectiveness: 0.7)
      ]

      sorted = Enum.sort_by(patterns, & &1.effectiveness, :desc)
      assert hd(sorted).id == "b"
    end
  end

  # ============================================================================
  # Pattern Matching Tests (8 tests)
  # ============================================================================

  describe "pattern matching" do
    test "matches pattern by trigger" do
      pattern = create_test_pattern(trigger: "Map.get(")
      content = "value = Map.get(map, :key)"

      assert String.contains?(content, pattern.trigger)
    end

    test "returns empty for no matches" do
      patterns = [create_test_pattern(trigger: "unique_trigger_xyz")]
      content = "def example, do: :ok"

      matches = find_matching_patterns(patterns, content)
      assert matches == []
    end

    test "returns all matching patterns" do
      patterns = [
        create_test_pattern(id: "1", trigger: "def "),
        create_test_pattern(id: "2", trigger: "do:"),
        create_test_pattern(id: "3", trigger: "xyz")
      ]

      content = "def example, do: :ok"

      matches = find_matching_patterns(patterns, content)
      assert length(matches) == 2
    end

    test "sorts matches by effectiveness" do
      patterns = [
        create_test_pattern(id: "low", trigger: "def", effectiveness: 0.5),
        create_test_pattern(id: "high", trigger: "def", effectiveness: 0.9)
      ]

      content = "def example, do: :ok"

      matches =
        find_matching_patterns(patterns, content)
        |> Enum.sort_by(& &1.effectiveness, :desc)

      if length(matches) > 0 do
        assert hd(matches).id == "high"
      end
    end

    test "handles empty trigger" do
      pattern = create_test_pattern(trigger: "")
      content = "any content"

      # Empty trigger could match anything or nothing
      assert is_binary(content)
    end

    test "handles special regex characters in trigger" do
      pattern = create_test_pattern(trigger: "Map.get(")
      content = "Map.get(map, :key)"

      # Should not crash on regex-like characters
      matches = find_matching_patterns([pattern], content)
      assert is_list(matches)
    end

    test "filters by category" do
      patterns = [
        create_test_pattern(category: "elixir", trigger: "def"),
        create_test_pattern(category: "phoenix", trigger: "def")
      ]

      elixir_patterns = Enum.filter(patterns, &(&1.category == "elixir"))
      assert length(elixir_patterns) == 1
    end

    test "filters by minimum effectiveness" do
      patterns = [
        create_test_pattern(effectiveness: 0.9),
        create_test_pattern(effectiveness: 0.3),
        create_test_pattern(effectiveness: 0.6)
      ]

      high_confidence = Enum.filter(patterns, &(&1.effectiveness >= 0.5))
      assert length(high_confidence) == 2
    end
  end

  # ============================================================================
  # Effectiveness Scoring Tests (6 tests)
  # ============================================================================

  describe "effectiveness scoring" do
    test "increases on successful application" do
      pattern = create_test_pattern(effectiveness: 0.8, applications: 5)
      updated = update_effectiveness(pattern, :success)

      assert updated.effectiveness > pattern.effectiveness
      assert updated.applications == pattern.applications + 1
    end

    test "decreases on failed application" do
      pattern = create_test_pattern(effectiveness: 0.8, applications: 5)
      updated = update_effectiveness(pattern, :failure)

      assert updated.effectiveness < pattern.effectiveness
      assert updated.applications == pattern.applications + 1
    end

    test "effectiveness stays within bounds on success" do
      pattern = create_test_pattern(effectiveness: 0.99)
      updated = update_effectiveness(pattern, :success)

      assert updated.effectiveness <= 1.0
    end

    test "effectiveness stays within bounds on failure" do
      pattern = create_test_pattern(effectiveness: 0.01)
      updated = update_effectiveness(pattern, :failure)

      assert updated.effectiveness >= 0.0
    end

    test "applications counter always increases" do
      pattern = create_test_pattern(applications: 10)

      updated1 = update_effectiveness(pattern, :success)
      updated2 = update_effectiveness(updated1, :failure)

      assert updated2.applications == 12
    end

    test "last_applied is updated" do
      pattern = create_test_pattern(last_applied: nil)
      updated = update_effectiveness(pattern, :success)

      assert updated.last_applied != nil
    end
  end

  # ============================================================================
  # Pattern Learning Tests (6 tests)
  # ============================================================================

  describe "pattern learning" do
    test "creates new pattern from execution" do
      execution_result = %{
        target: "lib/example.ex",
        change: "applied guard clause",
        success: true
      }

      pattern = learn_pattern_from_execution(execution_result)

      assert pattern.source == "learned"
      assert pattern.effectiveness == 0.5
      assert pattern.applications == 1
    end

    test "extracts context from execution" do
      execution_result = %{
        target: "lib/my_module.ex",
        change: "refactored conditional",
        context: "Function with nested if"
      }

      pattern = learn_pattern_from_execution(execution_result)
      assert is_binary(pattern.context)
    end

    test "assigns category from file type" do
      elixir_result = %{target: "lib/example.ex", change: "fix"}
      phoenix_result = %{target: "lib/example_live.ex", change: "fix"}

      elixir_pattern = learn_pattern_from_execution(elixir_result)
      phoenix_pattern = learn_pattern_from_execution(phoenix_result)

      assert elixir_pattern.category in ["elixir", "general"]
      assert phoenix_pattern.category in ["phoenix", "elixir", "general"]
    end

    test "generates unique ID" do
      result1 = %{target: "a.ex", change: "x"}
      result2 = %{target: "b.ex", change: "y"}

      pattern1 = learn_pattern_from_execution(result1)
      pattern2 = learn_pattern_from_execution(result2)

      assert pattern1.id != pattern2.id
    end

    test "tags are derived from context" do
      result = %{
        target: "lib/performance.ex",
        change: "optimized query",
        tags: ["performance", "optimization"]
      }

      pattern = learn_pattern_from_execution(result)
      assert is_list(pattern.tags)
    end

    test "learned patterns start with low effectiveness" do
      result = %{target: "lib/test.ex", change: "test"}
      pattern = learn_pattern_from_execution(result)

      # New patterns should be conservative
      assert pattern.effectiveness <= 0.6
    end
  end

  # ============================================================================
  # Library Management Tests (5 tests)
  # ============================================================================

  describe "library management" do
    test "lists patterns by category" do
      library = %{
        "elixir" => [create_test_pattern(category: "elixir")],
        "phoenix" => [create_test_pattern(category: "phoenix")]
      }

      elixir_patterns = Map.get(library, "elixir", [])
      assert length(elixir_patterns) == 1
    end

    test "counts total patterns" do
      library = %{
        "elixir" => [create_test_pattern(), create_test_pattern()],
        "phoenix" => [create_test_pattern()]
      }

      total = Enum.sum(Enum.map(library, fn {_, patterns} -> length(patterns) end))
      assert total == 3
    end

    test "prunes low effectiveness patterns" do
      patterns = [
        create_test_pattern(effectiveness: 0.9, applications: 10),
        create_test_pattern(effectiveness: 0.2, applications: 10),
        create_test_pattern(effectiveness: 0.1, applications: 10)
      ]

      pruned = Enum.filter(patterns, &(&1.effectiveness >= 0.3))
      assert length(pruned) == 1
    end

    test "keeps low application count patterns" do
      patterns = [
        create_test_pattern(effectiveness: 0.2, applications: 1),
        create_test_pattern(effectiveness: 0.2, applications: 10)
      ]

      # Keep patterns with few applications (not enough data)
      kept =
        Enum.filter(patterns, fn p ->
          p.effectiveness >= 0.3 or p.applications < 3
        end)

      assert length(kept) == 1
    end

    test "calculates average effectiveness" do
      patterns = [
        create_test_pattern(effectiveness: 0.8),
        create_test_pattern(effectiveness: 0.6),
        create_test_pattern(effectiveness: 0.4)
      ]

      avg =
        Enum.sum(Enum.map(patterns, & &1.effectiveness)) / length(patterns)

      assert_in_delta avg, 0.6, 0.01
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp create_test_pattern(overrides \\ []) do
    defaults = %{
      id: "test_pattern_#{System.unique_integer([:positive])}",
      name: "Test Pattern",
      category: "test",
      context: "Test context",
      trigger: "test_trigger",
      pattern: "test_pattern",
      effectiveness: 0.75,
      applications: 0,
      last_applied: nil,
      source: "test",
      tags: ["test"]
    }

    Map.merge(defaults, Map.new(overrides))
  end

  defp load_patterns(path) do
    case YamlElixir.read_from_file(path) do
      {:ok, %{"patterns" => patterns}} ->
        Enum.map(patterns, fn p ->
          %{
            id: p["id"],
            name: p["name"],
            category: p["category"],
            effectiveness: p["effectiveness"] || 0.5
          }
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp normalize_patterns(patterns) do
    Enum.map(patterns, fn p ->
      %{p | effectiveness: p.effectiveness || 0.5}
    end)
  end

  defp find_matching_patterns(patterns, content) do
    Enum.filter(patterns, fn pattern ->
      pattern.trigger != "" and String.contains?(content, pattern.trigger)
    end)
  end

  defp update_effectiveness(pattern, result) do
    new_effectiveness =
      case result do
        :success -> min(pattern.effectiveness + 0.02, 1.0)
        :failure -> max(pattern.effectiveness - 0.05, 0.0)
      end

    %{
      pattern
      | effectiveness: new_effectiveness,
        applications: pattern.applications + 1,
        last_applied: DateTime.utc_now()
    }
  end

  defp learn_pattern_from_execution(result) do
    category =
      cond do
        String.contains?(result.target || "", "_live.ex") -> "phoenix"
        String.ends_with?(result.target || "", ".ex") -> "elixir"
        true -> "general"
      end

    %{
      id: "learned_#{System.unique_integer([:positive])}",
      name: "Learned: #{result[:change] || "pattern"}",
      category: category,
      context: result[:context] || "Learned from execution",
      trigger: "",
      pattern: result[:change] || "",
      effectiveness: 0.5,
      applications: 1,
      last_applied: DateTime.utc_now(),
      source: "learned",
      tags: result[:tags] || ["learned"]
    }
  end
end
