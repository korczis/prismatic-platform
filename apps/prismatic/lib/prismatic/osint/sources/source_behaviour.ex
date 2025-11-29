defmodule Prismatic.OSINT.Sources.SourceBehaviour do
  @moduledoc """
  Unified behavior for all OSINT intelligence sources.

  This behavior provides a standardized interface for all intelligence gathering sources,
  ensuring consistent API, error handling, rate limiting, and health monitoring across
  all OSINT adapters.

  ## Purpose

  The SourceBehaviour abstraction enables:
  - **Consistent API**: All sources implement the same interface
  - **Pluggable Architecture**: Easy to add new sources without changing core logic
  - **Health Monitoring**: Built-in health checks for all sources
  - **Rate Limiting**: Standardized rate limit information and enforcement
  - **Error Handling**: Uniform error responses across all sources
  - **Testing**: Mock sources for comprehensive testing

  ## Implementing a Source

      defmodule MyOSINT.Sources.LinkedInAdapter do
        @behaviour Prismatic.OSINT.Sources.SourceBehaviour

        alias Prismatic.OSINT.Sources.SourceBehaviour

        @impl true
        @spec search(term(), term()) :: term()
        def search(query, opts \\ []) do
          case perform_search(query, opts) do
            {:ok, results} ->
              {:ok, Enum.map(results, &format_result/1)}

            {:error, reason} ->
              {:error, reason}
          end
        end

        @impl true
        @spec get_details(term(), term()) :: {:ok, term()} | {:error, term()}
        def get_details(source_id, opts \\ []) do
          case fetch_profile(source_id, opts) do
            {:ok, profile} ->
              {:ok, format_profile_details(profile)}

            {:error, :not_found} ->
              {:error, :not_found}

            {:error, reason} ->
              {:error, reason}
          end
        end

        @impl true
        @spec health_check() :: term()
        def health_check do
          case api_client_available?() do
            true -> :ok
            false -> {:error, :api_unavailable}
          end
        end

        @impl true
        @spec rate_limit_info() :: term()
        def rate_limit_info do
          %SourceBehaviour.RateLimitStatus{
            limit: 100,
            remaining: get_remaining_requests(),
            reset_at: get_reset_time(),
            current_usage: get_current_usage()
          }
        end
      end

  ## Result Format

  All sources should return standardized result maps:

      %{
        source: :linkedin,
        source_id: "profile_12345",
        title: "John Doe - Software Engineer",
        url: "https://linkedin.com/in/johndoe",
        data: %{
          # Source-specific data
        },
        confidence: 0.95,
        timestamp: ~U[2025-11-08 12:00:00Z],
        metadata: %{
          # Additional metadata
        }
      }

  ## Error Handling

  Standard error reasons:
  - `:not_found` - Resource not found
  - `:rate_limited` - Rate limit exceeded
  - `:timeout` - Request timeout
  - `:invalid_credentials` - Authentication failed
  - `:api_unavailable` - External API down
  - `{:api_error, status, message}` - External API error

  ## Rate Limiting

  Sources should implement rate limiting to avoid API restrictions:

      @spec search(term(), term()) :: term()
      def search(query, opts) do
        with :ok <- check_rate_limit(),
             {:ok, results} <- perform_search(query, opts) do
          {:ok, results}
        else
          {:error, :rate_limited} = error -> error
          {:error, reason} -> {:error, reason}
        end
      end

  ## Health Monitoring

  Health checks should verify:
  - API connectivity
  - Authentication status
  - Rate limit headroom
  - Service availability

  ## Examples

      # Search for information
      {:ok, results} = LinkedInAdapter.search("John Doe", location: "Prague")

      # Get detailed information
      {:ok, details} = LinkedInAdapter.get_details("profile_12345")

      # Check health
      :ok = LinkedInAdapter.health_check()

      # Get rate limit status
      %{limit: 100, remaining: 45} = LinkedInAdapter.rate_limit_info()
  """

  @typedoc "Search query string"
  @type query :: String.t()

  @typedoc "Source-specific identifier for a resource"
  @type source_id :: String.t()

  @typedoc "Search/query options"
  @type options :: keyword()

  @typedoc "Standardized search result"
  @type search_result :: %{
          source: atom(),
          source_id: String.t(),
          title: String.t(),
          url: String.t() | nil,
          data: map(),
          confidence: float(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @typedoc "Detailed information about a resource"
  @type details :: map()

  @typedoc "Error reason"
  @type error_reason ::
          :not_found
          | :rate_limited
          | :timeout
          | :invalid_credentials
          | :api_unavailable
          | {:api_error, integer(), String.t()}
          | term()

  defmodule RateLimitStatus do
    @moduledoc """
    Rate limit status information for a source.
    """

    @type t :: %__MODULE__{
            limit: non_neg_integer(),
            remaining: non_neg_integer(),
            reset_at: DateTime.t() | nil,
            current_usage: float()
          }

    @enforce_keys [:limit, :remaining]
    defstruct [:limit, :remaining, :reset_at, current_usage: 0.0]
  end

  @doc """
  Search for information using the source's API.

  ## Parameters

  - `query` - Search query string
  - `opts` - Source-specific options (filters, pagination, etc.)

  ## Returns

  - `{:ok, [search_result()]}` - Successful search with results
  - `{:error, reason}` - Search failed

  ## Examples

      iex> MySource.search("John Doe", location: "Prague")
      {:ok, [
        %{source: :my_source, source_id: "123", title: "John Doe", ...}
      ]}

      iex> MySource.search("", [])
      {:error, :empty_query}
  """
  @callback search(query(), options()) :: {:ok, [search_result()]} | {:error, error_reason()}

  @doc """
  Get detailed information about a specific resource.

  ## Parameters

  - `source_id` - Source-specific identifier
  - `opts` - Request options

  ## Returns

  - `{:ok, details()}` - Detailed information
  - `{:error, reason}` - Request failed

  ## Examples

      iex> MySource.get_details("profile_12345")
      {:ok, %{
        id: "profile_12345",
        name: "John Doe",
        details: %{...}
      }}

      iex> MySource.get_details("nonexistent")
      {:error, :not_found}
  """
  @callback get_details(source_id(), options()) :: {:ok, details()} | {:error, error_reason()}

  @doc """
  Perform a health check on the source.

  ## Returns

  - `:ok` - Source is healthy and operational
  - `{:error, reason}` - Source is unhealthy or unreachable

  ## Examples

      iex> MySource.health_check()
      :ok

      iex> MySource.health_check()
      {:error, :api_unavailable}
  """
  @callback health_check() :: :ok | {:error, error_reason()}

  @doc """
  Get current rate limit information.

  ## Returns

  RateLimitStatus struct with current limit information.

  ## Examples

      iex> MySource.rate_limit_info()
      %RateLimitStatus{
        limit: 100,
        remaining: 45,
        reset_at: ~U[2025-11-08 13:00:00Z],
        current_usage: 0.55
      }
  """
  @callback rate_limit_info() :: RateLimitStatus.t()

  @doc """
  Helper function to validate search results.

  Use this to ensure all results from your source implementation
  conform to the expected format.

  ## Examples

      @spec search(term(), term()) :: term()
      def search(query, opts) do
        results = perform_search(query, opts)

        case validate_results(results) do
          :ok -> {:ok, results}
          {:error, reason} -> {:error, reason}
        end
      end
  """
  @spec validate_results([search_result()]) :: :ok | {:error, {:invalid_result, term()}}
  def validate_results(results) when is_list(results) do
    case Enum.find(results, &(not valid_result?(&1))) do
      nil -> :ok
      invalid -> {:error, {:invalid_result, invalid}}
    end
  end

  @doc """
  Check if a result is valid according to the SourceBehaviour spec.
  """
  @spec valid_result?(map()) :: boolean()
  def valid_result?(%{
        source: source,
        source_id: source_id,
        title: title,
        data: data,
        confidence: confidence,
        timestamp: timestamp
      })
      when is_atom(source) and is_binary(source_id) and is_binary(title) and
             is_map(data) and is_float(confidence) and
             is_struct(timestamp, DateTime) do
    true
  end

  def valid_result?(_), do: false

  @doc """
  Helper function to emit standardized telemetry events.

  ## Examples

      @spec search(term(), term()) :: term()
      def search(query, opts) do
        start_time = System.monotonic_time()

        result = perform_search(query, opts)

        emit_telemetry(
          :my_source,
          :search,
          result,
          System.monotonic_time() - start_time
        )

        result
      end
  """
  @spec emit_telemetry(atom(), atom(), {:ok, term()} | {:error, term()}, integer()) :: :ok
  def emit_telemetry(source_name, operation, result, duration) do
    {status, metadata} =
      case result do
        {:ok, results} when is_list(results) -> {:success, %{result_count: length(results)}}
        {:ok, _} -> {:success, %{}}
        {:error, reason} -> {:error, %{error_reason: reason}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :source, operation],
      %{duration: duration},
      Map.merge(metadata, %{
        source: source_name,
        result: status
      })
    )
  end

  @doc """
  Helper to create standardized error responses.
  """
  @spec error_response(error_reason(), String.t()) :: {:error, map()}
  def error_response(reason, message) do
    {:error,
     %{
       reason: reason,
       message: message,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end
end
