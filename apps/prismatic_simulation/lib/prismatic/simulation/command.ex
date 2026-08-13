defmodule Prismatic.Simulation.Command do
  @moduledoc """
  A command expresses **requested intent** against a simulation. It is never a
  fact — only the engine, after validation and a deterministic decision, may
  emit `Prismatic.Simulation.Event` facts.

  ## Time fields

    * `logical_time` — the scenario-defined logical tick the command belongs to.
      This is the only time value the deterministic core may reason about.
    * `issued_at` — optional wall-clock metadata for auditing. It MUST NOT
      influence any domain decision or the state hash.

  ## Concurrency / idempotency

    * `expected_sequence` — optional optimistic-concurrency guard; when set it
      must equal the current state sequence at execution time.
    * `id` — supports idempotent, at-most-once processing (duplicate command IDs
      are rejected by the event stream / engine).
  """

  @schema_version 1

  @type t :: %__MODULE__{
          id: String.t(),
          simulation_id: String.t(),
          type: atom() | String.t(),
          actor_id: term() | nil,
          expected_sequence: non_neg_integer() | nil,
          logical_time: non_neg_integer(),
          payload: map(),
          metadata: map(),
          issued_at: DateTime.t() | nil,
          schema_version: pos_integer()
        }

  @enforce_keys [:id, :simulation_id, :type, :logical_time]
  defstruct id: nil,
            simulation_id: nil,
            type: nil,
            actor_id: nil,
            expected_sequence: nil,
            logical_time: 0,
            payload: %{},
            metadata: %{},
            issued_at: nil,
            schema_version: @schema_version

  @doc "The command schema version."
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version

  @doc """
  Smart constructor. Validates structure and returns `{:ok, t}` or a structured
  error. Defaults `payload`/`metadata` to `%{}` and `logical_time` to `0`.

  ## Examples

      iex> {:ok, cmd} = Prismatic.Simulation.Command.new(%{id: "c1", simulation_id: "s1", type: :increment})
      iex> cmd.logical_time
      0
      iex> {:error, err} = Prismatic.Simulation.Command.new(%{id: "c1", type: :increment})
      iex> err.type
      :invalid_command
  """
  @spec new(map()) :: {:ok, t()} | {:error, Prismatic.Simulation.Error.t()}
  def new(attrs) when is_map(attrs) do
    id = Map.get(attrs, :id)
    simulation_id = Map.get(attrs, :simulation_id)
    type = Map.get(attrs, :type)
    logical_time = Map.get(attrs, :logical_time, 0)
    expected_sequence = Map.get(attrs, :expected_sequence)
    payload = Map.get(attrs, :payload, %{})
    metadata = Map.get(attrs, :metadata, %{})

    with :ok <- require_string(:id, id),
         :ok <- require_string(:simulation_id, simulation_id),
         :ok <- require_type(type),
         :ok <- require_non_neg_int(:logical_time, logical_time),
         :ok <- require_optional_non_neg_int(:expected_sequence, expected_sequence),
         :ok <- require_map(:payload, payload),
         :ok <- require_map(:metadata, metadata) do
      {:ok,
       %__MODULE__{
         id: id,
         simulation_id: simulation_id,
         type: type,
         actor_id: Map.get(attrs, :actor_id),
         expected_sequence: expected_sequence,
         logical_time: logical_time,
         payload: payload,
         metadata: metadata,
         issued_at: Map.get(attrs, :issued_at),
         schema_version: Map.get(attrs, :schema_version, @schema_version)
       }}
    end
  end

  defp require_string(_field, v) when is_binary(v) and v != "", do: :ok

  defp require_string(field, v),
    do: invalid("#{field} must be a non-empty string", %{field: field, given: inspect(v)})

  defp require_type(v) when (is_atom(v) and not is_nil(v)) or (is_binary(v) and v != ""), do: :ok

  defp require_type(v),
    do: invalid("type must be a non-empty atom or string", %{given: inspect(v)})

  defp require_non_neg_int(_field, v) when is_integer(v) and v >= 0, do: :ok

  defp require_non_neg_int(field, v),
    do: invalid("#{field} must be a non-negative integer", %{field: field, given: inspect(v)})

  defp require_optional_non_neg_int(_field, nil), do: :ok
  defp require_optional_non_neg_int(field, v), do: require_non_neg_int(field, v)

  defp require_map(_field, v) when is_map(v), do: :ok

  defp require_map(field, v),
    do: invalid("#{field} must be a map", %{field: field, given: inspect(v)})

  defp invalid(message, context),
    do: {:error, Prismatic.Simulation.Error.new(:invalid_command, message, context)}
end
