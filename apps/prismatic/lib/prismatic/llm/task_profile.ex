defmodule Prismatic.LLM.TaskProfile do
  @moduledoc """
  Task profile descriptors for LLM routing decisions.

  Each task profile declares the minimum capabilities required and
  a preferred routing strategy. The router uses these profiles to
  match tasks against providers, enabling local-first routing for
  simple tasks and premium-provider routing for complex ones.

  ## Built-in Profiles

    * `:draft` - Quick first drafts, summaries (local-first)
    * `:review` - Code review, quality checks (needs high reasoning)
    * `:summarize` - Text summarization (local-first)
    * `:classify` - Classification tasks (local-first)
    * `:extract` - Entity/data extraction (local-first)
    * `:reason` - Complex reasoning (premium provider)
    * `:tool_orchestrate` - Function/tool calling (needs tool_use)
    * `:refactor` - Code refactoring (needs code_review)
    * `:test_generate` - Test generation (needs code_review)
    * `:embed` - Vector embedding (needs embeddings)
    * `:chat` - General chat (any provider)

  ## Examples

      iex> Prismatic.LLM.TaskProfile.get(:draft)
      %Prismatic.LLM.TaskProfile{
        id: :draft,
        required_capabilities: [:chat_completion],
        prefer_local: true,
        ...
      }
  """

  alias Prismatic.LLM.Capabilities

  @type profile_id ::
          :draft
          | :review
          | :summarize
          | :classify
          | :extract
          | :reason
          | :tool_orchestrate
          | :refactor
          | :test_generate
          | :embed
          | :chat

  @type t :: %__MODULE__{
          id: profile_id(),
          name: String.t(),
          required_capabilities: [Capabilities.capability()],
          preferred_cost_class: Capabilities.cost_class() | nil,
          prefer_local: boolean(),
          require_privacy: boolean(),
          min_context_tokens: pos_integer() | nil,
          description: String.t() | nil
        }

  defstruct [
    :id,
    :name,
    :preferred_cost_class,
    :min_context_tokens,
    :description,
    required_capabilities: [:chat_completion],
    prefer_local: false,
    require_privacy: false
  ]

  defp profiles do
    %{
      draft: %__MODULE__{
        id: :draft,
        name: "Quick Draft",
        required_capabilities: [:chat_completion],
        prefer_local: true,
        preferred_cost_class: :free,
        description: "Fast first drafts where speed matters more than depth"
      },
      review: %__MODULE__{
        id: :review,
        name: "Code Review",
        required_capabilities: [:chat_completion, :high_reasoning, :code_review],
        prefer_local: false,
        description: "Deep code analysis requiring strong reasoning"
      },
      summarize: %__MODULE__{
        id: :summarize,
        name: "Summarization",
        required_capabilities: [:chat_completion],
        prefer_local: true,
        preferred_cost_class: :free,
        description: "Text summarization and condensation"
      },
      classify: %__MODULE__{
        id: :classify,
        name: "Classification",
        required_capabilities: [:chat_completion],
        prefer_local: true,
        preferred_cost_class: :free,
        description: "Text classification and categorization"
      },
      extract: %__MODULE__{
        id: :extract,
        name: "Extraction",
        required_capabilities: [:chat_completion, :json_mode],
        prefer_local: true,
        description: "Structured data extraction from text"
      },
      reason: %__MODULE__{
        id: :reason,
        name: "Complex Reasoning",
        required_capabilities: [:chat_completion, :high_reasoning],
        prefer_local: false,
        description: "Multi-step reasoning and analysis"
      },
      tool_orchestrate: %__MODULE__{
        id: :tool_orchestrate,
        name: "Tool Orchestration",
        required_capabilities: [:chat_completion, :tool_use],
        prefer_local: false,
        description: "Function calling and tool coordination"
      },
      refactor: %__MODULE__{
        id: :refactor,
        name: "Code Refactoring",
        required_capabilities: [:chat_completion, :code_review],
        prefer_local: false,
        description: "Code restructuring and improvement"
      },
      test_generate: %__MODULE__{
        id: :test_generate,
        name: "Test Generation",
        required_capabilities: [:chat_completion, :code_review],
        prefer_local: false,
        description: "Automated test case generation"
      },
      embed: %__MODULE__{
        id: :embed,
        name: "Embedding",
        required_capabilities: [:embeddings],
        prefer_local: true,
        preferred_cost_class: :free,
        description: "Vector embedding generation"
      },
      chat: %__MODULE__{
        id: :chat,
        name: "General Chat",
        required_capabilities: [:chat_completion],
        prefer_local: false,
        description: "General-purpose conversation"
      }
    }
  end

  @doc "Get a built-in task profile by ID."
  @spec get(profile_id()) :: t() | nil
  def get(id) when is_atom(id), do: Map.get(profiles(), id)

  @doc "Get a task profile, returning the `:chat` default if not found."
  @spec get!(profile_id()) :: t()
  def get!(id) do
    case get(id) do
      nil -> Map.fetch!(profiles(), :chat)
      profile -> profile
    end
  end

  @doc "List all built-in profile IDs."
  @spec list() :: [profile_id()]
  def list, do: Map.keys(profiles())

  @doc "List profiles that prefer local execution."
  @spec local_preferred() :: [t()]
  def local_preferred do
    profiles()
    |> Map.values()
    |> Enum.filter(& &1.prefer_local)
  end

  @doc "List profiles that require remote/premium providers."
  @spec remote_required() :: [t()]
  def remote_required do
    profiles()
    |> Map.values()
    |> Enum.reject(& &1.prefer_local)
  end
end
