defmodule PrismaticDd.SchedulerTest do
  use ExUnit.Case, async: false

  alias PrismaticDd.Scheduler

  # The Scheduler GenServer manages periodic refresh cycles.
  # We test the GenServer API and state management.

  setup do
    # Ensure Scheduler is started (may already be running from application start)
    case GenServer.whereis(Scheduler) do
      nil ->
        # Start with disabled scheduler so it doesn't trigger real pipelines
        Application.put_env(:prismatic_dd, :scheduler, enabled: false, intervals: %{})
        {:ok, _pid} = Scheduler.start_link([])
        :ok

      _pid ->
        :ok
    end

    :ok
  end

  describe "status/0" do
    test "returns {:ok, map} with expected keys" do
      {:ok, status} = Scheduler.status()

      assert is_map(status)
      assert Map.has_key?(status, :enabled)
      assert Map.has_key?(status, :paused)
      assert Map.has_key?(status, :intervals)
      assert Map.has_key?(status, :next_runs)
      assert Map.has_key?(status, :active_runs)
      assert Map.has_key?(status, :last_runs)
    end

    test "enabled is a boolean" do
      {:ok, status} = Scheduler.status()
      assert is_boolean(status.enabled)
    end

    test "paused is a boolean" do
      {:ok, status} = Scheduler.status()
      assert is_boolean(status.paused)
    end

    test "intervals is a map" do
      {:ok, status} = Scheduler.status()
      assert is_map(status.intervals)
    end

    test "active_runs is a list" do
      {:ok, status} = Scheduler.status()
      assert is_list(status.active_runs)
    end

    test "last_runs is a map" do
      {:ok, status} = Scheduler.status()
      assert is_map(status.last_runs)
    end
  end

  describe "pause/0 and resume/0" do
    test "pause sets paused to true" do
      :ok = Scheduler.pause()
      {:ok, status} = Scheduler.status()
      assert status.paused == true
    end

    test "resume sets paused to false" do
      Scheduler.pause()
      :ok = Scheduler.resume()
      {:ok, status} = Scheduler.status()
      assert status.paused == false
    end

    test "pause clears next_runs" do
      :ok = Scheduler.pause()
      {:ok, status} = Scheduler.status()
      assert status.next_runs == %{}
    end

    test "pause then resume cycle" do
      :ok = Scheduler.pause()
      {:ok, paused_status} = Scheduler.status()
      assert paused_status.paused == true

      :ok = Scheduler.resume()
      {:ok, resumed_status} = Scheduler.status()
      assert resumed_status.paused == false
    end

    test "double pause is idempotent" do
      :ok = Scheduler.pause()
      :ok = Scheduler.pause()
      {:ok, status} = Scheduler.status()
      assert status.paused == true
    end

    test "double resume is idempotent" do
      :ok = Scheduler.resume()
      :ok = Scheduler.resume()
      {:ok, status} = Scheduler.status()
      assert status.paused == false
    end
  end

  describe "trigger/1" do
    test "trigger returns :ok" do
      # trigger is a cast, so it returns :ok immediately
      assert :ok = Scheduler.trigger(:forbes)
    end

    test "trigger accepts any atom group" do
      assert :ok = Scheduler.trigger(:parliament)
      assert :ok = Scheduler.trigger(:senate)
      assert :ok = Scheduler.trigger(:local_gov)
    end
  end

  describe "handle_info/2 - pipeline_complete" do
    test "removes group from active_runs on pipeline_complete" do
      # Trigger a group to add it to active_runs
      Scheduler.trigger(:forbes)
      Process.sleep(50)

      # Simulate pipeline completion
      send(GenServer.whereis(Scheduler), {:pipeline_complete, :forbes, {:ok, %{}}})
      Process.sleep(50)

      {:ok, status} = Scheduler.status()
      refute :forbes in status.active_runs
    end

    test "records last_run info on pipeline_complete" do
      send(GenServer.whereis(Scheduler), {:pipeline_complete, :test_group, {:ok, %{"total" => 42}}})
      Process.sleep(50)

      {:ok, status} = Scheduler.status()
      assert Map.has_key?(status.last_runs, :test_group)
      last_run = status.last_runs[:test_group]
      assert Map.has_key?(last_run, :completed_at)
      assert Map.has_key?(last_run, :result)
    end
  end

  describe "handle_info/2 - unknown messages" do
    test "ignores unknown messages gracefully" do
      pid = GenServer.whereis(Scheduler)
      send(pid, :unknown_message)
      send(pid, {:unexpected, "data"})

      # Should still respond normally
      {:ok, _status} = Scheduler.status()
    end
  end
end
