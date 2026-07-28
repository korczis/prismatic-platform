defmodule PrismaticTracking.Tracking.Detector do
  @moduledoc """
  Tracker detection module for identifying tracking scripts and mechanisms.

  This module provides functionality to scan URLs and web pages for various
  tracking mechanisms including third-party scripts, pixels, and fingerprinting attempts.

  ## Features

  - Third-party tracking script detection (domain matching against a known tracker database)
  - Tracking query-parameter detection (utm_*, gclid, fbclid, msclkid)
  - Canvas/WebGL/Audio fingerprinting pattern detection
  - Cross-site tracking analysis
  - Advertising tracker enumeration
  """

  require Logger

  @type session_id :: binary()
  @type detection_result :: {:ok, map()} | {:error, term()}

  @tracker_database %{
    advertising: [
      {"doubleclick.net", "DoubleClick Advertising", :high},
      {"googlesyndication.com", "Google AdSense", :medium},
      {"adsystem.amazon.com", "Amazon Advertising", :medium}
    ],
    analytics: [
      {"google-analytics.com", "Google Analytics", :medium},
      {"googletagmanager.com", "Google Tag Manager", :low},
      {"segment.com", "Segment Analytics", :medium},
      {"mixpanel.com", "Mixpanel Analytics", :medium}
    ],
    social_media: [
      {"facebook.net", "Facebook Connect", :medium},
      {"facebook.com/tr", "Facebook Pixel", :medium},
      {"twitter.com/i/adsct", "Twitter Ads Tracking", :low},
      {"linkedin.com/px", "LinkedIn Insight", :low}
    ],
    fingerprinting: [
      {"fingerprintjs.com", "FingerprintJS", :critical},
      {"maxmind.com", "MaxMind Device Fingerprinting", :high}
    ],
    session_replay: [
      {"hotjar.com", "Hotjar Session Replay", :high},
      {"fullstory.com", "FullStory Session Replay", :high},
      {"mouseflow.com", "Mouseflow Session Replay", :medium}
    ]
  }

  @tracking_params [
    {"utm_source", "UTM Campaign Tracking", :marketing, :low},
    {"utm_medium", "UTM Campaign Tracking", :marketing, :low},
    {"utm_campaign", "UTM Campaign Tracking", :marketing, :low},
    {"utm_term", "UTM Campaign Tracking", :marketing, :low},
    {"utm_content", "UTM Campaign Tracking", :marketing, :low},
    {"gclid", "Google Click Identifier (gclid)", :advertising, :medium},
    {"fbclid", "Facebook Click Identifier (fbclid)", :social_media, :medium},
    {"msclkid", "Microsoft Click Identifier (msclkid)", :advertising, :medium}
  ]

  @fingerprinting_patterns [
    {"canvas.toDataURL", "Canvas Fingerprinting"},
    {"getImageData", "Canvas Fingerprinting"},
    {"getContext('webgl')", "WebGL Fingerprinting"},
    {"WEBGL_debug_renderer_info", "WebGL Fingerprinting"},
    {"AudioContext", "Audio Fingerprinting"},
    {"createOscillator", "Audio Fingerprinting"},
    {"createAnalyser", "Audio Fingerprinting"}
  ]

  @doc "Returns the known tracker database, grouped by category."
  def get_tracker_database, do: @tracker_database

  @doc "Returns the list of known fingerprinting code patterns scanned for in page content."
  def get_fingerprinting_patterns, do: Enum.map(@fingerprinting_patterns, fn {pattern, _category} -> pattern end)

  @doc """
  Scan a URL for tracking mechanisms.

  Analyzes the given URL's host and query parameters for known trackers.

  ## Examples

      iex> {:ok, detection} = PrismaticTracking.Tracking.Detector.scan_for_trackers("session-123", "https://example.com")
      iex> Map.has_key?(detection, :detected_trackers)
      true

  """
  @spec scan_for_trackers(session_id(), String.t()) :: detection_result()
  def scan_for_trackers(session_id, url) do
    scan_for_trackers(session_id, url, %{script_urls: [], resource_urls: [], page_content: ""})
  end

  @doc """
  Scan a URL for tracking mechanisms, additionally analyzing script/resource
  URLs and page content observed on the page (e.g. from a browser extension).
  """
  @spec scan_for_trackers(session_id(), String.t(), map()) :: detection_result()
  def scan_for_trackers(session_id, url, context) do
    Logger.debug("[Tracking.Detector] Scanning #{url} for trackers (session: #{session_id})")

    cond do
      is_nil(url) or url == "" ->
        {:error, :invalid_url}

      not valid_url?(url) ->
        {:error, :malformed_url}

      true ->
        {:ok, scan_for_trackers_impl(session_id, url, context)}
    end
  end

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(url) do
    uri = URI.parse(url)
    uri.scheme in ["http", "https"] and not is_nil(uri.host)
  end

  defp scan_for_trackers_impl(session_id, url, context) do
    started_at = System.monotonic_time(:millisecond)
    uri = URI.parse(url)

    urls_to_scan = [url | Map.get(context, :script_urls, [])] ++ Map.get(context, :resource_urls, [])
    domain_matches = urls_to_scan |> Enum.flat_map(&find_domain_matches/1) |> Enum.uniq()

    param_matches = url |> query_params() |> find_param_matches() |> Enum.uniq()

    fingerprint_matches =
      context
      |> Map.get(:page_content, "")
      |> find_fingerprinting_matches()
      |> Enum.map(fn %{category: category} = match ->
        %{match | category: :fingerprinting, name: category}
      end)

    all_matches = domain_matches ++ param_matches ++ fingerprint_matches

    detected_trackers =
      Enum.map(all_matches, fn match ->
        %{name: match.name, domain: Map.get(match, :domain, uri.host), category: match.category, severity: match.severity}
      end)

    score = privacy_impact_score(all_matches)

    %{
      session_id: session_id,
      url: url,
      scanned_at: DateTime.utc_now() |> DateTime.truncate(:second),
      detected_trackers: detected_trackers,
      blocked_trackers: [],
      tracker_categories: build_categories(all_matches),
      privacy_impact: impact_level(score),
      privacy_impact_score: score,
      recommendations: recommendations(all_matches),
      metadata: %{
        scan_duration_ms: System.monotonic_time(:millisecond) - started_at,
        urls_analyzed: length(urls_to_scan),
        scripts_analyzed: length(Map.get(context, :script_urls, []))
      }
    }
  end

  defp query_params(url) do
    case URI.parse(url).query do
      nil -> %{}
      query -> URI.decode_query(query)
    end
  end

  defp find_domain_matches(url_or_domain) do
    for {category, entries} <- @tracker_database,
        {domain, name, severity} <- entries,
        String.contains?(url_or_domain, domain) do
      %{name: name, domain: domain, category: category, severity: severity}
    end
  end

  defp find_param_matches(params) when is_map(params) do
    for {param, _value} <- params,
        {known_param, name, category, severity} <- @tracking_params,
        param == known_param do
      %{name: name, domain: nil, category: category, severity: severity}
    end
  end

  defp find_fingerprinting_matches(content) when is_binary(content) do
    @fingerprinting_patterns
    |> Enum.filter(fn {pattern, _category} -> String.contains?(content, pattern) end)
    |> Enum.map(fn {pattern, category} -> %{name: nil, domain: nil, pattern: pattern, category: category, severity: :high} end)
  end

  defp find_fingerprinting_matches(_content), do: []

  defp build_categories(matches) do
    base = @tracker_database |> Map.keys() |> Map.new(&{&1, []}) |> Map.put(:other, [])

    Enum.reduce(matches, base, fn %{category: category, name: name}, acc ->
      Map.update(acc, category, [name], &(&1 ++ [name]))
    end)
  end

  defp recommendations(matches) do
    base = [
      "Enable tracker blocking in browser settings",
      "Consider using a privacy-focused browser extension"
    ]

    if matches == [] do
      base
    else
      base ++ ["#{length(matches)} tracker(s) detected — review third-party scripts before trusting this page"]
    end
  end

  defp severity_weight(:low), do: 0.1
  defp severity_weight(:medium), do: 0.2
  defp severity_weight(:high), do: 0.35
  defp severity_weight(:critical), do: 0.5

  defp privacy_impact_score([]), do: 0.0

  defp privacy_impact_score(matches) do
    matches
    |> Enum.map(&severity_weight(&1.severity))
    |> Enum.sum()
    |> min(1.0)
  end

  defp impact_level(score) when score == 0.0, do: :none
  defp impact_level(score) when score <= 0.2, do: :low
  defp impact_level(score) when score <= 0.5, do: :medium
  defp impact_level(score) when score <= 0.8, do: :high
  defp impact_level(_score), do: :critical

  defp severity_rank(:low), do: 0
  defp severity_rank(:medium), do: 1
  defp severity_rank(:high), do: 2
  defp severity_rank(:critical), do: 3

  defp highest_severity([]), do: :low
  defp highest_severity(severities), do: Enum.max_by(severities, &severity_rank/1)

  @doc """
  Detect fingerprinting scripts based on the domain being contacted.

  Looks up the URL's host against the `:fingerprinting` category of the
  tracker database.
  """
  @spec detect_fingerprinting(session_id(), String.t()) :: detection_result()
  def detect_fingerprinting(session_id, url) do
    started_at = System.monotonic_time(:millisecond)
    Logger.debug("[Tracking.Detector] Detecting fingerprinting on #{url} (session: #{session_id})")

    matches =
      @tracker_database.fingerprinting
      |> Enum.filter(fn {domain, _name, _severity} -> String.contains?(url, domain) end)

    techniques =
      Enum.map(matches, fn {domain, name, _severity} -> %{category: name, pattern: domain} end)

    risk_level =
      matches
      |> Enum.map(fn {_domain, _name, severity} -> severity end)
      |> highest_severity()

    {:ok,
     %{
       session_id: session_id,
       url: url,
       fingerprinting_detected: matches != [],
       techniques: techniques,
       risk_level: risk_level,
       metadata: %{
         scan_duration_ms: System.monotonic_time(:millisecond) - started_at
       }
     }}
  end

  @doc """
  Detect fingerprinting techniques (canvas, WebGL, audio) present in raw page
  content (e.g. inline `<script>` bodies).
  """
  @spec detect_fingerprinting_in_content(session_id(), String.t(), String.t()) :: detection_result()
  def detect_fingerprinting_in_content(session_id, url, content) do
    Logger.debug("[Tracking.Detector] Scanning page content for fingerprinting (session: #{session_id})")

    matches = find_fingerprinting_matches(content)

    techniques =
      matches
      |> Enum.map(fn %{pattern: pattern, category: category} -> %{category: category, pattern: pattern} end)
      |> Enum.uniq()

    {:ok,
     %{
       session_id: session_id,
       url: url,
       fingerprinting_detected: techniques != [],
       techniques: techniques,
       risk_level: if(techniques == [], do: :low, else: :high)
     }}
  end

  @doc """
  Identify third-party tracking domains from a list of observed domains.
  """
  @spec identify_third_party_trackers(session_id(), [String.t()]) :: detection_result()
  def identify_third_party_trackers(session_id, domains) do
    Logger.debug("[Tracking.Detector] Identifying third-party trackers (session: #{session_id})")

    matches = domains |> Enum.flat_map(&find_domain_matches/1) |> Enum.uniq()

    third_party_trackers =
      Enum.map(matches, fn match -> %{name: match.name, domain: match.domain, category: match.category, severity: match.severity} end)

    score = privacy_impact_score(matches)

    {:ok,
     %{
       session_id: session_id,
       analyzed_domains: domains,
       analyzed_domain_count: length(domains),
       third_party_trackers: third_party_trackers,
       tracker_count: length(third_party_trackers),
       tracker_categories: build_categories(matches),
       privacy_impact_score: score
     }}
  end
end
