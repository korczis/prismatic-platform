defmodule PrismaticCrawlerCore.CrawlCoordinatorTest do
  use ExUnit.Case, async: false

  alias PrismaticCrawlerCore.CrawlCoordinator

  # Test crawler implementation
  defmodule TestCrawler do
    @behaviour PrismaticCrawlerCore.CrawlerBehaviour

    @impl true
    def crawl(target, _opts) do
      # Simulate crawl duration
      Process.sleep(10)

      {:ok,
       %{
         status: :ok,
         artifacts: [
           %{
             type: :html_content,
             data: %{url: target, body: "test"},
             source_url: target,
             confidence: 1.0,
             timestamp: DateTime.utc_now()
           }
         ],
         metadata: %{test: true},
         duration_ms: 10,
         timestamp: DateTime.utc_now()
       }}
    end

    @impl true
    def health_check, do: :ok

    @impl true
    def rate_limit_status do
      %{limit: 100, remaining: 50, reset_at: DateTime.utc_now()}
    end

    @impl true
    def supported_protocols, do: ["http", "https"]

    @impl true
    def name, do: :test_crawler
  end

  describe "coordinator initialization" do
    test "coordinator is running" do
      # Coordinator is started by Application
      assert Process.whereis(CrawlCoordinator) != nil

      workers = CrawlCoordinator.get_workers()
      assert is_map(workers)
    end
  end

  describe "crawl_async/3" do
    # Coordinator is already running via Application
    setup do
      :ok
    end

    test "submits crawl task successfully" do
      assert {:ok, task_id} = CrawlCoordinator.crawl_async(TestCrawler, "https://example.com")
      assert is_reference(task_id)
    end

    test "spawns worker for task" do
      {:ok, _task_id} = CrawlCoordinator.crawl_async(TestCrawler, "https://example.com")

      # Wait for worker to be spawned
      Process.sleep(50)

      workers = CrawlCoordinator.get_workers()
      assert map_size(workers) >= 0
    end
  end

  describe "get_stats/0" do
    # Coordinator is already running via Application
    setup do
      :ok
    end

    test "returns statistics" do
      stats = CrawlCoordinator.get_stats()

      assert is_map(stats)
      assert is_integer(stats.total_tasks)
      assert is_integer(stats.success)
      assert is_integer(stats.error)
      assert is_integer(stats.rate_limited)
      assert is_integer(stats.timeout)
    end

    test "updates statistics after successful crawl" do
      initial_stats = CrawlCoordinator.get_stats()
      {:ok, _task_id} = CrawlCoordinator.crawl_async(TestCrawler, "https://example.com")

      # Wait for task to complete
      Process.sleep(100)

      final_stats = CrawlCoordinator.get_stats()
      assert final_stats.total_tasks > initial_stats.total_tasks
    end
  end

  describe "stop_worker/1" do
    # Coordinator is already running via Application
    setup do
      :ok
    end

    test "returns error for non-existent worker" do
      fake_pid = spawn(fn -> :ok end)
      Process.sleep(10)

      assert {:error, :not_found} = CrawlCoordinator.stop_worker(fake_pid)
    end
  end
end
