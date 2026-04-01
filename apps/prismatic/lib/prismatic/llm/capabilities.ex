defmodule Prismatic.LLM.Capabilities do
  @moduledoc """
  Capability descriptors for LLM providers and models.

  Each provider declares its capabilities via a `Prismatic.LLM.Capabilities.Set`
  struct. The router uses these to match task requirements against provider
  abilities, enabling automatic routing decisions.

  ## Capability Categories

  ### Functional Capabilities
    * `:chat_completion` - Basic chat/completion
    * `:structured_output` - JSON mode / structured responses
    * `:tool_use` - Function calling / tool use
    * `:streaming` - Server-sent event streaming
    * `:embeddings` - Vector embeddings
    * `:vision` - Image input processing
    * `:json_mode` - Guaranteed JSON output

  ### Quality Tiers
    * `:fast_draft` - Quick, lower-quality responses
    * `:high_reasoning` - Complex reasoning tasks
    * `:code_review` - Code analysis quality
    * `:long_context` - Large context window (>32K)

  ### Deployment
    * `:local` - Runs on local hardware
    * `:remote` - Cloud-hosted API

  ### Classification
    * `:cost_class` - `:free | :low | :medium | :premium`
    * `:latency_class` - `:instant | :low | :medium | :high | :variable`
    * `:trust_class` - `:full | :standard | :limited`
    * `:privacy_class` - `:local_only | :encrypted | :cloud`
  """

  @type capability ::
          :chat_completion
          | :structured_output
          | :tool_use
          | :streaming
          | :embeddings
          | :vision
          | :json_mode
          | :fast_draft
          | :high_reasoning
          | :code_review
          | :long_context
          | :local
          | :remote

  @type cost_class :: :free | :low | :medium | :premium
  @type latency_class :: :instant | :low | :medium | :high | :variable
  @type trust_class :: :full | :standard | :limited
  @type privacy_class :: :local_only | :encrypted | :cloud

  defmodule Set do
    @moduledoc """
    A set of capabilities for a specific provider/model combination.
    """

    @type t :: %__MODULE__{
            provider: atom(),
            model: String.t() | nil,
            capabilities: MapSet.t(Prismatic.LLM.Capabilities.capability()),
            cost_class: Prismatic.LLM.Capabilities.cost_class(),
            latency_class: Prismatic.LLM.Capabilities.latency_class(),
            trust_class: Prismatic.LLM.Capabilities.trust_class(),
            privacy_class: Prismatic.LLM.Capabilities.privacy_class(),
            max_context_tokens: pos_integer() | nil,
            max_output_tokens: pos_integer() | nil
          }

    defstruct [
      :provider,
      :model,
      :max_context_tokens,
      :max_output_tokens,
      capabilities: MapSet.new(),
      cost_class: :free,
      latency_class: :variable,
      trust_class: :standard,
      privacy_class: :cloud
    ]
  end

  @doc "Check if a capability set satisfies all required capabilities."
  @spec satisfies?(Set.t(), [capability()] | MapSet.t()) :: boolean()
  def satisfies?(%Set{capabilities: caps}, required) when is_list(required) do
    satisfies?(caps, MapSet.new(required))
  end

  def satisfies?(%Set{capabilities: caps}, %MapSet{} = required) do
    MapSet.subset?(required, caps)
  end

  @doc "Check if a capability set satisfies a privacy requirement."
  @spec satisfies_privacy?(Set.t(), privacy_class()) :: boolean()
  def satisfies_privacy?(%Set{privacy_class: :local_only}, _), do: true
  def satisfies_privacy?(%Set{privacy_class: :encrypted}, req) when req != :local_only, do: true
  def satisfies_privacy?(%Set{privacy_class: :cloud}, :cloud), do: true
  def satisfies_privacy?(_, _), do: false

  @doc "Build a capability set for a known provider."
  @spec for_provider(atom()) :: Set.t()
  def for_provider(:ollama) do
    %Set{
      provider: :ollama,
      capabilities:
        MapSet.new([
          :chat_completion,
          :streaming,
          :embeddings,
          :fast_draft,
          :local,
          :json_mode
        ]),
      cost_class: :free,
      latency_class: :variable,
      trust_class: :full,
      privacy_class: :local_only,
      max_context_tokens: 128_000,
      max_output_tokens: 8_192
    }
  end

  def for_provider(:llm_cpp) do
    %Set{
      provider: :llm_cpp,
      capabilities:
        MapSet.new([
          :chat_completion,
          :streaming,
          :fast_draft,
          :local
        ]),
      cost_class: :free,
      latency_class: :variable,
      trust_class: :full,
      privacy_class: :local_only,
      max_context_tokens: 32_768,
      max_output_tokens: 4_096
    }
  end

  def for_provider(:lm_studio) do
    %Set{
      provider: :lm_studio,
      capabilities:
        MapSet.new([
          :chat_completion,
          :streaming,
          :local,
          :json_mode
        ]),
      cost_class: :free,
      latency_class: :variable,
      trust_class: :full,
      privacy_class: :local_only,
      max_context_tokens: 32_768,
      max_output_tokens: 4_096
    }
  end

  def for_provider(:anthropic) do
    %Set{
      provider: :anthropic,
      capabilities:
        MapSet.new([
          :chat_completion,
          :structured_output,
          :tool_use,
          :streaming,
          :vision,
          :json_mode,
          :high_reasoning,
          :code_review,
          :long_context,
          :remote
        ]),
      cost_class: :premium,
      latency_class: :low,
      trust_class: :standard,
      privacy_class: :cloud,
      max_context_tokens: 200_000,
      max_output_tokens: 8_192
    }
  end

  def for_provider(:openai) do
    %Set{
      provider: :openai,
      capabilities:
        MapSet.new([
          :chat_completion,
          :structured_output,
          :tool_use,
          :streaming,
          :embeddings,
          :vision,
          :json_mode,
          :high_reasoning,
          :code_review,
          :long_context,
          :remote
        ]),
      cost_class: :premium,
      latency_class: :low,
      trust_class: :standard,
      privacy_class: :cloud,
      max_context_tokens: 128_000,
      max_output_tokens: 16_384
    }
  end

  def for_provider(_), do: %Set{capabilities: MapSet.new([:chat_completion])}

  @doc "List all known local providers."
  @spec local_providers() :: [atom()]
  def local_providers, do: [:ollama, :llm_cpp, :lm_studio]

  @doc "List all known remote providers."
  @spec remote_providers() :: [atom()]
  def remote_providers, do: [:anthropic, :openai]
end
