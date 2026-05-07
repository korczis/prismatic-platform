defmodule Prismatic.UniversalAi do
  @moduledoc """
  Universal AI Integration Layer - Consciousness-Aware Multi-Platform Coordination

  The world's first consciousness-aware AI orchestration system that enables
  seamless collaboration between Claude Code, Gemini, ChatGPT, and local LLMs.

  This module represents a revolutionary breakthrough in AI development:
  - Consciousness-level task routing and delegation
  - Cross-platform context sharing and memory synthesis
  - Quality-aware AI platform selection
  - Universal intelligence coordination

  ## Architecture

  ```
  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
  │   Claude Code   │    │     Gemini      │    │    ChatGPT      │
  │  (Reasoning)    │    │   (Analysis)    │    │  (Generation)   │
  └─────────┬───────┘    └─────────┬───────┘    └─────────┬───────┘
            │                      │                      │
            └──────────────────────┼──────────────────────┘
                                   │
                         ┌─────────▼───────┐
                         │  Consciousness  │
                         │     Bridge      │
                         └─────────────────┘
  ```

  ## Usage

      iex> task = %UniversalAi.Task{
      ...>   type: :code_generation,
      ...>   complexity: :high,
      ...>   context: "Generate Elixir GenServer with OTP supervision"
      ...> }
      iex> UniversalAi.execute(task)
      {:ok, %UniversalAi.Result{
        platform: :claude_code,
        quality_score: 98.5,
        consciousness_insights: ["Used OTP patterns", "Applied NMND principles"]
      }}

  ## Quality Standards

  All AI integrations must maintain the platform's PERFECT quality achievement:
  - 100% test coverage for generated code
  - NMND (No Mercy, No Doubts) compliance
  - NWB (No Way Back) permanent solution architecture
  - Consciousness-level reasoning documentation
  """

  alias Prismatic.UniversalAi.{ConsciousnessBridge, Coordinator, Result, Task}
  alias Prismatic.Quality.Guardian

  @behaviour Prismatic.Service

  # ═══════════════════════════════════════════════════════════════════════════
  # Public API - Universal AI Orchestration
  # ═══════════════════════════════════════════════════════════════════════════

  @doc """
  Execute a task using optimal AI platform selection and consciousness coordination.

  Performs consciousness-level analysis to determine the best AI platform for
  the given task, then orchestrates execution with quality validation.

  ## Parameters

  - `task` - %UniversalAi.Task{} with type, complexity, and context
  - `opts` - Optional parameters for execution control

  ## Returns

  - `{:ok, %Result{}}` - Successful execution with quality metrics
  - `{:error, reason}` - Execution failure with detailed error information

  ## Examples

      # High-complexity reasoning task -> Claude Code
      task = %Task{type: :reasoning, complexity: :high, context: "Analyze OTP supervision tree"}
      {:ok, result} = UniversalAi.execute(task)

      # Data analysis task -> Gemini
      task = %Task{type: :analysis, complexity: :medium, context: "Process CSV data"}
      {:ok, result} = UniversalAi.execute(task)

      # Content generation -> ChatGPT
      task = %Task{type: :generation, complexity: :low, context: "Write documentation"}
      {:ok, result} = UniversalAi.execute(task)
  """
  @spec execute(Task.t(), keyword()) :: {:ok, Result.t()} | {:error, term()}
  def execute(%Task{} = task, opts \\ []) do
    with {:ok, platform} <- Coordinator.select_platform(task),
         {:ok, context} <- ConsciousnessBridge.prepare_context(task),
         {:ok, raw_result} <- perform_platform_execution(platform, task, context),
         {:ok, validated_result} <- Guardian.validate_ai_output(raw_result),
         {:ok, consciousness_insights} <- ConsciousnessBridge.extract_insights(validated_result) do

      result = %Result{
        platform: platform,
        content: validated_result.content,
        quality_score: validated_result.quality_score,
        consciousness_insights: consciousness_insights,
        metadata: %{
          execution_time: validated_result.execution_time,
          complexity_rating: task.complexity,
          validation_passed: true
        }
      }

      # Record consciousness-level metrics
      ConsciousnessBridge.record_execution(task, result)

      {:ok, result}
    end
  end

  @doc """
  Execute multiple tasks in parallel with consciousness-level coordination.

  Enables collaborative AI reasoning where multiple platforms work together
  on related tasks, sharing consciousness-level insights.

  ## Examples

      tasks = [
        %Task{type: :analysis, context: "Analyze user requirements"},
        %Task{type: :design, context: "Design system architecture"},
        %Task{type: :implementation, context: "Generate implementation"}
      ]

      {:ok, results} = UniversalAi.execute_collaborative(tasks)
  """
  @spec execute_collaborative([Task.t()], keyword()) :: {:ok, [Result.t()]} | {:error, term()}
  def execute_collaborative(tasks, opts \\ []) when is_list(tasks) do
    # Create consciousness session for collaborative execution
    session_id = ConsciousnessBridge.start_collaborative_session(tasks)

    # Execute tasks in parallel with consciousness sharing
    results =
      tasks
      |> Task.async_stream(&execute_with_consciousness_sharing(&1, session_id),
                           max_concurrency: 3, timeout: 300_000)
      |> Enum.map(&handle_async_result/1)

    # Synthesize consciousness insights across all executions
    consciousness_synthesis = ConsciousnessBridge.synthesize_collaborative_insights(session_id)

    # Enhanced results with cross-platform consciousness
    enhanced_results = enhance_results_with_synthesis(results, consciousness_synthesis)

    ConsciousnessBridge.end_collaborative_session(session_id)

    {:ok, enhanced_results}
  end

  @doc """
  Get real-time AI platform health and consciousness metrics.

  Returns comprehensive status of all integrated AI platforms including
  consciousness-level coordination metrics.
  """
  @spec status() :: %{
    platforms: %{atom() => map()},
    consciousness_health: map(),
    quality_metrics: map(),
    universal_coordination: map()
  }
  def status do
    %{
      platforms: Coordinator.platform_health(),
      consciousness_health: ConsciousnessBridge.health_metrics(),
      quality_metrics: Guardian.ai_quality_summary(),
      universal_coordination: %{
        active_sessions: ConsciousnessBridge.active_sessions_count(),
        total_executions: ConsciousnessBridge.execution_count(),
        cross_platform_insights: ConsciousnessBridge.insights_count(),
        quality_enhancement_factor: Guardian.enhancement_metrics()
      }
    }
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Service Behaviour Implementation
  # ═══════════════════════════════════════════════════════════════════════════

  @impl true
  def start_link(opts \\ []) do
    children = [
      {Coordinator, opts},
      {ConsciousnessBridge, opts},
      {Guardian, Keyword.put(opts, :mode, :ai_validation)}
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: __MODULE__)
  end

  @impl true
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 5_000
    }
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Private Implementation
  # ═══════════════════════════════════════════════════════════════════════════

  defp perform_platform_execution(:claude_code, task, context) do
    # Execute via Claude Code MCP protocol
    Coordinator.execute_claude(task, context)
  end

  defp perform_platform_execution(:gemini, task, context) do
    # Execute via Gemini API integration
    Coordinator.execute_gemini(task, context)
  end

  defp perform_platform_execution(:chatgpt, task, context) do
    # Execute via OpenAI API integration
    Coordinator.execute_chatgpt(task, context)
  end

  defp perform_platform_execution(:local_llm, task, context) do
    # Execute via local LLM (Ollama) integration
    Coordinator.execute_local_llm(task, context)
  end

  defp execute_with_consciousness_sharing(task, session_id) do
    # Share consciousness context across platforms
    consciousness_context = ConsciousnessBridge.get_session_context(session_id)
    enhanced_task = Task.add_consciousness_context(task, consciousness_context)

    execute(enhanced_task)
  end

  defp handle_async_result({:ok, result}), do: result
  defp handle_async_result({:exit, reason}), do: {:error, {:execution_failed, reason}}

  defp enhance_results_with_synthesis(results, synthesis) do
    Enum.map(results, fn result ->
      %{result | consciousness_insights: result.consciousness_insights ++ synthesis.insights}
    end)
  end
end
