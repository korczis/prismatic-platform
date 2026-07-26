# credo:disable-for-this-file Credo.Check.Refactor.CyclomaticComplexity
# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: OSINT security risk calculator — domain complexity inherent to risk assessment algorithms.
defmodule PrismaticTracking.OSINTRisk.Calculator do
  @moduledoc """
  OSINT operational security risk calculator.

  Evaluates risks specific to intelligence gathering operations including
  attribution risk, operational exposure, behavioral pattern analysis,
  and identity correlation risk. Integrates with session data from the
  Storage.Manager and fingerprint analysis from the Collector subsystem.

  ## Risk Levels

  - `:low` - Minimal operational risk, safe for standard OSINT operations
  - `:medium` - Moderate risk, recommend additional precautions
  - `:high` - Significant risk, limit sensitive operations
  - `:critical` - Severe risk, abort sensitive operations immediately

  ## Risk Components

  1. **Attribution Risk** (30%) - Risk of being identified as the source
  2. **Operational Exposure** (25%) - Visibility of OSINT activities
  3. **Behavioral Pattern Risk** (25%) - Detectability of analysis patterns
  4. **Identity Correlation Risk** (20%) - Risk of identity linking

  ## Scoring Model

  Each component produces a score from 0.0 (no risk) to 100.0 (maximum risk).
  The overall risk score is a weighted combination. Confidence intervals
  (0.0 - 1.0) are attached to every component based on data availability.

  ## Integration

  The calculator consumes session data stored by `PrismaticTracking.Storage.Manager`
  and fingerprint analysis from `PrismaticTracking.Fingerprint.Collector`. When
  session data is available, scores reflect real signals. When unavailable,
  baseline scores are computed with reduced confidence.
  """

  require Logger

  @type session_id :: binary()
  @type risk_level :: :low | :medium | :high | :critical
  @type confidence :: float()
  @type analysis_result :: {:ok, map()} | {:error, term()}

  # Component weights (must sum to 1.0)
  @attribution_weight 0.30
  @exposure_weight 0.25
  @behavioral_weight 0.25
  @correlation_weight 0.20

  # Risk thresholds
  @critical_threshold 75.0
  @high_threshold 50.0
  @medium_threshold 25.0

  # Known high-risk OSINT target categories
  @high_risk_target_categories [
    :government,
    :military,
    :intelligence,
    :law_enforcement,
    :critical_infrastructure
  ]

  # Indicators of active counter-intelligence
  @counter_intelligence_indicators [
    :honeypot_detected,
    :canary_token_detected,
    :tracking_pixel_detected,
    :deception_content_detected,
    :geo_fence_detected
  ]

  # Known fingerprinting and tracking vectors
  @attribution_vectors [
    :ip_address,
    :browser_fingerprint,
    :tls_fingerprint,
    :http_headers,
    :dns_queries,
    :timing_analysis,
    :behavioral_biometrics,
    :webrtc_leak,
    :canvas_fingerprint,
    :font_enumeration
  ]

  # =====================================================================
  # Public API
  # =====================================================================

  @doc """
  Calculate comprehensive OSINT operational security risk.

  Evaluates all risk components and returns a detailed risk assessment
  with confidence intervals and actionable recommendations.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, assessment}` - Detailed risk assessment with recommendations
  - `{:error, reason}` - Error information if assessment fails

  ## Examples

      iex> {:ok, risk} = PrismaticTracking.OSINTRisk.Calculator.calculate_comprehensive_risk("session-123")
      iex> Map.has_key?(risk, :risk_level)
      true
      iex> risk.risk_score >= 0.0 and risk.risk_score <= 100.0
      true

  """
  @spec calculate_comprehensive_risk(session_id()) :: analysis_result()
  def calculate_comprehensive_risk(session_id) when is_binary(session_id) and session_id != "" do
    start_time = System.monotonic_time(:millisecond)

    session_data = fetch_session_data(session_id)

    attribution = do_calculate_attribution_risk(session_id, session_data)
    exposure = do_evaluate_operational_exposure(session_id, session_data)
    behavioral = do_analyze_behavioral_patterns(session_id, session_data)
    correlation = do_calculate_identity_correlation_risk(session_id, session_data)

    # Calculate weighted overall score
    risk_score =
      attribution.score * @attribution_weight +
        exposure.score * @exposure_weight +
        behavioral.score * @behavioral_weight +
        correlation.score * @correlation_weight

    clamped_score = clamp(risk_score, 0.0, 100.0)

    # Calculate overall confidence
    overall_confidence =
      attribution.confidence * @attribution_weight +
        exposure.confidence * @exposure_weight +
        behavioral.confidence * @behavioral_weight +
        correlation.confidence * @correlation_weight

    clamped_confidence = clamp(overall_confidence, 0.0, 1.0)

    risk_level = score_to_risk_level(clamped_score)
    duration = System.monotonic_time(:millisecond) - start_time
    data_points = count_data_points(session_data)

    recommendations =
      generate_recommendations(attribution, exposure, behavioral, correlation, risk_level)

    operational_guidance = generate_operational_guidance(clamped_score, risk_level, attribution)

    assessment = %{
      session_id: session_id,
      calculated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      risk_level: risk_level,
      risk_score: Float.round(clamped_score, 2),
      confidence: Float.round(clamped_confidence, 3),
      confidence_interval: confidence_interval(clamped_score, clamped_confidence),
      components: %{
        attribution_risk: attribution,
        operational_exposure: exposure,
        behavioral_pattern: behavioral,
        identity_correlation: correlation
      },
      recommendations: recommendations,
      operational_guidance: operational_guidance,
      metadata: %{
        calculation_duration_ms: duration,
        data_points_analyzed: data_points,
        data_quality: data_quality_label(clamped_confidence),
        weights: %{
          attribution: @attribution_weight,
          exposure: @exposure_weight,
          behavioral: @behavioral_weight,
          correlation: @correlation_weight
        }
      }
    }

    emit_telemetry(:comprehensive_risk_calculated, %{
      session_id: session_id,
      risk_level: risk_level,
      risk_score: clamped_score,
      confidence: clamped_confidence,
      duration_ms: duration
    })

    {:ok, assessment}
  end

  def calculate_comprehensive_risk(""), do: {:error, :empty_session_id}
  def calculate_comprehensive_risk(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Calculate attribution risk.

  Analyzes the risk of being identified as the source of OSINT activities
  based on IP protection, browser fingerprint uniqueness, TLS configuration,
  HTTP header leaks, DNS query patterns, and timing analysis.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - Attribution risk assessment with factors and confidence
  - `{:error, reason}` - Error information

  """
  @spec calculate_attribution_risk(session_id()) :: analysis_result()
  def calculate_attribution_risk(session_id) when is_binary(session_id) and session_id != "" do
    session_data = fetch_session_data(session_id)
    result = do_calculate_attribution_risk(session_id, session_data)
    {:ok, Map.put(result, :session_id, session_id)}
  end

  def calculate_attribution_risk(""), do: {:error, :empty_session_id}
  def calculate_attribution_risk(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Evaluate operational exposure.

  Assesses how visible OSINT activities are to targets or third parties
  based on request patterns, target sensitivity, counter-intelligence
  indicators, and network exposure.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - Operational exposure assessment
  - `{:error, reason}` - Error information

  """
  @spec evaluate_operational_exposure(session_id()) :: analysis_result()
  def evaluate_operational_exposure(session_id) when is_binary(session_id) and session_id != "" do
    session_data = fetch_session_data(session_id)
    result = do_evaluate_operational_exposure(session_id, session_data)
    {:ok, Map.put(result, :session_id, session_id)}
  end

  def evaluate_operational_exposure(""), do: {:error, :empty_session_id}
  def evaluate_operational_exposure(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Analyze behavioral patterns.

  Detects patterns in OSINT activities that could be fingerprinted
  by adversaries, including query timing, search patterns, navigation
  sequences, and interaction cadence.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - Behavioral pattern risk assessment
  - `{:error, reason}` - Error information

  """
  @spec analyze_behavioral_patterns(session_id()) :: analysis_result()
  def analyze_behavioral_patterns(session_id) when is_binary(session_id) and session_id != "" do
    session_data = fetch_session_data(session_id)
    result = do_analyze_behavioral_patterns(session_id, session_data)
    {:ok, Map.put(result, :session_id, session_id)}
  end

  def analyze_behavioral_patterns(""), do: {:error, :empty_session_id}
  def analyze_behavioral_patterns(_session_id), do: {:error, :invalid_session_id}

  @doc """
  Calculate identity correlation risk.

  Evaluates the risk of OSINT activities being linked to real identity
  through cross-platform correlation, session persistence, metadata leaks,
  and social graph analysis.

  ## Parameters

  - `session_id` - The analysis session identifier

  ## Returns

  - `{:ok, result}` - Identity correlation risk assessment
  - `{:error, reason}` - Error information

  """
  @spec calculate_identity_correlation_risk(session_id()) :: analysis_result()
  def calculate_identity_correlation_risk(session_id)
      when is_binary(session_id) and session_id != "" do
    session_data = fetch_session_data(session_id)
    result = do_calculate_identity_correlation_risk(session_id, session_data)
    {:ok, Map.put(result, :session_id, session_id)}
  end

  def calculate_identity_correlation_risk(""), do: {:error, :empty_session_id}
  def calculate_identity_correlation_risk(_session_id), do: {:error, :invalid_session_id}

  # =====================================================================
  # Attribution Risk Assessment
  # =====================================================================

  @spec do_calculate_attribution_risk(session_id(), map()) :: map()
  defp do_calculate_attribution_risk(_session_id, session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    fingerprint_data = Map.get(session_data, :fingerprint_analysis, %{})
    privacy_data = Map.get(session_data, :privacy_assessment, %{})

    factors = []

    # Factor 1: IP Address Protection
    {ip_score, factors} = assess_ip_attribution(browser_data, factors)

    # Factor 2: Browser Fingerprint Uniqueness
    {fp_score, factors} = assess_fingerprint_attribution(fingerprint_data, factors)

    # Factor 3: TLS/HTTP Header Exposure
    {header_score, factors} = assess_header_attribution(browser_data, factors)

    # Factor 4: DNS Query Exposure
    {dns_score, factors} = assess_dns_attribution(browser_data, factors)

    # Factor 5: Timing Analysis Vulnerability
    {timing_score, factors} = assess_timing_attribution(session_data, factors)

    # Factor 6: WebRTC Leak Risk
    {webrtc_score, factors} = assess_webrtc_attribution(browser_data, factors)

    # Weighted combination of attribution sub-factors
    score =
      ip_score * 0.25 +
        fp_score * 0.20 +
        header_score * 0.15 +
        dns_score * 0.15 +
        timing_score * 0.10 +
        webrtc_score * 0.15

    clamped = clamp(score, 0.0, 100.0)

    # Privacy score bonus (if privacy protections detected)
    privacy_bonus = calculate_privacy_bonus(privacy_data)
    final_score = clamp(clamped - privacy_bonus, 0.0, 100.0)

    # Calculate confidence based on available signals
    signal_count = count_attribution_signals(browser_data, fingerprint_data)
    confidence = signal_confidence(signal_count, length(@attribution_vectors))

    %{
      score: Float.round(final_score, 2),
      level: score_to_risk_level(final_score),
      confidence: confidence,
      factors: Enum.reverse(factors),
      active_vectors: identify_active_vectors(browser_data, fingerprint_data),
      mitigations_detected: identify_mitigations(browser_data, privacy_data)
    }
  end

  @spec assess_ip_attribution(map(), [map()]) :: {float(), [map()]}
  defp assess_ip_attribution(browser_data, factors) do
    vpn_detected = Map.get(browser_data, :vpn_detected, false) == true
    proxy_detected = Map.get(browser_data, :proxy_detected, false) == true
    ip_type = Map.get(browser_data, :ip_type, :unknown)
    tor_detected = Map.get(browser_data, :tor_detected, false) == true

    {score, description} =
      cond do
        tor_detected ->
          {10.0, "Tor network detected - strong IP anonymization"}

        vpn_detected and proxy_detected ->
          {20.0, "VPN + proxy layering detected - good IP protection"}

        vpn_detected ->
          {30.0, "VPN detected - moderate IP protection"}

        proxy_detected ->
          {40.0, "Proxy detected - basic IP protection"}

        ip_type == :datacenter ->
          {55.0, "Datacenter IP without VPN - moderate attribution risk"}

        ip_type == :residential ->
          {70.0, "Residential IP without VPN - high attribution risk"}

        ip_type == :mobile ->
          {60.0, "Mobile network IP - moderate attribution risk (CGNAT provides some cover)"}

        true ->
          {50.0, "IP protection status unknown - assuming moderate risk"}
      end

    factor = %{
      name: :ip_protection,
      category: :attribution,
      score: score,
      description: description,
      confidence: if(Map.has_key?(browser_data, :ip_type) or vpn_detected, do: 0.85, else: 0.3)
    }

    {score, [factor | factors]}
  end

  @spec assess_fingerprint_attribution(map(), [map()]) :: {float(), [map()]}
  defp assess_fingerprint_attribution(fingerprint_data, factors) do
    uniqueness_score = Map.get(fingerprint_data, :uniqueness_score, nil)
    anonymity_set = Map.get(fingerprint_data, :anonymity_set_size, nil)
    canvas_blocked = Map.get(fingerprint_data, :canvas_blocked, false)
    webgl_blocked = Map.get(fingerprint_data, :webgl_blocked, false)

    {score, description} =
      cond do
        is_nil(uniqueness_score) ->
          {50.0, "No fingerprint data available - assuming moderate risk"}

        uniqueness_score >= 0.8 ->
          set_str = if anonymity_set, do: " (anonymity set: #{anonymity_set})", else: ""
          {85.0, "Highly unique browser fingerprint#{set_str} - very high attribution risk"}

        uniqueness_score >= 0.5 ->
          {60.0, "Moderately unique fingerprint - significant attribution risk"}

        uniqueness_score >= 0.2 ->
          {35.0, "Low uniqueness fingerprint - moderate attribution risk"}

        true ->
          {15.0, "Common browser configuration - low fingerprint attribution risk"}
      end

    # Reduce score if fingerprinting vectors are blocked
    mitigation = (if canvas_blocked, do: 5.0, else: 0.0) + if webgl_blocked, do: 5.0, else: 0.0
    adjusted_score = max(score - mitigation, 0.0)

    has_fp_data = not is_nil(uniqueness_score)

    factor = %{
      name: :browser_fingerprint,
      category: :attribution,
      score: adjusted_score,
      description: description,
      confidence: if(has_fp_data, do: 0.9, else: 0.2)
    }

    {adjusted_score, [factor | factors]}
  end

  @spec assess_header_attribution(map(), [map()]) :: {float(), [map()]}
  defp assess_header_attribution(browser_data, factors) do
    headers = Map.get(browser_data, :headers, %{})
    user_agent = Map.get(browser_data, :user_agent, "")

    leaky_headers =
      if is_map(headers) do
        Enum.count(headers, fn {key, _val} ->
          downcased = String.downcase(to_string(key))

          String.contains?(downcased, "x-forwarded") or
            String.contains?(downcased, "x-real-ip") or
            String.contains?(downcased, "x-client") or
            String.contains?(downcased, "x-originating") or
            String.contains?(downcased, "client-ip")
        end)
      else
        0
      end

    ua_detailed = String.length(user_agent) > 100

    header_score = min(leaky_headers * 15.0, 60.0)
    ua_score = if ua_detailed, do: 15.0, else: 5.0
    score = clamp(header_score + ua_score, 0.0, 100.0)

    description =
      cond do
        leaky_headers > 2 ->
          "Multiple leaky HTTP headers detected (#{leaky_headers}) - high attribution risk"

        leaky_headers > 0 ->
          "Some leaky HTTP headers detected (#{leaky_headers}) - moderate attribution risk"

        ua_detailed ->
          "Detailed user agent string - minor attribution risk"

        true ->
          "Clean HTTP headers - low attribution risk"
      end

    has_header_data = is_map(headers) and map_size(headers) > 0

    factor = %{
      name: :http_headers,
      category: :attribution,
      score: score,
      description: description,
      confidence: if(has_header_data, do: 0.85, else: 0.25)
    }

    {score, [factor | factors]}
  end

  @spec assess_dns_attribution(map(), [map()]) :: {float(), [map()]}
  defp assess_dns_attribution(browser_data, factors) do
    secure_dns = Map.get(browser_data, :secure_dns, false) == true
    doh_enabled = Map.get(browser_data, :doh_enabled, false) == true
    dns_leak = Map.get(browser_data, :dns_leak, false) == true
    dns_servers = Map.get(browser_data, :dns_servers, [])

    {score, description} =
      cond do
        dns_leak ->
          {80.0, "DNS leak detected - DNS queries expose OSINT targets"}

        not secure_dns and not doh_enabled ->
          isp_dns = dns_servers == [] or Enum.any?(dns_servers, &(not private_dns?(&1)))
          if isp_dns do
            {60.0, "Unencrypted DNS via ISP resolvers - queries visible to ISP"}
          else
            {40.0, "Unencrypted DNS but using privacy resolvers"}
          end

        secure_dns or doh_enabled ->
          {15.0, "Encrypted DNS detected - DNS queries protected"}

        true ->
          {45.0, "DNS protection status unknown - assuming moderate risk"}
      end

    has_dns_data = Map.has_key?(browser_data, :secure_dns) or
                     Map.has_key?(browser_data, :doh_enabled) or
                     Map.has_key?(browser_data, :dns_leak)

    factor = %{
      name: :dns_exposure,
      category: :attribution,
      score: score,
      description: description,
      confidence: if(has_dns_data, do: 0.8, else: 0.25)
    }

    {score, [factor | factors]}
  end

  @spec assess_timing_attribution(map(), [map()]) :: {float(), [map()]}
  defp assess_timing_attribution(session_data, factors) do
    # Timing analysis: evaluate if request patterns reveal timezone or location
    browser_data = Map.get(session_data, :browser_data, %{})
    timezone = Map.get(browser_data, :timezone, nil)
    language = Map.get(browser_data, :language, nil)

    locale_signals =
      (if timezone, do: 1, else: 0) +
        if language, do: 1, else: 0

    score = locale_signals * 20.0 + 10.0

    description =
      case locale_signals do
        2 -> "Timezone (#{timezone}) and language (#{language}) expose geographic region"
        1 -> "Some locale signals detected - partial geographic exposure"
        _ -> "Minimal locale signals - low timing attribution risk"
      end

    factor = %{
      name: :timing_analysis,
      category: :attribution,
      score: score,
      description: description,
      confidence: if(locale_signals > 0, do: 0.7, else: 0.2)
    }

    {score, [factor | factors]}
  end

  @spec assess_webrtc_attribution(map(), [map()]) :: {float(), [map()]}
  defp assess_webrtc_attribution(browser_data, factors) do
    webrtc_leak = Map.get(browser_data, :webrtc_leak, false) == true
    webrtc_disabled = Map.get(browser_data, :webrtc_disabled, false) == true

    {score, description} =
      cond do
        webrtc_leak ->
          {90.0, "WebRTC IP leak detected - real IP exposed despite VPN/proxy"}

        webrtc_disabled ->
          {5.0, "WebRTC disabled - no IP leak risk from WebRTC"}

        true ->
          {40.0, "WebRTC status unknown - potential IP leak vector"}
      end

    has_data = Map.has_key?(browser_data, :webrtc_leak) or
                 Map.has_key?(browser_data, :webrtc_disabled)

    factor = %{
      name: :webrtc_leak,
      category: :attribution,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.9, else: 0.2)
    }

    {score, [factor | factors]}
  end

  # =====================================================================
  # Operational Exposure Assessment
  # =====================================================================

  @spec do_evaluate_operational_exposure(session_id(), map()) :: map()
  defp do_evaluate_operational_exposure(_session_id, session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    tracking_data = Map.get(session_data, :tracking_detection, %{})
    osint_context = Map.get(session_data, :osint_context, %{})

    factors = []

    # Factor 1: Target Sensitivity
    {target_score, factors} = assess_target_sensitivity(osint_context, factors)

    # Factor 2: Counter-Intelligence Detection
    {ci_score, factors} = assess_counter_intelligence(osint_context, factors)

    # Factor 3: Request Pattern Visibility
    {pattern_score, factors} = assess_request_pattern_visibility(session_data, factors)

    # Factor 4: Third-Party Tracker Exposure
    {tracker_score, factors} = assess_tracker_exposure(tracking_data, factors)

    # Factor 5: Session Persistence Risk
    {session_score, factors} = assess_session_persistence(browser_data, factors)

    score =
      target_score * 0.25 +
        ci_score * 0.25 +
        pattern_score * 0.20 +
        tracker_score * 0.15 +
        session_score * 0.15

    clamped = clamp(score, 0.0, 100.0)

    has_osint_context = map_size(osint_context) > 0
    has_tracking = map_size(tracking_data) > 0
    signal_count = (if has_osint_context, do: 2, else: 0) + if has_tracking, do: 2, else: 0
    confidence = signal_confidence(signal_count, 5)

    %{
      score: Float.round(clamped, 2),
      level: score_to_risk_level(clamped),
      confidence: confidence,
      factors: Enum.reverse(factors),
      exposure_points: identify_exposure_points(session_data)
    }
  end

  @spec assess_target_sensitivity(map(), [map()]) :: {float(), [map()]}
  defp assess_target_sensitivity(osint_context, factors) do
    target_category = Map.get(osint_context, :target_category, :unknown)
    target_awareness = Map.get(osint_context, :target_awareness, :unknown)

    category_score =
      if target_category in @high_risk_target_categories do
        70.0
      else
        case target_category do
          :corporate -> 40.0
          :individual -> 30.0
          :public_figure -> 50.0
          :organization -> 35.0
          _ -> 25.0
        end
      end

    awareness_bonus =
      case target_awareness do
        :counter_intel_capable -> 25.0
        :security_aware -> 15.0
        :tech_savvy -> 10.0
        _ -> 0.0
      end

    score = clamp(category_score + awareness_bonus, 0.0, 100.0)

    description =
      if target_category in @high_risk_target_categories do
        "High-risk target category (#{target_category}) - elevated operational exposure"
      else
        "Target category: #{target_category} - #{score_to_risk_level(score)} exposure risk"
      end

    factor = %{
      name: :target_sensitivity,
      category: :exposure,
      score: score,
      description: description,
      confidence: if(target_category != :unknown, do: 0.8, else: 0.2)
    }

    {score, [factor | factors]}
  end

  @spec assess_counter_intelligence(map(), [map()]) :: {float(), [map()]}
  defp assess_counter_intelligence(osint_context, factors) do
    detected_indicators =
      @counter_intelligence_indicators
      |> Enum.filter(fn indicator ->
        Map.get(osint_context, indicator, false) == true
      end)

    indicator_count = length(detected_indicators)

    {score, description} =
      cond do
        indicator_count >= 3 ->
          {95.0, "Multiple counter-intelligence indicators detected (#{indicator_count}) - ABORT RECOMMENDED"}

        indicator_count == 2 ->
          {75.0, "Counter-intelligence indicators detected: #{inspect(detected_indicators)}"}

        indicator_count == 1 ->
          {55.0, "Counter-intelligence indicator detected: #{inspect(hd(detected_indicators))}"}

        true ->
          {15.0, "No counter-intelligence indicators detected"}
      end

    factor = %{
      name: :counter_intelligence,
      category: :exposure,
      score: score,
      description: description,
      confidence: if(map_size(osint_context) > 0, do: 0.75, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_request_pattern_visibility(map(), [map()]) :: {float(), [map()]}
  defp assess_request_pattern_visibility(session_data, factors) do
    osint_context = Map.get(session_data, :osint_context, %{})
    request_count = Map.get(osint_context, :request_count, 0)
    request_rate = Map.get(osint_context, :requests_per_minute, 0.0)
    unique_targets = Map.get(osint_context, :unique_targets, 0)

    {score, description} =
      cond do
        request_rate > 60 ->
          {90.0, "Very high request rate (#{request_rate}/min) - easily detectable as automated"}

        request_rate > 20 ->
          {65.0, "Elevated request rate (#{request_rate}/min) - may trigger rate limiting"}

        request_count > 100 and unique_targets > 50 ->
          {55.0, "High request volume across many targets - broad pattern visible"}

        request_count > 50 ->
          {40.0, "Moderate request volume - some pattern visibility"}

        request_count > 0 ->
          {20.0, "Low request volume - minimal pattern visibility"}

        true ->
          {10.0, "No request data available - minimal exposure assumed"}
      end

    has_data = request_count > 0 or request_rate > 0

    factor = %{
      name: :request_patterns,
      category: :exposure,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.85, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_tracker_exposure(map(), [map()]) :: {float(), [map()]}
  defp assess_tracker_exposure(tracking_data, factors) do
    detected_trackers = Map.get(tracking_data, :detected_trackers, [])
    blocked_trackers = Map.get(tracking_data, :blocked_trackers, [])
    tracker_count = length(detected_trackers)
    blocked_count = length(blocked_trackers)

    {score, description} =
      cond do
        tracker_count > 10 ->
          {80.0, "#{tracker_count} active trackers detected - high third-party exposure"}

        tracker_count > 5 ->
          {60.0, "#{tracker_count} active trackers detected - moderate third-party exposure"}

        tracker_count > 0 and blocked_count > 0 ->
          ratio = blocked_count / max(tracker_count + blocked_count, 1)
          base = 40.0 - ratio * 25.0
          {max(base, 10.0), "#{tracker_count} active trackers, #{blocked_count} blocked - partial protection"}

        tracker_count > 0 ->
          {45.0, "#{tracker_count} active trackers, none blocked - unprotected"}

        blocked_count > 0 ->
          {10.0, "All detected trackers blocked (#{blocked_count}) - good protection"}

        true ->
          {20.0, "No tracker data available"}
      end

    has_data = tracker_count > 0 or blocked_count > 0

    factor = %{
      name: :tracker_exposure,
      category: :exposure,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.8, else: 0.2)
    }

    {score, [factor | factors]}
  end

  @spec assess_session_persistence(map(), [map()]) :: {float(), [map()]}
  defp assess_session_persistence(browser_data, factors) do
    cookie_policy = Map.get(browser_data, :cookie_policy, :standard)
    storage_enabled = Map.get(browser_data, :local_storage_enabled, true)
    private_browsing = Map.get(browser_data, :private_browsing, false) == true

    base_score =
      case cookie_policy do
        :block_all -> 10.0
        :block_third_party -> 25.0
        :strict -> 30.0
        _ -> 50.0
      end

    storage_penalty = if storage_enabled and not private_browsing, do: 15.0, else: 0.0
    private_bonus = if private_browsing, do: -20.0, else: 0.0

    score = clamp(base_score + storage_penalty + private_bonus, 0.0, 100.0)

    description =
      cond do
        private_browsing and cookie_policy == :block_all ->
          "Private browsing with all cookies blocked - minimal session persistence"

        private_browsing ->
          "Private browsing mode - reduced session persistence"

        cookie_policy in [:block_all, :block_third_party] ->
          "Restrictive cookie policy - moderate session persistence"

        true ->
          "Standard browser configuration - full session persistence risk"
      end

    has_data = Map.has_key?(browser_data, :cookie_policy) or
                 Map.has_key?(browser_data, :private_browsing)

    factor = %{
      name: :session_persistence,
      category: :exposure,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.75, else: 0.2)
    }

    {score, [factor | factors]}
  end

  # =====================================================================
  # Behavioral Pattern Risk Assessment
  # =====================================================================

  @spec do_analyze_behavioral_patterns(session_id(), map()) :: map()
  defp do_analyze_behavioral_patterns(_session_id, session_data) do
    fingerprint_data = Map.get(session_data, :fingerprint_analysis, %{})
    behavioral_data = extract_behavioral_data(fingerprint_data)
    osint_context = Map.get(session_data, :osint_context, %{})

    factors = []

    # Factor 1: Mouse/Input Pattern Uniqueness
    {input_score, factors} = assess_input_pattern_uniqueness(behavioral_data, factors)

    # Factor 2: Navigation Pattern Predictability
    {nav_score, factors} = assess_navigation_patterns(osint_context, factors)

    # Factor 3: Temporal Pattern Regularity
    {temporal_score, factors} = assess_temporal_patterns(osint_context, factors)

    # Factor 4: Query Pattern Fingerprinting
    {query_score, factors} = assess_query_patterns(osint_context, factors)

    # Factor 5: Spoofing Detection
    {spoof_score, factors} = assess_spoofing_indicators(behavioral_data, factors)

    score =
      input_score * 0.20 +
        nav_score * 0.25 +
        temporal_score * 0.25 +
        query_score * 0.20 +
        spoof_score * 0.10

    clamped = clamp(score, 0.0, 100.0)

    has_behavioral = map_size(behavioral_data) > 0
    has_osint = map_size(osint_context) > 0
    signal_count = (if has_behavioral, do: 2, else: 0) + if has_osint, do: 3, else: 0
    confidence = signal_confidence(signal_count, 5)

    detected_patterns = identify_detected_patterns(osint_context, behavioral_data)

    %{
      score: Float.round(clamped, 2),
      level: score_to_risk_level(clamped),
      confidence: confidence,
      factors: Enum.reverse(factors),
      detected_patterns: detected_patterns,
      mitigation_suggestions: identify_behavioral_mitigations(detected_patterns)
    }
  end

  @spec identify_behavioral_mitigations([String.t()]) :: [String.t()]
  defp identify_behavioral_mitigations(detected_patterns) do
    base = ["Vary browsing patterns to reduce behavioral fingerprinting risk"]

    Enum.reduce(detected_patterns, base, fn pattern, acc ->
      cond do
        String.contains?(pattern, "navigation") ->
          ["Randomize navigation order and timing" | acc]

        String.contains?(pattern, "schedule") ->
          ["Avoid predictable, regularly-scheduled access patterns" | acc]

        String.contains?(pattern, "queries") ->
          ["Space out repeated queries over time" | acc]

        String.contains?(pattern, "entropy") ->
          ["Use privacy-focused browser settings to reduce behavioral entropy" | acc]

        true ->
          acc
      end
    end)
    |> Enum.uniq()
  end

  @spec assess_input_pattern_uniqueness(map(), [map()]) :: {float(), [map()]}
  defp assess_input_pattern_uniqueness(behavioral_data, factors) do
    entropy = Map.get(behavioral_data, :entropy_bits, nil)
    _interaction_score = Map.get(behavioral_data, :interaction_score, nil)

    {score, description} =
      cond do
        is_nil(entropy) ->
          {30.0, "No behavioral data available - assuming moderate input uniqueness"}

        entropy > 3.0 ->
          {70.0, "High behavioral entropy (#{Float.round(entropy, 1)} bits) - distinctive input patterns"}

        entropy > 1.5 ->
          {45.0, "Moderate behavioral entropy - somewhat distinctive patterns"}

        true ->
          {20.0, "Low behavioral entropy - common input patterns"}
      end

    factor = %{
      name: :input_uniqueness,
      category: :behavioral,
      score: score,
      description: description,
      confidence: if(not is_nil(entropy), do: 0.75, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_navigation_patterns(map(), [map()]) :: {float(), [map()]}
  defp assess_navigation_patterns(osint_context, factors) do
    nav_sequence = Map.get(osint_context, :navigation_sequence, [])
    nav_depth = Map.get(osint_context, :max_navigation_depth, 0)
    revisit_count = Map.get(osint_context, :page_revisit_count, 0)

    sequence_length = length(nav_sequence)

    {score, description} =
      cond do
        sequence_length > 50 and revisit_count < 3 ->
          {75.0, "Systematic navigation pattern (#{sequence_length} pages, few revisits) - analyst-like behavior"}

        sequence_length > 20 and nav_depth > 5 ->
          {55.0, "Deep systematic browsing detected - moderately distinctive"}

        sequence_length > 20 ->
          {40.0, "Extended browsing session - some pattern visibility"}

        sequence_length > 0 ->
          {25.0, "Short navigation sequence - low pattern risk"}

        true ->
          {20.0, "No navigation data - assuming low risk"}
      end

    factor = %{
      name: :navigation_patterns,
      category: :behavioral,
      score: score,
      description: description,
      confidence: if(sequence_length > 0, do: 0.8, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_temporal_patterns(map(), [map()]) :: {float(), [map()]}
  defp assess_temporal_patterns(osint_context, factors) do
    session_duration_min = Map.get(osint_context, :session_duration_minutes, 0)
    active_hours = Map.get(osint_context, :active_hours, [])
    regular_schedule = Map.get(osint_context, :regular_schedule_detected, false)

    {score, description} =
      cond do
        regular_schedule ->
          {70.0, "Regular temporal schedule detected - predictable OSINT activity windows"}

        session_duration_min > 240 ->
          {55.0, "Extended session (#{session_duration_min} min) - prolonged exposure window"}

        length(active_hours) <= 2 and active_hours != [] ->
          {50.0, "Concentrated activity window (#{inspect(active_hours)}) - temporal fingerprint"}

        session_duration_min > 60 ->
          {35.0, "Moderate session duration - some temporal pattern"}

        true ->
          {15.0, "Short or no temporal pattern data - low risk"}
      end

    has_data = session_duration_min > 0 or active_hours != []

    factor = %{
      name: :temporal_patterns,
      category: :behavioral,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.7, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_query_patterns(map(), [map()]) :: {float(), [map()]}
  defp assess_query_patterns(osint_context, factors) do
    query_types = Map.get(osint_context, :query_types, [])
    query_specificity = Map.get(osint_context, :query_specificity, :unknown)
    repeated_queries = Map.get(osint_context, :repeated_query_count, 0)

    type_count = length(Enum.uniq(query_types))

    {score, description} =
      cond do
        query_specificity == :highly_targeted and type_count > 3 ->
          {80.0, "Highly targeted multi-vector queries - strong analyst fingerprint"}

        query_specificity == :highly_targeted ->
          {60.0, "Targeted query patterns - may indicate focused intelligence gathering"}

        repeated_queries > 10 ->
          {55.0, "Many repeated queries (#{repeated_queries}) - persistent interest pattern"}

        type_count > 5 ->
          {45.0, "Diverse query types (#{type_count}) - broad collection pattern"}

        type_count > 0 ->
          {25.0, "Limited query variety - low fingerprinting risk"}

        true ->
          {15.0, "No query pattern data available"}
      end

    has_data = type_count > 0 or repeated_queries > 0

    factor = %{
      name: :query_patterns,
      category: :behavioral,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.75, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_spoofing_indicators(map(), [map()]) :: {float(), [map()]}
  defp assess_spoofing_indicators(behavioral_data, factors) do
    # Check for spoofing - either automated behavior or deliberate obfuscation
    typing_patterns = Map.get(behavioral_data, :typing_patterns, %{})
    mouse_patterns = Map.get(behavioral_data, :mouse_patterns, [])
    rhythm_variance = Map.get(typing_patterns, :rhythm_variance, nil)

    is_automated =
      cond do
        # Perfect timing = likely automation
        rhythm_variance == 0 and is_list(mouse_patterns) and length(mouse_patterns) > 5 ->
          true

        # Impossibly fast typing
        is_number(Map.get(typing_patterns, :typing_speed_wpm)) and
          Map.get(typing_patterns, :typing_speed_wpm) > 300 ->
          true

        true ->
          false
      end

    {score, description} =
      if is_automated do
        {80.0, "Automated behavior detected - may attract counter-intelligence attention"}
      else
        if map_size(behavioral_data) > 0 do
          {15.0, "Natural behavioral patterns - no spoofing indicators"}
        else
          {25.0, "No behavioral data to assess spoofing"}
        end
      end

    factor = %{
      name: :spoofing_detection,
      category: :behavioral,
      score: score,
      description: description,
      confidence: if(map_size(behavioral_data) > 0, do: 0.7, else: 0.15)
    }

    {score, [factor | factors]}
  end

  # =====================================================================
  # Identity Correlation Risk Assessment
  # =====================================================================

  @spec do_calculate_identity_correlation_risk(session_id(), map()) :: map()
  defp do_calculate_identity_correlation_risk(_session_id, session_data) do
    browser_data = Map.get(session_data, :browser_data, %{})
    fingerprint_data = Map.get(session_data, :fingerprint_analysis, %{})
    osint_context = Map.get(session_data, :osint_context, %{})

    factors = []

    # Factor 1: Cross-Platform Correlation Risk
    {cross_platform_score, factors} = assess_cross_platform_risk(browser_data, factors)

    # Factor 2: Account Linkage Risk
    {account_score, factors} = assess_account_linkage(osint_context, factors)

    # Factor 3: Metadata Leakage
    {metadata_score, factors} = assess_metadata_leakage(browser_data, factors)

    # Factor 4: Social Graph Exposure
    {social_score, factors} = assess_social_graph_exposure(osint_context, factors)

    # Factor 5: Historical Correlation
    {history_score, factors} = assess_historical_correlation(fingerprint_data, factors)

    score =
      cross_platform_score * 0.25 +
        account_score * 0.25 +
        metadata_score * 0.20 +
        social_score * 0.15 +
        history_score * 0.15

    clamped = clamp(score, 0.0, 100.0)

    has_browser = map_size(browser_data) > 0
    has_osint = map_size(osint_context) > 0
    signal_count = (if has_browser, do: 2, else: 0) + if has_osint, do: 2, else: 0
    confidence = signal_confidence(signal_count, 5)

    %{
      score: Float.round(clamped, 2),
      level: score_to_risk_level(clamped),
      confidence: confidence,
      factors: Enum.reverse(factors),
      correlation_vectors: identify_correlation_vectors(session_data)
    }
  end

  @spec assess_cross_platform_risk(map(), [map()]) :: {float(), [map()]}
  defp assess_cross_platform_risk(browser_data, factors) do
    logged_in_services = Map.get(browser_data, :logged_in_services, [])
    third_party_cookies = Map.get(browser_data, :third_party_cookies_enabled, true)
    cross_site_tracking = Map.get(browser_data, :cross_site_tracking_enabled, true)

    service_count = length(logged_in_services)

    base_score =
      cond do
        service_count > 5 ->
          75.0

        service_count > 2 ->
          55.0

        service_count > 0 ->
          35.0

        true ->
          15.0
      end

    cookie_bonus = if third_party_cookies, do: 10.0, else: 0.0
    tracking_bonus = if cross_site_tracking, do: 10.0, else: 0.0

    score = clamp(base_score + cookie_bonus + tracking_bonus, 0.0, 100.0)

    description =
      if service_count > 0 do
        "#{service_count} logged-in services detected - cross-platform correlation possible"
      else
        "No logged-in services detected - limited cross-platform risk"
      end

    has_data = service_count > 0 or Map.has_key?(browser_data, :third_party_cookies_enabled)

    factor = %{
      name: :cross_platform_correlation,
      category: :correlation,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.8, else: 0.2)
    }

    {score, [factor | factors]}
  end

  @spec assess_account_linkage(map(), [map()]) :: {float(), [map()]}
  defp assess_account_linkage(osint_context, factors) do
    accounts_used = Map.get(osint_context, :accounts_used, [])
    shared_identifiers = Map.get(osint_context, :shared_identifiers, [])
    separate_identities = Map.get(osint_context, :separate_identities, false)

    account_count = length(accounts_used)
    shared_count = length(shared_identifiers)

    {score, description} =
      cond do
        shared_count > 0 ->
          {80.0, "Shared identifiers across accounts (#{shared_count}) - high correlation risk"}

        account_count > 3 and not separate_identities ->
          {60.0, "Multiple accounts without identity separation - moderate correlation risk"}

        account_count > 0 and separate_identities ->
          {25.0, "Accounts with separate identities - controlled correlation risk"}

        account_count > 0 ->
          {45.0, "Accounts without confirmed identity separation"}

        true ->
          {15.0, "No account usage data - low correlation risk assumed"}
      end

    factor = %{
      name: :account_linkage,
      category: :correlation,
      score: score,
      description: description,
      confidence: if(account_count > 0, do: 0.8, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_metadata_leakage(map(), [map()]) :: {float(), [map()]}
  defp assess_metadata_leakage(browser_data, factors) do
    timezone = Map.get(browser_data, :timezone, nil)
    language = Map.get(browser_data, :language, nil)
    screen_resolution = Map.get(browser_data, :screen_resolution, nil)
    installed_fonts = Map.get(browser_data, :installed_fonts, nil)
    platform = Map.get(browser_data, :platform, nil)

    metadata_signals =
      [timezone, language, screen_resolution, installed_fonts, platform]
      |> Enum.count(&(not is_nil(&1)))

    score = min(metadata_signals * 12.0 + 10.0, 80.0)

    description =
      case metadata_signals do
        n when n >= 4 ->
          "Rich metadata profile (#{n} signals) - high correlation potential"

        n when n >= 2 ->
          "Moderate metadata profile (#{n} signals) - some correlation potential"

        _ ->
          "Minimal metadata - low correlation potential"
      end

    factor = %{
      name: :metadata_leakage,
      category: :correlation,
      score: score,
      description: description,
      confidence: if(metadata_signals > 0, do: 0.8, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_social_graph_exposure(map(), [map()]) :: {float(), [map()]}
  defp assess_social_graph_exposure(osint_context, factors) do
    targets_researched = Map.get(osint_context, :targets_researched, [])
    social_connections_visible = Map.get(osint_context, :social_connections_visible, false)
    professional_network_exposed = Map.get(osint_context, :professional_network_exposed, false)

    target_count = length(targets_researched)

    base_score =
      cond do
        target_count > 20 -> 60.0
        target_count > 10 -> 45.0
        target_count > 5 -> 30.0
        target_count > 0 -> 20.0
        true -> 10.0
      end

    social_bonus = if social_connections_visible, do: 20.0, else: 0.0
    professional_bonus = if professional_network_exposed, do: 15.0, else: 0.0

    score = clamp(base_score + social_bonus + professional_bonus, 0.0, 100.0)

    description =
      cond do
        social_connections_visible or professional_network_exposed ->
          "Social/professional graph exposed - high deanonymization risk"

        target_count > 10 ->
          "Extensive target research (#{target_count}) - interest pattern visible"

        true ->
          "Limited social graph exposure"
      end

    has_data = target_count > 0 or social_connections_visible

    factor = %{
      name: :social_graph_exposure,
      category: :correlation,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.7, else: 0.15)
    }

    {score, [factor | factors]}
  end

  @spec assess_historical_correlation(map(), [map()]) :: {float(), [map()]}
  defp assess_historical_correlation(fingerprint_data, factors) do
    uniqueness = Map.get(fingerprint_data, :uniqueness_score, nil)
    anonymity_set = Map.get(fingerprint_data, :anonymity_set_size, nil)

    {score, description} =
      cond do
        not is_nil(anonymity_set) and anonymity_set <= 10 ->
          {85.0, "Very small anonymity set (#{anonymity_set}) - historical correlation likely"}

        not is_nil(anonymity_set) and anonymity_set <= 100 ->
          {60.0, "Small anonymity set (#{anonymity_set}) - historical correlation possible"}

        not is_nil(uniqueness) and uniqueness >= 0.7 ->
          {55.0, "High fingerprint uniqueness - sessions may be linkable"}

        not is_nil(uniqueness) and uniqueness >= 0.4 ->
          {35.0, "Moderate fingerprint uniqueness - limited cross-session linkage"}

        not is_nil(uniqueness) ->
          {15.0, "Low fingerprint uniqueness - cross-session linkage unlikely"}

        true ->
          {30.0, "No fingerprint data - assuming moderate historical risk"}
      end

    has_data = not is_nil(uniqueness) or not is_nil(anonymity_set)

    factor = %{
      name: :historical_correlation,
      category: :correlation,
      score: score,
      description: description,
      confidence: if(has_data, do: 0.85, else: 0.15)
    }

    {score, [factor | factors]}
  end

  # =====================================================================
  # Helpers: Session Data & Storage
  # =====================================================================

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

  # =====================================================================
  # Helpers: Privacy & Mitigation
  # =====================================================================

  @spec calculate_privacy_bonus(map()) :: float()
  defp calculate_privacy_bonus(privacy_data) when is_map(privacy_data) do
    overall_score = Map.get(privacy_data, :overall_score, nil)

    case overall_score do
      score when is_number(score) and score >= 80.0 -> 15.0
      score when is_number(score) and score >= 60.0 -> 10.0
      score when is_number(score) and score >= 40.0 -> 5.0
      _ -> 0.0
    end
  end

  defp calculate_privacy_bonus(_), do: 0.0

  @spec identify_mitigations(map(), map()) :: [String.t()]
  defp identify_mitigations(browser_data, privacy_data) do
    mitigations = []

    mitigations =
      if Map.get(browser_data, :vpn_detected, false) == true do
        ["VPN active" | mitigations]
      else
        mitigations
      end

    mitigations =
      if Map.get(browser_data, :tor_detected, false) == true do
        ["Tor network active" | mitigations]
      else
        mitigations
      end

    mitigations =
      if Map.get(browser_data, :private_browsing, false) == true do
        ["Private browsing mode" | mitigations]
      else
        mitigations
      end

    mitigations =
      if Map.get(browser_data, :doh_enabled, false) == true or
           Map.get(browser_data, :secure_dns, false) == true do
        ["Encrypted DNS" | mitigations]
      else
        mitigations
      end

    mitigations =
      if Map.get(browser_data, :cookie_policy, :standard) in [:block_all, :block_third_party] do
        ["Restrictive cookie policy" | mitigations]
      else
        mitigations
      end

    protection_level = get_in_safe(privacy_data, [:protection_level])

    mitigations =
      if protection_level in [:strong, :excellent] do
        ["Strong privacy protection score" | mitigations]
      else
        mitigations
      end

    Enum.reverse(mitigations)
  end

  # =====================================================================
  # Helpers: Scoring & Classification
  # =====================================================================

  @spec score_to_risk_level(float()) :: risk_level()
  defp score_to_risk_level(score) do
    cond do
      score >= @critical_threshold -> :critical
      score >= @high_threshold -> :high
      score >= @medium_threshold -> :medium
      true -> :low
    end
  end

  @spec confidence_interval(float(), float()) :: %{lower: float(), upper: float()}
  defp confidence_interval(score, confidence) do
    # Wider interval for lower confidence
    margin = (1.0 - confidence) * 25.0

    %{
      lower: Float.round(max(score - margin, 0.0), 2),
      upper: Float.round(min(score + margin, 100.0), 2)
    }
  end

  @spec signal_confidence(non_neg_integer(), pos_integer()) :: float()
  defp signal_confidence(available, total) when total > 0 do
    ratio = available / total

    cond do
      ratio >= 0.8 -> 0.95
      ratio >= 0.6 -> 0.75
      ratio >= 0.4 -> 0.55
      ratio >= 0.2 -> 0.35
      ratio > 0 -> 0.2
      true -> 0.1
    end
  end

  defp signal_confidence(_available, _total), do: 0.1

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

  # =====================================================================
  # Helpers: Data Extraction
  # =====================================================================

  @spec extract_behavioral_data(map()) :: map()
  defp extract_behavioral_data(fingerprint_data) do
    vectors = Map.get(fingerprint_data, :vectors, %{})
    Map.get(vectors, :behavioral, %{})
  end

  @spec count_data_points(map()) :: non_neg_integer()
  defp count_data_points(session_data) do
    browser_keys = session_data |> Map.get(:browser_data, %{}) |> map_size()
    fp_keys = session_data |> Map.get(:fingerprint_analysis, %{}) |> map_size()
    tracking_keys = session_data |> Map.get(:tracking_detection, %{}) |> map_size()
    osint_keys = session_data |> Map.get(:osint_context, %{}) |> map_size()
    privacy_keys = session_data |> Map.get(:privacy_assessment, %{}) |> map_size()

    browser_keys + fp_keys + tracking_keys + osint_keys + privacy_keys
  end

  @spec count_attribution_signals(map(), map()) :: non_neg_integer()
  defp count_attribution_signals(browser_data, fingerprint_data) do
    browser_signals =
      [:vpn_detected, :ip_type, :headers, :webrtc_leak, :secure_dns, :doh_enabled, :timezone]
      |> Enum.count(&Map.has_key?(browser_data, &1))

    fp_signals =
      [:uniqueness_score, :anonymity_set_size, :canvas_blocked, :webgl_blocked]
      |> Enum.count(&Map.has_key?(fingerprint_data, &1))

    browser_signals + fp_signals
  end

  @spec identify_active_vectors(map(), map()) :: [atom()]
  defp identify_active_vectors(browser_data, fingerprint_data) do
    vectors = []

    vectors = if Map.has_key?(browser_data, :ip_address), do: [:ip_address | vectors], else: vectors
    vectors = if Map.get(fingerprint_data, :uniqueness_score, 0.0) > 0.3, do: [:browser_fingerprint | vectors], else: vectors
    vectors = if Map.get(browser_data, :webrtc_leak, false), do: [:webrtc_leak | vectors], else: vectors
    vectors = if not Map.get(browser_data, :secure_dns, false), do: [:dns_queries | vectors], else: vectors
    vectors = if Map.has_key?(browser_data, :timezone), do: [:timing_analysis | vectors], else: vectors

    headers = Map.get(browser_data, :headers, %{})
    vectors = if is_map(headers) and map_size(headers) > 0, do: [:http_headers | vectors], else: vectors

    Enum.reverse(vectors)
  end

  @spec identify_exposure_points(map()) :: [String.t()]
  defp identify_exposure_points(session_data) do
    tracking = Map.get(session_data, :tracking_detection, %{})
    browser = Map.get(session_data, :browser_data, %{})
    osint = Map.get(session_data, :osint_context, %{})

    points = []

    detected = Map.get(tracking, :detected_trackers, [])
    points = if detected != [], do: ["#{length(detected)} active trackers" | points], else: points
    points = if Map.get(browser, :local_storage_enabled, false), do: ["Local storage enabled" | points], else: points

    request_rate = Map.get(osint, :requests_per_minute, 0.0)
    points = if request_rate > 20, do: ["High request rate: #{request_rate}/min" | points], else: points

    Enum.reverse(points)
  end

  @spec identify_detected_patterns(map(), map()) :: [String.t()]
  defp identify_detected_patterns(osint_context, behavioral_data) do
    patterns = []

    nav_seq = Map.get(osint_context, :navigation_sequence, [])
    patterns = if length(nav_seq) > 20, do: ["Systematic navigation (#{length(nav_seq)} pages)" | patterns], else: patterns

    schedule = Map.get(osint_context, :regular_schedule_detected, false)
    patterns = if schedule, do: ["Regular schedule pattern" | patterns], else: patterns

    repeated = Map.get(osint_context, :repeated_query_count, 0)
    patterns = if repeated > 5, do: ["Repeated queries (#{repeated})" | patterns], else: patterns

    entropy = Map.get(behavioral_data, :entropy_bits, 0.0)
    patterns = if is_number(entropy) and entropy > 2.0, do: ["High behavioral entropy" | patterns], else: patterns

    Enum.reverse(patterns)
  end

  @spec identify_correlation_vectors(map()) :: [String.t()]
  defp identify_correlation_vectors(session_data) do
    browser = Map.get(session_data, :browser_data, %{})
    fp = Map.get(session_data, :fingerprint_analysis, %{})
    osint = Map.get(session_data, :osint_context, %{})

    vectors = []

    services = Map.get(browser, :logged_in_services, [])
    vectors = if services != [], do: ["Logged-in services: #{length(services)}" | vectors], else: vectors

    uniqueness = Map.get(fp, :uniqueness_score, 0.0)
    vectors = if is_number(uniqueness) and uniqueness > 0.5, do: ["High fingerprint uniqueness" | vectors], else: vectors

    shared = Map.get(osint, :shared_identifiers, [])
    vectors = if shared != [], do: ["Shared identifiers: #{length(shared)}" | vectors], else: vectors

    vectors = if Map.has_key?(browser, :timezone), do: ["Timezone metadata" | vectors], else: vectors

    Enum.reverse(vectors)
  end

  # =====================================================================
  # Helpers: Recommendations & Operational Guidance
  # =====================================================================

  @spec generate_recommendations(map(), map(), map(), map(), risk_level()) :: [String.t()]
  defp generate_recommendations(attribution, exposure, behavioral, correlation, overall_level) do
    recommendations = []

    # Attribution recommendations
    recommendations =
      if attribution.score >= 60.0 do
        recs = ["Strengthen anonymization: use Tor or multi-hop VPN for OSINT operations"]

        recs =
          if Enum.any?(attribution.factors, fn f -> f.name == :webrtc_leak and f.score > 50.0 end) do
            ["Disable WebRTC in browser to prevent IP leaks" | recs]
          else
            recs
          end

        recs =
          if Enum.any?(attribution.factors, fn f -> f.name == :dns_exposure and f.score > 50.0 end) do
            ["Enable DNS-over-HTTPS to protect OSINT query targets" | recs]
          else
            recs
          end

        recommendations ++ recs
      else
        recommendations
      end

    # Exposure recommendations
    recommendations =
      if exposure.score >= 50.0 do
        recs = ["Reduce operational visibility: vary request timing and use multiple access points"]

        recs =
          if Enum.any?(exposure.factors, fn f -> f.name == :counter_intelligence and f.score > 50.0 end) do
            ["CAUTION: Counter-intelligence indicators detected - consider aborting and reassessing approach" | recs]
          else
            recs
          end

        recommendations ++ recs
      else
        recommendations
      end

    # Behavioral recommendations
    recommendations =
      if behavioral.score >= 50.0 do
        recs = ["Randomize browsing patterns: add delays, vary navigation order, use different search strategies"]

        recs =
          if Enum.any?(behavioral.factors, fn f -> f.name == :temporal_patterns and f.score > 50.0 end) do
            ["Vary OSINT activity schedule to avoid temporal fingerprinting" | recs]
          else
            recs
          end

        recommendations ++ recs
      else
        recommendations
      end

    # Correlation recommendations
    recommendations =
      if correlation.score >= 50.0 do
        recs = ["Use dedicated OSINT browser profile with separate identity"]

        recs =
          if Enum.any?(correlation.factors, fn f -> f.name == :cross_platform_correlation and f.score > 50.0 end) do
            ["Log out of all personal accounts before conducting OSINT operations" | recs]
          else
            recs
          end

        recommendations ++ recs
      else
        recommendations
      end

    # Overall level recommendations
    recommendations =
      case overall_level do
        :critical ->
          ["CRITICAL: Abort sensitive operations immediately and reassess operational security posture" | recommendations]

        :high ->
          ["HIGH RISK: Implement additional OPSEC measures before continuing sensitive operations" | recommendations]

        :medium ->
          if recommendations == [] do
            ["Consider using dedicated OSINT browser profile", "Rotate IP addresses for sensitive operations"]
          else
            recommendations
          end

        :low ->
          if recommendations == [] do
            ["Current risk level is acceptable for standard OSINT operations"]
          else
            recommendations
          end
      end

    Enum.uniq(recommendations)
  end

  @spec generate_operational_guidance(float(), risk_level(), map()) :: map()
  defp generate_operational_guidance(score, risk_level, attribution) do
    ci_detected =
      Enum.any?(attribution.factors, fn f ->
        f.name == :counter_intelligence and f.score > 50.0
      end)

    %{
      safe_for_passive_osint: risk_level in [:low, :medium],
      safe_for_active_osint: risk_level == :low,
      requires_additional_opsec: risk_level in [:medium, :high],
      abort_recommended: risk_level == :critical or ci_detected,
      recommended_protection_level: recommended_protection(score),
      counter_intelligence_detected: ci_detected
    }
  end

  @spec recommended_protection(float()) :: atom()
  defp recommended_protection(score) do
    cond do
      score >= 75.0 -> :maximum
      score >= 50.0 -> :high
      score >= 25.0 -> :standard
      true -> :baseline
    end
  end

  # =====================================================================
  # Helpers: DNS
  # =====================================================================

  @spec private_dns?(String.t()) :: boolean()
  defp private_dns?(server) do
    private_providers = [
      "cloudflare", "1.1.1.1", "1.0.0.1",
      "quad9", "9.9.9.9",
      "nextdns", "mullvad", "adguard",
      "8.8.8.8", "8.8.4.4"
    ]

    downcased = String.downcase(to_string(server))
    Enum.any?(private_providers, fn provider -> String.contains?(downcased, provider) end)
  end

  # =====================================================================
  # Helpers: Utility
  # =====================================================================

  @spec clamp(number(), number(), number()) :: float()
  defp clamp(value, min_val, max_val) do
    value
    |> max(min_val)
    |> min(max_val)
    |> Kernel.+(0.0)
  end

  @spec get_in_safe(map(), [atom()]) :: term()
  defp get_in_safe(data, keys) when is_map(data) do
    Enum.reduce_while(keys, data, fn key, acc ->
      if is_map(acc) do
        {:cont, Map.get(acc, key)}
      else
        {:halt, nil}
      end
    end)
  end

  defp get_in_safe(_, _), do: nil

  # =====================================================================
  # Telemetry
  # =====================================================================

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :tracking, :osint_risk, event],
      %{count: 1},
      metadata
    )
  end
end
