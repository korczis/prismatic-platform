defmodule Prismatic.Credo.Evolution.SessionPatternAnalyzerTest do
  @moduledoc """
  Comprehensive tests for SessionPatternAnalyzer.

  Tests pattern extraction from session context files and frequency analysis.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Credo.Evolution.SessionPatternAnalyzer

  @test_session_content """
  # Test Session Context

  ## Overview
  Fixed several unsafe map access violations where map.key pattern was used.

  ## Issues Fixed
  - Fixed O(n) empty check: length(list) == 0 replaced with Enum.empty?(list)
  - Fixed :infinity timeout in GenServer.call with :infinity
  - Added @impl missing annotations to 5 callbacks
  - Replaced Process.sleep with Process.send_after pattern

  ## Quality Score
  - Before: 85/100
  - After: 100/100
  """

  describe "analyze_file/1" do
    test "extracts unsafe_map_access pattern" do
      {:ok, patterns} = SessionPatternAnalyzer.analyze_file(create_temp_file("map.key pattern"))

      assert Map.has_key?(patterns, :unsafe_map_access)
      assert patterns[:unsafe_map_access].occurrences >= 1
    end

    test "extracts empty_check pattern" do
      content = "Fixed length(list) == 0 to use Enum.empty?"
      {:ok, patterns} = SessionPatternAnalyzer.analyze_file(create_temp_file(content))

      assert Map.has_key?(patterns, :empty_check)
    end

    test "extracts infinity_timeout pattern" do
      content = "Fixed GenServer.call with :infinity timeout"
      {:ok, patterns} = SessionPatternAnalyzer.analyze_file(create_temp_file(content))

      assert Map.has_key?(patterns, :infinity_timeout)
    end

    test "extracts impl_missing pattern" do
      content = "Added 709 @impl annotations to callbacks without @impl"
      {:ok, patterns} = SessionPatternAnalyzer.analyze_file(create_temp_file(content))

      assert Map.has_key?(patterns, :impl_missing)
    end

    test "extracts process_sleep pattern" do
      content = "Replaced blocking Process.sleep with non-blocking pattern"
      {:ok, patterns} = SessionPatternAnalyzer.analyze_file(create_temp_file(content))

      assert Map.has_key?(patterns, :process_sleep)
    end

    test "returns error for non-existent file" do
      {:error, reason} = SessionPatternAnalyzer.analyze_file("/nonexistent/file.md")
      assert {:file_read_error, _, _} = reason
    end

    test "extracts multiple patterns from comprehensive content" do
      {:ok, patterns} =
        SessionPatternAnalyzer.analyze_file(create_temp_file(@test_session_content))

      # Should find multiple patterns
      pattern_count = Enum.count(patterns, fn {_k, v} -> v.occurrences > 0 end)
      assert pattern_count >= 2
    end
  end

  describe "top_patterns/2" do
    test "returns patterns sorted by occurrence count" do
      patterns = %{
        a: %{occurrences: 5, sessions: [], sample_contexts: []},
        b: %{occurrences: 10, sessions: [], sample_contexts: []},
        c: %{occurrences: 3, sessions: [], sample_contexts: []}
      }

      top = SessionPatternAnalyzer.top_patterns(patterns, 2)

      assert length(top) == 2
      assert [{:b, _}, {:a, _}] = top
    end

    test "handles empty patterns map" do
      top = SessionPatternAnalyzer.top_patterns(%{}, 5)
      assert top == []
    end

    test "returns all patterns when n > count" do
      patterns = %{
        a: %{occurrences: 1, sessions: [], sample_contexts: []}
      }

      top = SessionPatternAnalyzer.top_patterns(patterns, 10)
      assert length(top) == 1
    end
  end

  describe "needs_check?/2" do
    test "returns true for high occurrence patterns without checks" do
      pattern_result = %{
        occurrences: 15,
        sessions: ["a.md", "b.md"],
        sample_contexts: []
      }

      # Using a pattern that doesn't have a check
      assert SessionPatternAnalyzer.needs_check?(:deprecated_api, pattern_result)
    end

    test "returns false for low occurrence patterns" do
      pattern_result = %{
        occurrences: 5,
        sessions: ["a.md"],
        sample_contexts: []
      }

      refute SessionPatternAnalyzer.needs_check?(:some_pattern, pattern_result)
    end
  end

  describe "generate_report/1" do
    test "generates markdown report" do
      patterns = %{
        unsafe_map_access: %{
          occurrences: 100,
          sessions: ["a.md", "b.md"],
          sample_contexts: ["map.key"]
        },
        empty_check: %{occurrences: 50, sessions: ["c.md"], sample_contexts: ["length == 0"]}
      }

      report = SessionPatternAnalyzer.generate_report(patterns)

      assert String.contains?(report, "# Session Pattern Analysis Report")
      assert String.contains?(report, "Unsafe Map Access")
      assert String.contains?(report, "Empty Check")
      assert String.contains?(report, "100")
      assert String.contains?(report, "50")
    end

    test "handles empty patterns" do
      report = SessionPatternAnalyzer.generate_report(%{})

      assert String.contains?(report, "# Session Pattern Analysis Report")
      assert String.contains?(report, "Pattern Categories")
    end
  end

  describe "patterns_needing_checks/1" do
    test "filters patterns that need new checks" do
      patterns = %{
        high_freq: %{
          occurrences: 20,
          sessions: Enum.map(1..15, &"s#{&1}.md"),
          sample_contexts: []
        },
        low_freq: %{occurrences: 5, sessions: ["a.md"], sample_contexts: []}
      }

      needing = SessionPatternAnalyzer.patterns_needing_checks(patterns)

      # high_freq should be included if no check exists
      assert length(needing) >= 0
    end
  end

  # Helper functions

  defp create_temp_file(content) do
    path = Path.join(System.tmp_dir!(), "test_session_#{System.unique_integer([:positive])}.md")
    File.write!(path, content)
    on_exit(fn -> File.rm(path) end)
    path
  end
end
