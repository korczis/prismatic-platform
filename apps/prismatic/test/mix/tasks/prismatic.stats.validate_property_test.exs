defmodule Mix.Tasks.Prismatic.Stats.ValidatePropertyTest do
  @moduledoc """
  Phase 5B TACH coverage — property-based tests for the
  `mix prismatic.stats.validate` Mix task.
  Focus areas:
  - `compute_actual_counts/1` is total — returns map with non-neg ints
  - All counters return 0 for non-existent root paths (graceful fallback)
  - `find_discrepancies/2` is correct under randomly generated claims
  - Equality property: if claim == actual then no discrepancy
  - Mismatch property: if claim != actual then exactly one discrepancy
  """
  use ExUnit.Case, async: true
  use ExUnitProperties
  @moduletag :aiad_phase5b_coverage
  alias Mix.Tasks.Prismatic.Stats.Validate, as: Task

  @metrics [
    :umbrella_apps,
    :aiad_agents,
    :aiad_commands,
    :source_files,
    :test_files,
    :precommit_hooks
  ]
  describe "compute_actual_counts/1 totality" do
    property "returns a non-negative integer for every known metric" do
      check all(
              root <-
                one_of([
                  constant("/nonexistent/phase5b/root"),
                  constant(System.tmp_dir!())
                ]),
              max_runs: 10
            ) do
        counts = Task.compute_actual_counts(root)
        assert is_map(counts)

        for m <- @metrics do
          val = Map.fetch!(counts, m)
          assert is_integer(val) and val >= 0
        end
      end
    end

    property "returns 0 for every counter on missing root" do
      check all(suffix <- string(:alphanumeric, min_length: 5, max_length: 15), max_runs: 10) do
        root = "/nonexistent/phase5b-#{suffix}"
        counts = Task.compute_actual_counts(root)
        for m <- @metrics, do: assert(Map.fetch!(counts, m) == 0)
      end
    end
  end

  describe "find_discrepancies/2" do
    property "matching claims produce zero discrepancies" do
      check all(
              metric <- member_of(@metrics),
              n <- integer(0..10_000),
              max_runs: 50
            ) do
        actual = Map.new(@metrics, fn m -> {m, if(m == metric, do: n, else: 0)} end)
        claim = %{file: "TEST.md", metric: metric, claimed: n}
        assert Task.find_discrepancies(actual, [claim]) == []
      end
    end

    property "mismatched claims produce exactly one discrepancy" do
      check all(
              metric <- member_of(@metrics),
              actual_n <- integer(0..10_000),
              claimed_n <- integer(0..10_000),
              actual_n != claimed_n,
              max_runs: 50
            ) do
        actual = Map.new(@metrics, fn m -> {m, if(m == metric, do: actual_n, else: 0)} end)
        claim = %{file: "TEST.md", metric: metric, claimed: claimed_n}
        discrepancies = Task.find_discrepancies(actual, [claim])
        assert length(discrepancies) == 1
        [d] = discrepancies
        assert d.metric == metric
        assert d.actual == actual_n
        assert d.claimed == claimed_n
      end
    end
  end

  describe "extract_all_claims/1" do
    property "returns a list of claim maps when root missing" do
      check all(suffix <- string(:alphanumeric, min_length: 5, max_length: 12), max_runs: 5) do
        claims = Task.extract_all_claims("/nonexistent/phase5b-#{suffix}")
        assert is_list(claims)

        Enum.each(claims, fn c ->
          assert Map.has_key?(c, :file)
          assert Map.has_key?(c, :metric)
          assert Map.has_key?(c, :claimed)
        end)
      end
    end
  end
end
