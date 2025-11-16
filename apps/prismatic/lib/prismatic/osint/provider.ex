defmodule Prismatic.OSINT.Provider do
  @moduledoc """
  Behavior for OSINT investigation providers.

  Providers are plugins that gather intelligence from specific sources (registries,
  social media, news, technical infrastructure, etc.) and return standardized
  `Prismatic.OSINT.Finding` structs.

  ## Implementing a Provider

  To create a new provider, implement all three callbacks:

      defmodule MyApp.Providers.LinkedInProvider do
        @behaviour Prismatic.OSINT.Provider

        alias Prismatic.OSINT.Finding

        @impl true
        def init(opts) do
          # Validate configuration, set up API clients, etc.
          api_key = Keyword.fetch!(opts, :api_key)
          {:ok, %{api_key: api_key, rate_limiter: ...}}
        end

        @impl true
        @spec run(term(), term()) :: term()
        def run(subject, state) do
          # Fetch data from source
          case fetch_profile(subject, state) do
            {:ok, profile} ->
              findings = [
                Finding.new(
                  title: "Professional Profile Found",
                  category: :identity,
                  risk_level: :low,
                  confidence: 0.95,
                  source_type: :social,
                  source_ref: profile.url
                )
              ]
              {:ok, findings}

            {:error, reason} ->
              {:error, reason}
          end
        end

        @impl true
        def name, do: :linkedin_provider
      end

  ## Subject Format

  Providers should handle both string and map subjects:

  - String: `"REDACTED s.r.o."` - Company name or person name
  - Map: `%{name: "...", ico: "...", country: "CZ"}` - Structured data

  ## State Management

  The `state` returned by `init/1` is passed to every `run/2` call. Use it to store:

  - API credentials
  - Rate limiters
  - Connection pools
  - Caches

  ## Error Handling

  Providers should return `{:error, reason}` for failures. Common reasons:

  - `:not_found` - Subject not found in source
  - `:rate_limited` - API rate limit exceeded
  - `:timeout` - Request timed out
  - `:invalid_credentials` - Authentication failed
  - `{:api_error, status, message}` - External API error

  ## Telemetry

  Providers should emit telemetry events for monitoring:

      :telemetry.execute(
        [:prismatic, :osint, :provider, :run],
        %{duration: duration, findings_count: length(findings)},
        %{provider: name(), subject: subject, result: :success}
      )

  ## Testing

  Use deterministic test data in tests:

      defmodule MyProviderTest do
        use ExUnit.Case

        setup do
          {:ok, state} = MyProvider.init(api_key: "test-key")
          %{state: state}
        end

        test "returns findings for valid subject", %{state: state} do
          assert {:ok, findings} = MyProvider.run("test subject", state)
          assert length(findings) > 0
        end
      end
  """

  alias Prismatic.OSINT.Finding

  @type subject :: String.t() | map()
  @type state :: term()
  @type findings :: [Finding.t()]
  @type error_reason ::
          :not_found
          | :rate_limited
          | :timeout
          | :invalid_credentials
          | {:api_error, integer(), String.t()}
          | term()

  @doc """
  Initialize the provider with configuration options.

  Called once when the provider is loaded. Use this to:
  - Validate configuration
  - Set up API clients
  - Initialize rate limiters
  - Prepare connection pools

  ## Options

  Provider-specific. Common examples:

  - `:api_key` - API authentication key
  - `:base_url` - API base URL
  - `:timeout` - Request timeout in milliseconds
  - `:rate_limit` - Max requests per second
  - `:cache_ttl` - Cache time-to-live in seconds

  ## Examples

      iex> MyProvider.init(api_key: "sk-test-123", timeout: 5000)
      {:ok, %{api_key: "sk-test-123", timeout: 5000}}

      iex> MyProvider.init([]) # missing required api_key
      {:error, :missing_api_key}
  """
  @callback init(opts :: keyword()) :: {:ok, state()} | {:error, term()}

  @doc """
  Execute the provider's intelligence gathering for a given subject.

  This is where the actual OSINT work happens. The provider should:

  1. Query its data source (API, database, web scraping, etc.)
  2. Transform results into `Finding` structs
  3. Return all findings or an error

  ## Return Values

  - `{:ok, [Finding.t()]}` - Success with zero or more findings
  - `{:error, reason}` - Failure with descriptive reason

  ## Examples

      # Successful investigation with findings
      iex> MyProvider.run("REDACTED s.r.o.", state)
      {:ok, [
        %Finding{title: "Company Active", risk_level: :low, ...},
        %Finding{title: "Clean Legal Record", risk_level: :low, ...}
      ]}

      # Successful but no data found
      iex> MyProvider.run("NonexistentCorp", state)
      {:ok, []}

      # API failure
      iex> MyProvider.run("Subject", broken_state)
      {:error, :invalid_credentials}
  """
  @callback run(subject(), state()) :: {:ok, findings()} | {:error, error_reason()}

  @doc """
  Returns the unique identifier for this provider.

  Used for:
  - Logging and telemetry
  - Configuration lookups
  - UI display
  - Enabling/disabling specific providers

  Must be unique across all providers.

  ## Examples

      iex> MyProvider.name()
      :my_custom_provider

      iex> AresProvider.name()
      :ares_registry
  """
  @callback name() :: atom()

  @doc """
  Helper to validate Finding structs before returning.

  Use this in your provider's `run/2` implementation to ensure all findings
  are valid before returning them.

  ## Examples

      @spec run(term(), term()) :: term()
      def run(subject, state) do
        findings = [
          Finding.new(title: "...", category: :legal, risk_level: :low, confidence: 0.9)
        ]

        case Provider.validate_findings(findings) do
          :ok -> {:ok, findings}
          {:error, reason} -> {:error, reason}
        end
      end
  """
  @spec validate_findings(findings()) :: :ok | {:error, {:invalid_finding, Finding.t()}}
  def validate_findings(findings) when is_list(findings) do
    case Enum.find(findings, &(not Finding.valid?(&1))) do
      nil -> :ok
      invalid -> {:error, {:invalid_finding, invalid}}
    end
  end

  @doc """
  Helper to emit standardized telemetry events for provider execution.

  ## Examples

      @spec run(term(), term()) :: term()
      def run(subject, state) do
        start_time = System.monotonic_time()

        result = do_investigation(subject, state)

        Provider.emit_telemetry(
          name(),
          subject,
          result,
          System.monotonic_time() - start_time
        )

        result
      end
  """
  @spec emit_telemetry(atom(), subject(), {:ok, findings()} | {:error, term()}, integer()) :: :ok
  def emit_telemetry(provider_name, subject, result, duration) do
    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: reason}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      Map.merge(metadata, %{
        provider: provider_name,
        subject: inspect(subject),
        result: status
      })
    )
  end
end
