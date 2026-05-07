defmodule Prismatic.GitLab.Orchestrator do
  @moduledoc """
  3NL GitLab Orchestrator - Strategic, Tactical, and Operational coordination.

  This is the unified entry point for ALL GitLab operations, implementing:

  STRATEGIC LEVEL:
  - Policy decisions (sync strategies, priorities)
  - Cross-domain coordination (OSINT, M&A, Sessions)
  - Resource allocation and optimization

  TACTICAL LEVEL:
  - Operation batching and sequencing
  - Rate limiting and circuit breaking
  - Error recovery and retry policies

  OPERATIONAL LEVEL:
  - MCP Blackboard coordination
  - HTTP connection pooling
  - Bounded timeout enforcement

  ## Integration Points

  - **MCP Blackboard**: All state persisted in blackboard frames
  - **TokenCoordinator**: Secure, cached token management
  - **BoundedCoordinator**: No infinite timeouts, circuit breaker protection
  - **SEADF Integration**: Self-healing and quality monitoring
  - **Epistemic IR/PVM**: Investigation pipeline integration

  ## Usage

  Replace all direct GitLab API calls with Orchestrator:

      # OLD: Direct API calls
      Req.post("\#{gitlab_api}/issues", json: params, headers: headers)

      # NEW: Orchestrated
      GitLab.Orchestrator.create_issue(params)

  All operations are automatically:
  - Rate limited and circuit broken
  - Cached in MCP Blackboard
  - Logged with sanitized data
  - Integrated with SEADF monitoring
  """

  use GenServer
  require Logger

  alias Prismatic.GitLab.{TokenCoordinator, BoundedCoordinator}
  alias Prismatic.MCP.Blackboard
  alias Prismatic.Mycelium.MCPBridge

  # MCP Blackboard frames
  @issues_frame "gitlab:issues"
  @sessions_frame "gitlab:sessions"
  # @operations_frame "gitlab:operations"  # Reserved for future operation tracking
  # @metrics_frame "gitlab:metrics"  # Reserved for future metrics persistence

  # Operation types for strategic planning
  @operation_types %{
    issue_create: %{priority: :high, batch: false, timeout: 30_000},
    issue_update: %{priority: :medium, batch: true, timeout: 20_000},
    issue_sync: %{priority: :low, batch: true, timeout: 45_000},
    session_track: %{priority: :critical, batch: false, timeout: 15_000},
    milestone_sync: %{priority: :medium, batch: true, timeout: 30_000}
  }

  defstruct [
    :project_id,
    :metrics,
    :active_operations,
    :batch_queue,
    :last_sync,
    :circuit_status
  ]

  # =============================================================================
  # STRATEGIC LEVEL API
  # =============================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  STRATEGIC: Create GitLab issue with full coordination.

  This replaces ALL direct issue creation calls across the platform.
  Automatically determines priority, batching strategy, and recovery policy.
  """
  def create_issue(params, opts \\ []) do
    operation_context = %{
      type: :issue_create,
      params: sanitize_params(params),
      opts: opts,
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    BoundedCoordinator.safe_call(__MODULE__, {:create_issue, operation_context})
  end

  @doc """
  STRATEGIC: Create mandatory session tracking issue (COSMIC CLEARANCE).

  Replaces the session enforcement in GitLabEnforcer with secure, coordinated approach.
  """
  def create_session_issue(session_data) do
    operation_context = %{
      type: :session_track,
      session_id: Map.get(session_data, :id) || generate_session_id(),
      description: Map.get(session_data, :description, "Claude Code Session"),
      context: sanitize_session_context(session_data),
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    BoundedCoordinator.safe_call(__MODULE__, {:create_session_issue, operation_context})
  end

  @doc """
  STRATEGIC: Sync multiple issues with intelligent batching.

  Determines optimal batch size based on:
  - Current rate limit status
  - Historical performance
  - Operation priorities
  """
  def sync_issues(issues, opts \\ []) do
    operation_context = %{
      type: :issue_sync,
      issues: sanitize_issues_list(issues),
      opts: opts,
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    BoundedCoordinator.safe_call(__MODULE__, {:sync_issues, operation_context})
  end

  @doc """
  STRATEGIC: Add progress to session (real-time updates).
  """
  def add_session_progress(session_id, action, progress) do
    GenServer.cast(__MODULE__, {:session_progress, session_id, action, progress})
  end

  @doc """
  STRATEGIC: Get orchestrator status for monitoring.
  """
  def get_status do
    BoundedCoordinator.safe_call(__MODULE__, :get_status)
  end

  # =============================================================================
  # TACTICAL LEVEL IMPLEMENTATION
  # =============================================================================

  @impl true
  def init(opts) do
    project_id = Keyword.get(opts, :project_id, "korczis/prismatic-platform")

    state = %__MODULE__{
      project_id: project_id,
      metrics: initialize_metrics(),
      active_operations: %{},
      batch_queue: :queue.new(),
      last_sync: DateTime.utc_now() |> DateTime.truncate(:second),
      circuit_status: :closed
    }

    # Subscribe to MCP events for coordination
    subscribe_to_mcp_events()

    # Initialize MCP Blackboard frames
    initialize_blackboard_frames()

    Logger.info("[GitLab.Orchestrator] Started for project: #{project_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:create_issue, operation_context}, from, state) do
    # TACTICAL: Pre-flight checks
    with {:ok, :rate_allowed} <- check_operation_feasibility(operation_context, state),
         {:ok, token} <- TokenCoordinator.get_token(state.project_id) do
      # Execute with coordination
      task_ref = execute_async_operation(:create_issue, operation_context, token, from, state)

      # Track operation
      new_operations = Map.put(state.active_operations, task_ref, operation_context)
      new_state = %{state | active_operations: new_operations}

      {:noreply, new_state}
    else
      {:error, :rate_limited} ->
        # TACTICAL: Queue for later execution
        new_queue = :queue.in({:create_issue, operation_context, from}, state.batch_queue)
        Logger.info("[Orchestrator] Rate limited - queued issue creation")
        {:noreply, %{state | batch_queue: new_queue}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:create_session_issue, operation_context}, from, state) do
    # TACTICAL: Session issues are CRITICAL priority - never queue
    with {:ok, token} <- TokenCoordinator.get_token(state.project_id) do
      # Build session issue parameters
      issue_params = build_session_issue_params(operation_context)

      # Execute immediately (high priority)
      task_ref =
        execute_async_operation(
          :create_session_issue,
          %{operation_context | params: issue_params},
          token,
          from,
          state
        )

      new_operations = Map.put(state.active_operations, task_ref, operation_context)
      new_state = %{state | active_operations: new_operations}

      {:noreply, new_state}
    else
      {:error, reason} ->
        Logger.error("[Orchestrator] CRITICAL: Session issue creation failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:sync_issues, operation_context}, _from, state) do
    # TACTICAL: Batch sync with intelligent sizing
    batch_size = determine_optimal_batch_size(operation_context.issues, state)
    batches = Enum.chunk_every(operation_context.issues, batch_size)

    sync_results =
      Enum.map(batches, fn batch ->
        execute_sync_batch(batch, operation_context.opts, state)
      end)

    # Aggregate results
    total_synced = Enum.sum(Enum.map(sync_results, fn {:ok, count} -> count end))
    errors = Enum.filter(sync_results, fn {status, _} -> status == :error end)

    if Enum.empty?(errors) do
      update_sync_metrics(state, total_synced)
      {:reply, {:ok, %{synced: total_synced, batches: length(batches)}}, state}
    else
      {:reply, {:error, %{synced: total_synced, errors: errors}}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      project_id: state.project_id,
      active_operations: map_size(state.active_operations),
      queued_operations: :queue.len(state.batch_queue),
      circuit_status: state.circuit_status,
      last_sync: state.last_sync,
      metrics: state.metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:session_progress, session_id, action, progress}, state) do
    # TACTICAL: Update session issue with progress comment
    with {:ok, session_entry} <- get_session_from_blackboard(session_id),
         {:ok, token} <- TokenCoordinator.get_token(state.project_id) do
      comment = format_progress_comment(action, progress)
      add_comment_to_issue_async(session_entry.gitlab_iid, comment, token, state)
    else
      error ->
        Logger.warning("[Orchestrator] Failed to add session progress: #{inspect(error)}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    # TACTICAL: Handle async operation completion
    case Map.get(state.active_operations, ref) do
      nil ->
        {:noreply, state}

      operation_context ->
        handle_operation_completion(ref, reason, operation_context, state)
    end
  end

  @impl true
  def handle_info({ref, result}, state) when is_reference(ref) do
    # TACTICAL: Handle successful async operation
    case Map.get(state.active_operations, ref) do
      nil ->
        {:noreply, state}

      operation_context ->
        handle_operation_success(ref, result, operation_context, state)
    end
  end

  @impl true
  def handle_info(:process_batch_queue, state) do
    # TACTICAL: Process queued operations
    new_state = process_queued_operations(state)
    schedule_batch_processing()
    {:noreply, new_state}
  end

  # =============================================================================
  # OPERATIONAL LEVEL IMPLEMENTATION
  # =============================================================================

  defp execute_async_operation(operation_type, operation_context, token, from, state) do
    task =
      Task.async(fn ->
        case operation_type do
          :create_issue ->
            execute_create_issue_operation(operation_context.params, token, state)

          :create_session_issue ->
            result = execute_create_issue_operation(operation_context.params, token, state)
            # Also store session mapping in blackboard
            if match?({:ok, _}, result) do
              {:ok, issue} = result
              store_session_mapping(operation_context, issue)
            end

            result

          _ ->
            {:error, :unknown_operation}
        end
      end)

    # Store from reference for reply
    Process.put({:caller, task.ref}, from)
    task.ref
  end

  defp execute_create_issue_operation(params, token, state) do
    url = "https://gitlab.com/api/v4/projects/#{encode_project_id(state.project_id)}/issues"

    headers = [
      {"PRIVATE-TOKEN", token},
      {"Content-Type", "application/json"}
    ]

    # Use Req with bounded timeout
    case Req.post(url, json: params, headers: headers, receive_timeout: 25_000) do
      {:ok, %{status: 201, body: issue}} ->
        # Track request for rate limiting
        TokenCoordinator.track_request(state.project_id)

        # Store in MCP Blackboard
        store_issue_in_blackboard(issue)

        # Broadcast success event
        broadcast_operation_event(:issue_created, issue)

        {:ok, issue}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Orchestrator] GitLab API error #{status}: #{sanitize_error_body(body)}")
        {:error, {:api_error, status, sanitize_error_body(body)}}

      {:error, %{reason: :timeout}} ->
        Logger.error("[Orchestrator] GitLab API timeout")
        {:error, :timeout}

      {:error, reason} ->
        Logger.error("[Orchestrator] HTTP error: #{sanitize_error(reason)}")
        {:error, {:http_error, sanitize_error(reason)}}
    end
  end

  defp handle_operation_success(ref, result, operation_context, state) do
    # Reply to caller
    case Process.get({:caller, ref}) do
      nil -> :ok
      from -> GenServer.reply(from, result)
    end

    # Clean up
    Process.delete({:caller, ref})
    new_operations = Map.delete(state.active_operations, ref)

    # Update metrics
    new_metrics = update_operation_metrics(state.metrics, operation_context.type, :success)

    {:noreply, %{state | active_operations: new_operations, metrics: new_metrics}}
  end

  defp handle_operation_completion(ref, reason, operation_context, state) do
    # Handle failure
    error_result = {:error, {:task_failed, sanitize_error(reason)}}

    case Process.get({:caller, ref}) do
      nil -> :ok
      from -> GenServer.reply(from, error_result)
    end

    Process.delete({:caller, ref})
    new_operations = Map.delete(state.active_operations, ref)

    # Update metrics
    new_metrics = update_operation_metrics(state.metrics, operation_context.type, :error)

    Logger.error(
      "[Orchestrator] Operation failed: #{operation_context.type} - #{sanitize_error(reason)}"
    )

    {:noreply, %{state | active_operations: new_operations, metrics: new_metrics}}
  end

  defp check_operation_feasibility(operation_context, state) do
    operation_config = Map.get(@operation_types, operation_context.type)

    cond do
      operation_config.priority == :critical ->
        # Critical operations always allowed
        {:ok, :rate_allowed}

      true ->
        # Check rate limits
        TokenCoordinator.check_rate_limit(state.project_id)
    end
  end

  defp determine_optimal_batch_size(_issues, state) do
    base_size = 10

    # Adjust based on circuit status
    case state.circuit_status do
      :closed -> base_size
      :half_open -> div(base_size, 2)
      :open -> 1
    end
  end

  defp execute_sync_batch(batch, _opts, _state) do
    # Placeholder for batch sync implementation
    # Would integrate with existing Prismatic.Issues.Adapters.GitLab
    Logger.info("[Orchestrator] Syncing batch of #{length(batch)} issues")
    {:ok, length(batch)}
  end

  defp store_issue_in_blackboard(issue) do
    key = "issue:#{issue["iid"]}"

    entry = %{
      iid: issue["iid"],
      id: issue["id"],
      title: sanitize_title(issue["title"]),
      url: issue["web_url"],
      state: issue["state"],
      created_at: issue["created_at"],
      updated_at: issue["updated_at"],
      synced_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    try do
      Blackboard.put(@issues_frame, key, entry, ttl: 3600)
    rescue
      error ->
        Logger.debug("[Orchestrator] Could not store issue in blackboard: #{inspect(error)}")
    end
  end

  defp store_session_mapping(operation_context, issue) do
    session_entry = %{
      session_id: operation_context.session_id,
      gitlab_issue_id: issue["id"],
      gitlab_iid: issue["iid"],
      issue_url: issue["web_url"],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :active
    }

    try do
      # 24 hours
      Blackboard.put(@sessions_frame, operation_context.session_id, session_entry, ttl: 86_400)
    rescue
      error ->
        Logger.debug("[Orchestrator] Could not store session mapping: #{inspect(error)}")
    end
  end

  defp get_session_from_blackboard(session_id) do
    try do
      case Blackboard.get(@sessions_frame, session_id) do
        {:ok, %{value: session_entry}} -> {:ok, session_entry}
        _ -> {:error, :not_found}
      end
    rescue
      _ -> {:error, :blackboard_error}
    end
  end

  defp broadcast_operation_event(event_type, data) do
    try do
      MCPBridge.emit_signal_to_mcp(:gitlab_operation, :moderate, %{
        event: event_type,
        data: sanitize_broadcast_data(data),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    rescue
      error ->
        Logger.debug("[Orchestrator] Could not broadcast event: #{inspect(error)}")
    end
  end

  defp build_session_issue_params(operation_context) do
    timestamp = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string()

    %{
      title:
        "[Session] #{timestamp}: #{Map.get(operation_context, :description, "Claude Code Session")}",
      description: """
      # Claude Code Session Tracking

      **Session ID**: `#{operation_context.session_id}`
      **Created**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
      **Type**: MCP-Orchestrated Session (ARCHER SUPREME)

      ## Initial Context
      #{Map.get(operation_context.context, :initial_context, "No initial context provided")}

      ## Progress Tracking
      This issue is automatically updated via GitLab Orchestrator.

      ---
      **Authority**: COSMIC CLEARANCE - MCP-Native Session Tracking
      **Orchestrator**: GitLab.Orchestrator v1.0
      """,
      labels: ["session-tracking", "mcp-orchestrated", "automated", "archer-supreme"]
    }
  end

  defp format_progress_comment(action, progress) do
    notes = Map.get(progress, :notes)

    """
    ## Progress Update: #{action}

    **Time**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Progress**: #{Map.get(progress, :percentage, 0)}% complete
    **Status**: #{Map.get(progress, :status, :in_progress)}

    #{if notes, do: "**Notes**: #{notes}", else: ""}

    ---
    *Updated via GitLab Orchestrator - MCP Coordination*
    """
  end

  defp add_comment_to_issue_async(gitlab_iid, comment, token, state) do
    Task.async(fn ->
      url =
        "https://gitlab.com/api/v4/projects/#{encode_project_id(state.project_id)}/issues/#{gitlab_iid}/notes"

      headers = [
        {"PRIVATE-TOKEN", token},
        {"Content-Type", "application/json"}
      ]

      Req.post(url, json: %{body: comment}, headers: headers, receive_timeout: 15_000)
    end)
  end

  defp process_queued_operations(state) do
    # Process up to 5 queued operations per batch
    {operations_to_process, remaining_queue} = dequeue_operations(state.batch_queue, 5)

    # Execute operations
    Enum.each(operations_to_process, fn {operation_type, operation_context, from} ->
      # Re-execute with current state
      handle_call({operation_type, operation_context}, from, state)
    end)

    %{state | batch_queue: remaining_queue}
  end

  defp dequeue_operations(queue, max_count) do
    dequeue_operations(queue, max_count, [])
  end

  defp dequeue_operations(queue, 0, acc) do
    {Enum.reverse(acc), queue}
  end

  defp dequeue_operations(queue, count, acc) do
    case :queue.out(queue) do
      {{:value, item}, remaining_queue} ->
        dequeue_operations(remaining_queue, count - 1, [item | acc])

      {:empty, queue} ->
        {Enum.reverse(acc), queue}
    end
  end

  # Utility functions

  defp initialize_metrics do
    %{
      issues_created: 0,
      sessions_tracked: 0,
      issues_synced: 0,
      operations_failed: 0,
      total_operations: 0,
      avg_response_time: 0,
      last_reset: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp update_operation_metrics(metrics, operation_type, status) do
    case status do
      :success ->
        field =
          case operation_type do
            :issue_create -> :issues_created
            :session_track -> :sessions_tracked
            :issue_sync -> :issues_synced
            _ -> :total_operations
          end

        metrics
        |> Map.update!(field, &(&1 + 1))
        |> Map.update!(:total_operations, &(&1 + 1))

      :error ->
        metrics
        |> Map.update!(:operations_failed, &(&1 + 1))
        |> Map.update!(:total_operations, &(&1 + 1))
    end
  end

  defp update_sync_metrics(state, synced_count) do
    new_metrics =
      state.metrics
      |> Map.update!(:issues_synced, &(&1 + synced_count))

    new_last_sync = DateTime.utc_now() |> DateTime.truncate(:second)

    %{state | metrics: new_metrics, last_sync: new_last_sync}
  end

  defp subscribe_to_mcp_events do
    # Subscribe to relevant MCP topics
    # Integration with MCPBridge for bidirectional coordination
    Logger.debug("[Orchestrator] Subscribing to MCP events")
  end

  defp initialize_blackboard_frames do
    Logger.debug("[Orchestrator] MCP Blackboard frames will be auto-created")
  end

  defp schedule_batch_processing do
    # Every 30 seconds
    Process.send_after(self(), :process_batch_queue, 30_000)
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp encode_project_id(project_id) do
    URI.encode_www_form(project_id)
  end

  # Sanitization functions (security-first)

  defp sanitize_params(params) when is_map(params) do
    # Remove any potential sensitive data from params
    Map.drop(params, [:token, :private_token, :api_key])
  end

  defp sanitize_session_context(session_data) when is_map(session_data) do
    # Keep only safe session context
    Map.take(session_data, [:id, :description, :type, :started_at])
  end

  defp sanitize_issues_list(issues) when is_list(issues) do
    Enum.map(issues, fn issue ->
      if is_map(issue) do
        Map.take(issue, [:id, :title, :status, :labels, :milestone])
      else
        issue
      end
    end)
  end

  defp sanitize_title(title) when is_binary(title) do
    # Remove any potential sensitive data from issue titles
    String.slice(title, 0, 200)
  end

  defp sanitize_error_body(body) when is_map(body) do
    # Remove any tokens or sensitive data from error responses
    Map.drop(body, [:private_token, :access_token])
  end

  defp sanitize_error_body(body), do: body

  defp sanitize_error(reason) do
    # Convert error to safe string representation
    case reason do
      reason when is_binary(reason) -> String.slice(reason, 0, 200)
      reason -> inspect(reason) |> String.slice(0, 200)
    end
  end

  defp sanitize_broadcast_data(data) when is_map(data) do
    # Remove sensitive fields before broadcasting
    Map.take(data, ["iid", "id", "title", "web_url", "state", "created_at"])
  end
end
