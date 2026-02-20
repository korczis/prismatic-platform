defmodule PrismaticTracking.Privacy.Analyzer do
  @moduledoc """
  Privacy protection analysis module.

  Evaluates the effectiveness of privacy protections and calculates
  overall privacy scores for tracking analysis sessions.

  ## Features

  - VPN leak detection based on IP header analysis
  - DNS leak testing via resolver configuration analysis
  - Ad blocker effectiveness evaluation from tracker detection results
  - Browser privacy settings analysis from user agent and feature detection
  - Extension protection assessment from detected privacy extensions
  - Cookie privacy analysis (third-party blocking, SameSite, cookie count)
  - Fingerprinting resistance detection (canvas, WebGL, audio context)
  - Confidence scoring based on data completeness and signal quality

  ## Privacy Score Components

  The overall privacy score (0.0 - 100.0) is calculated based on:

  1. IP Protection (25%) - VPN/proxy effectiveness
  2. DNS Protection (20%) - DNS leak prevention
  3. Tracking Protection (25%) - Ad/tracker blocking
  4. Browser Hardening (15%) - Privacy-focused browser settings
  5. Extension Security (15%) - Privacy extension effectiveness

  ## Confidence Model

  Each component produces a confidence value (0.0 - 1.0) indicating
  how much data was available for scoring:

  - 1.0 = Full data available, high-quality signals
  - 0.7 = Partial data, some signals inferred
  - 0.3 = Minimal data, mostly baseline estimates
  - 0.0 = No data, pure baseline (score is unreliable)

  The overall confidence is the weighted average of component confidences,
  using the same weights as the score components.

  ## Architecture

  The analyzer operates on session context data stored in the Storage.Manager.
  When session data is available, scores are computed from real signals.
  When session data is unavailable, the analyzer computes baseline scores
  from the available input parameters with reduced confidence.
  """

  require Logger

  @type session_id :: binary()
  @type privacy_score :: float()
  @type confidence :: float()
  @type analysis_result :: {:ok, map()} | {:error, term()}
  @type protection_level :: :minimal | :low | :moderate | :good | :strong | :excellent
  @type scored_result :: %{score: privacy_score(), confidence: confidence()}

  # Component weights (must sum to 1.0)
  @ip_weight 0.25
  @dns_weight 0.20
  @tracking_weight 0.25
  @browser_weight 0.15
  @extension_weight 0.15

  # Known privacy browsers (partial match on user agent)
  @privacy_browsers [
    "Tor Browser",
    "Brave",
    "Firefox Focus",
    "DuckDuckGo",
    "Librewolf",
    "Mullvad Browser"
  ]

  # Known privacy-enhancing extensions
  @known_privacy_extensions [
    "uBlock Origin",
    "Privacy Badger",
    "HTTPS Everywhere",
    "NoScript",
    "Decentraleyes",
    "Canvas Blocker",
    "ClearURLs",
    "Cookie AutoDelete",
    "LocalCDN",
    "uMatrix"
  ]

  # Known tracker domains for blocking effectiveness
  @known_tracker_domains ~w(
    google-analytics.com googletagmanager.com facebook.net doubleclick.net
    amazon-adsystem.com criteo.com hotjar.com mixpanel.com segment.io
    newrelic.com sentry.io fullstory.com mouseflow.com clarity.ms hubspot.com
  )

  # Known fingerprinting script patterns (domain substrings)
  @known_fingerprint_scripts ~w(
    fingerprintjs.com fp-cdn.azureedge.net botd.fpjs.io
    cdn.jsdelivr.net/npm/@aspect-build deviceinfo.me
  )

  @doc """
  Calculate overall privacy protection score.

  Evaluates all privacy protection components and returns a composite score.
  Fetches session context from Storage.Manager when available.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  A float between 0.0 and 100.0 representing the overall privacy score.

  ## Examples

      iex> score = PrismaticTracking.Privacy.Analyzer.calculate_overall_score("session-123")
      iex> score >= 0.0 and score <= 100.0
      true

  """
  @spec calculate_overall_score(session_id()) :: privacy_score()
  def calculate_overall_score(session_id) when is_binary(session_id) do
    start_time = System.monotonic_time(:millisecond)

    session_data = fetch_session_data(session_id)

    ip_score = calculate_ip_protection_score(session_data)
    dns_score = calculate_dns_protection_score(session_data)
    tracking_score = calculate_tracking_protection_score(session_data)
    browser_score = calculate_browser_hardening_score(session_data)
    extension_score = calculate_extension_security_score(session_data)

    overall =
      ip_score * @ip_weight +
        dns_score * @dns_weight +
        tracking_score * @tracking_weight +
        browser_score * @browser_weight +
        extension_score * @extension_weight

    clamped = clamp(overall, 0.0, 100.0)
    duration = System.monotonic_time(:millisecond) - start_time

    emit_telemetry(:privacy_score_calculated, %{
      session_id: session_id,
      score: clamped,
      duration_ms: duration
    })

    clamped
  end

  def calculate_overall_score(_session_id), do: 0.0

  @doc """
  Calculate overall privacy score from explicit session data map.

  Allows direct computation without Storage.Manager lookup.
  Useful for testing and for callers that already have session context.

  ## Parameters

  - `session_id` - The analysis session identifier
  - `session_data` - Map containing session context (browser_data, tracking results, etc.)

  ## Returns

  A float between 0.0 and 100.0.
  """
  @spec calculate_overall_score(session_id(), map()) :: privacy_score()
  def calculate_overall_score(session_id, session_data)
      when is_binary(session_id) and is_map(session_data) do
    ip_score = calculate_ip_protection_score(session_data)
    dns_score = calculate_dns_protection_score(session_data)
    tracking_score = calculate_tracking_protection_score(session_data)
    browser_score = calculate_browser_hardening_score(session_data)
    extension_score = calculate_extension_security_score(session_data)

    overall =
      ip_score * @ip_weight +
        dns_score * @dns_weight +
        tracking_score * @tracking_weight +
        browser_score * @browser_weight +
        extension_score * @extension_weight

    clamp(overall, 0.0, 100.0)
  end

  @doc """
  Calculate overall privacy score with confidence information.

  Returns both the privacy score and a confidence value indicating
  how reliable the score is based on available data.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, %{score: float(), confidence: float(), components: map()}}` on success
  - `{:error, reason}` on failure

  ## Examples

      iex> {:ok, result} = PrismaticTracking.Privacy.Analyzer.analyze_with_confidence("session-123")
      iex> result.score >= 0.0 and result.score <= 100.0
      true
      iex> result.confidence >= 0.0 and result.confidence <= 1.0
      true

  """
  @spec analyze_with_confidence(session_id()) :: {:ok, map()} | {:error, term()}
  def analyze_with_confidence(session_id) when is_binary(session_id) do
    session_data = fetch_session_data(session_id)
    analyze_with_confidence(session_id, session_data)
  end

  def analyze_with_confidence(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Calculate overall privacy score with confidence from explicit session data.

  ## Parameters

  - `session_id` - The analysis session identifier
  - `session_data` - Map containing session context
  """
  @spec analyze_with_confidence(session_id(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_with_confidence(session_id, session_data)
      when is_binary(session_id) and is_map(session_data) do
    ip = score_with_confidence(:ip_protection, session_data)
    dns = score_with_confidence(:dns_protection, session_data)
    tracking = score_with_confidence(:tracking_protection, session_data)
    browser = score_with_confidence(:browser_hardening, session_data)
    extension = score_with_confidence(:extension_security, session_data)

    overall_score =
      ip.score * @ip_weight +
        dns.score * @dns_weight +
        tracking.score * @tracking_weight +
        browser.score * @browser_weight +
        extension.score * @extension_weight

    overall_confidence =
      ip.confidence * @ip_weight +
        dns.confidence * @dns_weight +
        tracking.confidence * @tracking_weight +
        browser.confidence * @browser_weight +
        extension.confidence * @extension_weight

    clamped_score = clamp(overall_score, 0.0, 100.0)
    clamped_confidence = clamp(overall_confidence, 0.0, 1.0)

    {:ok,
     %{
       session_id: session_id,
       score: clamped_score,
       confidence: clamped_confidence,
       protection_level: score_to_protection_level(clamped_score),
       components: %{
         ip_protection: ip,
         dns_protection: dns,
         tracking_protection: tracking,
         browser_hardening: browser,
         extension_security: extension
       },
       data_quality: data_quality_label(clamped_confidence)
     }}
  end

  @doc """
  Evaluate privacy protection effectiveness.

  Performs comprehensive privacy protection analysis for a session.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, assessment}` - Detailed privacy assessment
  - `{:error, reason}` - Error information if assessment fails

  ## Examples

      iex> {:ok, assessment} = PrismaticTracking.Privacy.Analyzer.evaluate_privacy_protection("session-123")
      iex> Map.has_key?(assessment, :overall_score)
      true

  """
  @spec evaluate_privacy_protection(session_id()) :: analysis_result()
  def evaluate_privacy_protection(session_id) when is_binary(session_id) do
    start_time = System.monotonic_time(:millisecond)

    session_data = fetch_session_data(session_id)

    ip_result = analyze_ip_protection(session_data)
    dns_result = analyze_dns_protection(session_data)
    tracking_result = analyze_tracking_protection(session_data)
    browser_result = analyze_browser_hardening(session_data)
    extension_result = analyze_extension_security(session_data)

    overall_score =
      ip_result.score * @ip_weight +
        dns_result.score * @dns_weight +
        tracking_result.score * @tracking_weight +
        browser_result.score * @browser_weight +
        extension_result.score * @extension_weight

    overall_confidence =
      ip_result.confidence * @ip_weight +
        dns_result.confidence * @dns_weight +
        tracking_result.confidence * @tracking_weight +
        browser_result.confidence * @browser_weight +
        extension_result.confidence * @extension_weight

    clamped_score = clamp(overall_score, 0.0, 100.0)
    clamped_confidence = clamp(overall_confidence, 0.0, 1.0)
    protection_level = score_to_protection_level(clamped_score)
    duration = System.monotonic_time(:millisecond) - start_time

    recommendations =
      generate_recommendations(
        ip_result,
        dns_result,
        tracking_result,
        browser_result,
        extension_result
      )

    assessment = %{
      session_id: session_id,
      evaluated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      overall_score: clamped_score,
      overall_confidence: clamped_confidence,
      protection_level: protection_level,
      data_quality: data_quality_label(clamped_confidence),
      components: %{
        ip_protection: ip_result,
        dns_protection: dns_result,
        tracking_protection: tracking_result,
        browser_hardening: browser_result,
        extension_security: extension_result
      },
      recommendations: recommendations,
      metadata: %{
        analysis_duration_ms: duration,
        data_sources: count_data_sources(session_data)
      }
    }

    emit_telemetry(:privacy_assessed, %{
      session_id: session_id,
      overall_score: clamped_score,
      overall_confidence: clamped_confidence,
      protection_level: protection_level,
      duration_ms: duration
    })

    {:ok, assessment}
  end

  def evaluate_privacy_protection(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Detect VPN leaks.

  Tests for IP address leaks that could compromise VPN protection by
  analyzing IP headers, WebRTC leak indicators, and connection metadata.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - VPN leak analysis result
  - `{:error, reason}` - Error information
  """
  @spec detect_vpn_leaks(session_id()) :: analysis_result()
  def detect_vpn_leaks(session_id) when is_binary(session_id) do
    session_data = fetch_session_data(session_id)
    browser_data = Map.get(session_data, :browser_data, %{})

    vpn_detected = detect_vpn_presence(browser_data)
    leak_types = detect_leak_types(browser_data)
    webrtc_leak = detect_webrtc_leak(browser_data)

    all_leaks = if webrtc_leak, do: [:webrtc | leak_types], else: leak_types
    leaks_detected = all_leaks != []

    risk_level =
      cond do
        not vpn_detected -> :low
        leaks_detected and length(all_leaks) >= 2 -> :critical
        leaks_detected -> :high
        true -> :low
      end

    {:ok,
     %{
       session_id: session_id,
       vpn_detected: vpn_detected,
       leaks_detected: leaks_detected,
       leak_types: all_leaks,
       webrtc_leak: webrtc_leak,
       risk_level: risk_level,
       analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  def detect_vpn_leaks(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Test for DNS leaks.

  Analyzes DNS resolver configuration and request patterns to detect
  potential privacy leaks through DNS queries.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - DNS leak analysis result
  - `{:error, reason}` - Error information
  """
  @spec test_dns_leaks(session_id()) :: analysis_result()
  def test_dns_leaks(session_id) when is_binary(session_id) do
    session_data = fetch_session_data(session_id)
    browser_data = Map.get(session_data, :browser_data, %{})

    dns_servers = extract_dns_servers(browser_data)
    using_secure_dns = detect_secure_dns(browser_data)
    dns_leaks = detect_dns_leaks(browser_data, dns_servers)

    {:ok,
     %{
       session_id: session_id,
       dns_leaks: dns_leaks,
       dns_servers: dns_servers,
       using_secure_dns: using_secure_dns,
       dns_server_count: length(dns_servers),
       risk_level: dns_leak_risk_level(dns_leaks, using_secure_dns),
       analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  def test_dns_leaks(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Analyze cookie privacy for a session.

  Evaluates cookie-related privacy signals including third-party cookie
  blocking, cookie count, SameSite attribute usage, and cookie lifetime.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - Cookie privacy analysis result
  - `{:error, reason}` - Error information
  """
  @spec analyze_cookies(session_id()) :: analysis_result()
  def analyze_cookies(session_id) when is_binary(session_id) do
    session_data = fetch_session_data(session_id)
    analyze_cookies(session_id, session_data)
  end

  def analyze_cookies(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Analyze cookie privacy from explicit session data.
  """
  @spec analyze_cookies(session_id(), map()) :: analysis_result()
  def analyze_cookies(session_id, session_data)
      when is_binary(session_id) and is_map(session_data) do
    cookie_data = Map.get(session_data, :cookie_analysis, %{})
    browser_data = Map.get(session_data, :browser_data, %{})

    total_cookies = Map.get(cookie_data, :total_count, 0)
    third_party_cookies = Map.get(cookie_data, :third_party_count, 0)
    tracking_cookies = Map.get(cookie_data, :tracking_cookies, [])
    session_cookies = Map.get(cookie_data, :session_count, 0)
    persistent_cookies = Map.get(cookie_data, :persistent_count, 0)
    samesite_strict = Map.get(cookie_data, :samesite_strict_count, 0)
    samesite_lax = Map.get(cookie_data, :samesite_lax_count, 0)
    samesite_none = Map.get(cookie_data, :samesite_none_count, 0)
    cookie_policy = Map.get(browser_data, :cookie_policy, :standard)

    cookie_score =
      calculate_cookie_score(
        total_cookies,
        third_party_cookies,
        tracking_cookies,
        samesite_strict,
        samesite_lax,
        samesite_none,
        cookie_policy
      )

    has_data =
      total_cookies > 0 or cookie_policy != :standard or
        Map.has_key?(cookie_data, :total_count)

    confidence = if has_data, do: 0.85, else: 0.2

    {:ok,
     %{
       session_id: session_id,
       score: cookie_score,
       confidence: confidence,
       total_cookies: total_cookies,
       third_party_cookies: third_party_cookies,
       tracking_cookie_count: length(tracking_cookies),
       session_cookies: session_cookies,
       persistent_cookies: persistent_cookies,
       samesite_distribution: %{
         strict: samesite_strict,
         lax: samesite_lax,
         none: samesite_none
       },
       cookie_policy: cookie_policy,
       risk_level:
         cookie_risk_level(third_party_cookies, tracking_cookies, cookie_policy),
       analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Analyze fingerprinting resistance for a session.

  Evaluates browser fingerprinting vectors including canvas, WebGL,
  audio context, font enumeration, and screen resolution entropy.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - Fingerprinting resistance analysis
  - `{:error, reason}` - Error information
  """
  @spec analyze_fingerprinting(session_id()) :: analysis_result()
  def analyze_fingerprinting(session_id) when is_binary(session_id) do
    session_data = fetch_session_data(session_id)
    analyze_fingerprinting(session_id, session_data)
  end

  def analyze_fingerprinting(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Analyze fingerprinting resistance from explicit session data.
  """
  @spec analyze_fingerprinting(session_id(), map()) :: analysis_result()
  def analyze_fingerprinting(session_id, session_data)
      when is_binary(session_id) and is_map(session_data) do
    fp_data = Map.get(session_data, :fingerprint_analysis, %{})
    browser_data = Map.get(session_data, :browser_data, %{})

    canvas_blocked = Map.get(fp_data, :canvas_blocked, false)
    webgl_blocked = Map.get(fp_data, :webgl_blocked, false)
    audio_blocked = Map.get(fp_data, :audio_context_blocked, false)
    font_enum_blocked = Map.get(fp_data, :font_enumeration_blocked, false)
    screen_randomized = Map.get(fp_data, :screen_resolution_randomized, false)
    fp_scripts_detected = Map.get(fp_data, :fingerprint_scripts, [])
    fp_protection = Map.get(browser_data, :fingerprint_protection, :none)

    vectors_blocked =
      Enum.count(
        [canvas_blocked, webgl_blocked, audio_blocked, font_enum_blocked, screen_randomized],
        & &1
      )

    total_vectors = 5

    base_score = vectors_blocked / total_vectors * 60.0

    protection_bonus =
      case fp_protection do
        :strict -> 25.0
        :standard -> 15.0
        :basic -> 8.0
        _ -> 0.0
      end

    fp_script_penalty = min(length(fp_scripts_detected) * 5.0, 20.0)

    fp_scripts_blocked = Map.get(fp_data, :fingerprint_scripts_blocked, [])
    block_bonus = min(length(fp_scripts_blocked) * 3.0, 15.0)

    score =
      clamp(base_score + protection_bonus + block_bonus - fp_script_penalty, 0.0, 100.0)

    has_data = Map.keys(fp_data) != [] or fp_protection != :none
    confidence = if has_data, do: 0.85, else: 0.15

    known_scripts = detect_known_fingerprint_scripts(fp_scripts_detected)

    {:ok,
     %{
       session_id: session_id,
       score: score,
       confidence: confidence,
       vectors: %{
         canvas_blocked: canvas_blocked,
         webgl_blocked: webgl_blocked,
         audio_context_blocked: audio_blocked,
         font_enumeration_blocked: font_enum_blocked,
         screen_resolution_randomized: screen_randomized
       },
       vectors_protected: vectors_blocked,
       total_vectors: total_vectors,
       protection_level: fp_protection,
       fingerprint_scripts_detected: length(fp_scripts_detected),
       fingerprint_scripts_blocked: length(fp_scripts_blocked),
       known_fingerprinting_services: known_scripts,
       risk_level:
         fingerprint_risk_level(vectors_blocked, fp_scripts_detected, fp_protection),
       analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  # =================================================================
  # Private: Score Calculation
  # =================================================================

  @spec calculate_ip_protection_score(map()) :: float()
  defp calculate_ip_protection_score(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})

    base_score = 30.0

    vpn_bonus = if detect_vpn_presence(browser_data), do: 40.0, else: 0.0
    proxy_bonus = if detect_proxy_presence(browser_data), do: 20.0, else: 0.0

    leak_penalty =
      browser_data
      |> detect_leak_types()
      |> length()
      |> Kernel.*(15.0)

    webrtc_penalty = if detect_webrtc_leak(browser_data), do: 20.0, else: 0.0

    clamp(
      base_score + vpn_bonus + proxy_bonus - leak_penalty - webrtc_penalty,
      0.0,
      100.0
    )
  end

  @spec calculate_dns_protection_score(map()) :: float()
  defp calculate_dns_protection_score(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})

    base_score = 30.0

    secure_dns_bonus = if detect_secure_dns(browser_data), do: 40.0, else: 0.0

    dns_servers = extract_dns_servers(browser_data)
    dns_leak = detect_dns_leaks(browser_data, dns_servers)
    leak_penalty = if dns_leak, do: 30.0, else: 0.0

    private_dns_bonus =
      if dns_servers != [] and Enum.any?(dns_servers, &private_dns_provider?/1) do
        20.0
      else
        0.0
      end

    clamp(
      base_score + secure_dns_bonus + private_dns_bonus - leak_penalty,
      0.0,
      100.0
    )
  end

  @spec calculate_tracking_protection_score(map()) :: float()
  defp calculate_tracking_protection_score(session_data) do
    tracking_data = Map.get(session_data, :tracking_detection, %{})
    cookie_data = Map.get(session_data, :cookie_analysis, %{})

    detected_trackers = Map.get(tracking_data, :detected_trackers, [])
    blocked_trackers = Map.get(tracking_data, :blocked_trackers, [])

    total_trackers = length(detected_trackers) + length(blocked_trackers)

    known_unblocked = count_known_tracker_domains(detected_trackers)

    tracking_cookies = Map.get(cookie_data, :tracking_cookies, [])
    cookie_tracking_penalty = min(length(tracking_cookies) * 2.0, 10.0)

    base_tracking_score =
      cond do
        total_trackers == 0 ->
          40.0

        blocked_trackers == [] and detected_trackers != [] ->
          base_penalty = length(detected_trackers) * 3.0
          known_penalty = known_unblocked * 2.0
          max(20.0 - base_penalty - known_penalty, 0.0)

        true ->
          block_ratio = length(blocked_trackers) / max(total_trackers, 1)
          base = 40.0 + block_ratio * 60.0
          unblocked_penalty = length(detected_trackers) * 2.0
          known_penalty = known_unblocked * 1.5
          clamp(base - unblocked_penalty - known_penalty, 0.0, 100.0)
      end

    clamp(base_tracking_score - cookie_tracking_penalty, 0.0, 100.0)
  end

  @spec count_known_tracker_domains([map()] | [String.t()]) :: non_neg_integer()
  defp count_known_tracker_domains(trackers) do
    Enum.count(trackers, fn tracker ->
      domain =
        cond do
          is_map(tracker) -> Map.get(tracker, :domain, "")
          is_binary(tracker) -> tracker
          true -> ""
        end

      downcased = String.downcase(to_string(domain))
      Enum.any?(@known_tracker_domains, fn known -> String.contains?(downcased, known) end)
    end)
  end

  @spec calculate_browser_hardening_score(map()) :: float()
  defp calculate_browser_hardening_score(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    fp_data = Map.get(session_data, :fingerprint_analysis, %{})
    user_agent = Map.get(browser_data, :user_agent, "") |> to_string()

    base_score = 20.0

    privacy_browser_bonus =
      if Enum.any?(@privacy_browsers, fn browser ->
           String.contains?(user_agent, browser)
         end) do
        35.0
      else
        0.0
      end

    fingerprint_protection = Map.get(browser_data, :fingerprint_protection, :none)

    fp_bonus =
      case fingerprint_protection do
        :strict -> 25.0
        :standard -> 15.0
        :basic -> 8.0
        _ -> 0.0
      end

    cookie_policy = Map.get(browser_data, :cookie_policy, :standard)

    cookie_bonus =
      case cookie_policy do
        :block_all -> 15.0
        :block_third_party -> 10.0
        :strict -> 8.0
        _ -> 0.0
      end

    do_not_track = Map.get(browser_data, :do_not_track, false) == true
    dnt_bonus = if do_not_track, do: 5.0, else: 0.0

    canvas_blocked = Map.get(fp_data, :canvas_blocked, false) == true
    webgl_blocked = Map.get(fp_data, :webgl_blocked, false) == true

    fp_resistance_bonus =
      (if canvas_blocked, do: 5.0, else: 0.0) +
        if webgl_blocked, do: 5.0, else: 0.0

    clamp(
      base_score + privacy_browser_bonus + fp_bonus + cookie_bonus + dnt_bonus +
        fp_resistance_bonus,
      0.0,
      100.0
    )
  end

  @spec calculate_extension_security_score(map()) :: float()
  defp calculate_extension_security_score(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})

    privacy_extensions = Map.get(browser_data, :privacy_extensions, [])
    security_extensions = Map.get(browser_data, :security_extensions, [])

    all_extensions = privacy_extensions ++ security_extensions

    if all_extensions == [] do
      20.0
    else
      known_count =
        Enum.count(all_extensions, fn ext ->
          Enum.any?(@known_privacy_extensions, fn known ->
            String.contains?(
              String.downcase(to_string(ext)),
              String.downcase(known)
            )
          end)
        end)

      base = 20.0
      extension_bonus = min(known_count * 15.0, 60.0)
      diversity_bonus = if known_count >= 3, do: 10.0, else: 0.0
      total_bonus = if length(all_extensions) >= 2, do: 10.0, else: 0.0

      clamp(base + extension_bonus + diversity_bonus + total_bonus, 0.0, 100.0)
    end
  end

  # =================================================================
  # Private: Confidence Calculation
  # =================================================================

  @spec score_with_confidence(atom(), map()) :: scored_result()
  defp score_with_confidence(:ip_protection, session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    score = calculate_ip_protection_score(session_data)

    signals =
      [
        Map.has_key?(browser_data, :vpn_detected),
        Map.has_key?(browser_data, :ip_type),
        Map.has_key?(browser_data, :headers),
        Map.has_key?(browser_data, :webrtc_leak),
        Map.has_key?(browser_data, :ip_address)
      ]
      |> Enum.count(& &1)

    confidence = calculate_signal_confidence(signals, 5)
    %{score: score, confidence: confidence}
  end

  defp score_with_confidence(:dns_protection, session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    score = calculate_dns_protection_score(session_data)

    signals =
      [
        Map.has_key?(browser_data, :secure_dns) or
          Map.has_key?(browser_data, :doh_enabled),
        Map.has_key?(browser_data, :dns_servers),
        Map.has_key?(browser_data, :dns_leak),
        Map.has_key?(browser_data, :dot_enabled)
      ]
      |> Enum.count(& &1)

    confidence = calculate_signal_confidence(signals, 4)
    %{score: score, confidence: confidence}
  end

  defp score_with_confidence(:tracking_protection, session_data) do
    tracking_data = Map.get(session_data, :tracking_detection, %{})
    cookie_data = Map.get(session_data, :cookie_analysis, %{})
    score = calculate_tracking_protection_score(session_data)

    signals =
      [
        Map.has_key?(tracking_data, :detected_trackers),
        Map.has_key?(tracking_data, :blocked_trackers),
        Map.has_key?(cookie_data, :tracking_cookies),
        Map.has_key?(cookie_data, :third_party_count)
      ]
      |> Enum.count(& &1)

    confidence = calculate_signal_confidence(signals, 4)
    %{score: score, confidence: confidence}
  end

  defp score_with_confidence(:browser_hardening, session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    fp_data = Map.get(session_data, :fingerprint_analysis, %{})
    score = calculate_browser_hardening_score(session_data)

    signals =
      [
        Map.has_key?(browser_data, :user_agent),
        Map.has_key?(browser_data, :fingerprint_protection),
        Map.has_key?(browser_data, :cookie_policy),
        Map.has_key?(browser_data, :do_not_track),
        Map.has_key?(fp_data, :canvas_blocked),
        Map.has_key?(fp_data, :webgl_blocked)
      ]
      |> Enum.count(& &1)

    confidence = calculate_signal_confidence(signals, 6)
    %{score: score, confidence: confidence}
  end

  defp score_with_confidence(:extension_security, session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    score = calculate_extension_security_score(session_data)

    signals =
      [
        Map.has_key?(browser_data, :privacy_extensions),
        Map.has_key?(browser_data, :security_extensions)
      ]
      |> Enum.count(& &1)

    confidence = calculate_signal_confidence(signals, 2)
    %{score: score, confidence: confidence}
  end

  @spec calculate_signal_confidence(non_neg_integer(), pos_integer()) :: float()
  defp calculate_signal_confidence(available_signals, total_signals)
       when total_signals > 0 do
    ratio = available_signals / total_signals

    cond do
      ratio >= 0.8 -> 0.95
      ratio >= 0.6 -> 0.75
      ratio >= 0.4 -> 0.55
      ratio >= 0.2 -> 0.35
      ratio > 0 -> 0.2
      true -> 0.1
    end
  end

  # =================================================================
  # Private: Cookie Analysis
  # =================================================================

  @spec calculate_cookie_score(
          non_neg_integer(),
          non_neg_integer(),
          [map() | String.t()],
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer(),
          atom()
        ) :: float()
  defp calculate_cookie_score(
         total,
         third_party,
         tracking,
         samesite_strict,
         samesite_lax,
         samesite_none,
         policy
       ) do
    base_score = 50.0

    policy_bonus =
      case policy do
        :block_all -> 30.0
        :block_third_party -> 20.0
        :strict -> 15.0
        _ -> 0.0
      end

    tp_penalty =
      cond do
        third_party == 0 -> -5.0
        third_party <= 3 -> 0.0
        third_party <= 10 -> (third_party - 3) * 2.0
        true -> 14.0 + (third_party - 10) * 1.0
      end

    tracking_penalty = min(length(tracking) * 4.0, 25.0)

    total_samesite = samesite_strict + samesite_lax + samesite_none

    samesite_bonus =
      if total_samesite > 0 do
        strict_ratio = (samesite_strict + samesite_lax) / max(total_samesite, 1)
        strict_ratio * 10.0
      else
        0.0
      end

    volume_penalty =
      cond do
        total <= 10 -> 0.0
        total <= 30 -> (total - 10) * 0.5
        true -> 10.0 + (total - 30) * 0.3
      end

    clamp(
      base_score + policy_bonus + samesite_bonus - tp_penalty - tracking_penalty -
        volume_penalty,
      0.0,
      100.0
    )
  end

  @spec cookie_risk_level(non_neg_integer(), [map() | String.t()], atom()) ::
          :low | :medium | :high | :critical
  defp cookie_risk_level(third_party, tracking_cookies, cookie_policy) do
    tracking_count = length(tracking_cookies)

    cond do
      cookie_policy in [:block_all, :block_third_party] and tracking_count == 0 ->
        :low

      third_party > 10 and tracking_count > 5 ->
        :critical

      third_party > 5 or tracking_count > 3 ->
        :high

      third_party > 0 or tracking_count > 0 ->
        :medium

      true ->
        :low
    end
  end

  # =================================================================
  # Private: Fingerprinting Analysis
  # =================================================================

  @spec detect_known_fingerprint_scripts([String.t() | map()]) :: [String.t()]
  defp detect_known_fingerprint_scripts(scripts) do
    Enum.flat_map(scripts, fn script ->
      url =
        cond do
          is_map(script) -> Map.get(script, :url, "") |> to_string()
          is_binary(script) -> script
          true -> ""
        end

      downcased = String.downcase(url)

      @known_fingerprint_scripts
      |> Enum.filter(fn known -> String.contains?(downcased, known) end)
    end)
    |> Enum.uniq()
  end

  @spec fingerprint_risk_level(non_neg_integer(), [map() | String.t()], atom()) ::
          :low | :medium | :high | :critical
  defp fingerprint_risk_level(vectors_blocked, fp_scripts, protection_level) do
    scripts_count = length(fp_scripts)

    cond do
      vectors_blocked >= 4 and protection_level in [:strict, :standard] -> :low
      vectors_blocked >= 3 and scripts_count == 0 -> :low
      vectors_blocked >= 2 and scripts_count <= 2 -> :medium
      scripts_count > 3 -> :critical
      scripts_count > 0 or vectors_blocked < 2 -> :high
      true -> :medium
    end
  end

  # =================================================================
  # Private: Component Analysis
  # =================================================================

  @spec analyze_ip_protection(map()) :: map()
  defp analyze_ip_protection(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    scored = score_with_confidence(:ip_protection, session_data)
    vpn_detected = detect_vpn_presence(browser_data)
    proxy_detected = detect_proxy_presence(browser_data)
    leaks = detect_leak_types(browser_data)

    %{
      score: scored.score,
      confidence: scored.confidence,
      vpn_detected: vpn_detected,
      proxy_detected: proxy_detected,
      leaks_detected: leaks,
      webrtc_leak: detect_webrtc_leak(browser_data)
    }
  end

  @spec analyze_dns_protection(map()) :: map()
  defp analyze_dns_protection(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    scored = score_with_confidence(:dns_protection, session_data)
    dns_servers = extract_dns_servers(browser_data)

    %{
      score: scored.score,
      confidence: scored.confidence,
      dns_leaks: detect_dns_leaks(browser_data, dns_servers),
      secure_dns: detect_secure_dns(browser_data),
      dns_servers: dns_servers
    }
  end

  @spec analyze_tracking_protection(map()) :: map()
  defp analyze_tracking_protection(session_data) do
    tracking_data = Map.get(session_data, :tracking_detection, %{})
    scored = score_with_confidence(:tracking_protection, session_data)

    detected = Map.get(tracking_data, :detected_trackers, [])
    blocked = Map.get(tracking_data, :blocked_trackers, [])

    ad_blocker_active = blocked != []

    tracker_blocking =
      cond do
        blocked == [] and detected == [] -> :unknown
        blocked == [] -> :none
        detected == [] -> :complete
        true -> :partial
      end

    %{
      score: scored.score,
      confidence: scored.confidence,
      ad_blocker_active: ad_blocker_active,
      tracker_blocking: tracker_blocking,
      detected_count: length(detected),
      blocked_count: length(blocked)
    }
  end

  @spec analyze_browser_hardening(map()) :: map()
  defp analyze_browser_hardening(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    scored = score_with_confidence(:browser_hardening, session_data)

    fingerprint_protection = Map.get(browser_data, :fingerprint_protection, :none)
    cookie_policy = Map.get(browser_data, :cookie_policy, :standard)

    %{
      score: scored.score,
      confidence: scored.confidence,
      fingerprint_protection: fingerprint_protection,
      cookie_policy: cookie_policy,
      do_not_track: Map.get(browser_data, :do_not_track, false)
    }
  end

  @spec analyze_extension_security(map()) :: map()
  defp analyze_extension_security(session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    scored = score_with_confidence(:extension_security, session_data)

    privacy_extensions = Map.get(browser_data, :privacy_extensions, [])
    security_extensions = Map.get(browser_data, :security_extensions, [])

    %{
      score: scored.score,
      confidence: scored.confidence,
      privacy_extensions: privacy_extensions,
      security_extensions: security_extensions,
      total_extension_count: length(privacy_extensions) + length(security_extensions)
    }
  end

  # =================================================================
  # Private: Detection Helpers
  # =================================================================

  @spec detect_vpn_presence(map()) :: boolean()
  defp detect_vpn_presence(browser_data) do
    headers = Map.get(browser_data, :headers, %{})

    has_vpn_header =
      is_map(headers) and
        (Map.has_key?(headers, "x-forwarded-for") or
           Map.has_key?(headers, "via") or
           Map.has_key?(headers, "x-real-ip"))

    vpn_flag = Map.get(browser_data, :vpn_detected, false) == true
    ip_type = Map.get(browser_data, :ip_type, :unknown)

    has_vpn_header or vpn_flag or ip_type == :vpn
  end

  @spec detect_proxy_presence(map()) :: boolean()
  defp detect_proxy_presence(browser_data) do
    headers = Map.get(browser_data, :headers, %{})

    has_proxy_header =
      is_map(headers) and
        Map.has_key?(headers, "x-forwarded-for") and
        Map.has_key?(headers, "via")

    proxy_flag = Map.get(browser_data, :proxy_detected, false) == true
    ip_type = Map.get(browser_data, :ip_type, :unknown)

    has_proxy_header or proxy_flag or ip_type == :proxy
  end

  @spec detect_webrtc_leak(map()) :: boolean()
  defp detect_webrtc_leak(browser_data) do
    Map.get(browser_data, :webrtc_leak, false) == true
  end

  @spec detect_leak_types(map()) :: [atom()]
  defp detect_leak_types(browser_data) do
    leaks = []

    leaks =
      if Map.get(browser_data, :webrtc_leak, false) == true,
        do: [:webrtc | leaks],
        else: leaks

    leaks =
      if Map.get(browser_data, :dns_leak, false) == true,
        do: [:dns | leaks],
        else: leaks

    leaks =
      if Map.get(browser_data, :ipv6_leak, false) == true,
        do: [:ipv6 | leaks],
        else: leaks

    ip_address = Map.get(browser_data, :ip_address, "")
    real_ip = Map.get(browser_data, :real_ip, nil)

    leaks =
      if real_ip != nil and ip_address != "" and real_ip != ip_address do
        [:ip_mismatch | leaks]
      else
        leaks
      end

    Enum.uniq(leaks)
  end

  @spec extract_dns_servers(map()) :: [String.t()]
  defp extract_dns_servers(browser_data) do
    Map.get(browser_data, :dns_servers, [])
  end

  @spec detect_secure_dns(map()) :: boolean()
  defp detect_secure_dns(browser_data) do
    Map.get(browser_data, :secure_dns, false) == true or
      Map.get(browser_data, :doh_enabled, false) == true or
      Map.get(browser_data, :dot_enabled, false) == true
  end

  @spec detect_dns_leaks(map(), [String.t()]) :: boolean()
  defp detect_dns_leaks(browser_data, dns_servers) do
    explicit_leak = Map.get(browser_data, :dns_leak, false) == true

    isp_dns_detected =
      Enum.any?(dns_servers, fn server ->
        not private_dns_provider?(server)
      end) and dns_servers != []

    explicit_leak or (detect_vpn_presence(browser_data) and isp_dns_detected)
  end

  @spec private_dns_provider?(String.t()) :: boolean()
  defp private_dns_provider?(server) do
    private_providers = [
      "cloudflare",
      "1.1.1.1",
      "1.0.0.1",
      "quad9",
      "9.9.9.9",
      "nextdns",
      "mullvad",
      "adguard",
      "8.8.8.8",
      "8.8.4.4"
    ]

    downcased = String.downcase(to_string(server))
    Enum.any?(private_providers, fn provider -> String.contains?(downcased, provider) end)
  end

  @spec dns_leak_risk_level(boolean(), boolean()) :: :low | :medium | :high
  defp dns_leak_risk_level(dns_leaks, using_secure_dns) do
    cond do
      dns_leaks and not using_secure_dns -> :high
      dns_leaks -> :medium
      not using_secure_dns -> :medium
      true -> :low
    end
  end

  # =================================================================
  # Private: Recommendations
  # =================================================================

  @spec generate_recommendations(map(), map(), map(), map(), map()) :: [String.t()]
  defp generate_recommendations(
         ip_result,
         dns_result,
         tracking_result,
         browser_result,
         extension_result
       ) do
    recommendations = []

    recommendations =
      if not ip_result.vpn_detected do
        ["Use a trusted VPN service for IP address protection" | recommendations]
      else
        recommendations
      end

    recommendations =
      if ip_result.leaks_detected != [] do
        leak_str =
          ip_result.leaks_detected
          |> Enum.map(&to_string/1)
          |> Enum.join(", ")

        ["Fix detected IP leaks: #{leak_str}" | recommendations]
      else
        recommendations
      end

    recommendations =
      if dns_result.dns_leaks do
        ["Configure DNS-over-HTTPS to prevent DNS leaks" | recommendations]
      else
        recommendations
      end

    recommendations =
      if not dns_result.secure_dns do
        ["Enable encrypted DNS (DoH/DoT) for DNS privacy" | recommendations]
      else
        recommendations
      end

    recommendations =
      if not tracking_result.ad_blocker_active do
        [
          "Install a reputable ad/tracker blocker like uBlock Origin"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if tracking_result.tracker_blocking in [:none, :unknown] do
        ["Enable tracker blocking in browser settings" | recommendations]
      else
        recommendations
      end

    recommendations =
      if browser_result.score < 50.0 do
        [
          "Consider using a privacy-focused browser (Brave, Firefox, Librewolf)"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if browser_result.fingerprint_protection in [:none, :basic] do
        [
          "Enable stronger fingerprint protection in browser settings"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if extension_result.total_extension_count < 2 do
        [
          "Install additional privacy extensions for layered protection"
          | recommendations
        ]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  # =================================================================
  # Private: Session Data
  # =================================================================

  @spec fetch_session_data(session_id()) :: map()
  defp fetch_session_data(session_id) do
    case safe_storage_retrieve(session_id) do
      {:ok, data} when is_map(data) -> data
      _ -> %{}
    end
  end

  @spec safe_storage_retrieve(session_id()) :: {:ok, map()} | {:error, term()}
  defp safe_storage_retrieve(session_id) do
    if process_alive?(PrismaticTracking.Storage.Manager) do
      try do
        PrismaticTracking.Storage.Manager.retrieve({:session, session_id})
      catch
        :exit, _ -> {:error, :storage_unavailable}
      end
    else
      {:error, :storage_not_running}
    end
  end

  @spec process_alive?(atom()) :: boolean()
  defp process_alive?(name) do
    case Process.whereis(name) do
      nil -> false
      pid -> Process.alive?(pid)
    end
  end

  @spec count_data_sources(map()) :: integer()
  defp count_data_sources(session_data) do
    [:browser_data, :tracking_detection, :fingerprint_analysis, :cookie_analysis]
    |> Enum.count(&Map.has_key?(session_data, &1))
  end

  # =================================================================
  # Private: Utility
  # =================================================================

  @spec data_quality_label(float()) :: :excellent | :good | :fair | :poor | :insufficient
  defp data_quality_label(confidence) do
    cond do
      confidence >= 0.85 -> :excellent
      confidence >= 0.65 -> :good
      confidence >= 0.45 -> :fair
      confidence >= 0.25 -> :poor
      true -> :insufficient
    end
  end

  @spec score_to_protection_level(float()) :: protection_level()
  defp score_to_protection_level(score) do
    cond do
      score >= 90.0 -> :excellent
      score >= 75.0 -> :strong
      score >= 60.0 -> :good
      score >= 40.0 -> :moderate
      score >= 20.0 -> :low
      true -> :minimal
    end
  end

  @spec clamp(number(), number(), number()) :: float()
  defp clamp(value, min_val, max_val) do
    value
    |> max(min_val)
    |> min(max_val)
    |> Kernel.+(0.0)
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :tracking, :privacy, event],
      %{count: 1},
      metadata
    )
  end
end
