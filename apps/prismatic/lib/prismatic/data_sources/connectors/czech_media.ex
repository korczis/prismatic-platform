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

  ## Coverage is reported, not assumed

  A source that could not be read is not a source with no mentions. `fetch/2` lists
  the sources it actually read in `:sources_searched` and the ones it could not read,
  with the reason, in `:sources_failed`; `:complete` is `true` only when every
  requested source was read cleanly. When no source could be read, `fetch/2` returns
  `{:error, {:all_sources_failed, failures}}` instead of zero mentions. A source
  fails when the request fails, when the status is not 200, when it does not answer
  within the per-source timeout, or when the page is not a recognisable results
  page (a consent or "unusual traffic" interstitial parses as HTML but holds no
  results and no results container).

  A page the HTML parser rejected is read with a regex fallback that cannot tell a
  results page from an interstitial. If the fallback finds articles, the source is
  in `:sources_searched` and also in `:sources_degraded`, and `:complete` is
  `false`; if it finds none, the source failed (`:parse_failed`): an unparsed page
  with nothing extracted is not a clean zero.

  Every entry of `:sources_failed` and `:sources_degraded` is a
  `t:source_status/0`: `:source`, an atom `:reason`, and `:status` or `:detail`
  where the reason has one. Entries hold only strings, atoms and integers, so the
  result survives JSON encoding (`Prismatic.Investigations.DataCollector`
  persists it into a `jsonb` column).

  ## Metrics

  `:metrics` is `calculate_metrics/1`. `:avg_sentiment` and the ratios are `nil`
  when no article was scored: a caller must read `nil` as "not measured", never as
  neutral `0.0`.

  ## HTTP options

  Every request goes through `Req`. Options under the `:czech_media_req_options`
  application environment key are merged over the connector's own, which is how
  tests route requests to a `Req.Test` stub (`plug: {Req.Test, CzechMedia}`).
  `:czech_media_source_timeout_ms` bounds each source's search task (default
  35 000 ms); a source that overruns is killed and fails with `:timeout`.

  ## Isolation

  Each source is searched in its own task under a `Task.Supervisor`
  (`:czech_media_task_supervisor`, default `Prismatic.TaskSupervisor`), not linked
  to the caller: a source whose request or parsing raises fails alone with
  `:task_exit`, and the other sources are still reported. When that supervisor is
  not running, `fetch/2` returns `{:error, {:task_supervisor_unavailable, name}}`
  instead of searching unsupervised.

  ## Errors reach callers as failures, not as empty results

  Every `{:error, reason}` above (`:no_sources`, `{:all_sources_failed, _}`,
  `{:task_supervisor_unavailable, _}`) is passed through by
  `Prismatic.DataSources.Registry.execute/3`; `Prismatic.Investigations.DataCollector`
  marks the fetch failed with the inspected reason, and `Prismatic.Reports.Builder`
  renders that as "could not be checked". An article's `:published_at` is `nil`
  when its date could not be read; the investigation timeline drops undated entries.
  """

  @behaviour Prismatic.DataSources.Connector

  alias PrismaticCore.Lang.Sentiment.Czech, as: CzechSentiment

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

  @typedoc """
  Why a source could not be read, or was read only partially.

  `:reason` is one of `:http_error` (with `:status`), `:request_failed` (with
  `:detail`, the transport error's message), `:timeout`, `:task_exit` (with
  `:detail`), `:unknown_source`, `:unrecognized_results_page`, `:parse_failed`
  (with `:detail`, the parser's error) and `:other` (with `:detail`, the inspected
  reason) for a reason this list does not name.
  """
  @type source_status :: %{
          required(:source) => String.t(),
          required(:reason) => atom(),
          optional(:status) => non_neg_integer(),
          optional(:detail) => String.t()
        }

  @impl true
  @spec fetch(map(), map()) ::
          {:ok, map()}
          | {:error,
             :no_sources
             | {:all_sources_failed, [source_status()]}
             | {:task_supervisor_unavailable, GenServer.name()}}
  def fetch(target, config) do
    lookback_days = config["lookback_days"] || 365
    sources = config["sources"] || Map.keys(@sources)
    max_results = config["max_results"] || 100

    search_terms = build_search_terms(target)

    Logger.info("Searching Czech media for: #{inspect(search_terms)}")

    with :ok <- require_sources(sources),
         {:ok, outcomes} <- search_sources(sources, search_terms, lookback_days, max_results) do
      report(target, config, outcomes)
    end
  end

  defp require_sources([]), do: {:error, :no_sources}
  defp require_sources(_sources), do: :ok

  defp report(target, config, outcomes) do
    read = for {tag, source, articles, _note} <- outcomes, tag != :error, do: {source, articles}
    failures = for {:error, source, _, reason} <- outcomes, do: source_status(source, reason)
    degraded = for {:degraded, source, _, reason} <- outcomes, do: source_status(source, reason)

    if read == [] do
      {:error, {:all_sources_failed, failures}}
    else
      results = Enum.flat_map(read, fn {_source, articles} -> articles end)

      results =
        if config["sentiment_analysis"] do
          Enum.map(results, &add_sentiment_analysis/1)
        else
          results
        end

      {:ok,
       %{
         source: "czech_media",
         target: target,
         results: results,
         metrics: calculate_metrics(results),
         sources_searched: Enum.map(read, fn {source, _articles} -> source end),
         sources_failed: failures,
         sources_degraded: degraded,
         complete: failures == [] and degraded == [],
         total_mentions: length(results),
         fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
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

  # One outcome per source, each {tag, source, articles, note}:
  #   {:ok, source, articles, nil}           read and parsed
  #   {:degraded, source, articles, reason}  read, but only the regex fallback parsed it
  #   {:error, source, [], reason}           not read
  #
  # One task per source, supervised and not linked to the caller. A task that
  # overruns is killed, and one that raises exits; either becomes that source's
  # failure, not the whole fetch's. Linked tasks (Task.async_stream/3) took the
  # caller down with any source whose parsing raised.
  defp search_sources(sources, search_terms, lookback_days, max_results) do
    supervisor = task_supervisor()

    if GenServer.whereis(supervisor) do
      outcomes =
        supervisor
        |> Task.Supervisor.async_stream_nolink(
          sources,
          &search_source(&1, search_terms, lookback_days, max_results),
          timeout: source_timeout(),
          on_timeout: :kill_task,
          max_concurrency: max(length(sources), 1)
        )
        |> Enum.zip(sources)
        |> Enum.map(fn
          {{:ok, outcome}, _source} -> outcome
          {{:exit, reason}, source} -> task_exit(source, reason)
        end)

      {:ok, outcomes}
    else
      Logger.error("Czech media search not run: #{inspect(supervisor)} is not running")
      {:error, {:task_supervisor_unavailable, supervisor}}
    end
  end

  defp task_exit(source, {exception, stacktrace} = reason)
       when is_exception(exception) and is_list(stacktrace) do
    Logger.error(
      "Searching #{source} raised: " <> Exception.format(:error, exception, stacktrace)
    )

    {:error, source, [], {:task_exit, reason}}
  end

  defp task_exit(source, reason), do: {:error, source, [], {:task_exit, reason}}

  defp task_supervisor do
    Application.get_env(:prismatic, :czech_media_task_supervisor, Prismatic.TaskSupervisor)
  end

  defp source_timeout do
    Application.get_env(:prismatic, :czech_media_source_timeout_ms, @timeout + 5_000)
  end

  # The public, JSON-encodable form of a source's failure or degradation.
  defp source_status(source, {:http_error, status}),
    do: %{source: source, reason: :http_error, status: status}

  defp source_status(source, {:request_failed, error}) when is_exception(error),
    do: %{source: source, reason: :request_failed, detail: Exception.message(error)}

  defp source_status(source, {:request_failed, error}),
    do: %{source: source, reason: :request_failed, detail: inspect(error)}

  defp source_status(source, {:task_exit, :timeout}), do: %{source: source, reason: :timeout}

  # A task that raised: the banner names the exception and its message; the
  # stacktrace went to the log (task_exit/2) and is not part of the result.
  defp source_status(source, {:task_exit, {exception, stacktrace}})
       when is_exception(exception) and is_list(stacktrace),
       do: %{
         source: source,
         reason: :task_exit,
         detail: Exception.format_banner(:error, exception)
       }

  defp source_status(source, {:task_exit, reason}),
    do: %{source: source, reason: :task_exit, detail: inspect(reason)}

  defp source_status(source, {:parse_failed, detail}) when is_binary(detail),
    do: %{source: source, reason: :parse_failed, detail: detail}

  defp source_status(source, {:parse_failed, detail}),
    do: %{source: source, reason: :parse_failed, detail: inspect(detail)}

  defp source_status(source, reason) when is_atom(reason), do: %{source: source, reason: reason}

  # A reason shape added later without a clause above still names the source as
  # failed; raising here would lose every source's result.
  defp source_status(source, reason),
    do: %{source: source, reason: :other, detail: inspect(reason)}

  defp search_source(source, search_terms, lookback_days, max_results) do
    case @sources[source] do
      nil ->
        Logger.warning("Unknown media source: #{source}")
        {:error, source, [], :unknown_source}

      base_url ->
        # Google site: query with a date floor; a news API would be more reliable.
        search_query =
          search_terms
          |> Enum.join(" OR ")
          |> URI.encode()

        start_date = Date.add(Date.utc_today(), -lookback_days)

        google_search_url =
          "https://www.google.com/search?q=site:#{URI.parse(base_url).host}+#{search_query}&tbs=cdr:1,cd_min:#{start_date}"

        Logger.info("Searching #{source}: #{google_search_url}")

        with {:ok, html} <- fetch_source_content(google_search_url),
             {quality, articles, note} when quality in [:ok, :degraded] <-
               parse_search_results(html, source, base_url, search_terms, max_results) do
          {quality, source, articles, note}
        else
          {:error, reason} ->
            Logger.warning("Failed to read #{source}: #{inspect(reason)}")
            {:error, source, [], reason}
        end
    end
  end

  @doc """
  Adds a Czech sentiment reading to a parsed article.

  Scores the article's `title` and `excerpt` with
  `PrismaticCore.Lang.Sentiment.Czech.score/1` and merges the reading under
  `:sentiment`, plus the flat `:sentiment_score` and `:sentiment_label` fields that
  `calculate_metrics/1` aggregates. Emits
  `[:prismatic, :czech_media, :sentiment_analysis]` telemetry for every article.

  Public so the scoring path can be tested without crawling news sites; `fetch/2`
  calls it for every result when `"sentiment_analysis"` is enabled.
  """
  @spec add_sentiment_analysis(%{
          required(:title) => String.t(),
          required(:excerpt) => String.t(),
          optional(atom()) => term()
        }) :: map()
  def add_sentiment_analysis(%{title: title, excerpt: excerpt} = article)
      when is_binary(title) and is_binary(excerpt) do
    sentiment = calculate_czech_sentiment(title <> " " <> excerpt)

    Map.merge(article, %{
      sentiment: sentiment,
      sentiment_score: sentiment.score,
      sentiment_label: sentiment.label
    })
  end

  # Sentiment scoring, its lexicon and its support reporting live in
  # PrismaticCore.Lang.Sentiment.Czech: they are a language resource rather than a
  # property of this connector. The connector keeps the telemetry, which is about
  # this data source's output distribution.
  defp calculate_czech_sentiment(text) do
    reading = CzechSentiment.score(text)

    :telemetry.execute(
      [:prismatic, :czech_media, :sentiment_analysis],
      %{score: reading.score, confidence: reading.confidence},
      %{
        label: reading.label,
        support: reading.support,
        positive_count: reading.details.positive_keywords,
        negative_count: reading.details.negative_keywords
      }
    )

    reading
  end

  @doc """
  Aggregates the sentiment of articles into mention metrics.

  Only articles the lexicon actually reached are averaged: those that went through
  `add_sentiment_analysis/1` with a `:support` other than `:none`. An article with no
  sentiment term scores `0.0` "neutral", and that carries no information; averaging
  it in would dilute every real reading toward neutral. Such articles, and articles
  never scored (`"sentiment_analysis"` disabled), are counted in
  `:unscored_mentions`.

  When no article was scored, `:avg_sentiment` and the ratios are `nil`, not `0.0`:
  nothing was measured. `:date_range` spans the articles whose date could be read,
  and is `nil` when none could.

      iex> alias Prismatic.DataSources.Connectors.CzechMedia
      iex> CzechMedia.calculate_metrics([])
      %{total_mentions: 0, scored_mentions: 0, unscored_mentions: 0, avg_sentiment: nil,
        positive_ratio: nil, negative_ratio: nil, neutral_ratio: nil, date_range: nil}
  """
  @spec calculate_metrics([map()]) :: %{
          total_mentions: non_neg_integer(),
          scored_mentions: non_neg_integer(),
          unscored_mentions: non_neg_integer(),
          avg_sentiment: float() | nil,
          positive_ratio: float() | nil,
          negative_ratio: float() | nil,
          neutral_ratio: float() | nil,
          date_range: %{earliest: DateTime.t(), latest: DateTime.t()} | nil
        }
  def calculate_metrics(results) when is_list(results) do
    scored = Enum.filter(results, &scored?/1)
    total = length(results)
    count = length(scored)

    base = %{
      total_mentions: total,
      scored_mentions: count,
      unscored_mentions: total - count,
      date_range: get_date_range(results)
    }

    if count == 0 do
      Map.merge(base, %{
        avg_sentiment: nil,
        positive_ratio: nil,
        negative_ratio: nil,
        neutral_ratio: nil
      })
    else
      avg_sentiment = scored |> Enum.map(& &1.sentiment_score) |> Enum.sum() |> Kernel./(count)

      Map.merge(base, %{
        avg_sentiment: Float.round(avg_sentiment, 2),
        positive_ratio: label_ratio(scored, "positive", count),
        negative_ratio: label_ratio(scored, "negative", count),
        neutral_ratio: label_ratio(scored, "neutral", count)
      })
    end
  end

  defp scored?(%{sentiment: %{support: support}, sentiment_score: score})
       when is_number(score),
       do: support != :none

  defp scored?(_article), do: false

  defp label_ratio(scored, label, count) do
    Float.round(Enum.count(scored, &(&1.sentiment_label == label)) / count, 2)
  end

  defp get_date_range(results) do
    case for(%{published_at: %DateTime{} = date} <- results, do: date) do
      [] ->
        nil

      dates ->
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

    options =
      Keyword.merge(
        [headers: headers, pool_timeout: @timeout, receive_timeout: @timeout],
        Application.get_env(:prismatic, :czech_media_req_options, [])
      )

    case Req.get(url, options) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, exception} ->
        {:error, {:request_failed, exception}}
    end
  end

  # {:ok, articles, nil} for a results page, including one with no results;
  # {:error, :unrecognized_results_page} for a page with neither results nor the
  # results container, such as a consent or "unusual traffic" interstitial.
  #
  # A page the parser rejected goes to the regex fallback, which cannot check for the
  # results container: articles found that way are {:degraded, articles, reason}, and
  # finding none is {:error, {:parse_failed, reason}}, not a clean zero.
  defp parse_search_results(html, source, base_url, search_terms, max_results) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        case extract_search_result_items(document) do
          [] ->
            if results_page?(document),
              do: {:ok, [], nil},
              else: {:error, :unrecognized_results_page}

          items ->
            articles =
              items
              |> Enum.map(&parse_search_result(&1, source, base_url, search_terms))
              |> Enum.reject(&is_nil/1)
              |> Enum.take(max_results)

            {:ok, articles, nil}
        end

      {:error, reason} ->
        Logger.error("Floki parsing failed for #{source}: #{inspect(reason)}")

        case parse_search_results_regex(html, source, base_url, search_terms, max_results) do
          [] -> {:error, {:parse_failed, reason}}
          articles -> {:degraded, articles, {:parse_failed, reason}}
        end
    end
  end

  # The containers a Google results page has whether or not anything matched.
  defp results_page?(document) do
    Floki.find(document, "#search, #rso, #res, #topstuff") != []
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

    # nil when no date could be read: dating the article "now" would move it to the
    # end of the metrics' date range.
    published_at = extract_date_from_result(element)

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
    # Parse relative dates like "před 2 dny", "před hodinou". At most four digits: a
    # run like "před 99999999999 dny" would take DateTime.add/3 out of the calendar's
    # range and raise; it does not match, and the article is left undated.
    cond do
      String.contains?(text, "dnes") || String.contains?(text, "today") ->
        DateTime.utc_now() |> DateTime.truncate(:second)

      String.contains?(text, "včera") || String.contains?(text, "yesterday") ->
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-86_400, :second)

      match = Regex.run(~r/před\s+([0-9]{1,4})\s+(dn|den|dny|dní)/, text) ->
        [_, days_str, _] = match
        days = String.to_integer(days_str)
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days * 86_400, :second)

      match = Regex.run(~r/před\s+([0-9]{1,4})\s+(hodin|hodinou|hodinami)/, text) ->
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
      # `u`: without it \w is ASCII-only and never matches "května", "února", ...
      # It also makes \d match every Unicode decimal digit ("１５", "١٥"), which
      # String.to_integer/1 rejects with ArgumentError; digits are spelled [0-9].
      match = Regex.run(~r/([0-9]{1,2})\.\s+(\w+)\s+([0-9]{4})/u, text) ->
        [_, day, month_name, year] = match

        case czech_months[String.downcase(month_name)] do
          nil -> nil
          month_num -> noon_on(String.to_integer(year), month_num, String.to_integer(day))
        end

      # Format: DD.MM.YYYY
      match = Regex.run(~r/([0-9]{1,2})\.([0-9]{1,2})\.([0-9]{4})/, text) ->
        [_, day, month, year] = match
        noon_on(String.to_integer(year), String.to_integer(month), String.to_integer(day))

      true ->
        nil
    end
  end

  # nil for an impossible date such as 31. února; Date.new/3 reports it as an error.
  defp noon_on(year, month, day) do
    case Date.new(year, month, day) do
      {:ok, date} -> DateTime.new!(date, ~T[12:00:00])
      {:error, _reason} -> nil
    end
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
    title_regex = ~r{<h3[^>]*>(.*?)</h3>}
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
        published_at: nil,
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
