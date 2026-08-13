defmodule Prismatic.AIBridge.Conversation do
  @moduledoc """
  A mission-scoped conversation with one participant/provider.

  Holds an ordered list of `Prismatic.AIBridge.Turn` and the remote
  conversation identifier assigned by the provider (when the provider supports
  durable API-side conversation storage). Turns are appended with a
  monotonically increasing sequence.
  """

  alias Prismatic.AIBridge.{ID, Turn}

  @type status :: :open | :closed

  @type t :: %__MODULE__{
          id: ID.t(),
          mission_id: ID.t() | nil,
          participant_id: ID.t() | nil,
          provider: atom() | nil,
          remote_conversation_id: String.t() | nil,
          title: String.t(),
          purpose: String.t() | nil,
          status: status(),
          parent_conversation_id: ID.t() | nil,
          turns: [Turn.t()],
          metadata: map()
        }

  @enforce_keys [:id]
  defstruct id: nil,
            mission_id: nil,
            participant_id: nil,
            provider: nil,
            remote_conversation_id: nil,
            title: "",
            purpose: nil,
            status: :open,
            parent_conversation_id: nil,
            turns: [],
            metadata: %{}

  @doc """
  Build a conversation.

  ## Examples

      iex> c = Prismatic.AIBridge.Conversation.new(title: "analysis")
      iex> {c.title, c.status, c.turns}
      {"analysis", :open, []}
  """
  @spec new(keyword() | map()) :: t()
  def new(attrs \\ []) do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      participant_id: Map.get(attrs, :participant_id),
      provider: Map.get(attrs, :provider),
      remote_conversation_id: Map.get(attrs, :remote_conversation_id),
      title: Map.get(attrs, :title, ""),
      purpose: Map.get(attrs, :purpose),
      status: Map.get(attrs, :status, :open),
      parent_conversation_id: Map.get(attrs, :parent_conversation_id),
      turns: Map.get(attrs, :turns, []),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc """
  Append a turn, assigning the next sequence number and linking it to this
  conversation. Returns the updated conversation.

  ## Examples

      iex> c = Prismatic.AIBridge.Conversation.new()
      iex> c = Prismatic.AIBridge.Conversation.append(c, Prismatic.AIBridge.Turn.new(:user, content: "a"))
      iex> c = Prismatic.AIBridge.Conversation.append(c, Prismatic.AIBridge.Turn.new(:assistant, content: "b"))
      iex> Enum.map(c.turns, & &1.sequence)
      [0, 1]
  """
  @spec append(t(), Turn.t()) :: t()
  def append(%__MODULE__{turns: turns} = conversation, %Turn{} = turn) do
    sequenced = %{turn | sequence: length(turns), conversation_id: conversation.id}
    %{conversation | turns: turns ++ [sequenced]}
  end

  @doc "Total tokens across all turns."
  @spec total_tokens(t()) :: non_neg_integer()
  def total_tokens(%__MODULE__{turns: turns}) do
    Enum.reduce(turns, 0, fn turn, acc -> acc + Turn.total_tokens(turn) end)
  end
end
