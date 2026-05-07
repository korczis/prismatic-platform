defmodule TrinityAutoevolveEpistemicBenchmark do
  @moduledoc """
  Benchee benchmarks for Trinity Bridge × Autoevolve × Epistemic Engine.

  Run with: mix run test/benchmarks/trinity_autoevolve_epistemic_benchmark.exs
  """

  alias Prismatic.Autoevolve.ScoringModel
  alias Prismatic.Epistemic.ReasoningTrace
  alias Prismatic.Epistemic.ReplayData
  alias Prismatic.Epistemic.VerdictMetrics
  alias Prismatic.Epistemic.VerdictSchema
  alias Prismatic.Formal.EpistemicIR
  alias Prismatic.Formal.TrinityRouter

  # Sample data for benchmarks
  @sample_claim "User has permission to access financial data and can modify records if authenticated and authorized by administrator"
  @sample_issue %{
    id: 1,
    title: "Fix performance issue in query optimization",
    description: "The database queries are running slowly and need optimization",
    labels: ["performance", "bug"],
    complexity: :moderate,
    priority: :high,
    estimated_effort: :medium
  }
  @sample_trinity_result %{
    claim: "Test claim",
    kuzu_result: %{nodes: [1, 2, 3], edges: []},
    prolog_result: %{consistent: true, facts: ["fact1", "fact2"]},
    lean4_result: %{proof: "valid", theorem: "P -> Q"},
    confidence: 0.85,
    verification_id: "v123"
  }

  Benchee.run(
    %{
      # ======================================================================
      # EPISTEMIC IR BENCHMARKS
      # ======================================================================
      "EpistemicIR.new_claim/3" => fn ->
        EpistemicIR.new_claim("Test claim", %{source: "benchmark"}, confidence: 0.8)
      end,
      "EpistemicIR.new_evidence/3" => fn ->
        EpistemicIR.new_evidence(%{data: "test"}, %{source: "sensor"}, confidence: 0.9)
      end,
      "EpistemicIR.new_proof/3" => fn ->
        EpistemicIR.new_proof(%{theorem: "P -> Q"}, %{method: "lean4"}, confidence: 1.0)
      end,
      "EpistemicIR.new_verdict/3" => fn ->
        EpistemicIR.new_verdict(%{decision: :accept}, %{judge: "system"}, confidence: 0.95)
      end,
      "EpistemicIR.from_trinity_result/1" => fn ->
        EpistemicIR.from_trinity_result(@sample_trinity_result)
      end,
      "EpistemicIR.aggregate_evidence/1" => fn ->
        evidence_list =
          for i <- 1..10 do
            EpistemicIR.new_evidence(%{data: "e#{i}"}, %{}, confidence: 0.8)
          end

        EpistemicIR.aggregate_evidence(evidence_list)
      end,
      "EpistemicIR.to_json/1" => fn ->
        claim = EpistemicIR.new_claim("Test", %{})
        EpistemicIR.to_json(claim)
      end,
      "EpistemicIR.to_markdown/1" => fn ->
        claim = EpistemicIR.new_claim("Test", %{})
        EpistemicIR.to_markdown(claim)
      end,

      # ======================================================================
      # TRINITY ROUTER BENCHMARKS
      # ======================================================================
      "TrinityRouter.route_claim/2 - simple" => fn ->
        TrinityRouter.route_claim("Simple fact", %{domain: :general})
      end,
      "TrinityRouter.route_claim/2 - complex" => fn ->
        TrinityRouter.route_claim(@sample_claim, %{domain: :security})
      end,
      "TrinityRouter.route_claim/2 - critical" => fn ->
        TrinityRouter.route_claim(
          "Administrator access to financial system",
          %{domain: :cryptography}
        )
      end,
      "TrinityRouter.routing_to_phases/1" => fn ->
        TrinityRouter.routing_to_phases(:full_path)
      end,
      "TrinityRouter.explain_routing/3" => fn ->
        TrinityRouter.explain_routing(@sample_claim, %{domain: :security}, :full_path)
      end,

      # ======================================================================
      # SCORING MODEL BENCHMARKS
      # ======================================================================
      "ScoringModel.score_single_issue/2" => fn ->
        ScoringModel.score_single_issue(@sample_issue, %{current_quality_score: 95.0})
      end,
      "ScoringModel.score_issues/2 - 10 issues" => fn ->
        issues =
          for i <- 1..10 do
            %{@sample_issue | id: i, title: "Issue #{i}"}
          end

        ScoringModel.score_issues(issues, %{current_quality_score: 95.0})
      end,
      "ScoringModel.score_issues/2 - 50 issues" => fn ->
        issues =
          for i <- 1..50 do
            %{@sample_issue | id: i, title: "Issue #{i}"}
          end

        ScoringModel.score_issues(issues, %{current_quality_score: 95.0})
      end,

      # ======================================================================
      # VERDICT SCHEMA BENCHMARKS
      # ======================================================================
      "VerdictSchema.from_trinity_bridge/3" => fn ->
        VerdictSchema.from_trinity_bridge(@sample_trinity_result, 0.85, %{})
      end,
      "VerdictSchema.from_autoevolve/3" => fn ->
        VerdictSchema.from_autoevolve(
          %{issue: @sample_issue, implementation_success: true},
          0.9,
          %{}
        )
      end,
      "VerdictSchema.from_osint/3" => fn ->
        VerdictSchema.from_osint(
          %{sources: ["s1", "s2"], findings: ["f1"]},
          0.8,
          %{}
        )
      end,
      "VerdictSchema.aggregate_verdicts/2 - 10 verdicts" => fn ->
        verdicts =
          for _i <- 1..10 do
            VerdictSchema.from_trinity_bridge(@sample_trinity_result, 0.85, %{})
          end

        VerdictSchema.aggregate_verdicts(verdicts, %{})
      end,

      # ======================================================================
      # REASONING TRACE BENCHMARKS
      # ======================================================================
      "ReasoningTrace.from_trinity_bridge/1" => fn ->
        ReasoningTrace.from_trinity_bridge(@sample_trinity_result)
      end,
      "ReasoningTrace.from_autoevolve/1" => fn ->
        ReasoningTrace.from_autoevolve(%{
          issue: @sample_issue,
          plan: %{steps: ["step1", "step2"]},
          implementation: %{success: true}
        })
      end,
      "ReasoningTrace.merge_traces/1 - 5 traces" => fn ->
        traces =
          for _i <- 1..5 do
            ReasoningTrace.from_trinity_bridge(@sample_trinity_result)
          end

        ReasoningTrace.merge_traces(traces)
      end,
      "ReasoningTrace.has_logical_gaps?/1" => fn ->
        trace = ReasoningTrace.from_trinity_bridge(@sample_trinity_result)
        ReasoningTrace.has_logical_gaps?(trace)
      end,
      "ReasoningTrace.validate_consistency/1" => fn ->
        trace = ReasoningTrace.from_trinity_bridge(@sample_trinity_result)
        ReasoningTrace.validate_consistency(trace)
      end,

      # ======================================================================
      # VERDICT METRICS BENCHMARKS
      # ======================================================================
      "VerdictMetrics.calculate_trinity_metrics/2" => fn ->
        verdicts =
          for _i <- 1..20 do
            %{
              decision: Enum.random([:accept, :reject, :undecidable]),
              confidence: :rand.uniform()
            }
          end

        ground_truth = for _i <- 1..20, do: Enum.random([true, false, nil])
        VerdictMetrics.calculate_trinity_metrics(verdicts, ground_truth)
      end,
      "VerdictMetrics.aggregate_metrics/1" => fn ->
        metrics_list =
          for _i <- 1..10 do
            %{
              false_positive_rate: :rand.uniform(),
              undecidable_rate: :rand.uniform(),
              escalation_rate: :rand.uniform()
            }
          end

        VerdictMetrics.aggregate_metrics(metrics_list)
      end,
      "VerdictMetrics.generate_health_report/1" => fn ->
        metrics = %{
          false_positive_rate: 0.05,
          undecidable_rate: 0.10,
          escalation_rate: 0.02
        }

        VerdictMetrics.generate_health_report(metrics)
      end,

      # ======================================================================
      # REPLAY DATA BENCHMARKS
      # ======================================================================
      "ReplayData.from_trinity_bridge/1" => fn ->
        ReplayData.from_trinity_bridge(@sample_trinity_result)
      end,
      "ReplayData.from_autoevolve/1" => fn ->
        ReplayData.from_autoevolve(%{
          issue: @sample_issue,
          implementation: %{success: true},
          tests: %{passed: 42}
        })
      end,
      "ReplayData.verify_replay/1" => fn ->
        replay_data = ReplayData.from_trinity_bridge(@sample_trinity_result)
        ReplayData.verify_replay(replay_data)
      end,
      "ReplayData.generate_replay_report/1" => fn ->
        replay_data = ReplayData.from_trinity_bridge(@sample_trinity_result)
        ReplayData.generate_replay_report(replay_data)
      end
    },
    time: 5,
    memory_time: 2,
    warmup: 1,
    formatters: [
      Benchee.Formatters.HTML,
      Benchee.Formatters.Console
    ],
    formatter_options: [
      html: [file: "benchmarks/trinity_autoevolve_epistemic_output.html"]
    ]
  )
end
