defmodule PrismaticCrawlerCore.CrawlerBehaviour do
  @moduledoc """
  Core behaviour for all crawler implementations.

  Defines standard interface for crawling, result handling, and health monitoring.

  ## Revolutionary Features
  - Nano-latency coordination via DirectChannel
  - AI-powered resource prediction
  - Holographic state restoration

  ## Example

      defmodule MyCrawler do
        @behaviour PrismaticCrawlerCore.CrawlerBehaviour

        @impl true
        def crawl(target, opts) do
          # Implementation
          {:ok, %{status: :ok, artifacts: [], metadata: %{}, duration_ms: 100, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}}
        end

        @impl true
        def health_check, do: :ok

        @impl true
        def rate_limit_status do
          %{limit: 100, remaining: 50, reset_at: DateTime.utc_now() |> DateTime.truncate(:second)}
        end

        @impl true
        def supported_protocols, do: ["http", "https"]

        @impl true
        def name, do: :my_crawler
      end
  """

  @type crawl_options :: %{
          required(:target) => String.t(),
          required(:depth) => non_neg_integer(),
          optional(:rate_limit) => pos_integer(),
          optional(:timeout_ms) => pos_integer(),
          optional(:user_agent) => String.t(),
          optional(:cookies) => map(),
          optional(:headers) => map(),
          optional(:proxy) => String.t(),
          optional(:javascript) => boolean(),
          optional(:max_retries) => non_neg_integer()
        }

  @type crawl_result :: %{
          status: :ok | :error | :rate_limited | :timeout,
          artifacts: [artifact()],
          metadata: map(),
          duration_ms: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @type artifact :: %{
          type: artifact_type(),
          data: map(),
          source_url: String.t(),
          confidence: float(),
          timestamp: DateTime.t()
        }

  @type artifact_type ::
          :html_content
          | :json_data
          | :xml_data
          | :social_profile
          | :business_record
          | :legal_document
          | :osint_finding
          | :metadata
          | :link

  @doc """
  Crawl a target URL/identifier and produce artifacts.

  ## Parameters

  - `target` - URL, domain, or identifier to crawl
  - `opts` - Crawl options (see `t:crawl_options/0`)

  ## Returns

  - `{:ok, crawl_result()}` - Successful crawl with artifacts
  - `{:error, term()}` - Crawl failure with reason
  """
  @callback crawl(target :: String.t(), opts :: crawl_options()) ::
              {:ok, crawl_result()} | {:error, term()}

  @doc """
  Check crawler health status.

  ## Returns

  - `:ok` - Crawler is healthy
  - `{:error, term()}` - Crawler is unhealthy with reason
  """
  @callback health_check() :: :ok | {:error, term()}

  @doc """
  Get current rate limit status.

  ## Returns

  Map with limit, remaining, and reset_at keys.
  """
  @callback rate_limit_status() :: %{
              limit: pos_integer(),
              remaining: non_neg_integer(),
              reset_at: DateTime.t()
            }

  @doc """
  List supported protocols for this crawler.

  ## Returns

  List of protocol strings (e.g., ["http", "https", "ftp"]).
  """
  @callback supported_protocols() :: [String.t()]

  @doc """
  Get crawler name/identifier.

  ## Returns

  Atom representing the crawler name.
  """
  @callback name() :: atom()
end
