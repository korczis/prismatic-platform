defmodule PrismaticWeb.Demo.EndToEndStreamingLive do
  @moduledoc """
  End-to-End Streaming Demo: LLM → Agent → Society → Blackboard → UI

  This LiveView demonstrates the complete integration pipeline from
  LLM responses through agent coordination, society orchestration,
  blackboard memory integration, and real-time UI streaming.

  ## Demo Flow

  1. **LLM Input** - User submits prompt to LLM
  2. **LLM Analysis** - AI analyzes prompt for actionable tasks
  3. **Society Delegation** - Tasks delegated to appropriate societies
  4. **Blackboard Integration** - All activities recorded in shared memory
  5. **Real-time UI** - Live updates streamed to user interface
  6. **Agent Coordination** - Agents coordinate through blackboard
  7. **Results Integration** - Society results integrated back to LLM context

  This demonstrates production-ready streaming capabilities across
  all major platform components.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.LLM.SocietyBridge
  alias Prismatic.Societies.BlackboardBridge
  alias Prismatic.Societies.Orchestrator
  alias PrismaticClaude.Blackboard

  require Logger

  # LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all relevant event streams
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_streaming")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_events")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "demo_workflow")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_society_stream")

      # Subscribe to blackboard events
      SocietyBridge.subscribe_to_society_events()
      BlackboardBridge.subscribe_to_society_events()

      Logger.info("End-to-End Streaming Demo: Connected and subscribed to all event streams")
    end

    socket =
      socket
      |> assign_initial_state()
      |> load_demo_examples()

    {:ok, socket}
  end

  # Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_demo", %{"prompt" => prompt}, socket) do
    if String.trim(prompt) == "" do
      socket = put_flash(socket, :error, "Please enter a prompt to start the demo")
      {:noreply, socket}
    else
      start_end_to_end_demo(socket, prompt)
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_demo", _params, socket) do
    socket =
      socket
      |> assign(:demo_state, :idle)
      |> assign(:current_prompt, "")
      |> assign(:llm_analysis, nil)
      |> assign(:society_tasks, [])
      |> assign(:blackboard_entries, [])
      |> assign(:streaming_chunks, [])
      |> assign(:demo_id, nil)
      |> assign(:final_result, nil)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_example", %{"example" => example_key}, socket) do
    example_prompt = get_example_prompt(example_key)
    socket = assign(socket, :current_prompt, example_prompt)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("get_blackboard_status", _params, socket) do
    case Blackboard.health_check() do
      status when is_map(status) ->
        socket = assign(socket, :blackboard_status, status)
        {:noreply, socket}

      _error ->
        socket = put_flash(socket, :error, "Could not retrieve Blackboard status")
        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("get_society_status", _params, socket) do
    stats = Orchestrator.stats()
    socket = assign(socket, :society_stats, stats)
    {:noreply, socket}
  end

  # PubSub Event Handlers

  @impl true
  def handle_info({:llm_chunk, chunk}, socket) do
    # Add LLM streaming chunk
    chunks =
      socket.assigns.streaming_chunks ++
        [
          %{
            type: :llm_chunk,
            content: chunk,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }
        ]

    socket = assign(socket, :streaming_chunks, chunks)
    {:noreply, socket}
  end

  def handle_info({:task_started, %{task_id: task_id, society_type: society_type}}, socket) do
    # Add society task to tracking
    task = %{
      id: task_id,
      society_type: society_type,
      status: :started,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    tasks = socket.assigns.society_tasks ++ [task]
    socket = assign(socket, :society_tasks, tasks)

    # Add to activity stream
    chunks =
      socket.assigns.streaming_chunks ++
        [
          %{
            type: :society_task_started,
            content: "#{society_type} task started: #{task_id}",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            task_id: task_id
          }
        ]

    socket =
      socket
      |> assign(:streaming_chunks, chunks)
      |> assign(:demo_state, :societies_working)

    {:noreply, socket}
  end

  def handle_info({:task_completed, %{task_id: task_id, result: result, quality_score: quality}}, socket) do
    # Update society task status
    tasks =
      Enum.map(socket.assigns.society_tasks, fn task ->
        if task.id == task_id do
          %{
            task
            | status: :completed,
              result: result,
              quality_score: quality,
              completed_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        else
          task
        end
      end)

    socket = assign(socket, :society_tasks, tasks)

    # Add completion to stream
    chunks =
      socket.assigns.streaming_chunks ++
        [
          %{
            type: :society_task_completed,
            content: "Task completed with quality score: #{Float.round(quality, 2)}",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            task_id: task_id,
            result: result
          }
        ]

    socket = assign(socket, :streaming_chunks, chunks)

    # Check if all tasks are completed
    all_completed = Enum.all?(tasks, &(&1.status == :completed))

    socket =
      if all_completed do
        complete_demo(socket, tasks)
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_info({:demo_started, %{demo_id: demo_id, llm_analysis: analysis}}, socket) do
    socket =
      socket
      |> assign(:demo_id, demo_id)
      |> assign(:llm_analysis, analysis)
      |> assign(:demo_state, :llm_analysis_complete)

    {:noreply, socket}
  end

  def handle_info({:blackboard_entry, entry}, socket) do
    entries = socket.assigns.blackboard_entries ++ [entry]
    socket = assign(socket, :blackboard_entries, entries)
    {:noreply, socket}
  end

  # Catch-all for other PubSub messages
  def handle_info(message, socket) do
    Logger.debug("End-to-End Demo: Received unhandled message: #{inspect(message)}")
    {:noreply, socket}
  end

  # Private Functions

  defp assign_initial_state(socket) do
    socket
    |> assign(:page_title, "End-to-End Streaming Demo")
    |> assign(:demo_state, :idle)
    |> assign(:current_prompt, "")
    |> assign(:llm_analysis, nil)
    |> assign(:society_tasks, [])
    |> assign(:blackboard_entries, [])
    |> assign(:streaming_chunks, [])
    |> assign(:demo_id, nil)
    |> assign(:final_result, nil)
    |> assign(:examples, [])
    |> assign(:blackboard_status, nil)
    |> assign(:society_stats, %{})
    |> assign(:show_technical_details, false)
    |> assign(:demo_performance, %{
      start_time: nil,
      llm_analysis_time: nil,
      society_delegation_time: nil,
      completion_time: nil
    })
  end

  defp load_demo_examples(socket) do
    examples = [
      %{
        key: "user_auth",
        title: "User Authentication System",
        prompt:
          "Implement a comprehensive user authentication system with JWT tokens, password reset, and multi-factor authentication. Include proper error handling and security best practices."
      },
      %{
        key: "api_design",
        title: "RESTful API Design",
        prompt:
          "Design and implement a RESTful API for a task management system. Include CRUD operations, pagination, filtering, and comprehensive API documentation."
      },
      %{
        key: "data_pipeline",
        title: "Data Processing Pipeline",
        prompt:
          "Create a real-time data processing pipeline that ingests user events, processes them through multiple stages, and stores results in both SQL and NoSQL databases."
      },
      %{
        key: "microservices",
        title: "Microservices Architecture",
        prompt:
          "Design a microservices architecture for an e-commerce platform. Include service discovery, API gateway, distributed tracing, and fault tolerance patterns."
      }
    ]

    assign(socket, :examples, examples)
  end

  defp start_end_to_end_demo(socket, prompt) do
    Logger.info("Starting End-to-End Demo with prompt: #{String.slice(prompt, 0, 100)}...")

    demo_id = "e2e_demo_#{System.unique_integer([:positive])}"

    socket =
      socket
      |> assign(:demo_state, :starting)
      |> assign(:current_prompt, prompt)
      |> assign(:demo_id, demo_id)
      |> assign(
        :demo_performance,
        Map.put(socket.assigns.demo_performance, :start_time, DateTime.truncate(DateTime.utc_now(), :second))
      )

    # Step 1: Create initial streaming chunk
    initial_chunk = %{
      type: :demo_start,
      content: "🚀 Starting End-to-End Demo: #{demo_id}",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    socket = assign(socket, :streaming_chunks, [initial_chunk])

    # Step 2: Start LLM analysis and society delegation
    Task.start(fn ->
      execute_demo_workflow(demo_id, prompt)
    end)

    socket = assign(socket, :demo_state, :llm_processing)

    {:noreply, socket}
  end

  defp execute_demo_workflow(demo_id, prompt) do
    Logger.info("Executing demo workflow: #{demo_id}")

    try do
      # Step 1: LLM Analysis and Society Delegation
      case SocietyBridge.create_demo_workflow(prompt) do
        {:ok, workflow_result} ->
          # Broadcast LLM analysis complete
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "demo_workflow",
            {:demo_started,
             %{
               demo_id: demo_id,
               llm_analysis: workflow_result.llm_analysis,
               task_id: workflow_result.task_id
             }}
          )

          # Step 2: Monitor society task progression
          monitor_society_task(workflow_result.task_id, demo_id)

        {:error, reason} ->
          Logger.error("Demo workflow failed: #{inspect(reason)}")

          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "demo_workflow",
            {:demo_failed, %{demo_id: demo_id, reason: reason}}
          )
      end
    rescue
      error ->
        Logger.error("Demo workflow exception: #{inspect(error)}")

        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "demo_workflow",
          {:demo_failed, %{demo_id: demo_id, reason: Exception.message(error)}}
        )
    end
  end

  defp monitor_society_task(task_id, demo_id) do
    # Wait for task completion with timeout
    receive do
      {:task_completed, %{task_id: ^task_id}} ->
        Logger.info("Demo #{demo_id}: Society task #{task_id} completed")
    after
      # 30 second timeout
      30_000 ->
        Logger.warning("Demo #{demo_id}: Society task #{task_id} timed out")
    end
  end

  defp complete_demo(socket, completed_tasks) do
    completion_time = DateTime.truncate(DateTime.utc_now(), :second)

    performance = Map.put(socket.assigns.demo_performance, :completion_time, completion_time)

    # Calculate total duration
    total_duration =
      if performance.start_time do
        DateTime.diff(completion_time, performance.start_time, :millisecond)
      else
        0
      end

    final_result = %{
      demo_id: socket.assigns.demo_id,
      status: :completed,
      total_duration_ms: total_duration,
      completed_tasks: length(completed_tasks),
      average_quality: calculate_average_quality(completed_tasks),
      blackboard_entries: length(socket.assigns.blackboard_entries),
      streaming_chunks: length(socket.assigns.streaming_chunks)
    }

    # Add completion chunk
    completion_chunk = %{
      type: :demo_completed,
      content: "✅ Demo completed in #{total_duration}ms with #{length(completed_tasks)} tasks",
      timestamp: completion_time,
      final_result: final_result
    }

    chunks = socket.assigns.streaming_chunks ++ [completion_chunk]

    socket
    |> assign(:demo_state, :completed)
    |> assign(:final_result, final_result)
    |> assign(:streaming_chunks, chunks)
    |> assign(:demo_performance, performance)
  end

  defp get_example_prompt(example_key) do
    case example_key do
      "user_auth" ->
        "Implement a comprehensive user authentication system with JWT tokens, password reset, and multi-factor authentication. Include proper error handling and security best practices."

      "api_design" ->
        "Design and implement a RESTful API for a task management system. Include CRUD operations, pagination, filtering, and comprehensive API documentation."

      "data_pipeline" ->
        "Create a real-time data processing pipeline that ingests user events, processes them through multiple stages, and stores results in both SQL and NoSQL databases."

      "microservices" ->
        "Design a microservices architecture for an e-commerce platform. Include service discovery, API gateway, distributed tracing, and fault tolerance patterns."

      _ ->
        "Create a simple web application with user management and basic CRUD operations."
    end
  end

  defp calculate_average_quality(tasks) do
    qualities = Enum.map(tasks, &Map.get(&1, :quality_score, 0.5))

    if length(qualities) > 0 do
      Enum.sum(qualities) / length(qualities)
    else
      0.5
    end
  end

  defp format_duration(nil), do: "N/A"

  defp format_duration(duration_ms) when is_integer(duration_ms) do
    cond do
      duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms < 60_000 -> "#{Float.round(duration_ms / 1000, 1)}s"
      true -> "#{Float.round(duration_ms / 60_000, 1)}m"
    end
  end

  defp demo_state_class(:idle), do: "text-gray-600"
  defp demo_state_class(:starting), do: "text-blue-600"
  defp demo_state_class(:llm_processing), do: "text-yellow-600"
  defp demo_state_class(:llm_analysis_complete), do: "text-indigo-600"
  defp demo_state_class(:societies_working), do: "text-purple-600"
  defp demo_state_class(:completed), do: "text-green-600"
  defp demo_state_class(_), do: "text-gray-600"

  defp demo_state_label(:idle), do: "Ready"
  defp demo_state_label(:starting), do: "Starting Demo"
  defp demo_state_label(:llm_processing), do: "LLM Processing"
  defp demo_state_label(:llm_analysis_complete), do: "Analysis Complete"
  defp demo_state_label(:societies_working), do: "Societies Working"
  defp demo_state_label(:completed), do: "Demo Complete"
  defp demo_state_label(_), do: "Unknown"

  defp chunk_type_icon(:demo_start), do: "🚀"
  defp chunk_type_icon(:llm_chunk), do: "🧠"
  defp chunk_type_icon(:society_task_started), do: "⚙️"
  defp chunk_type_icon(:society_task_completed), do: "✅"
  defp chunk_type_icon(:demo_completed), do: "🎉"
  defp chunk_type_icon(_), do: "📝"

  defp chunk_type_class(:demo_start), do: "text-blue-600"
  defp chunk_type_class(:llm_chunk), do: "text-indigo-600"
  defp chunk_type_class(:society_task_started), do: "text-yellow-600"
  defp chunk_type_class(:society_task_completed), do: "text-green-600"
  defp chunk_type_class(:demo_completed), do: "text-green-700 font-bold"
  defp chunk_type_class(_), do: "text-gray-600"

  defp task_status_class(:started), do: "bg-yellow-100 text-yellow-800 border-yellow-200"
  defp task_status_class(:completed), do: "bg-green-100 text-green-800 border-green-200"
  defp task_status_class(_), do: "bg-gray-100 text-gray-800 border-gray-200"

  defp quality_score_class(score) when score >= 0.8, do: "text-green-600"
  defp quality_score_class(score) when score >= 0.6, do: "text-yellow-600"
  defp quality_score_class(_), do: "text-red-600"
end
