defmodule Prismatic.LLM.Contracts do
  @moduledoc """
  Domain contracts and data structures for the LLM Hub.

  All structs use @enforce_keys and Jason.Encoder for type safety and serialization.
  """

  # Society: organizational unit for agents
  @derive Jason.Encoder
  defstruct [
    :id,
    :name,
    :description,
    :tags,
    :created_by,
    :inserted_at
  ]

  @enforce_keys [:id, :name, :created_by]
  defmodule Society do
    @derive Jason.Encoder
    @enforce_keys [:id, :name, :created_by]
    defstruct [
      :id,
      :name,
      :description,
      tags: [],
      :created_by,
      :inserted_at
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      name: String.t(),
      description: String.t() | nil,
      tags: [String.t()],
      created_by: String.t(),
      inserted_at: NaiveDateTime.t() | nil
    }
  end

  # Agent: LLM instance with configuration
  defmodule Agent do
    @derive Jason.Encoder
    @enforce_keys [:id, :society_id, :name, :provider, :model]
    defstruct [
      :id,
      :society_id,
      :name,
      :role,
      :provider,
      :model,
      :system_prompt_id,
      params: %{},
      memory_policy: %{},
      tags: [],
      active?: true
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      society_id: String.t(),
      name: String.t(),
      role: String.t() | nil,
      provider: String.t(),
      model: String.t(),
      system_prompt_id: String.t() | nil,
      params: map(),
      memory_policy: map(),
      tags: [String.t()],
      active?: boolean()
    }
  end

  # Conversation: chat session between user and agent(s)
  defmodule Conversation do
    @derive Jason.Encoder
    @enforce_keys [:id, :title, :created_by]
    defstruct [
      :id,
      :agent_id,
      :society_id,
      :title,
      status: :draft,
      tags: [],
      :created_by,
      :inserted_at
    ]

    @type status :: :draft | :active | :archived
    @type t :: %__MODULE__{
      id: String.t(),
      agent_id: String.t() | nil,
      society_id: String.t() | nil,
      title: String.t(),
      status: status(),
      tags: [String.t()],
      created_by: String.t(),
      inserted_at: NaiveDateTime.t() | nil
    }
  end

  # Thread: sub-conversation within a conversation
  defmodule Thread do
    @derive Jason.Encoder
    @enforce_keys [:id, :conversation_id, :topic]
    defstruct [
      :id,
      :conversation_id,
      :topic,
      :summary,
      status: :active,
      order_idx: 0
    ]

    @type status :: :active | :completed | :archived
    @type t :: %__MODULE__{
      id: String.t(),
      conversation_id: String.t(),
      topic: String.t(),
      summary: String.t() | nil,
      status: status(),
      order_idx: integer()
    }
  end

  # Turn: individual message in a thread
  defmodule Turn do
    @derive Jason.Encoder
    @enforce_keys [:id, :thread_id, :role, :content]
    defstruct [
      :id,
      :thread_id,
      :role,
      :content,
      tool_calls: [],
      usage: %{},
      latency_ms: 0,
      :provider,
      :model,
      :error,
      :error_kind,
      :started_at,
      :finished_at
    ]

    @type role :: :system | :user | :assistant | :tool
    @type error_kind :: :provider_unavailable | :timeout | :rate_limited |
                        :invalid_request | :tool_error | :internal
    @type t :: %__MODULE__{
      id: String.t(),
      thread_id: String.t(),
      role: role(),
      content: String.t(),
      tool_calls: [map()],
      usage: map(),
      latency_ms: non_neg_integer(),
      provider: String.t() | nil,
      model: String.t() | nil,
      error: String.t() | nil,
      error_kind: error_kind() | nil,
      started_at: NaiveDateTime.t() | nil,
      finished_at: NaiveDateTime.t() | nil
    }
  end

  # Prompt: reusable prompt template
  defmodule Prompt do
    @derive Jason.Encoder
    @enforce_keys [:id, :slug]
    defstruct [
      :id,
      :slug,
      :latest_version_id,
      tags: [],
      adr_refs: []
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      slug: String.t(),
      latest_version_id: String.t() | nil,
      tags: [String.t()],
      adr_refs: [String.t()]
    }
  end

  # PromptVersion: versioned prompt content with front-matter
  defmodule PromptVersion do
    @derive Jason.Encoder
    @enforce_keys [:id, :prompt_id, :semver, :body, :author]
    defstruct [
      :id,
      :prompt_id,
      :semver,
      fm: %{},
      :body,
      :author,
      :created_at
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      prompt_id: String.t(),
      semver: String.t(),
      fm: map(),
      body: String.t(),
      author: String.t(),
      created_at: NaiveDateTime.t() | nil
    }
  end

  # MemoryItem: stored facts and context
  defmodule MemoryItem do
    @derive Jason.Encoder
    @enforce_keys [:id, :scope, :scope_id, :kind, :content]
    defstruct [
      :id,
      :scope,
      :scope_id,
      :kind,
      :content,
      score: 0.0,
      :ttl,
      :inserted_at
    ]

    @type scope :: :agent | :conversation | :thread | :global
    @type kind :: :short | :long | :episodic | :vector
    @type t :: %__MODULE__{
      id: String.t(),
      scope: scope(),
      scope_id: String.t(),
      kind: kind(),
      content: String.t(),
      score: float(),
      ttl: NaiveDateTime.t() | nil,
      inserted_at: NaiveDateTime.t() | nil
    }
  end

  # Run: execution record for tracking and debugging
  defmodule Run do
    @derive Jason.Encoder
    @enforce_keys [:id, :agent_id, :provider, :model]
    defstruct [
      :id,
      :agent_id,
      :provider,
      :model,
      req_meta: %{},
      res_meta: %{},
      :trace_id,
      success?: false,
      :error_kind,
      :started_at,
      :finished_at
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      agent_id: String.t(),
      provider: String.t(),
      model: String.t(),
      req_meta: map(),
      res_meta: map(),
      trace_id: String.t() | nil,
      success?: boolean(),
      error_kind: Turn.error_kind() | nil,
      started_at: NaiveDateTime.t() | nil,
      finished_at: NaiveDateTime.t() | nil
    }
  end

  # Cost: usage and pricing tracking
  defmodule Cost do
    @derive Jason.Encoder
    @enforce_keys [:id, :turn_id, :provider, :model]
    defstruct [
      :id,
      :turn_id,
      :provider,
      :model,
      input_tokens: 0,
      output_tokens: 0,
      price: 0.0,
      currency: "USD",
      :at
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      turn_id: String.t(),
      provider: String.t(),
      model: String.t(),
      input_tokens: non_neg_integer(),
      output_tokens: non_neg_integer(),
      price: float(),
      currency: String.t(),
      at: NaiveDateTime.t() | nil
    }
  end

  # TelemetryEvent: performance and behavior tracking
  defmodule TelemetryEvent do
    @derive Jason.Encoder
    @enforce_keys [:id, :name, :dims, :ms]
    defstruct [
      :id,
      :turn_id,
      :name,
      dims: %{},
      :ms,
      :at
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      turn_id: String.t() | nil,
      name: String.t(),
      dims: map(),
      ms: non_neg_integer(),
      at: NaiveDateTime.t() | nil
    }
  end

  # Message format for provider communication
  defmodule Message do
    @derive Jason.Encoder
    @enforce_keys [:role, :content]
    defstruct [
      :role,
      :content,
      tool_calls: [],
      name: nil
    ]

    @type role :: :system | :user | :assistant | :tool
    @type t :: %__MODULE__{
      role: role(),
      content: String.t(),
      tool_calls: [map()],
      name: String.t() | nil
    }
  end

  # Stream chunk for real-time updates
  defmodule StreamChunk do
    @derive Jason.Encoder
    @enforce_keys [:turn_id, :content]
    defstruct [
      :turn_id,
      :content,
      done?: false,
      usage: nil,
      error: nil
    ]

    @type t :: %__MODULE__{
      turn_id: String.t(),
      content: String.t(),
      done?: boolean(),
      usage: map() | nil,
      error: String.t() | nil
    }
  end

  # Provider response format
  defmodule ProviderResponse do
    @derive Jason.Encoder
    @enforce_keys [:content]
    defstruct [
      :content,
      stream?: false,
      chunks: nil,
      usage: %{},
      :model,
      tool_calls: []
    ]

    @type t :: %__MODULE__{
      content: String.t(),
      stream?: boolean(),
      chunks: Enumerable.t() | nil,
      usage: map(),
      model: String.t() | nil,
      tool_calls: [map()]
    }
  end

  # Blackboard fact structure
  defmodule Fact do
    @derive Jason.Encoder
    @enforce_keys [:subject, :predicate, :object]
    defstruct [
      :subject,
      :predicate,
      :object,
      confidence: 1.0,
      source_turn_id: nil,
      inserted_at: nil
    ]

    @type t :: %__MODULE__{
      subject: String.t(),
      predicate: String.t(),
      object: String.t(),
      confidence: float(),
      source_turn_id: String.t() | nil,
      inserted_at: NaiveDateTime.t() | nil
    }
  end

  # Search result from Meilisearch
  defmodule SearchResult do
    @derive Jason.Encoder
    @enforce_keys [:id, :content, :score]
    defstruct [
      :id,
      :content,
      :score,
      highlights: [],
      facets: %{},
      metadata: %{}
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      content: String.t(),
      score: float(),
      highlights: [String.t()],
      facets: map(),
      metadata: map()
    }
  end

  # Graph node for Kuzu visualization
  defmodule GraphNode do
    @derive Jason.Encoder
    @enforce_keys [:id, :type, :label]
    defstruct [
      :id,
      :type,
      :label,
      properties: %{},
      x: nil,
      y: nil
    ]

    @type node_type :: :User | :Society | :Agent | :Conversation | :Thread |
                       :Turn | :Prompt | :PromptVersion | :Document | :MemoryItem
    @type t :: %__MODULE__{
      id: String.t(),
      type: node_type(),
      label: String.t(),
      properties: map(),
      x: float() | nil,
      y: float() | nil
    }
  end

  # Graph edge for Kuzu relationships
  defmodule GraphEdge do
    @derive Jason.Encoder
    @enforce_keys [:source, :target, :type]
    defstruct [
      :source,
      :target,
      :type,
      properties: %{},
      weight: 1.0
    ]

    @type edge_type :: :OWNS | :HAS_AGENT | :HAS_CONVERSATION | :HAS_THREAD |
                       :HAS_TURN | :USES_PROMPT | :REFERS_TO | :EMITS
    @type t :: %__MODULE__{
      source: String.t(),
      target: String.t(),
      type: edge_type(),
      properties: map(),
      weight: float()
    }
  end
end