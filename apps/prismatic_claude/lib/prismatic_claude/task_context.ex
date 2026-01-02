defmodule PrismaticClaude.TaskContext do
  @moduledoc """
  🧬 TaskContext - Mycelial Nutrition Unit

  Each external request is transformed into a TaskContext - a standardized
  unit of energy that the organism can absorb, process, and learn from.

  Every TaskContext carries:
  - Unique UUID (spore identity)
  - Content (the actual nutrition)
  - Origin (which protocol it came from)
  - Purpose (what type of processing it needs)
  - Metadata (environmental conditions)

  This is the fundamental unit that flows through the mycelial network,
  getting enriched and transformed at each stage.

  ## Energy Types

  - **Text Generation**: User wants creative or analytical text
  - **Code Processing**: Technical/programming requests
  - **Embeddings**: Vector representation requests
  - **Chat Completion**: Conversational interaction
  - **Analysis**: Deep reasoning and evaluation

  ## Lifecycle

  1. **Birth**: Created from external API request
  2. **Absorption**: Recorded in Blackboard memory
  3. **Distribution**: Routed to appropriate agents
  4. **Processing**: Transformed through agent reasoning
  5. **Evolution**: Used by Mendel for learning
  6. **Death**: Cleaned up after response (but traces remain in memory)
  """

  @type t :: %__MODULE__{
          uuid: String.t(),
          content: map(),
          origin: String.t(),
          purpose: String.t(),
          temperature: float(),
          metadata: map(),
          traces: list(),
          created_at: DateTime.t(),
          processed_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil
        }

  defstruct [
    :uuid,
    :content,
    :origin,
    :purpose,
    :temperature,
    :metadata,
    :traces,
    :created_at,
    :processed_at,
    :completed_at
  ]

  @doc """
  Creates a new TaskContext from external request data.
  This is the entry point where external API calls become mycelial nutrition.
  """
  @spec create(term(), term(), term(), term()) :: term()
  @doc """
  Executes create.

    iex> PrismaticClaude.TaskContext.create(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.TaskContext.create(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.TaskContext.create(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def create(content, origin, purpose, opts \\ %{}) do
    %__MODULE__{
      uuid: PrismaticClaude.UuidV4.uuid4(),
      content: content,
      origin: origin,
      purpose: purpose,
      temperature: Map.get(opts, :temperature, 0.7),
      metadata: Map.merge(
        %{
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          protocol: origin,
          task_type: purpose
        },
        Map.get(opts, :metadata, %{})
      ),
      traces: [],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      processed_at: nil,
      completed_at: nil
    }
  end

  @doc """
  Adds a trace to the TaskContext.
  Traces record the journey of energy through the organism.
  """
  @spec add_trace(term(), term(), term(), term()) :: term()
  @doc """
  Adds trace given stage and given agent id.

    iex> PrismaticClaude.TaskContext.add_trace(match_1, arg_1, "id_1", arg_1)
    result

    iex> PrismaticClaude.TaskContext.add_trace(match_2, arg_2, "id_2", arg_2)
    result

    iex> PrismaticClaude.TaskContext.add_trace(match_3, arg_3, "id_3", arg_3)
    result
  """
  def add_trace(%__MODULE__{} = context, stage, agent_id, data \\ %{}) do
    trace = %{
      stage: stage,
      agent_id: agent_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data: data
    }

    %{context | traces: [trace | context.traces]}
  end

  @doc """
  Marks the TaskContext as being processed.
  """
  @spec mark_processing(term()) :: term()
  @doc """
  Executes mark processing.

    iex> PrismaticClaude.TaskContext.mark_processing(match_1)
    result

    iex> PrismaticClaude.TaskContext.mark_processing(match_2)
    result

    iex> PrismaticClaude.TaskContext.mark_processing(match_3)
    result
  """
  def mark_processing(%__MODULE__{} = context) do
    %{context | processed_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Marks the TaskContext as completed.
  """
  @spec mark_completed(term()) :: term()
  @doc """
  Executes mark completed.

    iex> PrismaticClaude.TaskContext.mark_completed(match_1)
    result

    iex> PrismaticClaude.TaskContext.mark_completed(match_2)
    result

    iex> PrismaticClaude.TaskContext.mark_completed(match_3)
    result
  """
  def mark_completed(%__MODULE__{} = context) do
    %{context | completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Calculates the total processing time for this context.
  """
  @spec processing_time(t()) :: integer()
  def processing_time(%__MODULE__{created_at: created, completed_at: nil}) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), created, :millisecond)
  end

  def processing_time(%__MODULE__{created_at: created, completed_at: completed}) do
    DateTime.diff(completed, created, :millisecond)
  end

  @doc """
  Determines the entropy level of this context.
  Higher entropy indicates more complex processing needed.
  """
  @spec entropy(t()) :: float()
  def entropy(%__MODULE__{content: content, purpose: purpose}) do
    base_entropy = purpose_entropy(purpose)
    content_entropy = calculate_content_entropy(content)

    (base_entropy + content_entropy) / 2
  end

  defp purpose_entropy("chat"), do: 0.3
  defp purpose_entropy("generate"), do: 0.4
  defp purpose_entropy("embeddings"), do: 0.2
  defp purpose_entropy("analysis"), do: 0.8
  defp purpose_entropy("code"), do: 0.7
  defp purpose_entropy(_), do: 0.5

  defp calculate_content_entropy(content) when is_map(content) do
    # Simple entropy calculation based on content complexity
    text = extract_text_content(content)
    calculate_text_entropy(text)
  end

  defp extract_text_content(%{user: user, system: system}) do
    "#{system} #{user}"
  end

  defp extract_text_content(%{prompt: prompt, system: system}) do
    "#{system} #{prompt}"
  end

  defp extract_text_content(%{input: input}) do
    to_string(input)
  end

  defp extract_text_content(%{messages: messages}) when is_list(messages) do
    messages
    |> Enum.map(&Map.get(&1, "content", ""))
    |> Enum.join(" ")
  end

  defp extract_text_content(_), do: ""

  defp calculate_text_entropy(text) when is_binary(text) do
    # Simple entropy based on length and character diversity
    length = String.length(text)
    unique_chars = text |> String.graphemes() |> Enum.uniq() |> length()

    cond do
      length == 0 -> 0.0
      length < 50 -> 0.2
      length < 200 -> 0.4
      length < 1000 -> 0.6
      true -> 0.8
    end
    |> then(fn base ->
      # Adjust for character diversity
      diversity_factor = if length > 0, do: unique_chars / length, else: 0
      min(base + diversity_factor * 0.3, 1.0)
    end)
  end

  defp calculate_text_entropy(_), do: 0.3

  @doc """
  Determines which agents should handle this context based on its characteristics.
  """
  @spec suggest_agents(term()) :: term()
  @doc """
  Executes suggest agents.

    iex> PrismaticClaude.TaskContext.suggest_agents(match_1)
    result

    iex> PrismaticClaude.TaskContext.suggest_agents(match_2)
    result

    iex> PrismaticClaude.TaskContext.suggest_agents(match_3)
    result
  """
  def suggest_agents(%__MODULE__{} = context) do
    entropy_level = entropy(context)
    purpose = context.purpose
    content_type = analyze_content_type(context.content)

    base_agents = purpose_agents(purpose)
    complexity_agents = entropy_agents(entropy_level)
    content_agents = content_type_agents(content_type)

    (base_agents ++ complexity_agents ++ content_agents)
    |> Enum.uniq()
    |> Enum.take(5)  # Max 5 agents to avoid overcrowding
  end

  defp purpose_agents("chat"), do: ["conversational", "empathetic"]
  defp purpose_agents("generate"), do: ["creative", "narrative"]
  defp purpose_agents("embeddings"), do: ["analytical", "semantic"]
  defp purpose_agents("analysis"), do: ["strategic", "critic"]
  defp purpose_agents("code"), do: ["technical", "reviewer"]
  defp purpose_agents(_), do: ["generalist"]

  defp entropy_agents(entropy) when entropy > 0.7, do: ["strategic", "critic", "technical"]
  defp entropy_agents(entropy) when entropy > 0.4, do: ["analytical", "balanced"]
  defp entropy_agents(_), do: ["creative", "quick"]

  defp content_type_agents(:code), do: ["technical", "reviewer", "debugger"]
  defp content_type_agents(:creative), do: ["creative", "narrative", "artistic"]
  defp content_type_agents(:analytical), do: ["strategic", "analytical", "critic"]
  defp content_type_agents(:conversational), do: ["empathetic", "conversational"]
  defp content_type_agents(_), do: ["generalist"]

  defp analyze_content_type(content) do
    text = extract_text_content(content) |> String.downcase()

    cond do
      String.contains?(text, ["code", "function", "class", "def ", "import", "```"]) -> :code
      String.contains?(text, ["story", "creative", "write", "imagine", "describe"]) -> :creative
      String.contains?(text, ["analyze", "evaluate", "compare", "assess", "critique"]) -> :analytical
      String.contains?(text, ["hello", "hi", "how are", "thanks", "please"]) -> :conversational
      true -> :general
    end
  end

  @doc """
  Converts TaskContext to a format suitable for Blackboard storage.
  """
  @spec to_blackboard_entry(term()) :: term()
  @doc """
  Converts to blackboard entry.

    iex> PrismaticClaude.TaskContext.to_blackboard_entry(match_1)
    converted_value

    iex> PrismaticClaude.TaskContext.to_blackboard_entry(match_2)
    converted_value

    iex> PrismaticClaude.TaskContext.to_blackboard_entry(match_3)
    converted_value
  """
  def to_blackboard_entry(%__MODULE__{} = context) do
    %{
      uuid: context.uuid,
      type: "task_context",
      origin: context.origin,
      purpose: context.purpose,
      entropy: entropy(context),
      suggested_agents: suggest_agents(context),
      processing_time: processing_time(context),
      trace_count: length(context.traces),
      created_at: context.created_at,
      completed_at: context.completed_at,
      metadata: Map.merge(context.metadata, %{
        temperature: context.temperature,
        content_hash: :crypto.hash(:sha256, inspect(context.content)) |> Base.encode16()
      })
    }
  end

  @doc """
  Creates a minimal TaskContext for testing or simulation.
  """
  @spec minimal(term(), term()) :: term()
  @doc """
  Executes minimal.

    iex> PrismaticClaude.TaskContext.minimal(arg_1, arg_1, arg_1)
    result

    iex> PrismaticClaude.TaskContext.minimal(arg_2, arg_2, arg_2)
    result

    iex> PrismaticClaude.TaskContext.minimal(arg_3, arg_3, arg_3)
    result
  """
  def minimal(text, origin \\ "test", purpose \\ "generate") do
    create(
      %{user: text, system: "", messages: []},
      origin,
      purpose,
      %{temperature: 0.7}
    )
  end

  @doc """
  Converts external API parameters to TaskContext content based on protocol.
  """
  @spec from_api_params(term(), term(), term()) :: term()
  @doc """
  Creates from api params given params and for the string and for the string.

    iex> PrismaticClaude.TaskContext.from_api_params(%{}, "literal_1", "literal_1")
    created_value

    iex> PrismaticClaude.TaskContext.from_api_params(%{}, "literal_2", "literal_2")
    created_value

    iex> PrismaticClaude.TaskContext.from_api_params(%{}, "literal_3", "literal_3")
    created_value
  """
  def from_api_params(params, "openai", "chat") do
    messages = params["messages"] || []
    system_msg = Enum.find(messages, &(&1["role"] == "system"))
    user_msg = Enum.find(messages, &(&1["role"] == "user"))

    %{
      system: if(system_msg, do: system_msg["content"], else: ""),
      user: if(user_msg, do: user_msg["content"], else: ""),
      messages: messages,
      model: params["model"]
    }
  end

  @spec from_api_params(term(), term(), term()) :: term()
  def from_api_params(params, "ollama", "generate") do
    %{
      prompt: params["prompt"] || "",
      system: params["system"] || "",
      context: params["context"] || [],
      model: params["model"]
    }
  end

  @spec from_api_params(term(), term(), term()) :: term()
  def from_api_params(params, "ollama", "chat") do
    messages = params["messages"] || []
    system_msg = Enum.find(messages, &(&1["role"] == "system"))
    user_msg = Enum.find(messages, &(&1["role"] == "user"))

    %{
      system: if(system_msg, do: system_msg["content"], else: ""),
      user: if(user_msg, do: user_msg["content"], else: ""),
      messages: messages,
      model: params["model"]
    }
  end

  @spec from_api_params(term(), term(), term()) :: term()
  def from_api_params(params, _protocol, "embeddings") do
    %{
      input: params["input"] || params["prompt"] || "",
      model: params["model"] || "default"
    }
  end

  @spec from_api_params(term(), term(), term()) :: term()
  def from_api_params(params, _protocol, _purpose) do
    # Fallback - try to extract any meaningful content
    %{
      raw: params,
      text: params["text"] || params["prompt"] || params["input"] || "",
      model: params["model"]
    }
  end
end
