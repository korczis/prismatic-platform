defmodule PrismaticTracking do
  @moduledoc """
  Passive Tracking Detection System for Prismatic Platform.

  Inspired by EFF's Panopticlick/Cover Your Tracks, this system provides
  comprehensive passive tracking detection, browser fingerprinting analysis,
  and privacy protection assessment for OSINT operations and security research.

  ## Key Capabilities

  - **Browser Fingerprinting Analysis**: 30+ fingerprinting vectors assessment
  - **Tracking Detection**: Canvas, WebRTC, Audio Context, Font enumeration analysis
  - **Privacy Protection Evaluation**: VPN leak detection, proxy validation, anonymization assessment
  - **OSINT Risk Assessment**: Exposure level evaluation for intelligence operations
  - **Real-time Monitoring**: Continuous tracking detection with alerts

  ## Usage

      # Start a tracking analysis session
      {:ok, session_id} = PrismaticTracking.start_analysis()

      # Analyze browser fingerprint
      fingerprint = PrismaticTracking.analyze_fingerprint(session_id, browser_data)

      # Detect active trackers
      trackers = PrismaticTracking.detect_trackers(session_id, url)

      # Calculate privacy score
      privacy_score = PrismaticTracking.calculate_privacy_score(session_id)

      # Get OSINT risk assessment
      osint_risk = PrismaticTracking.assess_osint_risk(session_id)

  ## Architecture

  The system follows a multi-layer detection architecture:

  1. **Detection Engine**: Orchestrates all analysis vectors
  2. **Fingerprint Analyzer**: Browser uniqueness assessment
  3. **Privacy Evaluator**: Protection effectiveness testing
  4. **OSINT Risk Calculator**: Operational security scoring
  5. **Analytics Engine**: Historical analysis and reporting

  ## Privacy Compliance

  This system is designed with privacy-by-design principles:

  - Minimal data collection
  - Local processing when possible
  - Anonymization of personally identifiable vectors
  - Clear consent management
  - Configurable data retention
  - Full transparency of detection methods
  """

  alias PrismaticTracking.DetectionEngine
  alias PrismaticTracking.Fingerprint.Collector, as: FingerprintCollector
  alias PrismaticTracking.OSINTRisk.Calculator, as: OSINTRiskCalculator
  alias PrismaticTracking.Privacy.Analyzer, as: PrivacyAnalyzer

  @type session_id :: binary()
  @type analysis_result :: {:ok, map()} | {:error, term()}
  @type fingerprint_data :: map()
  @type privacy_score :: float()
  @type risk_level :: :low | :medium | :high | :critical

  @doc """
  Start a new tracking analysis session.

  Returns a unique session ID that should be used for all subsequent
  analysis calls within this session.

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.start_analysis()
      iex> is_binary(session_id)
      true

  """
  @spec start_analysis() :: {:ok, session_id()}
  def start_analysis do
    DetectionEngine.start_session()
  end

  @doc """
  Analyze browser fingerprint for the given session.

  Collects and analyzes multiple fingerprinting vectors including:
  - Canvas fingerprinting
  - WebGL fingerprinting
  - Audio context fingerprinting
  - Font enumeration
  - Hardware analysis
  - Plugin detection

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.start_analysis()
      iex> browser_data = %{user_agent: "Mozilla/5.0...", ip_address: "192.168.1.1"}
      iex> {:ok, fingerprint} = PrismaticTracking.analyze_fingerprint(session_id, browser_data)
      iex> Map.has_key?(fingerprint, :uniqueness_score)
      true

  """
  @spec analyze_fingerprint(session_id(), map()) :: analysis_result()
  def analyze_fingerprint(session_id, browser_data) do
    FingerprintCollector.collect_comprehensive_fingerprint(session_id, browser_data)
  end

  @doc """
  Detect active tracking scripts and mechanisms.

  Analyzes the given URL for various tracking mechanisms including:
  - Third-party tracking scripts
  - Pixel trackers
  - Canvas fingerprinting scripts
  - Cross-site tracking
  - Advertising trackers

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.start_analysis()
      iex> {:ok, trackers} = PrismaticTracking.detect_trackers(session_id, "https://example.com")
      iex> Map.has_key?(trackers, :detected_trackers)
      true

  """
  @spec detect_trackers(session_id(), String.t()) :: analysis_result()
  def detect_trackers(session_id, url) do
    DetectionEngine.analyze_trackers(session_id, url)
  end

  @doc """
  Calculate overall privacy protection score.

  Evaluates the effectiveness of privacy protections including:
  - VPN leak detection
  - DNS leak testing
  - Ad blocker effectiveness
  - Browser privacy settings
  - Extension protection

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.start_analysis()
      iex> privacy_score = PrismaticTracking.calculate_privacy_score(session_id)
      iex> privacy_score >= 0.0 and privacy_score <= 100.0
      true

  """
  @spec calculate_privacy_score(session_id()) :: privacy_score()
  def calculate_privacy_score(session_id) do
    PrivacyAnalyzer.calculate_overall_score(session_id)
  end

  @doc """
  Assess OSINT operational security risk.

  Evaluates risks specific to intelligence gathering operations:
  - Attribution risk analysis
  - Operational exposure assessment
  - Behavioral pattern analysis
  - Identity correlation risk

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.start_analysis()
      iex> risk_assessment = PrismaticTracking.assess_osint_risk(session_id)
      iex> Map.has_key?(risk_assessment, :risk_level)
      true

  """
  @spec assess_osint_risk(session_id()) :: analysis_result()
  def assess_osint_risk(session_id) do
    OSINTRiskCalculator.calculate_comprehensive_risk(session_id)
  end

  @doc """
  Get comprehensive analysis results for a session.

  Returns all analysis results including fingerprint, privacy score,
  tracking detection, and OSINT risk assessment.

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.start_analysis()
      iex> {:ok, results} = PrismaticTracking.get_session_results(session_id)
      iex> Map.keys(results)
      [:fingerprint_analysis, :privacy_assessment, :tracking_detection, :osint_risk]

  """
  @spec get_session_results(session_id()) :: analysis_result()
  def get_session_results(session_id) do
    DetectionEngine.get_comprehensive_results(session_id)
  end

  @doc """
  Stop and cleanup a tracking analysis session.

  Cleans up session data and resources. Should be called when
  analysis is complete to ensure proper resource management.

  ## Examples

      iex> {:ok, session_id} = PrismaticTracking.start_analysis()
      iex> :ok = PrismaticTracking.stop_analysis(session_id)

  """
  @spec stop_analysis(session_id()) :: :ok
  def stop_analysis(session_id) do
    DetectionEngine.stop_session(session_id)
  end
end
