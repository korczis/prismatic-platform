defmodule Prismatic.LLM.SocietyBridge do
  @moduledoc """
  Bridge between LLM system and Society orchestration for AI-driven task coordination.

  This module enables LLM responses to trigger society workflows and coordinate
  multi-agent tasks through AI analysis and decision making. It provides:

  - LLM-triggered society task creation
  - AI-driven task priority and assignment
  - Society result integration back to LLM context
  - Real-time streaming from LLM through societies to UI

  ## Integration Flow

  ```
  LLM Response → SocietyBridge → Society.Orchestrator
        ↓              ↑
  UI Stream ← BlackboardBridge ← Society Task Results
  ```

  ## Usage

      # Analyze LLM response and trigger society tasks
      {:ok, task_id} = SocietyBridge.analyze_and_delegate(llm_response, context)

      # Stream LLM response through society coordination
      SocietyBridge.stream_through_societies(response_stream, coordination_context)

      # Get society recommendations for LLM context
      {:ok, recommendations} = SocietyBridge.get_society_recommendations(query)
  """

  require Logger
  alias Prismatic.Societies.Orchestrator

  # Conditionally use Blackboard if available (checked at runtime to avoid compile warnings)
  defp blackboard_available? do
    Code.ensure_loaded?(PrismaticClaude.Blackboard)
  end

  # Safe wrapper for Blackboard calls that avoids compile-time warnings
  defp call_blackboard(function, args) do
    if blackboard_available?() do
      apply(PrismaticClaude.Blackboard, function, args)
    else
      :ok
    end
  end

  @doc """
  Analyzes an LLM response to identify tasks that should be delegated to societies.

  Uses pattern matching and AI analysis to determine if the LLM response
  contains actionable items that would benefit from society coordination.
  """
  @spec analyze_and_delegate(map(), map()) :: {:ok, [binary()]} | {:error, term()}
  def analyze_and_delegate(llm_response, context) do
    Logger.info("LLM-Society Bridge: Analyzing response for society delegation")

    # Extract actionable items from LLM response
    actionable_items = extract_actionable_items(llm_response)

    # Determine which societies can handle these items
    delegation_plan = create_delegation_plan(actionable_items, context)

    # Submit tasks to appropriate societies
    task_results =
      for delegation <- delegation_plan do
        submit_society_task(delegation)
      end

    successful_tasks =
      Enum.filter(task_results, fn
        {:ok, _task_id} -> true
        _ -> false
      end)

    task_ids = Enum.map(successful_tasks, fn {:ok, task_id} -> task_id end)

    if task_ids != [] do
      # Record delegation event in Blackboard (if available)
      call_blackboard(:record_agent_trace, [
        "llm_society_bridge",
        "llm_society_coordination",
        :delegation_analysis,
        0,
        %{
          actionable_items: Enum.count(actionable_items),
          delegated_tasks: Enum.count(task_ids),
          societies_involved: get_involved_societies(delegation_plan)
        }
      ])

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :llm, :society, :delegation],
        %{tasks_created: Enum.count(task_ids)},
        %{actionable_items: Enum.count(actionable_items)}
      )

      {:ok, task_ids}
    else
      {:error, :no_delegatable_tasks}
    end
  end

  @doc """
  Streams LLM responses through society coordination for real-time processing.

  This enables live streaming from LLM → Society → UI with intermediate results.
  """
  @spec stream_through_societies(Enumerable.t(), map()) :: Enumerable.t()
  def stream_through_societies(response_stream, coordination_context) do
    Logger.info("Starting LLM-Society streaming pipeline")

    Stream.transform(response_stream, %{buffer: "", societies: []}, fn
      chunk, %{buffer: buffer, societies: societies} ->
        # Accumulate response chunks
        new_buffer = buffer <> chunk

        # Check for complete thoughts/sentences to analyze
        {complete_thoughts, remaining_buffer} = extract_complete_thoughts(new_buffer)

        # Process complete thoughts for society delegation
        new_societies =
          for thought <- complete_thoughts do
            case analyze_thought_for_delegation(thought, coordination_context) do
              {:delegate, delegation} ->
                case submit_society_task(delegation) do
                  {:ok, task_id} ->
                    # Broadcast society task creation
                    Phoenix.PubSub.broadcast(
                      Prismatic.PubSub,
                      "llm_society_stream",
                      {:task_created, %{task_id: task_id, thought: thought}}
                    )

                    task_id

                  {:error, _} ->
                    nil
                end

              :no_delegation ->
                nil
            end
          end
          |> Enum.filter(& &1)

        all_societies = societies ++ new_societies

        # Emit chunk with society context
        augmented_chunk = %{
          content: chunk,
          societies: all_societies,
          pending_buffer: String.length(remaining_buffer)
        }

        {[augmented_chunk], %{buffer: remaining_buffer, societies: all_societies}}
    end)
  end

  @doc """
  Gets society recommendations based on query analysis.

  This helps LLMs understand what society capabilities are available
  for more intelligent task delegation.
  """
  @spec get_society_recommendations(binary()) :: {:ok, map()} | {:error, term()}
  def get_society_recommendations(query) do
    Logger.info("Getting society recommendations for query: #{String.slice(query, 0, 100)}...")

    # Analyze query for society-relevant patterns
    query_analysis = analyze_query_patterns(query)

    # Get available societies and their capabilities
    available_societies = get_available_societies()

    # Match query to society capabilities
    recommendations =
      for society <- available_societies do
        relevance_score = calculate_relevance_score(query_analysis, society)

        if relevance_score > 0.3 do
          %{
            society_type: society.type,
            relevance_score: relevance_score,
            capabilities: society.capabilities,
            current_load: get_society_load(society.type),
            recommendation: generate_recommendation(query_analysis, society)
          }
        end
      end
      |> Enum.filter(& &1)
      |> Enum.sort_by(& &1.relevance_score, :desc)

    {:ok,
     %{
       query_analysis: query_analysis,
       recommendations: recommendations,
       total_societies: Enum.count(available_societies),
       analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Subscribes to society events for LLM context integration.

  This allows LLM systems to be notified of society task completions
  and integrate results back into conversation context.
  """
  @spec subscribe_to_society_events() :: :ok
  def subscribe_to_society_events do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_events")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_society_stream")
    Logger.info("LLM-Society bridge subscribed to society events")
    :ok
  end

  @doc """
  Creates a demonstration workflow for End-to-End streaming.

  This creates a complete example showing LLM → Society → Blackboard → UI flow.
  """
  @spec create_demo_workflow(binary()) :: {:ok, map()}
  def create_demo_workflow(demo_prompt) do
    demo_id = "demo_#{System.unique_integer([:positive])}"

    Logger.info("Creating LLM-Society demo workflow: #{demo_id}")

    # Step 1: Simulate LLM analysis
    llm_analysis = %{
      prompt: demo_prompt,
      analysis: "Identified technical implementation task requiring multi-agent coordination",
      actionable_items: [
        "Create database schema",
        "Implement API endpoints",
        "Add frontend components",
        "Write comprehensive tests"
      ],
      recommended_society: :tech_team
    }

    # Step 2: Submit to society
    task_params = %{
      title: "Demo Implementation Task",
      description: demo_prompt,
      requirements: %{
        capabilities: ["backend", "frontend", "testing"],
        priority: :high
      },
      priority: :high,
      metadata: %{
        demo_workflow: true,
        demo_id: demo_id,
        source: "llm_society_bridge"
      }
    }

    # Step 3: Create society task
    case Orchestrator.submit_task(:tech_team, task_params) do
      {:ok, task_id} ->
        # Step 4: Record demo workflow in Blackboard (if available)
        call_blackboard(:record_pattern_emergence, [
          :llm_society_integration_demo,
          %{
            demo_id: demo_id,
            llm_analysis: llm_analysis,
            task_id: task_id,
            workflow_stages: [
              :llm_analysis,
              :society_delegation,
              :blackboard_integration,
              :ui_streaming
            ]
          },
          # High confidence for demo
          1.0
        ])

        # Step 5: Broadcast demo events
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "demo_workflow",
          {:demo_started,
           %{
             demo_id: demo_id,
             task_id: task_id,
             llm_analysis: llm_analysis,
             society: :tech_team
           }}
        )

        {:ok,
         %{
           demo_id: demo_id,
           task_id: task_id,
           llm_analysis: llm_analysis,
           status: :demo_running,
           created_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, reason} ->
        Logger.error("Demo workflow creation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Private Helper Functions

  defp extract_actionable_items(llm_response) do
    content = Map.get(llm_response, :content, "")

    # Pattern matching for common actionable patterns
    patterns = [
      ~r/(?:create|build|implement|develop|design)\s+(.+?)(?:[\.!]|$)/i,
      ~r/(?:add|include|integrate)\s+(.+?)(?:[\.!]|$)/i,
      ~r/(?:fix|resolve|address)\s+(.+?)(?:[\.!]|$)/i,
      ~r/(?:test|validate|verify)\s+(.+?)(?:[\.!]|$)/i,
      ~r/(?:deploy|launch|publish)\s+(.+?)(?:[\.!]|$)/i
    ]

    actionable_items =
      for pattern <- patterns do
        Regex.scan(pattern, content, capture: :all_but_first)
        |> List.flatten()
        |> Enum.map(&String.trim/1)
      end
      |> List.flatten()
      |> Enum.uniq()

    Enum.map(actionable_items, fn item ->
      %{
        text: item,
        action_type: determine_action_type(item),
        complexity: estimate_complexity(item),
        priority: estimate_priority(item)
      }
    end)
  end

  defp create_delegation_plan(actionable_items, context) do
    for item <- actionable_items do
      society_type = determine_best_society(item, context)

      if society_type do
        %{
          item: item,
          society_type: society_type,
          task_params: %{
            title: generate_task_title(item),
            description: item.text,
            requirements: generate_requirements(item),
            priority: item.priority,
            metadata: %{
              source: "llm_analysis",
              action_type: item.action_type,
              complexity: item.complexity
            }
          }
        }
      end
    end
    |> Enum.filter(& &1)
  end

  defp submit_society_task(delegation) do
    Orchestrator.submit_task(delegation.society_type, delegation.task_params)
  end

  defp get_involved_societies(delegation_plan) do
    delegation_plan
    |> Enum.map(& &1.society_type)
    |> Enum.uniq()
  end

  defp extract_complete_thoughts(text) do
    # Split on sentence boundaries
    sentences = String.split(text, ~r/[.!?]+\s*/)

    if Enum.count(sentences) > 1 do
      {complete, remaining} = Enum.split(sentences, -1)
      {complete, List.first(remaining) || ""}
    else
      {[], text}
    end
  end

  defp analyze_thought_for_delegation(thought, _context) do
    # Simple delegation analysis based on keywords
    delegation_keywords = [
      "implement",
      "create",
      "build",
      "develop",
      "design",
      "add",
      "include",
      "integrate",
      "fix",
      "resolve",
      "test",
      "validate",
      "deploy",
      "launch"
    ]

    has_delegation_keyword =
      Enum.any?(delegation_keywords, fn keyword ->
        String.contains?(String.downcase(thought), keyword)
      end)

    if has_delegation_keyword and String.length(thought) > 20 do
      {:delegate,
       %{
         society_type: :tech_team,
         task_params: %{
           title: "LLM-triggered task",
           description: thought,
           priority: :normal,
           metadata: %{source: "streaming_analysis"}
         }
       }}
    else
      :no_delegation
    end
  end

  defp analyze_query_patterns(query) do
    patterns = %{
      technical: ~r/(implement|code|develop|api|database|frontend|backend)/i,
      testing: ~r/(test|qa|validation|verify|check)/i,
      security: ~r/(security|auth|permission|encrypt|secure)/i,
      research: ~r/(research|analyze|investigate|explore|study)/i,
      operations: ~r/(deploy|monitor|scale|performance|ops)/i
    }

    detected_patterns =
      for {pattern_type, regex} <- patterns do
        if Regex.match?(regex, query) do
          pattern_type
        end
      end
      |> Enum.filter(& &1)

    %{
      query: query,
      detected_patterns: detected_patterns,
      word_count: Enum.count(String.split(query)),
      complexity: estimate_query_complexity(query),
      urgency: estimate_query_urgency(query)
    }
  end

  defp get_available_societies do
    # In a real implementation, this would query the database
    [
      %{
        type: :tech_team,
        capabilities: ["backend", "frontend", "database", "api", "testing"],
        load: 0.4
      },
      %{
        type: :research_team,
        capabilities: ["analysis", "research", "documentation", "investigation"],
        load: 0.2
      },
      %{
        type: :security_team,
        capabilities: ["security", "authentication", "authorization", "compliance"],
        load: 0.3
      }
    ]
  end

  defp calculate_relevance_score(query_analysis, society) do
    # Calculate overlap between query patterns and society capabilities
    pattern_matches =
      for pattern <- query_analysis.detected_patterns do
        if Enum.any?(society.capabilities, fn cap ->
             String.contains?(Atom.to_string(pattern), cap) or
               String.contains?(cap, Atom.to_string(pattern))
           end) do
          1.0
        else
          0.0
        end
      end

    base_score =
      if Enum.any?(pattern_matches) do
        pattern_count = Enum.count(pattern_matches)
        Enum.sum(pattern_matches) / pattern_count
      else
        0.0
      end

    # Adjust for society load (lower load = higher score)
    load_factor = max(0.1, 1.0 - society.load)

    base_score * load_factor
  end

  defp get_society_load(society_type) do
    # In a real implementation, this would check actual task queues
    case society_type do
      :tech_team -> 0.4
      :research_team -> 0.2
      :security_team -> 0.3
      _ -> 0.5
    end
  end

  defp generate_recommendation(_query_analysis, society) do
    case society.type do
      :tech_team ->
        "Tech team can handle implementation tasks with #{society.load * 100}% current load"

      :research_team ->
        "Research team specializes in analysis and documentation"

      :security_team ->
        "Security team handles authentication and compliance tasks"

      _ ->
        "General purpose society available for coordination"
    end
  end

  defp determine_action_type(item_text) do
    text = String.downcase(item_text)

    cond do
      String.contains?(text, ["create", "build", "implement"]) -> :create
      String.contains?(text, ["fix", "resolve", "address"]) -> :fix
      String.contains?(text, ["test", "validate", "verify"]) -> :test
      String.contains?(text, ["deploy", "launch", "publish"]) -> :deploy
      String.contains?(text, ["add", "include", "integrate"]) -> :enhance
      true -> :general
    end
  end

  defp estimate_complexity(item_text) do
    complexity_indicators = [
      "database",
      "api",
      "authentication",
      "integration",
      "system",
      "architecture",
      "performance",
      "security",
      "scalable"
    ]

    matches =
      Enum.count(complexity_indicators, fn indicator ->
        String.contains?(String.downcase(item_text), indicator)
      end)

    cond do
      matches >= 3 -> :high
      matches >= 1 -> :medium
      true -> :low
    end
  end

  defp estimate_priority(item_text) do
    priority_keywords = %{
      critical: ["critical", "urgent", "immediately", "asap", "emergency"],
      high: ["important", "high", "soon", "quickly", "priority"],
      normal: ["normal", "standard", "regular"],
      low: ["low", "minor", "optional", "later", "eventually"]
    }

    text = String.downcase(item_text)

    priority =
      Enum.find_value(priority_keywords, :normal, fn {priority, keywords} ->
        if Enum.any?(keywords, &String.contains?(text, &1)) do
          priority
        end
      end)

    priority
  end

  defp determine_best_society(item, _context) do
    case item.action_type do
      action when action in [:create, :fix, :enhance] ->
        if item.complexity == :high, do: :tech_team, else: :tech_team

      :test ->
        :tech_team

      :deploy ->
        :tech_team

      # Default for now
      _ ->
        :tech_team
    end
  end

  defp generate_task_title(item) do
    case item.action_type do
      :create -> "Create: #{String.slice(item.text, 0, 50)}"
      :fix -> "Fix: #{String.slice(item.text, 0, 50)}"
      :test -> "Test: #{String.slice(item.text, 0, 50)}"
      :deploy -> "Deploy: #{String.slice(item.text, 0, 50)}"
      :enhance -> "Enhance: #{String.slice(item.text, 0, 50)}"
      _ -> "Task: #{String.slice(item.text, 0, 50)}"
    end
  end

  defp generate_requirements(item) do
    base_requirements = %{complexity: item.complexity, priority: item.priority}

    case item.action_type do
      action when action in [:create, :enhance] ->
        Map.put(base_requirements, :capabilities, ["development", "design"])

      :fix ->
        Map.put(base_requirements, :capabilities, ["debugging", "troubleshooting"])

      :test ->
        Map.put(base_requirements, :capabilities, ["testing", "qa"])

      :deploy ->
        Map.put(base_requirements, :capabilities, ["deployment", "operations"])

      _ ->
        base_requirements
    end
  end

  defp estimate_query_complexity(query) do
    complexity_factors = [
      String.length(query) > 100,
      String.contains?(query, ["and", "or", "but", "however"]),
      Enum.count(String.split(query)) > 20,
      # Contains numbers
      Regex.match?(~r/\d+/, query),
      String.contains?(query, ["requirements", "specifications", "architecture"])
    ]

    case Enum.count(complexity_factors, & &1) do
      count when count >= 4 -> :high
      count when count >= 2 -> :medium
      _ -> :low
    end
  end

  defp estimate_query_urgency(query) do
    urgency_keywords = [
      "urgent",
      "asap",
      "immediately",
      "critical",
      "emergency",
      "quickly",
      "soon"
    ]

    if Enum.any?(urgency_keywords, &String.contains?(String.downcase(query), &1)) do
      :high
    else
      :normal
    end
  end
end
