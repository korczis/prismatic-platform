defmodule Prismatic.AutoCrawler.FetchWorkerTest do
  @moduledoc """
  Unit tests for the FetchWorker GenServer.

  A stub planner that always reports an empty queue keeps the worker idle
  (it reschedules :fetch_next instead of performing real HTTP fetches), so we
  can assert the worker's lifecycle and the shape of its stats/status replies
  without any network access or the full crawler supervision tree.
  """
  use ExUnit.Case, async: false

  alias Prismatic.AutoCrawler.FetchWorker

  @moduletag :unit

  # Minimal planner that answers get_next_url/1 with an empty queue, so the
  # worker's fetch loop idles and never starts a real fetch.
  defmodule EmptyPlanner do
    use GenServer

    def start_link(_), do: GenServer.start_link(__MODULE__, nil)

    @impl true
    def init(_), do: {:ok, nil}

    @impl true
    def handle_call(:get_next_url, _from, state), do: {:reply, {:empty}, state}
  end

  setup do
    # WorkerRegistry is normally started by FetchSupervisor; start it here if
    # the application supervision tree is not running in this test context.
    case Registry.start_link(keys: :unique, name: Prismatic.AutoCrawler.WorkerRegistry) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    {:ok, planner} = EmptyPlanner.start_link(nil)
    worker_id = "test-worker-#{System.unique_integer([:positive])}"

    {:ok, worker} = FetchWorker.start_link(worker_id: worker_id, planner: planner)

    on_exit(fn ->
      if Process.alive?(worker), do: FetchWorker.stop(worker)
    end)

    {:ok, worker: worker, worker_id: worker_id}
  end

  describe "get_stats/1" do
    test "reports a zeroed stats map carrying the worker id", %{
      worker: worker,
      worker_id: worker_id
    } do
      stats = FetchWorker.get_stats(worker)

      assert stats.worker_id == worker_id
      assert stats.requests_made == 0
      assert stats.requests_successful == 0
      assert stats.requests_failed == 0
      assert stats.circuit_breakers == 0
      assert stats.rate_limiters == 0
    end
  end

  describe "get_status/1" do
    test "reports no in-flight fetch and empty breaker/limiter state", %{
      worker: worker,
      worker_id: worker_id
    } do
      status = FetchWorker.get_status(worker)

      assert status.worker_id == worker_id
      assert status.current_fetch == nil
      assert status.circuit_breaker_states == %{}
      assert status.rate_limiter_states == %{}
    end
  end

  describe "stop/1" do
    test "shuts the worker down cleanly", %{worker: worker} do
      assert :ok = FetchWorker.stop(worker)
      refute Process.alive?(worker)
    end
  end
end
