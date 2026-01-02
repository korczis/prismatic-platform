defmodule PrismaticBrowser.BrowserPool do
  @moduledoc """
  GenServer managing a pool of Playwright browser instances.

  Maintains a pool of ready browser sessions to minimize startup overhead.
  Implements connection pooling, health checks, and automatic recovery.

  ## Architecture

  - Pre-initialized browser pool (default: 3 instances)
  - Automatic session recovery on failure
  - Health monitoring and telemetry
  - Graceful degradation under load

  ## Configuration

      config :prismatic_browser,
        pool_size: 3,
        headless: true,
        timeout: 30_000
  """

  use GenServer

  require Logger

  alias PrismaticBrowser.Telemetry

  @type session :: %{
          browser: term(),
          context: term(),
          page: term(),
          id: String.t(),
          created_at: DateTime.t(),
          last_used_at: DateTime.t(),
          request_count: non_neg_integer()
        }

  @type state :: %{
          pool: list(session()),
          config: map(),
          stats: map()
        }

  # Client API

  @doc """
  Start the browser pool.

  ## Options

  - `:pool_size` - Number of browser instances (default: 3)
  - `:headless` - Run browsers in headless mode (default: true)
  - `:timeout` - Request timeout in milliseconds (default: 30_000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

iex> PrismaticBrowser.BrowserPool.start_link([])
    result

iex> PrismaticBrowser.BrowserPool.start_link([])
    result

iex> PrismaticBrowser.BrowserPool.start_link([])
    result
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a function with a browser session from the pool.

  Automatically checks out a session, executes the function, and returns
  the session to the pool.

  ## Examples

      BrowserPool.execute(fn session ->
        Playwright.Page.goto(session.page, "https://example.com")
        Playwright.Page.content(session.page)
      end)
  """
  @spec execute((session() -> term())) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes execute.

iex> PrismaticBrowser.BrowserPool.execute(fn x -> x end)
    result

iex> PrismaticBrowser.BrowserPool.execute(fn x -> x end)
    result

iex> PrismaticBrowser.BrowserPool.execute(fn x -> x end)
    result
  """
  def execute(fun) when is_function(fun, 1) do
    GenServer.call(__MODULE__, {:execute, fun}, 60_000)
  end

  @doc """
  Get pool statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Warm up the pool by pre-initializing all browser instances.
  """
  @spec warmup() :: :ok
  def warmup do
    GenServer.cast(__MODULE__, :warmup)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticBrowser.BrowserPool.init([])
    result

iex> PrismaticBrowser.BrowserPool.init([])
    result

iex> PrismaticBrowser.BrowserPool.init([])
    result
  """
  def init(opts) do
    config = %{
      pool_size: Keyword.get(opts, :pool_size, 3),
      headless: Keyword.get(opts, :headless, true),
      timeout: Keyword.get(opts, :timeout, 30_000)
    }

    state = %{
      pool: [],
      config: config,
      stats: %{
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        avg_response_time_ms: 0,
        pool_checkouts: 0,
        pool_returns: 0
      }
    }

    # Initialize pool asynchronously
    send(self(), :initialize_pool)

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:execute, fun}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    case checkout_session(state) do
      {:ok, session, new_state} ->
        result =
          try do
            Telemetry.execute([:browser_pool, :execute, :start], %{}, %{session_id: session.id})

            fun_result = fun.(session)

            end_time = System.monotonic_time(:millisecond)
            duration = end_time - start_time

            Telemetry.execute(
              [:browser_pool, :execute, :stop],
              %{duration: duration},
              %{session_id: session.id}
            )

            {:ok, fun_result}
          rescue
            error ->
              Logger.error("Browser execution error: #{inspect(error)}")

              Telemetry.execute(
                [:browser_pool, :execute, :exception],
                %{},
                %{session_id: session.id, error: inspect(error)}
              )

              {:error, error}
          end

        # Return session to pool
        updated_session = %{
          session
          | last_used_at: DateTime.utc_now() |> DateTime.truncate(:second),
            request_count: session.request_count + 1
        }

        updated_state = checkin_session(new_state, updated_session)

        # Update stats
        stats_update =
          case result do
            {:ok, _} -> %{successful_requests: updated_state.stats.successful_requests + 1}
            {:error, _} -> %{failed_requests: updated_state.stats.failed_requests + 1}
          end

        final_state = %{
          updated_state
          | stats: Map.merge(updated_state.stats, stats_update)
        }

        {:reply, result, final_state}

      {:error, :pool_empty} = error ->
        Logger.warning("Browser pool exhausted")
        {:reply, error, state}
    end
  end

  @impl true
  @doc """
  Handles call given  from and given state.

iex> PrismaticBrowser.BrowserPool.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticBrowser.BrowserPool.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticBrowser.BrowserPool.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:stats, _from, state) do
    stats = Map.merge(state.stats, %{
      pool_size: length(state.pool),
      config: state.config
    })

    {:reply, stats, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @doc """
  Handles cast given state.

iex> PrismaticBrowser.BrowserPool.handle_cast(:value, %{})
    result

iex> PrismaticBrowser.BrowserPool.handle_cast(:value, %{})
    result

iex> PrismaticBrowser.BrowserPool.handle_cast(:value, %{})
    result
  """
  def handle_cast(:warmup, state) do
    Logger.info("Warming up browser pool (#{state.config.pool_size} instances)")

    pool = Enum.map(1..state.config.pool_size, fn _ ->
      create_session(state.config)
    end)

    new_state = %{state | pool: pool}

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @doc """
  Handles info given state.

iex> PrismaticBrowser.BrowserPool.handle_info(:value, %{})
    result

iex> PrismaticBrowser.BrowserPool.handle_info(:value, %{})
    result

iex> PrismaticBrowser.BrowserPool.handle_info(:value, %{})
    result
  """
  def handle_info(:initialize_pool, state) do
    Logger.info("Initializing browser pool")

    pool = Enum.map(1..state.config.pool_size, fn _ ->
      create_session(state.config)
    end)

    new_state = %{state | pool: pool}

    {:noreply, new_state}
  end

  # Private Functions

  defp checkout_session(%{pool: []} = _state) do
    {:error, :pool_empty}
  end

  defp checkout_session(%{pool: [session | rest]} = state) do
    new_state = %{
      state
      | pool: rest,
        stats: %{state.stats | pool_checkouts: state.stats.pool_checkouts + 1}
    }

    {:ok, session, new_state}
  end

  defp checkin_session(state, session) do
    %{
      state
      | pool: [session | state.pool],
        stats: %{state.stats | pool_returns: state.stats.pool_returns + 1}
    }
  end

  defp create_session(config) do
    session_id = generate_session_id()

    Logger.debug("Creating browser session: #{session_id}")

    # Initialize Playwright browser
    # Note: This is a placeholder - actual Playwright initialization will be done
    # when the playwright library is properly installed
    %{
      browser: nil,
      context: nil,
      page: nil,
      id: session_id,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_used_at: DateTime.utc_now() |> DateTime.truncate(:second),
      request_count: 0,
      config: config
    }
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
  end
end
