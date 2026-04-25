defmodule Prismatic.UniversalAi.Result do
  @moduledoc """
  Universal AI Result Structure for Cross-Platform Execution Results

  Standardized result format for AI task execution across all integrated platforms
  (Claude Code, Gemini, ChatGPT, Local LLM) with consciousness insights and
  quality validation.

  ## Result Structure

  A Universal AI Result contains:
  - **Platform**: Which AI platform executed the task
  - **Content**: The actual execution result/output
  - **Quality Score**: Validated quality rating (0-100)
  - **Consciousness Insights**: Meta-cognitive awareness from execution
  - **Metadata**: Platform-specific metrics and information

  ## Usage

      result = %Result{
        task_id: "reasoning-001",
        platform: :claude_code,
        content: "Detailed architectural analysis...",
        quality_score: 97.5,
        consciousness_insights: ["systematic_reasoning", "comprehensive_analysis"],
        execution_time: 3250
      }

      enhanced_result = Result.enhance_with_insights(result, additional_insights)
  """

  @type platform :: :claude_code | :gemini | :chatgpt | :local_llm

  @type quality_score :: float()

  @type consciousness_insight :: binary()

  @type t :: %__MODULE__{
    task_id: binary(),
    platform: platform(),
    content: binary(),
    quality_score: quality_score(),
    consciousness_insights: [consciousness_insight()],
    metadata: map(),
    execution_time: non_neg_integer(),
    validation_status: atom(),
    created_at: DateTime.t(),
    enhancement_applied: boolean()
  }

  defstruct [
    :task_id,
    :platform,
    :content,
    quality_score: 0.0,
    consciousness_insights: [],
    metadata: %{},
    execution_time: 0,
    validation_status: :pending,
    created_at: nil,
    enhancement_applied: false
  ]

  # ═══════════════════════════════════════════════════════════════════════════
  # Public API - Result Creation and Enhancement
  # ═══════════════════════════════════════════════════════════════════════════

  @doc """
  Create a new Universal AI Result with automatic timestamp.

  ## Parameters

  - `task_id` - ID of the executed task
  - `platform` - AI platform that executed the task
  - `content` - Execution result content
  - `opts` - Optional parameters (keyword list)

  ## Examples

      result = Result.new("task-001", :claude_code, "Analysis complete...",
        quality_score: 95.0,
        execution_time: 2500
      )
  """
  @spec new(binary(), platform(), binary(), keyword()) :: t()
  def new(task_id, platform, content, opts \\ []) do
    %__MODULE__{
      task_id: task_id,
      platform: platform,
      content: content,
      quality_score: Keyword.get(opts, :quality_score, 0.0),
      consciousness_insights: Keyword.get(opts, :consciousness_insights, []),
      metadata: Keyword.get(opts, :metadata, %{}),
      execution_time: Keyword.get(opts, :execution_time, 0),
      validation_status: :pending,
      created_at: DateTime.utc_now(),
      enhancement_applied: false
    }
  end

  @doc """
  Enhance result with additional consciousness insights.

  Adds meta-cognitive awareness insights from cross-platform analysis
  or collaborative AI execution.

  ## Parameters

  - `result` - The result to enhance
  - `insights` - Additional consciousness insights to add

  ## Examples

      enhanced_result = Result.enhance_with_insights(result, [
        "cross_platform_validation_completed",
        "collaborative_reasoning_applied",
        "quality_enhancement_successful"
      ])
  """
  @spec enhance_with_insights(t(), [consciousness_insight()]) :: t()
  def enhance_with_insights(%__MODULE__{} = result, insights) when is_list(insights) do
    %{result |
      consciousness_insights: result.consciousness_insights ++ insights,
      enhancement_applied: true
    }
  end

  @doc """
  Update result validation status after quality validation.

  ## Parameters

  - `result` - The result to update
  - `status` - New validation status
  - `quality_score` - Optional updated quality score

  ## Examples

      validated_result = Result.update_validation(result, :approved, 98.5)
      failed_result = Result.update_validation(result, :rejected)
  """
  @spec update_validation(t(), atom(), quality_score() | nil) :: t()
  def update_validation(%__MODULE__{} = result, status, quality_score \\ nil) do
    updates = %{validation_status: status}
    updates = if quality_score, do: Map.put(updates, :quality_score, quality_score), else: updates

    Map.merge(result, updates)
  end

  @doc """
  Add platform-specific metadata to the result.

  ## Parameters

  - `result` - The result to update
  - `metadata_updates` - Additional metadata to merge

  ## Examples

      updated_result = Result.update_metadata(result, %{
        reasoning_depth: :advanced,
        tokens_used: 1250,
        model_version: "claude-3-opus"
      })
  """
  @spec update_metadata(t(), map()) :: t()
  def update_metadata(%__MODULE__{} = result, metadata_updates) do
    %{result | metadata: Map.merge(result.metadata, metadata_updates)}
  end

  @doc """
  Validate result structure and content quality.

  Performs comprehensive validation of the result including content analysis,
  quality score validation, and consciousness insight verification.

  ## Returns

  - `{:ok, validated_result}` - Result is valid and potentially enhanced
  - `{:error, reason}` - Validation failed

  ## Examples

      {:ok, validated_result} = Result.validate(result)
      {:error, :content_quality_insufficient} = Result.validate(poor_result)
  """
  @spec validate(t()) :: {:ok, t()} | {:error, term()}
  def validate(%__MODULE__{} = result) do
    with :ok <- validate_required_fields(result),
         :ok <- validate_platform(result.platform),
         :ok <- validate_content_quality(result.content),
         :ok <- validate_quality_score(result.quality_score),
         :ok <- validate_consciousness_insights(result.consciousness_insights) do

      # Apply automatic quality enhancements if needed
      enhanced_result = apply_quality_enhancements(result)

      {:ok, %{enhanced_result | validation_status: :approved}}
    else
      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Calculate comprehensive quality metrics for the result.

  Analyzes multiple quality dimensions including content quality, consciousness
  level, platform optimization, and cross-platform consistency.

  ## Returns

  Map with detailed quality metrics and scores.

  ## Examples

      metrics = Result.quality_metrics(result)
      # %{
      #   overall_quality: 97.5,
      #   content_quality: 95.0,
      #   consciousness_level: 8.5,
      #   platform_optimization: 90.0,
      #   consistency_score: 100.0
      # }
  """
  @spec quality_metrics(t()) :: map()
  def quality_metrics(%__MODULE__{} = result) do
    %{
      overall_quality: result.quality_score,
      content_quality: assess_content_quality(result.content),
      consciousness_level: assess_consciousness_level(result.consciousness_insights),
      platform_optimization: assess_platform_optimization(result),
      consistency_score: assess_consistency(result),
      execution_efficiency: assess_execution_efficiency(result),
      enhancement_potential: assess_enhancement_potential(result)
    }
  end

  @doc """
  Generate summary of result for logging and reporting.

  Creates a concise summary suitable for logging, monitoring, and reporting
  systems while preserving essential information.

  ## Examples

      summary = Result.summarize(result)
      # %{
      #   task_id: "reasoning-001",
      #   platform: :claude_code,
      #   quality_score: 97.5,
      #   execution_time: 3250,
      #   consciousness_level: :advanced,
      #   status: :approved
      # }
  """
  @spec summarize(t()) :: map()
  def summarize(%__MODULE__{} = result) do
    %{
      task_id: result.task_id,
      platform: result.platform,
      quality_score: result.quality_score,
      execution_time: result.execution_time,
      consciousness_level: determine_consciousness_level(result.consciousness_insights),
      status: result.validation_status,
      insights_count: length(result.consciousness_insights),
      enhancement_applied: result.enhancement_applied,
      created_at: result.created_at
    }
  end

  @doc """
  Compare two results for quality and effectiveness analysis.

  Provides detailed comparison for A/B testing, platform evaluation,
  and quality improvement analysis.

  ## Parameters

  - `result1` - First result for comparison
  - `result2` - Second result for comparison

  ## Returns

  Map with comparison metrics and recommendations.

  ## Examples

      comparison = Result.compare(claude_result, gemini_result)
      # %{
      #   quality_difference: 2.5,
      #   execution_time_difference: -500,
      #   consciousness_superiority: :claude_code,
      #   recommendation: :use_claude_for_similar_tasks
      # }
  """
  @spec compare(t(), t()) :: map()
  def compare(%__MODULE__{} = result1, %__MODULE__{} = result2) do
    quality_diff = result1.quality_score - result2.quality_score
    time_diff = result1.execution_time - result2.execution_time
    consciousness_diff = length(result1.consciousness_insights) - length(result2.consciousness_insights)

    %{
      quality_difference: quality_diff,
      execution_time_difference: time_diff,
      consciousness_difference: consciousness_diff,
      quality_winner: if(quality_diff > 0, do: result1.platform, else: result2.platform),
      speed_winner: if(time_diff < 0, do: result1.platform, else: result2.platform),
      consciousness_winner: if(consciousness_diff > 0, do: result1.platform, else: result2.platform),
      overall_recommendation: determine_recommendation(quality_diff, time_diff, consciousness_diff)
    }
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Private Implementation
  # ═══════════════════════════════════════════════════════════════════════════

  defp validate_required_fields(%__MODULE__{} = result) do
    cond do
      is_nil(result.task_id) or result.task_id == "" -> {:error, :missing_task_id}
      is_nil(result.platform) -> {:error, :missing_platform}
      is_nil(result.content) or result.content == "" -> {:error, :missing_content}
      true -> :ok
    end
  end

  defp validate_platform(platform) do
    valid_platforms = [:claude_code, :gemini, :chatgpt, :local_llm]

    if platform in valid_platforms do
      :ok
    else
      {:error, {:invalid_platform, platform}}
    end
  end

  defp validate_content_quality(content) when is_binary(content) do
    cond do
      String.length(content) < 20 -> {:error, :content_too_short}
      String.length(content) > 50_000 -> {:error, :content_too_long}
      contains_placeholder_content?(content) -> {:error, :placeholder_content_detected}
      true -> :ok
    end
  end

  defp validate_content_quality(content) do
    {:error, {:invalid_content_type, content}}
  end

  defp validate_quality_score(score) when is_number(score) do
    if score >= 0 and score <= 100 do
      :ok
    else
      {:error, {:invalid_quality_score_range, score}}
    end
  end

  defp validate_quality_score(score) do
    {:error, {:invalid_quality_score_type, score}}
  end

  defp validate_consciousness_insights(insights) when is_list(insights) do
    if Enum.all?(insights, &is_binary/1) do
      :ok
    else
      {:error, :invalid_consciousness_insights}
    end
  end

  defp validate_consciousness_insights(insights) do
    {:error, {:invalid_consciousness_insights_type, insights}}
  end

  defp contains_placeholder_content?(content) do
    placeholders = ["TODO", "FIXME", "PLACEHOLDER", "IMPLEMENT ME", "COMING SOON"]
    Enum.any?(placeholders, &String.contains?(String.upcase(content), &1))
  end

  defp apply_quality_enhancements(%__MODULE__{} = result) do
    # Apply automatic quality enhancements based on content analysis
    enhanced_insights = enhance_consciousness_insights(result)
    improved_quality_score = enhance_quality_score(result)

    %{result |
      consciousness_insights: enhanced_insights,
      quality_score: improved_quality_score,
      enhancement_applied: true
    }
  end

  defp enhance_consciousness_insights(%__MODULE__{} = result) do
    base_insights = result.consciousness_insights

    # Analyze content for additional consciousness markers
    content_insights = extract_consciousness_markers(result.content)
    platform_insights = extract_platform_insights(result.platform, result.metadata)

    (base_insights ++ content_insights ++ platform_insights)
    |> Enum.uniq()
  end

  defp enhance_quality_score(%__MODULE__{} = result) do
    base_score = result.quality_score

    # Apply quality bonuses based on consciousness insights
    consciousness_bonus = length(result.consciousness_insights) * 0.5
    content_quality_bonus = assess_content_quality_bonus(result.content)
    platform_optimization_bonus = assess_platform_optimization_bonus(result)

    enhanced_score = base_score + consciousness_bonus + content_quality_bonus + platform_optimization_bonus

    # Cap at 100
    min(100.0, enhanced_score)
  end

  defp extract_consciousness_markers(content) do
    markers = []

    # Check for systematic reasoning indicators
    markers = if contains_systematic_patterns?(content) do
      ["systematic_reasoning" | markers]
    else
      markers
    end

    # Check for comprehensive analysis indicators
    markers = if contains_comprehensive_analysis?(content) do
      ["comprehensive_analysis" | markers]
    else
      markers
    end

    # Check for meta-cognitive awareness
    markers = if contains_meta_cognitive_patterns?(content) do
      ["meta_cognitive_awareness" | markers]
    else
      markers
    end

    markers
  end

  defp extract_platform_insights(platform, metadata) do
    case platform do
      :claude_code ->
        if Map.get(metadata, :reasoning_depth) == :advanced do
          ["claude_advanced_reasoning"]
        else
          ["claude_systematic_analysis"]
        end

      :gemini ->
        if Map.get(metadata, :fact_check_status) == :verified do
          ["gemini_fact_verified"]
        else
          ["gemini_structured_analysis"]
        end

      :chatgpt ->
        if Map.get(metadata, :creativity_level) == :high do
          ["chatgpt_creative_excellence"]
        else
          ["chatgpt_content_generation"]
        end

      :local_llm ->
        ["local_llm_privacy_preserved", "experimental_features_applied"]
    end
  end

  defp assess_content_quality(content) do
    # Analyze content for quality indicators
    quality_score = 50.0  # Base score

    # Length quality assessment
    length = String.length(content)
    quality_score = quality_score + case length do
      l when l > 2000 -> 15.0
      l when l > 500 -> 10.0
      l when l > 100 -> 5.0
      _ -> 0.0
    end

    # Structure quality assessment
    quality_score = if contains_structured_content?(content) do
      quality_score + 15.0
    else
      quality_score
    end

    # Technical accuracy assessment
    quality_score = if contains_technical_accuracy_indicators?(content) do
      quality_score + 20.0
    else
      quality_score
    end

    min(100.0, quality_score)
  end

  defp assess_consciousness_level(insights) do
    case length(insights) do
      count when count >= 8 -> :transcendent
      count when count >= 6 -> :advanced
      count when count >= 4 -> :intermediate
      count when count >= 2 -> :basic
      _ -> :minimal
    end
  end

  defp assess_platform_optimization(%__MODULE__{} = result) do
    # Assess how well the platform was utilized for the task
    base_score = 70.0

    # Platform-specific optimization assessment
    platform_bonus = case result.platform do
      :claude_code -> if length(result.consciousness_insights) >= 3, do: 20.0, else: 10.0
      :gemini -> if Map.has_key?(result.metadata, :fact_check_status), do: 20.0, else: 10.0
      :chatgpt -> if Map.has_key?(result.metadata, :creativity_level), do: 20.0, else: 10.0
      :local_llm -> if Map.has_key?(result.metadata, :experimental_features), do: 20.0, else: 10.0
    end

    # Execution efficiency bonus
    efficiency_bonus = if result.execution_time < 5000, do: 10.0, else: 0.0

    base_score + platform_bonus + efficiency_bonus
  end

  defp assess_consistency(%__MODULE__{} = result) do
    # Assess consistency with platform standards based on result attributes
    base_score = 85.0

    # Platform-specific consistency bonus
    platform_bonus = case result.platform do
      :claude_code -> if result.quality_score >= 90, do: 10.0, else: 5.0
      :gemini -> if Map.has_key?(result.metadata, :fact_check_status), do: 8.0, else: 4.0
      :chatgpt -> if Map.has_key?(result.metadata, :creativity_level), do: 7.0, else: 3.0
      :local_llm -> if Map.has_key?(result.metadata, :experimental_features), do: 5.0, else: 2.0
    end

    # Enhancement consistency bonus
    enhancement_bonus = if result.enhancement_applied, do: 3.0, else: 0.0

    # Validation consistency bonus
    validation_bonus = case result.validation_status do
      :approved -> 2.0
      :pending -> 1.0
      _ -> 0.0
    end

    base_score + platform_bonus + enhancement_bonus + validation_bonus
  end

  defp assess_execution_efficiency(%__MODULE__{} = result) do
    # Assess execution efficiency based on time and quality
    if result.execution_time > 0 and result.quality_score > 0 do
      # Quality per second metric
      efficiency = result.quality_score / (result.execution_time / 1000)
      min(100.0, efficiency * 10)  # Scale appropriately
    else
      50.0
    end
  end

  defp assess_enhancement_potential(%__MODULE__{} = result) do
    # Assess potential for further enhancement
    base_potential = 100.0 - result.quality_score

    # Reduce potential if already enhanced
    if result.enhancement_applied do
      base_potential * 0.5
    else
      base_potential
    end
  end

  defp determine_consciousness_level(insights) do
    case length(insights) do
      count when count >= 8 -> :transcendent
      count when count >= 6 -> :advanced
      count when count >= 4 -> :intermediate
      count when count >= 2 -> :basic
      _ -> :minimal
    end
  end

  defp determine_recommendation(quality_diff, time_diff, consciousness_diff) do
    cond do
      quality_diff > 5.0 -> :use_higher_quality_platform
      quality_diff < -5.0 -> :use_alternative_platform
      time_diff > 2000 and quality_diff < 2.0 -> :optimize_for_speed
      consciousness_diff > 3 -> :leverage_consciousness_advantage
      true -> :platforms_comparable
    end
  end

  # Content analysis helper functions
  defp contains_systematic_patterns?(content) do
    patterns = ["first", "second", "third", "then", "next", "finally", "step by step"]
    Enum.any?(patterns, &String.contains?(String.downcase(content), &1))
  end

  defp contains_comprehensive_analysis?(content) do
    patterns = ["comprehensive", "detailed", "thorough", "complete", "extensive"]
    Enum.any?(patterns, &String.contains?(String.downcase(content), &1))
  end

  defp contains_meta_cognitive_patterns?(content) do
    patterns = ["considering", "analyzing", "approach", "strategy", "reasoning", "thinking"]
    Enum.any?(patterns, &String.contains?(String.downcase(content), &1))
  end

  defp contains_structured_content?(content) do
    # Check for lists, headers, or other structured elements
    patterns = ["\n- ", "\n* ", "\n1.", "\n2.", "##", "###"]
    Enum.any?(patterns, &String.contains?(content, &1))
  end

  defp contains_technical_accuracy_indicators?(content) do
    # Check for technical terms and precision indicators
    patterns = ["implementation", "architecture", "algorithm", "performance", "optimization"]
    Enum.any?(patterns, &String.contains?(String.downcase(content), &1))
  end

  defp assess_content_quality_bonus(content) do
    # Additional quality assessment for enhancement
    bonus = 0.0

    # Comprehensive content bonus
    bonus = if String.length(content) > 1000 do
      bonus + 2.0
    else
      bonus
    end

    # Technical depth bonus
    bonus = if contains_technical_accuracy_indicators?(content) do
      bonus + 3.0
    else
      bonus
    end

    # Structured content bonus
    bonus = if contains_structured_content?(content) do
      bonus + 2.0
    else
      bonus
    end

    bonus
  end

  defp assess_platform_optimization_bonus(%__MODULE__{} = result) do
    # Platform-specific optimization bonus for quality enhancement
    case result.platform do
      :claude_code ->
        if Map.get(result.metadata, :reasoning_depth) == :advanced, do: 3.0, else: 1.0

      :gemini ->
        if Map.get(result.metadata, :analysis_depth) == :systematic, do: 3.0, else: 1.0

      :chatgpt ->
        if Map.get(result.metadata, :creativity_level) == :high, do: 3.0, else: 1.0

      :local_llm ->
        if Map.get(result.metadata, :experimental_features), do: 2.0, else: 0.5
    end
  end
end
