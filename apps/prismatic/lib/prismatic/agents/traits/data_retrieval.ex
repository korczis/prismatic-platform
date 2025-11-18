defmodule Prismatic.Agents.Traits.DataRetrieval do
  @moduledoc """
  Protocol for agents with data retrieval capabilities.

  Agents implementing this trait can fetch data from various sources,
  transform and enrich data, and cache results.

  ## Capabilities

  - Data fetching from APIs, databases, files
  - Data transformation and enrichment
  - Caching and memoization
  - Rate limiting and backoff
  - Error handling and retry

  ## Usage

      defmodule MyApp.Agents.DataFetcher do
        use Prismatic.Agents.Agent

        defimpl Prismatic.Agents.Traits.DataRetrieval do
          @spec fetch(term(), term(), term(), term()) :: term()
          def fetch(agent_state, source, query, options) do
            # Fetch data from source
            case source do
              {:api, url} -> fetch_from_api(url, query, options)
              {:database, conn} -> fetch_from_database(conn, query, options)
              {:file, path} -> fetch_from_file(path, query, options)
            end
          end

          @spec capabilities(term()) :: term()
          def capabilities(agent_state) do
            [:api_fetching, :database_querying, :file_reading, :caching]
          end
        end
      end

  """

  @type data_source ::
          {:api, url :: String.t()}
          | {:database, connection :: term()}
          | {:file, path :: String.t()}
          | {:cache, key :: String.t()}

  @type query :: term()
  @type retrieval_options :: keyword()
  @type data_result :: term()

  @doc """
  Fetches data from specified source.

  ## Arguments

  - `agent_state` - Current agent state
  - `source` - Data source specification
  - `query` - Query or filter criteria
  - `options` - Retrieval options:
    - `:timeout` - Request timeout (ms)
    - `:cache` - Whether to cache results
    - `:retry` - Retry strategy (:exponential_backoff, :fixed, :none)
    - `:max_retries` - Maximum retry attempts

  ## Returns

  - `{:ok, data_result}` - Data fetched successfully
  - `{:error, reason}` - Fetch failed

  """
  @callback fetch(
              agent_state :: map(),
              source :: data_source(),
              query :: query(),
              options :: retrieval_options()
            ) ::
              {:ok, data_result()} | {:error, term()}

  @doc """
  Transforms retrieved data to target format.

  ## Arguments

  - `agent_state` - Current agent state
  - `data` - Raw data to transform
  - `transform_spec` - Transformation specification
  - `options` - Transform options

  ## Returns

  - `{:ok, transformed_data}` - Transformation successful
  - `{:error, reason}` - Transformation failed

  """
  @callback transform(
              agent_state :: map(),
              data :: term(),
              transform_spec :: map(),
              options :: retrieval_options()
            ) ::
              {:ok, term()} | {:error, term()}

  @doc """
  Enriches data with additional information from other sources.

  ## Arguments

  - `agent_state` - Current agent state
  - `data` - Data to enrich
  - `enrichment_sources` - Additional data sources
  - `options` - Enrichment options

  ## Returns

  - `{:ok, enriched_data}` - Enrichment successful
  - `{:error, reason}` - Enrichment failed

  """
  @callback enrich(
              agent_state :: map(),
              data :: term(),
              enrichment_sources :: [data_source()],
              options :: retrieval_options()
            ) ::
              {:ok, term()} | {:error, term()}

  @doc """
  Returns list of data retrieval capabilities this agent provides.

  ## Returns

  List of capability atoms like:
  - `:api_fetching`
  - `:database_querying`
  - `:file_reading`
  - `:caching`
  - `:streaming`
  - `:transformation`
  - `:enrichment`

  """
  @callback capabilities(agent_state :: map()) :: [atom()]
end
