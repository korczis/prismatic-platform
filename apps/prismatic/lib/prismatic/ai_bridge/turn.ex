defmodule Prismatic.AIBridge.Turn do
  @moduledoc """
  A single turn within a conversation.

  Captures role, content, provider message linkage, and usage accounting
  (tokens/cost/latency) — including `provider_message_id`, which the discovery
  audit found absent from every existing conversation model in the platform.
  """

  alias Prismatic.AIBridge.ID

  @roles ~w(system user assistant tool)a

  @type role :: :system | :user | :assistant | :tool

  @type t :: %__MODULE__{
          id: ID.t(),
          conversation_id: ID.t() | nil,
          sequence: non_neg_integer(),
          role: role(),
          content: String.t(),
          structured_content: map() | nil,
          tool_calls: [map()],
          tool_results: [map()],
          provider_message_id: String.t() | nil,
          input_tokens: non_neg_integer(),
          output_tokens: non_neg_integer(),
          cost: float(),
          latency_ms: non_neg_integer() | nil,
          confidence: float() | nil,
          metadata: map()
        }

  @enforce_keys [:id, :role]
  defstruct id: nil,
            conversation_id: nil,
            sequence: 0,
            role: nil,
            content: "",
            structured_content: nil,
            tool_calls: [],
            tool_results: [],
            provider_message_id: nil,
            input_tokens: 0,
            output_tokens: 0,
            cost: 0.0,
            latency_ms: nil,
            confidence: nil,
            metadata: %{}

  @doc "All valid turn roles."
  @spec roles() :: [role()]
  def roles, do: @roles

  @doc """
  Build a turn.

  ## Examples

      iex> t = Prismatic.AIBridge.Turn.new(:user, content: "hi")
      iex> {t.role, t.content}
      {:user, "hi"}
  """
  @spec new(role(), keyword() | map()) :: t()
  def new(role, attrs \\ []) when role in @roles do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      conversation_id: Map.get(attrs, :conversation_id),
      sequence: Map.get(attrs, :sequence, 0),
      role: role,
      content: Map.get(attrs, :content, ""),
      structured_content: Map.get(attrs, :structured_content),
      tool_calls: Map.get(attrs, :tool_calls, []),
      tool_results: Map.get(attrs, :tool_results, []),
      provider_message_id: Map.get(attrs, :provider_message_id),
      input_tokens: Map.get(attrs, :input_tokens, 0),
      output_tokens: Map.get(attrs, :output_tokens, 0),
      cost: Map.get(attrs, :cost, 0.0),
      latency_ms: Map.get(attrs, :latency_ms),
      confidence: Map.get(attrs, :confidence),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc "Total tokens (input + output) for this turn."
  @spec total_tokens(t()) :: non_neg_integer()
  def total_tokens(%__MODULE__{input_tokens: i, output_tokens: o}), do: i + o
end
