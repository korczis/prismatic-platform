defmodule Prismatic.DataSources.Connectors.CzechMedia do
  @moduledoc """
  Connector for Czech media monitoring and sentiment analysis.

  Searches major Czech news outlets for company/person mentions,
  performs sentiment analysis, and identifies reputation risks.

  ## Configuration

      %{
        "lookback_days" => 365,
        "sources" => ["idnes", "novinky", "aktualne", "ihned", "lidovky"],
        "sentiment_analysis" => true,
        "max_results" => 100
      }

  ## Supported Sources

  - iDNES.cz - Major Czech news portal
  - Novinky.cz - Popular news site
  - Aktuálně.cz - Current affairs
  - iHNED.cz - Business news
  - Lidovky.cz - Daily news
  - Seznam Zprávy - Seznam news
  - Echo24.cz - Alternative news
  """

  @behaviour Prismatic.DataSources.Connector

  require Logger

  @sources %{
    "idnes" => "https://www.idnes.cz",
    "novinky" => "https://www.novinky.cz",
    "aktualne" => "https://www.aktualne.cz",
    "ihned" => "https://www.ihned.cz",
    "lidovky" => "https://www.lidovky.cz",
    "seznam_zpravy" => "https://www.seznamzpravy.cz",
    "echo24" => "https://echo24.cz"
  }

  @timeout 30_000

  @impl true
  def fetch(target, config) do
    lookback_days = config["lookback_days"] || 365
    sources = config["sources"] || Map.keys(@sources)
    max_results = config["max_results"] || 100

    search_terms = build_search_terms(target)

    Logger.info("Searching Czech media for: #{inspect(search_terms)}")

    # Search each source
    results =
      sources
      |> Enum.map(fn source ->
        Task.async(fn ->
          search_source(source, search_terms, lookback_days, max_results)
        end)
      end)
      |> Task.await_many(@timeout)
      |> Enum.reject(&is_nil/1)
      |> List.flatten()

    # Perform sentiment analysis if enabled
    results =
      if config["sentiment_analysis"] do
        Enum.map(results, &add_sentiment_analysis/1)
      else
        results
      end

    # Calculate aggregate metrics
    metrics = calculate_metrics(results)

    {:ok,
     %{
       source: "czech_media",
       target: target,
       results: results,
       metrics: metrics,
       sources_searched: sources,
       total_mentions: length(results),
       fetched_at: DateTime.utc_now()
     }}
  end

  @impl true
  def validate_config(config) do
    optional = ["lookback_days", "sources", "sentiment_analysis", "max_results"]

    invalid_keys =
      Map.keys(config)
      |> Enum.reject(&(&1 in optional))

    if Enum.empty?(invalid_keys) do
      :ok
    else
      {:error, "Invalid config keys: #{inspect(invalid_keys)}"}
    end
  end

  @impl true
  def metadata do
    %{
      name: "Czech Media Monitoring",
      description: "Searches major Czech news outlets for mentions and sentiment",
      required_config: [],
      optional_config: ["lookback_days", "sources", "sentiment_analysis", "max_results"],
      supported_targets: ["company_name", "person_name", "ico"],
      supported_sources: Map.keys(@sources)
    }
  end

  ## Private Functions

  defp build_search_terms(target) do
    [
      target["company_name"] || target["name"],
      target["ico"]
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp search_source(source, search_terms, lookback_days, max_results) do
    base_url = @sources[source]

    unless base_url do
      Logger.warning("Unknown media source: #{source}")
      nil
    else
      # Construct Google search query for site
      # This is a placeholder - in production, use proper news APIs
      search_query =
        search_terms
        |> Enum.join(" OR ")
        |> URI.encode()

      # Calculate date range
      start_date = Date.add(Date.utc_today(), -lookback_days)

      google_search_url =
        "https://www.google.com/search?q=site:#{URI.parse(base_url).host}+#{search_query}&tbs=cdr:1,cd_min:#{start_date}"

      Logger.info("Searching #{source}: #{google_search_url}")

      # TODO(PLAT-1134): Implement proper scraping or use news APIs [priority:high, misc]
      # For now, return placeholder data
      [
        %{
          source: source,
          title: "Article about #{Enum.at(search_terms, 0)}",
          url: "#{base_url}/article/placeholder",
          published_at: DateTime.utc_now(),
          excerpt: "This is a placeholder article...",
          relevance_score: 0.8
        }
      ]
      |> Enum.take(max_results)
    end
  end

  defp add_sentiment_analysis(article) do
    # TODO(PLAT-1135): Implement real sentiment analysis [priority:high, misc]
    # Options:
    # 1. Czech sentiment analysis model
    # 2. Translation + multilingual model
    # 3. External API (AWS Comprehend, Google NLP)

    sentiment = calculate_simple_sentiment(article.title <> " " <> article.excerpt)

    Map.merge(article, %{
      sentiment: sentiment,
      sentiment_score: sentiment.score,
      sentiment_label: sentiment.label
    })
  end

  defp calculate_simple_sentiment(text) do
    # Simple keyword-based sentiment (placeholder)
    text_lower = String.downcase(text)

    positive_keywords = ~w(úspěch zisk růst pozitivní dobrý vynikající)
    negative_keywords = ~w(problém ztráta pokles negativní špatný skandál)

    positive_count = count_keywords(text_lower, positive_keywords)
    negative_count = count_keywords(text_lower, negative_keywords)

    score =
      cond do
        positive_count > negative_count -> 0.6
        negative_count > positive_count -> -0.6
        true -> 0.0
      end

    label =
      cond do
        score > 0.3 -> "positive"
        score < -0.3 -> "negative"
        true -> "neutral"
      end

    %{score: score, label: label}
  end

  defp count_keywords(text, keywords) do
    keywords
    |> Enum.count(&String.contains?(text, &1))
  end

  defp calculate_metrics(results) do
    total = length(results)

    if total == 0 do
      %{
        total_mentions: 0,
        avg_sentiment: 0.0,
        positive_ratio: 0.0,
        negative_ratio: 0.0,
        neutral_ratio: 0.0
      }
    else
      sentiments = Enum.map(results, & &1.sentiment_score)
      avg_sentiment = Enum.sum(sentiments) / total

      positive = Enum.count(results, &(&1.sentiment_label == "positive"))
      negative = Enum.count(results, &(&1.sentiment_label == "negative"))
      neutral = Enum.count(results, &(&1.sentiment_label == "neutral"))

      %{
        total_mentions: total,
        avg_sentiment: Float.round(avg_sentiment, 2),
        positive_ratio: Float.round(positive / total, 2),
        negative_ratio: Float.round(negative / total, 2),
        neutral_ratio: Float.round(neutral / total, 2),
        date_range: get_date_range(results)
      }
    end
  end

  defp get_date_range(results) do
    dates = Enum.map(results, & &1.published_at)

    if Enum.empty?(dates) do
      nil
    else
      %{
        earliest: Enum.min(dates, DateTime),
        latest: Enum.max(dates, DateTime)
      }
    end
  end
end
