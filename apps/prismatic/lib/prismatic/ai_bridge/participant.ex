defmodule Prismatic.AIBridge.Participant do
  @moduledoc """
  A collaboration participant: a provider adapter, human, or system role.

  Participants declare capabilities and a trust level. The orchestrator must not
  dispatch an intent to a participant that lacks the matching capability
  (`capable?/2`).
  """

  alias Prismatic.AIBridge.ID

  @types ~w(claude_code openai_responses local_llm human system verifier chatgpt_project_mirror)a

  @type type ::
          :claude_code
          | :openai_responses
          | :local_llm
          | :human
          | :system
          | :verifier
          | :chatgpt_project_mirror

  @type capability ::
          :analyze
          | :implement
          | :review
          | :challenge
          | :verify
          | :summarize
          | :upload_artifact
          | :consume_artifact
          | :execute_tools
          | :modify_repository
          | :approve_merge

  @type t :: %__MODULE__{
          id: ID.t(),
          type: type(),
          provider: atom() | nil,
          model: String.t() | nil,
          capabilities: [capability()],
          trust_level: 0..5,
          metadata: map()
        }

  @enforce_keys [:id, :type]
  defstruct id: nil,
            type: nil,
            provider: nil,
            model: nil,
            capabilities: [],
            trust_level: 1,
            metadata: %{}

  @doc "All valid participant types."
  @spec types() :: [type()]
  def types, do: @types

  @capabilities ~w(analyze implement review challenge verify summarize upload_artifact
                   consume_artifact execute_tools modify_repository approve_merge)a

  @doc """
  All capabilities a participant may declare — the canonical bus-side
  vocabulary (mirrors `t:capability/0`).

      iex> :implement in Prismatic.AIBridge.Participant.capabilities()
      true
      iex> length(Prismatic.AIBridge.Participant.capabilities())
      11
  """
  @spec capabilities() :: [capability()]
  def capabilities, do: @capabilities

  @doc """
  Build a participant.

  ## Examples

      iex> p = Prismatic.AIBridge.Participant.new(:openai_responses, capabilities: [:analyze])
      iex> Prismatic.AIBridge.Participant.capable?(p, :analyze)
      true
      iex> Prismatic.AIBridge.Participant.capable?(p, :approve_merge)
      false
  """
  @spec new(type(), keyword() | map()) :: t()
  def new(type, attrs \\ []) when type in @types do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      type: type,
      provider: Map.get(attrs, :provider),
      model: Map.get(attrs, :model),
      capabilities: Map.get(attrs, :capabilities, []),
      trust_level: Map.get(attrs, :trust_level, 1),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc "Return `true` when the participant declares `capability`."
  @spec capable?(t(), capability()) :: boolean()
  def capable?(%__MODULE__{capabilities: caps}, capability), do: capability in caps
end
