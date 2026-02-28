defmodule PrismaticOsintCore.Infrastructure.CircuitBreakerMixin do
  @moduledoc """
  Drop-in circuit breaker mixin for OSINT adapters.

  This module provides a simple `use` macro to add circuit breaker protection
  to any OSINT adapter with zero configuration. Just add `use CircuitBreakerMixin`
  to your adapter module and wrap API calls with `with_circuit_breaker/2`.

  ## Features

  - **Zero Configuration**: Works out-of-the-box with sensible defaults
  - **Drop-in Integration**: Add one line to enable protection
  - **Automatic Service Naming**: Uses module name as circuit breaker ID
  - **Configurable**: Override defaults per adapter
  - **Redis-Backed**: Distributed state coordination (falls back to local)

  ## Usage

  ### Basic Integration (Zero Configuration)

      defmodule MyAdapter do
        use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

        @behaviour PrismaticOsintCore.Behaviours.Source

        @impl true
        def search(query, opts \\ []) do
          with_circuit_breaker fn ->
            # Your API call here
            perform_search(query, opts)
          end
        end
      end

  ### Custom Configuration

      defmodule MyAdapter do
        use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin,
          failure_threshold: 10,
          recovery_timeout: 60_000,
          success_threshold: 5

        @impl true
        def search(query, opts \\ []) do
          with_circuit_breaker fn ->
            perform_search(query, opts)
          end
        end
      end

  ### With Fallback Handler

      defmodule MyAdapter do
        use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

        @impl true
        def search(query, opts \\ []) do
          with_circuit_breaker(
            fn -> perform_search(query, opts) end,
            fallback: fn -> {:ok, get_cached_results(query)} end
          )
        end
      end

  ### Manual Circuit Control

      defmodule MyAdapter do
        use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

        def emergency_reset do
          reset_circuit_breaker()
        end

        def check_health do
          circuit_breaker_status()
        end

        def get_stats do
          circuit_breaker_stats()
        end
      end

  ## Configuration Options

  - `:failure_threshold` - Number of failures before opening (default: 5)
  - `:recovery_timeout` - Milliseconds before trying recovery (default: 30,000)
  - `:success_threshold` - Number of successes before closing (default: 3)
  - `:redis_enabled` - Use Redis for distributed state (default: true)
  - `:ets_cache_ttl` - ETS cache TTL in milliseconds (default: 5,000)
  - `:timeout` - Default call timeout in milliseconds (default: 5,000)

  ## Functions Injected

  - `with_circuit_breaker/1` - Execute function with circuit breaker
  - `with_circuit_breaker/2` - Execute with options (fallback, timeout)
  - `circuit_breaker_status/0` - Get current circuit status
  - `circuit_breaker_stats/0` - Get circuit breaker statistics
  - `reset_circuit_breaker/0` - Reset circuit to closed state (emergency)
  - `circuit_breaker_service_name/0` - Get the service name for this circuit

  ## Performance

  - Overhead: <0.5ms per call (sub-millisecond)
  - State check: <0.1ms (ETS cached)
  - Redis sync: <5ms (background process)

  ## Examples

      # Basic usage
      with_circuit_breaker fn ->
        HTTPoison.get("https://api.example.com/data")
      end

      # With fallback
      with_circuit_breaker(
        fn -> fetch_from_api() end,
        fallback: fn -> fetch_from_cache() end
      )

      # With custom timeout
      with_circuit_breaker(
        fn -> slow_api_call() end,
        timeout: 10_000
      )

      # Check status
      {:ok, :closed} = circuit_breaker_status()

      # Get statistics
      {:ok, stats} = circuit_breaker_stats()
      IO.inspect(stats)
      # => %{
      #   service: :my_adapter,
      #   status: :closed,
      #   failure_count: 0,
      #   success_count: 42,
      #   ...
      # }
  """

  alias PrismaticOsintCore.Infrastructure.CircuitBreaker

  @doc false
  defmacro __using__(opts) do
    quote location: :keep do
      require Logger

      @circuit_breaker_opts unquote(opts)

      @doc """
      Executes a function through the circuit breaker.

      Returns the function result if circuit is closed, or calls fallback if open.

      ## Options

      - `:fallback` - Function to call when circuit is open (default: `{:error, :circuit_open}`)
      - `:timeout` - Maximum execution time in milliseconds (default: 5000)

      ## Examples

          # Basic usage
          with_circuit_breaker fn ->
            perform_api_call()
          end

          # With fallback
          with_circuit_breaker(
            fn -> perform_api_call() end,
            fallback: fn -> get_cached_data() end
          )

          # With timeout
          with_circuit_breaker(
            fn -> slow_api_call() end,
            timeout: 10_000
          )
      """
      @spec with_circuit_breaker((-> term()), keyword()) :: term()
      def with_circuit_breaker(fun, opts \\ []) do
        service_name = circuit_breaker_service_name()

        # Ensure circuit breaker is started
        ensure_circuit_breaker_started(service_name)

        # Execute through circuit breaker
        CircuitBreaker.call(service_name, fun, opts)
      end

      @doc """
      Gets the current status of the circuit breaker.

      Returns `{:ok, status}` where status is :closed, :open, or :half_open.
      """
      @spec circuit_breaker_status() :: {:ok, CircuitBreaker.circuit_state()} | {:error, term()}
      def circuit_breaker_status do
        service_name = circuit_breaker_service_name()
        CircuitBreaker.status(service_name)
      end

      @doc """
      Gets circuit breaker statistics.

      Returns `{:ok, stats}` with detailed circuit breaker metrics.
      """
      @spec circuit_breaker_stats() ::
              {:ok, map()} | {:error, term()}
      def circuit_breaker_stats do
        service_name = circuit_breaker_service_name()
        CircuitBreaker.stats(service_name)
      end

      @doc """
      Resets the circuit breaker to closed state.

      This is an emergency operation - use with caution.
      """
      @spec reset_circuit_breaker() :: :ok
      def reset_circuit_breaker do
        service_name = circuit_breaker_service_name()
        CircuitBreaker.reset(service_name)
      end

      @doc """
      Gets the service name used for this circuit breaker.

      The service name is derived from the module name.
      """
      @spec circuit_breaker_service_name() :: atom()
      def circuit_breaker_service_name do
        # Module name is compile-time bounded, safe to convert
        service_name_string =
          __MODULE__
          |> Module.split()
          |> List.last()
          |> Macro.underscore()

        # Use existing atom if available, otherwise fall back to module-based name
        try do
          String.to_existing_atom(service_name_string)
        rescue
          ArgumentError ->
            # Create atom based on module (bounded by codebase size)
            :"circuit_breaker_#{service_name_string}"
        end
      end

      # Private Functions

      defp ensure_circuit_breaker_started(service_name) do
        # Check if circuit breaker is already registered
        case Registry.lookup(PrismaticOsintCore.CircuitBreakerRegistry, service_name) do
          [] ->
            # Not started - start it now with configured options
            start_circuit_breaker(service_name)

          [{_pid, _}] ->
            # Already started
            :ok
        end
      end

      defp start_circuit_breaker(service_name) do
        # Get configuration from module options or application config
        opts = build_circuit_breaker_opts()

        # Start the circuit breaker under the supervisor
        case DynamicSupervisor.start_child(
               PrismaticOsintCore.CircuitBreakerSupervisor,
               {CircuitBreaker, [service_name, opts]}
             ) do
          {:ok, _pid} ->
            :ok

          {:error, {:already_started, _pid}} ->
            :ok

          {:error, reason} ->
            Logger.warning(
              "[CircuitBreakerMixin:#{service_name}] Failed to start circuit breaker: #{inspect(reason)}"
            )

            :ok
        end
      end

      defp build_circuit_breaker_opts do
        # Merge module options with application config
        app_config = Application.get_env(:prismatic_osint_core, :circuit_breaker, [])

        module_opts = @circuit_breaker_opts || []

        # Module options take precedence
        Keyword.merge(app_config, module_opts)
      end

      # Allow overriding in adapter module
      defoverridable circuit_breaker_service_name: 0
    end
  end
end
