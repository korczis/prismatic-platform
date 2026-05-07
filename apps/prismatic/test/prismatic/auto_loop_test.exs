defmodule Prismatic.AutoLoopTest do
  use ExUnit.Case, async: true

  alias Prismatic.AutoLoop

  alias Prismatic.AutoLoop.{
    ActionPlan,
    Issue,
    LearnedPattern,
    LoopResult,
    PatchProposal,
    ReviewVerdict,
    Signal
  }

  describe "data models" do
    test "Signal struct enforces required keys" do
      signal = %Signal{
        id: "sig-1",
        source: :error_ledger,
        type: :runtime_error,
        severity: :high,
        frequency: 5,
        module: MyApp.Worker,
        reason: "timeout"
      }

      assert signal.id == "sig-1"
      assert signal.source == :error_ledger
      assert signal.severity == :high
      assert signal.frequency == 5
    end

    test "Issue struct enforces required keys" do
      issue = %Issue{
        id: "iss-1",
        signal_id: "sig-1",
        category: :bug,
        impact_score: 0.8,
        confidence: 0.9,
        summary: "Timeout in worker"
      }

      assert issue.category == :bug
      assert issue.impact_score == 0.8
      assert issue.requires_human == false
      assert issue.blast_radius == :low
    end

    test "Issue requires_human for security" do
      issue = %Issue{
        id: "iss-2",
        signal_id: "sig-2",
        category: :security,
        impact_score: 0.95,
        confidence: 0.9,
        requires_human: true
      }

      assert issue.requires_human == true
    end

    test "ActionPlan struct" do
      plan = %ActionPlan{
        id: "plan-1",
        issue_id: "iss-1",
        task_profile: :refactor,
        target_files: ["lib/my_app/worker.ex"],
        risk_level: :low
      }

      assert plan.task_profile == :refactor
      assert plan.requires_human == false
    end

    test "PatchProposal struct" do
      patch = %PatchProposal{
        id: "patch-1",
        action_plan_id: "plan-1",
        diff: "- old\n+ new",
        confidence: 0.7,
        provider_used: :ollama,
        latency_ms: 1200
      }

      assert patch.diff == "- old\n+ new"
      assert patch.provider_used == :ollama
    end

    test "ReviewVerdict struct" do
      review = %ReviewVerdict{
        id: "rev-1",
        patch_id: "patch-1",
        verdict: :approved,
        reviewer_provider: :anthropic,
        latency_ms: 800
      }

      assert review.verdict == :approved
    end

    test "LearnedPattern struct" do
      pattern = %LearnedPattern{
        id: "pat-1",
        pattern_type: :bug,
        source_issues: ["iss-1", "iss-2"],
        times_seen: 3,
        confidence: 0.85
      }

      assert pattern.times_seen == 3
      assert length(pattern.source_issues) == 2
    end

    test "LoopResult struct has defaults" do
      result = %LoopResult{}

      assert result.errors == []
      assert result.trace == []
      assert is_nil(result.started_at)
    end
  end

  describe "init/0" do
    test "creates ETS tables idempotently" do
      assert :ok = AutoLoop.init()
      assert :ok = AutoLoop.init()
    end
  end

  describe "stats/0" do
    test "returns stats map" do
      AutoLoop.init()
      stats = AutoLoop.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :runs)
      assert Map.has_key?(stats, :successes)
      assert Map.has_key?(stats, :failures)
      assert Map.has_key?(stats, :patterns_count)
    end
  end

  describe "ingest_signals/1" do
    test "returns a list of signals" do
      {:ok, signals} = AutoLoop.ingest_signals(:low)

      assert is_list(signals)

      # PatternTracker may return empty if no errors have occurred
      if signals != [] do
        assert %Signal{} = hd(signals)
      end
    end
  end

  describe "classify_signals/2" do
    test "classifies signals into issues" do
      signals = [
        %Signal{
          id: "s1",
          source: :error_ledger,
          type: :runtime_error,
          severity: :high,
          frequency: 10,
          module: MyApp.Worker,
          reason: "timeout in handle_call"
        }
      ]

      {:ok, issues} = AutoLoop.classify_signals(signals, [])

      assert length(issues) == 1
      [issue] = issues
      assert %Issue{} = issue
      assert issue.category == :bug
      assert issue.impact_score > 0
      assert issue.confidence > 0
    end

    test "classifies perf signals" do
      signals = [
        %Signal{id: "s2", source: :telemetry, type: :slow_query, severity: :medium, frequency: 5}
      ]

      {:ok, [issue]} = AutoLoop.classify_signals(signals, [])
      assert issue.category == :perf
    end

    test "marks security issues as requires_human" do
      signals = [
        %Signal{id: "s3", source: :audit, type: :auth_failure, severity: :critical, frequency: 1}
      ]

      {:ok, [issue]} = AutoLoop.classify_signals(signals, [])
      assert issue.category == :security
      assert issue.requires_human == true
    end
  end

  describe "prioritize/1" do
    test "sorts by impact * confidence descending" do
      issues = [
        %Issue{id: "low", signal_id: "s1", category: :drift, impact_score: 0.2, confidence: 0.5},
        %Issue{id: "high", signal_id: "s2", category: :bug, impact_score: 0.9, confidence: 0.95},
        %Issue{id: "med", signal_id: "s3", category: :perf, impact_score: 0.5, confidence: 0.8}
      ]

      sorted = AutoLoop.prioritize(issues)

      assert [first, second, third] = sorted
      assert first.id == "high"
      assert second.id == "med"
      assert third.id == "low"
    end
  end
end
