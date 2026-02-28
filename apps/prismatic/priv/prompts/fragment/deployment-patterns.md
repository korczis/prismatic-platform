+++
title = "Deployment Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir", "security"]
source = ".claude/fragments"
source_file = ".claude/fragments/deployment-patterns.md"
provider = "any"
variables = ["adapter", "czech_entity_ico", "domain", "domain_name", "email_address", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 20147
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation", "Test pattern reference"]
related_prompts = ["development-coordination-patterns", "tactical-communication-protocols", "chatgpt-integration-patterns", "agent-workflow-optimization-patterns", "green-beret-tactical-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Overview

This fragment provides comprehensive deployment strategies for the Prismatic Platform umbrella
application. It covers production deployment patterns, health check implementations, monitoring
setup, configuration management, and rollback procedures across storage, web, and analytics domains.

## Production Deployment Architecture

### 1. **Umbrella Application Deployment Strategy**

Coordinated deployment approach for the multi-domain umbrella application.

```elixir
defmodule PrismaticPlatform.Deployment do
  @moduledoc """
  Coordinated deployment management for the Prismatic Platform umbrella application.
  Handles deployment sequencing, health validation, and rollback coordination.
  """

  require Logger

  @deployment_timeout 600_000 # 10 minutes
  @health_check_interval 5_000 # 5 seconds
  @max_health_check_attempts 12 # 1 minute total

  @doc """
  Execute a coordinated deployment across all domains.
  """
  def deploy(release_version, deployment_config \\ %{}) do
    deployment_id = generate_deployment_id()
    correlation_id = "deploy_#{deployment_id}"

    Logger.info("Starting coordinated deployment",
      deployment_id: deployment_id,
      release_version: release_version,
      correlation_id: correlation_id
    )

    :telemetry.execute(
      [:prismatic_platform, :deployment, :started],
      %{started_at: System.system_time()},
      %{deployment_id: deployment_id, release_version: release_version, correlation_id: correlation_id}
    )

    try do
      # Phase 1: Pre-deployment validation
      :ok = validate_pre_deployment(deployment_config, correlation_id)

      # Phase 2: Deploy storage layer first (dependencies)
      :ok = deploy_storage_domain(release_version, deployment_config, correlation_id)

      # Phase 3: Deploy analytics layer (depends on storage)
      :ok = deploy_analytics_domain(release_version, deployment_config, correlation_id)

      # Phase 4: Deploy web layer last (depends on all others)
      :ok = deploy_web_domain(release_version, deployment_config, correlation_id)

      # Phase 5: Post-deployment validation
      :ok = validate_post_deployment(deployment_config, correlation_id)

      # Phase 6: Update deployment status
      :ok = finalize_deployment(deployment_id, release_version, correlation_id)

      Logger.info("Deployment completed successfully",
        deployment_id: deployment_id,
        release_version: release_version,
        correlation_id: correlation_id
      )

      :telemetry.execute(
        [:prismatic_platform, :deployment, :completed],
        %{duration: System.system_time()},
        %{deployment_id: deployment_id, release_version: release_version, success: true, correlation_id: correlation_id}
      )

      {:ok, deployment_id}

    rescue
      error ->
        Logger.error("Deployment failed",
          deployment_id: deployment_id,
          error: inspect(error),
          correlation_id: correlation_id
        )

        :telemetry.execute(
          [:prismatic_platform, :deployment, :failed],
          %{duration: System.system_time()},
          %{deployment_id: deployment_id, release_version: release_version, error: error, correlation_id: correlation_id}
        )

        # Attempt rollback
        case rollback_deployment(deployment_id, correlation_id) do
          :ok ->
            {:error, {:deployment_failed_rolled_back, error}}
          {:error, rollback_error} ->
            {:error, {:deployment_failed_rollback_failed, error, rollback_error}}
        end
    end
  end

  defp validate_pre_deployment(deployment_config, correlation_id) do
    Logger.info("Validating pre-deployment conditions", correlation_id: correlation_id)

    # Check system resources
    check_system_resources(deployment_config)

    # Validate database migrations
    check_pending_migrations(correlation_id)

    # Verify adapter configurations
    check_adapter_configurations(correlation_id)

    # Check external dependencies
    check_external_dependencies(correlation_id)

    :ok
  end

  defp deploy_storage_domain(release_version, deployment_config, correlation_id) do
    Logger.info("Deploying storage domain", release_version: release_version, correlation_id: correlation_id)

    # Step 1: Deploy storage core
    deploy_application(:prismatic_storage_core, release_version, deployment_config, correlation_id)

    # Step 2: Deploy main storage application
    deploy_application(:prismatic_storage, release_version, deployment_config, correlation_id)

    # Step 3: Deploy storage adapters in dependency order
    adapter_deploy_order = [:prismatic_storage_ets, :prismatic_storage_ecto,
                           :prismatic_storage_redis, :prismatic_storage_meilisearch,
                           :prismatic_storage_kuzudb]

    Enum.each(adapter_deploy_order, fn adapter ->
      deploy_application(adapter, release_version, deployment_config, correlation_id)
    end)

    # Step 4: Validate storage domain health
    validate_domain_health(:storage, correlation_id)

    :ok
  end

  defp deploy_analytics_domain(release_version, deployment_config, correlation_id) do
    Logger.info("Deploying analytics domain", release_version: release_version, correlation_id: correlation_id)

    # Analytics is part of prismatic_storage but needs separate validation
    # Restart analytics processes to pick up new code
    restart_analytics_processes(correlation_id)

    # Validate analytics domain health
    validate_domain_health(:analytics, correlation_id)

    :ok
  end

  defp deploy_web_domain(release_version, deployment_config, correlation_id) do
    Logger.info("Deploying web domain", release_version: release_version, correlation_id: correlation_id)

    # Step 1: Prepare for zero-downtime deployment
    prepare_web_deployment(deployment_config, correlation_id)

    # Step 2: Deploy web application
    deploy_application(:prismatic_web, release_version, deployment_config, correlation_id)

    # Step 3: Update web assets
    deploy_web_assets(release_version, deployment_config, correlation_id)

    # Step 4: Validate web domain health
    validate_domain_health(:web, correlation_id)

    :ok
  end

  defp deploy_application(app, release_version, deployment_config, correlation_id) do
    Logger.info("Deploying application",
      app: app,
      release_version: release_version,
      correlation_id: correlation_id
    )

    # Get deployment strategy for this application
    strategy = Map.get(deployment_config, :strategy, :rolling)

    case strategy do
      :rolling ->
        deploy_rolling(app, release_version, deployment_config, correlation_id)
      :blue_green ->
        deploy_blue_green(app, release_version, deployment_config, correlation_id)
      :canary ->
        deploy_canary(app, release_version, deployment_config, correlation_id)
    end

    # Validate application deployment
    validate_application_deployment(app, correlation_id)

    :ok
  end

  defp deploy_rolling(app, release_version, deployment_config, correlation_id) do
    # Rolling deployment: gradually replace instances
    instances = get_application_instances(app)
    batch_size = Map.get(deployment_config, :batch_size, 1)

    instances
    |> Enum.chunk_every(batch_size)
    |> Enum.each(fn batch ->
      Logger.info("Deploying batch",
        app: app,
        batch_size: length(batch),
        correlation_id: correlation_id
      )

      # Stop old instances in batch
      Enum.each(batch, fn instance ->
        stop_application_instance(app, instance, correlation_id)
      end)

      # Start new instances
      Enum.each(batch, fn instance ->
        start_application_instance(app, instance, release_version, correlation_id)
      end)

      # Wait for batch to be healthy before continuing
      wait_for_batch_health(app, batch, correlation_id)

      # Small delay between batches
      :timer.sleep(5000)
    end)

    :ok
  end

  defp deploy_blue_green(app, release_version, deployment_config, correlation_id) do
    # Blue-green deployment: deploy to parallel environment then switch
    Logger.info("Starting blue-green deployment",
      app: app,
      release_version: release_version,
      correlation_id: correlation_id
    )

    # Deploy to green environment
    deploy_to_green_environment(app, release_version, deployment_config, correlation_id)

    # Validate green environment
    validate_green_environment(app, correlation_id)

    # Switch traffic to green
    switch_traffic_to_green(app, correlation_id)

    # Monitor for issues
    monitor_post_switch(app, correlation_id)

    :ok
  end

  defp deploy_canary(app, release_version, deployment_config, correlation_id) do
    # Canary deployment: gradually increase traffic to new version
    canary_percentage = Map.get(deployment_config, :canary_percentage, 10)

    Logger.info("Starting canary deployment",
      app: app,
      release_version: release_version,
      canary_percentage: canary_percentage,
      correlation_id: correlation_id
    )

    # Deploy canary instances
    deploy_canary_instances(app, release_version, canary_percentage, correlation_id)

    # Validate canary health
    validate_canary_health(app, correlation_id)

    # Gradually increase canary traffic
    ramp_up_canary_traffic(app, canary_percentage, correlation_id)

    # Complete canary rollout
    complete_canary_rollout(app, correlation_id)

    :ok
  end

  defp validate_domain_health(domain, correlation_id) do
    Logger.info("Validating domain health", domain: domain, correlation_id: correlation_id)

    attempts = 0
    max_attempts = @max_health_check_attempts

    validate_domain_health_with_retry(domain, attempts, max_attempts, correlation_id)
  end

  defp validate_domain_health_with_retry(domain, attempts, max_attempts, correlation_id) when attempts >= max_attempts do
    Logger.error("Domain health validation failed after #{max_attempts} attempts",
      domain: domain,
      correlation_id: correlation_id
    )

    raise "Domain #{domain} health validation failed after #{max_attempts} attempts"
  end

  defp validate_domain_health_with_retry(domain, attempts, max_attempts, correlation_id) do
    case check_domain_health(domain, correlation_id) do
      :healthy ->
        Logger.info("Domain health validation passed",
          domain: domain,
          attempts: attempts + 1,
          correlation_id: correlation_id
        )
        :ok

      {:degraded, reason} ->
        Logger.warning("Domain health degraded, retrying",
          domain: domain,
          reason: reason,
          attempts: attempts + 1,
          correlation_id: correlation_id
        )

        :timer.sleep(@health_check_interval)
        validate_domain_health_with_retry(domain, attempts + 1, max_attempts, correlation_id)

      {:unhealthy, reason} ->
        Logger.error("Domain health check failed",
          domain: domain,
          reason: reason,
          attempts: attempts + 1,
          correlation_id: correlation_id
        )

        raise "Domain #{domain} is unhealthy: #{inspect(reason)}"
    end
  end

  defp check_domain_health(:storage, correlation_id) do
    # Check all storage adapters
    adapters = [:ets_cache, :postgres_db, :redis_cache, :meilisearch, :kuzudb]

    adapter_health = Enum.map(adapters, fn adapter ->
      case PrismaticStorage.health_check(adapter, correlation_id: correlation_id) do
        {:ok, :healthy} -> {adapter, :healthy}
        {:ok, :degraded} -> {adapter, :degraded}
        {:error, reason} -> {adapter, {:unhealthy, reason}}
      end
    end)

    unhealthy_adapters = Enum.filter(adapter_health, fn {_adapter, status} ->
      match?({:unhealthy, _}, status)
    end)

    degraded_adapters = Enum.filter(adapter_health, fn {_adapter, status} ->
      status == :degraded
    end)

    cond do
      length(unhealthy_adapters) > 0 ->
        {:unhealthy, {:adapters_unhealthy, unhealthy_adapters}}

      length(degraded_adapters) > length(adapters) / 2 ->
        {:degraded, {:majority_adapters_degraded, degraded_adapters}}

      length(degraded_adapters) > 0 ->
        {:degraded, {:some_adapters_degraded, degraded_adapters}}

      true ->
        :healthy
    end
  end

  defp check_domain_health(:analytics, correlation_id) do
    # Check analytics processes and data collection
    try do
      # Test analytics collection
      metrics = PrismaticStorage.Analytics.collect_metrics(:ets_cache, correlation_id: correlation_id)

      case metrics do
        {:ok, _data} -> :healthy
        {:error, reason} -> {:unhealthy, {:analytics_collection_failed, reason}}
      end
    rescue
      error -> {:unhealthy, {:analytics_exception, error}}
    end
  end

  defp check_domain_health(:web, correlation_id) do
    # Check web application health
    try do
      # Test HTTP endpoint
      case check_web_endpoint("/health", correlation_id) do
        {:ok, 200, _response} -> :healthy
        {:ok, status, _response} -> {:degraded, {:http_status, status}}
        {:error, reason} -> {:unhealthy, {:http_error, reason}}
      end
    rescue
      error -> {:unhealthy, {:web_exception, error}}
    end
  end

  defp validate_post_deployment(deployment_config, correlation_id) do
    Logger.info("Validating post-deployment state", correlation_id: correlation_id)

    # Run integration tests
    run_post_deployment_integration_tests(correlation_id)

    # Validate cross-domain communication
    validate_cross_domain_communication(correlation_id)

    # Check performance metrics
    validate_performance_metrics(deployment_config, correlation_id)

    :ok
  end

  defp run_post_deployment_integration_tests(correlation_id) do
    Logger.info("Running post-deployment integration tests", correlation_id: correlation_id)

    # Test storage operations
    test_key = "post_deploy_test_#{:erlang.unique_integer()}"
    test_value = "deployment_validation_data"

    {:ok, _} = PrismaticStorage.put(:ets_cache, test_key, test_value, correlation_id: correlation_id)
    {:ok, ^test_value} = PrismaticStorage.get(:ets_cache, test_key, correlation_id: correlation_id)
    :ok = PrismaticStorage.delete(:ets_cache, test_key, correlation_id: correlation_id)

    # Test analytics collection
    {:ok, _metrics} = PrismaticStorage.Analytics.collect_metrics(:ets_cache, correlation_id: correlation_id)

    # Test web endpoint
    {:ok, 200, _response} = check_web_endpoint("/api/health", correlation_id)

    Logger.info("Post-deployment integration tests passed", correlation_id: correlation_id)
    :ok
  end

  defp validate_cross_domain_communication(correlation_id) do
    Logger.info("Validating cross-domain communication", correlation_id: correlation_id)

    # Test event flow from storage to analytics to web
    test_correlation_id = "cross_domain_test_#{:erlang.unique_integer()}"

    # Perform storage operation that should trigger analytics and web updates
    {:ok, _} = PrismaticStorage.put(:ets_cache, "cross_domain_test", "test_data",
      correlation_id: test_correlation_id)

    # Wait for event propagation
    :timer.sleep(2000)

    # Verify analytics recorded the operation
    # This would check internal analytics data structures
    # Implementation depends on analytics storage mechanism

    # Verify web dashboard can access updated data
    {:ok, 200, response} = check_web_endpoint("/api/metrics", correlation_id)

    # Response should contain recent metrics
    assert String.contains?(response, "operations")

    Logger.info("Cross-domain communication validation passed", correlation_id: correlation_id)
    :ok
  end

  defp finalize_deployment(deployment_id, release_version, correlation_id) do
    Logger.info("Finalizing deployment",
      deployment_id: deployment_id,
      release_version: release_version,
      correlation_id: correlation_id
    )

    # Update deployment records
    record_successful_deployment(deployment_id, release_version, correlation_id)

    # Clean up old versions
    cleanup_old_versions(release_version, correlation_id)

    # Send notifications
    send_deployment_notifications(deployment_id, release_version, :success, correlation_id)

    :ok
  end

  defp rollback_deployment(deployment_id, correlation_id) do
    Logger.error("Initiating deployment rollback",
      deployment_id: deployment_id,
      correlation_id: correlation_id
    )

    try do
      # Get previous version
      previous_version = get_previous_deployment_version(deployment_id)

      if previous_version do
        # Rollback each domain in reverse order (web -> analytics -> storage)
        rollback_web_domain(previous_version, correlation_id)
        rollback_analytics_domain(previous_version, correlation_id)
        rollback_storage_domain(previous_version, correlation_id)

        # Validate rollback
        validate_rollback_health(correlation_id)

        # Record rollback
        record_deployment_rollback(deployment_id, previous_version, correlation_id)

        Logger.info("Deployment rollback completed successfully",
          deployment_id: deployment_id,
          previous_version: previous_version,
          correlation_id: correlation_id
        )

        :ok
      else
        Logger.error("No previous version found for rollback",
          deployment_id: deployment_id,
          correlation_id: correlation_id
        )

        {:error, :no_previous_version}
      end
    rescue
      error ->
        Logger.error("Rollback failed",
          deployment_id: deployment_id,
          error: inspect(error),
          correlation_id: correlation_id
        )

        {:error, {:rollback_failed, error}}
    end
  end

  # Helper functions (implementations would be platform-specific)

  defp generate_deployment_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "deploy_#{timestamp}_#{random}"
  end

  defp check_system_resources(_deployment_config) do
    # Check CPU, memory, disk space
    :ok
  end

  defp check_pending_migrations(_correlation_id) do
    # Check for pending database migrations
    :ok
  end

  defp check_adapter_configurations(_correlation_id) do
    # Validate adapter configurations
    :ok
  end

  defp check_external_dependencies(_correlation_id) do
    # Check external service availability
    :ok
  end

  defp get_application_instances(_app) do
    # Get list of application instances
    ["instance1", "instance2", "instance3"]
  end

  defp stop_application_instance(_app, _instance, _correlation_id) do
    # Stop specific application instance
    :ok
  end

  defp start_application_instance(_app, _instance, _release_version, _correlation_id) do
    # Start application instance with new version
    :ok
  end

  defp wait_for_batch_health(_app, _batch, _correlation_id) do
    # Wait for application batch to be healthy
    :ok
  end

  defp restart_analytics_processes(_correlation_id) do
    # Restart analytics-related processes
    :ok
  end

  defp prepare_web_deployment(_deployment_config, _correlation_id) do
    # Prepare for web deployment (load balancer updates, etc.)
    :ok
  end

  defp deploy_web_assets(_release_version, _deployment_config, _correlation_id) do
    # Deploy static web assets
    :ok
  end

  defp validate_application_deployment(_app, _correlation_id) do
    # Validate specific application deployment
    :ok
  end

  defp check_web_endpoint(path, _correlation_id) do
    # Make HTTP request to web endpoint
    {:ok, 200, "OK"}
  end

  defp validate_performance_metrics(_deployment_config, _correlation_id) do
    # Check performance hasn't degraded
    :ok
  end

  defp record_successful_deployment(_deployment_id, _release_version, _correlation_id) do
    # Record deployment in deployment log
    :ok
  end

  defp cleanup_old_versions(_current_version, _correlation_id) do
    # Clean up old deployment artifacts
    :ok
  end

  defp send_deployment_notifications(_deployment_id, _release_version, _status, _correlation_id) do
    # Send notifications (Slack, email, etc.)
    :ok
  end

  defp get_previous_deployment_version(_deployment_id) do
    # Get the previous successful deployment version
    "v1.2.3"
  end

  defp rollback_web_domain(_version, _correlation_id), do: :ok
  defp rollback_analytics_domain(_version, _correlation_id), do: :ok
  defp rollback_storage_domain(_version, _correlation_id), do: :ok

  defp validate_rollback_health(_correlation_id) do
    # Validate system health after rollback
    :ok
  end

  defp record_deployment_rollback(_deployment_id, _version, _correlation_id) do
    # Record rollback in deployment log
    :ok
  end

  # Blue-green and canary deployment helpers
  defp deploy_to_green_environment(_app, _version, _config, _correlation_id), do: :ok
  defp validate_green_environment(_app, _correlation_id), do: :ok
  defp switch_traffic_to_green(_app, _correlation_id), do: :ok
  defp monitor_post_switch(_app, _correlation_id), do: :ok

  defp deploy_canary_instances(_app, _version, _percentage, _correlation_id), do: :ok
  defp validate_canary_health(_app, _correlation_id), do: :ok
  defp ramp_up_canary_traffic(_app, _percentage, _correlation_id), do: :ok
  defp complete_canary_rollout(_app, _correlation_id), do: :ok
end
```

### 2. **Health Check Implementation**

Comprehensive health checking across all domains.

```elixir
defmodule PrismaticPlatform.HealthCheck do
  @moduledoc """
  Comprehensive health checking system for all platform domains.
  Provides detailed health status and dependency validation.
  """

  require Logger

  @health_check_timeout 10_000
  @dependency_check_timeout 5_000

  @doc """
  Perform comprehensive health check across all domains.
  """
  def comprehensive_health_check(correlation_id \\ nil) do
    correlation_id = correlation_id || generate_correlation_id()

    Logger.info("Starting comprehensive health check", correlation_id: correlation_id)

    start_time = System.monotonic_time(:millisecond)

    # Perform health checks in parallel for efficiency
    health_tasks = [
      Task.async(fn -> check_system_health(correlation_id) end),
      Task.async(fn -> check_storage_health(correlation_id) end),
      Task.async(fn -> check_analytics_health(correlation_id) end),
      Task.async(fn -> check_web_health(correlation_id) end),
      Task.async(fn -> check_external_dependencies(correlation_id) end)
    ]

    results = Task.await_many(health_tasks, @health_check_timeout)

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Aggregate results
    [system_health, storage_health, analytics_health, web_health, dependencies_health] = results

    overall_health = determine_overall_health([
      system_health,
      storage_health,
      analytics_health,
      web_health,
      dependencies_health
    ])

    health_report = %{
      overall_status: overall_health.status,
      overall_score: overall_health.score,
      check_duration_ms: duration_ms,
      correlation_id: correlation_id,
      timestamp: DateTime.utc_now(),
      details: %{
        system: system_health,
        storage: storage_health,
        analytics: analytics_health,
        web: web_health,
        dependencies: dependencies_health
      },
      recommendations: generate_health_recommendations([
        system_health,
        storage_health,
        analytics_health,
        web_health,
        dependencies_health
      ])
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_platform, :health_check, :completed],
      %{
        duration: duration_ms,
        overall_score: overall_health.score
      },
      %{
        correlation_id: correlation_id,
        status: overall_health.status,
        health_report: health_report
      }
    )

    Logger.info("Health check completed",
      overall_status: overall_health.status,
      duration_ms: duration_ms,
      correlation_id: correlation_id
    )

    {:ok, health_report}
  end

  @doc """
  Check system-level health (VM, memory, CPU, etc.).
  """
  def check_system_health(correlation_id) do
    Logger.debug("Checking system health", correlation_id: correlation_id)

    try do
      # VM metrics
      vm_memory = :erlang.memory()
      process_count = :erlang.system_info(:process_count)
      run_queue = :erlang.statistics(:run_queue)

      # CPU information
      schedulers = :erlang.system_info(:schedulers)
      scheduler_utilization = get_scheduler_utilization()

      # Memory analysis
      memory_total = vm_memory[:total]
      memory_used = vm_memory[:total]
      memory_available = get_available_memory()
      memory_utilization = if memory_available > 0, do: memory_used / (memory_used + memory_available), else: 1.0

      # Process analysis
      max_processes = :erlang.system_info(:process_limit)
      process_utilization = process_count / max_processes

      # Health scoring
      memory_score = score_metric(memory_utilization, 0.8, 0.9) # Warning at 80%, critical at 90%
      process_score = score_metric(process_utilization, 0.7, 0.85)
      cpu_score = score_metric(scheduler_utilization, 0.8, 0.95)

      overall_score = (memory_score + process_score + cpu_score) / 3

      status = cond do
        overall_score >= 80 -> :healthy
        overall_score >= 60 -> :degraded
        true -> :unhealthy
      end

      %{
        status: status,
        score: overall_score,
        details: %{
          memory: %{
            total_bytes: memory_total,
            used_bytes: memory_used,
            utilization: memory_utilization,
            score: memory_score
          },
          processes: %{
            count: process_count,
            limit: max_processes,
            utilization: process_utilization,
            score: process_score
          },
          cpu: %{
            schedulers: schedulers,
            run_queue: run_queue,
            utilization: scheduler_utilization,
            score: cpu_score
          }
        },
        checked_at: DateTime.utc_now()
      }
    rescue
      error ->
        Logger.error("System health check failed",
          error: inspect(error),
          correlation_id: correlation_id
        )

        %{
          status: :unhealthy,
          score: 0,
          error: error,
          checked_at: DateTime.utc_now()
        }
    end
  end

  @doc """
  Check storage domain health including all adapters.
  """
  def check_storage_health(correlation_id) do
    Logger.debug("Checking storage health", correlation_id: correlation_id)

    adapters = [
      :ets_cache,
      :postgres_db,
      :redis_cache,
      :meilisearch,
      :kuzudb
    ]

    adapter_tasks = Enum.map(adapters, fn adapter ->
      Task.async(fn ->
        check_adapter_health(adapter, correlation_id)
      end)
    end)

    adapter_results = Task.await_many(adapter_tasks, @dependency_check_timeout)

    adapter_health = Enum.zip(adapters, adapter_results) |> Enum.into(%{})

    # Calculate overall storage health
    adapter_scores = Enum.map(adapter_results, fn result ->
      Map.get(result, :score, 0)
    end)

    healthy_adapters = Enum.count(adapter_results, fn result ->
      Map.get(result, :status) == :healthy
    end)

    overall_score = if length(adapter_scores) > 0 do
      Enum.sum(adapter_scores) / length(adapter_scores)
    else
      0
    end

    status = cond do
      healthy_adapters == length(adapters) -> :healthy
      healthy_adapters >= length(adapters) / 2 -> :degraded
      true -> :unhealthy
    end

    %{
      status: status,
      score: overall_score,
      adapters: adapter_health,
      summary: %{
        total_adapters: length(adapters),
        healthy_adapters: healthy_adapters,
        degraded_adapters: Enum.count(adapter_results, fn result ->
          Map.get(result, :status) == :degraded
        end),
        unhealthy_adapters: Enum.count(adapter_results, fn result ->
          Map.get(result, :status) == :unhealthy
        end)
      },
      checked_at: DateTime.utc_now()
    }
  end

  @doc """
  Check individual adapter health.
  """
  def check_adapter_health(adapter, correlation_id) do
    try do
      start_time = System.monotonic_time(:microsecond)

      # Perform health check operation
      result = case adapter do
        :ets_cache ->
          check_ets_adapter_health(correlation_id)
        :postgres_db ->
          check_postgres_adapter_health(correlation_id)
        :redis_cache ->
          check_redis_adapter_health(correlation_id)
        :meilisearch ->
          check_meilisearch_adapter_health(correlation_id)
        :kuzudb ->
          check_kuzudb_adapter_health(correlation_id)
        _ ->
          {:error, :unknown_adapter}
      end

      end_time = System.monotonic_time(:microsecond)
      response_time_ms = (end_time - start_time) / 1000

      case result do
        {:ok, adapter_details} ->
          # Score based on response time and adapter-specific metrics
          response_score = score_response_time(response_time_ms)
          adapter_score = Map.get(adapter_details, :score, response_score)

          overall_score = (response_score + adapter_score) / 2

          status = cond do
            overall_score >= 80 -> :healthy
            overall_score >= 60 -> :degraded
            true -> :unhealthy
          end

          Map.merge(adapter_details, %{
            status: status,
            score: overall_score,
            response_time_ms: response_time_ms,
            checked_at: DateTime.utc_now()
          })

        {:error, reason} ->
          %{
            status: :unhealthy,
            score: 0,
            error: reason,
            response_time_ms: response_time_ms,
            checked_at: DateTime.utc_now()
          }
      end
    rescue
      error ->
        %{
          status: :unhealthy,
          score: 0,
          error: error,
          checked_at: DateTime.utc_now()
        }
    end
  end

  @doc """
  Check analytics domain health.
  """
  def check_analytics_health(correlation_id) do
    Logger.debug("Checking analytics health", correlation_id: correlation_id)

    try do
      # Test analytics collection
      start_time = System.monotonic_time(:microsecond)
      metrics_result = PrismaticStorage.Analytics.collect_metrics(:ets_cache, correlation_id: correlation_id)
      end_time = System.monotonic_time(:microsecond)

      collection_time_ms = (end_time - start_time) / 1000

      case metrics_result do
        {:ok, metrics} ->
          # Check if metrics collection is working properly
          metrics_score = score_analytics_metrics(metrics)
          collection_score = score_response_time(collection_time_ms)

          # Check analytics data freshness
          freshness_score = check_analytics_data_freshness()

          overall_score = (metrics_score + collection_score + freshness_score) / 3

          status = cond do
            overall_score >= 80 -> :healthy
            overall_score >= 60 -> :degraded
            true -> :unhealthy
          end

          %{
            status: status,
            score: overall_score,
            details: %{
              collection_time_ms: collection_time_ms,
              metrics_quality: metrics_score,
              data_freshness: freshness_score,
              last_collection: DateTime.utc_now()
            },
            checked_at: DateTime.utc_now()
          }

        {:error, reason} ->
          %{
            status: :unhealthy,
            score: 0,
            error: reason,
            details: %{
              collection_time_ms: collection_time_ms
            },
            checked_at: DateTime.utc_now()
          }
      end
    rescue
      error ->
        %{
          status: :unhealthy,
          score: 0,
          error: error,
          checked_at: DateTime.utc_now()
        }
    end
  end

  @doc """
  Check web domain health.
  """
  def check_web_health(correlation_id) do
    Logger.debug("Checking web health", correlation_id: correlation_id)

    try do
      # Test web endpoints
      endpoint_checks = [
        check_web_endpoint("/health", correlation_id),
        check_web_endpoint("/api/health", correlation_id),
        check_web_endpoint("/dashboard", correlation_id)
      ]

      endpoint_results = Enum.map(endpoint_checks, fn
        {:ok, status, _body, response_time} ->
          %{status: status, response_time: response_time, healthy: status == 200}
        {:error, reason} ->
          %{error: reason, healthy: false}
      end)

      healthy_endpoints = Enum.count(endpoint_results, fn result ->
        Map.get(result, :healthy, false)
      end)

      avg_response_time = endpoint_results
        |> Enum.filter(fn result -> Map.has_key?(result, :response_time) end)
        |> Enum.map(fn result -> result.response_time end)
        |> case do
          [] -> 0
          times -> Enum.sum(times) / length(times)
        end

      # Score based on endpoint availability and response time
      availability_score = (healthy_endpoints / length(endpoint_checks)) * 100
      response_score = score_response_time(avg_response_time)

      overall_score = (availability_score + response_score) / 2

      status = cond do
        overall_score >= 80 -> :healthy
        overall_score >= 60 -> :degraded
        true -> :unhealthy
      end

      %{
        status: status,
        score: overall_score,
        details: %{
          endpoints: endpoint_results,
          healthy_endpoints: healthy_endpoints,
          total_endpoints: length(endpoint_checks),
          avg_response_time_ms: avg_response_time
        },
        checked_at: DateTime.utc_now()
      }
    rescue
      error ->
        %{
          status: :unhealthy,
          score: 0,
          error: error,
          checked_at: DateTime.utc_now()
        }
    end
  end

  @doc """
  Check external dependencies health.
  """
  def check_external_dependencies(correlation_id) do
    Logger.debug("Checking external dependencies", correlation_id: correlation_id)

    # Define external dependencies
    dependencies = [
      %{name: "PostgreSQL", type: :database, check_fn: &check_postgres_connection/1},
      %{name: "Redis", type: :cache, check_fn: &check_redis_connection/1},
      %{name: "Meilisearch", type: :search, check_fn: &check_meilisearch_connection/1}
    ]

    dependency_tasks = Enum.map(dependencies, fn dep ->
      Task.async(fn ->
        try do
          start_time = System.monotonic_time(:microsecond)
          result = dep.check_fn.(correlation_id)
          end_time = System.monotonic_time(:microsecond)

          response_time = (end_time - start_time) / 1000

          case result do
            :ok ->
              %{
                name: dep.name,
                type: dep.type,
                status: :healthy,
                response_time_ms: response_time
              }
            {:error, reason} ->
              %{
                name: dep.name,
                type: dep.type,
                status: :unhealthy,
                error: reason,
                response_time_ms: response_time
              }
          end
        rescue
          error ->
            %{
              name: dep.name,
              type: dep.type,
              status: :unhealthy,
              error: error
            }
        end
      end)
    end)

    dependency_results = Task.await_many(dependency_tasks, @dependency_check_timeout)

    healthy_dependencies = Enum.count(dependency_results, fn result ->
      result.status == :healthy
    end)

    overall_score = (healthy_dependencies / length(dependencies)) * 100

    status = cond do
      healthy_dependencies == length(dependencies) -> :healthy
      healthy_dependencies >= length(dependencies) / 2 -> :degraded
      true -> :unhealthy
    end

    %{
      status: status,
      score: overall_score,
      dependencies: dependency_results,
      summary: %{
        total_dependencies: length(dependencies),
        healthy_dependencies: healthy_dependencies
      },
      checked_at: DateTime.utc_now()
    }
  end

  # Helper functions for health checking

  defp determine_overall_health(health_results) do
    scores = Enum.map(health_results, fn result ->
      Map.get(result, :score, 0)
    end)

    overall_score = Enum.sum(scores) / length(scores)

    status = cond do
      overall_score >= 80 -> :healthy
      overall_score >= 60 -> :degraded
      true -> :unhealthy
    end

    %{status: status, score: overall_score}
  end

  defp generate_health_recommendations(health_results) do
    recommendations = []

    # Add recommendations based on health results
    recommendations = health_results
      |> Enum.reduce(recommendations, fn result, acc ->
        case {result.status, Map.get(result, :details)} do
          {:unhealthy, _} ->
            ["Investigate unhealthy components immediately" | acc]
          {:degraded, details} when is_map(details) ->
            case find_degraded_aspects(details) do
              [] -> acc
              aspects -> ["Address degraded aspects: #{Enum.join(aspects, ", ")}" | acc]
            end
          _ ->
            acc
        end
      end)

    Enum.uniq(recommendations)
  end

  defp find_degraded_aspects(details) do
    details
    |> Enum.filter(fn {_key, value} ->
      is_map(value) and Map.get(value, :score, 100) < 80
    end)
    |> Enum.map(fn {key, _value} -> to_string(key) end)
  end

  defp score_metric(value, warning_threshold, critical_threshold) do
    cond do
      value <= warning_threshold -> 100
      value <= critical_threshold -> 100 - ((value - warning_threshold) / (critical_threshold - warning_threshold)) * 40
      true -> 0
    end
  end

  defp score_response_time(time_ms) do
    cond do
      time_ms <= 100 -> 100
      time_ms <= 500 -> 100 - ((time_ms - 100) / 400) * 30
      time_ms <= 1000 -> 70 - ((time_ms - 500) / 500) * 30
      true -> 40
    end
  end

  defp score_analytics_metrics(metrics) do
    # Score based on completeness and freshness of metrics
    case metrics do
      %{operations: ops, latency: lat} when is_number(ops) and is_number(lat) -> 100
      %{operations: ops} when is_number(ops) -> 80
      _ -> 40
    end
  end

  defp check_analytics_data_freshness do
    # Check if analytics data is fresh (within last minute)
    # This would check internal analytics timestamps
    100 # Placeholder
  end

  # Adapter-specific health checks
  defp check_ets_adapter_health(_correlation_id) do
    # Test ETS operations
    test_key = "health_check_#{:erlang.unique_integer()}"
    test_value = "health_data"

    case PrismaticStorage.put(:ets_cache, test_key, test_value) do
      {:ok, _} ->
        case PrismaticStorage.get(:ets_cache, test_key) do
          {:ok, ^test_value} ->
            PrismaticStorage.delete(:ets_cache, test_key)
            {:ok, %{score: 100, operations: [:put, :get, :delete]}}
          {:error, reason} ->
            {:error, {:get_failed, reason}}
        end
      {:error, reason} ->
        {:error, {:put_failed, reason}}
    end
  end

  defp check_postgres_adapter_health(_correlation_id) do
    # Test PostgreSQL operations
    # This would perform actual database health checks
    {:ok, %{score: 100, connection_pool: :healthy}}
  end

  defp check_redis_adapter_health(_correlation_id) do
    # Test Redis operations
    {:ok, %{score: 100, connection: :healthy}}
  end

  defp check_meilisearch_adapter_health(_correlation_id) do
    # Test Meilisearch operations
    {:ok, %{score: 100, index_status: :healthy}}
  end

  defp check_kuzudb_adapter_health(_correlation_id) do
    # Test KuzuDB operations
    {:ok, %{score: 100, graph_status: :healthy}}
  end

  # External dependency checks
  defp check_postgres_connection(_correlation_id) do
    # Test PostgreSQL connection
    :ok
  end

  defp check_redis_connection(_correlation_id) do
    # Test Redis connection
    :ok
  end

  defp check_meilisearch_connection(_correlation_id) do
    # Test Meilisearch connection
    :ok
  end

  # Web endpoint checking
  defp check_web_endpoint(path, _correlation_id) do
    # Perform HTTP request to endpoint
    start_time = System.monotonic_time(:microsecond)

    # Mock HTTP request
    :timer.sleep(50) # Simulate request time

    end_time = System.monotonic_time(:microsecond)
    response_time = (end_time - start_time) / 1000

    {:ok, 200, "OK", response_time}
  end

  # Utility functions
  defp get_scheduler_utilization do
    # Get CPU/scheduler utilization
    0.25 # 25% utilization
  end

  defp get_available_memory do
    # Get available system memory
    1024 * 1024 * 1024 # 1GB
  end

  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end
```

### 3. **Configuration Management Patterns**

Environment-specific configuration management for production deployments.

```elixir
defmodule PrismaticPlatform.Config do
  @moduledoc """
  Centralized configuration management for production deployments.
  Handles environment-specific settings, secrets, and feature flags.
  """

  @doc """
  Get production configuration for the entire platform.
  """
  def get_production_config(environment \\ :prod) do
    base_config = get_base_config()
    env_config = get_environment_config(environment)
    secrets_config = get_secrets_config(environment)

    deep_merge([base_config, env_config, secrets_config])
  end

  defp get_base_config do
    %{
      platform: %{
        name: "Prismatic Platform",
        version: Application.spec(:prismatic_platform, :vsn) |> to_string(),
        environment: :prod,
        correlation_tracking: true,
        telemetry_enabled: true
      },

      storage: %{
        adapters: %{
          ets_cache: %{
            module: PrismaticStorageEts,
            config: %{
              table_name: :prismatic_cache,
              table_options: [:named_table, :public, :set, {:read_concurrency, true}],
              max_size: 10_000_000, # 10M entries
              ttl_enabled: true,
              default_ttl: 3600 # 1 hour
            },
            health_check_interval: 30_000,
            circuit_breaker: %{
              enabled: true,
              failure_threshold: 5,
              timeout: 60_000
            }
          },

          postgres_db: %{
            module: PrismaticStorageEcto,
            config: %{
              # Database connection details from secrets
              pool_size: 20,
              pool_timeout: 30_000,
              ownership_timeout: 60_000,
              queue_target: 5000,
              queue_interval: 5000,
              migration_on_startup: true
            },
            health_check_interval: 60_000,
            circuit_breaker: %{
              enabled: true,
              failure_threshold: 3,
              timeout: 120_000
            }
          },

          redis_cache: %{
            module: PrismaticStorageRedis,
            config: %{
              # Redis connection details from secrets
              pool_size: 10,
              timeout: 5000,
              reconnect_interval: 1000,
              max_reconnect_attempts: 5
            },
            health_check_interval: 30_000,
            circuit_breaker: %{
              enabled: true,
              failure_threshold: 5,
              timeout: 60_000
            }
          },

          meilisearch: %{
            module: PrismaticStorageMeilisearch,
            config: %{
              # Meilisearch connection from secrets
              index_prefix: "prismatic_",
              search_timeout: 10_000,
              indexing_timeout: 30_000,
              max_results: 1000
            },
            health_check_interval: 60_000,
            circuit_breaker: %{
              enabled: true,
              failure_threshold: 3,
              timeout: 120_000
            }
          },

          kuzudb: %{
            module: PrismaticStorageKuzudb,
            config: %{
              # KuzuDB connection from secrets
              query_timeout: 30_000,
              transaction_timeout: 60_000,
              max_connections: 5
            },
            health_check_interval: 60_000,
            circuit_breaker: %{
              enabled: true,
              failure_threshold: 3,
              timeout: 120_000
            }
          }
        },

        telemetry: %{
          enabled: true,
          events: [
            [:prismatic_storage, :operation, :start],
            [:prismatic_storage, :operation, :stop],
            [:prismatic_storage, :operation, :exception],
            [:prismatic_storage, :adapter, :health_check],
            [:prismatic_storage, :migration, :start],
            [:prismatic_storage, :migration, :stop]
          ],
          metrics_collection_interval: 10_000,
          metrics_retention_hours: 24
        }
      },

      analytics: %{
        collection_enabled: true,
        collection_interval: 5_000,
        aggregation_interval: 60_000,
        retention_policy: %{
          raw_metrics: "24 hours",
          hourly_aggregates: "30 days",
          daily_aggregates: "1 year"
        },
        storage_backend: :ets_cache,
        export_enabled: true,
        export_formats: [:prometheus, :json, :csv]
      },

      web: %{
        endpoint: %{
          port: 4000,
          ip: {0, 0, 0, 0},
          server: true,
          render_errors: [view: PrismaticWebWeb.ErrorView, accepts: ~w(html json)],
          pubsub_server: Prismatic.PubSub,
          live_view: [signing_salt: "SECRET_SALT"], # From secrets
          session_options: [
            store: :cookie,
            key: "_prismatic_key",
            signing_salt: "SECRET_SALT" # From secrets
          ]
        },

        live_view: %{
          enabled: true,
          signing_salt: "SECRET_SALT", # From secrets
          auto_refresh_interval: 5_000,
          chart_update_interval: 2_000
        },

        api: %{
          enabled: true,
          rate_limiting: %{
            enabled: true,
            requests_per_minute: 1000,
            burst_size: 100
          },
          authentication: %{
            enabled: true,
            token_ttl: 3600,
            refresh_token_ttl: 86400
          },
          cors: %{
            enabled: true,
            origins: ["https://dashboard.prismatic.com"],
            methods: ["GET", "POST", "PUT", "DELETE"],
            headers: ["Content-Type", "Authorization"]
          }
        },

        static_assets: %{
          cache_control: "public, max-age=31536000",
          compression: true,
          etag: true,
          gzip: true
        }
      },

      monitoring: %{
        telemetry: %{
          enabled: true,
          reporters: [:prometheus, :statsd],
          prometheus: %{
            port: 9090,
            path: "/metrics"
          },
          statsd: %{
            # StatsD configuration from secrets
          }
        },

        logging: %{
          level: :info,
          structured: true,
          correlation_id_tracking: true,
          sampling_rate: 1.0,
          backends: [:console, :file, :remote],
          file: %{
            path: "/var/log/prismatic/app.log",
            rotate: true,
            max_size: "100MB",
            keep_files: 10
          }
        },

        health_checks: %{
          enabled: true,
          interval: 30_000,
          endpoints: ["/health", "/ready", "/metrics"],
          comprehensive_check_interval: 300_000
        },

        alerting: %{
          enabled: true,
          channels: [:slack, :email, :webhook],
          thresholds: %{
            error_rate: 0.05, # 5%
            response_time_p99: 1000, # 1 second
            memory_utilization: 0.85, # 85%
            cpu_utilization: 0.80 # 80%
          }
        }
      },

      deployment: %{
        strategy: :rolling,
        batch_size: 2,
        health_check_timeout: 60_000,
        rollback_on_failure: true,
        canary: %{
          enabled: false,
          percentage: 10,
          duration: 300_000 # 5 minutes
        },
        blue_green: %{
          enabled: false,
          switch_delay: 60_000
        }
      }
    }
  end

  defp get_environment_config(:prod) do
    %{
      storage: %{
        adapters: %{
          postgres_db: %{
            config: %{
              pool_size: 50, # Increased for production
              log: false # Disable query logging in production
            }
          },
          redis_cache: %{
            config: %{
              pool_size: 20 # Increased for production
            }
          }
        }
      },

      web: %{
        endpoint: %{
          url: [host: System.get_env("PHX_HOST") || "prismatic.com", port: 443],
          https: [
            port: 443,
            cipher_suite: :strong,
            certfile: System.get_env("SSL_CERT_FILE"),
            keyfile: System.get_env("SSL_KEY_FILE"),
            # Additional SSL options
            otp_app: :prismatic_web,
            versions: [:"tlsv1.3", :"tlsv1.2"]
          ],
          force_ssl: [rewrite_on: [:x_forwarded_proto]],
          cache_static_manifest: "priv/static/cache_manifest.json"
        }
      },

      monitoring: %{
        logging: %{
          level: :info,
          backends: [:console, :file, :remote]
        }
      }
    }
  end

  defp get_environment_config(:staging) do
    %{
      storage: %{
        adapters: %{
          postgres_db: %{
            config: %{
              pool_size: 10,
              log: true # Enable query logging in staging
            }
          }
        }
      },

      web: %{
        endpoint: %{
          url: [host: "staging.prismatic.com", port: 443]
        }
      },

      monitoring: %{
        logging: %{
          level: :debug,
          backends: [:console, :file]
        }
      }
    }
  end

  defp get_environment_config(:dev) do
    %{
      storage: %{
        adapters: %{
          postgres_db: %{
            config: %{
              pool_size: 5,
              log: true,
              show_sensitive_data_on_connection_error: true
            }
          }
        }
      },

      web: %{
        endpoint: %{
          url: [host: "localhost", port: 4000],
          debug_errors: true,
          code_reloader: true,
          check_origin: false,
          watchers: [
            node: ["node_modules/webpack/bin/webpack.js", "--mode", "development", "--watch-stdin",
                   cd: Path.expand("../assets", __DIR__)]
          ]
        }
      },

      monitoring: %{
        logging: %{
          level: :debug,
          backends: [:console]
        }
      }
    }
  end

  defp get_secrets_config(environment) do
    # Load secrets from secure storage (Vault, AWS Secrets Manager, etc.)
    secrets = load_secrets(environment)

    %{
      storage: %{
        adapters: %{
          postgres_db: %{
            config: %{
              hostname: secrets["DATABASE_HOST"],
              port: String.to_integer(secrets["DATABASE_PORT"] || "5432"),
              database: secrets["DATABASE_NAME"],
              username: secrets["DATABASE_USER"],
              password: secrets["DATABASE_PASSWORD"],
              ssl: String.to_existing_atom(secrets["DATABASE_SSL"] || "true"),
              ssl_opts: [
                verify: :verify_peer,
                cacertfile: secrets["DATABASE_CA_CERT"],
                certfile: secrets["DATABASE_CLIENT_CERT"],
                keyfile: secrets["DATABASE_CLIENT_KEY"]
              ]
            }
          },

          redis_cache: %{
            config: %{
              host: secrets["REDIS_HOST"],
              port: String.to_integer(secrets["REDIS_PORT"] || "6379"),
              password: secrets["REDIS_PASSWORD"],
              database: String.to_integer(secrets["REDIS_DATABASE"] || "0"),
              ssl: String.to_existing_atom(secrets["REDIS_SSL"] || "false")
            }
          },

          meilisearch: %{
            config: %{
              host: secrets["MEILISEARCH_HOST"],
              port: String.to_integer(secrets["MEILISEARCH_PORT"] || "7700"),
              api_key: secrets["MEILISEARCH_API_KEY"],
              ssl: String.to_existing_atom(secrets["MEILISEARCH_SSL"] || "true")
            }
          },

          kuzudb: %{
            config: %{
              database_path: secrets["KUZUDB_PATH"] || "/var/lib/kuzu/prismatic.db"
            }
          }
        }
      },

      web: %{
        endpoint: %{
          secret_key_base: secrets["SECRET_KEY_BASE"],
          live_view: [signing_salt: secrets["LIVE_VIEW_SALT"]],
          session_options: [signing_salt: secrets["SESSION_SALT"]]
        }
      },

      monitoring: %{
        telemetry: %{
          statsd: %{
            host: secrets["STATSD_HOST"],
            port: String.to_integer(secrets["STATSD_PORT"] || "8125")
          }
        },

        alerting: %{
          slack: %{
            webhook_url: secrets["SLACK_WEBHOOK_URL"]
          },
          email: %{
            smtp_host: secrets["SMTP_HOST"],
            smtp_port: String.to_integer(secrets["SMTP_PORT"] || "587"),
            smtp_username: secrets["SMTP_USERNAME"],
            smtp_password: secrets["SMTP_PASSWORD"]
          }
        }
      }
    }
  end

  defp load_secrets(environment) do
    # This would integrate with your secrets management system
    case environment do
      :prod ->
        load_production_secrets()
      :staging ->
        load_staging_secrets()
      :dev ->
        load_development_secrets()
    end
  end

  defp load_production_secrets do
    # Load from AWS Secrets Manager, HashiCorp Vault, etc.
    %{
      "DATABASE_HOST" => System.get_env("DATABASE_HOST"),
      "DATABASE_PORT" => System.get_env("DATABASE_PORT"),
      "DATABASE_NAME" => System.get_env("DATABASE_NAME"),
      "DATABASE_USER" => System.get_env("DATABASE_USER"),
      "DATABASE_PASSWORD" => System.get_env("DATABASE_PASSWORD"),
      "DATABASE_SSL" => System.get_env("DATABASE_SSL"),
      "REDIS_HOST" => System.get_env("REDIS_HOST"),
      "REDIS_PORT" => System.get_env("REDIS_PORT"),
      "REDIS_PASSWORD" => System.get_env("REDIS_PASSWORD"),
      "SECRET_KEY_BASE" => System.get_env("SECRET_KEY_BASE"),
      "LIVE_VIEW_SALT" => System.get_env("LIVE_VIEW_SALT"),
      "SESSION_SALT" => System.get_env("SESSION_SALT")
    }
  end

  defp load_staging_secrets do
    # Similar to production but with staging-specific values
    load_production_secrets()
  end

  defp load_development_secrets do
    # Development defaults
    %{
      "DATABASE_HOST" => "localhost",
      "DATABASE_PORT" => "5432",
      "DATABASE_NAME" => "prismatic_dev",
      "DATABASE_USER" => "postgres",
      "DATABASE_PASSWORD" => "postgres",
      "DATABASE_SSL" => "false",
      "REDIS_HOST" => "localhost",
      "REDIS_PORT" => "6379",
      "REDIS_PASSWORD" => nil,
      "SECRET_KEY_BASE" => String.duplicate("dev", 21),
      "LIVE_VIEW_SALT" => "dev_live_view_salt",
      "SESSION_SALT" => "dev_session_salt"
    }
  end

  defp deep_merge(configs) when is_list(configs) do
    Enum.reduce(configs, %{}, &deep_merge/2)
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _key, left_val, right_val ->
      case {left_val, right_val} do
        {left_map, right_map} when is_map(left_map) and is_map(right_map) ->
          deep_merge(left_map, right_map)
        {_left, right} ->
          right
      end
    end)
  end

  defp deep_merge(_left, right), do: right
end
```

### 4. **Monitoring and Observability Setup**

Comprehensive monitoring configuration for production deployments.

```bash
#!/bin/bash
# monitoring-setup.sh - Setup monitoring infrastructure

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENVIRONMENT="${1:-prod}"
CORRELATION_ID="monitoring-setup-$(date +%s)"

echo "Setting up monitoring infrastructure for environment: $ENVIRONMENT"
echo "Correlation ID: $CORRELATION_ID"

# Function to log with correlation ID
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$CORRELATION_ID] $1"
}

# Setup Prometheus monitoring
setup_prometheus() {
    log "Setting up Prometheus monitoring"

    # Create Prometheus configuration
    cat > /etc/prometheus/prometheus.yml <<EOF
global:
  scrape_interval: 15s
  evaluation_interval: 15s

rule_files:
  - "prismatic_alerts.yml"

scrape_configs:
  - job_name: 'prismatic-platform'
    static_configs:
      - targets: ['localhost:9090']
    metrics_path: '/metrics'
    scrape_interval: 10s

  - job_name: 'prismatic-storage'
    static_configs:
      - targets: ['localhost:4000']
    metrics_path: '/metrics'
    scrape_interval: 10s

  - job_name: 'prismatic-web'
    static_configs:
      - targets: ['localhost:4001']
    metrics_path: '/metrics'
    scrape_interval: 10s

alerting:
  alertmanagers:
    - static_configs:
        - targets:
          - alertmanager:9093
EOF

    # Create alerting rules
    cat > /etc/prometheus/prismatic_alerts.yml <<EOF
groups:
- name: prismatic.rules
  rules:

  # High error rate alert
  - alert: HighErrorRate
    expr: |
      (
        rate(prismatic_storage_operation_exceptions_total[5m]) /
        rate(prismatic_storage_operation_total[5m])
      ) > 0.05
    for: 2m
    labels:
      severity: warning
      correlation_id: "$CORRELATION_ID"
    annotations:
      summary: "High error rate detected"
      description: "Error rate is {{ \$value | humanizePercentage }} for the last 5 minutes"

  # High response time alert
  - alert: HighResponseTime
    expr: |
      histogram_quantile(0.99,
        rate(prismatic_storage_operation_duration_seconds_bucket[5m])
      ) > 1.0
    for: 5m
    labels:
      severity: warning
      correlation_id: "$CORRELATION_ID"
    annotations:
      summary: "High response time detected"
      description: "99th percentile response time is {{ \$value | humanizeDuration }}"

  # Memory usage alert
  - alert: HighMemoryUsage
    expr: |
      (
        prismatic_platform_memory_used_bytes /
        prismatic_platform_memory_total_bytes
      ) > 0.85
    for: 5m
    labels:
      severity: critical
      correlation_id: "$CORRELATION_ID"
    annotations:
      summary: "High memory usage detected"
      description: "Memory usage is {{ \$value | humanizePercentage }}"

  # Adapter health alert
  - alert: AdapterUnhealthy
    expr: prismatic_storage_adapter_healthy == 0
    for: 1m
    labels:
      severity: critical
      correlation_id: "$CORRELATION_ID"
    annotations:
      summary: "Storage adapter unhealthy"
      description: "Adapter {{ \$labels.adapter }} is unhealthy"

  # Cross-domain communication failure
  - alert: CrossDomainCommunicationFailure
    expr: |
      increase(prismatic_platform_cross_domain_event_failures_total[5m]) > 10
    for: 2m
    labels:
      severity: warning
      correlation_id: "$CORRELATION_ID"
    annotations:
      summary: "Cross-domain communication failures detected"
      description: "{{ \$value }} cross-domain communication failures in the last 5 minutes"
EOF

    # Start Prometheus
    systemctl enable prometheus
    systemctl restart prometheus

    log "Prometheus setup completed"
}

# Setup Grafana dashboards
setup_grafana() {
    log "Setting up Grafana dashboards"

    # Create Prismatic Platform dashboard
    cat > /var/lib/grafana/dashboards/prismatic-platform.json <<EOF
{
  "dashboard": {
    "id": null,
    "title": "Prismatic Platform Overview",
    "tags": ["prismatic", "platform"],
    "timezone": "browser",
    "panels": [
      {
        "id": 1,
        "title": "Operations per Second",
        "type": "stat",
        "targets": [
          {
            "expr": "rate(prismatic_storage_operation_total[1m])",
            "legendFormat": "{{adapter}}"
          }
        ],
        "gridPos": {"h": 8, "w": 12, "x": 0, "y": 0}
      },
      {
        "id": 2,
        "title": "Response Time Distribution",
        "type": "histogram",
        "targets": [
          {
            "expr": "histogram_quantile(0.50, rate(prismatic_storage_operation_duration_seconds_bucket[5m]))",
            "legendFormat": "50th percentile"
          },
          {
            "expr": "histogram_quantile(0.95, rate(prismatic_storage_operation_duration_seconds_bucket[5m]))",
            "legendFormat": "95th percentile"
          },
          {
            "expr": "histogram_quantile(0.99, rate(prismatic_storage_operation_duration_seconds_bucket[5m]))",
            "legendFormat": "99th percentile"
          }
        ],
        "gridPos": {"h": 8, "w": 12, "x": 12, "y": 0}
      },
      {
        "id": 3,
        "title": "System Health",
        "type": "stat",
        "targets": [
          {
            "expr": "prismatic_platform_health_score",
            "legendFormat": "Overall Health Score"
          }
        ],
        "gridPos": {"h": 8, "w": 24, "x": 0, "y": 8}
      },
      {
        "id": 4,
        "title": "Cross-Domain Event Flow",
        "type": "graph",
        "targets": [
          {
            "expr": "rate(prismatic_platform_cross_domain_event_total[1m])",
            "legendFormat": "{{domain}}"
          }
        ],
        "gridPos": {"h": 8, "w": 24, "x": 0, "y": 16}
      }
    ],
    "time": {
      "from": "now-1h",
      "to": "now"
    },
    "refresh": "5s"
  }
}
EOF

    # Import dashboard
    curl -X POST \
      http://admin:admin@localhost:3000/api/dashboards/db \
      -H 'Content-Type: application/json' \
      -d @/var/lib/grafana/dashboards/prismatic-platform.json

    log "Grafana dashboards setup completed"
}

# Setup log aggregation
setup_logging() {
    log "Setting up log aggregation"

    # Configure Fluent Bit for log collection
    cat > /etc/fluent-bit/fluent-bit.conf <<EOF
[SERVICE]
    Flush         1
    Log_Level     info
    Daemon        off
    Parsers_File  parsers.conf

[INPUT]
    Name              tail
    Path              /var/log/prismatic/*.log
    Parser            json
    Tag               prismatic.*
    Refresh_Interval  5

[FILTER]
    Name    grep
    Match   prismatic.*
    Regex   correlation_id $CORRELATION_ID

[OUTPUT]
    Name  es
    Match prismatic.*
    Host  elasticsearch
    Port  9200
    Index prismatic-logs
    Type  _doc
EOF

    # Start Fluent Bit
    systemctl enable fluent-bit
    systemctl restart fluent-bit

    log "Log aggregation setup completed"
}

# Setup health check endpoints
setup_health_checks() {
    log "Setting up health check endpoints"

    # Create health check script
    cat > /usr/local/bin/prismatic-health-check <<EOF
#!/bin/bash
# Health check script for Prismatic Platform

CORRELATION_ID="health-check-\$(date +%s)"
HEALTH_CHECK_URL="http://localhost:4000/health"
TIMEOUT=10

# Function to check endpoint
check_endpoint() {
    local url=\$1
    local name=\$2

    if curl -f -m \$TIMEOUT -H "X-Correlation-ID: \$CORRELATION_ID" "\$url" > /dev/null 2>&1; then
        echo "✓ \$name is healthy"
        return 0
    else
        echo "✗ \$name is unhealthy"
        return 1
    fi
}

# Check all endpoints
echo "Prismatic Platform Health Check (Correlation ID: \$CORRELATION_ID)"
echo "=================================================================="

OVERALL_STATUS=0

check_endpoint "http://localhost:4000/health" "Web Interface" || OVERALL_STATUS=1
check_endpoint "http://localhost:4000/api/health" "API Endpoint" || OVERALL_STATUS=1
check_endpoint "http://localhost:9090/metrics" "Metrics Endpoint" || OVERALL_STATUS=1

# Check storage adapters
for adapter in ets_cache postgres_db redis_cache meilisearch kuzudb; do
    check_endpoint "http://localhost:4000/api/adapters/\$adapter/health" "Storage Adapter: \$adapter" || OVERALL_STATUS=1
done

if [ \$OVERALL_STATUS -eq 0 ]; then
    echo "=================================================================="
    echo "✓ All systems healthy"
    exit 0
else
    echo "=================================================================="
    echo "✗ Some systems are unhealthy"
    exit 1
fi
EOF

    chmod +x /usr/local/bin/prismatic-health-check

    # Create systemd service for periodic health checks
    cat > /etc/systemd/system/prismatic-health-check.service <<EOF
[Unit]
Description=Prismatic Platform Health Check
After=network.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/prismatic-health-check
StandardOutput=journal
StandardError=journal
EOF

    cat > /etc/systemd/system/prismatic-health-check.timer <<EOF
[Unit]
Description=Run Prismatic Platform Health Check every 30 seconds
Requires=prismatic-health-check.service

[Timer]
OnCalendar=*:*:0/30
Persistent=true

[Install]
WantedBy=timers.target
EOF

    systemctl enable prismatic-health-check.timer
    systemctl start prismatic-health-check.timer

    log "Health check endpoints setup completed"
}

# Setup alerting
setup_alerting() {
    log "Setting up alerting system"

    # Configure Alertmanager
    cat > /etc/alertmanager/alertmanager.yml <<EOF
global:
  smtp_smarthost: 'localhost:587'
  smtp_from: 'alerts@prismatic.com'

route:
  group_by: ['alertname']
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 1h
  receiver: 'web.hook'

receivers:
- name: 'web.hook'
  slack_configs:
  - api_url: '${SLACK_WEBHOOK_URL}'
    channel: '#alerts'
    title: 'Prismatic Platform Alert'
    text: |
      {{ range .Alerts }}
      Alert: {{ .Annotations.summary }}
      Description: {{ .Annotations.description }}
      Correlation ID: {{ .Labels.correlation_id }}
      {{ end }}

- name: 'critical'
  email_configs:
  - to: 'ops@prismatic.com'
    subject: 'CRITICAL: Prismatic Platform Alert'
    body: |
      {{ range .Alerts }}
      Alert: {{ .Annotations.summary }}
      Description: {{ .Annotations.description }}
      Correlation ID: {{ .Labels.correlation_id }}
      {{ end }}

inhibit_rules:
- source_match:
    severity: 'critical'
  target_match:
    severity: 'warning'
  equal: ['alertname']
EOF

    systemctl enable alertmanager
    systemctl restart alertmanager

    log "Alerting system setup completed"
}

# Main setup function
main() {
    log "Starting monitoring setup for environment: $ENVIRONMENT"

    case $ENVIRONMENT in
        prod|production)
            log "Setting up production monitoring"
            setup_prometheus
            setup_grafana
            setup_logging
            setup_health_checks
            setup_alerting
            ;;
        staging)
            log "Setting up staging monitoring"
            setup_prometheus
            setup_grafana
            setup_health_checks
            ;;
        dev|development)
            log "Setting up development monitoring"
            setup_prometheus
            setup_health_checks
            ;;
        *)
            log "Unknown environment: $ENVIRONMENT"
            exit 1
            ;;
    esac

    log "Monitoring setup completed successfully"

    # Verify setup
    log "Verifying monitoring setup..."
    sleep 10

    if /usr/local/bin/prismatic-health-check; then
        log "✓ Monitoring setup verification successful"
    else
        log "✗ Monitoring setup verification failed"
        exit 1
    fi
}

# Run main function
main "$@"
```

### 5. **Rollback and Recovery Procedures**

Automated rollback procedures for failed deployments.

```bash
#!/bin/bash
# rollback-deployment.sh - Automated rollback procedures

set -euo pipefail

DEPLOYMENT_ID="${1:-}"
TARGET_VERSION="${2:-}"
CORRELATION_ID="rollback-$(date +%s)"

if [[ -z "$DEPLOYMENT_ID" ]]; then
    echo "Usage: $0 <deployment_id> [target_version]"
    echo "Example: $0 deploy_1632123456_abc123 v1.2.3"
    exit 1
fi

# Function to log with correlation ID
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$CORRELATION_ID] $1"
}

# Function to check command success
check_success() {
    if [[ $? -eq 0 ]]; then
        log "✓ $1 completed successfully"
    else
        log "✗ $1 failed"
        exit 1
    fi
}

# Get deployment information
get_deployment_info() {
    log "Getting deployment information for: $DEPLOYMENT_ID"

    # This would query your deployment database/registry
    CURRENT_VERSION=$(kubectl get deployment prismatic-platform -o jsonpath='{.spec.template.spec.containers[0].image}' | cut -d':' -f2)

    if [[ -z "$TARGET_VERSION" ]]; then
        # Get previous successful deployment
        TARGET_VERSION=$(get_previous_successful_version "$DEPLOYMENT_ID")

        if [[ -z "$TARGET_VERSION" ]]; then
            log "✗ No previous successful version found for rollback"
            exit 1
        fi
    fi

    log "Current version: $CURRENT_VERSION"
    log "Target rollback version: $TARGET_VERSION"
}

# Get previous successful version
get_previous_successful_version() {
    local deployment_id=$1

    # Query deployment history (this would be implemented based on your deployment tracking)
    # For example, from a database or configuration management system
    echo "v1.2.3" # Placeholder
}

# Validate rollback version
validate_rollback_version() {
    log "Validating rollback version: $TARGET_VERSION"

    # Check if the target version exists
    if ! kubectl get deployment prismatic-platform --dry-run=client -o yaml | grep -q "image.*:$TARGET_VERSION"; then
        # Check if image exists in registry
        if ! docker manifest inspect "prismatic-platform:$TARGET_VERSION" > /dev/null 2>&1; then
            log "✗ Target version $TARGET_VERSION not found in registry"
            exit 1
        fi
    fi

    check_success "Rollback version validation"
}

# Create rollback checkpoint
create_rollback_checkpoint() {
    log "Creating rollback checkpoint"

    # Backup current configuration
    mkdir -p "/var/backups/prismatic/rollback-$CORRELATION_ID"

    # Export current Kubernetes configuration
    kubectl get all -n prismatic -o yaml > "/var/backups/prismatic/rollback-$CORRELATION_ID/current-k8s-config.yaml"

    # Backup current environment variables
    kubectl get configmap prismatic-config -o yaml > "/var/backups/prismatic/rollback-$CORRELATION_ID/current-config.yaml"

    # Backup current secrets (metadata only for security)
    kubectl get secrets -n prismatic -o name > "/var/backups/prismatic/rollback-$CORRELATION_ID/current-secrets-list.txt"

    check_success "Rollback checkpoint creation"
}

# Stop traffic to current version
stop_traffic() {
    log "Stopping traffic to current version"

    # Update load balancer to stop sending traffic
    kubectl patch service prismatic-platform -p '{"spec":{"selector":{"version":"maintenance"}}}'

    # Wait for connections to drain
    log "Waiting for connections to drain..."
    sleep 30

    check_success "Traffic stopping"
}

# Rollback storage domain
rollback_storage_domain() {
    log "Rolling back storage domain to version: $TARGET_VERSION"

    # Rollback storage adapters in reverse dependency order
    local adapters=("kuzudb" "meilisearch" "redis" "ecto" "ets" "core")

    for adapter in "${adapters[@]}"; do
        log "Rolling back storage adapter: $adapter"

        kubectl set image deployment/prismatic-storage-$adapter \
            prismatic-storage-$adapter=prismatic-storage-$adapter:$TARGET_VERSION

        # Wait for rollout
        kubectl rollout status deployment/prismatic-storage-$adapter --timeout=300s

        # Verify adapter health
        check_adapter_health "storage-$adapter"

        check_success "Storage adapter $adapter rollback"
    done

    check_success "Storage domain rollback"
}

# Rollback analytics domain
rollback_analytics_domain() {
    log "Rolling back analytics domain to version: $TARGET_VERSION"

    # Analytics is part of storage but may need separate handling
    # Restart analytics processes to ensure clean state
    kubectl delete pods -l app=prismatic-analytics

    # Wait for pods to restart
    kubectl wait --for=condition=ready pod -l app=prismatic-analytics --timeout=300s

    # Verify analytics health
    check_analytics_health

    check_success "Analytics domain rollback"
}

# Rollback web domain
rollback_web_domain() {
    log "Rolling back web domain to version: $TARGET_VERSION"

    # Rollback web application
    kubectl set image deployment/prismatic-web \
        prismatic-web=prismatic-web:$TARGET_VERSION

    # Wait for rollout
    kubectl rollout status deployment/prismatic-web --timeout=300s

    # Rollback web assets
    rollback_web_assets

    # Verify web health
    check_web_health

    check_success "Web domain rollback"
}

# Rollback web assets
rollback_web_assets() {
    log "Rolling back web assets"

    # Get asset version for target release
    local asset_version=$(get_asset_version_for_release "$TARGET_VERSION")

    # Update CDN or asset storage to point to previous version
    aws s3 sync "s3://prismatic-assets/$asset_version/" "s3://prismatic-assets/current/" --delete

    # Invalidate CDN cache
    aws cloudfront create-invalidation --distribution-id E1234567890 --paths "/*"

    check_success "Web assets rollback"
}

# Database rollback (if needed)
rollback_database() {
    log "Checking if database rollback is needed"

    # Check if there are schema changes between versions that need rollback
    local schema_diff=$(check_schema_differences "$CURRENT_VERSION" "$TARGET_VERSION")

    if [[ -n "$schema_diff" ]]; then
        log "Database schema changes detected, performing rollback"

        # Create database backup before rollback
        create_database_backup

        # Run migration rollback
        kubectl exec -it deployment/prismatic-storage -- mix ecto.rollback --to "$TARGET_VERSION"

        check_success "Database rollback"
    else
        log "No database rollback needed"
    fi
}

# Verify rollback health
verify_rollback_health() {
    log "Verifying rollback health"

    local max_attempts=12
    local attempt=1

    while [[ $attempt -le $max_attempts ]]; do
        log "Health check attempt $attempt/$max_attempts"

        if check_overall_health; then
            log "✓ Rollback health verification successful"
            return 0
        fi

        if [[ $attempt -eq $max_attempts ]]; then
            log "✗ Rollback health verification failed after $max_attempts attempts"
            return 1
        fi

        log "Health check failed, waiting 30 seconds before retry..."
        sleep 30
        ((attempt++))
    done
}

# Restore traffic
restore_traffic() {
    log "Restoring traffic to rolled back version"

    # Update load balancer to send traffic to rolled back version
    kubectl patch service prismatic-platform -p "{\"spec\":{\"selector\":{\"version\":\"$TARGET_VERSION\"}}}"

    # Wait for traffic to ramp up
    sleep 60

    # Verify traffic is flowing
    check_traffic_flow

    check_success "Traffic restoration"
}

# Health check functions
check_adapter_health() {
    local adapter=$1
    local endpoint="http://prismatic-platform/api/adapters/$adapter/health"

    if curl -f -H "X-Correlation-ID: $CORRELATION_ID" "$endpoint" > /dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

check_analytics_health() {
    local endpoint="http://prismatic-platform/api/analytics/health"

    if curl -f -H "X-Correlation-ID: $CORRELATION_ID" "$endpoint" > /dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

check_web_health() {
    local endpoint="http://prismatic-platform/health"

    if curl -f -H "X-Correlation-ID: $CORRELATION_ID" "$endpoint" > /dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

check_overall_health() {
    local endpoint="http://prismatic-platform/health/comprehensive"

    local response=$(curl -s -H "X-Correlation-ID: $CORRELATION_ID" "$endpoint")
    local status=$(echo "$response" | jq -r '.overall_status')

    if [[ "$status" == "healthy" ]]; then
        return 0
    else
        log "Overall health status: $status"
        return 1
    fi
}

check_traffic_flow() {
    local endpoint="http://prismatic-platform/api/metrics"

    # Check if we're receiving traffic
    local response=$(curl -s -H "X-Correlation-ID: $CORRELATION_ID" "$endpoint")
    local operations=$(echo "$response" | jq -r '.operations_per_second')

    if [[ "$operations" != "null" ]] && [[ $(echo "$operations > 0" | bc) -eq 1 ]]; then
        log "Traffic flowing: $operations operations/second"
        return 0
    else
        log "No traffic detected"
        return 1
    fi
}

# Utility functions
get_asset_version_for_release() {
    local release_version=$1
    # This would map release versions to asset versions
    echo "$release_version-assets"
}

check_schema_differences() {
    local from_version=$1
    local to_version=$2
    # This would check for schema differences between versions
    echo "" # No differences for now
}

create_database_backup() {
    log "Creating database backup"

    local backup_name="rollback-backup-$CORRELATION_ID"
    kubectl exec -it deployment/prismatic-storage -- pg_dump prismatic > "/var/backups/prismatic/$backup_name.sql"

    check_success "Database backup creation"
}

# Cleanup function
cleanup_rollback() {
    log "Cleaning up rollback artifacts"

    # Remove old deployments
    kubectl delete replicaset -l app=prismatic-platform,version="$CURRENT_VERSION"

    # Clean up old images (keep last 3 versions)
    # This would be implemented based on your registry

    check_success "Rollback cleanup"
}

# Record rollback
record_rollback() {
    log "Recording rollback in deployment history"

    # This would update your deployment tracking system
    local rollback_record="{
        \"rollback_id\": \"$CORRELATION_ID\",
        \"original_deployment_id\": \"$DEPLOYMENT_ID\",
        \"from_version\": \"$CURRENT_VERSION\",
        \"to_version\": \"$TARGET_VERSION\",
        \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",
        \"status\": \"completed\"
    }"

    echo "$rollback_record" > "/var/log/prismatic/rollbacks/$CORRELATION_ID.json"

    check_success "Rollback recording"
}

# Send notifications
send_rollback_notifications() {
    log "Sending rollback notifications"

    local message="Prismatic Platform rollback completed successfully.
Deployment ID: $DEPLOYMENT_ID
From Version: $CURRENT_VERSION
To Version: $TARGET_VERSION
Correlation ID: $CORRELATION_ID
Time: $(date)"

    # Send Slack notification
    if [[ -n "${SLACK_WEBHOOK_URL:-}" ]]; then
        curl -X POST -H 'Content-type: application/json' \
            --data "{\"text\":\"$message\"}" \
            "$SLACK_WEBHOOK_URL"
    fi

    # Send email notification
    if [[ -n "${NOTIFICATION_EMAIL:-}" ]]; then
        echo "$message" | mail -s "Prismatic Platform Rollback Completed" "$NOTIFICATION_EMAIL"
    fi

    check_success "Rollback notifications"
}

# Main rollback procedure
main() {
    log "Starting rollback procedure for deployment: $DEPLOYMENT_ID"

    # Phase 1: Preparation
    get_deployment_info
    validate_rollback_version
    create_rollback_checkpoint

    # Phase 2: Traffic management
    stop_traffic

    # Phase 3: Rollback domains (reverse order of deployment)
    rollback_web_domain
    rollback_analytics_domain
    rollback_storage_domain

    # Phase 4: Database rollback (if needed)
    rollback_database

    # Phase 5: Verification
    verify_rollback_health

    # Phase 6: Traffic restoration
    restore_traffic

    # Phase 7: Cleanup and notification
    cleanup_rollback
    record_rollback
    send_rollback_notifications

    log "✓ Rollback completed successfully"
    log "Platform rolled back from $CURRENT_VERSION to $TARGET_VERSION"
    log "Correlation ID: $CORRELATION_ID"
}

# Execute main function
main "$@"
```

These deployment patterns provide a comprehensive foundation for production deployment of the
Prismatic Platform, ensuring reliable, monitored, and recoverable deployments across all domains
with proper health checking, configuration management, and rollback capabilities.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
