defmodule PrismaticInfluence do
  @moduledoc """
  Influence Optimization Core - Measurement and Detection System.

  ## CRITICAL ETHICAL NOTICE

  This module exists for **ANALYSIS and DETECTION** purposes ONLY.
  It measures influence to **DETECT manipulation**, NOT to optimize for it.

  The optimization feedback loop is **INTENTIONALLY ABSENT**.

  ### Design Philosophy

  - **Measure**: Quantify influence patterns objectively
  - **Detect**: Identify manipulation and covert influence
  - **Report**: Provide metrics for transparency and accountability
  - **Audit**: Enable forensic analysis of influence campaigns

  ### What This Module Does NOT Do

  - Does NOT provide optimization recommendations
  - Does NOT suggest how to increase influence
  - Does NOT create feedback loops for manipulation
  - Does NOT automate influence campaigns

  ## Architecture

  The system is organized into distinct measurement domains:

  - `PrismaticInfluence.Meter` - Core influence measurement
  - `PrismaticInfluence.DiscourseAnalyzer` - Discourse shift detection
  - `PrismaticInfluence.Effectiveness` - Communication effectiveness analysis
  - `PrismaticInfluence.BehavioralTracker` - Behavioral change tracking
  - `PrismaticInfluence.ManipulationDetector` - Manipulation pattern detection
  - `PrismaticInfluence.Ethics` - Ethics enforcement layer

  ## Usage

      # Measure influence of a narrative
      {:ok, metrics} = PrismaticInfluence.measure_influence(narrative, context)

      # Detect discourse shifts
      {:ok, shifts} = PrismaticInfluence.detect_discourse_shift(discourse_data, timeframe)

      # Audit for manipulation
      {:ok, audit_result} = PrismaticInfluence.audit_manipulation(campaign_data)

  """

  alias PrismaticInfluence.{
    BehavioralTracker,
    DiscourseAnalyzer,
    Effectiveness,
    Ethics,
    ManipulationDetector,
    Meter
  }

  @version "0.1.0"

  @type influence_metrics :: %{
          reach: non_neg_integer(),
          engagement: float(),
          penetration_depth: float(),
          temporal_persistence: float(),
          confidence: float(),
          measured_at: DateTime.t()
        }

  @type discourse_shift :: %{
          shift_type: :overton_window | :framing | :narrative_dominance,
          magnitude: float(),
          direction: :positive | :negative | :neutral,
          detected_at: DateTime.t(),
          evidence: [map()]
        }

  @type effectiveness_report :: %{
          resonance_score: float(),
          action_correlation: float(),
          behavioral_attribution: float(),
          confidence: float(),
          analysis_timestamp: DateTime.t()
        }

  @type behavioral_change :: %{
          change_type: :attitude | :decision_pattern | :value_migration,
          magnitude: float(),
          attribution_confidence: float(),
          observed_at: DateTime.t()
        }

  @type audit_result :: %{
          manipulation_detected: boolean(),
          severity: :none | :low | :medium | :high | :critical,
          patterns: [map()],
          recommendations: [String.t()],
          audit_timestamp: DateTime.t()
        }

  @doc """
  Returns version information for the PrismaticInfluence module.

  ## Examples

      iex> PrismaticInfluence.version()
      "0.1.0"

  """
  @spec version() :: String.t()
  def version, do: @version

  @doc """
  Measures influence of a narrative or action.

  This function quantifies influence across multiple dimensions without
  providing optimization guidance. The metrics are purely descriptive.

  ## Parameters

  - `subject` - The narrative, message, or action to measure
  - `context` - Contextual information for measurement (audience, timeframe, etc.)

  ## Returns

  - `{:ok, influence_metrics()}` - Successful measurement
  - `{:error, reason}` - Measurement failed

  ## Examples

      iex> subject = %{type: :narrative, content: "Climate action is urgent"}
      iex> context = %{audience: :general_public, timeframe: :last_7_days}
      iex> {:ok, metrics} = PrismaticInfluence.measure_influence(subject, context)
      iex> is_float(metrics.engagement)
      true

  """
  @spec measure_influence(map(), map()) :: {:ok, influence_metrics()} | {:error, term()}
  def measure_influence(subject, context) do
    with :ok <- Ethics.validate_measurement_request(subject, context),
         {:ok, metrics} <- Meter.measure(subject, context) do
      {:ok, metrics}
    end
  end

  @doc """
  Detects shifts in discourse patterns.

  Analyzes discourse data to identify shifts in framing, Overton window
  movement, and narrative dominance changes.

  ## Parameters

  - `discourse_data` - Data representing discourse (conversations, media, etc.)
  - `options` - Analysis options including timeframe and sensitivity

  ## Returns

  - `{:ok, [discourse_shift()]}` - List of detected shifts
  - `{:error, reason}` - Detection failed

  ## Examples

      iex> data = %{source: :social_media, samples: [...]}
      iex> opts = %{timeframe: :last_30_days, sensitivity: :high}
      iex> {:ok, shifts} = PrismaticInfluence.detect_discourse_shift(data, opts)
      iex> is_list(shifts)
      true

  """
  @spec detect_discourse_shift(map(), map()) :: {:ok, [discourse_shift()]} | {:error, term()}
  def detect_discourse_shift(discourse_data, options) do
    with :ok <- Ethics.validate_detection_request(discourse_data),
         {:ok, shifts} <- DiscourseAnalyzer.detect_shifts(discourse_data, options) do
      {:ok, shifts}
    end
  end

  @doc """
  Analyzes effectiveness of communication.

  Measures how well a message resonates, correlates with actions,
  and can be attributed to behavioral changes.

  ## Parameters

  - `communication` - The communication to analyze
  - `outcome_data` - Observed outcomes for correlation analysis

  ## Returns

  - `{:ok, effectiveness_report()}` - Analysis results
  - `{:error, reason}` - Analysis failed

  ## Examples

      iex> comm = %{message: "Vote for change", channel: :broadcast}
      iex> outcomes = %{voter_turnout: 0.68, survey_data: [...]}
      iex> {:ok, report} = PrismaticInfluence.analyze_effectiveness(comm, outcomes)
      iex> report.resonance_score >= 0.0 and report.resonance_score <= 1.0
      true

  """
  @spec analyze_effectiveness(map(), map()) :: {:ok, effectiveness_report()} | {:error, term()}
  def analyze_effectiveness(communication, outcome_data) do
    with :ok <- Ethics.validate_effectiveness_analysis(communication),
         {:ok, report} <- Effectiveness.analyze(communication, outcome_data) do
      {:ok, report}
    end
  end

  @doc """
  Tracks behavioral changes in a population or individual.

  Monitors shifts in attitudes, decision patterns, and values without
  providing guidance on how to cause such changes.

  ## Parameters

  - `subject` - The individual or population to track
  - `tracking_config` - Configuration for tracking parameters

  ## Returns

  - `{:ok, [behavioral_change()]}` - Detected behavioral changes
  - `{:error, reason}` - Tracking failed

  ## Examples

      iex> subject = %{type: :cohort, id: "voters_18_25"}
      iex> config = %{metrics: [:attitude, :decision_pattern], timeframe: :last_90_days}
      iex> {:ok, changes} = PrismaticInfluence.track_behavioral_change(subject, config)
      iex> is_list(changes)
      true

  """
  @spec track_behavioral_change(map(), map()) ::
          {:ok, [behavioral_change()]} | {:error, term()}
  def track_behavioral_change(subject, tracking_config) do
    with :ok <- Ethics.validate_tracking_request(subject, tracking_config),
         {:ok, changes} <- BehavioralTracker.track(subject, tracking_config) do
      {:ok, changes}
    end
  end

  @doc """
  Audits data for manipulation patterns.

  Examines influence campaigns, messaging patterns, and behavioral data
  to detect signs of manipulation or covert influence operations.

  ## Parameters

  - `audit_target` - The data, campaign, or pattern to audit

  ## Returns

  - `{:ok, audit_result()}` - Audit findings
  - `{:error, reason}` - Audit failed

  ## Examples

      iex> target = %{campaign_id: "campaign_123", data: [...]}
      iex> {:ok, result} = PrismaticInfluence.audit_manipulation(target)
      iex> result.manipulation_detected in [true, false]
      true

  """
  @spec audit_manipulation(map()) :: {:ok, audit_result()} | {:error, term()}
  def audit_manipulation(audit_target) do
    with :ok <- Ethics.validate_audit_request(audit_target),
         {:ok, result} <- ManipulationDetector.audit(audit_target) do
      {:ok, result}
    end
  end

  @doc """
  Returns the current ethics configuration.

  Provides transparency about the ethical constraints active in the system.

  ## Examples

      iex> config = PrismaticInfluence.ethics_config()
      iex> config.optimization_feedback_enabled
      false

  """
  @spec ethics_config() :: map()
  def ethics_config do
    Ethics.current_config()
  end
end
