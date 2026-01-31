defmodule AiDrift.Governance.DecisionRegistryTest do
  @moduledoc """
  Unit tests for Decision Registry module.
  Tests HRAiME-compliant decision recording and retrieval.
  """

  use ExUnit.Case, async: true
  alias AiDrift.Governance.DecisionRegistry

  describe "record_decision/1" do
    test "records valid decision with all required fields" do
      params = %{
        model_id: "test-model",
        request_id: Ecto.UUID.generate(),
        decision_type: "classification",
        confidence_score: 0.85,
        metadata: %{test: "data"}
      }

      assert {:ok, decision} = DecisionRegistry.record_decision(params)
      assert decision.id
      assert decision.model_id == "test-model"
      assert decision.confidence_score == 0.85
      assert decision.risk_level
      assert decision.compliance_status
    end

    test "calculates risk level based on confidence and decision type" do
      # Low confidence hiring decision = high risk
      params = %{
        model_id: "test-model",
        decision_type: "hiring",
        confidence_score: 0.45,
        request_id: Ecto.UUID.generate()
      }

      assert {:ok, decision} = DecisionRegistry.record_decision(params)
      assert decision.risk_level in ["high", "critical"]

      # High confidence classification = low risk
      params2 = %{
        model_id: "test-model",
        decision_type: "classification",
        confidence_score: 0.95,
        request_id: Ecto.UUID.generate()
      }

      assert {:ok, decision2} = DecisionRegistry.record_decision(params2)
      assert decision2.risk_level == "low"
    end

    test "validates required fields" do
      assert {:error, changeset} = DecisionRegistry.record_decision(%{})
      errors = errors_on(changeset)
      assert "can't be blank" in errors[:model_id]
      assert "can't be blank" in errors[:decision_type]
      assert "can't be blank" in errors[:confidence_score]
    end

    test "validates confidence score range" do
      params = %{
        model_id: "test",
        decision_type: "screening",
        confidence_score: 1.5,  # Invalid: > 1.0
        request_id: Ecto.UUID.generate()
      }

      assert {:error, changeset} = DecisionRegistry.record_decision(params)
      errors = errors_on(changeset)
      assert "must be less than or equal to 1.0" in errors[:confidence_score]
    end

    test "auto-generates compliance narrative" do
      params = %{
        model_id: "test-model",
        decision_type: "hiring",
        confidence_score: 0.75,
        request_id: Ecto.UUID.generate(),
        metadata: %{position: "Engineer"}
      }

      assert {:ok, decision} = DecisionRegistry.record_decision(params)
      assert decision.narrative
      assert String.contains?(decision.narrative, "hiring")
      assert String.contains?(decision.narrative, "75")
    end

    test "creates audit trail entry" do
      params = %{
        model_id: "test-model",
        decision_type: "screening",
        confidence_score: 0.80,
        request_id: Ecto.UUID.generate()
      }

      assert {:ok, decision} = DecisionRegistry.record_decision(params)
      assert length(decision.audit_trail) > 0

      first_entry = hd(decision.audit_trail)
      assert first_entry.action == "decision_recorded"
      assert first_entry.timestamp
      assert first_entry.metadata[:model_id] == "test-model"
    end
  end

  describe "get_decision/1" do
    setup do
      {:ok, decision} = DecisionRegistry.record_decision(%{
        model_id: "test-model",
        request_id: Ecto.UUID.generate(),
        decision_type: "classification",
        confidence_score: 0.90
      })

      {:ok, decision: decision}
    end

    test "retrieves existing decision", %{decision: decision} do
      assert {:ok, retrieved} = DecisionRegistry.get_decision(decision.id)
      assert retrieved.id == decision.id
      assert retrieved.model_id == decision.model_id
    end

    test "returns error for non-existent decision" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = DecisionRegistry.get_decision(fake_id)
    end

    test "validates UUID format" do
      assert {:error, :invalid_id} = DecisionRegistry.get_decision("not-a-uuid")
    end
  end

  describe "list_decisions/1" do
    setup do
      # Create test decisions
      for i <- 1..5 do
        DecisionRegistry.record_decision(%{
          model_id: "model-#{rem(i, 2)}",
          request_id: Ecto.UUID.generate(),
          decision_type: if(rem(i, 2) == 0, do: "hiring", else: "screening"),
          confidence_score: 0.5 + (i * 0.1)
        })
      end

      :ok
    end

    test "lists all decisions without filters" do
      assert {:ok, decisions} = DecisionRegistry.list_decisions(%{})
      assert length(decisions) >= 5
    end

    test "filters by model_id" do
      assert {:ok, decisions} = DecisionRegistry.list_decisions(%{model_id: "model-0"})
      assert Enum.all?(decisions, & &1.model_id == "model-0")
    end

    test "filters by decision_type" do
      assert {:ok, decisions} = DecisionRegistry.list_decisions(%{decision_type: "hiring"})
      assert Enum.all?(decisions, & &1.decision_type == "hiring")
    end

    test "filters by risk_level" do
      assert {:ok, decisions} = DecisionRegistry.list_decisions(%{risk_level: "low"})
      assert Enum.all?(decisions, & &1.risk_level == "low")
    end

    test "respects limit parameter" do
      assert {:ok, decisions} = DecisionRegistry.list_decisions(%{limit: 2})
      assert length(decisions) <= 2
    end

    test "combines multiple filters" do
      assert {:ok, decisions} = DecisionRegistry.list_decisions(%{
        model_id: "model-0",
        decision_type: "hiring",
        limit: 10
      })

      assert Enum.all?(decisions, fn d ->
        d.model_id == "model-0" && d.decision_type == "hiring"
      end)
    end
  end

  describe "get_metrics/1" do
    setup do
      # Create decisions with various risk levels
      for _ <- 1..3 do
        DecisionRegistry.record_decision(%{
          model_id: "metrics-test",
          request_id: Ecto.UUID.generate(),
          decision_type: "screening",
          confidence_score: 0.95  # Low risk
        })
      end

      for _ <- 1..2 do
        DecisionRegistry.record_decision(%{
          model_id: "metrics-test",
          request_id: Ecto.UUID.generate(),
          decision_type: "hiring",
          confidence_score: 0.45  # High risk
        })
      end

      :ok
    end

    test "calculates correct metrics" do
      metrics = DecisionRegistry.get_metrics("24h")

      assert metrics.total_decisions >= 5
      assert metrics.compliance_rate >= 0
      assert metrics.compliance_rate <= 100
      assert metrics.risk_score >= 0
      assert metrics.risk_score <= 1
    end

    test "includes change metrics when historical data exists" do
      metrics = DecisionRegistry.get_metrics("24h")

      # These might be nil if no historical data
      assert is_nil(metrics.decisions_change) or is_number(metrics.decisions_change)
      assert is_nil(metrics.compliance_change) or is_number(metrics.compliance_change)
      assert is_nil(metrics.risk_change) or is_number(metrics.risk_change)
    end
  end

  describe "list_recent/1" do
    test "returns most recent decisions in order" do
      # Create decisions with slight time delays
      ids = for i <- 1..3 do
        {:ok, decision} = DecisionRegistry.record_decision(%{
          model_id: "recent-test",
          request_id: Ecto.UUID.generate(),
          decision_type: "classification",
          confidence_score: 0.8,
          metadata: %{order: i}
        })
        Process.sleep(10)  # Small delay to ensure different timestamps
        decision.id
      end

      recent = DecisionRegistry.list_recent(3)
      recent_ids = Enum.map(recent, & &1.id)

      # Should be in reverse order (most recent first)
      assert recent_ids == Enum.reverse(ids)
    end

    test "respects limit parameter" do
      for _ <- 1..10 do
        DecisionRegistry.record_decision(%{
          model_id: "limit-test",
          request_id: Ecto.UUID.generate(),
          decision_type: "classification",
          confidence_score: 0.8
        })
      end

      assert length(DecisionRegistry.list_recent(5)) == 5
      assert length(DecisionRegistry.list_recent(15)) <= 15
    end
  end

  describe "get_audit_trail/1" do
    test "returns complete audit trail for decision" do
      {:ok, decision} = DecisionRegistry.record_decision(%{
        model_id: "audit-test",
        request_id: Ecto.UUID.generate(),
        decision_type: "hiring",
        confidence_score: 0.70
      })

      # Add some audit events
      DecisionRegistry.add_audit_entry(decision.id, %{
        action: "review_requested",
        user: "compliance_officer",
        metadata: %{reason: "low_confidence"}
      })

      DecisionRegistry.add_audit_entry(decision.id, %{
        action: "review_completed",
        user: "compliance_officer",
        metadata: %{outcome: "approved"}
      })

      assert {:ok, trail} = DecisionRegistry.get_audit_trail(decision.id)
      assert length(trail) >= 3  # Initial + 2 added

      actions = Enum.map(trail, & &1.action)
      assert "decision_recorded" in actions
      assert "review_requested" in actions
      assert "review_completed" in actions
    end
  end

  # Helper function for extracting errors
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
    |> Enum.map(fn {_key, value} -> value end)
    |> List.flatten()
  end
end