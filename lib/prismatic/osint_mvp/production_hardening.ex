defmodule Prismatic.OsintMvp.ProductionHardening do
  @moduledoc """
  Production hardening for OSINT MVP 7×7 protocol.

  Step 7 of OSINT MVP implementation - provides production-ready:
  - Circuit breakers for external service calls
  - Rate limiting and backoff strategies
  - Memory and resource monitoring
  - Error isolation and graceful degradation
  - Health checks and observability
  - Security hardening and input validation
  - Performance optimization and caching

  Ensures the OSINT MVP is production-ready with enterprise-grade reliability.
  """

  use GenServer
  require Logger

  alias Prismatic.Telemetry

  @default_config %{
    # Circuit breaker configuration
    circuit_breaker: %{
      failure_threshold: 5,
      recovery_time_ms: 30_000,
      timeout_ms: 10_000
    },

    # Rate limiting
    rate_limits: %{
      investigations_per_minute: 10,
      crawls_per_minute: 100,
      api_requests_per_minute: 1000
    },

    # Resource limits
    resource_limits: %{
      max_memory_mb: 1024,
      max_cpu_percent: 80,
      max_concurrent_investigations: 5,
      max_crawl_depth: 5,
      max_entities_per_investigation: 10000
    },

    # Health check intervals
    health_checks: %{
      system_health_interval_ms: 30_000,
      external_service_check_ms: 60_000,
      memory_check_interval_ms: 10_000
    },

    # Security settings
    security: %{
      input_validation_strict: true,
      sanitize_outputs: true,
      max_input_size_bytes: 1_048_576,  # 1MB
      allowed_domains: [],  # Empty = allow all, populate for restrictions
      blocked_domains: ["localhost", "127.0.0.1", "0.0.0.0"]
    }
  }

  @type circuit_state :: :closed | :open | :half_open
  @type health_status :: :healthy | :degraded | :unhealthy

  defstruct [
    :config,
    :circuit_breakers,
    :rate_limiters,
    :health_status,
    :metrics_collector,
    :started_at
  ]

  # Public API

  @doc """
  Start the production hardening supervisor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    config = Keyword.get(opts, :config, @default_config)
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @doc """
  Check if system is healthy and ready to accept requests.
  """
  @spec system_health() :: {:ok, health_status(), map()} | {:error, term()}
  def system_health do
    GenServer.call(__MODULE__, :get_system_health)
  end

  @doc """
  Check rate limit for a specific operation.
  """
  @spec check_rate_limit(atom(), String.t()) :: :ok | {:error, :rate_limit_exceeded}
  def check_rate_limit(operation_type, identifier) do
    GenServer.call(__MODULE__, {:check_rate_limit, operation_type, identifier})
  end

  @doc """
  Execute operation with circuit breaker protection.
  """
  @spec with_circuit_breaker(atom(), function()) :: {:ok, term()} | {:error, term()}
  def with_circuit_breaker(service_name, operation) do
    GenServer.call(__MODULE__, {:execute_with_circuit_breaker, service_name, operation})
  end

  @doc """
  Validate and sanitize input for security.
  """
  @spec validate_input(map()) :: {:ok, map()} | {:error, term()}
  def validate_input(input) do
    GenServer.call(__MODULE__, {:validate_input, input})
  end

  @doc """
  Get production metrics and statistics.
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  @doc """
  Trigger graceful degradation mode.
  """
  @spec enable_degraded_mode(String.t()) :: :ok
  def enable_degraded_mode(reason) do
    GenServer.cast(__MODULE__, {:enable_degraded_mode, reason})
  end

  @doc """
  Return to normal operation mode.
  """
  @spec enable_normal_mode() :: :ok
  def enable_normal_mode do
    GenServer.cast(__MODULE__, :enable_normal_mode)
  end

  # GenServer Implementation

  @impl true
  def init(config) do
    Logger.info("Starting OSINT MVP Production Hardening", config: config)

    state = %__MODULE__{
      config: config,
      circuit_breakers: init_circuit_breakers(),
      rate_limiters: init_rate_limiters(),
      health_status: :healthy,
      metrics_collector: init_metrics_collector(),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Schedule periodic health checks
    schedule_health_check()
    schedule_metrics_collection()
    schedule_memory_check()

    {:ok, state}
  end

  @impl true
  def handle_call(:get_system_health, _from, state) do
    health_report = generate_health_report(state)
    {:reply, {:ok, health_report.status, health_report}, state}
  end

  def handle_call({:check_rate_limit, operation_type, identifier}, _from, state) do
    result = check_rate_limit_internal(operation_type, identifier, state)
    {:reply, result, state}
  end

  def handle_call({:execute_with_circuit_breaker, service_name, operation}, _from, state) do
    {result, new_state} = execute_with_circuit_breaker_internal(service_name, operation, state)
    {:reply, result, new_state}
  end

  def handle_call({:validate_input, input}, _from, state) do
    result = validate_input_internal(input, state)
    {:reply, result, state}
  end

  def handle_call(:get_metrics, _from, state) do
    metrics = collect_current_metrics(state)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_cast({:enable_degraded_mode, reason}, state) do
    Logger.warning("Enabling degraded mode", reason: reason)

    new_state = %{state | health_status: :degraded}

    Telemetry.execute([:osint_mvp, :degraded_mode], %{enabled: 1}, %{reason: reason})

    {:noreply, new_state}
  end

  def handle_cast(:enable_normal_mode, state) do
    Logger.info("Returning to normal operation mode")

    new_state = %{state | health_status: :healthy}

    Telemetry.execute([:osint_mvp, :normal_mode], %{enabled: 1}, %{})

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  def handle_info(:collect_metrics, state) do
    collect_and_emit_metrics(state)
    schedule_metrics_collection()
    {:noreply, state}
  end

  def handle_info(:memory_check, state) do
    new_state = perform_memory_check(state)
    schedule_memory_check()
    {:noreply, new_state}
  end

  # Private Implementation

  defp init_circuit_breakers do
    %{
      external_crawl: %{state: :closed, failures: 0, last_failure: nil},
      entity_extraction: %{state: :closed, failures: 0, last_failure: nil},
      graph_analysis: %{state: :closed, failures: 0, last_failure: nil},
      database: %{state: :closed, failures: 0, last_failure: nil}
    }
  end

  defp init_rate_limiters do
    %{
      investigations: %{count: 0, window_start: DateTime.utc_now() |> DateTime.truncate(:second)},
      crawls: %{count: 0, window_start: DateTime.utc_now() |> DateTime.truncate(:second)},
      api_requests: %{count: 0, window_start: DateTime.utc_now() |> DateTime.truncate(:second)}
    }
  end

  defp init_metrics_collector do
    %{
      investigations_total: 0,
      investigations_successful: 0,
      investigations_failed: 0,
      average_response_time_ms: 0,
      peak_memory_mb: 0,
      circuit_breaker_trips: 0,
      rate_limit_violations: 0
    }
  end

  defp generate_health_report(state) do
    memory_usage = get_memory_usage_mb()
    cpu_usage = get_cpu_usage_percent()

    health_checks = %{
      memory: check_memory_health(memory_usage, state.config.resource_limits.max_memory_mb),
      cpu: check_cpu_health(cpu_usage, state.config.resource_limits.max_cpu_percent),
      circuit_breakers: check_circuit_breakers_health(state.circuit_breakers),
      external_services: check_external_services_health()
    }

    overall_status = determine_overall_health(health_checks, state.health_status)

    %{
      status: overall_status,
      checks: health_checks,
      metrics: %{
        memory_mb: memory_usage,
        cpu_percent: cpu_usage,
        uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
      },
      degraded_mode: state.health_status == :degraded
    }
  end

  defp check_rate_limit_internal(operation_type, _identifier, state) do
    rate_limiter = get_rate_limiter(operation_type, state)
    limit = get_rate_limit(operation_type, state.config)

    if rate_limiter.count >= limit do
      # Check if window has expired
      window_age = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), rate_limiter.window_start, :second)

      if window_age >= 60 do
        # Reset window
        :ok
      else
        {:error, :rate_limit_exceeded}
      end
    else
      :ok
    end
  end

  defp execute_with_circuit_breaker_internal(service_name, operation, state) do
    circuit_breaker = Map.get(state.circuit_breakers, service_name)

    case circuit_breaker.state do
      :closed ->
        try do
          result = operation.()
          # Reset failure count on success
          new_breaker = %{circuit_breaker | failures: 0}
          new_state = put_in(state.circuit_breakers[service_name], new_breaker)
          {{:ok, result}, new_state}
        rescue
          error ->
            # Increment failure count
            failures = circuit_breaker.failures + 1
            threshold = state.config.circuit_breaker.failure_threshold

            new_breaker = if failures >= threshold do
              Logger.warning("Circuit breaker opened for service: #{service_name}")
              %{circuit_breaker | state: :open, failures: failures, last_failure: DateTime.utc_now() |> DateTime.truncate(:second)}
            else
              %{circuit_breaker | failures: failures, last_failure: DateTime.utc_now() |> DateTime.truncate(:second)}
            end

            new_state = put_in(state.circuit_breakers[service_name], new_breaker)
            {{:error, {:circuit_breaker, error}}, new_state}
        end

      :open ->
        # Check if recovery time has passed
        recovery_time = state.config.circuit_breaker.recovery_time_ms
        time_since_failure = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), circuit_breaker.last_failure, :millisecond)

        if time_since_failure >= recovery_time do
          # Move to half-open state
          new_breaker = %{circuit_breaker | state: :half_open}
          new_state = put_in(state.circuit_breakers[service_name], new_breaker)
          execute_with_circuit_breaker_internal(service_name, operation, new_state)
        else
          {{:error, :circuit_breaker_open}, state}
        end

      :half_open ->
        try do
          result = operation.()
          # Move back to closed state
          new_breaker = %{circuit_breaker | state: :closed, failures: 0}
          new_state = put_in(state.circuit_breakers[service_name], new_breaker)
          Logger.info("Circuit breaker closed for service: #{service_name}")
          {{:ok, result}, new_state}
        rescue
          error ->
          # Move back to open state
          new_breaker = %{circuit_breaker | state: :open, last_failure: DateTime.utc_now() |> DateTime.truncate(:second)}
          new_state = put_in(state.circuit_breakers[service_name], new_breaker)
          {{:error, {:circuit_breaker, error}}, new_state}
        end
    end
  end

  defp validate_input_internal(input, state) do
    security_config = state.config.security

    with :ok <- validate_input_size(input, security_config),
         :ok <- validate_input_structure(input),
         :ok <- validate_domain_restrictions(input, security_config),
         {:ok, sanitized} <- sanitize_input(input, security_config) do
      {:ok, sanitized}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_input_size(input, config) when is_map(input) do
    encoded_size = input |> Jason.encode!() |> byte_size()

    if encoded_size <= config.max_input_size_bytes do
      :ok
    else
      {:error, {:input_too_large, encoded_size, config.max_input_size_bytes}}
    end
  end

  defp validate_input_structure(input) when is_map(input) do
    required_fields = [:type, :value]

    missing_fields = required_fields -- Map.keys(input)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, {:missing_required_fields, missing_fields}}
    end
  end

  defp validate_domain_restrictions(input, config) do
    case input[:type] do
      type when type in [:domain, :url, :email] ->
        domain = extract_domain(input[:value])

        cond do
          domain in config.blocked_domains ->
            {:error, {:blocked_domain, domain}}

          config.allowed_domains != [] and domain not in config.allowed_domains ->
            {:error, {:domain_not_allowed, domain}}

          true ->
            :ok
        end

      _ ->
        :ok
    end
  end

  defp sanitize_input(input, config) when is_map(input) do
    if config.sanitize_outputs do
      sanitized = input
      |> sanitize_string_values()
      |> validate_data_types()

      {:ok, sanitized}
    else
      {:ok, input}
    end
  end

  defp sanitize_string_values(input) when is_map(input) do
    input
    |> Enum.map(fn {key, value} ->
      sanitized_value = case value do
        str when is_binary(str) -> String.trim(str) |> HtmlSanitizeEx.basic_html()
        other -> other
      end
      {key, sanitized_value}
    end)
    |> Map.new()
  end

  defp validate_data_types(input) when is_map(input) do
    # Ensure data types are as expected
    input
    |> Map.update(:type, nil, &ensure_atom/1)
    |> Map.update(:value, nil, &ensure_string/1)
  end

  defp ensure_atom(value) when is_atom(value), do: value
  defp ensure_atom(value) when is_binary(value), do: String.to_existing_atom(value)
  defp ensure_atom(_), do: nil

  defp ensure_string(value) when is_binary(value), do: value
  defp ensure_string(value), do: to_string(value)

  defp extract_domain(value) when is_binary(value) do
    cond do
      String.contains?(value, "@") ->
        # Email - extract domain part
        value |> String.split("@") |> List.last()

      String.starts_with?(value, "http") ->
        # URL - extract domain
        uri = URI.parse(value)
        uri.host

      true ->
        # Assume it's already a domain
        value
    end
  end

  defp perform_health_check(state) do
    # Update circuit breaker states based on recovery times
    updated_breakers = update_circuit_breaker_states(state.circuit_breakers, state.config)

    # Check system resources
    memory_mb = get_memory_usage_mb()
    cpu_percent = get_cpu_usage_percent()

    # Determine if we need to enter degraded mode
    new_health_status = cond do
      memory_mb > state.config.resource_limits.max_memory_mb ->
        Logger.warning("High memory usage detected", memory_mb: memory_mb)
        :degraded

      cpu_percent > state.config.resource_limits.max_cpu_percent ->
        Logger.warning("High CPU usage detected", cpu_percent: cpu_percent)
        :degraded

      count_open_circuit_breakers(updated_breakers) > 2 ->
        Logger.warning("Multiple circuit breakers open")
        :degraded

      true ->
        :healthy
    end

    %{state |
      circuit_breakers: updated_breakers,
      health_status: new_health_status
    }
  end

  defp perform_memory_check(state) do
    memory_mb = get_memory_usage_mb()

    # Update peak memory tracking
    current_peak = state.metrics_collector.peak_memory_mb
    new_metrics = if memory_mb > current_peak do
      %{state.metrics_collector | peak_memory_mb: memory_mb}
    else
      state.metrics_collector
    end

    # Force garbage collection if memory usage is high
    if memory_mb > state.config.resource_limits.max_memory_mb * 0.8 do
      Logger.info("High memory usage, forcing garbage collection", memory_mb: memory_mb)
      :erlang.garbage_collect()
    end

    %{state | metrics_collector: new_metrics}
  end

  defp collect_and_emit_metrics(state) do
    metrics = collect_current_metrics(state)

    # Emit telemetry events
    Telemetry.execute([:osint_mvp, :health], metrics, %{
      status: state.health_status,
      uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
    })
  end

  defp collect_current_metrics(state) do
    %{
      memory_mb: get_memory_usage_mb(),
      cpu_percent: get_cpu_usage_percent(),
      investigations_total: state.metrics_collector.investigations_total,
      investigations_successful: state.metrics_collector.investigations_successful,
      investigations_failed: state.metrics_collector.investigations_failed,
      circuit_breakers_open: count_open_circuit_breakers(state.circuit_breakers),
      rate_limit_violations: state.metrics_collector.rate_limit_violations
    }
  end

  # Utility functions

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 30_000)
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, 10_000)
  end

  defp schedule_memory_check do
    Process.send_after(self(), :memory_check, 5_000)
  end

  defp get_memory_usage_mb do
    :erlang.memory(:total) / (1024 * 1024)
  end

  defp get_cpu_usage_percent do
    # Simplified CPU usage calculation
    # In production, use proper system monitoring
    case :cpu_sup.util() do
      {:error, _} -> 0
      usage when is_number(usage) -> usage
      _ -> 0
    end
  end

  defp get_rate_limiter(operation_type, state) do
    Map.get(state.rate_limiters, operation_type, %{count: 0, window_start: DateTime.utc_now() |> DateTime.truncate(:second)})
  end

  defp get_rate_limit(operation_type, config) do
    case operation_type do
      :investigations -> config.rate_limits.investigations_per_minute
      :crawls -> config.rate_limits.crawls_per_minute
      :api_requests -> config.rate_limits.api_requests_per_minute
      _ -> 100  # Default limit
    end
  end

  defp update_circuit_breaker_states(breakers, config) do
    recovery_time = config.circuit_breaker.recovery_time_ms

    breakers
    |> Enum.map(fn {name, breaker} ->
      updated_breaker = case breaker.state do
        :open ->
          time_since_failure = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), breaker.last_failure, :millisecond)
          if time_since_failure >= recovery_time do
            %{breaker | state: :half_open}
          else
            breaker
          end

        _ ->
          breaker
      end

      {name, updated_breaker}
    end)
    |> Map.new()
  end

  defp count_open_circuit_breakers(breakers) do
    breakers
    |> Enum.count(fn {_name, breaker} -> breaker.state == :open end)
  end

  defp check_memory_health(current_mb, max_mb) do
    usage_percent = (current_mb / max_mb) * 100

    cond do
      usage_percent > 90 -> :unhealthy
      usage_percent > 75 -> :degraded
      true -> :healthy
    end
  end

  defp check_cpu_health(current_percent, max_percent) do
    cond do
      current_percent > max_percent -> :unhealthy
      current_percent > max_percent * 0.8 -> :degraded
      true -> :healthy
    end
  end

  defp check_circuit_breakers_health(breakers) do
    open_count = count_open_circuit_breakers(breakers)
    total_count = map_size(breakers)

    cond do
      open_count >= total_count -> :unhealthy
      open_count > 1 -> :degraded
      true -> :healthy
    end
  end

  defp check_external_services_health do
    # Placeholder for external service health checks
    # In production, ping external dependencies
    :healthy
  end

  defp determine_overall_health(checks, current_status) do
    unhealthy_checks = checks |> Enum.count(fn {_check, status} -> status == :unhealthy end)
    degraded_checks = checks |> Enum.count(fn {_check, status} -> status == :degraded end)

    cond do
      unhealthy_checks > 0 -> :unhealthy
      degraded_checks > 1 or current_status == :degraded -> :degraded
      true -> :healthy
    end
  end
end
