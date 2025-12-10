defmodule Prismatic.Healing.HealthIntegration do
  @moduledoc """
  Integration module between the warning aggregation system and health monitoring.

  This module:
  - Monitors health status changes and triggers warnings
  - Integrates warning-based self-healing with system health metrics
  - Provides health status updates based on warning patterns
  - Enables proactive self-healing based on health degradation trends
  """

  use GenServer
  require Logger

  alias Prismatic.Health
  alias Prismatic.Healing.WarningAggregator

  # 30 seconds
  @health_check_interval 30_000
  # Consecutive degraded checks before triggering healing
  @health_degradation_threshold 3

  defstruct [
    :health_history,
    :consecutive_degraded,
    :last_health_check,
    :health_trend
  ]

  # Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Manually trigger a health check and potentially healing.
  """
  def trigger_health_check do
    GenServer.cast(__MODULE__, :perform_health_check)
  end

  @doc """
  Get current health trends and warning correlation.
  """
  def get_health_trends do
    GenServer.call(__MODULE__, :get_health_trends)
  end

  @doc """
  Update component health status (called by self-healing systems).
  """
  def update_component_status(component, status, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:update_component_status, component, status, metadata})
  end

  @doc """
  Force trigger healing based on health degradation.
  """
  def trigger_health_healing(reason, health_data) do
    GenServer.cast(__MODULE__, {:trigger_health_healing, reason, health_data})
  end

  # GenServer implementation

  @impl GenServer
  def init(opts) do
    health_check_interval = Keyword.get(opts, :health_check_interval, @health_check_interval)

    state = %__MODULE__{
      health_history: [],
      consecutive_degraded: 0,
      last_health_check: nil,
      health_trend: :stable
    }

    # Schedule periodic health checks
    Process.send_after(self(), :health_check, health_check_interval)

    Logger.info("[HealthIntegration] Started with health checks every #{health_check_interval}ms")

    {:ok, state}
  end

  @impl GenServer
  def handle_cast(:perform_health_check, state) do
    new_state = perform_health_check_logic(state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:update_component_status, component, status, metadata}, state) do
    Logger.info("[HealthIntegration] Component #{component} status updated: #{status}")

    # Store component status update
    component_update = %{
      component: component,
      status: status,
      metadata: metadata,
      timestamp: System.system_time(:millisecond)
    }

    # Update health history with component-specific data
    updated_history = [component_update | state.health_history] |> Enum.take(50)

    # Analyze if this status change indicates degradation
    if status in [:healing, :degraded, :error] do
      Logger.warning("[HealthIntegration] Component #{component} in concerning state: #{status}")

      # Trigger warning capture
      WarningAggregator.capture_warning(
        :warning,
        "Health component #{component} status degraded to #{status}",
        %{
          component: component,
          status: status,
          metadata: metadata,
          module: __MODULE__
        }
      )
    end

    {:noreply, %{state | health_history: updated_history}}
  end

  @impl GenServer
  def handle_cast({:trigger_health_healing, reason, health_data}, state) do
    Logger.warning("[HealthIntegration] Triggering health-based healing: #{reason}")

    # Analyze health data for specific healing actions
    healing_actions = analyze_health_for_healing(health_data, reason)

    # Execute healing actions
    Enum.each(healing_actions, &execute_health_healing_action/1)

    # Update health trend
    new_trend = determine_health_trend(state.health_history, health_data)

    {:noreply, %{state | health_trend: new_trend}}
  end

  @impl GenServer
  def handle_call(:get_health_trends, _from, state) do
    trends = %{
      current_trend: state.health_trend,
      consecutive_degraded: state.consecutive_degraded,
      last_health_check: state.last_health_check,
      recent_history: Enum.take(state.health_history, 10),
      warning_correlation: correlate_warnings_with_health()
    }

    {:reply, trends, state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    new_state = perform_health_check_logic(state)

    # Schedule next health check
    Process.send_after(self(), :health_check, @health_check_interval)

    {:noreply, new_state}
  end

  # Private functions

  defp perform_health_check_logic(state) do
    # Perform comprehensive health check
    health_result = Health.check()
    timestamp = System.system_time(:millisecond)

    Logger.info("[HealthIntegration] Health check: #{health_result.status}")

    # Analyze health status
    {new_consecutive_degraded, health_trend} =
      analyze_health_status(
        health_result.status,
        state.consecutive_degraded,
        state.health_history
      )

    # Check if we need to trigger health-based healing
    final_consecutive_degraded =
      if new_consecutive_degraded >= @health_degradation_threshold do
        Logger.warning(
          "[HealthIntegration] #{@health_degradation_threshold} consecutive degraded health checks - triggering healing"
        )

        trigger_health_healing_internal(health_result, "consecutive_health_degradation")

        # Reset counter after triggering healing
        0
      else
        new_consecutive_degraded
      end

    # Update health history
    health_entry = %{
      status: health_result.status,
      timestamp: timestamp,
      components: health_result.components,
      checked_at: health_result.checked_at
    }

    updated_history = [health_entry | state.health_history] |> Enum.take(100)

    %{
      state
      | health_history: updated_history,
        consecutive_degraded: final_consecutive_degraded,
        last_health_check: timestamp,
        health_trend: health_trend
    }
  end

  defp analyze_health_status(current_status, consecutive_degraded, _history) do
    new_consecutive_degraded =
      case current_status do
        "degraded" -> consecutive_degraded + 1
        # Down counts as 2
        "down" -> consecutive_degraded + 2
        # Reset on healthy status
        "ok" -> 0
        _ -> consecutive_degraded
      end

    health_trend =
      cond do
        current_status == "down" -> :critical
        new_consecutive_degraded >= 2 -> :degrading
        new_consecutive_degraded == 0 -> :stable
        true -> :monitoring
      end

    {new_consecutive_degraded, health_trend}
  end

  defp trigger_health_healing_internal(health_result, reason) do
    # Create warning for health degradation
    WarningAggregator.capture_warning(
      :warning,
      "Health degradation detected: #{health_result.status}",
      %{
        status: health_result.status,
        components: health_result.components,
        reason: reason,
        module: __MODULE__
      }
    )

    # Force trigger health-based healing in WarningAggregator
    WarningAggregator.force_trigger_healing(:critical, reason)
  end

  defp analyze_health_for_healing(health_data, _reason) do
    actions = []

    # Analyze component statuses for specific actions
    degraded_components =
      case Map.get(health_data, :components) do
        components when is_list(components) ->
          Enum.filter(components, fn comp -> Map.get(comp, :status) in ["degraded", "down"] end)

        _ ->
          []
      end

    actions =
      if length(degraded_components) > 0 do
        [:restart_degraded_components | actions]
      else
        actions
      end

    # Add database healing if DB is degraded
    actions =
      if Enum.any?(degraded_components, fn comp -> Map.get(comp, :name) == "db" end) do
        [:database_healing | actions]
      else
        actions
      end

    # Add pubsub healing if PubSub is degraded
    actions =
      if Enum.any?(degraded_components, fn comp -> Map.get(comp, :name) == "pubsub" end) do
        [:pubsub_healing | actions]
      else
        actions
      end

    # Default action if no specific components identified
    if actions == [] do
      [:general_health_stabilization]
    else
      actions
    end
  end

  defp execute_health_healing_action(action) do
    case action do
      :restart_degraded_components ->
        Logger.info("[HealthIntegration] Executing: restart degraded components")
        # Would restart specific components if implemented
        :ok

      :database_healing ->
        Logger.info("[HealthIntegration] Executing: database healing")
        # Database-specific healing actions
        # Could include connection pool restart, query optimization, etc.
        :ok

      :pubsub_healing ->
        Logger.info("[HealthIntegration] Executing: pubsub healing")
        # PubSub-specific healing actions
        # Could include topic cleanup, subscription management, etc.
        :ok

      :general_health_stabilization ->
        Logger.info("[HealthIntegration] Executing: general health stabilization")
        # General system stabilization
        :erlang.garbage_collect()
        :ok

      _ ->
        Logger.info("[HealthIntegration] Executing: #{action}")
        :ok
    end
  end

  defp determine_health_trend(_health_history, health_data) do
    # Simple trend analysis based on current health data
    case Map.get(health_data, :status) do
      "ok" -> :stable
      "degraded" -> :degrading
      "down" -> :critical
      _ -> :unknown
    end
  end

  defp correlate_warnings_with_health do
    # Get recent warnings from WarningAggregator
    case Process.whereis(WarningAggregator) do
      pid when is_pid(pid) ->
        try do
          warnings = WarningAggregator.get_warnings(limit: 20)

          # Count warning types that correlate with health issues
          health_related_warnings =
            Enum.filter(warnings, fn warning ->
              message_str = to_string(warning.message)
              String.contains?(message_str, ["health", "degraded", "down", "failed", "timeout"])
            end)

          %{
            total_recent_warnings: length(warnings),
            health_related_warnings: length(health_related_warnings),
            correlation_percentage:
              if(length(warnings) > 0,
                do: length(health_related_warnings) / length(warnings) * 100,
                else: 0
              )
          }
        rescue
          _ -> %{error: "Could not correlate warnings"}
        end

      nil ->
        %{error: "WarningAggregator not available"}
    end
  end
end
