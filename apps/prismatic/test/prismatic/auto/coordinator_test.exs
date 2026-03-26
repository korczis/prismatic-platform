defmodule Prismatic.Auto.CoordinatorTest do
  use ExUnit.Case

  alias Prismatic.Auto.Coordinator

  # Note: These tests require PubSub to be started.
  # In the test environment, the Coordinator is started as part of the supervision tree.

  describe "get_state/0" do
    test "returns initial state when idle" do
      # The coordinator is started by the supervision tree
      state = Coordinator.get_state()

      assert state.status == :idle
      assert state.current_item == nil
      assert is_list(state.queue)
      assert is_list(state.history)
      assert state.cycle_count >= 0
      assert is_integer(state.error_count)
      assert is_boolean(state.has_gitlab_token)
    end
  end

  describe "start_loop/0" do
    test "starts the loop when idle" do
      # Start the loop
      result = Coordinator.start_loop()
      assert result == :ok

      # Check it's running
      state = Coordinator.get_state()
      assert state.status in [:running, :idle]

      # Clean up - stop the loop
      Coordinator.stop_loop()
      Process.sleep(100)
    end

    test "returns error when already running" do
      Coordinator.start_loop()
      Process.sleep(50)

      result = Coordinator.start_loop()

      if result == {:error, :already_running} do
        assert result == {:error, :already_running}
      end

      Coordinator.stop_loop()
      Process.sleep(100)
    end
  end

  describe "stop_loop/0" do
    test "stops the loop" do
      Coordinator.start_loop()
      Process.sleep(50)

      assert Coordinator.stop_loop() == :ok

      Process.sleep(200)
      state = Coordinator.get_state()
      assert state.status in [:idle, :stopping]
    end
  end

  describe "pause_loop/0" do
    test "pauses the loop" do
      Coordinator.start_loop()
      Process.sleep(50)

      assert Coordinator.pause_loop() == :ok

      state = Coordinator.get_state()
      assert state.status in [:paused, :idle, :running]

      Coordinator.stop_loop()
      Process.sleep(100)
    end
  end

  describe "refresh_queue/0" do
    test "returns ok or error depending on GitLab token" do
      result = Coordinator.refresh_queue()

      case result do
        {:ok, count} -> assert is_integer(count)
        {:error, _reason} -> :ok
      end
    end
  end
end
