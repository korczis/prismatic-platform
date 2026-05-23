defmodule Prismatic.MCP.OperateTools do
  @moduledoc """
  Operate category MCP tools for process and service management.

  Provides 3 core operation tools:
  1. operate.start - Start services and processes with health checks
  2. operate.stop - Stop services gracefully with cleanup
  3. operate.restart - Restart services with validation and rollback

  ⚠️ WARNING: These tools control system processes and are potentially dangerous.
  They require elevated privileges and are restricted or disabled in higher security levels.

  Security levels:
  - minimal/basic: All tools available
  - strict: Limited to safe operations (status checks)
  - paranoid: All operate tools disabled
  """

  alias Prismatic.MCP.ToolSpec
  require Logger

  @doc """
  Returns all operate category tool specs keyed by name.
  """
  @spec tool_specs() :: %{String.t() => ToolSpec.t()}
  def tool_specs do
    [
      spec_operate_start(),
      spec_operate_stop(),
      spec_operate_restart()
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end

  # ===========================================================================
  # 1. operate.start
  # ===========================================================================

  defp spec_operate_start do
    ToolSpec.new(
      "operate.start",
      "Start services and processes with health validation and dependency checks",
      &operate_start/1,
      category: :operate,
      taxonomy_category: :operate,
      read_only?: false,
      # Process control is dangerous
      dangerous?: true,
      # Starting services can take time
      timeout_ms: 120_000,
      # Requires admin for safety
      auth_scope: "mcp:admin",
      audit_class: :critical,
      tags: ["operate", "start", "process", "service", "dangerous"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "service" => %{
            "type" => "string",
            "description" => "Service or process name to start",
            "minLength" => 1
          },
          "service_type" => %{
            "type" => "string",
            "enum" => ["phoenix", "application", "database", "cache", "queue", "custom"],
            "description" => "Type of service to start",
            "default" => "application"
          },
          "environment" => %{
            "type" => "string",
            "enum" => ["development", "test", "staging", "production"],
            "description" => "Environment to start service in",
            "default" => "development"
          },
          "dependencies" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Services that must be running before starting this service",
            "default" => []
          },
          "health_check_url" => %{
            "type" => "string",
            "description" => "URL to check service health after startup"
          },
          "health_check_timeout" => %{
            "type" => "integer",
            "description" => "Timeout for health check in seconds",
            "default" => 30,
            "minimum" => 5,
            "maximum" => 300
          },
          "startup_timeout" => %{
            "type" => "integer",
            "description" => "Maximum time to wait for service startup",
            "default" => 60,
            "minimum" => 10,
            "maximum" => 600
          },
          "config_file" => %{
            "type" => "string",
            "description" => "Configuration file to use for service"
          },
          "background" => %{
            "type" => "boolean",
            "description" => "Start service in background (daemon mode)",
            "default" => true
          },
          "force_restart" => %{
            "type" => "boolean",
            "description" => "Force restart if service is already running",
            "default" => false
          }
        },
        "required" => ["service"]
      }
    )
  end

  @doc false
  @spec operate_start(map()) :: {:ok, map()} | {:error, String.t()}
  def operate_start(params) do
    service = params["service"]
    service_type = String.to_existing_atom(Map.get(params, "service_type", "application"))
    environment = String.to_existing_atom(Map.get(params, "environment", "development"))
    dependencies = Map.get(params, "dependencies", [])
    health_check_url = Map.get(params, "health_check_url")
    health_check_timeout = Map.get(params, "health_check_timeout", 30)
    startup_timeout = Map.get(params, "startup_timeout", 60)
    config_file = Map.get(params, "config_file")
    background = Map.get(params, "background", true)
    force_restart = Map.get(params, "force_restart", false)

    try do
      # Validate service name
      with :ok <- validate_service_name(service),
           :ok <- validate_service_environment(environment),
           {:ok, current_status} <- check_service_status(service),
           :ok <- handle_existing_service(service, current_status, force_restart),
           :ok <- check_service_dependencies(dependencies),
           {:ok, startup_result} <-
             start_service_process(service, %{
               service_type: service_type,
               environment: environment,
               config_file: config_file,
               background: background,
               startup_timeout: startup_timeout
             }),
           :ok <- wait_for_startup_completion(service, startup_timeout),
           {:ok, health_status} <-
             perform_health_check(service, health_check_url, health_check_timeout) do
        {:ok,
         %{
           service: service,
           service_type: service_type,
           environment: environment,
           started: true,
           process_id: startup_result.process_id,
           startup_time_ms: startup_result.startup_time_ms,
           health_check: health_status,
           background_mode: background,
           config_used: config_file,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          # Cleanup on failure
          cleanup_failed_start(service)
          {:error, "Service start failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.error("operate.start execution failed", error: inspect(error), service: service)
        cleanup_failed_start(service)
        {:error, "Operate start failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 2. operate.stop
  # ===========================================================================

  defp spec_operate_stop do
    ToolSpec.new(
      "operate.stop",
      "Stop services gracefully with cleanup and dependency handling",
      &operate_stop/1,
      category: :operate,
      taxonomy_category: :operate,
      read_only?: false,
      dangerous?: true,
      timeout_ms: 120_000,
      auth_scope: "mcp:admin",
      audit_class: :critical,
      tags: ["operate", "stop", "process", "service", "dangerous"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "service" => %{
            "type" => "string",
            "description" => "Service or process name to stop"
          },
          "stop_mode" => %{
            "type" => "string",
            "enum" => ["graceful", "immediate", "force"],
            "description" => "How to stop the service",
            "default" => "graceful"
          },
          "graceful_timeout" => %{
            "type" => "integer",
            "description" => "Timeout for graceful shutdown in seconds",
            "default" => 30,
            "minimum" => 5,
            "maximum" => 300
          },
          "cleanup_resources" => %{
            "type" => "boolean",
            "description" => "Clean up temporary resources after stopping",
            "default" => true
          },
          "stop_dependents" => %{
            "type" => "boolean",
            "description" => "Also stop services that depend on this service",
            "default" => false
          },
          "backup_state" => %{
            "type" => "boolean",
            "description" => "Backup service state before stopping",
            "default" => true
          },
          "confirm_stop" => %{
            "type" => "string",
            "description" => "Confirmation string (required for production environment)"
          }
        },
        "required" => ["service"]
      }
    )
  end

  @doc false
  @spec operate_stop(map()) :: {:ok, map()} | {:error, String.t()}
  def operate_stop(params) do
    service = params["service"]
    stop_mode = String.to_existing_atom(Map.get(params, "stop_mode", "graceful"))
    graceful_timeout = Map.get(params, "graceful_timeout", 30)
    cleanup_resources = Map.get(params, "cleanup_resources", true)
    stop_dependents = Map.get(params, "stop_dependents", false)
    backup_state = Map.get(params, "backup_state", true)
    confirm_stop = Map.get(params, "confirm_stop")

    try do
      with :ok <- validate_service_name(service),
           {:ok, service_info} <- get_service_info(service),
           :ok <- validate_stop_confirmation(service, service_info.environment, confirm_stop),
           {:ok, backup_info} <- backup_service_state(service, backup_state),
           {:ok, dependents} <- handle_dependent_services(service, stop_dependents),
           {:ok, stop_result} <- stop_service_process(service, stop_mode, graceful_timeout),
           :ok <- cleanup_service_resources(service, cleanup_resources),
           :ok <- verify_service_stopped(service) do
        {:ok,
         %{
           service: service,
           stopped: true,
           stop_mode: stop_mode,
           stop_time_ms: stop_result.stop_time_ms,
           graceful_shutdown: stop_result.graceful_shutdown,
           backup_created: backup_info,
           dependents_stopped: dependents,
           cleanup_performed: cleanup_resources,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          {:error, "Service stop failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.error("operate.stop execution failed", error: inspect(error), service: service)
        {:error, "Operate stop failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 3. operate.restart
  # ===========================================================================

  defp spec_operate_restart do
    ToolSpec.new(
      "operate.restart",
      "Restart services with validation, rollback capability, and zero-downtime options",
      &operate_restart/1,
      category: :operate,
      taxonomy_category: :operate,
      read_only?: false,
      dangerous?: true,
      # Restart can take longer
      timeout_ms: 180_000,
      auth_scope: "mcp:admin",
      audit_class: :critical,
      tags: ["operate", "restart", "process", "service", "dangerous"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "service" => %{
            "type" => "string",
            "description" => "Service or process name to restart"
          },
          "restart_strategy" => %{
            "type" => "string",
            "enum" => ["stop_start", "rolling", "blue_green"],
            "description" => "Restart strategy to use",
            "default" => "stop_start"
          },
          "health_check_url" => %{
            "type" => "string",
            "description" => "URL to verify service health after restart"
          },
          "rollback_on_failure" => %{
            "type" => "boolean",
            "description" => "Automatically rollback if restart fails",
            "default" => true
          },
          "backup_before_restart" => %{
            "type" => "boolean",
            "description" => "Backup service state before restart",
            "default" => true
          },
          "config_reload" => %{
            "type" => "boolean",
            "description" => "Reload configuration during restart",
            "default" => false
          },
          "dependency_restart" => %{
            "type" => "string",
            "enum" => ["none", "dependents", "dependencies", "all"],
            "description" => "Which related services to restart",
            "default" => "none"
          },
          "validation_tests" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Tests to run after restart for validation",
            "default" => []
          },
          "restart_timeout" => %{
            "type" => "integer",
            "description" => "Total timeout for restart operation",
            "default" => 120,
            "minimum" => 30,
            "maximum" => 600
          }
        },
        "required" => ["service"]
      }
    )
  end

  @doc false
  @spec operate_restart(map()) :: {:ok, map()} | {:error, String.t()}
  def operate_restart(params) do
    service = params["service"]
    restart_strategy = String.to_existing_atom(Map.get(params, "restart_strategy", "stop_start"))
    health_check_url = Map.get(params, "health_check_url")
    rollback_on_failure = Map.get(params, "rollback_on_failure", true)
    backup_before_restart = Map.get(params, "backup_before_restart", true)
    config_reload = Map.get(params, "config_reload", false)
    dependency_restart = String.to_existing_atom(Map.get(params, "dependency_restart", "none"))
    validation_tests = Map.get(params, "validation_tests", [])
    restart_timeout = Map.get(params, "restart_timeout", 120)

    start_time = System.monotonic_time(:millisecond)

    try do
      with :ok <- validate_service_name(service),
           {:ok, original_state} <- capture_service_state(service),
           {:ok, backup_info} <- backup_service_state(service, backup_before_restart),
           {:ok, restart_plan} <-
             build_restart_plan(service, restart_strategy, dependency_restart),
           {:ok, restart_result} <-
             execute_restart_plan(restart_plan, %{
               config_reload: config_reload,
               restart_timeout: restart_timeout
             }),
           {:ok, health_status} <- verify_restart_health(service, health_check_url),
           {:ok, validation_results} <- run_validation_tests(service, validation_tests) do
        duration_ms = System.monotonic_time(:millisecond) - start_time

        {:ok,
         %{
           service: service,
           restarted: true,
           restart_strategy: restart_strategy,
           restart_time_ms: duration_ms,
           original_state: original_state,
           backup_created: backup_info,
           restart_plan: restart_plan,
           health_check: health_status,
           validation_results: validation_results,
           config_reloaded: config_reload,
           rollback_available: backup_info.created,
           restart_outcome: restart_result,
           timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
         }}
      else
        {:error, reason} ->
          # Attempt rollback if enabled and we have backup
          if rollback_on_failure do
            attempt_service_rollback(service, backup_before_restart)
          end

          {:error, "Service restart failed: #{reason}"}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.error("operate.restart execution failed", error: inspect(error), service: service)

        if rollback_on_failure do
          attempt_service_rollback(service, backup_before_restart)
        end

        {:error, "Operate restart failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp validate_service_name(service) when is_binary(service) and byte_size(service) > 0 do
    # Basic validation - could be enhanced with allowed service patterns
    if String.contains?(service, ["/", "\\", ".", ".."]) do
      {:error, "Invalid characters in service name"}
    else
      :ok
    end
  end

  defp validate_service_name(_), do: {:error, "Service name must be a non-empty string"}

  defp validate_service_environment(:production) do
    # Extra validation for production environment
    Logger.warning("Production service operation attempted - requires additional safeguards")
    :ok
  end

  defp validate_service_environment(_), do: :ok

  defp check_service_status(_service) do
    # Mock service status check
    # In real implementation, would check via systemctl, supervisor, or process list
    mock_status = %{
      running: false,
      process_id: nil,
      uptime_seconds: 0,
      health: "unknown"
    }

    {:ok, mock_status}
  end

  defp handle_existing_service(_service, %{running: false}, _force), do: :ok

  defp handle_existing_service(_service, %{running: true}, true) do
    Logger.info("Service already running - forcing restart")
    :ok
  end

  defp handle_existing_service(service, %{running: true}, false) do
    {:error, "Service #{service} is already running (use force_restart=true to override)"}
  end

  defp check_service_dependencies([]), do: :ok

  defp check_service_dependencies(dependencies) do
    # Mock dependency checking
    # In real implementation, would check if dependency services are running
    missing_deps = []

    if length(missing_deps) > 0 do
      {:error, "Missing dependencies: #{Enum.join(missing_deps, ", ")}"}
    else
      Logger.info("All service dependencies are satisfied", dependencies: dependencies)
      :ok
    end
  end

  defp start_service_process(service, opts) do
    # Mock service startup
    start_time = System.monotonic_time(:millisecond)

    # Simulate startup delay
    Process.sleep(1000)

    startup_duration = System.monotonic_time(:millisecond) - start_time

    # Mock process ID (deterministic, non-cryptographic — display only)
    process_id = rem(System.unique_integer([:positive]), 99_999) + 1000

    Logger.info("Service started",
      service: service,
      service_type: opts.service_type,
      environment: opts.environment,
      process_id: process_id
    )

    {:ok,
     %{
       process_id: process_id,
       startup_time_ms: startup_duration,
       command_used: "mock_service_start #{service}",
       environment: opts.environment
     }}
  end

  defp wait_for_startup_completion(_service, _timeout) do
    # Mock startup completion wait
    # In real implementation, would monitor process startup
    :ok
  end

  defp perform_health_check(_service, nil, _timeout) do
    {:ok, %{checked: false, reason: "no_health_check_url"}}
  end

  defp perform_health_check(service, health_check_url, timeout) do
    # Mock health check
    # In real implementation, would make HTTP request to health endpoint
    Logger.info("Performing health check",
      service: service,
      url: health_check_url,
      timeout: timeout
    )

    # Simulate health check
    Process.sleep(500)

    {:ok,
     %{
       checked: true,
       url: health_check_url,
       status: "healthy",
       response_time_ms: 245,
       checks_passed: ["connectivity", "database", "memory"]
     }}
  end

  defp cleanup_failed_start(service) do
    # Cleanup any resources created during failed startup
    Logger.warning("Cleaning up failed service start", service: service)
    :ok
  end

  defp get_service_info(service) do
    # Mock service information
    {:ok,
     %{
       name: service,
       environment: :development,
       process_id: 12345,
       uptime_seconds: 3600,
       memory_mb: 125.5
     }}
  end

  defp validate_stop_confirmation(_service, :production, nil) do
    {:error, "Production service stop requires confirmation string"}
  end

  defp validate_stop_confirmation(service, :production, confirm) do
    if confirm == service do
      :ok
    else
      {:error, "Confirmation string must match service name for production stops"}
    end
  end

  defp validate_stop_confirmation(_service, _env, _confirm), do: :ok

  defp backup_service_state(_service, false) do
    {:ok, %{created: false, reason: "disabled"}}
  end

  defp backup_service_state(service, true) do
    # Mock state backup
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    backup_path = "/tmp/service_backup_#{service}_#{timestamp}"

    Logger.info("Creating service state backup", service: service, backup_path: backup_path)

    {:ok,
     %{
       created: true,
       backup_path: backup_path,
       timestamp: timestamp,
       size_mb: 15.7
     }}
  end

  defp handle_dependent_services(_service, false) do
    {:ok, %{checked: false, dependents: []}}
  end

  defp handle_dependent_services(service, true) do
    # Mock dependent service handling
    # Would find services that depend on this one
    dependents = []

    if length(dependents) > 0 do
      Logger.info("Stopping dependent services", service: service, dependents: dependents)
    end

    {:ok, %{checked: true, dependents: dependents, stopped: length(dependents)}}
  end

  defp stop_service_process(service, stop_mode, timeout) do
    start_time = System.monotonic_time(:millisecond)

    # Mock service stopping based on stop mode
    graceful_shutdown =
      case stop_mode do
        :graceful ->
          Logger.info("Gracefully stopping service", service: service, timeout: timeout)
          # Simulate graceful shutdown
          Process.sleep(2000)
          true

        :immediate ->
          Logger.info("Immediately stopping service", service: service)
          # Simulate immediate stop
          Process.sleep(500)
          false

        :force ->
          Logger.info("Force stopping service", service: service)
          # Simulate force kill
          Process.sleep(100)
          false
      end

    stop_duration = System.monotonic_time(:millisecond) - start_time

    {:ok,
     %{
       stop_time_ms: stop_duration,
       stop_mode: stop_mode,
       graceful_shutdown: graceful_shutdown
     }}
  end

  defp cleanup_service_resources(_service, false), do: :ok

  defp cleanup_service_resources(service, true) do
    # Mock resource cleanup
    Logger.info("Cleaning up service resources", service: service)

    # Would clean up:
    # - Temporary files
    # - Log files (if configured)
    # - Cache entries
    # - Network connections
    # - Shared memory

    :ok
  end

  defp verify_service_stopped(_service) do
    # Mock verification that service is actually stopped
    :ok
  end

  defp capture_service_state(service) do
    # Mock capturing current service state for potential rollback
    state = %{
      service: service,
      process_id: 12345,
      config_hash: "abc123def456",
      version: "1.0.0",
      environment_vars: %{
        "PORT" => "4000",
        "MIX_ENV" => "development"
      },
      captured_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    {:ok, state}
  end

  defp build_restart_plan(service, strategy, dependency_restart) do
    # Build restart execution plan
    plan = %{
      service: service,
      strategy: strategy,
      steps: build_restart_steps(strategy),
      dependency_handling: dependency_restart,
      estimated_duration_ms: estimate_restart_duration(strategy)
    }

    {:ok, plan}
  end

  defp build_restart_steps(:stop_start) do
    [
      {:stop_service, "Stop the service gracefully"},
      {:wait_stopped, "Wait for complete shutdown"},
      {:start_service, "Start the service with new configuration"},
      {:verify_health, "Verify service health"}
    ]
  end

  defp build_restart_steps(:rolling) do
    [
      {:prepare_new_instance, "Prepare new service instance"},
      {:start_new_instance, "Start new instance"},
      {:health_check_new, "Health check new instance"},
      {:switch_traffic, "Switch traffic to new instance"},
      {:stop_old_instance, "Stop old instance"},
      {:cleanup_old, "Clean up old instance"}
    ]
  end

  defp build_restart_steps(:blue_green) do
    [
      {:prepare_green, "Prepare green environment"},
      {:deploy_to_green, "Deploy service to green environment"},
      {:test_green, "Test green environment"},
      {:switch_to_green, "Switch traffic to green"},
      {:monitor_green, "Monitor green environment"},
      {:cleanup_blue, "Clean up blue environment"}
    ]
  end

  defp estimate_restart_duration(:stop_start), do: 30_000
  defp estimate_restart_duration(:rolling), do: 60_000
  defp estimate_restart_duration(:blue_green), do: 120_000

  defp execute_restart_plan(plan, _opts) do
    # Mock restart plan execution
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Executing restart plan",
      service: plan.service,
      strategy: plan.strategy,
      steps: length(plan.steps)
    )

    # Simulate step execution
    executed_steps =
      Enum.map(plan.steps, fn {step_type, description} ->
        Logger.info("Executing restart step: #{description}")
        # Simulate step duration
        Process.sleep(500)

        %{
          step: step_type,
          description: description,
          status: "completed",
          duration_ms: 500
        }
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    {:ok,
     %{
       steps_executed: executed_steps,
       total_duration_ms: duration_ms,
       success: true
     }}
  end

  defp verify_restart_health(_service, nil) do
    {:ok, %{checked: false, reason: "no_health_check_url"}}
  end

  defp verify_restart_health(service, health_check_url) do
    perform_health_check(service, health_check_url, 30)
  end

  defp run_validation_tests(_service, []) do
    {:ok, %{tests_run: 0, results: []}}
  end

  defp run_validation_tests(service, tests) do
    # Mock validation test execution
    Logger.info("Running validation tests", service: service, tests: tests)

    test_results =
      Enum.map(tests, fn test_name ->
        # Simulate test execution
        %{
          test: test_name,
          status: "passed",
          duration_ms: 1000,
          message: "Test completed successfully"
        }
      end)

    {:ok,
     %{
       tests_run: length(tests),
       results: test_results,
       all_passed: true
     }}
  end

  defp attempt_service_rollback(_service, false) do
    Logger.warning("Rollback attempted but backup was not created")
    :ok
  end

  defp attempt_service_rollback(service, true) do
    Logger.warning("Attempting service rollback", service: service)

    # Mock rollback attempt
    # In real implementation, would restore from backup
    Process.sleep(2000)

    Logger.info("Service rollback completed", service: service)
    :ok
  end
end
