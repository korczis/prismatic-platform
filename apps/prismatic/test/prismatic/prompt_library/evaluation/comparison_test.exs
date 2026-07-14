defmodule Prismatic.PromptLibrary.Evaluation.ComparisonTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Evaluation.Comparison
  alias Prismatic.PromptLibrary.Evaluation.Run.{CaseResult, Summary}

  defp summary(opts) do
    case_results =
      opts
      |> Keyword.get(:cases, [])
      |> Enum.map(fn {id, outcome} -> %CaseResult{case_id: id, outcome: outcome} end)

    total = length(case_results)
    passed = Enum.count(case_results, &(&1.outcome == :pass))

    %Summary{
      total: total,
      passed: passed,
      failed: Enum.count(case_results, &(&1.outcome == :fail)),
      errored: Enum.count(case_results, &(&1.outcome == :error)),
      pass_rate: if(total == 0, do: 0.0, else: passed / total),
      latency_p50_ms: Keyword.get(opts, :p50),
      latency_p95_ms: Keyword.get(opts, :p95),
      case_results: case_results
    }
  end

  describe "pass-rate regression" do
    test "no regression when pass rate holds" do
      base = summary(cases: [{"a", :pass}, {"b", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}, {"b", :pass}], p50: 100)

      result = Comparison.compare(base, cand)

      assert result.regressed? == false
      assert result.pass_rate_delta == 0.0
    end

    test "flags regression when candidate pass rate drops" do
      base = summary(cases: [{"a", :pass}, {"b", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}, {"b", :fail}], p50: 100)

      result = Comparison.compare(base, cand)

      assert result.regressed? == true
      assert_in_delta result.pass_rate_delta, -0.5, 0.0001
    end

    test "improvement is not flagged as regression" do
      base = summary(cases: [{"a", :fail}, {"b", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}, {"b", :pass}], p50: 100)

      result = Comparison.compare(base, cand)

      assert result.regressed? == false
      assert result.pass_rate_delta > 0.0
    end
  end

  describe "latency regression" do
    test "flags latency regression beyond the 20% threshold" do
      base = summary(cases: [{"a", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}], p50: 130)

      result = Comparison.compare(base, cand)

      assert result.latency_regressed? == true
      assert result.latency_delta_p50_ms == 30
    end

    test "within-threshold slowdown is not flagged" do
      base = summary(cases: [{"a", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}], p50: 115)

      result = Comparison.compare(base, cand)

      assert result.latency_regressed? == false
      assert result.latency_delta_p50_ms == 15
    end

    test "exactly at threshold (20% slower) is flagged" do
      base = summary(cases: [{"a", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}], p50: 120)

      result = Comparison.compare(base, cand)

      assert result.latency_regressed? == true
    end

    test "faster candidate is not flagged and has negative delta" do
      base = summary(cases: [{"a", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}], p50: 80)

      result = Comparison.compare(base, cand)

      assert result.latency_regressed? == false
      assert result.latency_delta_p50_ms == -20
    end

    test "missing p50 latency cannot regress" do
      base = summary(cases: [{"a", :error}], p50: nil)
      cand = summary(cases: [{"a", :error}], p50: nil)

      result = Comparison.compare(base, cand)

      assert result.latency_regressed? == false
      assert result.latency_delta_p50_ms == 0
    end
  end

  describe "per-case deltas" do
    test "detects outcome changes in both directions" do
      base =
        summary(cases: [{"a", :pass}, {"b", :fail}, {"c", :pass}], p50: 100)

      cand =
        summary(cases: [{"a", :fail}, {"b", :pass}, {"c", :pass}], p50: 100)

      result = Comparison.compare(base, cand)

      deltas = Map.new(result.per_case_deltas, &{&1.case_id, &1})

      # "c" unchanged -> not present
      assert Map.keys(deltas) |> Enum.sort() == ["a", "b"]
      assert deltas["a"].baseline_outcome == :pass
      assert deltas["a"].candidate_outcome == :fail
      assert deltas["b"].baseline_outcome == :fail
      assert deltas["b"].candidate_outcome == :pass
    end

    test "handles cases present in only one run" do
      base = summary(cases: [{"a", :pass}], p50: 100)
      cand = summary(cases: [{"a", :pass}, {"new", :fail}], p50: 100)

      result = Comparison.compare(base, cand)
      deltas = Map.new(result.per_case_deltas, &{&1.case_id, &1})

      assert deltas["new"].baseline_outcome == nil
      assert deltas["new"].candidate_outcome == :fail
    end

    test "no deltas when all outcomes identical" do
      base = summary(cases: [{"a", :pass}, {"b", :fail}], p50: 100)
      cand = summary(cases: [{"a", :pass}, {"b", :fail}], p50: 100)

      result = Comparison.compare(base, cand)
      assert result.per_case_deltas == []
    end
  end
end
