defmodule Prismatic.DecisionPipeline.Adapters.OsintEuInstitutionsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Adapters.OsintEuInstitutions

  defp eu_input(opts \\ []) do
    %{
      domain: :osint_eu_institutions,
      decision_case_id: Keyword.get(opts, :id, "eu-001"),
      entity_id: Keyword.get(opts, :entity, "EU123456789"),
      risk_assessment:
        Keyword.get(opts, :risk, %{
          score: 0.3,
          level: :low,
          factors: [],
          confidence: 0.85
        }),
      voting_pattern: Keyword.get(opts, :voting, %{consistency_score: 0.5, total_votes: 100}),
      procurement_record: Keyword.get(opts, :procurement, %{total_contracts: 3, success_rate: 0.6}),
      compliance_status: Keyword.get(opts, :compliance, %{overall_status: :compliant, alerts: []})
    }
  end

  describe "build_signals/4" do
    test "critical risk_assessment produces strong refutes signal" do
      signals = OsintEuInstitutions.build_signals(%{level: :critical}, nil, nil, nil)
      sig = Enum.find(signals, &(&1.category == :risk))
      assert sig.direction == :refutes
      assert sig.strength >= 0.9
    end

    test "low risk score produces supports signal" do
      signals = OsintEuInstitutions.build_signals(%{score: 0.1}, nil, nil, nil)
      sig = Enum.find(signals, &(&1.category == :risk))
      assert sig.direction == :supports
    end

    test "high voting consistency produces refutes (alignment) signal" do
      signals = OsintEuInstitutions.build_signals(nil, %{consistency_score: 0.9}, nil, nil)
      sig = Enum.find(signals, &(&1.category == :voting_alignment))
      assert sig.direction == :refutes
    end

    test "moderate voting consistency produces supports signal" do
      signals = OsintEuInstitutions.build_signals(nil, %{consistency_score: 0.5}, nil, nil)
      sig = Enum.find(signals, &(&1.category == :voting_alignment))
      assert sig.direction == :supports
    end

    test "high procurement success rate produces legitimacy supports" do
      signals = OsintEuInstitutions.build_signals(nil, nil, %{success_rate: 0.85}, nil)
      sig = Enum.find(signals, &(&1.category == :legitimacy))
      assert sig.direction == :supports
      assert sig.strength == 0.85
    end

    test "high procurement contract count produces refutes signal" do
      signals = OsintEuInstitutions.build_signals(nil, nil, %{total_contracts: 25}, nil)
      sig = Enum.find(signals, &(&1.category == :procurement))
      assert sig.direction == :refutes
    end

    test "non-compliant compliance produces refutes signal" do
      signals =
        OsintEuInstitutions.build_signals(nil, nil, nil, %{
          overall_status: :non_compliant,
          alerts: [%{}, %{}]
        })

      sig = Enum.find(signals, &(&1.category == :compliance))
      assert sig.direction == :refutes
      assert sig.summary =~ "2 alert"
    end

    test "compliant compliance produces supports signal" do
      signals =
        OsintEuInstitutions.build_signals(nil, nil, nil, %{overall_status: :compliant, alerts: []})

      sig = Enum.find(signals, &(&1.category == :compliance))
      assert sig.direction == :supports
    end
  end

  describe "score_via_pipeline/2" do
    test "returns ok with decision, scorecard, and recommendation" do
      assert {:ok, result} = OsintEuInstitutions.score_via_pipeline(eu_input())
      assert %Decision{} = result.decision
      assert is_map(result.scorecard)
      assert is_map(result.recommendation)
    end

    test "scorecard carries entity_id and alert_count" do
      input =
        eu_input(compliance: %{overall_status: :non_compliant, alerts: [%{}, %{}, %{}]})

      assert {:ok, %{scorecard: scorecard}} = OsintEuInstitutions.score_via_pipeline(input)
      assert scorecard.entity_id == "EU123456789"
      assert scorecard.alert_count == 3
    end

    test "recommendation includes eu_compliance_level" do
      assert {:ok, %{recommendation: rec}} = OsintEuInstitutions.score_via_pipeline(eu_input())
      assert rec.eu_compliance_level in ~w(compliant mostly_compliant concerns_raised non_compliant)
    end

    test "compliant entity drives proceed verdict" do
      input =
        eu_input(
          risk: %{score: 0.1, level: :low, factors: []},
          voting: %{consistency_score: 0.4, total_votes: 100},
          procurement: %{success_rate: 0.85, total_contracts: 5},
          compliance: %{overall_status: :compliant, alerts: []}
        )

      assert {:ok, %{recommendation: rec}} = OsintEuInstitutions.score_via_pipeline(input)
      assert rec.verdict in ~w(proceed proceed_with_conditions)
    end

    test "non-compliant entity drives caution or halt" do
      input =
        eu_input(
          risk: %{score: 0.85, level: :critical, factors: ["fraud"]},
          voting: %{consistency_score: 0.95, total_votes: 100},
          procurement: %{success_rate: 0.1, total_contracts: 50},
          compliance: %{
            overall_status: :non_compliant,
            alerts: [%{}, %{}, %{}, %{}, %{}]
          }
        )

      assert {:ok, %{recommendation: rec}} = OsintEuInstitutions.score_via_pipeline(input)
      assert rec.verdict in ~w(caution halt)
    end

    test "all-empty inputs return insufficient_input WITHOUT engaging pipeline" do
      input = %{
        domain: :osint_eu_institutions,
        entity_id: "EU000",
        decision_case_id: "test"
      }

      assert {:error, %Decision{decision: :insufficient_input, errors: errors}} =
               OsintEuInstitutions.score_via_pipeline(input)

      assert {:osint_eu_institutions_adapter, :no_inputs_supplied} in errors
    end

    test "telemetry source is :osint_eu_institutions_adapter" do
      handler_id = "eu-source-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, metadata, _ -> send(test_pid, {:source, metadata.source}) end,
        nil
      )

      try do
        {:ok, _} = OsintEuInstitutions.score_via_pipeline(eu_input())
        assert_received {:source, :osint_eu_institutions_adapter}
      after
        :telemetry.detach(handler_id)
      end
    end
  end
end
