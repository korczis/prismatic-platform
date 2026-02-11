defmodule AppAiDrift.Epistemic.PersistenceWindow do
  @moduledoc """
  Ecto schema for managing persistence windows and hysteresis.

  Implements debouncing, smoothing, and hysteresis for epistemic metrics
  to prevent rapid state oscillations and ensure stable transitions.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @timestamps_opts [type: :utc_datetime_usec]

  @window_types ~w(hysteresis debounce smoothing accumulation)
  @states ~w(active inactive transitioning)

  schema "ai_drift_persistence_windows" do
    field(:system_id, :string)
    field(:tenant_id, :string)

    # Window configuration
    field(:window_type, :string)
    field(:metric_key, :string)
    field(:window_size_ms, :integer)
    field(:minimum_samples, :integer)

    # Current window state
    field(:current_value, :float)
    field(:window_started_at, :utc_datetime_usec)
    field(:samples_collected, :integer, default: 0)
    field(:values_buffer, {:array, :float}, default: [])

    # Thresholds
    field(:activation_threshold, :float)
    field(:deactivation_threshold, :float)
    field(:current_state, :string)

    # Statistics
    field(:mean_value, :float)
    field(:std_deviation, :float)
    field(:min_value, :float)
    field(:max_value, :float)

    # State changes
    field(:last_state_change_at, :utc_datetime_usec)
    field(:state_changes_count, :integer, default: 0)

    timestamps()
  end

  @required_fields ~w(system_id tenant_id window_type metric_key window_size_ms
                      minimum_samples activation_threshold current_state)a

  @optional_fields ~w(current_value window_started_at samples_collected values_buffer
                      deactivation_threshold mean_value std_deviation min_value
                      max_value last_state_change_at state_changes_count)a

  @doc """
  Creates a changeset for a persistence window.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(window, attrs) do
    window
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:window_type, @window_types)
    |> validate_inclusion(:current_state, @states)
    |> validate_number(:window_size_ms, greater_than: 0)
    |> validate_number(:minimum_samples, greater_than: 0)
    |> validate_number(:samples_collected, greater_than_or_equal_to: 0)
    |> validate_hysteresis_thresholds()
    |> update_statistics()
  end

  defp validate_hysteresis_thresholds(changeset) do
    window_type = get_field(changeset, :window_type)
    activation = get_field(changeset, :activation_threshold)
    deactivation = get_field(changeset, :deactivation_threshold)

    if (window_type == "hysteresis" and deactivation) && activation do
      if deactivation >= activation do
        add_error(
          changeset,
          :deactivation_threshold,
          "must be less than activation threshold for hysteresis"
        )
      else
        changeset
      end
    else
      changeset
    end
  end

  defp update_statistics(changeset) do
    values = get_field(changeset, :values_buffer) || []

    if length(values) > 0 do
      mean = Enum.sum(values) / length(values)
      min = Enum.min(values)
      max = Enum.max(values)

      variance =
        values
        |> Enum.map(fn v -> (v - mean) * (v - mean) end)
        |> Enum.sum()
        |> Kernel./(length(values))

      std_dev = :math.sqrt(variance)

      changeset
      |> put_change(:mean_value, mean)
      |> put_change(:std_deviation, std_dev)
      |> put_change(:min_value, min)
      |> put_change(:max_value, max)
      |> put_change(:samples_collected, length(values))
    else
      changeset
    end
  end

  @doc """
  Adds a new value to the persistence window and determines if state should change.

  DETERMINISM: Pass explicit `state_change_time` for deterministic replay.
  """
  @spec add_value(t(), float(), DateTime.t() | nil) :: {:ok, t()} | {:state_change, t(), atom()}
  def add_value(%__MODULE__{} = window, value, state_change_time \\ nil) when is_float(value) do
    # Add to buffer (sliding window)
    updated_buffer = slide_window(window.values_buffer ++ [value], window.window_size_ms)

    # Update current value
    updated_window = %{
      window
      | values_buffer: updated_buffer,
        current_value: value,
        samples_collected: length(updated_buffer)
    }

    # Check for state change
    case check_state_transition(updated_window) do
      {:change, new_state} ->
        {:state_change,
         %{
           updated_window
           | current_state: to_string(new_state),
             last_state_change_at: state_change_time,
             state_changes_count: window.state_changes_count + 1
         }, new_state}

      :no_change ->
        {:ok, updated_window}
    end
  end

  defp slide_window(buffer, max_size) when length(buffer) > max_size do
    Enum.drop(buffer, length(buffer) - max_size)
  end

  defp slide_window(buffer, _), do: buffer

  defp check_state_transition(%__MODULE__{} = window) do
    cond do
      not has_enough_samples?(window) ->
        :no_change

      window.window_type == "hysteresis" ->
        check_hysteresis_transition(window)

      window.window_type == "debounce" ->
        check_debounce_transition(window)

      window.window_type == "smoothing" ->
        check_smoothing_transition(window)

      true ->
        check_threshold_transition(window)
    end
  end

  defp has_enough_samples?(window) do
    window.samples_collected >= window.minimum_samples
  end

  defp check_hysteresis_transition(window) do
    case window.current_state do
      "active" ->
        if window.mean_value <= window.deactivation_threshold do
          {:change, :inactive}
        else
          :no_change
        end

      "inactive" ->
        if window.mean_value >= window.activation_threshold do
          {:change, :active}
        else
          :no_change
        end

      _ ->
        :no_change
    end
  end

  defp check_debounce_transition(window) do
    # All samples must be above/below threshold
    all_above = Enum.all?(window.values_buffer, &(&1 >= window.activation_threshold))
    all_below = Enum.all?(window.values_buffer, &(&1 < window.activation_threshold))

    case window.current_state do
      "active" when all_below -> {:change, :inactive}
      "inactive" when all_above -> {:change, :active}
      _ -> :no_change
    end
  end

  defp check_smoothing_transition(window) do
    # Use moving average for smooth transitions
    if window.mean_value >= window.activation_threshold and window.current_state != "active" do
      {:change, :active}
    else
      if window.mean_value < window.activation_threshold and window.current_state != "inactive" do
        {:change, :inactive}
      else
        :no_change
      end
    end
  end

  defp check_threshold_transition(window) do
    if window.current_value >= window.activation_threshold and window.current_state != "active" do
      {:change, :active}
    else
      if window.current_value < window.activation_threshold and window.current_state != "inactive" do
        {:change, :inactive}
      else
        :no_change
      end
    end
  end

  @doc """
  Determines if the window is ready for evaluation based on sample requirements.
  """
  @spec ready?(t()) :: boolean()
  def ready?(%__MODULE__{} = window) do
    window.samples_collected >= window.minimum_samples
  end

  @doc """
  Resets the persistence window, clearing all samples and statistics.

  DETERMINISM: Pass explicit `reset_time` for deterministic replay.
  """
  @spec reset(t(), DateTime.t() | nil) :: t()
  def reset(%__MODULE__{} = window, reset_time \\ nil) do
    %{
      window
      | values_buffer: [],
        samples_collected: 0,
        current_value: nil,
        mean_value: nil,
        std_deviation: nil,
        min_value: nil,
        max_value: nil,
        window_started_at: reset_time
    }
  end
end
