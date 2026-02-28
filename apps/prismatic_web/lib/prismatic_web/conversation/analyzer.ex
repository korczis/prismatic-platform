defmodule PrismaticWeb.Conversation.Analyzer do
  @moduledoc """
  High-level conversation analysis orchestrator.

  Combines sentiment analysis, fallacy detection, and entity extraction
  to provide comprehensive conversation insights.
  """

  alias PrismaticWeb.Conversation.FallacyDetector
  alias PrismaticWeb.Conversation.SentimentAnalyzer

  @doc """
  Analyze a conversation text comprehensively.

  Returns a map with:
    * `sentiment` - Sentiment analysis results
    * `fallacies` - Detected argumentation fallacies
    * `entities` - Extracted entities (people, places, etc.)
    * `topics` - Identified topics
    * `summary` - High-level summary
  """
  @spec analyze(term(), term()) :: term()
  def analyze(text, conversation_id \\ nil) do
    %{
      sentiment: SentimentAnalyzer.analyze(text),
      fallacies: FallacyDetector.detect(text),
      entities: extract_entities(text),
      topics: extract_topics(text),
      summary: generate_summary(text),
      conversation_id: conversation_id,
      analyzed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  @doc """
  Analyze a series of conversation segments over time.
  """
  @spec analyze_conversation(term()) :: term()
  def analyze_conversation(segments) when is_list(segments) do
    texts = Enum.map(segments, & &1.text)

    %{
      segments: Enum.map(segments, &analyze(&1.text, &1.id)),
      sentiment_trend: SentimentAnalyzer.analyze_trend(texts),
      fallacy_trend: FallacyDetector.analyze_trend(texts),
      overall_summary: generate_conversation_summary(segments)
    }
  end

  @doc """
  Generate conversation insights and recommendations.
  """
  @spec generate_insights(term()) :: term()
  def generate_insights(analysis) do
    %{
      communication_quality: assess_communication_quality(analysis),
      recommendations: generate_recommendations(analysis),
      key_issues: identify_key_issues(analysis),
      highlights: identify_highlights(analysis)
    }
  end

  # Private Functions

  defp extract_entities(text) do
    # Phase 1: Simple pattern matching
    # Phase 2: NER (Named Entity Recognition) using ML models

    %{
      people: extract_people(text),
      organizations: extract_organizations(text),
      locations: extract_locations(text),
      dates: extract_dates(text)
    }
  end

  defp extract_people(text) do
    # Simple capitalized word patterns (Phase 1)
    text
    |> String.split()
    |> Enum.filter(&capitalized?/1)
    |> Enum.take(10)
  end

  defp extract_organizations(text) do
    # Extract organizations using pattern matching for common suffixes and patterns
    org_patterns = [
      # Corporate suffixes
      ~r/([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+)*\s+(?:Inc\.?|LLC|Ltd\.?|Corp\.?|Corporation|Company|Co\.?|Group|Holdings|Partners|LLP|PLC|GmbH|AG|S\.A\.?|a\.s\.?|s\.r\.o\.?))/,
      # Common organizational prefixes
      ~r/(?:The\s+)?([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+)*\s+(?:Bank|University|Institute|Foundation|Association|Committee|Department|Ministry|Agency|Board|Council|Commission))/,
      # Abbreviations (all caps, 2-6 letters)
      ~r/\b([A-Z]{2,6})\b/
    ]

    organizations =
      org_patterns
      |> Enum.flat_map(fn pattern ->
        pattern
        |> Regex.scan(text)
        |> Enum.map(fn matches ->
          case matches do
            [_full, capture] -> String.trim(capture)
            [single] -> String.trim(single)
            _ -> ""
          end
        end)
        |> Enum.reject(&(&1 == ""))
      end)
      |> Enum.uniq()
      |> Enum.reject(&String.match?(&1, ~r/^(THE|AND|FOR|FROM|WITH|THAT|THIS|HAVE|BEEN|WERE|WILL)$/i))
      |> Enum.take(15)

    Enum.map(organizations, fn org ->
      %{
        name: org,
        type: classify_organization_type(org),
        confidence: calculate_org_confidence(org)
      }
    end)
  end

  defp classify_organization_type(org) do
    cond do
      String.match?(org, ~r/(Inc|LLC|Ltd|Corp|GmbH|AG|a\.s|s\.r\.o)/i) -> :corporation
      String.match?(org, ~r/(Bank)/i) -> :financial
      String.match?(org, ~r/(University|Institute|Academy)/i) -> :educational
      String.match?(org, ~r/(Foundation|Association|Charity)/i) -> :nonprofit
      String.match?(org, ~r/(Ministry|Department|Agency|Government)/i) -> :government
      String.match?(org, ~r/^[A-Z]{2,6}$/) -> :abbreviation
      true -> :organization
    end
  end

  defp calculate_org_confidence(org) do
    cond do
      String.match?(org, ~r/(Inc|LLC|Ltd|Corp|GmbH|AG|a\.s|s\.r\.o)/i) -> 0.95
      String.match?(org, ~r/(Bank|University|Ministry)/i) -> 0.9
      String.match?(org, ~r/^[A-Z]{2,6}$/) -> 0.6
      String.contains?(org, " ") -> 0.75
      true -> 0.5
    end
  end

  defp extract_locations(text) do
    # Extract locations using pattern matching
    location_patterns = [
      # City, Country/State patterns
      ~r/(?:in|at|from|to|near)\s+([A-Z][a-z]+(?:\s+[A-Z][a-z]+)?),\s*([A-Z][A-Za-z]+)/,
      # Street addresses
      ~r/(\d+\s+[A-Z][a-z]+(?:\s+[A-Z][a-z]+)?\s+(?:Street|St|Avenue|Ave|Road|Rd|Boulevard|Blvd|Lane|Ln|Drive|Dr|Court|Ct|Place|Pl)\.?)/,
      # Zip/Postal codes
      ~r/(\d{5}(?:-\d{4})?|\d{3}\s*\d{2})/,
      # Country names
      ~r/\b(United States|USA|UK|United Kingdom|Germany|France|Czech Republic|Switzerland|Austria|Poland|Slovakia|Netherlands|Belgium|Spain|Italy|Canada|Australia|Japan|China|India|Brazil|Russia|Mexico|Singapore|Hong Kong|Dubai)\b/
    ]

    # Common city names
    city_names =
      ~w(Prague Berlin Paris London Vienna Munich Zurich Geneva Amsterdam Brussels Madrid Rome Milan Barcelona Stockholm Helsinki Oslo Copenhagen Warsaw Budapest Bratislava Krakow Dublin Lisbon Athens Istanbul Moscow Beijing Shanghai Tokyo Singapore Seoul Sydney Melbourne New York Los Angeles Chicago Houston Phoenix San Francisco Boston Seattle Denver Miami Atlanta Portland)

    locations =
      location_patterns
      |> Enum.flat_map(fn pattern ->
        pattern
        |> Regex.scan(text)
        |> Enum.flat_map(fn matches ->
          case matches do
            [_full | captures] when captures != [] -> Enum.reject(captures, &is_nil/1)
            [single] -> [single]
            _ -> []
          end
        end)
      end)
      |> Kernel.++(Enum.filter(city_names, &String.contains?(text, &1)))
      |> Enum.uniq()
      |> Enum.map(&String.trim/1)
      |> Enum.take(10)

    Enum.map(locations, fn loc ->
      %{
        name: loc,
        type: classify_location_type(loc),
        confidence: calculate_location_confidence(loc, text)
      }
    end)
  end

  defp classify_location_type(location) do
    cond do
      String.match?(location, ~r/\d+.*(?:Street|St|Avenue|Ave|Road|Rd)/i) -> :address
      String.match?(location, ~r/^\d{5}(-\d{4})?$/) -> :zip_code
      String.match?(location, ~r/^\d{3}\s*\d{2}$/) -> :postal_code
      String.match?(location, ~r/(United States|USA|UK|Germany|France|Czech Republic)/i) -> :country
      true -> :city
    end
  end

  defp calculate_location_confidence(location, text) do
    context_words = ["in", "at", "from", "to", "near", "located", "based"]

    has_context =
      Enum.any?(context_words, &String.contains?(String.downcase(text), "#{&1} #{String.downcase(location)}"))

    base_confidence =
      cond do
        String.match?(location, ~r/\d+.*Street|Avenue|Road/i) -> 0.9
        String.match?(location, ~r/^\d{5}/) -> 0.85
        String.match?(location, ~r/United States|Germany|France/i) -> 0.95
        true -> 0.7
      end

    if has_context, do: min(base_confidence + 0.1, 1.0), else: base_confidence
  end

  defp extract_dates(text) do
    # Extract dates using various format patterns
    date_patterns = [
      # ISO format: 2024-01-15
      {~r/(\d{4})-(\d{2})-(\d{2})/, :iso},
      # European format: 15.01.2024 or 15/01/2024
      {~r/(\d{1,2})[\.\/](\d{1,2})[\.\/](\d{4})/, :european},
      # US format: 01/15/2024 or January 15, 2024
      {~r/(January|February|March|April|May|June|July|August|September|October|November|December)\s+(\d{1,2}),?\s+(\d{4})/,
       :us_long},
      # Short month: Jan 15, 2024
      {~r/(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\.?\s+(\d{1,2}),?\s+(\d{4})/, :us_short},
      # Relative dates
      {~r/(yesterday|today|tomorrow|last\s+(?:week|month|year)|next\s+(?:week|month|year))/, :relative},
      # Quarter references
      {~r/(Q[1-4])\s+(\d{4})/, :quarter},
      # Year only
      {~r/\b((?:19|20)\d{2})\b/, :year_only}
    ]

    dates =
      date_patterns
      |> Enum.flat_map(fn {pattern, format_type} ->
        pattern
        |> Regex.scan(text, capture: :all)
        |> Enum.map(fn [full | captures] ->
          %{
            original: full,
            captures: captures,
            format: format_type,
            normalized: normalize_date(full, format_type, captures)
          }
        end)
      end)
      |> Enum.uniq_by(& &1.original)
      |> Enum.take(10)

    Enum.map(dates, fn date_info ->
      %{
        text: date_info.original,
        format: date_info.format,
        normalized: date_info.normalized,
        confidence: calculate_date_confidence(date_info)
      }
    end)
  end

  defp normalize_date(original, :iso, [year, month, day]) do
    case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
      {:ok, date} -> Date.to_iso8601(date)
      _ -> original
    end
  end

  defp normalize_date(original, :european, [day, month, year]) do
    case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
      {:ok, date} -> Date.to_iso8601(date)
      _ -> original
    end
  end

  defp normalize_date(original, :us_long, [month_name, day, year]) do
    month = month_name_to_number(month_name)

    case Date.new(String.to_integer(year), month, String.to_integer(day)) do
      {:ok, date} -> Date.to_iso8601(date)
      _ -> original
    end
  end

  defp normalize_date(original, :us_short, [month_name, day, year]) do
    month = month_name_to_number(month_name)

    case Date.new(String.to_integer(year), month, String.to_integer(day)) do
      {:ok, date} -> Date.to_iso8601(date)
      _ -> original
    end
  end

  defp normalize_date(original, :relative, _captures), do: original
  defp normalize_date(original, :quarter, _captures), do: original
  defp normalize_date(_original, :year_only, [year]), do: "#{year}-01-01"
  defp normalize_date(original, _, _), do: original

  defp month_name_to_number(name) do
    Map.get(
      %{
        "January" => 1,
        "Jan" => 1,
        "February" => 2,
        "Feb" => 2,
        "March" => 3,
        "Mar" => 3,
        "April" => 4,
        "Apr" => 4,
        "May" => 5,
        "June" => 6,
        "Jun" => 6,
        "July" => 7,
        "Jul" => 7,
        "August" => 8,
        "Aug" => 8,
        "September" => 9,
        "Sep" => 9,
        "October" => 10,
        "Oct" => 10,
        "November" => 11,
        "Nov" => 11,
        "December" => 12,
        "Dec" => 12
      },
      name,
      1
    )
  end

  defp calculate_date_confidence(date_info) do
    case date_info.format do
      :iso -> 0.95
      :european -> 0.85
      :us_long -> 0.9
      :us_short -> 0.85
      :relative -> 0.7
      :quarter -> 0.8
      :year_only -> 0.6
      _ -> 0.5
    end
  end

  defp capitalized?(word) do
    String.match?(word, ~r/^[A-Z][a-z]+$/)
  end

  defp extract_topics(text) do
    # Phase 1: Keyword extraction
    # Phase 2: Topic modeling (LDA, etc.)

    words = String.split(text, ~r/\W+/, trim: true)

    words
    |> Enum.map(&String.downcase/1)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_word, count} -> count end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {word, count} -> %{word: word, frequency: count} end)
  end

  defp generate_summary(text) when byte_size(text) < 100 do
    text
  end

  defp generate_summary(text) do
    # Phase 1: Simple truncation
    # Phase 2: Extractive/abstractive summarization

    text
    |> String.slice(0, 100)
    |> Kernel.<>("...")
  end

  defp generate_conversation_summary(segments) do
    total_words =
      segments
      |> Enum.map_join(" ", & &1.text)
      |> String.split()
      |> length()

    %{
      segment_count: length(segments),
      total_words: total_words,
      duration: calculate_duration(segments),
      start_time: segments |> List.first() |> Map.get(:timestamp),
      end_time: segments |> List.last() |> Map.get(:timestamp)
    }
  end

  defp calculate_duration(segments) do
    first = List.first(segments)
    last = List.last(segments)

    if first && last && first.timestamp && last.timestamp do
      DateTime.diff(last.timestamp, first.timestamp, :second)
    else
      0
    end
  end

  defp assess_communication_quality(analysis) do
    sentiment_score = get_in(analysis, [:sentiment, :score]) || 0.0
    fallacy_count = length(Map.get(analysis, :fallacies) || [])

    base_score = 0.5
    sentiment_impact = sentiment_score * 0.3
    fallacy_penalty = min(fallacy_count * 0.1, 0.4)

    score = base_score + sentiment_impact - fallacy_penalty
    score = max(min(score, 1.0), 0.0)

    %{
      score: score,
      rating: rating_from_score(score),
      factors: %{
        sentiment_contribution: sentiment_impact,
        fallacy_penalty: fallacy_penalty
      }
    }
  end

  defp rating_from_score(score) when score >= 0.8, do: :excellent
  defp rating_from_score(score) when score >= 0.6, do: :good
  defp rating_from_score(score) when score >= 0.4, do: :fair
  defp rating_from_score(_), do: :poor

  defp generate_recommendations(analysis) do
    recommendations = []

    # Sentiment-based recommendations
    recommendations =
      case get_in(analysis, [:sentiment, :polarity]) do
        :negative ->
          recommendations ++
            ["Consider addressing negative sentiment", "Focus on positive framing"]

        _ ->
          recommendations
      end

    # Fallacy-based recommendations
    recommendations =
      case Map.get(analysis, :fallacies) || [] do
        [_ | _] = fallacies ->
          fallacy_types =
            fallacies
            |> Enum.map(& &1.type)
            |> Enum.uniq()
            |> Enum.take(3)

          recommendations ++
            ["Address detected fallacies: #{Enum.join(fallacy_types, ", ")}"]

        [] ->
          recommendations
      end

    recommendations
  end

  defp identify_key_issues(analysis) do
    issues = []

    # High severity fallacies
    high_severity_fallacies = Enum.filter(Map.get(analysis, :fallacies, []), &(&1.severity > 0.7))

    issues =
      if high_severity_fallacies == [] do
        issues
      else
        issues ++ [%{type: :fallacy, severity: :high, count: length(high_severity_fallacies)}]
      end

    # Negative sentiment
    issues =
      case get_in(analysis, [:sentiment, :polarity]) do
        :negative ->
          issues ++
            [
              %{
                type: :sentiment,
                polarity: :negative,
                score: get_in(analysis, [:sentiment, :score])
              }
            ]

        _ ->
          issues
      end

    issues
  end

  defp identify_highlights(analysis) do
    highlights = []

    # Positive sentiment
    highlights =
      case get_in(analysis, [:sentiment, :polarity]) do
        :positive ->
          highlights ++
            [
              %{
                type: :sentiment,
                message: "Positive conversation tone detected",
                score: get_in(analysis, [:sentiment, :score])
              }
            ]

        _ ->
          highlights
      end

    # Clean reasoning (no fallacies)
    highlights =
      if Enum.empty?(Map.get(analysis, :fallacies) || []) do
        highlights ++ [%{type: :reasoning, message: "Logical and well-reasoned discussion"}]
      else
        highlights
      end

    highlights
  end
end
