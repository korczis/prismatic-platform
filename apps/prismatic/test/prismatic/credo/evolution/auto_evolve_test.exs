defmodule Prismatic.Credo.Evolution.AutoEvolveTest do
  @moduledoc """
  Comprehensive tests for AutoEvolve.

  Tests the complete auto-evolution cycle including analysis, gap identification,
  check generation, and reporting.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Credo.Evolution.AutoEvolve

  describe "status/0" do
    test "returns status map" do
      {:ok, status} = AutoEvolve.status()

      assert Map.has_key?(status, :patterns_tracked)
      assert Map.has_key?(status, :top_patterns)
      assert Map.has_key?(status, :checks_needed)
      assert Map.has_key?(status, :last_evolution)
      assert Map.has_key?(status, :health)
    end

    test "health is one of expected values" do
      {:ok, status} = AutoEvolve.status()

      assert status.health in [:unknown, :excellent, :good, :fair, :poor]
    end
  end

  describe "analyze/0" do
    test "returns pattern map" do
      {:ok, patterns} = AutoEvolve.analyze()

      assert is_map(patterns)
    end

    test "patterns contain expected structure" do
      {:ok, patterns} = AutoEvolve.analyze()

      if map_size(patterns) > 0 do
        {_category, data} = Enum.at(patterns, 0)
        assert Map.has_key?(data, :occurrences)
        assert Map.has_key?(data, :sessions)
        assert Map.has_key?(data, :sample_contexts)
      end
    end
  end

  describe "identify_gaps/1" do
    test "returns list of patterns needing checks" do
      patterns = %{
        high_freq: %{
          occurrences: 20,
          sessions: Enum.map(1..12, &"s#{&1}.md"),
          sample_contexts: []
        },
        low_freq: %{occurrences: 3, sessions: ["a.md"], sample_contexts: []}
      }

      {:ok, needing} = AutoEvolve.identify_gaps(patterns)

      assert is_list(needing)
    end

    test "filters based on threshold" do
      patterns = %{
        below_threshold: %{occurrences: 5, sessions: ["a.md"], sample_contexts: []}
      }

      {:ok, needing} = AutoEvolve.identify_gaps(patterns)

      assert length(needing) == 0
    end
  end

  describe "run/1" do
    @tag :integration
    test "dry run does not create files" do
      {:ok, result} = AutoEvolve.run(dry_run: true, generate: true)

      assert Map.has_key?(result, :patterns_analyzed)
      assert Map.has_key?(result, :checks_needed)
      assert result.checks_generated == 0
    end

    test "run with generate: false skips generation" do
      {:ok, result} = AutoEvolve.run(generate: false)

      assert result.checks_generated == 0
    end

    test "returns evolution result structure" do
      {:ok, result} = AutoEvolve.run(dry_run: true)

      assert Map.has_key?(result, :patterns_analyzed)
      assert Map.has_key?(result, :checks_needed)
      assert Map.has_key?(result, :checks_generated)
      assert Map.has_key?(result, :report_path)
      assert Map.has_key?(result, :top_patterns)
    end
  end

  describe "generate_missing_checks/1" do
    test "returns empty list for empty input" do
      {:ok, generated} = AutoEvolve.generate_missing_checks([])

      assert generated == []
    end
  end
end
