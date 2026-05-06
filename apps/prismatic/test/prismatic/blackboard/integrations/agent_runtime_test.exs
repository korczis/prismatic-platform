defmodule Prismatic.Blackboard.Integrations.AgentRuntimeTest do
  @moduledoc """
  Tests for the explicit-record + telemetry-driven paths of the agent
  runtime integration.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.Integrations.AgentRuntime, as: Integration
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

    {:ok, board} = Blackboard.create_board(%{name: "Agent board", workspace: :osint})
    %{board: board}
  end

  describe "infer_entry_type/2" do
    test "maps known agent ids" do
      assert Integration.infer_entry_type("osint-engines-specialist") == :observation
      assert Integration.infer_entry_type("email-intelligence-specialist") == :evidence
      assert Integration.infer_entry_type("risk-intelligence-commander") == :claim
      assert Integration.infer_entry_type("identity-intelligence-commander") == :hypothesis
    end

    test "falls back to :artifact for unknown agents" do
      assert Integration.infer_entry_type("unknown-agent-2026") == :artifact
    end
  end

  describe "record_agent_result/4" do
    test "creates an :observation entry with derived provenance", %{board: board} do
      assert {:ok, entry} =
               Integration.record_agent_result(
                 board.id,
                 "osint-engines-specialist",
                 %{"summary" => "found 3 social profiles"},
                 run_id: "run-1",
                 model: "claude-3.5-sonnet",
                 confidence: 0.91
               )

      assert entry.type == :observation
      assert entry.body["summary"] == "found 3 social profiles"
      assert entry.confidence == 0.91
      assert entry.provenance["agent_id"] == "osint-engines-specialist"
      assert entry.provenance["model"] == "claude-3.5-sonnet"
      assert entry.provenance["run_id"] == "run-1"
    end

    test "string result is wrapped into body.summary", %{board: board} do
      assert {:ok, entry} =
               Integration.record_agent_result(
                 board.id,
                 "osint-engines-specialist",
                 "raw text result"
               )

      assert entry.body["summary"] == "raw text result"
    end

    test "explicit :entry_type overrides inference", %{board: board} do
      assert {:ok, entry} =
               Integration.record_agent_result(
                 board.id,
                 "osint-engines-specialist",
                 %{"summary" => "x"},
                 entry_type: :evidence
               )

      assert entry.type == :evidence
    end

    test "idempotent on derived run_id+agent_id key", %{board: board} do
      attrs = %{"summary" => "deterministic output"}

      {:ok, e1} =
        Integration.record_agent_result(board.id, "email-intelligence-specialist", attrs,
          run_id: "run-2"
        )

      {:ok, e2} =
        Integration.record_agent_result(board.id, "email-intelligence-specialist", attrs,
          run_id: "run-2"
        )

      assert e1.id == e2.id
    end

    test "rejects bogus arguments" do
      assert {:error, :invalid_arguments} =
               Integration.record_agent_result(nil, nil, nil, [])
    end
  end

  describe "attach/0 telemetry handler" do
    test "auto-appends when board_id+agent_id+result are in metadata", %{board: board} do
      Integration.attach()

      :telemetry.execute(
        [:prismatic, :agents, :execute, :stop],
        %{duration: 10_000, count: 1},
        %{
          board_id: board.id,
          agent_id: "osint-engines-specialist",
          task_type: :osint_search,
          model: "claude-3.5-sonnet",
          run_id: "run-tele",
          result: %{"summary" => "telemetry-driven append"}
        }
      )

      # let the synchronous handler finish (it runs inside :telemetry.execute)
      Process.sleep(20)

      {:ok, entries, _meta} =
        Blackboard.list_entries(board.id, %{type: :observation})

      assert Enum.any?(entries, &(get_in(&1.body, ["summary"]) == "telemetry-driven append"))
    end

    test "no-ops gracefully when board_id is missing in metadata" do
      Integration.attach()

      :telemetry.execute(
        [:prismatic_agents, :task, :completed],
        %{duration: 5},
        %{agent_id: "x"}
      )

      :ok
    end
  end
end
