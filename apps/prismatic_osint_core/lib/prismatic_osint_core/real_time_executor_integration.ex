defmodule PrismaticOsintCore.RealTimeExecutorIntegration do
  @moduledoc """
  Real-time synchronization integration for OSINT tool execution.

  This module provides hooks and integrations that automatically broadcast
  real-time events during tool execution, enabling live UI updates and
  cross-session synchronization without manual intervention.

  ## Features

  - **Automatic Progress Broadcasting**: Tool execution progress automatically broadcast
  - **Completion Event Handling**: Tool completion events with results broadcast
  - **Error Event Propagation**: Error events broadcast for real-time error handling
  - **Performance Monitoring**: Execution performance metrics in real-time
  - **Investigation Coordination**: Automatic investigation state updates

  ## Integration

  This module integrates with:
  - `PrismaticOsintCore.ToolExecutor` - Core tool execution engine
  - `PrismaticOsintCore.RealTimeSync` - Real-time synchronization system
  - `PrismaticOsintCore.ToolRunStore` - Tool run persistence
  - Phoenix.PubSub - Real-time message distribution

  ## Automatic Integration

  The integration is automatically enabled when both modules are present:

      # Tool execution automatically triggers real-time events
      {:ok, run_id} = ToolExecutor.execute_tool("czech-ares", %{query: "Navigara"})

      # Real-time events are automatically broadcast:
      # - Tool execution started
      # - Progress updates (if supported by tool)
      # - Completion or error events
      # - Performance metrics

  ## Event Types

  ### Tool Execution Events

  - `:tool_execution_started` - Tool execution begins
  - `:tool_progress_update` - Progress update during execution
  - `:tool_execution_completed` - Tool execution completes successfully
  - `:tool_execution_failed` - Tool execution fails with error
  - `:tool_execution_timeout` - Tool execution times out

  ### Investigation Events

  - `:investigation_tool_added` - Tool added to investigation
  - `:investigation_progress_update` - Investigation progress update
  - `:investigation_findings_updated` - New findings added to investigation

  ### Performance Events

  - `:execution_performance_metric` - Performance metrics collected
  - `:rate_limit_event` - Rate limiting events
  - `:circuit_breaker_event` - Circuit breaker state changes

  ## Configuration

      config :prismatic_osint_core, :real_time_integration,
        enabled: true,
        broadcast_progress: true,
        broadcast_performance: true,
        progress_interval: 500  # milliseconds
  """

  alias Phoenix.PubSub
  alias PrismaticOsintCore.{RealTimeSync, ToolRunStore}
  require Logger

  @pubsub PrismaticWeb.PubSub

  ## Integration Hooks

  @doc """
  Hook called when tool execution starts.

  Automatically broadcasts tool execution start event and initializes
  real-time tracking for the execution.

  ## Parameters

  - `run_id` - Tool run UUID
  - `tool_slug` - Tool identifier
  - `input` - Tool input parameters
  - `opts` - Execution options

  ## Returns

  `:ok` on successful broadcast.
  """
  @spec on_execution_start(String.t(), String.t(), map(), keyword()) :: :ok
  def on_execution_start(run_id, tool_slug, input, opts \\ []) do
    if enabled?() do
      # Store execution start in real-time tracking
      _execution_start_data = %{
        run_id: run_id,
        tool_slug: tool_slug,
        input: sanitize_input(input),
        started_at: DateTime.utc_now(),
        user_id: Keyword.get(opts, :user_id),
        investigation_id: Keyword.get(opts, :investigation_id)
      }

      # Broadcast start event
      start_event = %{
        event: :tool_execution_started,
        run_id: run_id,
        tool_slug: tool_slug,
        input: sanitize_input(input),
        timestamp: DateTime.utc_now(),
        metadata: %{
          user_id: Keyword.get(opts, :user_id),
          investigation_id: Keyword.get(opts, :investigation_id)
        }
      }

      broadcast_execution_event(tool_slug, start_event)

      # Update investigation if specified
      if investigation_id = Keyword.get(opts, :investigation_id) do
        update_investigation_progress(investigation_id, :tool_started, %{
          run_id: run_id,
          tool_slug: tool_slug
        })
      end

      Logger.debug(
        "[RealTimeExecutorIntegration] Tool execution started: #{tool_slug} (#{run_id})"
      )
    end

    :ok
  end

  @doc """
  Hook called during tool execution to report progress.

  Automatically broadcasts progress updates to subscribed clients.

  ## Parameters

  - `run_id` - Tool run UUID
  - `progress_data` - Progress information:
    - `:stage` - Current execution stage
    - `:progress` - Progress percentage (0-100)
    - `:message` - Human-readable progress message
    - `:metadata` - Additional progress metadata
  """
  @spec on_execution_progress(String.t(), map()) :: :ok
  def on_execution_progress(run_id, progress_data) do
    if enabled?() and broadcast_progress?() do
      # Use the RealTimeSync module for progress broadcasting
      RealTimeSync.broadcast_tool_progress(run_id, progress_data)

      Logger.debug(
        "[RealTimeExecutorIntegration] Progress update: #{run_id} - #{progress_data[:progress] || 0}%"
      )
    end

    :ok
  end

  @doc """
  Hook called when tool execution completes successfully.

  Broadcasts completion event with results and performance metrics.
  """
  @spec on_execution_completion(String.t(), map()) :: :ok
  def on_execution_completion(run_id, completion_data) do
    if enabled?() do
      # Get execution context from run store
      case ToolRunStore.get_run(run_id) do
        {:ok, run} ->
          # Calculate execution time
          execution_time =
            if run.started_at and run.completed_at do
              DateTime.diff(run.completed_at, run.started_at, :millisecond)
            else
              nil
            end

          _completion_event = %{
            event: :tool_execution_completed,
            run_id: run_id,
            tool_slug: run.tool_slug,
            status: run.status,
            result_count: count_results(run.result),
            execution_time: execution_time,
            timestamp: run.completed_at || DateTime.utc_now(),
            metadata: completion_data
          }

          # Use RealTimeSync for completion broadcasting
          RealTimeSync.broadcast_tool_completion(run_id, completion_data)

          # Update investigation if applicable
          if investigation_id = get_in(run, [:metadata, :investigation_id]) do
            update_investigation_progress(investigation_id, :tool_completed, %{
              run_id: run_id,
              tool_slug: run.tool_slug,
              result_count: count_results(run.result)
            })
          end

          # Broadcast performance metrics if enabled
          if broadcast_performance?() and execution_time do
            broadcast_performance_metric(run.tool_slug, %{
              execution_time: execution_time,
              result_count: count_results(run.result),
              success: true
            })
          end

          Logger.debug(
            "[RealTimeExecutorIntegration] Tool execution completed: #{run.tool_slug} (#{run_id})"
          )

        {:error, reason} ->
          Logger.warning(
            "[RealTimeExecutorIntegration] Cannot find run for completion: #{run_id} - #{reason}"
          )
      end
    end

    :ok
  end

  @doc """
  Hook called when tool execution fails.

  Broadcasts failure event with error information for debugging and monitoring.
  """
  @spec on_execution_failure(String.t(), term()) :: :ok
  def on_execution_failure(run_id, error_reason) do
    if enabled?() do
      case ToolRunStore.get_run(run_id) do
        {:ok, run} ->
          failure_event = %{
            event: :tool_execution_failed,
            run_id: run_id,
            tool_slug: run.tool_slug,
            error: sanitize_error(error_reason),
            timestamp: DateTime.utc_now()
          }

          broadcast_execution_event(run.tool_slug, failure_event)

          # Update investigation if applicable
          if investigation_id = get_in(run, [:metadata, :investigation_id]) do
            update_investigation_progress(investigation_id, :tool_failed, %{
              run_id: run_id,
              tool_slug: run.tool_slug,
              error: sanitize_error(error_reason)
            })
          end

          # Broadcast performance metrics
          if broadcast_performance?() do
            broadcast_performance_metric(run.tool_slug, %{
              success: false,
              error: sanitize_error(error_reason)
            })
          end

          Logger.warning(
            "[RealTimeExecutorIntegration] Tool execution failed: #{run.tool_slug} (#{run_id}) - #{inspect(error_reason)}"
          )

        {:error, reason} ->
          Logger.warning(
            "[RealTimeExecutorIntegration] Cannot find run for failure: #{run_id} - #{reason}"
          )
      end
    end

    :ok
  end

  @doc """
  Hook called when tool execution times out.

  Broadcasts timeout event for monitoring and investigation coordination.
  """
  @spec on_execution_timeout(String.t(), non_neg_integer()) :: :ok
  def on_execution_timeout(run_id, timeout_ms) do
    if enabled?() do
      case ToolRunStore.get_run(run_id) do
        {:ok, run} ->
          timeout_event = %{
            event: :tool_execution_timeout,
            run_id: run_id,
            tool_slug: run.tool_slug,
            timeout_ms: timeout_ms,
            timestamp: DateTime.utc_now()
          }

          broadcast_execution_event(run.tool_slug, timeout_event)

          Logger.warning(
            "[RealTimeExecutorIntegration] Tool execution timeout: #{run.tool_slug} (#{run_id}) after #{timeout_ms}ms"
          )

        {:error, reason} ->
          Logger.warning(
            "[RealTimeExecutorIntegration] Cannot find run for timeout: #{run_id} - #{reason}"
          )
      end
    end

    :ok
  end

  @doc """
  Hook called when rate limiting occurs.

  Broadcasts rate limiting events for monitoring and user feedback.
  """
  @spec on_rate_limit_hit(String.t(), map()) :: :ok
  def on_rate_limit_hit(tool_slug, rate_limit_info) do
    if enabled?() do
      rate_limit_event = %{
        event: :rate_limit_hit,
        tool_slug: tool_slug,
        rate_limit_info: rate_limit_info,
        timestamp: DateTime.utc_now()
      }

      # Broadcast to tool-specific and global topics
      topics = [
        "osint:tool:execution:#{tool_slug}",
        "osint:tool:execution:global",
        "osint:rate_limits"
      ]

      for topic <- topics do
        PubSub.broadcast(@pubsub, topic, {:rate_limit_hit, rate_limit_event})
      end

      Logger.debug("[RealTimeExecutorIntegration] Rate limit hit: #{tool_slug}")
    end

    :ok
  end

  @doc """
  Hook called when circuit breaker state changes.

  Broadcasts circuit breaker events for system monitoring and failover coordination.
  """
  @spec on_circuit_breaker_event(String.t(), atom(), map()) :: :ok
  def on_circuit_breaker_event(tool_slug, state, circuit_info) do
    if enabled?() do
      circuit_event = %{
        event: :circuit_breaker_state_change,
        tool_slug: tool_slug,
        # :open, :closed, :half_open
        state: state,
        circuit_info: circuit_info,
        timestamp: DateTime.utc_now()
      }

      # Broadcast to monitoring topics
      topics = [
        "osint:tool:execution:#{tool_slug}",
        "osint:tool:execution:global",
        "osint:circuit_breakers"
      ]

      for topic <- topics do
        PubSub.broadcast(@pubsub, topic, {:circuit_breaker_event, circuit_event})
      end

      Logger.info("[RealTimeExecutorIntegration] Circuit breaker #{state}: #{tool_slug}")
    end

    :ok
  end

  ## Investigation Integration

  @doc """
  Update investigation progress based on tool execution events.

  Coordinates investigation state across multiple tool executions.
  """
  @spec update_investigation_progress(String.t(), atom(), map()) :: :ok
  def update_investigation_progress(investigation_id, event_type, event_data) do
    if enabled?() do
      progress_update = %{
        event_type: event_type,
        event_data: event_data,
        timestamp: DateTime.utc_now(),
        investigation_id: investigation_id
      }

      RealTimeSync.sync_investigation_state(investigation_id, %{
        last_tool_event: progress_update,
        updated_at: DateTime.utc_now()
      })
    end

    :ok
  end

  ## Performance Monitoring

  @doc """
  Broadcast performance metrics for tool execution monitoring.
  """
  @spec broadcast_performance_metric(String.t(), map()) :: :ok
  def broadcast_performance_metric(tool_slug, metrics) do
    if enabled?() and broadcast_performance?() do
      performance_event = %{
        event: :execution_performance_metric,
        tool_slug: tool_slug,
        metrics: metrics,
        timestamp: DateTime.utc_now()
      }

      PubSub.broadcast(@pubsub, "osint:performance", {:performance_metric, performance_event})

      Logger.debug(
        "[RealTimeExecutorIntegration] Performance metric: #{tool_slug} - #{inspect(metrics)}"
      )
    end

    :ok
  end

  ## Configuration and Utilities

  @doc """
  Check if real-time integration is enabled.
  """
  @spec enabled?() :: boolean()
  def enabled? do
    Application.get_env(:prismatic_osint_core, :real_time_integration, %{})
    |> ensure_map()
    |> Map.get(:enabled, true)
  end

  @doc """
  Check if progress broadcasting is enabled.
  """
  @spec broadcast_progress?() :: boolean()
  def broadcast_progress? do
    Application.get_env(:prismatic_osint_core, :real_time_integration, %{})
    |> ensure_map()
    |> Map.get(:broadcast_progress, true)
  end

  @doc """
  Check if performance broadcasting is enabled.
  """
  @spec broadcast_performance?() :: boolean()
  def broadcast_performance? do
    Application.get_env(:prismatic_osint_core, :real_time_integration, %{})
    |> ensure_map()
    |> Map.get(:broadcast_performance, true)
  end

  ## Private Functions

  # Ensure config is a map (convert keyword list if needed)
  defp ensure_map(config) when is_list(config), do: Enum.into(config, %{})
  defp ensure_map(config) when is_map(config), do: config

  defp broadcast_execution_event(tool_slug, event) do
    topics = [
      "osint:run:#{event.run_id}",
      "osint:tool:execution:#{tool_slug}",
      "osint:tool:execution:global"
    ]

    event_key =
      case event.event do
        :tool_execution_started -> :tool_execution_started
        :tool_execution_completed -> :tool_completion
        :tool_execution_failed -> :tool_failure
        :tool_execution_timeout -> :tool_timeout
        _ -> :tool_event
      end

    for topic <- topics do
      PubSub.broadcast(@pubsub, topic, {event_key, event})
    end
  end

  defp sanitize_input(input) when is_map(input) do
    # Remove potentially sensitive information from input
    sensitive_keys = [:password, :api_key, :token, :secret, :auth]

    Enum.reduce(sensitive_keys, input, fn key, acc ->
      case Map.get(acc, key) do
        nil -> acc
        _value -> Map.put(acc, key, "[REDACTED]")
      end
    end)
  end

  defp sanitize_input(input), do: input

  defp sanitize_error(error) when is_binary(error) do
    # Sanitize error messages to avoid exposing sensitive information
    error
    |> String.replace(~r/api[_\-]?key[:\s=]+\w+/i, "api_key=[REDACTED]")
    |> String.replace(~r/password[:\s=]+\w+/i, "password=[REDACTED]")
    |> String.replace(~r/token[:\s=]+\w+/i, "token=[REDACTED]")
  end

  defp sanitize_error(error), do: inspect(error)

  defp count_results(nil), do: 0
  defp count_results(result) when is_list(result), do: length(result)
  defp count_results(_result), do: 1
end
