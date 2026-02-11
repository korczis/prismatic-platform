defmodule AppAiSafety.RemediationTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.Remediation

  describe "strategy_for/1" do
    test "returns :halt_immediately for critical severity" do
      assert :halt_immediately = Remediation.strategy_for(%{severity: :critical})
    end

    test "returns :request_review for high severity" do
      assert :request_review = Remediation.strategy_for(%{severity: :high})
    end

    test "returns :reduce_confidence for medium severity" do
      assert :reduce_confidence = Remediation.strategy_for(%{severity: :medium})
    end

    test "returns :log_and_continue for low severity" do
      assert :log_and_continue = Remediation.strategy_for(%{severity: :low})
    end

    test "defaults to :log_and_continue for unknown severity" do
      assert :log_and_continue = Remediation.strategy_for(%{severity: :unknown})
      assert :log_and_continue = Remediation.strategy_for(%{})
    end
  end

  describe "apply_strategies/2" do
    test "applies strategies to each violation" do
      violations = [
        %{severity: :critical, name: "safety"},
        %{severity: :high, name: "privacy"},
        %{severity: :medium, name: "fairness"},
        %{severity: :low, name: "preference"}
      ]

      assert {:ok, actions} = Remediation.apply_strategies(violations)
      assert length(actions) == 4

      strategies = Enum.map(actions, & &1.strategy)
      assert :halt_immediately in strategies
      assert :request_review in strategies
      assert :reduce_confidence in strategies
      assert :log_and_continue in strategies
    end

    test "each action contains required fields" do
      violations = [%{severity: :critical, name: "test"}]
      {:ok, [action]} = Remediation.apply_strategies(violations)

      assert action.violation == %{severity: :critical, name: "test"}
      assert action.strategy == :halt_immediately
      assert action.result == :applied
      assert %DateTime{} = action.applied_at
    end

    test "handles empty violations list" do
      assert {:ok, []} = Remediation.apply_strategies([])
    end

    test "supports override_strategy option" do
      violations = [
        %{severity: :critical, name: "a"},
        %{severity: :low, name: "b"}
      ]

      assert {:ok, actions} =
               Remediation.apply_strategies(violations, override_strategy: :request_review)

      assert Enum.all?(actions, fn a -> a.strategy == :request_review end)
    end

    test "returns error for non-list input" do
      assert {:error, :invalid_violations} = Remediation.apply_strategies("not a list")
    end

    test "emits telemetry for each applied strategy" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:ai_safety, :remediation, :applied]
        ])

      violations = [%{severity: :critical}]
      Remediation.apply_strategies(violations)

      assert_received {[:ai_safety, :remediation, :applied], ^ref, %{count: 1}, metadata}
      assert metadata.strategy == :halt_immediately
      assert metadata.severity == :critical
    end
  end

  describe "available_strategies/0" do
    test "returns all available strategies" do
      strategies = Remediation.available_strategies()
      assert :halt_immediately in strategies
      assert :request_review in strategies
      assert :reduce_confidence in strategies
      assert :log_and_continue in strategies
      assert length(strategies) == 4
    end
  end
end
