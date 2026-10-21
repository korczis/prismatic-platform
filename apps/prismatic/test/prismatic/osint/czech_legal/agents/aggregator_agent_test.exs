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
  alias Prismatic.Test.MCPBlackboardControl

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

  # Review finding (#2094): the ISIR agent reports `active_count: nil` when a
  # proceeding's state cannot be read. `nil > 0` is true in Elixir term
  # order, so the aggregator flagged an active insolvency it did not know of.
  describe "an unknown ISIR active count" do
    test "is neither an active insolvency nor a low risk" do
      assert {:ok, risk} =
               AggregatorAgent.calculate_risk_score(%{
                 isir: %{proceedings: [%{state: :unknown}], active_count: nil}
               })

      assert risk.breakdown.insolvency_score == 0
      assert risk.insolvency_risk == :unknown
      assert risk.unknown_factors == [:isir_active_count]
    end

    test "is flagged as unknown in the aggregated summary" do
      assert {:ok, aggregated} =
               AggregatorAgent.aggregate_results("aggregator-isir-unknown", [
                 {:isir, %{proceedings: [%{state: :unknown}], active_count: nil}}
               ])

      assert "INSOLVENCY_STATE_UNKNOWN" in aggregated.summary.flags
      refute "ACTIVE_INSOLVENCY" in aggregated.summary.flags
      assert aggregated.summary.insolvency_proceedings == :unknown
    end

    test "a known active count still scores (positive control)" do
      assert {:ok, risk} =
               AggregatorAgent.calculate_risk_score(%{isir: %{active_count: 1}})

      assert risk.breakdown.insolvency_score == 40
      assert risk.unknown_factors == []
      assert risk.insolvency_risk == :medium
    end
  end

  # Review finding (#2094): a list ISIR cut off at 50 debtors left a known
  # active count of 0 when the visible cases were closed, and no ISIR result at
  # all read as zero proceedings; both came out :low.
  describe "an incomplete or missing ISIR result" do
    test "a truncated list with no visible active case is not a low risk" do
      assert {:ok, risk} =
               AggregatorAgent.calculate_risk_score(%{
                 isir: %{truncated: true, active_count: nil, active_count_at_least: 0}
               })

      assert risk.breakdown.insolvency_score == 0
      assert risk.insolvency_risk == :unknown
      assert risk.unknown_factors == [:isir_active_count]
    end

    test "a truncated list with a visible active case scores and stays flagged unknown" do
      assert {:ok, risk} =
               AggregatorAgent.calculate_risk_score(%{
                 isir: %{truncated: true, active_count: nil, active_count_at_least: 2}
               })

      assert risk.breakdown.insolvency_score == 40
      assert risk.unknown_factors == [:isir_active_count]

      assert {:ok, aggregated} =
               AggregatorAgent.aggregate_results("aggregator-isir-truncated", [
                 {:isir, %{truncated: true, active_count: nil, active_count_at_least: 2}}
               ])

      assert "ACTIVE_INSOLVENCY" in aggregated.summary.flags
      assert "INSOLVENCY_STATE_UNKNOWN" in aggregated.summary.flags
      assert aggregated.summary.insolvency_proceedings == :unknown
      assert aggregated.summary.insolvency_proceedings_at_least == 2
    end

    test "one active and one unreadable case still scores the active one" do
      assert {:ok, aggregated} =
               AggregatorAgent.aggregate_results("aggregator-isir-mixed", [
                 {:isir,
                  %{
                    proceedings: [%{state: :active}, %{state: :unknown}],
                    active_count: nil,
                    active_count_at_least: 1
                  }}
               ])

      assert aggregated.risk_assessment.breakdown.insolvency_score == 40
      assert "ACTIVE_INSOLVENCY" in aggregated.summary.flags
      assert aggregated.summary.insolvency_proceedings == :unknown
      assert aggregated.summary.insolvency_proceedings_at_least == 1
      assert {:ok, _json} = Jason.encode(aggregated.summary)
    end

    test "a truncated ISIR result aggregates from the blackboard without crashing the text summary",
         %{agent: pid} do
      investigation_id = "aggregator-isir-truncated-#{System.unique_integer([:positive])}"

      {:ok, _meta} =
        BlackboardPublisher.start_investigation(investigation_id, "25083325", agents: [:isir])

      {:ok, _entry} =
        BlackboardPublisher.publish_agent_result(investigation_id, "isir_agent", %{
          proceedings: [%{state: :active}],
          truncated: true,
          stated_count: 60,
          active_count: nil,
          active_count_at_least: 1,
          total_debt: nil
        })

      on_exit(fn -> BlackboardPublisher.cleanup_investigation(investigation_id) end)

      # The blackboard path also builds the text summary from these values.
      assert {:ok, aggregated} = AggregatorAgent.aggregate_from_blackboard(investigation_id)
      assert aggregated.summary.insolvency_proceedings == :unknown
      assert aggregated.summary.insolvency_proceedings_at_least == 1
      assert {:ok, _json} = Jason.encode(aggregated.summary)
      assert Process.alive?(pid)
    end

    test "no ISIR result at all is unknown, not zero proceedings" do
      assert {:ok, risk} = AggregatorAgent.calculate_risk_score(%{})

      assert risk.insolvency_risk == :unknown
      assert risk.unknown_factors == [:isir_active_count]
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

    test "survives a check while the Blackboard is down", %{agent: pid} = context do
      MCPBlackboardControl.stop_mcp_blackboard!(context)
      assert {:error, :blackboard_unavailable} = BlackboardPublisher.list_active_investigations()

      ref = Process.monitor(pid)
      before = :sys.get_state(pid)

      send(pid, :check_ready_investigations)
      after_check = :sys.get_state(pid)

      refute_received {:DOWN, ^ref, :process, ^pid, _reason}
      assert after_check.aggregations_processed == before.aggregations_processed
    end
  end
end
