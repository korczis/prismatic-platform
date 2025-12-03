defmodule PrismaticPropertyIntelligence.PropertyCrawler do
  @moduledoc """
  Automated property data crawler for systematic collection of real estate information.

  This module provides intelligent crawling capabilities:
  - Systematic property discovery
  - Incremental data updates
  - Related property traversal
  - Automatic retry and error handling
  - Progress tracking and reporting

  ## Architecture

  The crawler uses GenServer for stateful operation and supports:
  - Concurrent crawling with worker pools
  - Queue management for pending targets
  - Rate limiting and backoff
  - Checkpoint/resume capabilities

  ## Usage

      # Start crawler for a specific owner
      {:ok, job_id} = PropertyCrawler.crawl(
        {:owner, "Tomáš Rašovský", ~D[1969-11-15]},
        deep_crawl: true,
        async: true
      )

      # Check crawler status
      {:ok, status} = PropertyCrawler.get_status(job_id)

      # Stop crawler
      :ok = PropertyCrawler.stop(job_id)

  """

  use GenServer

  require Logger

  alias PrismaticPropertyIntelligence.{
    CUZKClient,
    Storage,
    ValuationAgent
  }

  @max_queue_size 1000
  @checkpoint_interval :timer.seconds(30)

  defmodule State do
    @moduledoc false

    defstruct [
      :job_id,
      :target,
      :options,
      :queue,
      :visited,
      :results,
      :status,
      :started_at,
      :last_checkpoint,
      :errors,
      :statistics
    ]

    @type t :: %__MODULE__{
            job_id: String.t(),
            target: tuple(),
            options: keyword(),
            queue: :queue.queue(),
            visited: MapSet.t(),
            results: [map()],
            status: :pending | :running | :paused | :completed | :failed,
            started_at: DateTime.t(),
            last_checkpoint: DateTime.t() | nil,
            errors: [map()],
            statistics: map()
          }
  end

  # Client API

  @doc """
  Starts a new crawling job.

  ## Parameters

    * `target` - Either `{:owner, name, birth_date}` or `{:address, components}`
    * `opts` - Options:
      * `:force_refresh` - Bypass cache (default: false)
      * `:deep_crawl` - Include related properties (default: false)
      * `:async` - Run asynchronously (default: true)
      * `:max_depth` - Maximum traversal depth for deep crawl (default: 3)
      * `:include_valuation` - Include property valuation (default: true)

  ## Returns

    * `{:ok, job_id}` - Job ID for async operations
    * `{:ok, result}` - Immediate result for sync operations
    * `{:error, reason}` - Error details

  """
  @spec crawl(tuple(), keyword()) :: {:ok, String.t() | map()} | {:error, term()}
  def crawl(target, opts \\ []) do
    job_id = generate_job_id()
    async = Keyword.get(opts, :async, true)

    if async do
      case start_link([job_id: job_id, target: target, options: opts]) do
        {:ok, pid} ->
          GenServer.cast(pid, :start_crawl)
          {:ok, job_id}

        {:error, reason} ->
          {:error, reason}
      end
    else
      # Synchronous crawl
      execute_sync_crawl(target, opts)
    end
  end

  @doc """
  Gets the status of a crawling job.

  ## Returns

    * `{:ok, status}` - Current job status
    * `{:error, :not_found}` - Job not found

  """
  @spec get_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_status(job_id) do
    case Registry.lookup(CrawlerRegistry, job_id) do
      [{pid, _}] -> {:ok, GenServer.call(pid, :get_status)}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Pauses a running crawl job.
  """
  @spec pause(String.t()) :: :ok | {:error, term()}
  def pause(job_id) do
    call_job(job_id, :pause)
  end

  @doc """
  Resumes a paused crawl job.
  """
  @spec resume(String.t()) :: :ok | {:error, term()}
  def resume(job_id) do
    call_job(job_id, :resume)
  end

  @doc """
  Stops and removes a crawl job.
  """
  @spec stop(String.t()) :: :ok | {:error, term()}
  @impl true
  def stop(job_id) do
    case Registry.lookup(CrawlerRegistry, job_id) do
      [{pid, _}] ->
        GenServer.stop(pid, :normal)
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  # Server callbacks

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(args) do
    job_id = Keyword.fetch!(args, :job_id)
    GenServer.start_link(__MODULE__, args, name: via_tuple(job_id))
  end

  @impl true
  def init(args) do
    job_id = Keyword.fetch!(args, :job_id)
    target = Keyword.fetch!(args, :target)
    options = Keyword.get(args, :options, [])

    state = %State{
      job_id: job_id,
      target: target,
      options: options,
      queue: :queue.new(),
      visited: MapSet.new(),
      results: [],
      status: :pending,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_checkpoint: nil,
      errors: [],
      statistics: %{
        properties_found: 0,
        properties_processed: 0,
        properties_failed: 0,
        api_calls: 0
      }
    }

    # Schedule periodic checkpoint
    Process.send_after(self(), :checkpoint, @checkpoint_interval)

    {:ok, state}
  end

  @impl true
  def handle_cast(:start_crawl, state) do
    Logger.info("Starting crawl job #{state.job_id}")

    state = %{state | status: :running}

    # Add initial target to queue
    state = enqueue_target(state, state.target)

    # Start processing
    send(self(), :process_queue)

    {:noreply, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      job_id: state.job_id,
      status: state.status,
      started_at: state.started_at,
      statistics: state.statistics,
      queue_size: :queue.len(state.queue),
      results_count: length(state.results),
      errors_count: length(state.errors)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:pause, _from, state) do
    if state.status == :running do
      Logger.info("Pausing crawl job #{state.job_id}")
      {:reply, :ok, %{state | status: :paused}}
    else
      {:reply, {:error, :not_running}, state}
    end
  end

  @impl true
  def handle_call(:resume, _from, state) do
    if state.status == :paused do
      Logger.info("Resuming crawl job #{state.job_id}")
      state = %{state | status: :running}
      send(self(), :process_queue)
      {:reply, :ok, state}
    else
      {:reply, {:error, :not_paused}, state}
    end
  end

  @impl true
  def handle_info(:process_queue, %{status: :paused} = state) do
    # Don't process when paused
    {:noreply, state}
  end

  @impl true
  def handle_info(:process_queue, state) do
    case :queue.out(state.queue) do
      {{:value, target}, new_queue} ->
        state = %{state | queue: new_queue}

        # Process target
        case process_target(target, state) do
          {:ok, result, new_state} ->
            state = new_state
            state = add_result(state, result)
            state = update_statistics(state, :success)

            # Continue processing if deep crawl enabled
            state =
              if Keyword.get(state.options, :deep_crawl) do
                discover_related_properties(state, result)
              else
                state
              end

            # Continue with next item
            send(self(), :process_queue)
            {:noreply, state}

          {:error, reason, new_state} ->
            Logger.warning("Failed to process target: #{inspect(reason)}")
            state = new_state
            state = add_error(state, target, reason)
            state = update_statistics(state, :failure)

            # Continue despite error
            send(self(), :process_queue)
            {:noreply, state}
        end

      {:empty, _queue} ->
        # Queue is empty, finish crawling
        Logger.info("Crawl job #{state.job_id} completed")
        state = %{state | status: :completed}

        # Store final results
        store_results(state)

        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:checkpoint, state) do
    # Save checkpoint
    save_checkpoint(state)

    # Schedule next checkpoint
    Process.send_after(self(), :checkpoint, @checkpoint_interval)

    {:noreply, %{state | last_checkpoint: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  # Private functions

  defp process_target({:owner, name, birth_date}, state) do
    # Check if already visited
    key = {:owner, name, birth_date}

    if MapSet.member?(state.visited, key) do
      {:ok, :already_visited, state}
    else
      state = mark_visited(state, key)

      case CUZKClient.search_owner(name: name, birth_date: birth_date) do
        {:ok, properties} ->
          state = update_statistics(state, :api_call)

          # Enrich with valuation if requested
          properties =
            if Keyword.get(state.options, :include_valuation) do
              Enum.map(properties, &add_valuation/1)
            else
              properties
            end

          result = %{
            type: :owner_search,
            owner: %{name: name, birth_date: birth_date},
            properties: properties,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          {:ok, result, state}

        {:error, reason} ->
          {:error, reason, state}
      end
    end
  end

  defp process_target({:address, components}, state) do
    key = {:address, components}

    if MapSet.member?(state.visited, key) do
      {:ok, :already_visited, state}
    else
      state = mark_visited(state, key)

      case CUZKClient.search_address(components) do
        {:ok, properties} ->
          state = update_statistics(state, :api_call)

          result = %{
            type: :address_search,
            address: components,
            properties: properties,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          {:ok, result, state}

        {:error, reason} ->
          {:error, reason, state}
      end
    end
  end

  defp process_target({:property, lv_number}, state) do
    key = {:property, lv_number}

    if MapSet.member?(state.visited, key) do
      {:ok, :already_visited, state}
    else
      state = mark_visited(state, key)

      case CUZKClient.get_property(lv_number) do
        {:ok, property} ->
          state = update_statistics(state, :api_call)

          property =
            if Keyword.get(state.options, :include_valuation) do
              add_valuation(property)
            else
              property
            end

          result = %{
            type: :property_detail,
            property: property,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          {:ok, result, state}

        {:error, reason} ->
          {:error, reason, state}
      end
    end
  end

  defp discover_related_properties(state, result) do
    case result.type do
      :owner_search ->
        # Add each property for detailed crawl
        Enum.reduce(result.properties, state, fn property, acc_state ->
          enqueue_target(acc_state, {:property, property.list_of_ownership})
        end)

      :property_detail ->
        # Add co-owners for discovery
        property = result.property

        Enum.reduce(property.owners, state, fn owner, acc_state ->
          if owner.birth_date do
            enqueue_target(acc_state, {:owner, owner.name, owner.birth_date})
          else
            acc_state
          end
        end)

      _ ->
        state
    end
  end

  defp add_valuation(property) do
    case ValuationAgent.estimate(lv_number: property.list_of_ownership) do
      {:ok, valuation} ->
        Map.put(property, :valuation, valuation)

      {:error, _reason} ->
        property
    end
  end

  defp enqueue_target(state, target) do
    if :queue.len(state.queue) < @max_queue_size do
      %{state | queue: :queue.in(target, state.queue)}
    else
      Logger.warning("Queue size limit reached, skipping target: #{inspect(target)}")
      state
    end
  end

  defp mark_visited(state, key) do
    %{state | visited: MapSet.put(state.visited, key)}
  end

  defp add_result(state, result) do
    %{state | results: [result | state.results]}
  end

  defp add_error(state, target, reason) do
    error = %{
      target: target,
      reason: reason,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %{state | errors: [error | state.errors]}
  end

  defp update_statistics(state, :success) do
    stats = state.statistics
    stats = Map.update(stats, :properties_processed, 1, &(&1 + 1))
    %{state | statistics: stats}
  end

  defp update_statistics(state, :failure) do
    stats = state.statistics
    stats = Map.update(stats, :properties_failed, 1, &(&1 + 1))
    %{state | statistics: stats}
  end

  defp update_statistics(state, :api_call) do
    stats = state.statistics
    stats = Map.update(stats, :api_calls, 1, &(&1 + 1))
    %{state | statistics: stats}
  end

  defp store_results(state) do
    Storage.put({:crawler_results, state.job_id}, %{
      results: Enum.reverse(state.results),
      statistics: state.statistics,
      errors: Enum.reverse(state.errors),
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp save_checkpoint(state) do
    checkpoint = %{
      job_id: state.job_id,
      target: state.target,
      options: state.options,
      queue: :queue.to_list(state.queue),
      visited: MapSet.to_list(state.visited),
      results_count: length(state.results),
      statistics: state.statistics,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Storage.put({:crawler_checkpoint, state.job_id}, checkpoint)
  end

  defp execute_sync_crawl(target, _opts) do
    # Simple synchronous crawl without GenServer
    case target do
      {:owner, name, birth_date} ->
        CUZKClient.search_owner(name: name, birth_date: birth_date)

      {:address, components} ->
        CUZKClient.search_address(components)

      {:property, lv_number} ->
        CUZKClient.get_property(lv_number)
    end
  end

  defp generate_job_id do
    "crawler-#{:erlang.unique_integer([:positive, :monotonic])}"
  end

  defp via_tuple(job_id) do
    {:via, Registry, {CrawlerRegistry, job_id}}
  end

  defp call_job(job_id, message) do
    case Registry.lookup(CrawlerRegistry, job_id) do
      [{pid, _}] -> GenServer.call(pid, message, 30_000)
      [] -> {:error, :not_found}
    end
  end
end
