defmodule Prismatic.AIBridge.GateResult do
  @moduledoc """
  The recorded outcome of running one quality/doctrine gate for a mission.

  Gate results feed both the stop-condition evaluation and the evidence package.
  A `required` gate that is not `:passed` blocks merge readiness.
  """

  alias Prismatic.AIBridge.ID

  @statuses ~w(passed failed skipped errored)a

  @type status :: :passed | :failed | :skipped | :errored

  @type t :: %__MODULE__{
          id: ID.t(),
          mission_id: ID.t() | nil,
          gate: String.t(),
          status: status(),
          command: String.t() | nil,
          exit_code: integer() | nil,
          duration_ms: non_neg_integer() | nil,
          artifact_id: ID.t() | nil,
          required: boolean(),
          blocking: boolean(),
          metadata: map()
        }

  @enforce_keys [:id, :gate, :status]
  defstruct id: nil,
            mission_id: nil,
            gate: nil,
            status: nil,
            command: nil,
            exit_code: nil,
            duration_ms: nil,
            artifact_id: nil,
            required: true,
            blocking: true,
            metadata: %{}

  @doc "All valid gate statuses."
  @spec statuses() :: [status()]
  def statuses, do: @statuses

  @doc """
  Build a gate result.

  ## Examples

      iex> g = Prismatic.AIBridge.GateResult.new("compile", :passed, exit_code: 0)
      iex> Prismatic.AIBridge.GateResult.passed?(g)
      true
  """
  @spec new(String.t(), status(), keyword() | map()) :: t()
  def new(gate, status, attrs \\ []) when status in @statuses do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      gate: gate,
      status: status,
      command: Map.get(attrs, :command),
      exit_code: Map.get(attrs, :exit_code),
      duration_ms: Map.get(attrs, :duration_ms),
      artifact_id: Map.get(attrs, :artifact_id),
      required: Map.get(attrs, :required, true),
      blocking: Map.get(attrs, :blocking, true),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc "Return `true` when the gate passed."
  @spec passed?(t()) :: boolean()
  def passed?(%__MODULE__{status: status}), do: status == :passed

  @doc "Return `true` when this gate blocks merge readiness (required and not passed)."
  @spec blocks_merge?(t()) :: boolean()
  def blocks_merge?(%__MODULE__{required: true, status: status}), do: status != :passed
  def blocks_merge?(%__MODULE__{}), do: false
end
