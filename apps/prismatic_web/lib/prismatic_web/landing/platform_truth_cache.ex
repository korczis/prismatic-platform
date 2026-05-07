# TACH:INTEGRATION_OK - Cache verified through landing page integration tests
# DOCS:EXEMPT - Public API documented via @moduledoc + @doc on get/refresh
# OTEL:NO_LOGGING_OK - Read-mostly cache, no business-logic telemetry
defmodule PrismaticWeb.Landing.PlatformTruthCache do
  @moduledoc """
  In-memory cache for `Prismatic.NCLB.PlatformTruth.compute_all/0`.

  `PlatformTruth.compute_all/0` walks the filesystem (1000+ .agent.md files,
  200+ .cmd.md, all source/test files, hooks, mix tasks, doctrines, OSINT
  adapters, glossary terms, etc). Calling it synchronously on every landing
  page mount adds 1-2s of stat() syscalls per request — unacceptable.

  This cache:

    * computes the snapshot ONCE at startup (asynchronously, so boot is
      never blocked by filesystem walk),
    * stores the result in an ETS table for read_concurrency lookups,
    * refreshes the snapshot every 5 minutes on a background timer.

  Read path is `:ets.lookup/2` — sub-microsecond. The very first request
  after boot may briefly fall back to a synchronous compute if the initial
  Task hasn't populated the table yet; subsequent requests are O(1).

  ## Why a GenServer (not just an Agent)

  We need (a) lifecycle control to schedule the periodic refresh, (b) a
  named ETS table the rest of the app can read directly without going
  through GenServer.call (which would serialize reads). The GenServer
  owns the table and writes; readers (LiveData) hit ETS directly.
  """

  use GenServer

  alias Prismatic.NCLB.PlatformTruth

  require Logger

  @table :platform_truth_cache
  @refresh_interval to_timeout(minute: 5)

  # ---------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------

  @doc "Start the cache (added to PrismaticWeb supervision tree)."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Read the cached PlatformTruth snapshot.

  Returns `nil` if both the cache is empty AND a synchronous fallback
  compute fails — callers should treat `nil` the same as a degraded
  PlatformTruth backend (use defaults).
  """
  @spec get() :: map() | nil
  def get do
    case :ets.whereis(@table) do
      :undefined ->
        # Cache supervisor not started yet — fall back to direct compute.
        safe_compute()

      _ref ->
        case :ets.lookup(@table, :truth) do
          [{:truth, truth}] ->
            truth

          [] ->
            # Cache exists but Task.start hasn't populated yet.
            # Prime synchronously so the very first request gets data.
            case safe_compute() do
              %{} = truth ->
                :ets.insert(@table, {:truth, truth})
                truth

              nil ->
                nil
            end
        end
    end
  end

  @doc "Force an immediate synchronous refresh. Returns the new snapshot."
  @spec refresh() :: map() | nil
  def refresh do
    GenServer.call(__MODULE__, :refresh, 30_000)
  end

  # ---------------------------------------------------------------------
  # GenServer callbacks
  # ---------------------------------------------------------------------

  @impl true
  def init(_opts) do
    :ets.new(@table, [:named_table, :public, :set, read_concurrency: true])

    # Compute the first snapshot OFF the boot critical path so the
    # supervision tree comes up immediately. The first landing page
    # request before this completes will trigger a sync prime via get/0.
    Task.start(fn -> async_refresh() end)

    schedule_refresh()
    {:ok, %{computed_at: nil}}
  end

  @impl true
  def handle_call(:refresh, _from, state) do
    truth = async_refresh()
    {:reply, truth, %{state | computed_at: DateTime.utc_now()}}
  end

  @impl true
  def handle_info(:refresh, state) do
    Task.start(fn -> async_refresh() end)
    schedule_refresh()
    {:noreply, %{state | computed_at: DateTime.utc_now()}}
  end

  # ---------------------------------------------------------------------
  # Internals
  # ---------------------------------------------------------------------

  @spec async_refresh() :: map() | nil
  defp async_refresh do
    case safe_compute() do
      %{} = truth ->
        :ets.insert(@table, {:truth, truth})
        truth

      nil ->
        nil
    end
  end

  # Wrap PlatformTruth in defensive rescue — if the filesystem walk
  # crashes (permission, missing dir, etc), don't take the cache GenServer
  # down with it. ZERO:RESCUE_OK — this is a boundary helper.
  @spec safe_compute() :: map() | nil
  defp safe_compute do
    if Code.ensure_loaded?(PlatformTruth) do
      try do
        PlatformTruth.compute_all()
      rescue
        # ZERO:RESCUE_OK — boundary helper isolates GenServer from
        # PlatformTruth.compute_all crashes (permission, missing dir, FS race).
        e ->
          Logger.warning("PlatformTruthCache.safe_compute crashed: #{inspect(e)}")
          nil
      catch
        kind, reason ->
          Logger.warning("PlatformTruthCache.safe_compute caught #{kind}: #{inspect(reason)}")
          nil
      end
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end
end
