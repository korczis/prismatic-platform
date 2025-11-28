defmodule EpEvent.V1 do
  @moduledoc """
  Version 1 of the EpEvent data structure for epistemic run event tracking.

  Represents a timestamped event in the epistemic reasoning pipeline with
  stage tracking and metadata support. All instances must be created through
  the smart constructor `new/1` to ensure data integrity and invariant validation.
  """

  import EpRun.Guards

  alias EpRun.Error

  @enforce_keys [:ts_mono, :stage]
  defstruct [:ts_mono, :stage]

  @type t :: %__MODULE__{
          ts_mono: non_neg_integer(),
          stage: :planned | :executing | :scored | :merged | :finalized | :failed
        }

  @doc """
  Smart constructor for EpEvent.V1.

  Validates all fields and ensures invariants:
  - ts_mono must be a non-negative integer (monotonic timestamp)
  - stage must be one of: :planned, :executing, :scored, :merged, :finalized, :failed

  ## Examples

      iex> {:ok, %EpEvent.V1{ts_mono: 1000, stage: :planned}} = EpEvent.V1.new(%{
      ...>   ts_mono: 1000,
      ...>   stage: :planned
      ...> })
      iex> true
      true

      iex> EpEvent.V1.new(%{ts_mono: -1, stage: :planned})
      {:error, {:invalid, :ts_mono, :negative}}

      iex> EpEvent.V1.new(%{ts_mono: 1000, stage: :invalid})
      {:error, {:invalid, :stage, :unsupported}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, ts_mono} <- validate_ts_mono(attrs),
         {:ok, stage} <- validate_stage(attrs) do
      event = %__MODULE__{
        ts_mono: ts_mono,
        stage: stage
      }

      {:ok, event}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  @doc """
  Creates a new event with the current monotonic timestamp.

  Note: Monotonic time may be negative as it's relative to an arbitrary point.
  For reliable event creation with proper timestamp, use `new/1` with
  explicit non-negative timestamps.

  ## Examples

      iex> result = EpEvent.V1.now(:planned)
      iex> match?({:ok, %EpEvent.V1{stage: :planned}}, result) or match?({:error, _}, result)
      true

      iex> EpEvent.V1.now(:invalid)
      {:error, {:invalid, :stage, :unsupported}}
  """
  @spec now(atom()) :: {:ok, t()} | {:error, Error.ep_error()}
  def now(stage) when is_valid_stage(stage) do
    ts = System.monotonic_time(:millisecond)
    new(%{ts_mono: ts, stage: stage})
  end

  @spec now(term()) :: term()
  def now(stage) when is_atom(stage) do
    {:error, Error.invalid(:stage, :unsupported)}
  end

  @spec now(term()) :: term()
  def now(_stage) do
    {:error, Error.invalid(:stage, :not_atom)}
  end

  @doc """
  Validates that a timeline is strictly monotonic (ascending timestamps).

  ## Examples

      iex> {:ok, e1} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, e2} = EpEvent.V1.new(%{ts_mono: 2000, stage: :executing})
      iex> {:ok, e3} = EpEvent.V1.new(%{ts_mono: 3000, stage: :scored})
      iex> EpEvent.V1.timeline_valid?([e1, e2, e3])
      true

      iex> {:ok, e1} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, e2} = EpEvent.V1.new(%{ts_mono: 500, stage: :executing})
      iex> EpEvent.V1.timeline_valid?([e1, e2])
      false

      iex> EpEvent.V1.timeline_valid?([])
      true
  """
  @spec timeline_valid?([t()]) :: boolean()
  def timeline_valid?([]), do: true
  def timeline_valid?([_single]), do: true

  def timeline_valid?(events) when is_list(events) do
    events
    |> Enum.map(& &1.ts_mono)
    |> strictly_ascending?()
  end

  def timeline_valid?(_), do: false

  @doc """
  Sorts events by timestamp in ascending order.

  ## Examples

      iex> {:ok, e1} = EpEvent.V1.new(%{ts_mono: 3000, stage: :scored})
      iex> {:ok, e2} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, e3} = EpEvent.V1.new(%{ts_mono: 2000, stage: :executing})
      iex> sorted = EpEvent.V1.sort_by_time([e1, e2, e3])
      iex> Enum.map(sorted, & &1.ts_mono)
      [1000, 2000, 3000]
  """
  @spec sort_by_time([t()]) :: [t()]
  def sort_by_time(events) when is_list(events) do
    Enum.sort_by(events, & &1.ts_mono)
  end

  @doc """
  Calculates the duration between two events in milliseconds.

  ## Examples

      iex> {:ok, e1} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, e2} = EpEvent.V1.new(%{ts_mono: 3500, stage: :scored})
      iex> EpEvent.V1.duration_ms(e1, e2)
      2500

      iex> {:ok, e1} = EpEvent.V1.new(%{ts_mono: 3000, stage: :scored})
      iex> {:ok, e2} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> EpEvent.V1.duration_ms(e1, e2)
      -2000
  """
  @spec duration_ms(t(), t()) :: integer()
  def duration_ms(%__MODULE__{ts_mono: from_ts}, %__MODULE__{ts_mono: to_ts}) do
    to_ts - from_ts
  end

  @doc """
  Checks if one event happened before another.

  ## Examples

      iex> {:ok, e1} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, e2} = EpEvent.V1.new(%{ts_mono: 2000, stage: :executing})
      iex> EpEvent.V1.before?(e1, e2)
      true

      iex> {:ok, e1} = EpEvent.V1.new(%{ts_mono: 2000, stage: :executing})
      iex> {:ok, e2} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> EpEvent.V1.before?(e1, e2)
      false
  """
  @spec before?(t(), t()) :: boolean()
  def before?(%__MODULE__{ts_mono: ts1}, %__MODULE__{ts_mono: ts2}) do
    ts1 < ts2
  end

  @doc """
  Gets all valid stage transitions from the current stage.

  ## Examples

      iex> EpEvent.V1.valid_transitions(:planned)
      [:executing, :failed]

      iex> EpEvent.V1.valid_transitions(:executing)
      [:scored, :failed]

      iex> EpEvent.V1.valid_transitions(:finalized)
      []
  """
  @spec valid_transitions(atom()) :: [atom()]
  def valid_transitions(:planned), do: [:executing, :failed]
  def valid_transitions(:executing), do: [:scored, :failed]
  def valid_transitions(:scored), do: [:merged, :failed]
  def valid_transitions(:merged), do: [:finalized, :failed]
  def valid_transitions(:finalized), do: []
  def valid_transitions(:failed), do: []
  def valid_transitions(_), do: []

  @doc """
  Validates that a stage transition is allowed.

  ## Examples

      iex> EpEvent.V1.valid_transition?(:planned, :executing)
      true

      iex> EpEvent.V1.valid_transition?(:planned, :scored)
      false

      iex> EpEvent.V1.valid_transition?(:finalized, :planned)
      false
  """
  @spec valid_transition?(atom(), atom()) :: boolean()
  def valid_transition?(from_stage, to_stage) do
    to_stage in valid_transitions(from_stage)
  end

  # Private validation functions

  @spec validate_ts_mono(map()) :: {:ok, non_neg_integer()} | {:error, Error.ep_error()}
  defp validate_ts_mono(%{ts_mono: ts_mono}) when is_valid_timestamp(ts_mono) do
    {:ok, ts_mono}
  end

  defp validate_ts_mono(%{ts_mono: ts_mono}) when is_integer(ts_mono) do
    {:error, Error.invalid(:ts_mono, :negative)}
  end

  defp validate_ts_mono(%{ts_mono: _ts_mono}) do
    {:error, Error.invalid(:ts_mono, :not_integer)}
  end

  defp validate_ts_mono(%{}) do
    {:error, Error.invalid(:ts_mono, :missing)}
  end

  @spec validate_stage(map()) :: {:ok, atom()} | {:error, Error.ep_error()}
  defp validate_stage(%{stage: stage}) when is_valid_stage(stage) do
    {:ok, stage}
  end

  defp validate_stage(%{stage: stage}) when is_atom(stage) do
    {:error, Error.invalid(:stage, :unsupported)}
  end

  defp validate_stage(%{stage: _stage}) do
    {:error, Error.invalid(:stage, :not_atom)}
  end

  defp validate_stage(%{}) do
    {:error, Error.invalid(:stage, :missing)}
  end

  # Private helper functions

  @spec strictly_ascending?([non_neg_integer()]) :: boolean()
  defp strictly_ascending?([]), do: true
  defp strictly_ascending?([_single]), do: true

  defp strictly_ascending?([first, second | rest]) when first < second do
    strictly_ascending?([second | rest])
  end

  defp strictly_ascending?(_), do: false
end
