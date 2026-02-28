defmodule PrismaticPluginKit.Behaviours.Source do
  @moduledoc """
  Specialized behavior for source plugins that gather data from external systems.

  Source plugins implement the standard Plugin behavior and add source-specific
  capabilities for data collection, search, and details retrieval.

  ## Standard Actions

  All source plugins should support these standard actions:

  - `:search` - Search for resources matching a query
  - `:details` - Get detailed information about a specific resource
  - `:list` - List available resources (optional)
  - `:health_check` - Verify source availability

  ## Implementing a Source Plugin

      defmodule MyApp.Sources.CustomAPI do
        @behaviour PrismaticPluginKit.Behaviours.Source

        alias PrismaticPluginKit.Behaviours.Source
        alias PrismaticPluginKit.Schemas.PluginResult

        @impl Source
        def plugin_info do
          %{
            name: :custom_api,
            version: "1.0.0",
            type: :source,
            description: "Custom API data source",
            author: "Your Name",
            license: "MIT",
            capabilities: [:search, :details, :health_check],
            config_schema: %{
              api_key: {:string, required: true},
              base_url: {:string, default: "https://api.example.com"}
            }
          }
        end

        @impl Source
        def search(query, options, state) do
          results = perform_api_search(query, options, state)

          formatted_results = Enum.map(results, fn result ->
            %{
              source: :custom_api,
              source_id: result.id,
              title: result.title,
              url: result.url,
              data: result.data,
              confidence: result.confidence || 1.0,
              timestamp: DateTime.utc_now(),
              metadata: result.metadata || %{}
            }
          end)

          {:ok, %PluginResult{
            action: :search,
            data: formatted_results,
            metadata: %{
              query: query,
              count: length(formatted_results),
              source: :custom_api
            }
          }}
        end

        @impl Source
        def get_details(source_id, options, state) do
          case fetch_resource_details(source_id, options, state) do
            {:ok, details} ->
              result = %{
                source: :custom_api,
                source_id: source_id,
                data: details,
                timestamp: DateTime.utc_now(),
                metadata: %{retrieved_at: DateTime.utc_now()}
              }

              {:ok, %PluginResult{
                action: :details,
                data: result,
                metadata: %{source_id: source_id, source: :custom_api}
              }}

            {:error, reason} ->
              {:error, reason}
          end
        end

        @impl Source
        def rate_limit_info(state) do
          %Source.RateLimitInfo{
            limit: 100,
            remaining: get_remaining_requests(state),
            reset_at: get_reset_time(state),
            current_usage: calculate_usage(state)
          }
        end
      end

  ## Search Result Format

  All search results should follow this standardized format:

      %{
        source: :plugin_name,          # Plugin identifier
        source_id: "resource_123",     # Source-specific resource ID
        title: "Resource Title",       # Human-readable title
        url: "https://...",            # Optional URL to resource
        data: %{...},                  # Source-specific data
        confidence: 0.95,              # Confidence score (0.0-1.0)
        timestamp: ~U[2025-01-01 12:00:00Z], # When data was retrieved
        metadata: %{...}               # Additional metadata
      }

  ## Rate Limiting

  Source plugins should implement rate limiting to comply with external API limits:

      def search(query, options, state) do
        with :ok <- check_rate_limit(state),
             {:ok, results} <- perform_search(query, options, state) do
          format_results(results)
        else
          {:error, :rate_limited} = error -> error
          {:error, reason} -> {:error, reason}
        end
      end

  ## Error Handling

  Additional source-specific error reasons:
  - `:empty_query` - Search query is empty or invalid
  - `:invalid_source_id` - Source ID format is invalid
  - `:resource_not_found` - Specific resource not found
  - `:search_failed` - Search operation failed
  """

  alias PrismaticPluginKit.Behaviours.Plugin
  alias PrismaticPluginKit.Schemas.PluginResult

  @typedoc "Search query string"
  @type query :: String.t()

  @typedoc "Source-specific resource identifier"
  @type source_id :: String.t()

  @typedoc "Search or request options"
  @type options :: keyword() | map()

  @typedoc "Plugin state from init/1"
  @type state :: term()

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

  @typedoc "Detailed resource information"
  @type details :: map()

  @typedoc "Source error reasons"
  @type source_error ::
          :empty_query
          | :invalid_source_id
          | :resource_not_found
          | :search_failed
          | Plugin.error_reason()

  defmodule RateLimitInfo do
    @moduledoc """
    Rate limit information for a source plugin.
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
  Search for resources using the source's API.

  ## Parameters

  - `query` - Search query string
  - `options` - Source-specific search options (filters, pagination, etc.)
  - `state` - Plugin state from init/1

  ## Options

  Common options (source-specific):
  - `:limit` - Maximum number of results
  - `:offset` - Results offset for pagination
  - `:filters` - Additional search filters
  - `:sort` - Sort order specification

  ## Returns

  - `{:ok, PluginResult.t()}` - Successful search with results
  - `{:error, reason}` - Search failed

  ## Examples

      search("John Doe", [limit: 10, filters: %{country: "CZ"}], state)
      #=> {:ok, %PluginResult{data: [%{source: :my_source, ...}]}}

      search("", [], state)
      #=> {:error, :empty_query}
  """
  @callback search(query(), options(), state()) ::
              {:ok, PluginResult.t()} | {:error, source_error()}

  @doc """
  Get detailed information about a specific resource.

  ## Parameters

  - `source_id` - Source-specific resource identifier
  - `options` - Request options
  - `state` - Plugin state from init/1

  ## Options

  - `:include` - Additional fields to include
  - `:format` - Response format preference
  - `:cache` - Cache behavior preference

  ## Returns

  - `{:ok, PluginResult.t()}` - Detailed resource information
  - `{:error, reason}` - Request failed

  ## Examples

      get_details("resource_123", [include: [:metadata]], state)
      #=> {:ok, %PluginResult{data: %{source: :my_source, data: %{...}}}}

      get_details("invalid_id", [], state)
      #=> {:error, :resource_not_found}
  """
  @callback get_details(source_id(), options(), state()) ::
              {:ok, PluginResult.t()} | {:error, source_error()}

  @doc """
  Get current rate limit information for the source.

  ## Parameters

  - `state` - Plugin state from init/1

  ## Returns

  RateLimitInfo struct with current rate limit status.

  ## Examples

      rate_limit_info(state)
      #=> %RateLimitInfo{limit: 100, remaining: 45, reset_at: ~U[...]}
  """
  @callback rate_limit_info(state()) :: RateLimitInfo.t()

  # Note: Modules implementing Source must also implement Plugin behavior

  @doc """
  Helper function to validate search results format.

  Ensures all results conform to the standardized search result format.
  Use this in your search implementation before returning results.

  ## Examples

      def search(query, options, state) do
        raw_results = perform_search(query, options, state)
        formatted_results = format_results(raw_results)

        case validate_search_results(formatted_results) do
          :ok -> {:ok, %PluginResult{data: formatted_results}}
          {:error, reason} -> {:error, reason}
        end
      end
  """
  @spec validate_search_results([search_result()]) :: :ok | {:error, {:invalid_result, term()}}
  def validate_search_results(results) when is_list(results) do
    case Enum.find(results, &(not valid_search_result?(&1))) do
      nil -> :ok
      invalid -> {:error, {:invalid_result, invalid}}
    end
  end

  @doc """
  Check if a search result is valid according to the Source behavior spec.
  """
  @spec valid_search_result?(map()) :: boolean()
  def valid_search_result?(%{
        source: source,
        source_id: source_id,
        title: title,
        data: data,
        confidence: confidence,
        timestamp: timestamp
      })
      when is_atom(source) and is_binary(source_id) and is_binary(title) and
             is_map(data) and is_float(confidence) and
             confidence >= 0.0 and confidence <= 1.0 and
             is_struct(timestamp, DateTime) do
    true
  end

  def valid_search_result?(_), do: false

  @doc """
  Helper function to emit standardized telemetry events for source operations.
  """
  @spec emit_source_telemetry(atom(), atom(), term(), integer()) :: :ok
  def emit_source_telemetry(source_name, operation, result, duration) do
    {status, metadata} =
      case result do
        {:ok, %PluginResult{data: data}} when is_list(data) ->
          {:success, %{result_count: length(data)}}

        {:ok, %PluginResult{}} ->
          {:success, %{}}

        {:error, reason} ->
          {:error, %{error_reason: reason}}
      end

    :telemetry.execute(
      [:prismatic, :plugin, :source, operation],
      %{duration: duration},
      Map.merge(metadata, %{
        source: source_name,
        result: status
      })
    )
  end
end
