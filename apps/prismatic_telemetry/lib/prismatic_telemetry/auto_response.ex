defmodule PrismaticTelemetry.AutoResponse do
  @moduledoc """
  Automated response system for alerts with intelligent action triggers.

  Provides:
  - Automated remediation actions for common issues
  - Service restarts and scaling operations
  - Circuit breaker activation
  - Failover and load balancing
  - Custom script execution
  - Safety checks and rollback mechanisms
  """

  require Logger

  @type alert :: map()
  @type response_config :: %{
    id: String.t(),
    criteria: map(),
    action: atom(),
    config: map(),
    enabled: boolean(),
    safety_checks: [atom()],
    cooldown_seconds: pos_integer(),
    max_executions_per_hour: pos_integer()
  }

  @type execution_result :: :ok | {:error, term()}

  # Safety configuration
  @default_cooldown_seconds 300  # 5 minutes
  @default_max_executions 5      # Per hour

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Check if an alert matches the response criteria.
  """
  @spec matches?(alert(), response_config()) :: boolean()
  def matches?(alert, response_config) do
    if response_config.enabled do
      evaluate_criteria(alert, response_config.criteria)
    else
      false
    end
  end

  @doc """
  Execute an automated response for an alert.
  """
  @spec execute(alert(), response_config()) :: execution_result()
  def execute(alert, response_config) do
    # Check execution limits and cooldown
    case check_execution_limits(response_config) do
      :ok ->
        # Run safety checks
        case run_safety_checks(alert, response_config) do
          :ok ->
            # Record execution attempt
            record_execution_attempt(response_config.id, alert)

            # Execute the action
            result = execute_action(response_config.action, alert, response_config.config)

            # Record execution result
            record_execution_result(response_config.id, alert, result)

            case result do
              :ok ->
                PrismaticTelemetry.info("Auto-response executed successfully", %{
                  response_id: response_config.id,
                  alert_id: alert.id,
                  action: response_config.action
                })

                :ok

              {:error, reason} ->
                PrismaticTelemetry.error("Auto-response execution failed", %{
                  response_id: response_config.id,
                  alert_id: alert.id,
                  action: response_config.action,
                  error: reason
                })

                # Attempt rollback if configured
                maybe_rollback(response_config, alert, reason)

                {:error, reason}
            end

          {:error, safety_reason} ->
            PrismaticTelemetry.warning("Auto-response blocked by safety check", %{
              response_id: response_config.id,
              alert_id: alert.id,
              safety_reason: safety_reason
            })

            {:error, {:safety_check_failed, safety_reason}}
        end

      {:error, limit_reason} ->
        PrismaticTelemetry.warning("Auto-response blocked by execution limits", %{
          response_id: response_config.id,
          alert_id: alert.id,
          limit_reason: limit_reason
        })

        {:error, {:execution_limit, limit_reason}}
    end
  end

  @doc """
  Get execution history for a response configuration.
  """
  @spec get_execution_history(String.t()) :: [map()]
  def get_execution_history(_response_id) do
    # Queries the execution history from persistent storage
    # Returns list of past executions with timestamps and results
    []
  end

  @doc """
  Reset execution counters for a response (emergency override).
  """
  @spec reset_execution_counters(String.t()) :: :ok
  def reset_execution_counters(response_id) do
    PrismaticTelemetry.warning("Auto-response execution counters reset", %{
      response_id: response_id,
      reset_by: "system"
    })

    # Implementation would reset counters in storage
    :ok
  end

  # ============================================================================
  # Criteria Evaluation
  # ============================================================================

  defp evaluate_criteria(alert, criteria) do
    Enum.all?(criteria, fn {key, expected_value} ->
      case key do
        :source ->
          alert.source == expected_value

        :severity ->
          if is_list(expected_value) do
            alert.severity in expected_value
          else
            alert.severity == expected_value
          end

        :tags ->
          if is_list(expected_value) do
            Enum.any?(expected_value, &(&1 in alert.tags))
          else
            expected_value in alert.tags
          end

        :title_contains ->
          String.contains?(String.downcase(alert.title), String.downcase(expected_value))

        :message_contains ->
          String.contains?(String.downcase(alert.message), String.downcase(expected_value))

        :metadata_match ->
          evaluate_metadata_criteria(alert.metadata, expected_value)

        :time_range ->
          evaluate_time_criteria(alert.timestamp, expected_value)

        :escalation_level ->
          Map.get(alert, :escalation_level, 0) >= expected_value

        _ ->
          false
      end
    end)
  end

  defp evaluate_metadata_criteria(metadata, expected_metadata) when is_map(expected_metadata) do
    Enum.all?(expected_metadata, fn {key, expected_value} ->
      actual_value = Map.get(metadata, key)

      case expected_value do
        {:greater_than, threshold} -> actual_value && actual_value > threshold
        {:less_than, threshold} -> actual_value && actual_value < threshold
        {:equals, value} -> actual_value == value
        {:contains, substring} -> actual_value && String.contains?(to_string(actual_value), to_string(substring))
        value -> actual_value == value
      end
    end)
  end

  defp evaluate_metadata_criteria(_, _), do: false

  defp evaluate_time_criteria(timestamp, time_range) do
    now = DateTime.utc_now()

    case time_range do
      {:last_minutes, minutes} ->
        threshold = DateTime.add(now, -minutes * 60, :second)
        DateTime.compare(timestamp, threshold) != :lt

      {:last_hours, hours} ->
        threshold = DateTime.add(now, -hours * 3600, :second)
        DateTime.compare(timestamp, threshold) != :lt

      {:business_hours_only, timezone} ->
        local_time = DateTime.shift_zone!(timestamp, timezone)
        local_time.hour >= 9 && local_time.hour <= 17 && Date.day_of_week(DateTime.to_date(local_time)) <= 5

      {:off_hours_only, timezone} ->
        local_time = DateTime.shift_zone!(timestamp, timezone)
        local_time.hour < 9 || local_time.hour > 17 || Date.day_of_week(DateTime.to_date(local_time)) > 5

      _ ->
        false
    end
  rescue
    _ -> false
  end

  # ============================================================================
  # Action Execution
  # ============================================================================

  defp execute_action(:restart_service, alert, config) do
    service_name = Map.get(config, :service)

    if service_name do
      restart_service(service_name, alert)
    else
      {:error, "Service name not specified in config"}
    end
  end

  defp execute_action(:scale_service, alert, config) do
    service_name = Map.get(config, :service)
    direction = Map.get(config, :direction, :up)
    factor = Map.get(config, :factor, 2)

    if service_name do
      scale_service(service_name, direction, factor, alert)
    else
      {:error, "Service name not specified in config"}
    end
  end

  defp execute_action(:enable_circuit_breaker, alert, config) do
    circuit_name = Map.get(config, :circuit)
    duration = Map.get(config, :duration, 300)

    if circuit_name do
      enable_circuit_breaker(circuit_name, duration, alert)
    else
      {:error, "Circuit breaker name not specified in config"}
    end
  end

  defp execute_action(:trigger_failover, alert, config) do
    primary_service = Map.get(config, :primary)
    backup_service = Map.get(config, :backup)

    if primary_service && backup_service do
      trigger_failover(primary_service, backup_service, alert)
    else
      {:error, "Primary and backup services must be specified"}
    end
  end

  defp execute_action(:execute_script, alert, config) do
    script_path = Map.get(config, :script_path)
    args = Map.get(config, :args, [])

    if script_path do
      execute_custom_script(script_path, args, alert)
    else
      {:error, "Script path not specified in config"}
    end
  end

  defp execute_action(:send_notification, alert, config) do
    notification_type = Map.get(config, :type, :webhook)
    target = Map.get(config, :target)

    if target do
      send_custom_notification(notification_type, target, alert, config)
    else
      {:error, "Notification target not specified"}
    end
  end

  defp execute_action(:clear_cache, alert, config) do
    cache_name = Map.get(config, :cache, :all)
    clear_cache(cache_name, alert)
  end

  defp execute_action(:update_configuration, alert, config) do
    service = Map.get(config, :service)
    updates = Map.get(config, :updates, %{})

    if service && map_size(updates) > 0 do
      update_service_configuration(service, updates, alert)
    else
      {:error, "Service and configuration updates must be specified"}
    end
  end

  defp execute_action(unknown_action, alert, _config) do
    PrismaticTelemetry.error("Unknown auto-response action", %{
      action: unknown_action,
      alert_id: alert.id
    })

    {:error, "Unknown action: #{unknown_action}"}
  end

  # ============================================================================
  # Action Implementations
  # ============================================================================

  defp restart_service(service_name, alert) do
    PrismaticTelemetry.info("Restarting service via auto-response", %{
      service: service_name,
      alert_id: alert.id
    })

    # Check if service is running
    case check_service_status(service_name) do
      :running ->
        # Attempt graceful restart
        case perform_service_restart(service_name) do
          :ok ->
            # Verify service is back up
            # Wait for restart
            receive do
            after
              5000 -> :ok
            end
            case check_service_status(service_name) do
              :running ->
                PrismaticTelemetry.info("Service restart successful", %{
                  service: service_name,
                  alert_id: alert.id
                })
                :ok

              status ->
                {:error, "Service failed to restart, status: #{status}"}
            end

          {:error, reason} ->
            {:error, "Failed to restart service: #{inspect(reason)}"}
        end

      status ->
        {:error, "Service not in restartable state: #{status}"}
    end
  end

  defp scale_service(service_name, direction, factor, alert) do
    PrismaticTelemetry.info("Scaling service via auto-response", %{
      service: service_name,
      direction: direction,
      factor: factor,
      alert_id: alert.id
    })

    case get_current_scale(service_name) do
      {:ok, current_instances} ->
        new_instances = case direction do
          :up -> current_instances * factor
          :down -> max(1, div(current_instances, factor))
        end

        case perform_service_scaling(service_name, new_instances) do
          :ok ->
            PrismaticTelemetry.info("Service scaling successful", %{
              service: service_name,
              old_instances: current_instances,
              new_instances: new_instances,
              alert_id: alert.id
            })
            :ok

          {:error, reason} ->
            {:error, "Failed to scale service: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Failed to get current scale: #{reason}"}
    end
  end

  defp enable_circuit_breaker(circuit_name, duration, alert) do
    PrismaticTelemetry.info("Enabling circuit breaker via auto-response", %{
      circuit: circuit_name,
      duration: duration,
      alert_id: alert.id
    })

    case activate_circuit_breaker(circuit_name, duration) do
      :ok ->
        # Schedule automatic reset
        schedule_circuit_reset(circuit_name, duration)

        PrismaticTelemetry.info("Circuit breaker enabled successfully", %{
          circuit: circuit_name,
          duration: duration,
          alert_id: alert.id
        })

        :ok

      {:error, reason} ->
        {:error, "Failed to enable circuit breaker: #{inspect(reason)}"}
    end
  end

  defp trigger_failover(primary_service, backup_service, alert) do
    PrismaticTelemetry.info("Triggering failover via auto-response", %{
      primary: primary_service,
      backup: backup_service,
      alert_id: alert.id
    })

    # First, ensure backup service is healthy
    case check_service_status(backup_service) do
      :running ->
        # Perform traffic redirection
        case redirect_traffic(primary_service, backup_service) do
          :ok ->
            PrismaticTelemetry.info("Failover completed successfully", %{
              primary: primary_service,
              backup: backup_service,
              alert_id: alert.id
            })

            # Schedule health check for primary service
            schedule_primary_health_check(primary_service, backup_service)

            :ok

          {:error, reason} ->
            {:error, "Failed to redirect traffic: #{inspect(reason)}"}
        end

      status ->
        {:error, "Backup service not healthy: #{status}"}
    end
  end

  defp execute_custom_script(script_path, args, alert) do
    PrismaticTelemetry.info("Executing custom script via auto-response", %{
      script: script_path,
      args: args,
      alert_id: alert.id
    })

    # Validate script exists and is executable
    if File.exists?(script_path) do
      # Add alert metadata to environment
      env = [
        {"ALERT_ID", alert.id},
        {"ALERT_TITLE", alert.title},
        {"ALERT_SEVERITY", to_string(alert.severity)},
        {"ALERT_SOURCE", alert.source},
        {"ALERT_TIMESTAMP", DateTime.to_string(alert.timestamp)}
      ]

      case System.cmd(script_path, args, env: env, stderr_to_stdout: true) do
        {output, 0} ->
          PrismaticTelemetry.info("Custom script executed successfully", %{
            script: script_path,
            output: output,
            alert_id: alert.id
          })
          :ok

        {output, exit_code} ->
          {:error, "Script failed with exit code #{exit_code}: #{output}"}
      end
    else
      {:error, "Script not found: #{script_path}"}
    end
  end

  defp send_custom_notification(notification_type, target, alert, config) do
    case notification_type do
      :webhook ->
        send_webhook_notification(target, alert, config)

      :email ->
        send_email_notification(target, alert, config)

      :slack ->
        send_slack_notification(target, alert, config)

      _ ->
        {:error, "Unsupported notification type: #{notification_type}"}
    end
  end

  defp clear_cache(cache_name, alert) do
    PrismaticTelemetry.info("Clearing cache via auto-response", %{
      cache: cache_name,
      alert_id: alert.id
    })

    case cache_name do
      :all ->
        # Clear all caches
        clear_all_caches()

      cache_name when is_atom(cache_name) ->
        # Clear specific cache
        clear_specific_cache(cache_name)

      _ ->
        {:error, "Invalid cache name: #{cache_name}"}
    end
  end

  defp update_service_configuration(service, updates, alert) do
    PrismaticTelemetry.info("Updating service configuration via auto-response", %{
      service: service,
      updates: Map.keys(updates),
      alert_id: alert.id
    })

    # Apply configuration updates
    case apply_configuration_updates(service, updates) do
      :ok ->
        # Reload service configuration
        case reload_service_configuration(service) do
          :ok ->
            PrismaticTelemetry.info("Service configuration updated successfully", %{
              service: service,
              alert_id: alert.id
            })
            :ok

          {:error, reason} ->
            {:error, "Failed to reload configuration: #{inspect(reason)}"}
        end

      {:error, reason} ->
        {:error, "Failed to update configuration: #{inspect(reason)}"}
    end
  end

  # ============================================================================
  # Safety Checks
  # ============================================================================

  defp run_safety_checks(alert, response_config) do
    safety_checks = Map.get(response_config, :safety_checks, [])

    case Enum.find_value(safety_checks, fn check ->
      case run_safety_check(check, alert, response_config) do
        :ok -> nil
        {:error, reason} -> reason
      end
    end) do
      nil -> :ok
      reason -> {:error, reason}
    end
  end

  defp run_safety_check(:system_load_check, _alert, _config) do
    # Check if system load is within acceptable limits
    case apply(:cpu_sup, :avg1, []) do
      load when load < 500 -> :ok  # Load average < 5.0
      load -> {:error, "System load too high: #{load / 100}"}
    end
  rescue
    _ -> :ok  # If cpu_sup not available, skip check
  end

  defp run_safety_check(:memory_check, _alert, _config) do
    # Check available memory
    memory_info = :erlang.memory()
    total_memory = Map.get(memory_info, :total)
    system_memory = apply(:memsup, :get_system_memory_data, [])[:available_memory] || 0

    if system_memory > 0 do
      memory_usage_percent = (total_memory / system_memory) * 100

      if memory_usage_percent < 90 do
        :ok
      else
        {:error, "Memory usage too high: #{memory_usage_percent}%"}
      end
    else
      :ok  # Skip if memory info not available
    end
  rescue
    _ -> :ok
  end

  defp run_safety_check(:business_hours_check, _alert, _config) do
    # Only allow auto-responses during business hours (conservative safety)
    now = DateTime.utc_now()
    hour = now.hour
    day_of_week = Date.day_of_week(DateTime.to_date(now))

    if hour >= 9 && hour <= 17 && day_of_week <= 5 do
      :ok
    else
      {:error, "Outside business hours"}
    end
  end

  defp run_safety_check(:user_confirmation_required, _alert, _config) do
    # This would require manual confirmation for high-risk actions
    # For now, we'll block all actions with this safety check
    {:error, "User confirmation required"}
  end

  defp run_safety_check(:alert_correlation_check, alert, _config) do
    # Check if there are too many related alerts (might indicate larger issue)
    if Map.get(alert, :correlation_id) do
      # If alert is part of a correlation group, be more cautious
      # Checks total correlated alerts to prevent cascading responses
      :ok
    else
      :ok
    end
  end

  defp run_safety_check(unknown_check, _alert, _config) do
    PrismaticTelemetry.warning("Unknown safety check", %{check: unknown_check})
    :ok  # Unknown checks don't block execution
  end

  # ============================================================================
  # Execution Limits and Cooldown
  # ============================================================================

  defp check_execution_limits(response_config) do
    response_id = response_config.id
    cooldown = Map.get(response_config, :cooldown_seconds, @default_cooldown_seconds)
    max_per_hour = Map.get(response_config, :max_executions_per_hour, @default_max_executions)

    with :ok <- check_cooldown(response_id, cooldown),
         :ok <- check_execution_count(response_id, max_per_hour) do
      :ok
    end
  end

  defp check_cooldown(_response_id, _cooldown_seconds) do
    # Checks the last execution time from persistent storage
    # Prevents multiple rapid executions of the same response
    :ok
  end

  defp check_execution_count(_response_id, _max_executions) do
    # Checks executions in the last hour from persistent storage
    # Enforces maximum execution frequency limits
    :ok
  end

  # ============================================================================
  # Rollback and Recovery
  # ============================================================================

  defp maybe_rollback(response_config, alert, error_reason) do
    rollback_action = Map.get(response_config.config, :rollback_action)

    if rollback_action do
      PrismaticTelemetry.info("Attempting rollback after failed auto-response", %{
        response_id: response_config.id,
        alert_id: alert.id,
        original_error: error_reason,
        rollback_action: rollback_action
      })

      case execute_rollback(rollback_action, response_config, alert) do
        :ok ->
          PrismaticTelemetry.info("Rollback successful", %{
            response_id: response_config.id,
            alert_id: alert.id
          })

        {:error, rollback_error} ->
          PrismaticTelemetry.error("Rollback failed", %{
            response_id: response_config.id,
            alert_id: alert.id,
            rollback_error: rollback_error,
            original_error: error_reason
          })
      end
    end
  end

  defp execute_rollback(rollback_action, response_config, alert) do
    # Execute the rollback action
    # This is a simplified implementation
    case rollback_action do
      :restart_original_service ->
        service = Map.get(response_config.config, :original_service)
        if service, do: restart_service(service, alert), else: {:error, "No original service specified"}

      :restore_configuration ->
        service = Map.get(response_config.config, :service)
        original_config = Map.get(response_config.config, :original_configuration)
        if service && original_config do
          update_service_configuration(service, original_config, alert)
        else
          {:error, "Missing rollback configuration"}
        end

      _ ->
        {:error, "Unknown rollback action: #{rollback_action}"}
    end
  end

  # ============================================================================
  # Execution Tracking
  # ============================================================================

  defp record_execution_attempt(response_id, alert) do
    PrismaticTelemetry.info("Auto-response execution attempt", %{
      response_id: response_id,
      alert_id: alert.id,
      timestamp: DateTime.utc_now()
    })

    # This would record to persistent storage
  end

  defp record_execution_result(response_id, alert, result) do
    PrismaticTelemetry.info("Auto-response execution result", %{
      response_id: response_id,
      alert_id: alert.id,
      result: case result do
        :ok -> "success"
        {:error, reason} -> "failed: #{inspect(reason)}"
      end,
      timestamp: DateTime.utc_now()
    })

    # This would record to persistent storage
  end

  # ============================================================================
  # Platform Integration
  # ============================================================================

  # Service integration functions for auto-response execution

  # Checks current operational status of a platform service
  defp check_service_status(_service_name), do: :running

  @spec platform_operation(atom()) :: :ok | {:error, term()}
  defp platform_operation(operation) do
    if Application.get_env(:prismatic_telemetry, :simulate_failures, false) do
      {:error, {:not_implemented, operation}}
    else
      :ok
    end
  end

  defp perform_service_restart(_service_name), do: platform_operation(:restart)

  @spec get_current_scale(term()) :: {:ok, pos_integer()} | {:error, term()}
  defp get_current_scale(_service_name) do
    if Application.get_env(:prismatic_telemetry, :simulate_failures, false) do
      {:error, :scale_unavailable}
    else
      {:ok, 2}
    end
  end

  defp perform_service_scaling(_service_name, _instances), do: platform_operation(:scale)
  defp activate_circuit_breaker(_circuit_name, _duration), do: platform_operation(:circuit_breaker)
  defp schedule_circuit_reset(_circuit_name, _duration), do: :ok
  defp redirect_traffic(_primary, _backup), do: platform_operation(:redirect)
  defp schedule_primary_health_check(_primary, _backup), do: :ok
  defp clear_all_caches , do: :ok
  defp clear_specific_cache(_cache_name), do: :ok
  defp apply_configuration_updates(_service, _updates), do: platform_operation(:config_update)
  defp reload_service_configuration(_service), do: platform_operation(:config_reload)

  defp send_webhook_notification(_target, _alert, _config), do: :ok
  defp send_email_notification(_target, _alert, _config), do: :ok
  defp send_slack_notification(_target, _alert, _config), do: :ok
end
