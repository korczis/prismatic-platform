defmodule Prismatic.Crawler.Worker do
  @moduledoc """
  GenServer worker for periodic crawling of idner.cz.

  Features:
  - Periodic automatic crawling (every 6 hours by default)
  - Manual trigger support
  - Real-time progress broadcasting via Phoenix.PubSub
  - Crawl statistics and history
  """

  use GenServer
  require Logger

  alias Prismatic.Crawler.IdnerClient

  # Default: crawl every 6 hours
  @crawl_interval :timer.hours(6)
  @pubsub Prismatic.PubSub
  @topic "crawler:progress"

  defmodule State do
    @moduledoc false
    defstruct [
      :crawl_interval,
      :timer_ref,
      :current_crawl,
      :last_crawl,
      :stats,
      enabled: true
    ]
  end

  # Client API

  @doc """
  Start the crawler worker.

  ## Options
  - `:crawl_interval` - Time between automatic crawls in milliseconds (default: 6 hours)
  - `:enabled` - Whether automatic crawling is enabled (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Manually trigger a crawl immediately.
  """
  @spec trigger_crawl() :: term()
  def trigger_crawl do
    GenServer.call(__MODULE__, :trigger_crawl, :timer.minutes(30))
  end

  @doc """
  Get current crawler status.
  """
  @spec get_status() :: {:ok, term()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 30_000)
  end

  @doc """
  Enable or disable automatic crawling.
  """
  @spec set_enabled(term()) :: term()
  def set_enabled(enabled) when is_boolean(enabled) do
    GenServer.call(__MODULE__, {:set_enabled, enabled}, 30_000)
  end

  @doc """
  Update crawl interval.
  """
  @spec set_interval(term()) :: term()
  def set_interval(interval_ms) when is_integer(interval_ms) and interval_ms > 0 do
    GenServer.call(__MODULE__, {:set_interval, interval_ms}, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :crawl_interval, @crawl_interval)
    enabled = Keyword.get(opts, :enabled, true)

    state = %State{
      crawl_interval: interval,
      timer_ref: nil,
      current_crawl: nil,
      last_crawl: nil,
      stats: %{total_crawls: 0, total_articles: 0, total_places: 0},
      enabled: enabled
    }

    # Schedule first crawl if enabled
    state = if enabled, do: schedule_next_crawl(state), else: state

    Logger.info("[Crawler.Worker] Started with interval: #{interval}ms, enabled: #{enabled}")
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:trigger_crawl, _from, state) do
    Logger.info("[Crawler.Worker] Manual crawl triggered")

    # Cancel scheduled crawl
    state = cancel_scheduled_crawl(state)

    # Start crawl immediately
    state = start_crawl(state)

    # Reschedule next automatic crawl
    state = if state.enabled, do: schedule_next_crawl(state), else: state

    {:reply, {:ok, :crawling}, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      enabled: state.enabled,
      crawl_interval: state.crawl_interval,
      current_crawl: state.current_crawl,
      last_crawl: state.last_crawl,
      stats: state.stats
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:set_enabled, enabled}, _from, state) do
    Logger.info("[Crawler.Worker] Setting enabled: #{enabled}")

    state = %{state | enabled: enabled}

    state =
      if enabled do
        schedule_next_crawl(state)
      else
        cancel_scheduled_crawl(state)
      end

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:set_interval, interval}, _from, state) do
    Logger.info("[Crawler.Worker] Setting interval: #{interval}ms")

    state = cancel_scheduled_crawl(state)
    state = %{state | crawl_interval: interval}
    state = if state.enabled, do: schedule_next_crawl(state), else: state

    {:reply, :ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:perform_crawl, state) do
    Logger.info("[Crawler.Worker] Automatic crawl started")

    state = start_crawl(state)
    state = if state.enabled, do: schedule_next_crawl(state), else: state

    {:noreply, state}
  end

  @impl true
  def handle_info({:crawl_complete, result}, state) do
    Logger.info("[Crawler.Worker] Crawl completed: #{inspect(result)}")

    # Update stats
    stats = update_stats(state.stats, result)

    # Broadcast completion
    broadcast_progress(%{
      status: :completed,
      result: result,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    state = %{
      state
      | current_crawl: nil,
        last_crawl: %{
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          result: result
        },
        stats: stats
    }

    {:noreply, state}
  end

  @impl true
  def handle_info({:crawl_failed, reason}, state) do
    Logger.error("[Crawler.Worker] Crawl failed: #{inspect(reason)}")

    # Broadcast failure
    broadcast_progress(%{
      status: :failed,
      reason: reason,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    state = %{
      state
      | current_crawl: nil,
        last_crawl: %{
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          result: {:error, reason}
        }
    }

    {:noreply, state}
  end

  # Private Functions

  defp schedule_next_crawl(state) do
    # Cancel existing timer if any
    state = cancel_scheduled_crawl(state)

    # Schedule new timer
    timer_ref = Process.send_after(self(), :perform_crawl, state.crawl_interval)

    Logger.info("[Crawler.Worker] Next crawl scheduled in #{state.crawl_interval}ms")

    %{state | timer_ref: timer_ref}
  end

  defp cancel_scheduled_crawl(%{timer_ref: nil} = state), do: state

  defp cancel_scheduled_crawl(%{timer_ref: ref} = state) do
    Process.cancel_timer(ref)
    %{state | timer_ref: nil}
  end

  defp start_crawl(state) do
    # Start async crawl task
    parent = self()

    Task.async(fn ->
      broadcast_progress(%{
        status: :started,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })

      # Step 1: Fetch article links
      broadcast_progress(%{
        status: :fetching_links,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })

      case IdnerClient.fetch_article_links() do
        {:ok, urls} ->
          broadcast_progress(%{
            status: :crawling_articles,
            total: length(urls),
            current: 0,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          })

          # Step 2: Crawl articles
          # IdnerClient.crawl_articles/1 always returns {:ok, result}
          {:ok, result} = IdnerClient.crawl_articles(urls)
          send(parent, {:crawl_complete, result})

        {:error, reason} ->
          send(parent, {:crawl_failed, reason})
      end
    end)

    %{state | current_crawl: %{started_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  defp update_stats(stats, result) do
    %{
      total_crawls: stats.total_crawls + 1,
      total_articles: stats.total_articles + Map.get(result, :success, 0),
      # Would need to track places separately
      total_places: stats.total_places
    }
  end

  defp broadcast_progress(progress) do
    Phoenix.PubSub.broadcast(@pubsub, @topic, {:crawler_progress, progress})
  end
end
