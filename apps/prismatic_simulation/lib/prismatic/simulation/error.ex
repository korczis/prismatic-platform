defmodule Prismatic.Simulation.Error do
  @moduledoc """
  Structured, diagnostic error for the deterministic simulation kernel.

  The kernel never returns ambiguous `{:error, :invalid}` tuples. Every failure
  is expressed as `{:error, %Prismatic.Simulation.Error{}}` carrying a stable
  `type` atom drawn from the kernel error taxonomy plus a human-readable
  `message` and a bounded `context` map for diagnostics.

  The `context` map must never contain secrets or unbounded state dumps.
  """

  @typedoc "Stable error category. See `t:type/0`."
  @type type ::
          :invalid_command
          | :unauthorized_command
          | :stale_sequence
          | :duplicate_command
          | :invalid_simulation
          | :invalid_transition
          | :decision_failed
          | :event_application_failed
          | :event_sequence_gap
          | :unsupported_event_version
          | :snapshot_corrupt
          | :state_hash_mismatch
          | :invalid_rng_state
          | :branch_creation_failed
          | :persistence_failure
          | :scenario_error

  @type t :: %__MODULE__{
          type: type(),
          message: String.t(),
          context: map()
        }

  @enforce_keys [:type, :message]
  defstruct [:type, :message, context: %{}]

  @doc """
  Build a structured error.

  ## Examples

      iex> err = Prismatic.Simulation.Error.new(:stale_sequence, "sequence mismatch", %{expected: 42, actual: 44})
      iex> err.type
      :stale_sequence
      iex> err.context.expected
      42
  """
  @spec new(type(), String.t(), map()) :: t()
  def new(type, message, context \\ %{})
      when is_atom(type) and is_binary(message) and is_map(context) do
    %__MODULE__{type: type, message: message, context: context}
  end

  @doc "Convenience for wrapping an error into an `{:error, t}` tuple."
  @spec wrap(type(), String.t(), map()) :: {:error, t()}
  def wrap(type, message, context \\ %{}) do
    {:error, new(type, message, context)}
  end
end
