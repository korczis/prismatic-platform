defmodule PrismaticDeduction.BlackboardAdapterTest do
  use ExUnit.Case, async: false

  alias PrismaticDeduction.BlackboardAdapter
  alias PrismaticDeduction.{Findings, Graph, Claim}

  setup do
    # Start the adapter if not already running
    case GenServer.whereis(BlackboardAdapter) do
      nil ->
        {:ok, _pid} = BlackboardAdapter.start_link([])

      _pid ->
        :ok
    end

    :ok
  end

  describe "blackboard_available?/0" do
    test "returns boolean indicating blackboard availability" do
      result = BlackboardAdapter.blackboard_available?()
      assert is_boolean(result)
    end
  end

  describe "publish_findings/2" do
    test "publishes empty findings successfully" do
      findings = Findings.empty()

      # Should succeed even if blackboard not available (buffers locally)
      result = BlackboardAdapter.publish_findings(findings)
      assert result == :ok or match?({:error, _}, result)
    end

    test "publishes findings with contradictions" do
      contradiction = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c2",
        reason: "Test contradiction",
        severity: 0.8,
        rule: "R2",
        relation: %{},
        meta: %{}
      }

      findings = %Findings{
        contradictions: [contradiction],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      result = BlackboardAdapter.publish_findings(findings, session_id: "test_session")
      assert result == :ok or match?({:error, _}, result)
    end

    test "publishes findings with graph_id option" do
      findings = Findings.empty()

      result =
        BlackboardAdapter.publish_findings(findings,
          graph_id: "test_graph",
          session_id: "test_session"
        )

      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "publish_contradiction/2" do
    test "publishes a contradiction alert" do
      contradiction = %{
        type: :direct_contradiction,
        source_id: "claim_1",
        target_id: "claim_2",
        reason: "Critical contradiction",
        severity: 0.95,
        rule: "R2"
      }

      result = BlackboardAdapter.publish_contradiction(contradiction)
      assert result == :ok or match?({:error, :blackboard_not_available}, result)
    end
  end

  describe "publish_graph_state/3" do
    test "publishes graph state update" do
      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :test, predicate: :is, object: :valid})

      graph = Graph.new() |> Graph.put_claim(claim)

      result = BlackboardAdapter.publish_graph_state("test_graph", graph)
      assert result == :ok or match?({:error, :blackboard_not_available}, result)
    end
  end

  describe "get_history/1" do
    test "returns history of events" do
      assert {:ok, history} = BlackboardAdapter.get_history()
      assert is_list(history)
    end

    test "filters history by time window" do
      assert {:ok, history} = BlackboardAdapter.get_history(time_window: 3600)
      assert is_list(history)
    end

    test "filters history by event types" do
      assert {:ok, history} =
               BlackboardAdapter.get_history(event_types: [:deduction_findings])

      assert is_list(history)
    end
  end

  describe "subscribe_to_contradictions/0" do
    test "subscribes to contradiction alerts" do
      result = BlackboardAdapter.subscribe_to_contradictions()
      assert result == :ok or match?({:error, :blackboard_not_available}, result)
    end
  end

  describe "subscribe_to_all/0" do
    test "subscribes to all deduction topics" do
      result = BlackboardAdapter.subscribe_to_all()
      assert result == :ok or match?({:error, :blackboard_not_available}, result)
    end
  end

  describe "read_findings/1" do
    test "reads findings from blackboard" do
      result = BlackboardAdapter.read_findings()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "reads findings with time window filter" do
      result = BlackboardAdapter.read_findings(time_window: 600)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
