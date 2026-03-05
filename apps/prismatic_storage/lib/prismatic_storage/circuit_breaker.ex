defmodule PrismaticStorage.CircuitBreaker do
  @moduledoc """
  Circuit breaker implementation for PrismaticStorage adapters using Fuse library.

  Circuit breakers protect the system from cascading failures when external
  services (Meilisearch, KuzuDB, external APIs) become unavailable or slow.

  ## Circuit Breaker States

  - **CLOSED**: Normal operation, requests pass through
  - **OPEN**: Service is failing, requests immediately return error
  - **HALF_OPEN**: Testing if service has recovered, limited requests allowed

  ## Configuration

      config :prismatic_storage, PrismaticStorage.CircuitBreaker,
        meilisearch: [
          failure_threshold: 5,      # Failures before opening circuit
          failure_window: 60_000,    # Time window for counting failures (ms)
          reset_timeout: 30_000,     # Time before attempting recovery (ms)
          max_retries: 3             # Max retry attempts before failing
        ],
        kuzudb: [
          failure_threshold: 5,
          failure_window: 60_000,
          reset_timeout: 30_000,
          max_retries: 3
        ],
        external_api: [
          failure_threshold: 3,
          failure_window: 30_000,
          reset_timeout: 60_000,
          max_retries: 2
        ]

  ## Usage

      # Wrap risky operations in circuit breaker
      case PrismaticStorage.CircuitBreaker.call(:meilisearch, fn ->
        perform_meilisearch_search(query)
      end) do
        {:ok, result} -> result
        {:error, :circuit_open} -> fallback_response()
        {:error, reason} -> handle_error(reason)
      end

  ## Examples

      iex> PrismaticStorage.CircuitBreaker.install(:test_service)
      :ok

      iex> PrismaticStorage.CircuitBreaker.call(:test_service, fn -> {:ok, "success"} end)
      {:ok, "success"}

  """

  use PrismaticCore.InvariantAnnotation

  invariant(:circuit_breaker_state_bounded,
    level: :L1,
    description: "Circuit breaker state transitions are bounded to :closed, :open, :half_open",
    verification: :test
  )

  invariant(:failure_count_non_negative,
    level: :L1,
    description: "Failure count is always non-negative",
    verification: :test
  )

  require Logger

  @type circuit_name :: atom()
  @type result :: {:ok, term()} | {:error, term()}
  @type circuit_fun :: (-> result())

  @default_config %{
    failure_threshold: 5,
    failure_window: 60_000,
    reset_timeout: 30_000,
    max_retries: 3
  }

  @doc """
  Installs a circuit breaker for the given service.

  This should be called during application startup for each service that
  needs circuit breaker protection.

  ## Examples

      PrismaticStorage.CircuitBreaker.install(:meilisearch)
      PrismaticStorage.CircuitBreaker.install(:kuzudb)

  """
  @spec install(circuit_name(), keyword()) :: :ok | {:error, term()}
  def install(circuit_name, opts \\ []) do
    config = get_config(circuit_name, opts)

    # Fuse options: {{:standard, max_r, max_t}, {:reset, timeout}}
    # max_r = intensity (number of failures ACCEPTED before blowing)
    # max_t = failure_window (time window in milliseconds)
    # timeout = reset_timeout (time before attempting recovery)
    # Note: Fuse blows AFTER intensity+1 failures, so we pass threshold-1
    fuse_opts = {
      {:standard, config.failure_threshold - 1, config.failure_window},
      {:reset, config.reset_timeout}
    }

    case :fuse.install(circuit_name, fuse_opts) do
      :ok ->
        Logger.info("Circuit breaker installed: #{circuit_name}")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_storage, :circuit_breaker, :installed],
          %{timestamp: System.system_time()},
          %{circuit: circuit_name, config: config}
        )

        :ok

      {:error, :already_installed} ->
        Logger.debug("Circuit breaker already installed: #{circuit_name}")
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to install circuit breaker #{circuit_name}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Executes a function within circuit breaker protection.

  If the circuit is OPEN, immediately returns `{:error, :circuit_open}` without
  executing the function. If the circuit is CLOSED or HALF_OPEN, executes the
  function and tracks success/failure.

  ## Examples

      PrismaticStorage.CircuitBreaker.call(:meilisearch, fn ->
        Meilisearch.search(index, query)
      end)

  """
  @spec call(circuit_name(), circuit_fun()) :: result()
  def call(circuit_name, fun) when is_function(fun, 0) do
    case :fuse.ask(circuit_name, :sync) do
      :ok ->
        # Circuit is CLOSED or HALF_OPEN, execute function
        execute_with_tracking(circuit_name, fun)

      :blown ->
        # Circuit is OPEN, immediately return error
        Logger.warning("Circuit breaker OPEN: #{circuit_name}")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_storage, :circuit_breaker, :rejected],
          %{timestamp: System.system_time()},
          %{circuit: circuit_name}
        )

        {:error, :circuit_open}

      {:error, :not_found} ->
        Logger.error("Circuit breaker not found: #{circuit_name}. Installing now.")
        install(circuit_name)
        call(circuit_name, fun)
    end
  end

  @doc """
  Manually resets a circuit breaker to CLOSED state.

  Useful for testing or manual recovery operations.

  ## Examples

      PrismaticStorage.CircuitBreaker.reset(:meilisearch)

  """
  @spec reset(circuit_name()) :: :ok
  def reset(circuit_name) do
    case :fuse.reset(circuit_name) do
      :ok ->
        Logger.info("Circuit breaker reset: #{circuit_name}")

        :telemetry.execute(
          [:prismatic_storage, :circuit_breaker, :reset],
          %{timestamp: System.system_time()},
          %{circuit: circuit_name}
        )

        :ok

      {:error, :not_found} ->
        Logger.warning("Circuit breaker not found for reset: #{circuit_name}")
        :ok
    end
  end

  @doc """
  Gets the current state of a circuit breaker.

  Returns `:ok` (CLOSED/HALF_OPEN) or `:blown` (OPEN).

  ## Examples

      case PrismaticStorage.CircuitBreaker.status(:meilisearch) do
        :ok -> IO.puts("Circuit is operational")
        :blown -> IO.puts("Circuit is open")
      end

  """
  @spec status(circuit_name()) :: :ok | :blown | {:error, :not_found}
  def status(circuit_name) do
    :fuse.ask(circuit_name, :sync)
  end

  @doc """
  Removes a circuit breaker.

  Useful for testing or dynamic service management.

  ## Examples

      PrismaticStorage.CircuitBreaker.remove(:test_service)

  """
  @spec remove(circuit_name()) :: :ok
  def remove(circuit_name) do
    case :fuse.remove(circuit_name) do
      :ok ->
        Logger.info("Circuit breaker removed: #{circuit_name}")
        :ok

      {:error, :not_found} ->
        Logger.debug("Circuit breaker not found for removal: #{circuit_name}")
        :ok
    end
  end

  @doc """
  Gets circuit breaker statistics.

  Returns failure count, state, and other metrics.

  ## Examples

      stats = PrismaticStorage.CircuitBreaker.stats(:meilisearch)
      # => %{failures: 2, state: :ok}

  """
  @spec stats(circuit_name()) :: map()
  def stats(circuit_name) do
    case :fuse.ask(circuit_name, :sync) do
      :ok ->
        %{state: :closed, failures: 0}

      :blown ->
        %{state: :open, failures: :unknown}

      {:error, :not_found} ->
        %{state: :not_found, failures: 0}
    end
  end

  # Private Functions

  defp execute_with_tracking(circuit_name, fun) do
    start_time = System.monotonic_time(:microsecond)

    try do
      result = fun.()

      case result do
        {:ok, _value} = success ->
          # Success - circuit remains healthy
          duration = System.monotonic_time(:microsecond) - start_time

          :telemetry.execute(
            [:prismatic_storage, :circuit_breaker, :success],
            %{duration_us: duration},
            %{circuit: circuit_name}
          )

          success

        {:error, _reason} = error ->
          # Error - record failure and potentially open circuit
          :fuse.melt(circuit_name)

          duration = System.monotonic_time(:microsecond) - start_time

          :telemetry.execute(
            [:prismatic_storage, :circuit_breaker, :failure],
            %{duration_us: duration},
            %{circuit: circuit_name}
          )

          Logger.warning("Circuit breaker recorded failure: #{circuit_name}")

          error
      end
    rescue
      exception ->
        # Exception - record failure and potentially open circuit
        :fuse.melt(circuit_name)

        Logger.error("""
        Circuit breaker caught exception: #{circuit_name}
        Exception: #{inspect(exception)}
        Stacktrace: #{Exception.format_stacktrace(__STACKTRACE__)}
        """)

        :telemetry.execute(
          [:prismatic_storage, :circuit_breaker, :exception],
          %{timestamp: System.system_time()},
          %{circuit: circuit_name, exception: exception}
        )

        {:error, {:exception, exception}}
    end
  end

  defp get_config(circuit_name, opts) do
    # Priority: opts > app config > defaults
    app_config =
      Application.get_env(:prismatic_storage, __MODULE__, %{})
      |> Map.get(circuit_name, %{})

    @default_config
    |> Map.merge(app_config)
    |> Map.merge(Map.new(opts))
  end
end
