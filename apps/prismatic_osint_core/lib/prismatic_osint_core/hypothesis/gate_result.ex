defmodule PrismaticOsintCore.Hypothesis.GateResult do
  @moduledoc """
  Trinity Gate result struct.

  ## Philosophy

  The Trinity Gate NEVER APPROVES. It only issues:
  - `:hold` - Hypothesis held for further investigation
  - `:drop` - Hypothesis should be dropped (falsified = SUCCESS)
  - `:escalate` - Requires human review

  ## Layers

  - `:kuzu` - Structural constraints (graph-based)
  - `:prolog` - Logical constraints (rule-based)
  - `:lean` - Formal necessity constraints (proof-based)

  ## DSL Format

  ```
  G{for=H-001,layer=prolog}: hold(reason="inconsistent ownership rules")
  ```
  """

  alias PrismaticOsintCore.Hypothesis.Types

  @enforce_keys [:id, :hypothesis_id, :layer, :decision]
  defstruct [
    :id,
    :hypothesis_id,
    :layer,
    :decision,
    :reason,
    :created_at,
    confidence: 0.0,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          hypothesis_id: Types.hypothesis_id(),
          layer: Types.gate_layer(),
          decision: Types.gate_decision(),
          reason: String.t() | nil,
          created_at: DateTime.t() | nil,
          confidence: float(),
          metadata: map()
        }

  @doc """
  Create a new gate result.

  ## Parameters

  - `hypothesis_id` - The hypothesis being evaluated
  - `layer` - Which Trinity layer issued this result
  - `decision` - The gate decision (:hold, :drop, :escalate)

  ## Options

  - `:reason` - Explanation for the decision
  - `:confidence` - How confident is the gate (0.0-1.0)
  - `:metadata` - Additional context
  """
  @spec new(Types.hypothesis_id(), Types.gate_layer(), Types.gate_decision(), keyword()) :: t()
  def new(hypothesis_id, layer, decision, opts \\ [])
      when layer in [:kuzu, :prolog, :lean] and decision in [:hold, :drop, :escalate] do
    %__MODULE__{
      id: generate_id(hypothesis_id, layer),
      hypothesis_id: hypothesis_id,
      layer: layer,
      decision: decision,
      reason: Keyword.get(opts, :reason),
      created_at: DateTime.utc_now(),
      confidence: Keyword.get(opts, :confidence, 0.0),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Create a HOLD result.
  """
  @spec hold(Types.hypothesis_id(), Types.gate_layer(), String.t(), keyword()) :: t()
  def hold(hypothesis_id, layer, reason, opts \\ []) do
    new(hypothesis_id, layer, :hold, Keyword.put(opts, :reason, reason))
  end

  @doc """
  Create a DROP result.
  """
  @spec drop(Types.hypothesis_id(), Types.gate_layer(), String.t(), keyword()) :: t()
  def drop(hypothesis_id, layer, reason, opts \\ []) do
    new(hypothesis_id, layer, :drop, Keyword.put(opts, :reason, reason))
  end

  @doc """
  Create an ESCALATE result.
  """
  @spec escalate(Types.hypothesis_id(), Types.gate_layer(), String.t(), keyword()) :: t()
  def escalate(hypothesis_id, layer, reason, opts \\ []) do
    new(hypothesis_id, layer, :escalate, Keyword.put(opts, :reason, reason))
  end

  @doc """
  Encode gate result to DSL format.
  """
  @spec to_dsl(t()) :: String.t()
  def to_dsl(%__MODULE__{} = g) do
    reason_part = if g.reason, do: "(reason=\"#{g.reason}\")", else: ""
    "G{for=#{g.hypothesis_id},layer=#{g.layer}}: #{g.decision}#{reason_part}"
  end

  # Private

  defp generate_id(hypothesis_id, layer) do
    hash =
      :crypto.hash(:sha256, "#{hypothesis_id}:#{layer}:#{System.system_time(:nanosecond)}")
      |> Base.encode16(case: :lower)
      |> String.slice(0, 12)

    "G-#{hash}"
  end
end
