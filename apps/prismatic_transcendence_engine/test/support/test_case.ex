defmodule PrismaticTranscendenceEngine.TestCase do
  @moduledoc """
  Test case template for the transcendence engine tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use ExUnit.Case, async: true
      import PrismaticTranscendenceEngine.TestConfig
      import PrismaticTranscendenceEngine.TestCase

      alias PrismaticTranscendenceEngine.{
        TranscendenceEngine,
        CapabilityDiscoverer,
        EvolutionOrchestrator,
        TranscendentIntegrator,
        TranscendenceMonitor,
        ApprovalQueue,
        RollbackManager
      }
    end
  end

  def start_test_genserver(module, opts \\ []) do
    name = :"#{module}_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = module.start_link([{:name, name} | opts])
    {pid, name}
  end

  def stop_test_genserver(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      GenServer.stop(pid)
    end
  end

  def wait_for_process(pid, timeout \\ 5000) do
    ref = Process.monitor(pid)
    receive do
      {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
    after
      timeout -> {:error, :timeout}
    end
  end

  def assert_eventually(assertion_fun, timeout \\ 5000, interval \\ 100) do
    end_time = System.monotonic_time(:millisecond) + timeout

    do_assert_eventually(assertion_fun, end_time, interval)
  end

  defp do_assert_eventually(assertion_fun, end_time, interval) do
    try do
      assertion_fun.()
    rescue
      ExUnit.AssertionError ->
        if System.monotonic_time(:millisecond) < end_time do
          Process.sleep(interval)
          do_assert_eventually(assertion_fun, end_time, interval)
        else
          assertion_fun.()
        end
    end
  end
end