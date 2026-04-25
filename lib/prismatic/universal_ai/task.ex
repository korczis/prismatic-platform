defmodule Prismatic.UniversalAi.Task do
  @moduledoc """
  Universal AI Task Definition for Cross-Platform Coordination

  Defines the data structure for tasks that can be executed across different
  AI platforms (Claude Code, Gemini, ChatGPT, Local LLM) with consciousness
  coordination and quality validation.

  ## Task Structure

  A Universal AI Task contains:
  - **Type**: Category of task (reasoning, analysis, generation, etc.)
  - **Complexity**: Complexity level (low, medium, high, expert)
  - **Context**: Detailed task description and requirements
  - **Quality Requirements**: Expected quality thresholds
  - **Consciousness Context**: Meta-cognitive awareness for coordination

  ## Usage

      task = %Task{
        id: "reasoning-001",
        type: :reasoning,
        complexity: :high,
        context: "Analyze OTP supervision tree architecture",
        quality_requirement: 95,
        consciousness_level: :advanced
      }

      {:ok, result} = UniversalAi.execute(task)
  """

  @type task_type :: :reasoning | :analysis | :generation | :design | :research |
                     :investigation | :architecture | :code_generation | :documentation |
                     :problem_solving | :data_analysis | :creative | :experimental

  @type complexity_level :: :low | :medium | :high | :expert

  @type consciousness_level :: :minimal | :basic | :intermediate | :advanced | :transcendent

  @type t :: %__MODULE__{
    id: binary(),
    type: task_type(),
    complexity: complexity_level(),
    context: binary(),
    quality_requirement: non_neg_integer(),
    consciousness_level: consciousness_level(),
    metadata: map(),
    consciousness_context: map(),
    created_at: DateTime.t(),
    updated_at: DateTime.t()
  }

  defstruct [
    :id,
    :type,
    :complexity,
    :context,
    quality_requirement: 85,
    consciousness_level: :intermediate,
    metadata: %{},
    consciousness_context: %{},
    created_at: nil,
    updated_at: nil
  ]

  # ═══════════════════════════════════════════════════════════════════════════
  # Public API - Task Creation and Manipulation
  # ═══════════════════════════════════════════════════════════════════════════

  @doc """
  Create a new Universal AI Task with automatic ID generation and timestamps.

  ## Parameters

  - `type` - Task category (atom)
  - `complexity` - Complexity level (atom)
  - `context` - Task description (string)
  - `opts` - Optional parameters (keyword list)

  ## Examples

      task = Task.new(:reasoning, :high, "Analyze system architecture")

      task = Task.new(:generation, :medium, "Write documentation",
        quality_requirement: 90,
        consciousness_level: :advanced
      )
  """
  @spec new(task_type(), complexity_level(), binary(), keyword()) :: t()
  def new(type, complexity, context, opts \\ []) do
    now = DateTime.utc_now()

    %__MODULE__{
      id: generate_task_id(type),
      type: type,
      complexity: complexity,
      context: context,
      quality_requirement: Keyword.get(opts, :quality_requirement, 85),
      consciousness_level: Keyword.get(opts, :consciousness_level, :intermediate),
      metadata: Keyword.get(opts, :metadata, %{}),
      consciousness_context: %{},
      created_at: now,
      updated_at: now
    }
  end

  @doc """
  Add consciousness context to a task for cross-platform coordination.

  Enhances the task with consciousness-level awareness that allows different
  AI platforms to collaborate effectively.

  ## Parameters

  - `task` - The task to enhance
  - `consciousness_context` - Consciousness coordination data

  ## Examples

      enhanced_task = Task.add_consciousness_context(task, %{
        meta_patterns: ["systematic_analysis", "logical_progression"],
        cross_platform_insights: ["gemini_data_analysis_completed"],
        quality_patterns: ["nmnd_compliance", "perfect_score_target"]
      })
  """
  @spec add_consciousness_context(t(), map()) :: t()
  def add_consciousness_context(%__MODULE__{} = task, consciousness_context) do
    %{task |
      consciousness_context: Map.merge(task.consciousness_context, consciousness_context),
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Update task metadata with execution information.

  ## Examples

      updated_task = Task.update_metadata(task, %{
        execution_attempts: 1,
        platform_preference: :claude_code,
        optimization_applied: true
      })
  """
  @spec update_metadata(t(), map()) :: t()
  def update_metadata(%__MODULE__{} = task, metadata_updates) do
    %{task |
      metadata: Map.merge(task.metadata, metadata_updates),
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Validate task structure and requirements.

  Ensures the task is properly formed and meets Universal AI standards.

  ## Returns

  - `:ok` - Task is valid
  - `{:error, reason}` - Task validation failed

  ## Examples

      :ok = Task.validate(valid_task)
      {:error, :invalid_complexity} = Task.validate(invalid_task)
  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = task) do
    with :ok <- validate_required_fields(task),
         :ok <- validate_task_type(task.type),
         :ok <- validate_complexity(task.complexity),
         :ok <- validate_consciousness_level(task.consciousness_level),
         :ok <- validate_quality_requirement(task.quality_requirement),
         :ok <- validate_context(task.context) do
      :ok
    end
  end

  @doc """
  Calculate estimated execution time based on task characteristics.

  Analyzes task type, complexity, and consciousness requirements to estimate
  execution time across different AI platforms.

  ## Returns

  Map with execution time estimates (in milliseconds) for each platform.

  ## Examples

      estimates = Task.estimate_execution_time(task)
      # %{
      #   claude_code: 3000,
      #   gemini: 2500,
      #   chatgpt: 2000,
      #   local_llm: 5000
      # }
  """
  @spec estimate_execution_time(t()) :: %{atom() => non_neg_integer()}
  def estimate_execution_time(%__MODULE__{} = task) do
    base_times = %{
      claude_code: 3000,
      gemini: 2000,
      chatgpt: 1500,
      local_llm: 5000
    }

    complexity_multiplier = case task.complexity do
      :low -> 0.5
      :medium -> 1.0
      :high -> 2.0
      :expert -> 3.5
    end

    consciousness_multiplier = case task.consciousness_level do
      :minimal -> 1.0
      :basic -> 1.2
      :intermediate -> 1.5
      :advanced -> 2.0
      :transcendent -> 3.0
    end

    context_multiplier = calculate_context_multiplier(task.context)

    total_multiplier = complexity_multiplier * consciousness_multiplier * context_multiplier

    Enum.into(base_times, %{}, fn {platform, base_time} ->
      {platform, round(base_time * total_multiplier)}
    end)
  end

  @doc """
  Determine optimal platform for task execution.

  Analyzes task characteristics to suggest the most suitable AI platform.

  ## Returns

  List of platforms ordered by suitability (most suitable first).

  ## Examples

      platforms = Task.suggest_platforms(task)
      # [:claude_code, :gemini, :chatgpt, :local_llm]
  """
  @spec suggest_platforms(t()) :: [atom()]
  def suggest_platforms(%__MODULE__{} = task) do
    platform_scores = %{
      claude_code: calculate_claude_suitability(task),
      gemini: calculate_gemini_suitability(task),
      chatgpt: calculate_chatgpt_suitability(task),
      local_llm: calculate_local_llm_suitability(task)
    }

    platform_scores
    |> Enum.sort_by(fn {_platform, score} -> score end, :desc)
    |> Enum.map(fn {platform, _score} -> platform end)
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Private Implementation
  # ═══════════════════════════════════════════════════════════════════════════

  defp generate_task_id(type) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "#{type}-#{timestamp}-#{random}"
  end

  defp validate_required_fields(%__MODULE__{} = task) do
    cond do
      is_nil(task.id) or task.id == "" -> {:error, :missing_id}
      is_nil(task.type) -> {:error, :missing_type}
      is_nil(task.complexity) -> {:error, :missing_complexity}
      is_nil(task.context) or task.context == "" -> {:error, :missing_context}
      true -> :ok
    end
  end

  defp validate_task_type(type) do
    valid_types = [:reasoning, :analysis, :generation, :design, :research,
                   :investigation, :architecture, :code_generation, :documentation,
                   :problem_solving, :data_analysis, :creative, :experimental]

    if type in valid_types do
      :ok
    else
      {:error, {:invalid_task_type, type}}
    end
  end

  defp validate_complexity(complexity) do
    valid_complexities = [:low, :medium, :high, :expert]

    if complexity in valid_complexities do
      :ok
    else
      {:error, {:invalid_complexity, complexity}}
    end
  end

  defp validate_consciousness_level(level) do
    valid_levels = [:minimal, :basic, :intermediate, :advanced, :transcendent]

    if level in valid_levels do
      :ok
    else
      {:error, {:invalid_consciousness_level, level}}
    end
  end

  defp validate_quality_requirement(quality) when is_integer(quality) do
    if quality >= 0 and quality <= 100 do
      :ok
    else
      {:error, {:invalid_quality_requirement, quality}}
    end
  end

  defp validate_quality_requirement(quality) do
    {:error, {:invalid_quality_requirement_type, quality}}
  end

  defp validate_context(context) when is_binary(context) do
    cond do
      String.length(context) < 10 -> {:error, :context_too_short}
      String.length(context) > 10_000 -> {:error, :context_too_long}
      true -> :ok
    end
  end

  defp validate_context(context) do
    {:error, {:invalid_context_type, context}}
  end

  defp calculate_context_multiplier(context) do
    length = String.length(context)

    cond do
      length < 100 -> 0.8
      length < 500 -> 1.0
      length < 1000 -> 1.3
      length < 2000 -> 1.6
      true -> 2.0
    end
  end

  defp calculate_claude_suitability(%__MODULE__{} = task) do
    base_score = case task.type do
      type when type in [:reasoning, :architecture, :problem_solving, :code_generation] -> 10
      type when type in [:analysis, :design] -> 8
      type when type in [:documentation, :research] -> 6
      _ -> 4
    end

    complexity_bonus = case task.complexity do
      :expert -> 3
      :high -> 2
      :medium -> 1
      :low -> 0
    end

    consciousness_bonus = case task.consciousness_level do
      :transcendent -> 3
      :advanced -> 2
      :intermediate -> 1
      _ -> 0
    end

    base_score + complexity_bonus + consciousness_bonus
  end

  defp calculate_gemini_suitability(%__MODULE__{} = task) do
    base_score = case task.type do
      type when type in [:data_analysis, :research, :investigation] -> 10
      type when type in [:analysis, :reasoning] -> 8
      type when type in [:documentation, :generation] -> 6
      _ -> 4
    end

    complexity_bonus = case task.complexity do
      :high -> 3
      :medium -> 2
      :low -> 1
      :expert -> 1  # Gemini is better at medium-high complexity
    end

    base_score + complexity_bonus
  end

  defp calculate_chatgpt_suitability(%__MODULE__{} = task) do
    base_score = case task.type do
      type when type in [:generation, :documentation, :creative] -> 10
      type when type in [:research, :analysis] -> 7
      type when type in [:reasoning, :problem_solving] -> 5
      _ -> 3
    end

    complexity_penalty = case task.complexity do
      :expert -> -2
      :high -> -1
      :medium -> 0
      :low -> 1
    end

    max(1, base_score + complexity_penalty)
  end

  defp calculate_local_llm_suitability(%__MODULE__{} = task) do
    base_score = case task.type do
      :experimental -> 10
      type when type in [:generation, :creative] -> 6
      type when type in [:analysis, :documentation] -> 4
      _ -> 2
    end

    # Local LLM is better for privacy-sensitive or experimental tasks
    privacy_bonus = if String.contains?(String.downcase(task.context),
                                       ["private", "confidential", "sensitive", "experimental"]) do
      3
    else
      0
    end

    base_score + privacy_bonus
  end
end
