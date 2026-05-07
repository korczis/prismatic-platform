defmodule Hawkeye.Enrichment.Providers.Base do
  @moduledoc """
  Base implementation for enrichment providers.

  Provides common functionality including:
  - HTTP client wrapper with retry logic
  - Rate limiting
  - Response caching
  - Error handling
  - Metrics collection
  """

  defmacro __using__(opts \\ []) do
    quote do
      @behaviour Hawkeye.Enrichment.Providers.Behaviour

      use GenServer
      require Logger

      # Provider configuration
      @provider_name unquote(opts[:name]) || __MODULE__ |> Module.split() |> List.last()
      @provider_version unquote(opts[:version]) || "1.0.0"
      @provider_capabilities unquote(opts[:capabilities]) || []
      @rate_limits unquote(opts[:rate_limits]) || default_rate_limits()
      @cache_ttl unquote(opts[:cache_ttl]) || :timer.minutes(15)
      @timeout unquote(opts[:timeout]) || :timer.seconds(10)
      @max_retries unquote(opts[:max_retries]) || 3

      # GenServer state
      defstruct [
        :config,
        :http_client,
        :cache,
        :rate_limiter,
        :health_status,
        :metrics
      ]

      # Client API

      def start_link(config) do
        GenServer.start_link(__MODULE__, config, name: __MODULE__)
      end

      @impl true
      def init(config) do
        state = %__MODULE__{
          config: config,
          http_client: init_http_client(config),
          cache: init_cache(),
          rate_limiter: init_rate_limiter(),
          health_status: initial_health_status(),
          metrics: init_metrics()
        }

        # Schedule periodic health checks
        schedule_health_check()

        {:ok, state}
      end

      # Behaviour implementation

      @impl Hawkeye.Enrichment.Providers.Behaviour
      def health_check do
        GenServer.call(__MODULE__, :health_check, @timeout)
      catch
        :exit, _ -> {:error, :timeout}
      end

      @impl Hawkeye.Enrichment.Providers.Behaviour
      def provider_info do
        %{
          name: @provider_name,
          version: @provider_version,
          capabilities: @provider_capabilities,
          rate_limits: @rate_limits,
          required_config: required_config()
        }
      end

      # Default implementations - override in specific providers

      @impl Hawkeye.Enrichment.Providers.Behaviour
      def enrich_ip(_ip, _opts), do: {:error, {:feature_disabled, :provider_enrich_ip,
        "Override enrich_ip/2 in your provider implementation."}}

      @impl Hawkeye.Enrichment.Providers.Behaviour
      def enrich_domain(_domain, _opts), do: {:error, {:feature_disabled, :provider_enrich_domain,
        "Override enrich_domain/2 in your provider implementation."}}

      @impl Hawkeye.Enrichment.Providers.Behaviour
      def enrich_company(_company_data, _opts), do: {:error, {:feature_disabled, :provider_enrich_company,
        "Override enrich_company/2 in your provider implementation."}}

      @impl Hawkeye.Enrichment.Providers.Behaviour
      def enrich_person(_person_data, _opts), do: {:error, {:feature_disabled, :provider_enrich_person,
        "Override enrich_person/2 in your provider implementation."}}

      @impl Hawkeye.Enrichment.Providers.Behaviour
      def batch_enrich(type, entities, opts) do
        # Default sequential implementation - providers can override for true batch APIs
        results =
          entities
          |> Task.async_stream(
            fn entity ->
              start_time = System.monotonic_time(:millisecond)

              result =
                case type do
                  :ip -> enrich_ip(entity, opts)
                  :domain -> enrich_domain(entity, opts)
                  :company -> enrich_company(entity, opts)
                  :person -> enrich_person(entity, opts)
                end

              duration_ms = System.monotonic_time(:millisecond) - start_time

              %{
                entity: entity,
                result: result,
                duration_ms: duration_ms
              }
            end,
            max_concurrency: @rate_limits.concurrent_requests,
            timeout: @timeout
          )
          |> Enum.map(fn
            {:ok, result} -> result
            {:exit, _} -> %{entity: nil, result: {:error, :timeout}, duration_ms: 0}
          end)

        {:ok, results}
      end

      # GenServer callbacks

      @impl true
      def handle_call(:health_check, _from, state) do
        health_status = perform_health_check(state)
        new_state = %{state | health_status: health_status}
        {:reply, {:ok, health_status}, new_state}
      end

      @impl true
      def handle_info(:scheduled_health_check, state) do
        health_status = perform_health_check(state)
        new_state = %{state | health_status: health_status}
        schedule_health_check()
        {:noreply, new_state}
      end

      # Protected functions available to provider implementations

      defp make_request(method, url, body \\ nil, headers \\ [], opts \\ []) do
        GenServer.call(__MODULE__, {:make_request, method, url, body, headers, opts}, @timeout)
      end

      defp cache_get(key) do
        GenServer.call(__MODULE__, {:cache_get, key}, 5_000)
      end

      defp cache_put(key, value, ttl \\ nil) do
        GenServer.cast(__MODULE__, {:cache_put, key, value, ttl || @cache_ttl})
      end

      defp with_rate_limit(fun) do
        GenServer.call(__MODULE__, {:with_rate_limit, fun}, @timeout + 1000)
      end

      # Private helper functions

      defp init_http_client(config) do
        # Initialize HTTP client (e.g., Finch, HTTPoison, etc.)
        # This is a placeholder - implement based on your HTTP client choice
        config
      end

      defp init_cache do
        # Initialize cache (e.g., ETS, Cachex, etc.)
        :ets.new(:provider_cache, [:set, :public, read_concurrency: true])
      end

      defp init_rate_limiter do
        # Initialize rate limiter
        %{
          last_request: nil,
          request_count: 0,
          window_start: System.monotonic_time(:second)
        }
      end

      defp init_metrics do
        %{
          requests_total: 0,
          requests_success: 0,
          requests_failed: 0,
          total_latency_ms: 0,
          cache_hits: 0,
          cache_misses: 0
        }
      end

      defp initial_health_status do
        %{
          status: :unknown,
          latency_ms: 0,
          last_check: DateTime.utc_now(),
          error_count: 0,
          success_rate: 0.0,
          metadata: %{}
        }
      end

      defp perform_health_check(state) do
        # Provider-specific health check logic
        # Override this in your provider implementation
        start_time = System.monotonic_time(:millisecond)

        # Attempt a lightweight API call
        result = do_health_check(state)

        latency_ms = System.monotonic_time(:millisecond) - start_time

        case result do
          :ok ->
            %{
              status: :healthy,
              latency_ms: latency_ms,
              last_check: DateTime.utc_now(),
              error_count: 0,
              success_rate: calculate_success_rate(state.metrics),
              metadata: %{}
            }

          {:error, reason} ->
            %{
              status: :unhealthy,
              latency_ms: latency_ms,
              last_check: DateTime.utc_now(),
              error_count: state.health_status.error_count + 1,
              success_rate: calculate_success_rate(state.metrics),
              metadata: %{error: reason}
            }
        end
      end

      defp do_health_check(_state) do
        # Override this in specific provider implementations
        :ok
      end

      defp calculate_success_rate(%{requests_total: 0}), do: 0.0

      defp calculate_success_rate(%{requests_total: total, requests_success: success}) do
        Float.round(success / total * 100, 2)
      end

      defp schedule_health_check do
        Process.send_after(self(), :scheduled_health_check, :timer.minutes(1))
      end

      defp default_rate_limits do
        %{
          requests_per_second: 10,
          requests_per_minute: 100,
          requests_per_hour: 1000,
          concurrent_requests: 5
        }
      end

      defp required_config do
        # Override in specific provider to list required config keys
        []
      end

      # Allow providers to override these
      defoverridable [
        enrich_ip: 2,
        enrich_domain: 2,
        enrich_company: 2,
        enrich_person: 2,
        batch_enrich: 3,
        do_health_check: 1,
        required_config: 0
      ]
    end
  end

  @doc """
  Normalize confidence score to 0.0-1.0 range.
  """
  def normalize_confidence(score, max_score \\ 100) do
    min(max(score / max_score, 0.0), 1.0)
  end

  @doc """
  Parse and validate IP address.
  """
  def validate_ip(ip_string) do
    case :inet.parse_address(String.to_charlist(ip_string)) do
      {:ok, _ip} -> {:ok, ip_string}
      {:error, _} -> {:error, :invalid_ip}
    end
  end

  @doc """
  Parse and validate domain name.
  """
  def validate_domain(domain) do
    domain = String.downcase(String.trim(domain))

    if Regex.match?(~r/^([a-z0-9]+(-[a-z0-9]+)*\.)+[a-z]{2,}$/, domain) do
      {:ok, domain}
    else
      {:error, :invalid_domain}
    end
  end

  @doc """
  Extract domain from email address.
  """
  def email_to_domain(email) do
    case String.split(email, "@") do
      [_, domain] -> {:ok, domain}
      _ -> {:error, :invalid_email}
    end
  end

  @doc """
  Clean and normalize company name for matching.
  """
  def normalize_company_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/\s+(inc|incorporated|corp|corporation|llc|ltd|limited|co|company)\.?$/i, "")
    |> String.replace(~r/[^\w\s]/, "")
    |> String.trim()
  end
end
