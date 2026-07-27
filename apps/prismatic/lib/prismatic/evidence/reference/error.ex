defmodule Prismatic.Evidence.Reference.Error do
  @moduledoc """
  Structured error taxonomy for the reference graph. Every resolver/edge
  operation that can fail returns `{:error, %Error{}}` — never a bare atom
  or string — so callers (CLI, LiveView, telemetry) get a stable code plus
  enough context to explain the failure to a human.
  """

  @type code ::
          :node_not_found
          | :ambiguous_identifier
          | :duplicate_canonical_id
          | :invalid_edge_type
          | :forbidden_cycle
          | :traversal_limit_reached
          | :self_loop

  @type t :: %__MODULE__{
          code: code(),
          message: String.t(),
          source: term(),
          target: term(),
          edge_type: atom() | nil
        }

  @enforce_keys [:code, :message]
  defstruct [:code, :message, :source, :target, :edge_type]

  @spec new(code(), String.t(), keyword()) :: t()
  def new(code, message, opts \\ []) do
    %__MODULE__{
      code: code,
      message: message,
      source: Keyword.get(opts, :source),
      target: Keyword.get(opts, :target),
      edge_type: Keyword.get(opts, :edge_type)
    }
  end
end
