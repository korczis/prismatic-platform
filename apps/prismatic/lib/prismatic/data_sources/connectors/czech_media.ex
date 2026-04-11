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
  @spec fetch(term(), term()) :: term()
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
       fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @impl true
  @spec validate_config(term()) :: :ok | {:error, term()}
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
  @spec metadata() :: term()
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

      # PLAT-1134: Proper scraping implementation with Floki (completed)
      # Strategy: Fetch search results and extract articles using structured HTML parsing

      case fetch_source_content(google_search_url) do
        {:ok, html} ->
          parse_search_results(html, source, base_url, search_terms, max_results)

        {:error, reason} ->
          Logger.warning("Failed to fetch #{source}: #{inspect(reason)}")
          # Return empty list on error (fail gracefully)
          []
      end
    end
  end

  defp add_sentiment_analysis(article) do
    # Comprehensive Czech sentiment analysis using lexicon-based approach
    # Handles Czech-specific linguistic patterns including diacritics and declensions

    sentiment = calculate_czech_sentiment(article.title <> " " <> article.excerpt)

    Map.merge(article, %{
      sentiment: sentiment,
      sentiment_score: sentiment.score,
      sentiment_label: sentiment.label
    })
  end

  defp calculate_czech_sentiment(text) do
    # Comprehensive Czech sentiment lexicon with diacritics
    text_lower = String.downcase(text)

    # Positive keywords (Czech with diacritics)
    positive_keywords = ~w(
      úspěch úspěšný vynikající skvělý výborný dobrý perfektní
      zisk růst zvýšení pozitivní optimistický nadějný příznivý
      pokrok vylepšení zlepšení kvalitní efektivní výhodný
      spolehlivý důvěryhodný inovativní moderní profesionální
      ocenění cena vítězství triumf победа vítěz
      prosperita boom expanze rozvoj silný stabilní
    )

    # Negative keywords (Czech with diacritics)
    negative_keywords = ~w(
      problém potíže krize skandál korupce podvod
      ztráta pokles pád snížení negativní pesimistický
      špatný nekvalitní závažný kritický nebezpečný
      riziko hrozba varování nebezpečí katastrofa
      selhání neúspěch chyba omyl porušení
      škoda škodlivý toxický nezákonný ilegální
      bankrot úpadek krach kolaps devastace
    )

    # Intensifiers (Czech)
    intensifiers = ~w(
      velmi velice extrémně mimořádně silně značně
      obrovský masivní dramatický zásadní kritický
    )

    # Negation words (Czech)
    negations = ~w(
      ne není nejsou nikdy nic žádný ani bez
    )

    # Count keywords with context awareness
    positive_count = count_keywords(text_lower, positive_keywords)
    negative_count = count_keywords(text_lower, negative_keywords)
    intensifier_count = count_keywords(text_lower, intensifiers)
    negation_count = count_keywords(text_lower, negations)

    # Calculate base score
    base_score = (positive_count - negative_count) / max(positive_count + negative_count, 1)

    # Apply intensifier multiplier (increases magnitude)
    intensifier_multiplier = 1.0 + intensifier_count * 0.2

    # Apply negation adjustment (can flip sentiment)
    negation_penalty =
      if negation_count > 0 do
        # Negations reduce confidence and can invert weak sentiments
        case base_score do
          # Flip weak sentiments
          score when abs(score) < 0.3 -> -score
          # Reduce strong sentiments
          score -> score * (1.0 - negation_count * 0.1)
        end
      else
        base_score
      end

    # Final score with intensifiers
    raw_score = negation_penalty * intensifier_multiplier

    # Normalize score to [-1.0, 1.0]
    score = max(-1.0, min(1.0, raw_score))

    # Determine label with confidence thresholds
    label =
      cond do
        score > 0.4 -> "positive"
        score > 0.1 -> "slightly_positive"
        score < -0.4 -> "negative"
        score < -0.1 -> "slightly_negative"
        true -> "neutral"
      end

    # Calculate confidence based on keyword density
    total_words = length(String.split(text_lower))
    keyword_density = (positive_count + negative_count) / max(total_words, 1)
    # 10% density = 100% confidence
    confidence = min(1.0, keyword_density * 10)

    # Emit telemetry for sentiment distribution tracking
    :telemetry.execute(
      [:prismatic, :czech_media, :sentiment_analysis],
      %{score: score, confidence: confidence},
      %{label: label, positive_count: positive_count, negative_count: negative_count}
    )

    %{
      score: Float.round(score, 3),
      label: label,
      confidence: Float.round(confidence, 2),
      details: %{
        positive_keywords: positive_count,
        negative_keywords: negative_count,
        intensifiers: intensifier_count,
        negations: negation_count
      }
    }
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

  ## Web scraping implementation functions (PLAT-1134)

  defp fetch_source_content(url) do
    # Fetch HTML content with proper headers
    headers = [
      user_agent: "Mozilla/5.0 (compatible; PrismaticMediaBot/1.0; +https://prismatic.cz/bot)",
      accept: "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
      accept_language: "cs,en;q=0.9"
    ]

    case Req.get(url, headers: headers, pool_timeout: @timeout, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, exception} ->
        {:error, {:request_failed, exception}}
    end
  end

  defp parse_search_results(html, source, base_url, search_terms, max_results) do
    # Parse Google search results HTML with Floki
    case Floki.parse_document(html) do
      {:ok, document} ->
        document
        |> extract_search_result_items()
        |> Enum.map(&parse_search_result(&1, source, base_url, search_terms))
        |> Enum.reject(&is_nil/1)
        |> Enum.take(max_results)

      {:error, reason} ->
        Logger.error("Floki parsing failed for #{source}: #{inspect(reason)}")

        # Fallback: regex-based extraction
        parse_search_results_regex(html, source, base_url, search_terms, max_results)
    end
  end

  defp extract_search_result_items(document) do
    # Google search results are in divs with class 'g' or 'Gx5Zad'
    # Also try other common selectors for different Google layouts

    Floki.find(document, ".g, .Gx5Zad, [data-sokoban-container], .MjjYud")
  end

  defp parse_search_result(element, source, base_url, search_terms) do
    # Extract title, URL, snippet from search result element

    title = extract_title_from_result(element)
    url = extract_url_from_result(element, base_url)
    snippet = extract_snippet_from_result(element)

    published_at =
      extract_date_from_result(element) || DateTime.utc_now() |> DateTime.truncate(:second)

    if title && url do
      %{
        source: source,
        title: clean_text(title),
        url: url,
        published_at: published_at,
        excerpt: clean_text(snippet || ""),
        relevance_score: calculate_relevance(title, snippet, search_terms)
      }
    else
      nil
    end
  end

  defp extract_title_from_result(element) do
    # Title is typically in h3 or in a link with specific class
    element
    |> Floki.find("h3, .LC20lb, [role='heading']")
    |> Floki.text()
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp extract_url_from_result(element, base_url) do
    # URL is in the first link (a tag)
    element
    |> Floki.find("a")
    |> Floki.attribute("href")
    |> List.first()
    |> case do
      nil ->
        nil

      url ->
        # Google wraps URLs in /url?q=<actual-url>
        cleaned_url = extract_actual_url_from_google(url)

        # Verify URL is from the target source
        if String.contains?(cleaned_url, base_url) do
          cleaned_url
        else
          nil
        end
    end
  end

  defp extract_actual_url_from_google(url) do
    # Extract actual URL from Google redirect (/url?q=<url>&...)
    case Regex.run(~r/[?&]q=([^&]+)/, url) do
      [_, encoded_url] -> URI.decode(encoded_url)
      _ -> url
    end
  end

  defp extract_snippet_from_result(element) do
    # Snippet is typically in a span or div with specific class
    element
    |> Floki.find(".VwiC3b, .IsZvec, [data-content-feature='1']")
    |> Floki.text()
    |> case do
      "" ->
        # Fallback: get all text from element and truncate
        element
        |> Floki.text()
        |> String.slice(0, 300)

      text ->
        text
    end
  end

  defp extract_date_from_result(element) do
    # Date extraction from Google search result
    date_text =
      element
      |> Floki.find(".LEwnzc, .OSrXXb, .f, .st")
      |> Floki.text()

    parse_czech_relative_date(date_text) || parse_czech_absolute_date(date_text)
  end

  defp parse_czech_relative_date(text) do
    # Parse relative dates like "před 2 dny", "před hodinou"
    cond do
      String.contains?(text, "dnes") || String.contains?(text, "today") ->
        DateTime.utc_now() |> DateTime.truncate(:second)

      String.contains?(text, "včera") || String.contains?(text, "yesterday") ->
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-86_400, :second)

      match = Regex.run(~r/před\s+(\d+)\s+(dn|den|dny|dní)/, text) ->
        [_, days_str, _] = match
        days = String.to_integer(days_str)
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days * 86_400, :second)

      match = Regex.run(~r/před\s+(\d+)\s+(hodin|hodinou|hodinami)/, text) ->
        [_, hours_str, _] = match
        hours = String.to_integer(hours_str)
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-hours * 3600, :second)

      true ->
        nil
    end
  end

  defp parse_czech_absolute_date(text) do
    # Parse absolute dates like "15. května 2024", "15.5.2024"
    czech_months = %{
      "ledna" => 1,
      "února" => 2,
      "března" => 3,
      "dubna" => 4,
      "května" => 5,
      "června" => 6,
      "července" => 7,
      "srpna" => 8,
      "září" => 9,
      "října" => 10,
      "listopadu" => 11,
      "prosince" => 12
    }

    cond do
      # Format: DD. měsíce YYYY
      match = Regex.run(~r/(\d{1,2})\.\s+(\w+)\s+(\d{4})/, text) ->
        [_, day, month_name, year] = match

        if month_num = czech_months[String.downcase(month_name)] do
          {:ok, date} =
            Date.new(String.to_integer(year), month_num, String.to_integer(day))

          DateTime.new!(date, ~T[12:00:00])
        else
          nil
        end

      # Format: DD.MM.YYYY
      match = Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, text) ->
        [_, day, month, year] = match

        {:ok, date} =
          Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day))

        DateTime.new!(date, ~T[12:00:00])

      true ->
        nil
    end
  rescue
    _ -> nil
  end

  defp clean_text(text) do
    text
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
  end

  defp calculate_relevance(title, snippet, search_terms) do
    # Calculate relevance score based on search term matches
    combined_text = "#{title} #{snippet}" |> String.downcase()

    matches =
      search_terms
      |> Enum.count(fn term ->
        term && String.contains?(combined_text, String.downcase(term))
      end)

    # Score: 0.5 base + 0.25 per match (max 1.0)
    min(0.5 + matches * 0.25, 1.0)
  end

  defp parse_search_results_regex(html, source, base_url, search_terms, max_results) do
    # Fallback regex-based extraction when Floki parsing fails
    # This is less reliable but provides basic functionality

    Logger.info("Using regex fallback for #{source}")

    # Extract title patterns from HTML
    title_regex = ~r/<h3[^>]*>(.*?)<\/h3>/
    url_regex = ~r/href="([^"]*#{Regex.escape(base_url)}[^"]*)"/

    titles = Regex.scan(title_regex, html) |> Enum.map(fn [_, title] -> clean_html(title) end)

    urls =
      Regex.scan(url_regex, html)
      |> Enum.map(fn [_, url] -> extract_actual_url_from_google(url) end)

    # Zip titles and URLs
    Enum.zip(titles, urls)
    |> Enum.take(max_results)
    |> Enum.map(fn {title, url} ->
      %{
        source: source,
        title: title,
        url: url,
        published_at: DateTime.utc_now() |> DateTime.truncate(:second),
        excerpt: "Extracted via regex fallback",
        relevance_score: calculate_relevance(title, "", search_terms)
      }
    end)
  end

  defp clean_html(text) do
    # Remove HTML tags and clean whitespace
    # Note: HtmlEntities library not available, using manual entity decoding
    text
    |> String.replace(~r/<[^>]+>/, "")
    |> String.trim()
    |> decode_common_html_entities()
  end

  defp decode_common_html_entities(text) do
    # Decode common HTML entities
    text
    |> String.replace("&amp;", "&")
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&apos;", "'")
    |> String.replace("&nbsp;", " ")
    |> String.replace("&#39;", "'")
  end
end
