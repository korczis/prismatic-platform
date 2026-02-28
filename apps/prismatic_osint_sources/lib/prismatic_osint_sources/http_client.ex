defmodule PrismaticOsintSources.HTTPClient do
  @moduledoc """
  Tesla-based HTTP client for OSINT adapters with best practices.

  Provides optimized HTTP client with:
  - Connection pooling via Hackney
  - Automatic JSON encoding/decoding
  - Retry with exponential backoff
  - Timeout configuration
  - Request/response logging
  - Telemetry integration
  - Circuit breaker integration

  ## Usage

      defmodule MyAdapter do
        use PrismaticOsintSources.HTTPClient,
          base_url: "https://api.example.com",
          timeout: 30_000,
          retries: 3

        def get_data(query) do
          get("/search", query: [q: query])
        end
      end

  ## Configuration

      config :prismatic_osint_sources, :http_client,
        timeout: 30_000,
        retries: 3,
        pool_size: 100,
        max_connections: 50
  """

  @doc """
  Tesla client builder macro.

  Creates a Tesla client with optimized middleware stack.
  """
  defmacro __using__(opts \\ []) do
    base_url = Keyword.get(opts, :base_url)
    timeout = Keyword.get(opts, :timeout, 30_000)
    retries = Keyword.get(opts, :retries, 3)

    quote do
      use Tesla

      alias Tesla.Middleware

      # Optimized middleware stack
      plug(Middleware.BaseUrl, unquote(base_url))
      plug(Middleware.Timeout, timeout: unquote(timeout))

      plug(Middleware.JSON,
        engine: Jason,
        decode_content_types: ["application/json", "text/json"]
      )

      plug(Middleware.Logger, debug: false, log_level: :debug)
      plug(Middleware.Telemetry, event_name: [:prismatic_osint, :http_request])

      plug(PrismaticOsintSources.HTTPClient.RetryMiddleware,
        max_retries: unquote(retries),
        should_retry: &PrismaticOsintSources.HTTPClient.should_retry?/1
      )

      plug(Middleware.FollowRedirects, max_redirects: 3)

      # Hackney adapter with connection pooling
      adapter(Tesla.Adapter.Hackney,
        pool: :osint_http_pool,
        recv_timeout: unquote(timeout),
        connect_timeout: 15_000,
        ssl_options: [
          verify: :verify_peer,
          cacerts: :certifi.cacerts(),
          depth: 5,
          customize_hostname_check: [
            match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
          ]
        ]
      )

      @doc """
      HTTP GET with automatic error handling.
      """
      @spec http_get(String.t(), keyword()) :: {:ok, Tesla.Env.t()} | {:error, term()}
      def http_get(url, opts \\ []) do
        case get(url, opts) do
          {:ok, %Tesla.Env{status: status} = response} when status in 200..299 ->
            {:ok, response}

          {:ok, %Tesla.Env{status: status}} ->
            {:error, {:http_error, status}}

          {:error, reason} ->
            {:error, reason}
        end
      end

      @doc """
      HTTP POST with automatic error handling.
      """
      @spec http_post(String.t(), term(), keyword()) :: {:ok, Tesla.Env.t()} | {:error, term()}
      def http_post(url, body, opts \\ []) do
        case post(url, body, opts) do
          {:ok, %Tesla.Env{status: status} = response} when status in 200..299 ->
            {:ok, response}

          {:ok, %Tesla.Env{status: status}} ->
            {:error, {:http_error, status}}

          {:error, reason} ->
            {:error, reason}
        end
      end

      @doc """
      Extract JSON body from Tesla response.
      """
      @spec extract_json(Tesla.Env.t()) :: {:ok, term()} | {:error, :invalid_json}
      def extract_json(%Tesla.Env{body: body}) when is_map(body) or is_list(body) do
        {:ok, body}
      end

      def extract_json(%Tesla.Env{body: body}) when is_binary(body) do
        case Jason.decode(body) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, _} -> {:error, :invalid_json}
        end
      end

      def extract_json(_), do: {:error, :invalid_json}

      defoverridable http_get: 2, http_post: 3
    end
  end

  @doc """
  Retry logic for failed requests.
  """
  @spec should_retry?({:ok, Tesla.Env.t()} | {:error, term()}) :: boolean()
  def should_retry?({:ok, %Tesla.Env{status: status}}) when status in [429, 502, 503, 504],
    do: true

  def should_retry?({:error, :timeout}), do: true
  def should_retry?({:error, :econnrefused}), do: true
  def should_retry?({:error, :closed}), do: true
  def should_retry?(_), do: false

  # Custom retry middleware with exponential backoff
  defmodule RetryMiddleware do
    @moduledoc """
    Tesla middleware for retrying failed requests with exponential backoff.
    """

    @behaviour Tesla.Middleware

    def call(env, next, opts) do
      max_retries = Keyword.get(opts, :max_retries, 3)

      should_retry =
        Keyword.get(opts, :should_retry, &PrismaticOsintSources.HTTPClient.should_retry?/1)

      do_retry(env, next, should_retry, max_retries, 1)
    end

    defp do_retry(env, next, should_retry, max_retries, attempt) do
      result = Tesla.run(env, next)

      if attempt <= max_retries and should_retry.(result) do
        backoff_ms = (:math.pow(2, attempt - 1) * 1000) |> trunc()

        receive do
        after
          backoff_ms -> :ok
        end

        do_retry(env, next, should_retry, max_retries, attempt + 1)
      else
        result
      end
    end
  end
end
