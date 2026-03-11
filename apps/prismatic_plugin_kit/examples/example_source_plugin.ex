defmodule PrismaticPluginKit.Examples.ExampleSourcePlugin do
  @moduledoc """
  Example source plugin demonstrating PrismaticPluginKit.Behaviours.Source implementation.

  This plugin shows how to create a source plugin that integrates with
  external APIs, handles rate limiting, and provides standardized results.
  """

  @behaviour PrismaticPluginKit.Behaviours.Source

  alias PrismaticPluginKit.Behaviours.Source
  alias PrismaticPluginKit.Schemas.PluginResult

  require Logger

  @impl Source
  def plugin_info do
    %{
      name: :example_source,
      version: "1.0.0",
      type: :source,
      description: "Example source plugin for demonstration",
      author: "Prismatic Platform Team",
      license: "MIT",
      capabilities: [:search, :details, :health_check],
      config_schema: %{
        api_key: {:string, required: true},
        base_url: {:string, default: "https://api.example.com"},
        timeout: {:integer, default: 30_000, min: 1000, max: 60_000},
        retry_attempts: {:integer, default: 3, min: 0, max: 5}
      }
    }
  end

  @impl Source
  def init(config) do
    api_key = Map.fetch!(config, :api_key)
    base_url = Map.get(config, :base_url, "https://api.example.com")
    timeout = Map.get(config, :timeout, 30_000)
    retry_attempts = Map.get(config, :retry_attempts, 3)

    # Validate API key format (example validation)
    if String.length(api_key) < 10 do
      {:error, :invalid_api_key}
    else
      state = %{
        api_key: api_key,
        base_url: base_url,
        timeout: timeout,
        retry_attempts: retry_attempts,
        request_count: 0
      }

      Logger.info("ExampleSourcePlugin initialized with base_url: #{base_url}")
      {:ok, state}
    end
  end

  @impl Source
  def search(query, options, state) do
    Logger.debug("Searching for: #{query} with options: #{inspect(options)}")

    try do
      # Simulate API search
      results = perform_search(query, options, state)

      formatted_results =
        Enum.map(results, fn result ->
          %{
            source: :example_source,
            source_id: result.id,
            title: result.title,
            url: result.url,
            data: result,
            confidence: result.confidence,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{
              search_query: query,
              search_options: options,
              api_response_time: result.response_time_ms
            }
          }
        end)

      result =
        PluginResult.new(
          action: :search,
          data: formatted_results,
          metadata: %{
            query: query,
            count: length(formatted_results),
            source: :example_source,
            searched_at: DateTime.utc_now()
          }
        )

      {:ok, result}
    rescue
      error ->
        Logger.error("Search failed: #{inspect(error)}")
        {:error, :search_failed}
    end
  end

  @impl Source
  def get_details(source_id, options, state) do
    Logger.debug("Getting details for: #{source_id} with options: #{inspect(options)}")

    try do
      # Simulate API details fetch
      details = fetch_details(source_id, options, state)

      result_data = %{
        source: :example_source,
        source_id: source_id,
        data: details,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: %{
          retrieved_at: DateTime.utc_now(),
          api_response_time: details.response_time_ms
        }
      }

      result =
        PluginResult.new(
          action: :details,
          data: result_data,
          metadata: %{
            source_id: source_id,
            source: :example_source
          }
        )

      {:ok, result}
    rescue
      error ->
        Logger.error("Details fetch failed: #{inspect(error)}")
        {:error, :resource_not_found}
    end
  end

  @impl Source
  def rate_limit_info(state) do
    # Simulate rate limit info from API headers
    %Source.RateLimitInfo{
      limit: 100,
      remaining: max(0, 100 - rem(state.request_count, 100)),
      reset_at: DateTime.add(DateTime.utc_now(), 3600),
      current_usage: min(1.0, state.request_count / 100)
    }
  end

  @impl PrismaticPluginKit.Behaviours.Plugin
  def execute(action, params, state) do
    case action do
      :search ->
        search(params[:query], params[:options] || [], state)

      :details ->
        get_details(params[:source_id], params[:options] || [], state)

      _ ->
        {:error, {:unsupported_action, action}}
    end
  end

  @impl PrismaticPluginKit.Behaviours.Plugin
  def health_check(state) do
    try do
      # Simulate health check API call
      case simulate_health_check(state) do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.warning("Health check failed: #{inspect(reason)}")
          {:error, :api_unavailable}
      end
    rescue
      error ->
        Logger.error("Health check crashed: #{inspect(error)}")
        {:error, :health_check_failed}
    end
  end

  @impl PrismaticPluginKit.Behaviours.Plugin
  def terminate(_reason, _state) do
    Logger.info("ExampleSourcePlugin terminated")
    :ok
  end

  ## Private Implementation Functions

  defp perform_search(query, options, state) do
    limit = Keyword.get(options, :limit, 10)
    response_time = :rand.uniform(500) + 100

    # Simulate API search results
    1..limit
    |> Enum.map(fn i ->
      %{
        id: "result_#{i}_#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}",
        title: "Example Result #{i} for '#{query}'",
        description: "This is a simulated search result for demonstration purposes.",
        url: "#{state.base_url}/resource/#{i}",
        confidence: 0.7 + :rand.uniform() * 0.3,
        response_time_ms: response_time,
        metadata: %{
          api_version: "1.0",
          result_type: "standard",
          relevance_score: :rand.uniform()
        }
      }
    end)
  end

  defp fetch_details(source_id, _options, state) do
    response_time = :rand.uniform(300) + 50

    %{
      id: source_id,
      title: "Detailed Information for #{source_id}",
      description: "This would contain comprehensive details from the external API.",
      content: "Lorem ipsum dolor sit amet, consectetur adipiscing elit...",
      url: "#{state.base_url}/resource/#{source_id}",
      created_at: DateTime.add(DateTime.utc_now(), -:rand.uniform(86400 * 30)),
      updated_at: DateTime.add(DateTime.utc_now(), -:rand.uniform(86400)),
      response_time_ms: response_time,
      metadata: %{
        api_version: "1.0",
        detail_level: "full",
        cache_status: "miss"
      },
      tags: ["example", "demo", "plugin"],
      category: "sample_data"
    }
  end

  defp simulate_health_check(state) do
    # Simulate various health check outcomes
    case :rand.uniform(10) do
      n when n <= 8 ->
        # 80% success rate
        :ok

      9 ->
        # 10% temporary failure
        {:error, :temporary_unavailable}

      10 ->
        # 10% service error
        {:error, :service_error}
    end
  end
end