defmodule Prismatic.OSINT.CzechLegal.Agents.AggregatorAgentTest do
  @moduledoc """
  Regressions (GitLab #2094, item 9):

    * `aggregate_from_blackboard/1` sent `{:aggregate_from_blackboard, id}` while
      the server only matched `{:aggregatefrom_blackboard, id}`, so every call
      crashed the agent and exited the caller;
    * the periodic readiness check called `aggregate_from_blackboard/1` from
      inside the agent's own `handle_info/2` — a call to itself that exits with
      `:calling_self` as soon as one investigation is ready.

  The agent is registered under its module name and the blackboard is the
  application-wide `Prismatic.MCP.Blackboard`, so this module runs synchronously.
  """
  use ExUnit.Case, async: false

  doctest Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent

  alias Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent
  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  setup do
    pid = start_supervised!({AggregatorAgent, [name: AggregatorAgent]})
    %{agent: pid}
  end

  defp ready_investigation do
    investigation_id = "aggregator-regression-#{System.unique_integer([:positive])}"

    {:ok, _meta} =
      BlackboardPublisher.start_investigation(investigation_id, "25725882", agents: [:executors])

    {:ok, _entry} =
      BlackboardPublisher.publish_agent_result(investigation_id, "executors_agent", %{
        proceedings: [%{debtor_name: "Jan Novák", case_number: "EX 1/2026"}],
        active_count: 1,
        total_debt: 1_500_000
      })

    on_exit(fn -> BlackboardPublisher.cleanup_investigation(investigation_id) end)
    investigation_id
  end

  describe "aggregate_from_blackboard/1" do
    test "replies {:error, :not_ready} for an unknown investigation instead of exiting",
         %{agent: pid} do
      assert {:error, :not_ready} =
               AggregatorAgent.aggregate_from_blackboard("aggregator-regression-unknown")

      assert Process.alive?(pid)
    end

    test "aggregates an investigation whose agents have all reported", %{agent: pid} do
      investigation_id = ready_investigation()

      assert {:ok, aggregated} = AggregatorAgent.aggregate_from_blackboard(investigation_id)
      assert aggregated.investigation_id == investigation_id
      assert aggregated.sources_checked == [:executors]
      assert Process.alive?(pid)
    end
  end

  describe "periodic readiness check" do
    test "aggregates a ready investigation without calling itself", %{agent: pid} do
      investigation_id = ready_investigation()
      ref = Process.monitor(pid)

      send(pid, :check_ready_investigations)
      # A synchronous request queued behind the check: it returns only once the
      # check has been handled, or exits if the check killed the agent.
      _state = :sys.get_state(pid)

      refute_received {:DOWN, ^ref, :process, ^pid, _reason}
      assert {:ok, %{status: :completed}} = BlackboardPublisher.get_metadata(investigation_id)
    end
  end
end
