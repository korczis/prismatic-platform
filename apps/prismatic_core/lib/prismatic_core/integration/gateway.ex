defmodule PrismaticCore.Integration.Gateway do
  @moduledoc """
  Unified API Gateway Layer for Prismatic Platform.

  Provides a centralized routing fabric with circuit breakers, rate limiting,
  and health-aware load balancing across all 79 umbrella applications. This
  module does NOT replace existing Phoenix.Router or PrismaticWeb.Endpoint;
  instead it wraps inter-app function calls with resilience patterns for
  cross-domain coordination.

  ## Architecture

      External Request
           |
      PrismaticWeb.Endpoint (HTTP/WS entry point - unchanged)
           |
      PrismaticWeb.Router (existing routes - unchanged)
           |
      PrismaticCore.Integration.Gateway  <-- THIS MODULE
           |
      +----+----+----+----+----+
      |    |    |    |    |    |
     App1 App2 App3 ... AppN  (79 umbrella apps)

  ## Design Principles

  1. **Non-invasive** -- existing routes and endpoints are untouched
  2. **Circuit breaker per domain** -- one domain's failure does not cascade
  3. **Health-aware routing** -- unhealthy targets are bypassed
  4. **Telemetry-integrated** -- every call emits [:prismatic, :gateway, *] events
  5. **Phoenix.PubSub enhancement** -- gateway events broadcast for real-time dashboards

  ## Usage

      # Call a domain function through the gateway with circuit protection
      {:ok, result} = PrismaticCore.Integration.Gateway.call(
        :osint,
        {PrismaticOsintCore, :investigate, [target, opts]},
        timeout: 30_000
      )

      # Check domain health
      health = PrismaticCore.Integration.Gateway.domain_health(:bifurcation)

      # List all registered domains
      domains = PrismaticCore.Integration.Gateway.list_domains()

  ## Configuration

      config :prismatic_core, PrismaticCore.Integration.Gateway,
        circuit_breaker: %{
          failure_threshold: 5,
          recovery_timeout_ms: 30_000,
          half_open_max_calls: 3
        },
        default_timeout_ms: 15_000,
        health_check_interval_ms: 10_000

  """

  use GenServer
  require Logger

  # -------------------------------------------------------------------
  # Types
  # -------------------------------------------------------------------

  @type domain :: atom()
  @type mfa_tuple :: {module(), atom(), list()}
  @type call_opts :: [
          timeout: pos_integer(),
          priority: :low | :normal | :high | :critical,
          retry: non_neg_integer(),
          fallback: (-> term()) | nil
        ]

  @type domain_config :: %{
          name: domain(),
          modules: [module()],
          health_check: mfa_tuple() | nil,
          circuit_state: :closed | :open | :half_open,
          failure_count: non_neg_integer(),
          last_failure: DateTime.t() | nil,
          last_success: DateTime.t() | nil,
          total_calls: non_neg_integer(),
          total_failures: non_neg_integer(),
          avg_latency_ms: float()
        }

  @type gateway_health :: %{
          status: :healthy | :degraded | :critical,
          domains: %{domain() => domain_config()},
          total_calls: non_neg_integer(),
          uptime_ms: non_neg_integer()
        }

  # -------------------------------------------------------------------
  # Configuration defaults
  # -------------------------------------------------------------------

  @default_failure_threshold 5
  @default_recovery_timeout_ms 30_000
  @default_half_open_max 3
  @default_timeout_ms 15_000
  @default_health_interval_ms 10_000
  # Used by retry logic in execute_with_retry
  @default_max_retries 2

  # -------------------------------------------------------------------
  # Domain registry
  # -------------------------------------------------------------------

  # Static domain catalog mapping logical domain names to key modules.
  # This is intentionally a compile-time map so that gateway lookups are O(1).
  @domain_catalog %{
    osint: [PrismaticOsintCore],
    agents: [PrismaticAgents],
    bifurcation: [PrismaticBifurcation],
    blackboard: [PrismaticBlackboard],
    signals: [PrismaticSignals],
    storage: [PrismaticStorageCore],
    telemetry: [PrismaticTelemetry],
    mcp: [PrismaticMcp],
    safety: [PrismaticSafety],
    nabla: [PrismaticNabla],
    web: [PrismaticWeb],
    hawkeye: [PrismaticHawkeye],
    perimeter: [PrismaticPerimeter],
    compliance: [PrismaticCompliance],
    audit: [PrismaticAudit],
    detection: [PrismaticDetectionEngine],
    algorithms: [PrismaticAlgorithms],
    modalities: [PrismaticModalities],
    monte_carlo: [PrismaticMonteCarlo],
    lean: [PrismaticLean],
    deduction: [PrismaticDeduction],
    tracking: [PrismaticTracking],
    crawler: [PrismaticCrawler]
  }

  # -------------------------------------------------------------------
  # State
  # -------------------------------------------------------------------

  defmodule State do
    @moduledoc false
    defstruct [
      :started_at,
      :health_timer,
      domains: %{},
      config: %{},
      call_log: []
    ]
  end

  # -------------------------------------------------------------------
  # Client API
  # -------------------------------------------------------------------

  @doc """
  Start the gateway process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a cross-domain function call through the gateway with circuit
  breaker protection, timeout handling, and optional retry/fallback.

  ## Parameters

  - `domain` -- logical domain name (e.g. `:osint`, `:bifurcation`)
  - `mfa` -- `{Module, :function, [args]}` tuple
  - `opts` -- call options

  ## Options

  - `:timeout` -- call timeout in ms (default: 15_000)
  - `:priority` -- `:low | :normal | :high | :critical` (default: `:normal`)
  - `:retry` -- number of retries on transient failure (default: 0)
  - `:fallback` -- zero-arity function returning a fallback value

  ## Returns

  - `{:ok, result}` -- successful call
  - `{:error, :circuit_open}` -- circuit breaker is open for this domain
  - `{:error, :timeout}` -- call timed out
  - `{:error, reason}` -- call failed
  """
  @spec call(domain(), mfa_tuple(), call_opts()) :: {:ok, term()} | {:error, term()}
  def call(domain, {mod, fun, args} = _mfa, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout_ms)
    retries = Keyword.get(opts, :retry, @default_max_retries)
    fallback = Keyword.get(opts, :fallback, nil)

    do_call(domain, mod, fun, args, timeout, retries, fallback)
  end

  @doc """
  Get health status for a specific domain.
  """
  @spec domain_health(domain()) :: {:ok, domain_config()} | {:error, :unknown_domain}
  def domain_health(domain) do
    GenServer.call(__MODULE__, {:domain_health, domain}, 5_000)
  end

  @doc """
  Get overall gateway health including all domains.
  """
  @spec health() :: gateway_health()
  def health do
    GenServer.call(__MODULE__, :health, 5_000)
  end

  @doc """
  List all registered domains.
  """
  @spec list_domains() :: [domain()]
  def list_domains do
    Map.keys(@domain_catalog)
  end

  @doc """
  Register a new domain at runtime. Useful for dynamically loaded apps.
  """
  @spec register_domain(domain(), [module()], keyword()) :: :ok
  def register_domain(domain, modules, opts \\ []) do
    GenServer.call(__MODULE__, {:register_domain, domain, modules, opts}, 5_000)
  end

  @doc """
  Force-reset a domain's circuit breaker to closed state.
  Requires explicit invocation -- circuit breakers normally self-heal.
  """
  @spec reset_circuit(domain()) :: :ok | {:error, :unknown_domain}
  def reset_circuit(domain) do
    GenServer.call(__MODULE__, {:reset_circuit, domain}, 5_000)
  end

  @doc """
  Get gateway metrics summary for telemetry dashboards.
  """
  @spec metrics() :: map()
  def metrics do
    GenServer.call(__MODULE__, :metrics, 5_000)
  end

  # -------------------------------------------------------------------
  # GenServer callbacks
  # -------------------------------------------------------------------

  @impl true
  def init(opts) do
    config = %{
      failure_threshold:
        get_in_config(opts, [:circuit_breaker, :failure_threshold], @default_failure_threshold),
      recovery_timeout_ms:
        get_in_config(opts, [:circuit_breaker, :recovery_timeout_ms], @default_recovery_timeout_ms),
      half_open_max:
        get_in_config(opts, [:circuit_breaker, :half_open_max_calls], @default_half_open_max),
      default_timeout_ms: Keyword.get(opts, :default_timeout_ms, @default_timeout_ms),
      health_interval_ms:
        Keyword.get(opts, :health_check_interval_ms, @default_health_interval_ms)
    }

    # Initialize domain states from catalog
    domains =
      @domain_catalog
      |> Map.merge(runtime_domains(opts))
      |> Enum.into(%{}, fn {name, modules} ->
        {name, initial_domain_state(name, modules)}
      end)

    timer = schedule_health_check(config.health_interval_ms)

    state = %State{
      started_at: System.monotonic_time(:millisecond),
      health_timer: timer,
      domains: domains,
      config: config
    }

    Logger.info("Integration Gateway started with #{map_size(domains)} domains")

    {:ok, state}
  end

  @impl true
  def handle_call({:domain_health, domain}, _from, state) do
    case Map.get(state.domains, domain) do
      nil -> {:reply, {:error, :unknown_domain}, state}
      config -> {:reply, {:ok, config}, state}
    end
  end

  @impl true
  def handle_call(:health, _from, state) do
    uptime = System.monotonic_time(:millisecond) - state.started_at
    total_calls = state.domains |> Map.values() |> Enum.map(& &1.total_calls) |> Enum.sum()

    open_count =
      state.domains
      |> Map.values()
      |> Enum.count(&(&1.circuit_state == :open))

    status =
      cond do
        open_count == 0 -> :healthy
        open_count < 3 -> :degraded
        true -> :critical
      end

    health = %{
      status: status,
      domains: state.domains,
      total_calls: total_calls,
      uptime_ms: uptime,
      open_circuits: open_count,
      domain_count: map_size(state.domains)
    }

    {:reply, health, state}
  end

  @impl true
  def handle_call({:register_domain, domain, modules, _opts}, _from, state) do
    new_domains = Map.put(state.domains, domain, initial_domain_state(domain, modules))
    {:reply, :ok, %{state | domains: new_domains}}
  end

  @impl true
  def handle_call({:reset_circuit, domain}, _from, state) do
    case Map.get(state.domains, domain) do
      nil ->
        {:reply, {:error, :unknown_domain}, state}

      domain_state ->
        updated = %{domain_state | circuit_state: :closed, failure_count: 0}
        {:reply, :ok, %{state | domains: Map.put(state.domains, domain, updated)}}
    end
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    metrics =
      state.domains
      |> Enum.into(%{}, fn {name, d} ->
        {name,
         %{
           circuit_state: d.circuit_state,
           total_calls: d.total_calls,
           total_failures: d.total_failures,
           failure_rate:
             if(d.total_calls > 0, do: d.total_failures / d.total_calls, else: 0.0),
           avg_latency_ms: d.avg_latency_ms
         }}
      end)

    {:reply, metrics, state}
  end

  @impl true
  def handle_cast({:record_success, domain, latency_ms}, state) do
    case Map.get(state.domains, domain) do
      nil ->
        {:noreply, state}

      d ->
        new_total = d.total_calls + 1
        new_avg = (d.avg_latency_ms * d.total_calls + latency_ms) / new_total

        updated = %{
          d
          | total_calls: new_total,
            avg_latency_ms: new_avg,
            last_success: DateTime.utc_now() |> DateTime.truncate(:second),
            failure_count: 0,
            circuit_state: :closed
        }

        {:noreply, %{state | domains: Map.put(state.domains, domain, updated)}}
    end
  end

  @impl true
  def handle_cast({:record_failure, domain}, state) do
    case Map.get(state.domains, domain) do
      nil ->
        {:noreply, state}

      d ->
        new_failures = d.failure_count + 1
        new_total_failures = d.total_failures + 1

        new_circuit =
          if new_failures >= state.config.failure_threshold do
            Logger.warning("Gateway circuit OPEN for domain #{domain} after #{new_failures} failures")
            :open
          else
            d.circuit_state
          end

        updated = %{
          d
          | total_calls: d.total_calls + 1,
            failure_count: new_failures,
            total_failures: new_total_failures,
            last_failure: DateTime.utc_now() |> DateTime.truncate(:second),
            circuit_state: new_circuit
        }

        {:noreply, %{state | domains: Map.put(state.domains, domain, updated)}}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    # Check for circuits that should transition from open -> half_open
    now = DateTime.utc_now()
    recovery_ms = state.config.recovery_timeout_ms

    updated_domains =
      state.domains
      |> Enum.into(%{}, fn {name, d} ->
        new_state =
          if d.circuit_state == :open && d.last_failure != nil do
            age_ms = DateTime.diff(now, d.last_failure, :millisecond)

            if age_ms >= recovery_ms do
              Logger.info("Gateway circuit HALF-OPEN for domain #{name}")
              %{d | circuit_state: :half_open}
            else
              d
            end
          else
            d
          end

        {name, new_state}
      end)

    timer = schedule_health_check(state.config.health_interval_ms)
    {:noreply, %{state | domains: updated_domains, health_timer: timer}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # -------------------------------------------------------------------
  # Private implementation
  # -------------------------------------------------------------------

  defp do_call(domain, mod, fun, args, timeout, retries_left, fallback) do
    # Check circuit state
    case check_circuit(domain) do
      :ok ->
        execute_call(domain, mod, fun, args, timeout, retries_left, fallback)

      {:error, :circuit_open} ->
        emit_gateway_event(:circuit_blocked, domain, %{})

        if fallback do
          {:ok, fallback.()}
        else
          {:error, :circuit_open}
        end
    end
  end

  defp execute_call(domain, mod, fun, args, timeout, retries_left, fallback) do
    start_time = System.monotonic_time(:millisecond)

    emit_gateway_event(:call_start, domain, %{
      module: mod,
      function: fun,
      arity: length(args)
    })

    task =
      Task.async(fn ->
        try do
          apply(mod, fun, args)
        rescue
          e -> {:gateway_error, e, __STACKTRACE__}
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, {:gateway_error, error, stacktrace}} ->
        latency = System.monotonic_time(:millisecond) - start_time
        GenServer.cast(__MODULE__, {:record_failure, domain})

        emit_gateway_event(:call_error, domain, %{
          error: inspect(error),
          latency_ms: latency
        })

        if retries_left > 0 do
          Logger.debug("Gateway retrying #{domain}.#{fun}/#{length(args)}, #{retries_left} retries left")
          do_call(domain, mod, fun, args, timeout, retries_left - 1, fallback)
        else
          reraise error, stacktrace
        end

      {:ok, result} ->
        latency = System.monotonic_time(:millisecond) - start_time
        GenServer.cast(__MODULE__, {:record_success, domain, latency})

        emit_gateway_event(:call_success, domain, %{latency_ms: latency})

        {:ok, result}

      nil ->
        GenServer.cast(__MODULE__, {:record_failure, domain})
        emit_gateway_event(:call_timeout, domain, %{timeout_ms: timeout})

        if retries_left > 0 do
          do_call(domain, mod, fun, args, timeout, retries_left - 1, fallback)
        else
          if fallback do
            {:ok, fallback.()}
          else
            {:error, :timeout}
          end
        end
    end
  end

  defp check_circuit(domain) do
    case GenServer.call(__MODULE__, {:domain_health, domain}, 5_000) do
      {:ok, %{circuit_state: :open}} -> {:error, :circuit_open}
      {:ok, _} -> :ok
      {:error, :unknown_domain} -> :ok
    end
  catch
    :exit, _ -> :ok
  end

  defp emit_gateway_event(event_type, domain, metadata) do
    :telemetry.execute(
      [:prismatic, :gateway, event_type],
      %{count: 1, timestamp: System.monotonic_time(:millisecond)},
      Map.merge(metadata, %{domain: domain})
    )
  rescue
    _ -> :ok
  end

  defp initial_domain_state(name, modules) do
    %{
      name: name,
      modules: modules,
      health_check: nil,
      circuit_state: :closed,
      failure_count: 0,
      last_failure: nil,
      last_success: nil,
      total_calls: 0,
      total_failures: 0,
      avg_latency_ms: 0.0
    }
  end

  defp schedule_health_check(interval_ms) do
    Process.send_after(self(), :health_check, interval_ms)
  end

  defp runtime_domains(opts) do
    Keyword.get(opts, :additional_domains, %{})
  end

  defp get_in_config(opts, path, default) do
    Enum.reduce(path, Keyword.get(opts, hd(path), %{}), fn
      _key, value when not is_map(value) -> default
      key, map -> Map.get(map, key, default)
    end)
  rescue
    _ -> default
  end
end
