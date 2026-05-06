defmodule Prismatic.Blackboard.Integrations.DecisionPipelineTest do
  @moduledoc """
  Tests for the explicit-record path of the Decision pipeline integration.
  Telemetry observer is exercised separately to avoid coupling to upstream
  emitter shape (see moduledoc on the integration module).
  """

  use ExUnit.Case, async: false

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.Integrations.DecisionPipeline, as: Integration
  alias Prismatic.Blackboard.Store

  setup do
    previous = Application.get_env(:prismatic, :blackboard_store)
    Application.put_env(:prismatic, :blackboard_store, Store.ETS)
    Store.ETS.reset!()

    on_exit(fn ->
      if previous do
        Application.put_env(:prismatic, :blackboard_store, previous)
      else
        Application.delete_env(:prismatic, :blackboard_store)
      end

      Store.ETS.reset!()
      Integration.detach()
    end)

    {:ok, board} = Blackboard.create_board(%{name: "Decision board", workspace: :decision})
    %{board: board}
  end

  describe "record_decision/3 with %Decision{}-shaped struct" do
    test "writes a :decision entry with provenance and idempotency", %{board: board} do
      decision = %{
        __struct__: FakeDecisionStruct,
        id: "11111111-1111-1111-1111-111111111111",
        decision: :proceed,
        confidence: 0.78,
        explanation: %{"reasoning" => "All evidence supports proceeding."},
        metadata: %{source: :test, created_at: ~U[2026-05-06 12:00:00.000000Z]}
      }

      assert {:ok, entry} = Integration.record_decision(board.id, decision)

      assert entry.type == :decision
      assert entry.confidence == 0.78
      assert entry.body["verdict"] == "proceed"
      assert entry.body["decision_pipeline_id"] == decision.id
      assert entry.body["rationale"] == "All evidence supports proceeding."
      assert entry.provenance["source"] == "decision_pipeline"
      assert entry.provenance["decision_id"] == decision.id
      assert entry.idempotency_key == decision.id
    end

    test "second invocation with same decision is idempotent", %{board: board} do
      decision = %{
        __struct__: FakeDecisionStruct,
        id: "22222222-2222-2222-2222-222222222222",
        decision: "review",
        confidence: 0.42,
        explanation: %{},
        metadata: %{}
      }

      {:ok, entry1} = Integration.record_decision(board.id, decision)
      {:ok, entry2} = Integration.record_decision(board.id, decision)

      assert entry1.id == entry2.id
    end

    test "accepts a plain map (no struct)", %{board: board} do
      decision = %{
        id: "33333333-3333-3333-3333-333333333333",
        decision: :reject,
        confidence: 0.12,
        explanation: %{},
        metadata: %{}
      }

      assert {:ok, entry} = Integration.record_decision(board.id, decision)
      assert entry.type == :decision
      assert entry.body["verdict"] == "reject"
    end

    test "rejects when decision_id missing", %{board: board} do
      decision = %{decision: "x", confidence: 0.5, explanation: %{}, metadata: %{}}

      assert {:error, :missing_decision_id} =
               Integration.record_decision(board.id, decision)
    end
  end

  describe "attach/0 telemetry observer" do
    test "attach is idempotent" do
      assert :ok = Integration.attach()
      assert :ok = Integration.attach()
      assert :ok = Integration.detach()
    end

    test "observer emits a Blackboard-namespaced telemetry event on decision complete" do
      Integration.attach()
      test_pid = self()

      :telemetry.attach(
        "test-decision-observer-#{System.unique_integer([:positive])}",
        [:prismatic, :blackboard, :integration, :decision, :observed],
        fn _event, measurements, metadata, _ ->
          send(test_pid, {:observed, measurements, metadata})
        end,
        nil
      )

      :telemetry.execute(
        [:prismatic, :decision, :complete],
        %{duration: 12_345, confidence: 0.91, error_count: 0},
        %{decision_id: "abc", domain: :test, status: :success}
      )

      assert_receive {:observed, measurements, metadata}, 500
      assert measurements.confidence == 0.91
      assert metadata.decision_id == "abc"
    end

    test "auto-appends a :decision entry when decision_metadata.board_id is present", %{
      board: board
    } do
      Integration.attach()

      decision_id = "auto-append-#{System.unique_integer([:positive])}"

      :telemetry.execute(
        [:prismatic, :decision, :complete],
        %{duration: 1_000, confidence: 0.88, error_count: 0},
        %{
          decision_id: decision_id,
          domain: :due_diligence,
          decision_type: :proceed,
          status: :ok,
          source: :test,
          escalation?: false,
          decision_metadata: %{board_id: board.id, source: :test, board_owner: "qa"}
        }
      )

      # Telemetry handlers run synchronously inside :telemetry.execute/3, so the
      # entry should be queryable immediately.
      {:ok, entries, _meta} =
        Blackboard.list_entries(board.id, %{type: :decision})

      auto_appended =
        Enum.find(entries, fn e ->
          Map.get(e.body, "decision_pipeline_id") == decision_id
        end)

      assert auto_appended
      assert auto_appended.body["verdict"] == "proceed"
      assert auto_appended.confidence == 0.88
    end

    test "skips auto-append when status is not :ok", %{board: board} do
      Integration.attach()

      decision_id = "skip-failed-#{System.unique_integer([:positive])}"

      :telemetry.execute(
        [:prismatic, :decision, :complete],
        %{duration: 1_000, confidence: 0.0, error_count: 1},
        %{
          decision_id: decision_id,
          domain: :due_diligence,
          decision_type: :error,
          status: :error,
          source: :test,
          escalation?: false,
          decision_metadata: %{board_id: board.id}
        }
      )

      {:ok, entries, _meta} =
        Blackboard.list_entries(board.id, %{type: :decision})

      refute Enum.any?(entries, fn e ->
               Map.get(e.body, "decision_pipeline_id") == decision_id
             end)
    end

    test "no-op when decision_metadata.board_id is missing", %{board: _board} do
      Integration.attach()
      # Just exercising the path; no assertion needed beyond non-crash.
      :telemetry.execute(
        [:prismatic, :decision, :complete],
        %{duration: 100, confidence: 0.5, error_count: 0},
        %{decision_id: "x", status: :ok, decision_metadata: %{}}
      )

      :ok
    end
  end
end

defmodule FakeDecisionStruct do
  # Stand-in for `Prismatic.Decision` struct to keep this test free of the
  # cross-app dependency on `prismatic_core`.
  defstruct [:id, :decision, :confidence, :explanation, :metadata]
end
