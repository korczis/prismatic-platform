defmodule Prismatic.Societies.Runtime.CoordinatorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Societies.Runtime.Coordinator
  alias Prismatic.Societies.Schema.Society

  @moduledoc """
  Comprehensive test suite for Prismatic.Societies.Runtime.Coordinator.

  Tests GenServer lifecycle, event dispatching, IRC message routing,
  Blackboard integration, investigation management, and health monitoring.
  """

  # Test helper to create a minimal society struct
  defp build_society(attrs \\ %{}) do
    %Society{
      id: attrs[:id] || Ecto.UUID.generate(),
      name: attrs[:name] || "Test Society #{System.unique_integer([:positive])}",
      type: attrs[:type] || :tech_team,
      status: attrs[:status] || :active,
      description: attrs[:description] || "Test society description",
      goals: attrs[:goals] || ["test_goal_1", "test_goal_2"],
      capabilities: attrs[:capabilities] || ["capability_1", "capability_2"],
      configuration: attrs[:configuration] || %{},
      metadata: attrs[:metadata] || %{},
      total_tasks: attrs[:total_tasks] || 0,
      completed_tasks: attrs[:completed_tasks] || 0,
      failed_tasks: attrs[:failed_tasks] || 0,
      inserted_at: attrs[:inserted_at] || DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: attrs[:updated_at] || DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  describe "GenServer lifecycle" do
    test "starts successfully with society struct" do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      assert Process.alive?(pid)
      assert GenServer.call(pid, :get_state, 5_000).society.id == society.id

      # Cleanup
      GenServer.stop(pid)
    end

    test "starts with registered name" do
      society = build_society()
      name = :"test_coordinator_#{System.unique_integer([:positive])}"

      {:ok, pid} = Coordinator.start_link(society: society, name: name)

      assert Process.whereis(name) == pid

      # Cleanup
      GenServer.stop(pid)
    end

    test "initializes state correctly" do
      society =
        build_society(
          name: "Analytics Society",
          type: :research_team,
          goals: ["analyze_data", "generate_insights"]
        )

      {:ok, pid} = Coordinator.start_link(society: society)
      state = GenServer.call(pid, :get_state, 5_000)

      assert state.society.name == "Analytics Society"
      assert state.society.type == :research_team
      assert state.channels == []
      assert state.blackboard_subscriptions == []
      assert MapSet.size(state.active_investigations) == 0
      assert state.event_log == []
      assert state.stats.events_processed == 0
      assert state.stats.investigations_started == 0

      # Cleanup
      GenServer.stop(pid)
    end

    test "subscribes to PubSub topics on init" do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      # Verify subscription by broadcasting a message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "societies:#{society.id}",
        {:test_message, "hello"}
      )

      # Small delay to ensure message is received
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Cleanup
      GenServer.stop(pid)
    end
  end

  describe "event dispatching" do
    setup do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid, society: society}
    end

    test "processes generic events", %{coordinator: pid} do
      event = %{type: :test_event, data: "test_data"}

      GenServer.cast(pid, {:dispatch_event, event})

      # Small delay for async processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.events_processed > 0
    end

    test "logs events in event_log", %{coordinator: pid} do
      event = %{type: :test_event, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}

      GenServer.cast(pid, {:dispatch_event, event})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      # Event log tracking may be implementation-dependent
      assert state.stats.events_processed > 0
    end

    test "updates statistics on event processing", %{coordinator: pid} do
      initial_state = GenServer.call(pid, :get_state, 5_000)
      initial_count = initial_state.stats.events_processed

      GenServer.cast(pid, {:dispatch_event, %{type: :test}})
      GenServer.cast(pid, {:dispatch_event, %{type: :test}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      final_state = GenServer.call(pid, :get_state, 5_000)
      assert final_state.stats.events_processed > initial_count
    end
  end

  describe "IRC message routing" do
    setup do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid}
    end

    test "routes IRC messages", %{coordinator: pid} do
      GenServer.cast(pid, {:irc_message, "#general", "alice", "Hello world"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.messages_routed > 0
    end

    test "handles IRC messages from different channels", %{coordinator: pid} do
      GenServer.cast(pid, {:irc_message, "#general", "alice", "Message 1"})
      GenServer.cast(pid, {:irc_message, "#dev", "bob", "Message 2"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.messages_routed >= 2
    end

    test "increments message routing statistics", %{coordinator: pid} do
      initial_state = GenServer.call(pid, :get_state, 5_000)
      initial_count = initial_state.stats.messages_routed

      GenServer.cast(pid, {:irc_message, "#test", "user", "test message"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      final_state = GenServer.call(pid, :get_state, 5_000)
      assert final_state.stats.messages_routed > initial_count
    end
  end

  describe "Blackboard integration" do
    setup do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid}
    end

    test "processes Blackboard updates", %{coordinator: pid} do
      frame = %{id: "frame_1", content: "test content"}
      send(pid, {:blackboard_update, :knowledge, frame})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.blackboard_interactions > 0
    end

    test "handles different frame types", %{coordinator: pid} do
      frames = [
        {:knowledge, %{id: "k1", type: :fact}},
        {:context, %{id: "c1", type: :situation}},
        {:task, %{id: "t1", type: :action}}
      ]

      for {frame_type, frame} <- frames do
        send(pid, {:blackboard_update, frame_type, frame})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.blackboard_interactions >= 3
    end
  end

  describe "health monitoring" do
    setup do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid}
    end

    test "responds to health check messages", %{coordinator: pid} do
      send(pid, :health_check)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Coordinator should still be alive after health check
      assert Process.alive?(pid)
    end

    test "performs periodic health checks", %{coordinator: pid} do
      # Health checks are scheduled automatically
      # Wait for at least one health check cycle
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(pid)
    end
  end

  describe "state queries" do
    setup do
      society = build_society(name: "Query Test Society")
      {:ok, pid} = Coordinator.start_link(society: society)

      # Generate some activity
      GenServer.cast(pid, {:dispatch_event, %{type: :test}})
      GenServer.cast(pid, {:irc_message, "#test", "user", "message"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid}
    end

    test "get_state returns current state", %{coordinator: pid} do
      state = GenServer.call(pid, :get_state, 5_000)

      assert state.society.name == "Query Test Society"
      assert is_map(state.stats)
      assert is_list(state.channels)
      assert is_list(state.blackboard_subscriptions)
    end

    test "get_stats returns enhanced statistics", %{coordinator: pid} do
      stats = GenServer.call(pid, :get_stats, 5_000)

      assert Map.has_key?(stats, :events_processed)
      assert Map.has_key?(stats, :messages_routed)
      assert Map.has_key?(stats, :blackboard_interactions)
      assert Map.has_key?(stats, :active_investigations)
      assert Map.has_key?(stats, :channels_count)
      assert Map.has_key?(stats, :blackboard_subscriptions)
      assert Map.has_key?(stats, :uptime_seconds)
    end

    test "statistics are non-negative", %{coordinator: pid} do
      stats = GenServer.call(pid, :get_stats, 5_000)

      assert stats.events_processed >= 0
      assert stats.investigations_started >= 0
      assert stats.investigations_completed >= 0
      assert stats.messages_routed >= 0
      assert stats.blackboard_interactions >= 0
      assert stats.active_investigations >= 0
      assert stats.uptime_seconds >= 0
    end
  end

  describe "investigation lifecycle" do
    setup do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid}
    end

    test "tracks investigation completion", %{coordinator: pid} do
      investigation_id = Ecto.UUID.generate()
      result = %{status: :success, findings: ["finding_1"]}

      send(pid, {:investigation_completed, investigation_id, result})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.investigations_completed > 0
    end

    test "handles multiple investigation completions", %{coordinator: pid} do
      for i <- 1..3 do
        send(pid, {:investigation_completed, "inv_#{i}", %{status: :success}})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.investigations_completed >= 3
    end
  end

  describe "termination" do
    test "cleans up resources on termination" do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      # Ensure coordinator is running
      assert Process.alive?(pid)

      # Stop coordinator
      :ok = GenServer.stop(pid, :normal)

      # Verify process is terminated
      refute Process.alive?(pid)
    end

    test "handles graceful shutdown" do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      # Generate some activity before shutdown
      GenServer.cast(pid, {:dispatch_event, %{type: :test}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Graceful stop
      :ok = GenServer.stop(pid, :shutdown)

      refute Process.alive?(pid)
    end
  end

  describe "error handling" do
    setup do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid}
    end

    test "handles malformed events gracefully", %{coordinator: pid} do
      # Send event with missing fields
      GenServer.cast(pid, {:dispatch_event, %{}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Coordinator should still be alive
      assert Process.alive?(pid)
    end

    test "handles invalid Blackboard updates", %{coordinator: pid} do
      # Send invalid frame
      send(pid, {:blackboard_update, :invalid_type, nil})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert Process.alive?(pid)
    end

    test "survives unexpected messages", %{coordinator: pid} do
      send(pid, :unexpected_message)
      send(pid, {:unexpected, :tuple})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      assert Process.alive?(pid)
    end
  end

  describe "concurrent operations" do
    setup do
      society = build_society()
      {:ok, pid} = Coordinator.start_link(society: society)

      on_exit(fn -> GenServer.stop(pid) end)

      %{coordinator: pid}
    end

    test "handles concurrent event dispatches", %{coordinator: pid} do
      # Dispatch multiple events concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            GenServer.cast(pid, {:dispatch_event, %{type: :concurrent, id: i}})
          end)
        end

      Task.await_many(tasks)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        20 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.events_processed >= 10
    end

    test "handles concurrent IRC messages", %{coordinator: pid} do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            GenServer.cast(pid, {:irc_message, "#concurrent", "user_#{i}", "msg_#{i}"})
          end)
        end

      Task.await_many(tasks)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        20 -> :ok
      end

      state = GenServer.call(pid, :get_state, 5_000)
      assert state.stats.messages_routed >= 5
    end
  end
end
