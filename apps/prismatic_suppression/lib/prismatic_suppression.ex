defmodule PrismaticSuppression do
  @moduledoc """
  # Prismatic Suppression Engine - Epistemic Suppression Research and Detection

  Research and detection framework for analyzing epistemic suppression patterns.
  This module studies how alternative interpretations, bifurcations, and reality
  plurality can be suppressed or hidden - for the purpose of DETECTION and PREVENTION.

  ## CRITICAL ETHICAL NOTICE

  This module exists for **RESEARCH and DETECTION purposes ONLY**. It models how
  epistemic suppression works so it can be:

  1. **DETECTED** - Identify when suppression is occurring
  2. **ANALYZED** - Understand suppression mechanisms
  3. **PREVENTED** - Develop countermeasures and defenses
  4. **AUDITED** - Maintain visibility into epistemic health

  This module does **NOT** perform actual suppression. The "forgetting mechanism"
  that would make real suppression possible is **INTENTIONALLY ABSENT**.

  ## Research Domains

  ### 1. Suppression Detection (`PrismaticSuppression.Detector`)
  Identifies when epistemic suppression is occurring:
  - Hidden alternative detection
  - Missing bifurcation identification
  - Visibility asymmetry analysis
  - Narrative monopoly detection

  ### 2. Suppression Modeling (`PrismaticSuppression.Modeler`)
  Theoretical modeling of suppression mechanisms:
  - Pathway analysis
  - Impact simulation
  - Counterfactual reasoning
  - Defense strategy development

  ### 3. Plurality Analysis (`PrismaticSuppression.PluralityAnalyzer`)
  Assessment of epistemic plurality health:
  - Diversity metrics
  - Plurality loss detection
  - Monopoly identification
  - Health scoring

  ### 4. Normalization Detection (`PrismaticSuppression.Normalization`)
  Detection of reality normalization patterns:
  - Hegemony detection
  - Overton window tracking
  - Extremism labeling analysis
  - Consensus manufacturing detection

  ### 5. Visibility Audit (`PrismaticSuppression.Audit`)
  Comprehensive bifurcation visibility auditing:
  - Full visibility reporting
  - Hidden branch detection
  - Transparency metrics
  - Audit trail generation

  ## Integration with Prismatic Ecosystem

  - `PrismaticBifurcation` - Bifurcation detection and analysis
  - `PrismaticDark` - Dark pattern analysis
  - `PrismaticEvil` - Adversarial epistemic patterns
  - `PrismaticBlackboard` - Shared epistemic state
  - `PrismaticDeduction` - Logical reasoning analysis
  - `PrismaticAudit` - Comprehensive audit trails

  ## Example Usage

      # Detect suppression in an epistemic system
      {:ok, detection} = PrismaticSuppression.detect_suppression(epistemic_system)

      # Model how suppression would theoretically work
      {:ok, model} = PrismaticSuppression.model_suppression(system, scenario)

      # Analyze plurality health
      {:ok, health} = PrismaticSuppression.analyze_plurality_loss(system)

      # Identify normalization patterns
      {:ok, patterns} = PrismaticSuppression.identify_normalization(discourse)

      # Audit bifurcation visibility
      {:ok, audit} = PrismaticSuppression.audit_bifurcation_visibility(system)

  ## Ethical Framework

  All operations in this module:
  1. Require explicit research context
  2. Generate complete audit trails
  3. Operate in read-only detection mode
  4. Cannot perform actual suppression
  5. Must comply with `PrismaticSuppression.Ethics`

  """

  alias PrismaticSuppression.{
    Detector,
    Modeler,
    PluralityAnalyzer,
    Normalization,
    Audit,
    Ethics
  }

  @type epistemic_system :: map()
  @type detection_result :: %{
          suppression_detected: boolean(),
          patterns: [suppression_pattern()],
          confidence: float(),
          evidence: [evidence()],
          recommendations: [recommendation()]
        }

  @type suppression_pattern :: %{
          type: suppression_type(),
          severity: severity_level(),
          affected_bifurcations: [binary()],
          mechanism: String.t(),
          indicators: [indicator()]
        }

  @type suppression_type ::
          :visibility_reduction
          | :alternative_hiding
          | :narrative_monopoly
          | :bifurcation_erasure
          | :plurality_collapse
          | :normalization_pressure
          | :overton_manipulation
          | :consensus_manufacturing

  @type severity_level :: :minimal | :low | :moderate | :high | :critical

  @type evidence :: %{
          source: String.t(),
          timestamp: DateTime.t(),
          data: map(),
          confidence: float()
        }

  @type indicator :: %{
          signal: String.t(),
          weight: float(),
          context: map()
        }

  @type recommendation :: %{
          action: atom(),
          priority: :low | :medium | :high | :critical,
          description: String.t(),
          implementation: module()
        }

  @type modeling_result :: %{
          scenario: atom(),
          pathways: [pathway()],
          impact_assessment: map(),
          counterfactuals: [counterfactual()],
          defense_strategies: [defense_strategy()]
        }

  @type pathway :: map()
  @type counterfactual :: map()
  @type defense_strategy :: map()

  @type plurality_health :: %{
          score: float(),
          diversity_index: float(),
          monopoly_risk: float(),
          plurality_trends: [trend()],
          recommendations: [recommendation()]
        }

  @type trend :: %{
          direction: :improving | :stable | :declining,
          metric: atom(),
          magnitude: float(),
          period: {DateTime.t(), DateTime.t()}
        }

  @type normalization_analysis :: %{
          patterns_detected: [normalization_pattern()],
          overton_window: overton_assessment(),
          hegemony_indicators: [indicator()],
          manufacturing_evidence: [evidence()]
        }

  @type normalization_pattern :: map()
  @type overton_assessment :: map()

  @type visibility_audit :: %{
          total_bifurcations: non_neg_integer(),
          visible_bifurcations: non_neg_integer(),
          hidden_bifurcations: non_neg_integer(),
          visibility_score: float(),
          transparency_metrics: map(),
          hidden_branch_details: [hidden_branch()],
          audit_trail: [audit_entry()]
        }

  @type hidden_branch :: map()
  @type audit_entry :: map()

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Detects if epistemic suppression is occurring in the given system.

  Analyzes the epistemic system for patterns indicating that alternative
  interpretations, bifurcations, or viewpoints are being suppressed or hidden.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Detection options:
    - `:depth` - Analysis depth (:surface, :standard, :deep)
    - `:focus` - Specific suppression types to check
    - `:threshold` - Confidence threshold for detection

  ## Returns
  Detection result with patterns, evidence, and recommendations.

  ## Examples

      {:ok, result} = PrismaticSuppression.detect_suppression(epistemic_system)
      if result.suppression_detected do
        IO.puts("Suppression detected with \#{result.confidence} confidence")
      end

  """
  @spec detect_suppression(epistemic_system(), keyword()) ::
          {:ok, detection_result()} | {:error, term()}
  def detect_suppression(system, opts \\ []) do
    with :ok <- Ethics.validate_research_context(__ENV__),
         :ok <- Ethics.log_operation(:detect_suppression, system, opts) do
      Detector.detect(system, opts)
    end
  end

  @doc """
  Models how epistemic suppression would theoretically work in the given scenario.

  Creates a theoretical model of suppression mechanisms for research and
  defense development purposes. Does NOT perform actual suppression.

  ## Parameters
  - `system` - The epistemic system to model
  - `scenario` - The suppression scenario to model
  - `opts` - Modeling options:
    - `:pathways` - Include pathway analysis
    - `:counterfactuals` - Include counterfactual analysis
    - `:defenses` - Generate defense strategies

  ## Returns
  Modeling result with pathways, impact assessment, and defense strategies.

  ## Examples

      {:ok, model} = PrismaticSuppression.model_suppression(
        system,
        :narrative_monopoly,
        defenses: true
      )

  """
  @spec model_suppression(epistemic_system(), atom(), keyword()) ::
          {:ok, modeling_result()} | {:error, term()}
  def model_suppression(system, scenario, opts \\ []) do
    with :ok <- Ethics.validate_research_context(__ENV__),
         :ok <- Ethics.ensure_read_only_mode(),
         :ok <- Ethics.log_operation(:model_suppression, {system, scenario}, opts) do
      Modeler.model(system, scenario, opts)
    end
  end

  @doc """
  Analyzes loss of epistemic plurality in the given system.

  Assesses the health of epistemic diversity and identifies trends
  toward monopolization or plurality collapse.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Analysis options:
    - `:historical` - Include historical trend analysis
    - `:metrics` - Specific metrics to compute
    - `:recommendations` - Generate improvement recommendations

  ## Returns
  Plurality health assessment with scores, trends, and recommendations.

  ## Examples

      {:ok, health} = PrismaticSuppression.analyze_plurality_loss(system)
      IO.puts("Plurality score: \#{health.score}")
      IO.puts("Monopoly risk: \#{health.monopoly_risk}")

  """
  @spec analyze_plurality_loss(epistemic_system(), keyword()) ::
          {:ok, plurality_health()} | {:error, term()}
  def analyze_plurality_loss(system, opts \\ []) do
    with :ok <- Ethics.validate_research_context(__ENV__),
         :ok <- Ethics.log_operation(:analyze_plurality_loss, system, opts) do
      PluralityAnalyzer.analyze(system, opts)
    end
  end

  @doc """
  Identifies normalization patterns in discourse or epistemic systems.

  Detects patterns of reality normalization including hegemony establishment,
  Overton window manipulation, and consensus manufacturing.

  ## Parameters
  - `input` - Discourse or epistemic system to analyze
  - `opts` - Analysis options:
    - `:overton` - Include Overton window analysis
    - `:hegemony` - Include hegemony detection
    - `:manufacturing` - Include consensus manufacturing detection

  ## Returns
  Normalization analysis with patterns and evidence.

  ## Examples

      {:ok, analysis} = PrismaticSuppression.identify_normalization(discourse)
      Enum.each(analysis.patterns_detected, fn pattern ->
        IO.puts("Pattern: \#{pattern.type} - Severity: \#{pattern.severity}")
      end)

  """
  @spec identify_normalization(epistemic_system() | [map()], keyword()) ::
          {:ok, normalization_analysis()} | {:error, term()}
  def identify_normalization(input, opts \\ []) do
    with :ok <- Ethics.validate_research_context(__ENV__),
         :ok <- Ethics.log_operation(:identify_normalization, input, opts) do
      Normalization.identify(input, opts)
    end
  end

  @doc """
  Audits bifurcation visibility in the given epistemic system.

  Performs comprehensive visibility audit to identify hidden bifurcations,
  suppressed alternatives, and transparency metrics.

  ## Parameters
  - `system` - The epistemic system to audit
  - `opts` - Audit options:
    - `:depth` - Audit depth (:surface, :standard, :comprehensive)
    - `:historical` - Include historical visibility data
    - `:generate_trail` - Generate full audit trail

  ## Returns
  Visibility audit with metrics, hidden branches, and audit trail.

  ## Examples

      {:ok, audit} = PrismaticSuppression.audit_bifurcation_visibility(system)
      IO.puts("Visibility score: \#{audit.visibility_score}")
      IO.puts("Hidden bifurcations: \#{audit.hidden_bifurcations}")

  """
  @spec audit_bifurcation_visibility(epistemic_system(), keyword()) ::
          {:ok, visibility_audit()} | {:error, term()}
  def audit_bifurcation_visibility(system, opts \\ []) do
    with :ok <- Ethics.validate_research_context(__ENV__),
         :ok <- Ethics.log_operation(:audit_bifurcation_visibility, system, opts) do
      Audit.audit_visibility(system, opts)
    end
  end

  @doc """
  Returns version information for the suppression detection engine.

  ## Examples

      version = PrismaticSuppression.version()
      # => %{version: "0.1.0", mode: :research_only, ...}

  """
  @spec version() :: map()
  def version do
    %{
      version: "0.1.0",
      mode: :research_only,
      capabilities: [
        :suppression_detection,
        :suppression_modeling,
        :plurality_analysis,
        :normalization_detection,
        :visibility_auditing
      ],
      ethics_version: Ethics.version(),
      operational_constraints: [
        :read_only,
        :audit_required,
        :no_actual_suppression,
        :research_context_mandatory
      ]
    }
  end

  @doc """
  Returns supported suppression types for detection.

  ## Examples

      types = PrismaticSuppression.supported_suppression_types()
      # => [:visibility_reduction, :alternative_hiding, ...]

  """
  @spec supported_suppression_types() :: [suppression_type()]
  def supported_suppression_types do
    [
      :visibility_reduction,
      :alternative_hiding,
      :narrative_monopoly,
      :bifurcation_erasure,
      :plurality_collapse,
      :normalization_pressure,
      :overton_manipulation,
      :consensus_manufacturing
    ]
  end
end
