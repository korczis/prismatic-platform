# Integration Test Helper
# Minimal setup for integration tests without full application stack

ExUnit.start()

IO.puts("🧪 Integration Test Environment Setup...")

# Start Phoenix.PubSub (required for BlackboardBridge and RepairQueue)
case Process.whereis(Prismatic.PubSub) do
  nil ->
    {:ok, _} =
      Supervisor.start_link(
        [{Phoenix.PubSub, name: Prismatic.PubSub}],
        strategy: :one_for_one,
        name: Prismatic.Integration.PubSubSupervisor
      )

    IO.puts("✅ Started Prismatic.PubSub")

  _pid ->
    IO.puts("✅ Prismatic.PubSub already running")
end

# Integration test helper module
defmodule PrismaticIntegration.TestHelpers do
  @moduledoc """
  Helper functions for integration tests.
  """

  @doc """
  Ensures a GenServer is started for a test.

  Usage:
      setup do
        ensure_genserver_started(MyGenServer)
        :ok
      end
  """
  def ensure_genserver_started(module, opts \\ []) do
    case Process.whereis(module) do
      nil ->
        {:ok, _pid} = module.start_link(opts)
        :ok

      _pid ->
        :ok
    end
  end

  @doc """
  Stops a GenServer after a test.
  """
  def stop_genserver(module) do
    case Process.whereis(module) do
      nil ->
        :ok

      pid ->
        Process.exit(pid, :normal)
        # Wait for process to terminate
        ref = Process.monitor(pid)

        receive do
          {:DOWN, ^ref, _, _, _} -> :ok
        after
          1000 -> :ok
        end
    end
  end

  @doc """
  Flushes all messages from the process mailbox.
  """
  def flush_messages do
    receive do
      _ -> flush_messages()
    after
      0 -> :ok
    end
  end
end

IO.puts("✅ Integration test environment ready")
