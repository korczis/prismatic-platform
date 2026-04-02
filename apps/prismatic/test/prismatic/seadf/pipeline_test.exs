defmodule Prismatic.SEADF.PipelineTest do
  @moduledoc """
  Tests for Prismatic.SEADF.Pipeline GenServer.

  Tests initialization, queue management, circuit breaker state,
  and public API responses.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.Pipeline

  describe "struct" do
    test "creates pipeline struct with default values" do
      pipeline = %Pipeline{}

      assert pipeline.config == nil
      assert pipeline.execution_queue == nil
      assert pipeline.active_executions == nil
      assert pipeline.success_count == nil
      assert pipeline.failure_count == nil
      assert pipeline.rollback_count == nil
      assert pipeline.circuit_breaker_state == nil
      assert pipeline.last_execution == nil
    end

    test "creates pipeline struct with initialized values" do
      pipeline = %Pipeline{
        config: %{},
        execution_queue: :queue.new(),
        active_executions: %{},
        success_count: 0,
        failure_count: 0,
        rollback_count: 0,
        circuit_breaker_state: :closed,
        last_execution: nil
      }

      assert pipeline.circuit_breaker_state == :closed
      assert pipeline.success_count == 0
      assert :queue.len(pipeline.execution_queue) == 0
      assert map_size(pipeline.active_executions) == 0
    end
  end

  describe "start_link/1" do
    test "starts pipeline with config" do
      config = %{}
      assert {:ok, pid} = Pipeline.start_link(config)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_status/0" do
    test "returns initial status after startup" do
      {:ok, _pid} = Pipeline.start_link(%{})

      status = Pipeline.get_status()

      assert status.queue_length == 0
      assert status.active_executions == 0
      assert status.success_count == 0
      assert status.failure_count == 0
      assert status.rollback_count == 0
      assert status.circuit_breaker_state == :closed
      assert status.last_execution == nil
    after
      try do
        GenServer.stop(Pipeline)
      rescue
        _ -> :ok
      end
    end
  end

  describe "queue_opportunities/2" do
    test "queues opportunities without error" do
      {:ok, _pid} = Pipeline.start_link(%{})

      opportunities = [
        %{id: "opp-1", description: "Fix credo violation", priority_score: 85},
        %{id: "opp-2", description: "Add typespec", priority_score: 60}
      ]

      assert :ok = Pipeline.queue_opportunities(opportunities, :auto_execute)

      # Give cast time to process
      Process.sleep(50)

      status = Pipeline.get_status()
      assert status.queue_length == 2
    after
      try do
        GenServer.stop(Pipeline)
      rescue
        _ -> :ok
      end
    end

    test "queue_opportunity/2 queues single opportunity" do
      {:ok, _pid} = Pipeline.start_link(%{})

      opportunity = %{id: "opp-1", description: "Fix issue", priority_score: 90}
      assert :ok = Pipeline.queue_opportunity(opportunity, :auto_execute)

      Process.sleep(50)

      status = Pipeline.get_status()
      assert status.queue_length == 1
    after
      try do
        GenServer.stop(Pipeline)
      rescue
        _ -> :ok
      end
    end
  end

  describe "emergency_stop/0" do
    test "clears queue and opens circuit breaker" do
      {:ok, _pid} = Pipeline.start_link(%{})

      # Queue some items first
      opportunities = [
        %{id: "opp-1", priority_score: 85},
        %{id: "opp-2", priority_score: 60}
      ]

      Pipeline.queue_opportunities(opportunities, :auto_execute)
      Process.sleep(50)

      # Emergency stop
      assert :ok = Pipeline.emergency_stop()

      status = Pipeline.get_status()
      assert status.queue_length == 0
      assert status.active_executions == 0
      assert status.circuit_breaker_state == :open
    after
      try do
        GenServer.stop(Pipeline)
      rescue
        _ -> :ok
      end
    end
  end

  describe "force_execute/1" do
    test "returns error for non-existent opportunity" do
      {:ok, _pid} = Pipeline.start_link(%{})

      assert {:error, :opportunity_not_found} = Pipeline.force_execute("non-existent-id")
    after
      try do
        GenServer.stop(Pipeline)
      rescue
        _ -> :ok
      end
    end
  end
end
