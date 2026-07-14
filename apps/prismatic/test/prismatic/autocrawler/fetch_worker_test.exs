defmodule Prismatic.AutoCrawler.FetchWorkerTest do
  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.FetchWorker

  # Minimal Planner stub: FetchWorker.init/1 immediately sends itself
  # :fetch_next, which synchronously calls Planner.get_next_url/1 on the
  # configured planner. A real Planner (or a plain test pid) is needed so
  # that call doesn't block the worker's mailbox indefinitely.
  defmodule EmptyPlannerStub do
    use GenServer

    def start_link, do: GenServer.start_link(__MODULE__, :ok)

    @impl GenServer
    def init(:ok), do: {:ok, :ok}

    @impl GenServer
    def handle_call(:get_next_url, _from, state), do: {:reply, {:empty}, state}
  end

  test "module loaded" do
    assert Code.ensure_loaded?(FetchWorker)
  end

  test "starts, reports stats and status, and stops cleanly" do
    worker_id = "test_worker_#{System.unique_integer([:positive])}"
    {:ok, planner} = EmptyPlannerStub.start_link()

    {:ok, pid} = FetchWorker.start_link(worker_id: worker_id, planner: planner)

    stats = FetchWorker.get_stats(pid)
    assert stats.requests_made == 0
    assert stats.requests_successful == 0
    assert stats.requests_failed == 0

    status = FetchWorker.get_status(pid)
    assert is_map(status)

    assert :ok = FetchWorker.stop(pid)
  end
end
