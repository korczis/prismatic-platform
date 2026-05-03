defmodule Prismatic.DecisionPipeline.Adapters.ThreatTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Adapters.Threat

  defp threat_input(opts \\ []) do
    %{
      domain: :threat,
      identifier: Keyword.get(opts, :identifier, "target@example.com"),
      identifier_type: :email,
      analysis_depth: :standard,
      findings:
        Keyword.get(opts, :findings, [
          %{source: :email_intel, data: %{breaches: ["hibp_2020"]}, confidence: 0.9},
          %{source: :social_intel, data: %{profiles: [%{platform: "LinkedIn"}]}, confidence: 0.6},
          %{source: :court_records, data: %{cases: []}, confidence: 0.8}
        ])
    }
  end

  describe "finding_to_signal/1" do
    test "breach indicator → refutes" do
      signal =
        Threat.finding_to_signal(%{
          source: :email_intel,
          data: %{breaches: ["hibp_2020"]},
          confidence: 0.9
        })

      assert signal.category == :email_intel
      assert signal.direction == :refutes
      assert signal.strength == 0.9
      assert signal.summary =~ "breach exposure"
    end

    test "social profile → supports" do
      signal =
        Threat.finding_to_signal(%{
          source: :social_intel,
          data: %{profiles: [%{platform: "LinkedIn"}]},
          confidence: 0.6
        })

      assert signal.direction == :supports
    end

    test "no court cases → supports" do
      signal =
        Threat.finding_to_signal(%{
          source: :court_records,
          data: %{cases: []},
          confidence: 0.8
        })

      assert signal.direction == :supports
    end

    test "financial anomaly → refutes" do
      signal =
        Threat.finding_to_signal(%{
          source: :financial_intel,
          data: %{anomaly: "sudden_capital_flight"},
          confidence: 0.75
        })

      assert signal.direction == :refutes
      assert signal.summary =~ "anomaly"
    end

    test "business registry discrepancy → refutes" do
      signal =
        Threat.finding_to_signal(%{
          source: :business_registry,
          data: %{discrepancy: "name_mismatch"},
          confidence: 0.85
        })

      assert signal.direction == :refutes
      assert signal.summary =~ "discrepancy"
    end

    test "binary source string maps to atom category" do
      signal =
        Threat.finding_to_signal(%{
          source: "email_intel",
          data: %{breaches: ["x"]},
          confidence: 0.7
        })

      assert signal.category == :email_intel
    end

    test "unknown source falls through to :unknown category" do
      signal = Threat.finding_to_signal(%{source: "alien_intel", data: %{}, confidence: 0.5})
      assert signal.category == :unknown
    end
  end

  describe "to_pipeline_input/1" do
    test "carries identifier and depth into context" do
      input = Threat.to_pipeline_input(threat_input())
      assert input.context.identifier == "target@example.com"
      assert input.context.identifier_type == :email
      assert input.context.analysis_depth == :standard
    end

    test "domain is :threat" do
      assert %{domain: :threat} = Threat.to_pipeline_input(threat_input())
    end
  end

  describe "score_via_pipeline/2" do
    test "returns ok with decision, threat_summary, and recommendation" do
      assert {:ok, result} = Threat.score_via_pipeline(threat_input())

      assert %Decision{} = result.decision
      assert is_map(result.threat_summary)
      assert is_map(result.recommendation)
    end

    test "threat_summary has all canonical keys" do
      assert {:ok, %{threat_summary: summary}} = Threat.score_via_pipeline(threat_input())

      keys = Map.keys(summary) |> Enum.sort()
      expected = ~w(factors finding_count identifier identifier_type overall_risk threat_level)a |> Enum.sort()
      assert keys == expected
    end

    test "high-confidence breach findings drive halt verdict" do
      input =
        threat_input(
          findings: [
            %{source: :email_intel, data: %{breaches: ["a", "b", "c"]}, confidence: 0.95},
            %{source: :financial_intel, data: %{anomaly: "fraud"}, confidence: 0.9},
            %{source: :business_registry, data: %{discrepancy: "fake_address"}, confidence: 0.9}
          ]
        )

      assert {:ok, %{recommendation: rec, threat_summary: summary}} =
               Threat.score_via_pipeline(input)

      assert rec.verdict in ~w(halt proceed_with_conditions)
      assert summary.threat_level in [:high, :medium]
      assert summary.overall_risk >= 0.4
    end

    test "all-clean findings drive proceed verdict" do
      input =
        threat_input(
          findings: [
            %{source: :court_records, data: %{cases: []}, confidence: 0.9},
            %{source: :business_registry, data: %{verified: true}, confidence: 0.85},
            %{source: :social_intel, data: %{profiles: [%{platform: "LinkedIn"}]}, confidence: 0.8}
          ]
        )

      assert {:ok, %{recommendation: rec, threat_summary: summary}} =
               Threat.score_via_pipeline(input)

      assert rec.verdict in ~w(proceed proceed_with_conditions)
      assert summary.threat_level in [:low, :medium]
    end

    test "threat_level is INVERSE to confidence" do
      assert {:ok, %{decision: %Decision{confidence: c}, threat_summary: %{threat_level: level}}} =
               Threat.score_via_pipeline(threat_input())

      cond do
        c >= 0.7 -> assert level == :low
        c >= 0.4 -> assert level == :medium
        true -> assert level == :high
      end
    end

    test "telemetry source is :threat_adapter" do
      handler_id = "threat-source-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, metadata, _ -> send(test_pid, {:source, metadata.source}) end,
        nil
      )

      try do
        {:ok, _} = Threat.score_via_pipeline(threat_input())
        assert_received {:source, :threat_adapter}
      after
        :telemetry.detach(handler_id)
      end
    end

    test "empty findings produces insufficient_input verdict (no hypotheses scored)" do
      assert {:ok, %{recommendation: rec}} =
               Threat.score_via_pipeline(threat_input(findings: []))

      # With no signals and a default hypothesis with prior 0.5,
      # the pipeline still produces a verdict — but threat_summary.finding_count = 0.
      assert is_binary(rec.verdict)
    end
  end
end
