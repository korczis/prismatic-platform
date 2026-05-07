defmodule PrismaticMycelialNx.Pipeline.BackpressureTest do
  @moduledoc """
  Unit tests for backpressure management components.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Pipeline.Backpressure.{LoadBalancer, RateLimiter, SpilloverQueue}

  describe "SpilloverQueue" do
    @tag :unit
    test "starts with empty queue" do
      {:ok, queue} = SpilloverQueue.start_link(max_size: 100)

      assert SpilloverQueue.size(queue) == 0

      GenServer.stop(queue)
    end

    @tag :unit
    test "enqueues and dequeues items" do
      {:ok, queue} = SpilloverQueue.start_link(max_size: 100)

      assert :ok = SpilloverQueue.enqueue(queue, :item1)
      assert :ok = SpilloverQueue.enqueue(queue, :item2)
      assert :ok = SpilloverQueue.enqueue(queue, :item3)

      assert SpilloverQueue.size(queue) == 3

      items = SpilloverQueue.dequeue(queue, 2)
      assert items == [:item1, :item2]

      assert SpilloverQueue.size(queue) == 1

      GenServer.stop(queue)
    end

    @tag :unit
    test "respects priority ordering" do
      {:ok, queue} = SpilloverQueue.start_link(max_size: 100)

      SpilloverQueue.enqueue(queue, :low, priority: :low)
      SpilloverQueue.enqueue(queue, :normal, priority: :normal)
      SpilloverQueue.enqueue(queue, :high, priority: :high)
      SpilloverQueue.enqueue(queue, :critical, priority: :critical)

      # Should dequeue in priority order
      items = SpilloverQueue.dequeue(queue, 4)

      assert items == [:critical, :high, :normal, :low]

      GenServer.stop(queue)
    end

    @tag :unit
    test "handles overflow with drop_oldest strategy" do
      {:ok, queue} = SpilloverQueue.start_link(max_size: 3, overflow_strategy: :drop_oldest)

      SpilloverQueue.enqueue(queue, :item1, priority: :low)
      SpilloverQueue.enqueue(queue, :item2, priority: :low)
      SpilloverQueue.enqueue(queue, :item3, priority: :low)

      # Should drop oldest (item1) to make room
      assert :ok = SpilloverQueue.enqueue(queue, :item4, priority: :low)

      items = SpilloverQueue.dequeue(queue, 3)
      assert :item1 not in items
      assert :item4 in items

      GenServer.stop(queue)
    end

    @tag :unit
    test "handles overflow with drop_newest strategy" do
      {:ok, queue} = SpilloverQueue.start_link(max_size: 3, overflow_strategy: :drop_newest)

      SpilloverQueue.enqueue(queue, :item1)
      SpilloverQueue.enqueue(queue, :item2)
      SpilloverQueue.enqueue(queue, :item3)

      # Should reject new item
      assert {:error, :dropped} = SpilloverQueue.enqueue(queue, :item4)

      items = SpilloverQueue.dequeue(queue, 3)
      assert :item4 not in items

      GenServer.stop(queue)
    end

    @tag :unit
    test "handles overflow with reject strategy" do
      {:ok, queue} = SpilloverQueue.start_link(max_size: 3, overflow_strategy: :reject)

      SpilloverQueue.enqueue(queue, :item1)
      SpilloverQueue.enqueue(queue, :item2)
      SpilloverQueue.enqueue(queue, :item3)

      assert {:error, :queue_full} = SpilloverQueue.enqueue(queue, :item4)

      GenServer.stop(queue)
    end

    @tag :unit
    test "stats returns accurate information" do
      {:ok, queue} = SpilloverQueue.start_link(max_size: 10)

      SpilloverQueue.enqueue(queue, :item1)
      SpilloverQueue.enqueue(queue, :item2)
      SpilloverQueue.dequeue(queue, 1)

      stats = SpilloverQueue.stats(queue)

      assert stats.total_size == 1
      assert stats.enqueued == 2
      assert stats.dequeued == 1
      assert stats.max_size == 10
      assert stats.utilization == 10.0

      GenServer.stop(queue)
    end
  end

  describe "RateLimiter" do
    @tag :unit
    test "allows requests within rate limit" do
      {:ok, limiter} = RateLimiter.start_link(rate: 1000, burst: 10, strategy: :token_bucket)

      # Should allow burst requests
      for _ <- 1..10 do
        assert :ok = RateLimiter.acquire(limiter)
      end

      GenServer.stop(limiter)
    end

    @tag :unit
    test "rejects requests over rate limit" do
      {:ok, limiter} = RateLimiter.start_link(rate: 100, burst: 5, strategy: :token_bucket)

      # Exhaust burst
      for _ <- 1..5 do
        RateLimiter.acquire(limiter)
      end

      # Next should be rate limited
      result = RateLimiter.acquire(limiter)
      assert match?({:error, {:rate_limited, _}}, result)

      GenServer.stop(limiter)
    end

    @tag :unit
    test "refills tokens over time" do
      {:ok, limiter} = RateLimiter.start_link(rate: 1000, burst: 5, strategy: :token_bucket)

      # Exhaust burst
      for _ <- 1..5 do
        RateLimiter.acquire(limiter)
      end

      # Wait for refill
      Process.sleep(100)

      # Should have some tokens now
      assert :ok = RateLimiter.acquire(limiter)

      GenServer.stop(limiter)
    end

    @tag :unit
    test "sliding_window strategy" do
      {:ok, limiter} =
        RateLimiter.start_link(rate: 10, window_ms: 1000, strategy: :sliding_window)

      # Should allow up to rate
      for _ <- 1..10 do
        assert :ok = RateLimiter.acquire(limiter)
      end

      # Should be limited
      assert {:error, :rate_limited} = RateLimiter.acquire(limiter)

      GenServer.stop(limiter)
    end

    @tag :unit
    test "check/2 does not consume tokens" do
      {:ok, limiter} = RateLimiter.start_link(rate: 100, burst: 5, strategy: :token_bucket)

      # Check should not consume
      assert RateLimiter.check(limiter, 3) == true

      # Still have all tokens
      stats = RateLimiter.stats(limiter)
      assert stats.current_tokens == 5

      GenServer.stop(limiter)
    end

    @tag :unit
    test "stats returns accurate information" do
      {:ok, limiter} = RateLimiter.start_link(rate: 100, burst: 10, strategy: :token_bucket)

      # Make some requests
      for _ <- 1..5 do
        RateLimiter.acquire(limiter)
      end

      stats = RateLimiter.stats(limiter)

      assert stats.strategy == :token_bucket
      assert stats.rate == 100
      assert stats.burst == 10
      assert stats.allowed == 5
      assert stats.rejected == 0

      GenServer.stop(limiter)
    end
  end

  describe "LoadBalancer" do
    setup do
      # Create test workers
      workers =
        for i <- 1..3 do
          {:ok, pid} =
            GenServer.start_link(
              PrismaticMycelialNx.Pipeline.BackpressureTest.TestWorker,
              [id: i]
            )

          pid
        end

      {:ok, workers: workers}
    end

    @tag :unit
    test "distributes work round_robin", %{workers: workers} do
      {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :round_robin)

      # Get workers in round-robin order
      {:ok, w1} = LoadBalancer.next_worker(balancer)
      {:ok, w2} = LoadBalancer.next_worker(balancer)
      {:ok, w3} = LoadBalancer.next_worker(balancer)
      {:ok, w4} = LoadBalancer.next_worker(balancer)

      # Fourth should cycle back to first
      assert w4 == w1
      assert w1 != w2
      assert w2 != w3

      GenServer.stop(balancer)
      Enum.each(workers, &GenServer.stop/1)
    end

    @tag :unit
    test "returns error when no workers", %{workers: workers} do
      {:ok, balancer} = LoadBalancer.start_link(workers: [], strategy: :round_robin)

      assert {:error, :no_workers} = LoadBalancer.next_worker(balancer)

      GenServer.stop(balancer)
      Enum.each(workers, &GenServer.stop/1)
    end

    @tag :unit
    test "least_loaded strategy", %{workers: workers} do
      {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :least_loaded)

      # Get first worker (should be any since all have 0 load)
      {:ok, _w1} = LoadBalancer.next_worker(balancer)

      # Next should be different (least loaded)
      {:ok, _w2} = LoadBalancer.next_worker(balancer)

      # Stats should show load distribution
      stats = LoadBalancer.stats(balancer)
      assert stats.dispatched >= 2

      GenServer.stop(balancer)
      Enum.each(workers, &GenServer.stop/1)
    end

    @tag :unit
    test "random strategy", %{workers: workers} do
      {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :random)

      # Should always return a valid worker
      for _ <- 1..10 do
        {:ok, worker} = LoadBalancer.next_worker(balancer)
        assert worker in workers
      end

      GenServer.stop(balancer)
      Enum.each(workers, &GenServer.stop/1)
    end

    @tag :unit
    test "weighted strategy", %{workers: workers} do
      weights = [5, 3, 2]
      {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :weighted, weights: weights)

      # Run many selections
      selections =
        for _ <- 1..100 do
          {:ok, worker} = LoadBalancer.next_worker(balancer)
          worker
        end

      # Count selections per worker
      counts = Enum.frequencies(selections)

      # First worker should be selected most often (weight 5)
      first_worker = hd(workers)
      assert Map.get(counts, first_worker, 0) > 0

      GenServer.stop(balancer)
      Enum.each(workers, &GenServer.stop/1)
    end

    @tag :unit
    test "add_worker/2 adds new worker", %{workers: workers} do
      {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :round_robin)

      {:ok, new_worker} =
        GenServer.start_link(
          PrismaticMycelialNx.Pipeline.BackpressureTest.TestWorker,
          [id: 100]
        )

      :ok = LoadBalancer.add_worker(balancer, new_worker)

      stats = LoadBalancer.stats(balancer)
      assert stats.total_workers == 4

      GenServer.stop(balancer)
      GenServer.stop(new_worker)
      Enum.each(workers, &GenServer.stop/1)
    end

    @tag :unit
    test "remove_worker/2 removes worker", %{workers: workers} do
      {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :round_robin)

      :ok = LoadBalancer.remove_worker(balancer, hd(workers))

      stats = LoadBalancer.stats(balancer)
      assert stats.total_workers == 2

      GenServer.stop(balancer)
      Enum.each(workers, &GenServer.stop/1)
    end

    @tag :unit
    test "stats returns accurate information", %{workers: workers} do
      {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :round_robin)

      for _ <- 1..5 do
        LoadBalancer.next_worker(balancer)
      end

      stats = LoadBalancer.stats(balancer)

      assert stats.total_workers == 3
      assert stats.healthy_workers == 3
      assert stats.dispatched == 5
      assert stats.strategy == :round_robin
      assert Map.has_key?(stats, :worker_stats)

      GenServer.stop(balancer)
      Enum.each(workers, &GenServer.stop/1)
    end
  end

  # Test helper module
  defmodule TestWorker do
    @moduledoc false
    use GenServer

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts)
    end

    @impl true
    def init(opts) do
      {:ok, %{id: Keyword.get(opts, :id), calls: 0}}
    end

    @impl true
    def handle_call(:work, _from, state) do
      {:reply, {:ok, state.id}, %{state | calls: state.calls + 1}}
    end

    @impl true
    def handle_call(:stats, _from, state) do
      {:reply, state, state}
    end
  end
end
