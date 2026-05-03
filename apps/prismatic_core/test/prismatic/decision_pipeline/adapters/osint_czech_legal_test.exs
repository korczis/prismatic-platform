defmodule Prismatic.DecisionPipeline.Adapters.OsintCzechLegalTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Adapters.OsintCzechLegal

  defp czech_input(opts \\ []) do
    %{
      domain: :osint_czech_legal,
      decision_case_id: Keyword.get(opts, :id, "cz-001"),
      ico: Keyword.get(opts, :ico, "12345678"),
      ares_record: Keyword.get(opts, :ares, %{status: "active", name: "Acme s.r.o."}),
      court_cases: Keyword.get(opts, :cases, []),
      isir_records: Keyword.get(opts, :isir, []),
      executor_records: Keyword.get(opts, :executors, []),
      risk_assessment:
        Keyword.get(opts, :risk, %{score: 0.2, level: :low, factors: []})
    }
  end

  describe "build_signals/2" do
    test "active ARES status produces supports signal" do
      input = czech_input()
      signals = OsintCzechLegal.build_signals(input, input.risk_assessment)
      assert Enum.any?(signals, &(&1.category == :status and &1.direction == :supports))
    end

    test "non-active ARES status produces refutes signal" do
      input = czech_input(ares: %{status: "dissolved"})
      signals = OsintCzechLegal.build_signals(input, input.risk_assessment)
      sig = Enum.find(signals, &(&1.category == :status))
      assert sig.direction == :refutes
    end

    test "no court cases produces supports signal" do
      input = czech_input(cases: [])
      signals = OsintCzechLegal.build_signals(input, input.risk_assessment)
      sig = Enum.find(signals, &(&1.category == :litigation))
      assert sig.direction == :supports
    end

    test "many court cases produces strong refutes signal" do
      input = czech_input(cases: [%{}, %{}, %{}, %{}])
      signals = OsintCzechLegal.build_signals(input, input.risk_assessment)
      sig = Enum.find(signals, &(&1.category == :litigation))
      assert sig.direction == :refutes
      assert sig.strength >= 0.5
    end

    test "ISIR records produce solvency refutes signal" do
      input = czech_input(isir: [%{case_id: "K-2024-1"}])
      signals = OsintCzechLegal.build_signals(input, input.risk_assessment)
      sig = Enum.find(signals, &(&1.category == :solvency))
      assert sig.direction == :refutes
    end

    test "critical risk_assessment level produces solvency signal even without ISIR" do
      input = czech_input(risk: %{score: 0.95, level: :critical, factors: []})
      signals = OsintCzechLegal.build_signals(input, input.risk_assessment)
      assert Enum.any?(signals, &(&1.category == :solvency))
    end

    test "executor records produce tax_compliance refutes signal" do
      input = czech_input(executors: [%{id: "E-1"}])
      signals = OsintCzechLegal.build_signals(input, input.risk_assessment)
      sig = Enum.find(signals, &(&1.category == :tax_compliance))
      assert sig.direction == :refutes
    end
  end

  describe "score_via_pipeline/2" do
    test "returns ok with decision, scorecard, and recommendation" do
      assert {:ok, result} = OsintCzechLegal.score_via_pipeline(czech_input())
      assert %Decision{} = result.decision
      assert is_map(result.scorecard)
      assert is_map(result.recommendation)
    end

    test "scorecard carries ICO and decision_case_id" do
      assert {:ok, %{scorecard: scorecard}} = OsintCzechLegal.score_via_pipeline(czech_input())
      assert scorecard.ico == "12345678"
      assert scorecard.decision_case_id == "cz-001"
    end

    test "recommendation summary is bilingual CZ + EN" do
      assert {:ok, %{recommendation: rec}} = OsintCzechLegal.score_via_pipeline(czech_input())
      # Czech tokens
      assert rec.summary =~ "Pokračuj" or rec.summary =~ "Pozor" or rec.summary =~ "Stop"
      # English tokens
      assert rec.summary =~ "Proceed" or rec.summary =~ "Caution" or rec.summary =~ "Halt"
    end

    test "active company with no issues drives proceed verdict" do
      input =
        czech_input(
          ares: %{status: "active"},
          cases: [],
          isir: [],
          executors: [],
          risk: %{score: 0.1, level: :minimal, factors: []}
        )

      assert {:ok, %{recommendation: rec}} = OsintCzechLegal.score_via_pipeline(input)
      assert rec.verdict in ~w(proceed caution)
    end

    test "active ISIR + multiple cases drives caution or halt" do
      input =
        czech_input(
          isir: [%{case_id: "K-2024-1"}],
          cases: [%{}, %{}, %{}, %{}],
          executors: [%{id: "E-1"}, %{id: "E-2"}],
          risk: %{score: 0.85, level: :critical, factors: ["bankruptcy"]}
        )

      assert {:ok, %{recommendation: rec}} = OsintCzechLegal.score_via_pipeline(input)
      assert rec.verdict in ~w(caution halt)
    end

    test "telemetry source is :osint_czech_legal_adapter" do
      handler_id = "cz-source-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision, :complete],
        fn _, _, metadata, _ -> send(test_pid, {:source, metadata.source}) end,
        nil
      )

      try do
        {:ok, _} = OsintCzechLegal.score_via_pipeline(czech_input())
        assert_received {:source, :osint_czech_legal_adapter}
      after
        :telemetry.detach(handler_id)
      end
    end

    test "factors from risk_assessment propagate to scorecard" do
      input =
        czech_input(
          risk: %{score: 0.6, level: :high, factors: ["multiple_court_cases", "tax_debt"]}
        )

      assert {:ok, %{scorecard: scorecard}} = OsintCzechLegal.score_via_pipeline(input)
      assert "multiple_court_cases" in scorecard.factors
      assert "tax_debt" in scorecard.factors
    end
  end
end
