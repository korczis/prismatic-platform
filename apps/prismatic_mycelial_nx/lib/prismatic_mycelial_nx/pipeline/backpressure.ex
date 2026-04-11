defmodule PrismaticMycelialNx.Pipeline.Backpressure do
  @moduledoc """
  Backpressure management with spillover queues and load balancing.

  Provides advanced flow control mechanisms:
  - **Spillover Queues**: Overflow handling with priority
  - **Load Balancing**: Distribute work across consumers
  - **Rate Limiting**: Token bucket and sliding window
  - **Adaptive Scaling**: Auto-adjust based on load

  ## Architecture

  ```
  +------------------+
  |    Incoming      |
  |    Events        |
  +--------+---------+
           |
           v
  +------------------+
  |  Rate Limiter    |  Token bucket / Sliding window
  +--------+---------+
           |
    +------+------+
    |             |
    v             v
  +-----+    +--------+
  | OK  |    | Excess |
  +--+--+    +---+----+
     |           |
     v           v
  +-----+    +----------+
  | Out |    | Spillover|
  +-----+    +----------+
  ```

  ## Usage

      # Create spillover queue
      {:ok, queue} = SpilloverQueue.start_link(
        max_size: 10_000,
        overflow_strategy: :drop_oldest
      )

      # Create rate limiter
      {:ok, limiter} = RateLimiter.start_link(
        rate: 1000,     # requests per second
        burst: 100,     # burst capacity
        strategy: :token_bucket
      )

      # Create load balancer
      {:ok, balancer} = LoadBalancer.start_link(
        workers: [worker1, worker2, worker3],
        strategy: :round_robin
      )

  ## Telemetry Events

  - `[:prismatic_mycelial_nx, :backpressure, :spillover]`
  - `[:prismatic_mycelial_nx, :backpressure, :rate_limit]`
  - `[:prismatic_mycelial_nx, :backpressure, :load_balance]`
  """

  # ============================================================================
  # SpilloverQueue - Overflow handling
  # ============================================================================

  defmodule SpilloverQueue do
    @moduledoc """
    Priority-based spillover queue for overflow handling.
    """

    use GenServer

    require Logger

    @type overflow_strategy :: :drop_oldest | :drop_newest | :reject | :compress

    @type opts :: [
            max_size: pos_integer(),
            overflow_strategy: overflow_strategy(),
            persistence: boolean(),
            name: atom()
          ]

    @default_max_size 10_000

    @doc """
    Starts the spillover queue.
    """
    @spec start_link(opts()) :: GenServer.on_start()
    def start_link(opts) do
      name = Keyword.get(opts, :name)
      gen_opts = if name, do: [name: name], else: []
      GenServer.start_link(__MODULE__, opts, gen_opts)
    end

    @doc """
    Enqueues an item, handling overflow according to strategy.
    """
    @spec enqueue(GenServer.server(), term(), keyword()) :: :ok | {:error, term()}
    def enqueue(queue, item, opts \\ []) do
      priority = Keyword.get(opts, :priority, :normal)
      GenServer.call(queue, {:enqueue, item, priority}, 15_000)
    end

    @doc """
    Dequeues items, up to the specified count.
    """
    @spec dequeue(GenServer.server(), pos_integer()) :: [term()]
    def dequeue(queue, count \\ 1) do
      GenServer.call(queue, {:dequeue, count}, 15_000)
    end

    @doc """
    Returns queue statistics.
    """
    @spec stats(GenServer.server()) :: map()
    def stats(queue) do
      GenServer.call(queue, :stats, 15_000)
    end

    @doc """
    Returns the current queue size.
    """
    @spec size(GenServer.server()) :: non_neg_integer()
    def size(queue) do
      GenServer.call(queue, :size, 15_000)
    end

    @impl true
    def init(opts) do
      state = %{
        max_size: Keyword.get(opts, :max_size, @default_max_size),
        overflow_strategy: Keyword.get(opts, :overflow_strategy, :drop_oldest),
        queues: %{
          critical: :queue.new(),
          high: :queue.new(),
          normal: :queue.new(),
          low: :queue.new()
        },
        sizes: %{critical: 0, high: 0, normal: 0, low: 0},
        total_size: 0,
        stats: %{
          enqueued: 0,
          dequeued: 0,
          dropped: 0,
          overflows: 0
        }
      }

      {:ok, state}
    end

    @impl true
    def handle_call({:enqueue, item, priority}, _from, state) do
      if state.total_size >= state.max_size do
        {result, state} = handle_overflow(state, item, priority)
        {:reply, result, state}
      else
        state = do_enqueue(state, item, priority)
        {:reply, :ok, state}
      end
    end

    @impl true
    def handle_call({:dequeue, count}, _from, state) do
      {items, state} = do_dequeue(state, count, [])
      {:reply, items, state}
    end

    @impl true
    def handle_call(:stats, _from, state) do
      stats =
        Map.merge(state.stats, %{
          total_size: state.total_size,
          max_size: state.max_size,
          utilization: Float.round(state.total_size / state.max_size * 100, 2),
          sizes_by_priority: state.sizes
        })

      {:reply, stats, state}
    end

    @impl true
    def handle_call(:size, _from, state) do
      {:reply, state.total_size, state}
    end

    defp do_enqueue(state, item, priority) do
      state
      |> update_in([:queues, priority], &:queue.in(item, &1))
      |> update_in([:sizes, priority], &(&1 + 1))
      |> Map.update!(:total_size, &(&1 + 1))
      |> update_in([:stats, :enqueued], &(&1 + 1))
    end

    defp do_dequeue(state, 0, acc), do: {Enum.reverse(acc), state}

    defp do_dequeue(state, count, acc) do
      # Dequeue in priority order: critical -> high -> normal -> low
      case try_dequeue_priority(state, [:critical, :high, :normal, :low]) do
        {:ok, item, state} ->
          state = update_in(state, [:stats, :dequeued], &(&1 + 1))
          do_dequeue(state, count - 1, [item | acc])

        :empty ->
          {Enum.reverse(acc), state}
      end
    end

    defp try_dequeue_priority(_state, []) do
      :empty
    end

    defp try_dequeue_priority(state, [priority | rest]) do
      case :queue.out(state.queues[priority]) do
        {:empty, _} ->
          try_dequeue_priority(state, rest)

        {{:value, item}, new_queue} ->
          state =
            state
            |> put_in([:queues, priority], new_queue)
            |> update_in([:sizes, priority], &(&1 - 1))
            |> Map.update!(:total_size, &(&1 - 1))

          {:ok, item, state}
      end
    end

    defp handle_overflow(state, item, priority) do
      state = update_in(state, [:stats, :overflows], &(&1 + 1))

      case state.overflow_strategy do
        :drop_oldest ->
          # Drop oldest from lowest priority queue
          case drop_lowest_priority(state) do
            {:ok, state} ->
              state = do_enqueue(state, item, priority)
              {:ok, state}

            :empty ->
              state = update_in(state, [:stats, :dropped], &(&1 + 1))
              {{:error, :queue_full}, state}
          end

        :drop_newest ->
          state = update_in(state, [:stats, :dropped], &(&1 + 1))
          {{:error, :dropped}, state}

        :reject ->
          {{:error, :queue_full}, state}

        :compress ->
          # Attempt to compress low priority items
          state = compress_queue(state)

          if state.total_size < state.max_size do
            state = do_enqueue(state, item, priority)
            {:ok, state}
          else
            state = update_in(state, [:stats, :dropped], &(&1 + 1))
            {{:error, :queue_full}, state}
          end
      end
    end

    defp drop_lowest_priority(state) do
      # Try to drop from lowest priority first
      Enum.reduce_while([:low, :normal, :high, :critical], :empty, fn priority, _acc ->
        case :queue.out(state.queues[priority]) do
          {:empty, _} ->
            {:cont, :empty}

          {{:value, _dropped}, new_queue} ->
            state =
              state
              |> put_in([:queues, priority], new_queue)
              |> update_in([:sizes, priority], &(&1 - 1))
              |> Map.update!(:total_size, &(&1 - 1))
              |> update_in([:stats, :dropped], &(&1 + 1))

            {:halt, {:ok, state}}
        end
      end)
    end

    defp compress_queue(state) do
      # Placeholder for compression logic
      # Could batch similar items, deduplicate, etc.
      state
    end
  end

  # ============================================================================
  # RateLimiter - Flow control
  # ============================================================================

  defmodule RateLimiter do
    @moduledoc """
    Token bucket and sliding window rate limiter.
    """

    use GenServer

    @type strategy :: :token_bucket | :sliding_window | :fixed_window

    @type opts :: [
            rate: pos_integer(),
            burst: pos_integer(),
            window_ms: pos_integer(),
            strategy: strategy(),
            name: atom()
          ]

    @default_rate 1000
    @default_burst 100
    @default_window_ms 1000

    @doc """
    Starts the rate limiter.
    """
    @spec start_link(opts()) :: GenServer.on_start()
    def start_link(opts) do
      name = Keyword.get(opts, :name)
      gen_opts = if name, do: [name: name], else: []
      GenServer.start_link(__MODULE__, opts, gen_opts)
    end

    @doc """
    Attempts to acquire a permit.

    Returns:
    - `:ok` - Permit granted
    - `{:error, :rate_limited}` - Rate limit exceeded
    - `{:ok, wait_ms}` - Will be available after wait_ms
    """
    @spec acquire(GenServer.server(), pos_integer()) ::
            :ok | {:error, :rate_limited} | {:ok, non_neg_integer()}
    def acquire(limiter, count \\ 1) do
      GenServer.call(limiter, {:acquire, count}, 15_000)
    end

    @doc """
    Checks if permits are available without consuming.
    """
    @spec check(GenServer.server(), pos_integer()) :: boolean()
    def check(limiter, count \\ 1) do
      GenServer.call(limiter, {:check, count}, 15_000)
    end

    @doc """
    Returns rate limiter statistics.
    """
    @spec stats(GenServer.server()) :: map()
    def stats(limiter) do
      GenServer.call(limiter, :stats, 15_000)
    end

    @impl true
    def init(opts) do
      rate = Keyword.get(opts, :rate, @default_rate)
      burst = Keyword.get(opts, :burst, @default_burst)
      window_ms = Keyword.get(opts, :window_ms, @default_window_ms)
      strategy = Keyword.get(opts, :strategy, :token_bucket)

      state = %{
        rate: rate,
        burst: burst,
        window_ms: window_ms,
        strategy: strategy,
        tokens: burst,
        last_refill: System.monotonic_time(:millisecond),
        window_requests: [],
        stats: %{
          allowed: 0,
          rejected: 0,
          total: 0
        }
      }

      # Schedule token refill for token bucket strategy
      if strategy == :token_bucket do
        schedule_refill(state)
      end

      {:ok, state}
    end

    @impl true
    def handle_call({:acquire, count}, _from, state) do
      state = update_in(state, [:stats, :total], &(&1 + 1))

      case state.strategy do
        :token_bucket ->
          state = refill_tokens(state)

          if state.tokens >= count do
            state = %{state | tokens: state.tokens - count}
            state = update_in(state, [:stats, :allowed], &(&1 + 1))
            {:reply, :ok, state}
          else
            state = update_in(state, [:stats, :rejected], &(&1 + 1))
            wait_ms = calculate_wait_time(state, count)
            {:reply, {:error, {:rate_limited, wait_ms}}, state}
          end

        :sliding_window ->
          now = System.monotonic_time(:millisecond)
          window_start = now - state.window_ms

          # Remove expired requests
          state = %{
            state
            | window_requests: Enum.filter(state.window_requests, &(&1 >= window_start))
          }

          if length(state.window_requests) + count <= state.rate do
            # Add new requests
            new_requests = List.duplicate(now, count)
            state = %{state | window_requests: state.window_requests ++ new_requests}
            state = update_in(state, [:stats, :allowed], &(&1 + 1))
            {:reply, :ok, state}
          else
            state = update_in(state, [:stats, :rejected], &(&1 + 1))
            {:reply, {:error, :rate_limited}, state}
          end

        :fixed_window ->
          now = System.monotonic_time(:millisecond)
          current_window = div(now, state.window_ms)

          {window_count, state} =
            if Map.get(state, :current_window) == current_window do
              {Map.get(state, :window_count, 0), state}
            else
              {0, %{state | current_window: current_window, window_count: 0}}
            end

          if window_count + count <= state.rate do
            state = %{state | window_count: window_count + count}
            state = update_in(state, [:stats, :allowed], &(&1 + 1))
            {:reply, :ok, state}
          else
            state = update_in(state, [:stats, :rejected], &(&1 + 1))
            {:reply, {:error, :rate_limited}, state}
          end
      end
    end

    @impl true
    def handle_call({:check, count}, _from, state) do
      available =
        case state.strategy do
          :token_bucket ->
            state = refill_tokens(state)
            state.tokens >= count

          :sliding_window ->
            now = System.monotonic_time(:millisecond)
            window_start = now - state.window_ms
            current = Enum.count(state.window_requests, &(&1 >= window_start))
            current + count <= state.rate

          :fixed_window ->
            now = System.monotonic_time(:millisecond)
            current_window = div(now, state.window_ms)

            window_count =
              if Map.get(state, :current_window) == current_window do
                Map.get(state, :window_count, 0)
              else
                0
              end

            window_count + count <= state.rate
        end

      {:reply, available, state}
    end

    @impl true
    def handle_call(:stats, _from, state) do
      stats =
        Map.merge(state.stats, %{
          strategy: state.strategy,
          rate: state.rate,
          burst: state.burst,
          current_tokens:
            if state.strategy == :token_bucket do
              refill_tokens(state).tokens
            end,
          rejection_rate:
            if state.stats.total > 0 do
              Float.round(state.stats.rejected / state.stats.total * 100, 2)
            else
              0.0
            end
        })

      {:reply, stats, state}
    end

    @impl true
    def handle_info(:refill, state) do
      state = refill_tokens(state)
      schedule_refill(state)
      {:noreply, state}
    end

    defp refill_tokens(state) do
      now = System.monotonic_time(:millisecond)
      elapsed = now - state.last_refill

      # Calculate tokens to add based on rate (tokens per second)
      tokens_to_add = div(elapsed * state.rate, 1000)
      new_tokens = min(state.burst, state.tokens + tokens_to_add)

      %{state | tokens: new_tokens, last_refill: now}
    end

    defp calculate_wait_time(state, count) do
      needed = count - state.tokens
      # Time needed to generate 'needed' tokens at current rate
      div(needed * 1000, state.rate)
    end

    defp schedule_refill(state) do
      interval = div(1000, max(1, div(state.rate, state.burst)))
      Process.send_after(self(), :refill, interval)
    end
  end

  # ============================================================================
  # LoadBalancer - Work distribution
  # ============================================================================

  defmodule LoadBalancer do
    @moduledoc """
    Load balancer with multiple distribution strategies.
    """

    use GenServer

    @type strategy :: :round_robin | :least_loaded | :random | :weighted

    @type opts :: [
            workers: [GenServer.server()],
            strategy: strategy(),
            weights: [pos_integer()],
            health_check_interval: pos_integer(),
            name: atom()
          ]

    @default_health_check_interval to_timeout(second: 10)

    @doc """
    Starts the load balancer.
    """
    @spec start_link(opts()) :: GenServer.on_start()
    def start_link(opts) do
      name = Keyword.get(opts, :name)
      gen_opts = if name, do: [name: name], else: []
      GenServer.start_link(__MODULE__, opts, gen_opts)
    end

    @doc """
    Gets the next worker according to the strategy.
    """
    @spec next_worker(GenServer.server()) :: {:ok, GenServer.server()} | {:error, :no_workers}
    def next_worker(balancer) do
      GenServer.call(balancer, :next_worker, 15_000)
    end

    @doc """
    Dispatches work to a worker.
    """
    @spec dispatch(GenServer.server(), term()) :: {:ok, term()} | {:error, term()}
    def dispatch(balancer, work) do
      case next_worker(balancer) do
        {:ok, worker} ->
          try do
            result = GenServer.call(worker, work, 15_000)
            GenServer.cast(balancer, {:complete, worker, :success})
            {:ok, result}
          catch
            :exit, reason ->
              GenServer.cast(balancer, {:complete, worker, :failure})
              {:error, reason}
          end

        error ->
          error
      end
    end

    @doc """
    Adds a worker to the pool.
    """
    @spec add_worker(GenServer.server(), GenServer.server()) :: :ok
    def add_worker(balancer, worker) do
      GenServer.call(balancer, {:add_worker, worker}, 15_000)
    end

    @doc """
    Removes a worker from the pool.
    """
    @spec remove_worker(GenServer.server(), GenServer.server()) :: :ok
    def remove_worker(balancer, worker) do
      GenServer.call(balancer, {:remove_worker, worker}, 15_000)
    end

    @doc """
    Returns load balancer statistics.
    """
    @spec stats(GenServer.server()) :: map()
    def stats(balancer) do
      GenServer.call(balancer, :stats, 15_000)
    end

    @impl true
    def init(opts) do
      workers = Keyword.get(opts, :workers, [])
      strategy = Keyword.get(opts, :strategy, :round_robin)
      weights = Keyword.get(opts, :weights, List.duplicate(1, length(workers)))
      health_check_interval = Keyword.get(opts, :health_check_interval, @default_health_check_interval)

      worker_states =
        workers
        |> Enum.zip(weights)
        |> Map.new(fn {worker, weight} ->
          {worker,
           %{
             weight: weight,
             load: 0,
             healthy: true,
             total_requests: 0,
             failures: 0
           }}
        end)

      state = %{
        workers: workers,
        worker_states: worker_states,
        strategy: strategy,
        current_index: 0,
        health_check_interval: health_check_interval,
        stats: %{
          dispatched: 0,
          successes: 0,
          failures: 0
        }
      }

      if health_check_interval > 0 do
        Process.send_after(self(), :health_check, health_check_interval)
      end

      {:ok, state}
    end

    @impl true
    def handle_call(:next_worker, _from, state) do
      healthy_workers =
        state.workers
        |> Enum.filter(fn w ->
          Map.get(state.worker_states, w, %{})[:healthy] != false
        end)

      case healthy_workers do
        [] ->
          {:reply, {:error, :no_workers}, state}

        _ ->
          {worker, state} = select_worker(state, healthy_workers)
          state = update_worker_state(state, worker, :load, &(&1 + 1))
          state = update_worker_state(state, worker, :total_requests, &(&1 + 1))
          state = update_in(state, [:stats, :dispatched], &(&1 + 1))
          {:reply, {:ok, worker}, state}
      end
    end

    @impl true
    def handle_call({:add_worker, worker}, _from, state) do
      state = %{
        state
        | workers: [worker | state.workers],
          worker_states:
            Map.put(state.worker_states, worker, %{
              weight: 1,
              load: 0,
              healthy: true,
              total_requests: 0,
              failures: 0
            })
      }

      {:reply, :ok, state}
    end

    @impl true
    def handle_call({:remove_worker, worker}, _from, state) do
      state = %{
        state
        | workers: List.delete(state.workers, worker),
          worker_states: Map.delete(state.worker_states, worker)
      }

      {:reply, :ok, state}
    end

    @impl true
    def handle_call(:stats, _from, state) do
      worker_stats =
        state.worker_states
        |> Map.new(fn {worker, ws} ->
          {worker, Map.take(ws, [:load, :healthy, :total_requests, :failures])}
        end)

      stats =
        Map.merge(state.stats, %{
          strategy: state.strategy,
          total_workers: length(state.workers),
          healthy_workers: Enum.count(state.worker_states, fn {_, ws} -> ws.healthy end),
          worker_stats: worker_stats
        })

      {:reply, stats, state}
    end

    @impl true
    def handle_cast({:complete, worker, result}, state) do
      state = update_worker_state(state, worker, :load, &max(0, &1 - 1))

      state =
        case result do
          :success ->
            update_in(state, [:stats, :successes], &(&1 + 1))

          :failure ->
            state = update_worker_state(state, worker, :failures, &(&1 + 1))
            update_in(state, [:stats, :failures], &(&1 + 1))
        end

      {:noreply, state}
    end

    @impl true
    def handle_info(:health_check, state) do
      state =
        Enum.reduce(state.workers, state, fn worker, s ->
          healthy = Process.alive?(worker)
          update_worker_state(s, worker, :healthy, fn _ -> healthy end)
        end)

      Process.send_after(self(), :health_check, state.health_check_interval)
      {:noreply, state}
    end

    defp select_worker(state, workers) do
      case state.strategy do
        :round_robin ->
          index = rem(state.current_index, length(workers))
          worker = Enum.at(workers, index)
          {worker, %{state | current_index: state.current_index + 1}}

        :least_loaded ->
          worker =
            workers
            |> Enum.min_by(fn w ->
              Map.get(state.worker_states, w, %{})[:load] || 0
            end)

          {worker, state}

        :random ->
          worker = Enum.random(workers)
          {worker, state}

        :weighted ->
          weighted_workers =
            workers
            |> Enum.flat_map(fn w ->
              weight = Map.get(state.worker_states, w, %{})[:weight] || 1
              List.duplicate(w, weight)
            end)

          worker = Enum.random(weighted_workers)
          {worker, state}
      end
    end

    defp update_worker_state(state, worker, key, fun) do
      update_in(state, [:worker_states, worker, key], fn current ->
        fun.(current || 0)
      end)
    end
  end
end
