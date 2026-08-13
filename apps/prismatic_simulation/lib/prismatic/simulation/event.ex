defmodule Prismatic.Simulation.Event do
  @moduledoc """
  An event is an **immutable fact** emitted by the engine as the result of a
  successfully processed command (or a kernel lifecycle transition).

  Events are the canonical history of a simulation. Rules enforced elsewhere in
  the kernel:

    * `sequence` is strictly monotonic within a simulation and begins at 1,
    * `id` is deterministic (see `Prismatic.Simulation.Ids`) so replay is stable,
    * `logical_time` never moves backwards,
    * `rng_state` carries the authoritative RNG continuation as of this event so
      that replay reconstructs randomness exactly,
    * `recorded_at` is wall-clock persistence metadata only and is excluded from
      the state hash.
  """

  alias Prismatic.Simulation.RNG

  @schema_version 1

  @type t :: %__MODULE__{
          id: String.t(),
          simulation_id: String.t(),
          sequence: pos_integer(),
          type: atom() | String.t(),
          logical_time: non_neg_integer(),
          actor_id: term() | nil,
          payload: map(),
          metadata: map(),
          command_id: String.t() | nil,
          causation_id: term() | nil,
          correlation_id: term() | nil,
          rng_state: RNG.State.t() | nil,
          schema_version: pos_integer(),
          recorded_at: DateTime.t() | nil
        }

  @enforce_keys [:id, :simulation_id, :sequence, :type]
  defstruct id: nil,
            simulation_id: nil,
            sequence: nil,
            type: nil,
            logical_time: 0,
            actor_id: nil,
            payload: %{},
            metadata: %{},
            command_id: nil,
            causation_id: nil,
            correlation_id: nil,
            rng_state: nil,
            schema_version: @schema_version,
            recorded_at: nil

  @doc "The current supported event schema version."
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version

  @doc """
  Smart constructor validating the structural invariants of an event.

  ## Examples

      iex> {:ok, ev} = Prismatic.Simulation.Event.new(%{id: "e1", simulation_id: "s1", sequence: 1, type: :counter_incremented})
      iex> ev.sequence
      1
      iex> {:error, err} = Prismatic.Simulation.Event.new(%{id: "e1", simulation_id: "s1", sequence: 0, type: :x})
      iex> err.type
      :invalid_command
  """
  @spec new(map()) :: {:ok, t()} | {:error, Prismatic.Simulation.Error.t()}
  def new(attrs) when is_map(attrs) do
    id = Map.get(attrs, :id)
    simulation_id = Map.get(attrs, :simulation_id)
    sequence = Map.get(attrs, :sequence)
    type = Map.get(attrs, :type)
    logical_time = Map.get(attrs, :logical_time, 0)
    payload = Map.get(attrs, :payload, %{})
    metadata = Map.get(attrs, :metadata, %{})

    with :ok <- require_string(:id, id),
         :ok <- require_string(:simulation_id, simulation_id),
         :ok <- require_pos_int(:sequence, sequence),
         :ok <- require_type(type),
         :ok <- require_non_neg_int(:logical_time, logical_time),
         :ok <- require_map(:payload, payload),
         :ok <- require_map(:metadata, metadata) do
      {:ok,
       %__MODULE__{
         id: id,
         simulation_id: simulation_id,
         sequence: sequence,
         type: type,
         logical_time: logical_time,
         actor_id: Map.get(attrs, :actor_id),
         payload: payload,
         metadata: metadata,
         command_id: Map.get(attrs, :command_id),
         causation_id: Map.get(attrs, :causation_id),
         correlation_id: Map.get(attrs, :correlation_id),
         rng_state: Map.get(attrs, :rng_state),
         schema_version: Map.get(attrs, :schema_version, @schema_version),
         recorded_at: Map.get(attrs, :recorded_at)
       }}
    end
  end

  defp require_string(_field, v) when is_binary(v) and v != "", do: :ok

  defp require_string(field, v),
    do: invalid("#{field} must be a non-empty string", %{field: field, given: inspect(v)})

  defp require_pos_int(_field, v) when is_integer(v) and v > 0, do: :ok

  defp require_pos_int(field, v),
    do: invalid("#{field} must be a positive integer", %{field: field, given: inspect(v)})

  defp require_non_neg_int(_field, v) when is_integer(v) and v >= 0, do: :ok

  defp require_non_neg_int(field, v),
    do: invalid("#{field} must be a non-negative integer", %{field: field, given: inspect(v)})

  defp require_type(v) when (is_atom(v) and not is_nil(v)) or (is_binary(v) and v != ""), do: :ok

  defp require_type(v),
    do: invalid("type must be a non-empty atom or string", %{given: inspect(v)})

  defp require_map(_field, v) when is_map(v), do: :ok

  defp require_map(field, v),
    do: invalid("#{field} must be a map", %{field: field, given: inspect(v)})

  defp invalid(message, context),
    do: {:error, Prismatic.Simulation.Error.new(:invalid_command, message, context)}
end
