defmodule PrismaticAgents.SupremeCoordination.StrategicCommandTest do
  @moduledoc """
  Tests for PrismaticAgents.SupremeCoordination.StrategicCommand GenServer.
  """

  use ExUnit.Case, async: true

  alias PrismaticAgents.SupremeCoordination.StrategicCommand

  describe "capabilities/0" do
    test "returns list of strategic capabilities" do
      capabilities = StrategicCommand.capabilities()

      assert is_list(capabilities)
      assert :strategic_planning in capabilities
      assert :multi_agent_orchestration in capabilities
      assert :resource_allocation in capabilities
      assert :mission_planning in capabilities
      assert :risk_assessment in capabilities
      assert :supreme_coordination in capabilities
    end
  end

  describe "execute/2" do
    test "returns error for unsupported task type" do
      task = %{type: :unknown_task, params: %{}}
      assert {:error, :unsupported_task} = StrategicCommand.execute(task, %{})
    end
  end

  describe "struct" do
    test "has expected fields" do
      command = %StrategicCommand{}

      assert Map.has_key?(command, :agent_id)
      assert Map.has_key?(command, :status)
      assert Map.has_key?(command, :active_missions)
      assert Map.has_key?(command, :mission_history)
      assert Map.has_key?(command, :capabilities)
      assert Map.has_key?(command, :last_activity)
    end

    test "all fields default to nil" do
      command = %StrategicCommand{}

      assert command.agent_id == nil
      assert command.status == nil
      assert command.active_missions == nil
    end
  end
end
