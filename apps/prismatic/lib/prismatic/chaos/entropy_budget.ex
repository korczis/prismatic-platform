defmodule Prismatic.Chaos.EntropyBudget do
  @moduledoc """
  Entropy budget manager with sliding time window rate limiting.

  The EntropyBudget GenServer tracks and enforces limits on chaos injection
  frequency to prevent system overload. It implements a sliding window algorithm
  that refreshes periodically while maintaining fairness.

  ## Budget Model

  - **Total**: Maximum chaos events per time window (default: 100/hour)
  - **Remaining**: Current available budget in this window
  - **Window**: Time-based sliding window (default: 1 hour = 3,600,000ms)
  - **Intensity**: Affects budget allocation and refresh rate

  ## Intensity Levels

  - `:low` - 50 events/hour, single layer
  - `:medium` - 100 events/hour, multiple layers
  - `:high` - 200 events/hour, all layers
  - `:custom` - User-defined limits

  ## Safety

  When budget is exhausted, all chaos operations are blocked until window refresh.
  This prevents runaway chaos from destabilizing the system.

  ## Examples

      # Check remaining budget
      {:ok, budget} = Prismatic.Chaos.EntropyBudget.check_budget()
      budget.remaining #=> 73

      # Consume budget for an operation
      {:ok, new_budget} = Prismatic.Chaos.EntropyBudget.consume(1)

      # Reset budget (testing only)
      :ok = Prismatic.Chaos.EntropyBudget.reset()
  """

  use GenServer

  require Logger

  alias Prismatic.Chaos.Types

  @default_total 100
  @default_window_ms 3_600_000
  # 1 hour

  # Client API

  @doc """
  Starts the EntropyBudget GenServer.

  ## Options

  - `:total` - Maximum events per window (default: 100)
  - `:window_ms` - Window duration in milliseconds (default: 3,600,000)
  - `:intensity` - Intensity level (default: :medium)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks current budget status without consuming.

  ## Returns

  - `{:ok, budget}` with current budget state
  """
  @spec check_budget() :: {:ok, Types.entropy_budget()}
  def check_budget do
    GenServer.call(__MODULE__, :check_budget, 30_000)
  end

  @doc """
  Consumes budget for chaos operations.

  ## Parameters

  - `amount` - Number of budget units to consume (default: 1)

  ## Returns

  - `{:ok, new_budget}` if budget consumed successfully
  - `{:error, :budget_exhausted}` if insufficient budget
  """
  @spec consume(pos_integer()) :: {:ok, Types.entropy_budget()} | {:error, :budget_exhausted}
  def consume(amount \\ 1) do
    GenServer.call(__MODULE__, {:consume, amount}, 30_000)
  end

  @doc """
  Resets budget to full capacity.

  **WARNING**: For testing/emergency use only. Normal operation should rely
  on automatic window refresh.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  @doc """
  Updates intensity level, adjusting total budget accordingly.

  ## Parameters

  - `intensity` - New intensity level (`:low`, `:medium`, `:high`, `:custom`)
  - `custom_total` - Custom total for `:custom` intensity
  """
  @spec set_intensity(Types.chaos_intensity(), non_neg_integer() | nil) :: :ok
  def set_intensity(intensity, custom_total \\ nil) do
    GenServer.call(__MODULE__, {:set_intensity, intensity, custom_total}, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    intensity = Keyword.get(opts, :intensity, :medium)
    total = calculate_total_for_intensity(intensity, opts)
    window_ms = Keyword.get(opts, :window_ms, @default_window_ms)

    state = %{
      total: total,
      remaining: total,
      window_start: DateTime.utc_now() |> DateTime.truncate(:second),
      window_duration_ms: window_ms,
      intensity: intensity
    }

    # Schedule window refresh
    schedule_window_refresh(window_ms)

    Logger.info(
      "[Entropy Budget] Initialized",
      chaos: true,
      total: total,
      window_ms: window_ms,
      intensity: intensity,
      event: :budget_initialized
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:check_budget, _from, state) do
    # Check if window has expired
    state = maybe_refresh_window(state)
    {:reply, {:ok, state}, state}
  end

  @impl true
  def handle_call({:consume, amount}, _from, state) do
    state = maybe_refresh_window(state)

    if state.remaining >= amount do
      new_state = %{state | remaining: state.remaining - amount}

      Logger.debug(
        "[Entropy Budget] Budget consumed",
        chaos: true,
        amount: amount,
        remaining: new_state.remaining,
        event: :budget_consumed
      )

      {:reply, {:ok, new_state}, new_state}
    else
      Logger.warning(
        "[Entropy Budget] Budget exhausted",
        chaos: true,
        requested: amount,
        remaining: state.remaining,
        event: :budget_exhausted
      )

      {:reply, {:error, :budget_exhausted}, state}
    end
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = %{
      state
      | remaining: state.total,
        window_start: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.warning(
      "[Entropy Budget] Budget manually reset",
      chaos: true,
      total: new_state.total,
      event: :budget_reset
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:set_intensity, intensity, custom_total}, _from, state) do
    total = custom_total || calculate_total_for_intensity(intensity, [])

    new_state = %{
      state
      | intensity: intensity,
        total: total,
        remaining: total,
        window_start: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info(
      "[Entropy Budget] Intensity updated",
      chaos: true,
      intensity: intensity,
      total: total,
      event: :intensity_changed
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:refresh_window, state) do
    new_state = refresh_window(state)

    Logger.info(
      "[Entropy Budget] Window refreshed",
      chaos: true,
      total: new_state.total,
      previous_remaining: state.remaining,
      event: :window_refreshed
    )

    # Schedule next refresh
    schedule_window_refresh(state.window_duration_ms)

    {:noreply, new_state}
  end

  # Private Functions

  @spec maybe_refresh_window(map()) :: map()
  defp maybe_refresh_window(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    window_end = DateTime.add(state.window_start, state.window_duration_ms, :millisecond)

    if DateTime.compare(now, window_end) == :gt do
      refresh_window(state)
    else
      state
    end
  end

  @spec refresh_window(map()) :: map()
  defp refresh_window(state) do
    %{
      state
      | remaining: state.total,
        window_start: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec schedule_window_refresh(pos_integer()) :: reference()
  defp schedule_window_refresh(window_ms) do
    Process.send_after(self(), :refresh_window, window_ms)
  end

  @spec calculate_total_for_intensity(Types.chaos_intensity(), keyword()) :: non_neg_integer()
  defp calculate_total_for_intensity(:low, _opts), do: 50
  defp calculate_total_for_intensity(:medium, _opts), do: 100
  defp calculate_total_for_intensity(:high, _opts), do: 200

  defp calculate_total_for_intensity(:custom, opts) do
    Keyword.get(opts, :total, @default_total)
  end
end
