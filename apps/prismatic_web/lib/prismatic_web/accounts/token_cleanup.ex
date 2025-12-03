defmodule PrismaticWeb.Accounts.TokenCleanup do
  @moduledoc """
  Background GenServer that periodically cleans up expired authentication tokens.

  This prevents unbounded database growth by removing:
  - Expired session tokens (> 60 days old)
  - Expired reset password tokens (> 1 day old)
  - Expired confirmation tokens (> 7 days old)
  - Expired email change tokens (> 7 days old)

  ## Configuration

      config :prismatic_web, PrismaticWeb.Accounts.TokenCleanup,
        cleanup_interval_hours: 24,  # Run cleanup every 24 hours
        initial_delay_minutes: 60,   # Wait 1 hour after startup
        batch_size: 1000             # Delete 1000 tokens per batch

  ## Telemetry Events

  Emits the following telemetry events:

  - `[:prismatic_web, :token_cleanup, :start]` - Cleanup started
  - `[:prismatic_web, :token_cleanup, :complete]` - Cleanup completed successfully
  - `[:prismatic_web, :token_cleanup, :error]` - Cleanup failed

  Metadata includes:
  - `:deleted_count` - Number of tokens deleted
  - `:duration_ms` - Time taken for cleanup
  - `:error` - Error details (for error events)
  """

  use GenServer

  alias PrismaticWeb.Accounts

  require Logger

  @type state :: %{
          cleanup_interval_ms: non_neg_integer(),
          batch_size: non_neg_integer(),
          timer_ref: reference() | nil
        }

  # Default configuration
  @default_cleanup_interval_hours 24
  @default_initial_delay_minutes 60
  @default_batch_size 1000

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Starts the token cleanup GenServer.

  ## Options

  - `:cleanup_interval_hours` - Hours between cleanup runs (default: 24)
  - `:initial_delay_minutes` - Minutes to wait before first cleanup (default: 60)
  - `:batch_size` - Number of tokens to delete per batch (default: 1000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Triggers an immediate cleanup run (for testing or manual intervention).

  Returns `{:ok, deleted_count}` on success.
  """
  @spec trigger_cleanup() :: {:ok, non_neg_integer()} | {:error, term()}
  def trigger_cleanup do
    GenServer.call(__MODULE__, :trigger_cleanup, to_timeout(second: 30))
  end

  @doc """
  Gets the current cleanup configuration.
  """
  @spec get_config() :: map()
  def get_config do
    GenServer.call(__MODULE__, :get_config, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    # Load configuration from application config with fallback to defaults
    app_config = Application.get_env(:prismatic_web, __MODULE__, [])
    config = Keyword.merge(app_config, opts)

    cleanup_interval_hours =
      Keyword.get(config, :cleanup_interval_hours, @default_cleanup_interval_hours)

    initial_delay_minutes =
      Keyword.get(config, :initial_delay_minutes, @default_initial_delay_minutes)

    batch_size = Keyword.get(config, :batch_size, @default_batch_size)

    state = %{
      cleanup_interval_ms: hours_to_ms(cleanup_interval_hours),
      batch_size: batch_size,
      timer_ref: nil
    }

    Logger.info(
      "[TokenCleanup] Starting with interval=#{cleanup_interval_hours}h, " <>
        "initial_delay=#{initial_delay_minutes}m, batch_size=#{batch_size}"
    )

    # Schedule first cleanup after initial delay
    initial_delay_ms = minutes_to_ms(initial_delay_minutes)
    {:ok, schedule_cleanup(state, initial_delay_ms)}
  end

  @impl true
  def handle_call(:trigger_cleanup, _from, state) do
    case perform_cleanup(state.batch_size) do
      {:ok, count} ->
        {:reply, {:ok, count}, state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    config = %{
      cleanup_interval_ms: state.cleanup_interval_ms,
      cleanup_interval_hours: ms_to_hours(state.cleanup_interval_ms),
      batch_size: state.batch_size
    }

    {:reply, config, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    Logger.info("[TokenCleanup] Starting scheduled cleanup")

    case perform_cleanup(state.batch_size) do
      {:ok, count} ->
        Logger.info("[TokenCleanup] Completed successfully, deleted #{count} expired tokens")

      {:error, reason} ->
        Logger.error("[TokenCleanup] Failed: #{inspect(reason)}")
    end

    # Schedule next cleanup
    {:noreply, schedule_cleanup(state, state.cleanup_interval_ms)}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec perform_cleanup(non_neg_integer()) :: {:ok, non_neg_integer()} | {:error, term()}
  defp perform_cleanup(batch_size) do
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry(:start, %{batch_size: batch_size})

    result =
      try do
        # Delegate to Accounts context for actual deletion
        case Accounts.delete_expired_tokens(batch_size: batch_size) do
          {:ok, count} ->
            duration_ms = System.monotonic_time(:millisecond) - start_time

            emit_telemetry(:complete, %{
              deleted_count: count,
              duration_ms: duration_ms,
              batch_size: batch_size
            })

            {:ok, count}

          {:error, reason} = error ->
            duration_ms = System.monotonic_time(:millisecond) - start_time

            emit_telemetry(:error, %{
              error: reason,
              duration_ms: duration_ms,
              batch_size: batch_size
            })

            error
        end
      rescue
        exception ->
          duration_ms = System.monotonic_time(:millisecond) - start_time

          emit_telemetry(:error, %{
            error: exception,
            duration_ms: duration_ms,
            batch_size: batch_size
          })

          {:error, exception}
      end

    result
  end

  @spec schedule_cleanup(state(), non_neg_integer()) :: state()
  defp schedule_cleanup(state, delay_ms) do
    # Cancel previous timer if exists
    if state.timer_ref do
      Process.cancel_timer(state.timer_ref)
    end

    # Schedule next cleanup
    timer_ref = Process.send_after(self(), :cleanup, delay_ms)

    %{state | timer_ref: timer_ref}
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_web, :token_cleanup, event],
      %{system_time: System.system_time()},
      metadata
    )
  end

  # Time conversion helpers
  @spec hours_to_ms(non_neg_integer()) :: non_neg_integer()
  defp hours_to_ms(hours), do: hours * 60 * 60 * 1000

  @spec minutes_to_ms(non_neg_integer()) :: non_neg_integer()
  defp minutes_to_ms(minutes), do: minutes * 60 * 1000

  @spec ms_to_hours(non_neg_integer()) :: float()
  defp ms_to_hours(ms), do: ms / (60 * 60 * 1000)
end
