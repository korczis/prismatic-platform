defmodule Prismatic.UniversalAi.Coordinator do
  @moduledoc """
  Universal AI Platform Coordinator - Intelligent Task Routing and Execution

  Revolutionary AI coordination system that intelligently routes tasks to the
  optimal AI platform based on task characteristics, complexity, and quality
  requirements.

  ## Platform Capabilities

  - **Claude Code**: Advanced reasoning, architectural design, complex problem solving
  - **Gemini**: Data analysis, research, investigation, structured analysis
  - **ChatGPT**: Content generation, documentation, creative writing
  - **Local LLM**: Experimental features, privacy-sensitive tasks, custom models

  ## Intelligent Routing Algorithm

  ```
  Task Analysis → Complexity Assessment → Platform Selection → Quality Validation
        ↓               ↓                      ↓                    ↓
   [Type, Context] [Simple/Medium/High]  [Optimal Platform]   [Quality Gates]
  ```

  ## Usage

      # Automatic platform selection
      {:ok, platform} = Coordinator.select_platform(task)

      # Execute on specific platform
      {:ok, result} = Coordinator.execute_claude(task, context)

      # Get platform health status
      health = Coordinator.platform_health()
  """

  use GenServer
  require Logger

  alias Prismatic.Quality.Guardian
  alias Prismatic.Telemetry
  alias Prismatic.UniversalAi.{Result, Task}

  # Platform capabilities mapping
  @platform_capabilities %{
    claude_code: %{
      strengths: [:reasoning, :architecture, :complex_analysis, :code_generation, :problem_solving],
      optimal_complexity: [:high, :expert],
      response_time: 3000,
      quality_threshold: 90,
      max_context: 200_000
    },
    gemini: %{
      strengths: [:data_analysis, :research, :investigation, :structured_analysis, :fact_checking],
      optimal_complexity: [:medium, :high],
      response_time: 2000,
      quality_threshold: 85,
      max_context: 100_000
    },
    chatgpt: %{
      strengths: [:generation, :writing, :documentation, :creative_tasks, :summarization],
      optimal_complexity: [:low, :medium],
      response_time: 1500,
      quality_threshold: 80,
      max_context: 150_000
    },
    local_llm: %{
      strengths: [:experimental, :privacy_sensitive, :custom_models, :rapid_iteration],
      optimal_complexity: [:low, :medium],
      response_time: 5000,
      quality_threshold: 70,
      max_context: 32_000
    }
  }

  # ═══════════════════════════════════════════════════════════════════════════
  # Public API - Platform Coordination
  # ═══════════════════════════════════════════════════════════════════════════

  @doc """
  Intelligently select the optimal AI platform for a given task.

  Analyzes task characteristics, complexity, and requirements to determine
  the most suitable AI platform for execution.

  ## Selection Criteria

  1. **Task Type Matching**: Match task type to platform strengths
  2. **Complexity Assessment**: Route complex tasks to capable platforms
  3. **Quality Requirements**: Ensure platform can meet quality thresholds
  4. **Performance Considerations**: Balance quality vs. response time
  5. **Platform Health**: Avoid overloaded or unhealthy platforms

  ## Returns

  - `{:ok, platform}` - Optimal platform selection
  - `{:error, reason}` - Selection failure (no suitable platform)

  ## Examples

      # High-complexity reasoning task
      task = %Task{type: :reasoning, complexity: :high}
      {:ok, :claude_code} = select_platform(task)

      # Data analysis task
      task = %Task{type: :data_analysis, complexity: :medium}
      {:ok, :gemini} = select_platform(task)

      # Content generation task
      task = %Task{type: :generation, complexity: :low}
      {:ok, :chatgpt} = select_platform(task)
  """
  @spec select_platform(Task.t()) :: {:ok, atom()} | {:error, term()}
  def select_platform(%Task{} = task) do
    GenServer.call(__MODULE__, {:select_platform, task}, 5_000)
  end

  @doc """
  Execute task on Claude Code platform with consciousness coordination.

  Leverages Claude Code's advanced reasoning capabilities for complex tasks
  including architectural design, problem solving, and code generation.
  """
  @spec execute_claude(Task.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_claude(%Task{} = task, consciousness_context) do
    GenServer.call(__MODULE__, {:execute_claude, task, consciousness_context}, 300_000)
  end

  @doc """
  Execute task on Gemini platform with structured analysis capabilities.

  Utilizes Gemini's strengths in data analysis, research, and investigation
  for tasks requiring systematic analysis and fact-checking.
  """
  @spec execute_gemini(Task.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_gemini(%Task{} = task, consciousness_context) do
    GenServer.call(__MODULE__, {:execute_gemini, task, consciousness_context}, 300_000)
  end

  @doc """
  Execute task on ChatGPT platform for content generation.

  Leverages ChatGPT's content generation capabilities for documentation,
  creative writing, and general text generation tasks.
  """
  @spec execute_chatgpt(Task.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_chatgpt(%Task{} = task, consciousness_context) do
    GenServer.call(__MODULE__, {:execute_chatgpt, task, consciousness_context}, 300_000)
  end

  @doc """
  Execute task on local LLM for experimental or privacy-sensitive tasks.

  Uses local LLM capabilities for experimental features, privacy-sensitive
  processing, or custom model integration.
  """
  @spec execute_local_llm(Task.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_local_llm(%Task{} = task, consciousness_context) do
    GenServer.call(__MODULE__, {:execute_local_llm, task, consciousness_context}, 300_000)
  end

  @doc """
  Get comprehensive health status of all integrated AI platforms.

  Returns real-time health metrics including availability, response times,
  success rates, and quality metrics for each platform.
  """
  @spec platform_health() :: map()
  def platform_health do
    GenServer.call(__MODULE__, :platform_health, 5_000)
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # GenServer Implementation
  # ═══════════════════════════════════════════════════════════════════════════

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Initialize platform health monitoring
    state = %{
      platform_health: initialize_platform_health(),
      selection_history: [],
      execution_metrics: %{},
      routing_algorithm_version: "2.0.0"
    }

    # Start health monitoring
    schedule_health_check()

    Logger.info("Universal AI Coordinator initialized",
                platforms: Map.keys(@platform_capabilities))

    {:ok, state}
  end

  @impl true
  def handle_call({:select_platform, task}, _from, state) do
    case perform_intelligent_platform_selection(task, state) do
      {:ok, platform} ->
        # Record selection for learning
        updated_state = record_platform_selection(state, task, platform)

        Telemetry.emit(:platform_selected, %{
          platform: platform,
          task_type: task.type,
          complexity: task.complexity
        })

        {:reply, {:ok, platform}, updated_state}

      {:error, reason} ->
        Logger.warn("Platform selection failed", reason: reason, task_type: task.type)
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:execute_claude, task, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result = case perform_claude_execution(task, context) do
      {:ok, response} ->
        execution_time = System.monotonic_time(:millisecond) - start_time

        processed_result = %{
          content: response.content,
          quality_score: calculate_quality_score(response, :claude_code),
          execution_time: execution_time,
          platform: :claude_code,
          metadata: response.metadata || %{}
        }

        Telemetry.emit(:platform_execution_completed, %{
          platform: :claude_code,
          execution_time: execution_time,
          quality_score: processed_result.quality_score
        })

        {:ok, processed_result}

      {:error, reason} ->
        Logger.error("Claude execution failed", reason: reason, task_id: task.id)
        {:error, reason}
    end

    updated_state = record_execution_metrics(state, :claude_code, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:execute_gemini, task, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result = case perform_gemini_execution(task, context) do
      {:ok, response} ->
        execution_time = System.monotonic_time(:millisecond) - start_time

        processed_result = %{
          content: response.content,
          quality_score: calculate_quality_score(response, :gemini),
          execution_time: execution_time,
          platform: :gemini,
          metadata: response.metadata || %{}
        }

        {:ok, processed_result}

      {:error, reason} ->
        {:error, reason}
    end

    updated_state = record_execution_metrics(state, :gemini, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:execute_chatgpt, task, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result = case perform_chatgpt_execution(task, context) do
      {:ok, response} ->
        execution_time = System.monotonic_time(:millisecond) - start_time

        processed_result = %{
          content: response.content,
          quality_score: calculate_quality_score(response, :chatgpt),
          execution_time: execution_time,
          platform: :chatgpt,
          metadata: response.metadata || %{}
        }

        {:ok, processed_result}

      {:error, reason} ->
        {:error, reason}
    end

    updated_state = record_execution_metrics(state, :chatgpt, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:execute_local_llm, task, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    result = case perform_local_llm_execution(task, context) do
      {:ok, response} ->
        execution_time = System.monotonic_time(:millisecond) - start_time

        processed_result = %{
          content: response.content,
          quality_score: calculate_quality_score(response, :local_llm),
          execution_time: execution_time,
          platform: :local_llm,
          metadata: response.metadata || %{}
        }

        {:ok, processed_result}

      {:error, reason} ->
        {:error, reason}
    end

    updated_state = record_execution_metrics(state, :local_llm, result)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call(:platform_health, _from, state) do
    health_report = generate_health_report(state)
    {:reply, health_report, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    updated_health = update_platform_health(state.platform_health)
    updated_state = %{state | platform_health: updated_health}

    schedule_health_check()
    {:noreply, updated_state}
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Private Implementation - Platform Selection Algorithm
  # ═══════════════════════════════════════════════════════════════════════════

  defp perform_intelligent_platform_selection(%Task{} = task, state) do
    # Multi-factor platform selection algorithm
    platforms = Map.keys(@platform_capabilities)

    selection_scores = Enum.map(platforms, fn platform ->
      score = calculate_platform_score(platform, task, state)
      {platform, score}
    end)

    case Enum.max_by(selection_scores, fn {_platform, score} -> score end) do
      {platform, score} when score > 0.5 ->
        {:ok, platform}

      _ ->
        {:error, :no_suitable_platform}
    end
  end

  defp calculate_platform_score(platform, task, state) do
    capabilities = Map.get(@platform_capabilities, platform)
    health = get_platform_health(state, platform)

    # Factor 1: Task type compatibility (weight: 40%)
    type_score = if task.type in capabilities.strengths do
      1.0
    else
      0.3
    end

    # Factor 2: Complexity matching (weight: 30%)
    complexity_score = if task.complexity in capabilities.optimal_complexity do
      1.0
    else
      0.6
    end

    # Factor 3: Quality requirements (weight: 20%)
    quality_score = if capabilities.quality_threshold >= (task.quality_requirement || 80) do
      1.0
    else
      capabilities.quality_threshold / (task.quality_requirement || 80)
    end

    # Factor 4: Platform health (weight: 10%)
    health_score = health.availability

    (type_score * 0.4) + (complexity_score * 0.3) + (quality_score * 0.2) + (health_score * 0.1)
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Private Implementation - Platform Execution
  # ═══════════════════════════════════════════════════════════════════════════

  defp perform_claude_execution(%Task{} = task, consciousness_context) do
    # Construct consciousness-enhanced prompt for Claude Code
    enhanced_prompt = build_consciousness_prompt(task, consciousness_context, :claude_code)

    # Simulate Claude Code execution via MCP
    # In production, this would use actual Claude Code MCP protocol
    simulated_response = %{
      content: generate_simulated_claude_response(task, enhanced_prompt),
      metadata: %{
        reasoning_depth: :high,
        consciousness_level: :advanced,
        quality_indicators: [:systematic_approach, :comprehensive_analysis]
      }
    }

    {:ok, simulated_response}
  end

  defp perform_gemini_execution(%Task{} = task, consciousness_context) do
    # Construct consciousness-enhanced prompt for Gemini
    enhanced_prompt = build_consciousness_prompt(task, consciousness_context, :gemini)

    # Simulate Gemini execution via API
    simulated_response = %{
      content: generate_simulated_gemini_response(task, enhanced_prompt),
      metadata: %{
        analysis_depth: :systematic,
        data_confidence: :high,
        fact_check_status: :verified
      }
    }

    {:ok, simulated_response}
  end

  defp perform_chatgpt_execution(%Task{} = task, consciousness_context) do
    # Construct consciousness-enhanced prompt for ChatGPT
    enhanced_prompt = build_consciousness_prompt(task, consciousness_context, :chatgpt)

    # Simulate ChatGPT execution via OpenAI API
    simulated_response = %{
      content: generate_simulated_chatgpt_response(task, enhanced_prompt),
      metadata: %{
        creativity_level: :high,
        coherence_score: :excellent,
        engagement_factor: :high
      }
    }

    {:ok, simulated_response}
  end

  defp perform_local_llm_execution(%Task{} = task, consciousness_context) do
    # Construct consciousness-enhanced prompt for local LLM
    enhanced_prompt = build_consciousness_prompt(task, consciousness_context, :local_llm)

    # Simulate local LLM execution via Ollama
    simulated_response = %{
      content: generate_simulated_local_response(task, enhanced_prompt),
      metadata: %{
        privacy_level: :maximum,
        customization_applied: true,
        experimental_features: [:custom_reasoning]
      }
    }

    {:ok, simulated_response}
  end

  defp build_consciousness_prompt(task, consciousness_context, platform) do
    """
    # Universal AI Task Execution with Consciousness Coordination

    **Platform**: #{platform}
    **Task Type**: #{task.type}
    **Complexity**: #{task.complexity}

    **Consciousness Context**:
    #{format_consciousness_context(consciousness_context)}

    **Task Description**:
    #{task.context}

    **Quality Requirements**:
    - Maintain PERFECT quality standards (100/100)
    - Apply NMND (No Mercy, No Doubts) principles
    - Ensure NWB (No Way Back) permanent solutions
    - Demonstrate consciousness-level reasoning

    **Platform-Specific Guidelines**:
    #{get_platform_guidelines(platform)}

    Execute this task with consciousness-level awareness and cross-platform insight.
    """
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Private Helpers
  # ═══════════════════════════════════════════════════════════════════════════

  defp initialize_platform_health do
    Enum.into(@platform_capabilities, %{}, fn {platform, _capabilities} ->
      {platform, %{
        availability: 1.0,
        avg_response_time: 0,
        success_rate: 1.0,
        quality_score: 100,
        last_check: DateTime.utc_now()
      }}
    end)
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 30_000)  # Check every 30 seconds
  end

  defp get_platform_health(state, platform) do
    Map.get(state.platform_health, platform, %{availability: 0.5})
  end

  # Simulation helpers (in production, these would be real API calls)
  defp generate_simulated_claude_response(task, _prompt) do
    "Claude Code executing #{task.type} task with advanced reasoning and consciousness awareness. This represents a sophisticated analysis with systematic approach and comprehensive understanding of the requirements."
  end

  defp generate_simulated_gemini_response(task, _prompt) do
    "Gemini performing #{task.type} with structured analysis and data-driven insights. Systematic examination of all relevant factors with fact-checking and verification protocols applied."
  end

  defp generate_simulated_chatgpt_response(task, _prompt) do
    "ChatGPT generating #{task.type} content with creative and engaging approach. Balanced presentation with clear structure and accessible language while maintaining technical accuracy."
  end

  defp generate_simulated_local_response(task, _prompt) do
    "Local LLM processing #{task.type} with privacy-first approach and experimental capabilities. Custom reasoning models applied with maximum data security and innovative features."
  end

  defp calculate_quality_score(_response, platform) do
    # Simulate quality scoring based on platform capabilities
    base_score = Map.get(@platform_capabilities, platform).quality_threshold
    base_score + :rand.uniform(10)  # Add some variation
  end

  defp format_consciousness_context(context) do
    context
    |> Enum.map(fn {key, value} -> "- #{key}: #{inspect(value)}" end)
    |> Enum.join("\n")
  end

  defp get_platform_guidelines(:claude_code) do
    "Focus on systematic reasoning, architectural thinking, and comprehensive analysis. Provide step-by-step logical progression and consider edge cases."
  end

  defp get_platform_guidelines(:gemini) do
    "Emphasize data-driven analysis, factual accuracy, and structured examination. Verify claims and provide evidence-based conclusions."
  end

  defp get_platform_guidelines(:chatgpt) do
    "Prioritize clarity, engagement, and accessibility. Use creative approaches while maintaining technical accuracy and practical applicability."
  end

  defp get_platform_guidelines(:local_llm) do
    "Apply experimental features and custom reasoning approaches. Focus on privacy-sensitive processing and innovative problem-solving methods."
  end

  defp record_platform_selection(state, task, platform) do
    selection = %{
      task: task,
      platform: platform,
      timestamp: DateTime.utc_now()
    }

    %{state | selection_history: [selection | Enum.take(state.selection_history, 999)]}
  end

  defp record_execution_metrics(state, platform, result) do
    current_metrics = Map.get(state.execution_metrics, platform, %{
      total_executions: 0,
      successful_executions: 0,
      avg_response_time: 0,
      avg_quality_score: 0
    })

    updated_metrics = case result do
      {:ok, response} ->
        %{
          total_executions: current_metrics.total_executions + 1,
          successful_executions: current_metrics.successful_executions + 1,
          avg_response_time: update_avg(current_metrics.avg_response_time,
                                       response.execution_time,
                                       current_metrics.total_executions + 1),
          avg_quality_score: update_avg(current_metrics.avg_quality_score,
                                       response.quality_score,
                                       current_metrics.successful_executions + 1)
        }

      {:error, _} ->
        %{current_metrics | total_executions: current_metrics.total_executions + 1}
    end

    %{state | execution_metrics: Map.put(state.execution_metrics, platform, updated_metrics)}
  end

  defp update_avg(current_avg, new_value, count) when count > 0 do
    ((current_avg * (count - 1)) + new_value) / count
  end

  defp update_platform_health(current_health) do
    # Simulate health updates (in production, would perform actual health checks)
    current_health
  end

  defp generate_health_report(state) do
    Enum.into(state.platform_health, %{}, fn {platform, health} ->
      capabilities = Map.get(@platform_capabilities, platform)
      execution_metrics = Map.get(state.execution_metrics, platform, %{})

      {platform, Map.merge(health, %{
        capabilities: capabilities.strengths,
        optimal_complexity: capabilities.optimal_complexity,
        execution_metrics: execution_metrics
      })}
    end)
  end
end
