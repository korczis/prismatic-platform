defmodule PrismaticNabla.L3Linguistic.NormativePrevention do
  @moduledoc """
  L3 Linguistic Layer - Normative Language Prevention System

  This module implements real-time detection and prevention of normative/authoritative
  language patterns in system outputs, preserving epistemic humility across all
  platform communications.

  ## Core Principles

  1. **Epistemic Humility**: Never present hypotheses as facts
  2. **Uncertainty Preservation**: Maintain appropriate confidence qualifiers
  3. **Anti-Authoritarian**: Prevent language that manufactures false certainty
  4. **GDPR Compliance**: Support epistemic honesty requirements

  ## Detection Categories

  | Category | Risk Level | Examples |
  |----------|------------|----------|
  | Absolute Claims | CRITICAL | "definitely", "certainly", "always" |
  | Imperative Commands | HIGH | "must", "should", "have to" |
  | False Certainty | HIGH | "is" without qualification, unhedged assertions |
  | Attribution Errors | MEDIUM | "they want", "they think" (mind-reading) |
  | Overgeneralization | MEDIUM | "everyone", "nobody", "all" |

  ## Architecture

  ```
  Input Text -> Tokenizer -> Pattern Matcher -> Confidence Scorer -> Rewriter
       |            |              |                   |              |
       v            v              v                   v              v
  [Raw Text] -> [Tokens] -> [Violations] -> [Scored Results] -> [Safe Output]
  ```

  ## Integration Points

  - **Phoenix LiveView**: Real-time output filtering via `NormativeSocket`
  - **LLM Responses**: Post-processing hook in `Prismatic.LLM.Behaviour`
  - **API Responses**: Middleware in `PrismaticWeb.Plugs.EpistemicFilter`
  - **Agent Outputs**: Integration with `PrismaticAgents.OutputFilter`

  ## Usage

      # Analyze text for normative language
      {:ok, analysis} = NormativePrevention.analyze("The user definitely wants X")

      # Rewrite to epistemic-safe version
      {:ok, safe_text} = NormativePrevention.reframe("You must click here")

      # Real-time stream filtering
      NormativePrevention.filter_stream(text_stream)
      |> Stream.map(&process_safe_output/1)

  ## Configuration

      config :prismatic_nabla, :normative_prevention,
        enforcement_level: :strict,  # :strict | :moderate | :permissive
        reframe_mode: :suggest,      # :suggest | :auto | :block
        confidence_threshold: 0.85,
        forbidden_patterns: :default
  """

  require Logger

  alias PrismaticNabla.L3Linguistic.{
    ConfidenceScorer,
    PatternMatcher,
    Rewriter,
    StreamFilter
  }

  # ==========================================================================
  # Types
  # ==========================================================================

  @type text :: String.t()
  @type violation_type ::
          :absolute_claim
          | :imperative_command
          | :false_certainty
          | :attribution_error
          | :overgeneralization
          | :exclusionary_language
          | :temporal_absolutism
          | :modal_authority

  @type severity :: :critical | :high | :medium | :low | :info

  @type violation :: %{
          type: violation_type(),
          severity: severity(),
          span: {non_neg_integer(), non_neg_integer()},
          matched_text: String.t(),
          pattern: String.t() | Regex.t(),
          suggestion: String.t() | nil,
          explanation: String.t()
        }

  @type analysis_result :: %{
          input: text(),
          violations: [violation()],
          violation_count: non_neg_integer(),
          severity_score: float(),
          epistemic_safety_score: float(),
          is_safe: boolean(),
          suggestions: [String.t()],
          metadata: map()
        }

  @type reframe_result :: %{
          original: text(),
          reframed: text(),
          changes: [%{from: String.t(), to: String.t(), reason: String.t()}],
          confidence: float()
        }

  # ==========================================================================
  # Configuration
  # ==========================================================================

  @default_config %{
    enforcement_level: :strict,
    reframe_mode: :suggest,
    confidence_threshold: 0.85,
    max_violations_before_block: 3,
    enable_attribution_check: true,
    enable_temporal_check: true,
    enable_modal_check: true
  }

  @doc """
  Returns current configuration.
  """
  @spec config() :: map()
  def config do
    Application.get_env(:prismatic_nabla, :normative_prevention, @default_config)
    |> Enum.into(@default_config)
  end

  # ==========================================================================
  # Main API
  # ==========================================================================

  @doc """
  Analyzes text for normative language violations.

  Returns a comprehensive analysis including all detected violations,
  severity scores, and suggestions for improvement.

  ## Options

  - `:context` - Additional context for analysis (e.g., domain, audience)
  - `:strict` - Override enforcement level to strict mode
  - `:include_suggestions` - Include rewrite suggestions (default: true)

  ## Examples

      iex> NormativePrevention.analyze("The user definitely wants this feature")
      {:ok, %{
        violations: [%{type: :absolute_claim, matched_text: "definitely", ...}],
        epistemic_safety_score: 0.65,
        is_safe: false,
        ...
      }}

      iex> NormativePrevention.analyze("The data suggests possible interest")
      {:ok, %{violations: [], is_safe: true, epistemic_safety_score: 1.0}}

  """
  @spec analyze(text(), keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze(text, opts \\ []) when is_binary(text) do
    context = Keyword.get(opts, :context, %{})
    include_suggestions = Keyword.get(opts, :include_suggestions, true)

    with {:ok, tokens} <- tokenize(text),
         {:ok, violations} <- PatternMatcher.find_violations(tokens, text, context),
         {:ok, scored} <- ConfidenceScorer.score_violations(violations, context) do
      analysis = build_analysis(text, scored, include_suggestions)
      {:ok, analysis}
    end
  end

  @doc """
  Reframes text to remove normative language while preserving meaning.

  Applies epistemic hedging and uncertainty preservation to transform
  authoritative statements into appropriately qualified claims.

  ## Options

  - `:preserve_intent` - Maintain original communication intent (default: true)
  - `:hedging_level` - Level of epistemic hedging to apply (:minimal | :moderate | :strong)
  - `:context` - Domain context for appropriate terminology

  ## Examples

      iex> NormativePrevention.reframe("You must update your password")
      {:ok, %{
        original: "You must update your password",
        reframed: "Consider updating your password for enhanced security",
        changes: [%{from: "must", to: "Consider ... for", reason: "imperative_softening"}]
      }}

      iex> NormativePrevention.reframe("This is definitely the best approach")
      {:ok, %{
        reframed: "This appears to be a strong approach based on available evidence"
      }}

  """
  @spec reframe(text(), keyword()) :: {:ok, reframe_result()} | {:error, term()}
  def reframe(text, opts \\ []) when is_binary(text) do
    with {:ok, analysis} <- analyze(text, opts) do
      if analysis.is_safe do
        {:ok, %{original: text, reframed: text, changes: [], confidence: 1.0}}
      else
        Rewriter.reframe_text(text, analysis.violations, opts)
      end
    end
  end

  @doc """
  Checks if text passes epistemic safety requirements.

  Quick check for use in guards and validations.

  ## Examples

      iex> NormativePrevention.is_safe?("This might be useful")
      true

      iex> NormativePrevention.is_safe?("You must do this immediately")
      false

  """
  @spec is_safe?(text()) :: boolean()
  def is_safe?(text) when is_binary(text) do
    case analyze(text, include_suggestions: false) do
      {:ok, %{is_safe: safe}} -> safe
      _ -> false
    end
  end

  @doc """
  Filters a stream of text, ensuring all outputs are epistemically safe.

  Applies real-time analysis and optional reframing to streaming text.

  ## Options

  - `:on_violation` - Action when violation detected (:reframe | :block | :warn)
  - `:buffer_size` - Token buffer for context-aware analysis

  """
  @spec filter_stream(Enumerable.t(), keyword()) :: Enumerable.t()
  def filter_stream(stream, opts \\ []) do
    StreamFilter.filter(stream, opts)
  end

  # ==========================================================================
  # Pattern Categories
  # ==========================================================================

  @doc """
  Returns all registered forbidden patterns with their metadata.
  """
  @spec forbidden_patterns() :: [map()]
  def forbidden_patterns do
    [
      # Absolute Claims (CRITICAL)
      %{
        pattern:
          ~r/\b(definitely|certainly|absolutely|undoubtedly|unquestionably|without doubt|clearly|obviously)\b/i,
        type: :absolute_claim,
        severity: :critical,
        explanation: "Absolute certainty claims violate epistemic humility",
        suggestion_template: "Based on current evidence, it appears that..."
      },
      %{
        pattern: ~r/\b(always|never|every time|without exception|invariably|constantly)\b/i,
        type: :temporal_absolutism,
        severity: :high,
        explanation: "Temporal absolutes rarely reflect reality",
        suggestion_template: "In most observed cases... / Typically..."
      },

      # Imperative Commands (HIGH)
      %{
        pattern:
          ~r/\b(you must|you should|you have to|you need to|you ought to|you are required to)\b/i,
        type: :imperative_command,
        severity: :high,
        explanation: "Imperative commands impose authority without justification",
        suggestion_template: "Consider... / It may be beneficial to..."
      },
      %{
        pattern: ~r/\b(do this|don't do|stop doing|start doing|never do|always do)\b/i,
        type: :imperative_command,
        severity: :high,
        explanation: "Direct commands lack appropriate qualification",
        suggestion_template: "One approach might be to..."
      },

      # False Certainty (HIGH)
      %{
        pattern: ~r/\bthe (truth|fact|reality) is\b/i,
        type: :false_certainty,
        severity: :high,
        explanation: "Claims to absolute truth undermine epistemic integrity",
        suggestion_template: "Current understanding suggests..."
      },
      %{
        pattern: ~r/\bit is (clear|evident|proven|established) that\b/i,
        type: :false_certainty,
        severity: :high,
        explanation: "Unqualified certainty claims require evidence citation",
        suggestion_template: "Available evidence indicates..."
      },
      %{
        pattern: ~r/\b(the only|there is no other|no alternative)\b/i,
        type: :false_certainty,
        severity: :high,
        explanation: "Exclusionary claims limit possibility space inappropriately",
        suggestion_template: "One prominent option... / A leading approach..."
      },

      # Attribution Errors (MEDIUM)
      %{
        pattern: ~r/\b(they want|they think|they believe|they feel|they intend|they desire)\b/i,
        type: :attribution_error,
        severity: :medium,
        explanation: "Mind-reading attributions lack epistemic grounding",
        suggestion_template: "Their behavior suggests they may... / Based on signals..."
      },
      %{
        pattern: ~r/\b(everyone knows|everybody thinks|nobody believes|all people)\b/i,
        type: :attribution_error,
        severity: :medium,
        explanation: "Universal attribution lacks empirical basis",
        suggestion_template: "Many people appear to... / Common perception seems..."
      },

      # Overgeneralization (MEDIUM)
      %{
        pattern:
          ~r/\b(all|none|every|no one|everyone|nobody|everything|nothing)\s+\w+\s+(is|are|was|were|will|would)\b/i,
        type: :overgeneralization,
        severity: :medium,
        explanation: "Overgeneralizations ignore variance and edge cases",
        suggestion_template: "In many cases... / A significant portion..."
      },
      %{
        pattern: ~r/\b(this proves|this shows conclusively|this demonstrates definitively)\b/i,
        type: :overgeneralization,
        severity: :medium,
        explanation: "Definitive proof claims require rigorous methodology",
        suggestion_template: "This evidence supports... / This suggests..."
      },

      # Modal Authority (MEDIUM)
      %{
        pattern: ~r/\b(it is (wrong|right|correct|incorrect) to)\b/i,
        type: :modal_authority,
        severity: :medium,
        explanation: "Moral absolutism requires explicit value framework",
        suggestion_template: "From [perspective], this approach may be preferable..."
      },
      %{
        pattern: ~r/\b(the (best|worst|optimal|correct) (way|approach|method|solution))\b/i,
        type: :modal_authority,
        severity: :medium,
        explanation: "Superlative claims lack context qualification",
        suggestion_template: "An effective approach given these constraints..."
      }
    ]
  end

  @doc """
  Returns epistemic hedging phrases for safe alternatives.
  """
  @spec hedging_phrases() :: map()
  def hedging_phrases do
    %{
      certainty_reducers: [
        "appears to",
        "seems to",
        "suggests",
        "indicates",
        "may",
        "might",
        "could",
        "possibly",
        "potentially",
        "likely"
      ],
      evidence_qualifiers: [
        "based on available data",
        "according to current evidence",
        "from what we can observe",
        "given the signals",
        "as far as the data shows"
      ],
      perspective_markers: [
        "from this perspective",
        "in this context",
        "under these conditions",
        "within this framework",
        "given these constraints"
      ],
      confidence_levels: [
        {"high confidence", "strong evidence suggests"},
        {"medium confidence", "available data indicates"},
        {"low confidence", "preliminary signals suggest"},
        {"uncertain", "there may be some indication that"}
      ],
      temporal_softeners: [
        "currently",
        "at present",
        "as of now",
        "in recent observations",
        "historically"
      ]
    }
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp tokenize(text) do
    # Simple whitespace tokenization with position tracking
    tokens =
      text
      |> String.split(~r/\s+/, include_captures: true)
      |> Enum.reduce({[], 0}, fn token, {acc, pos} ->
        token_length = String.length(token)
        token_data = %{text: token, start: pos, end: pos + token_length}
        {[token_data | acc], pos + token_length}
      end)
      |> elem(0)
      |> Enum.reverse()

    {:ok, tokens}
  end

  defp build_analysis(text, scored_violations, include_suggestions) do
    violation_count = length(scored_violations)
    severity_score = calculate_severity_score(scored_violations)
    epistemic_safety_score = 1.0 - severity_score

    cfg = config()
    is_safe = epistemic_safety_score >= cfg.confidence_threshold

    suggestions =
      if include_suggestions do
        Enum.map(scored_violations, fn v ->
          Map.get(v, :suggestion, generate_suggestion(v))
        end)
        |> Enum.reject(&is_nil/1)
      else
        []
      end

    %{
      input: text,
      violations: scored_violations,
      violation_count: violation_count,
      severity_score: severity_score,
      epistemic_safety_score: epistemic_safety_score,
      is_safe: is_safe,
      suggestions: suggestions,
      metadata: %{
        analyzed_at: DateTime.utc_now(),
        enforcement_level: cfg.enforcement_level,
        character_count: String.length(text),
        token_count: length(String.split(text))
      }
    }
  end

  defp calculate_severity_score([]), do: 0.0

  defp calculate_severity_score(violations) do
    weights = %{
      critical: 0.4,
      high: 0.25,
      medium: 0.15,
      low: 0.1,
      info: 0.05
    }

    total_weight =
      violations
      |> Enum.map(fn v -> Map.get(weights, v.severity, 0.1) end)
      |> Enum.sum()

    # Normalize to 0-1 range, cap at 1.0
    min(1.0, total_weight)
  end

  defp generate_suggestion(violation) do
    case violation.type do
      :absolute_claim ->
        "Consider replacing '#{violation.matched_text}' with epistemic qualifier (e.g., 'appears to', 'suggests')"

      :imperative_command ->
        "Soften the imperative by using suggestive language (e.g., 'Consider...', 'It may help to...')"

      :false_certainty ->
        "Qualify the claim with evidence attribution (e.g., 'Based on current data...', 'Evidence suggests...')"

      :attribution_error ->
        "Avoid mind-reading; describe observable behavior instead (e.g., 'behavior suggests...')"

      :overgeneralization ->
        "Add scope qualifiers (e.g., 'In many cases...', 'Often...')"

      :modal_authority ->
        "Specify the value framework or perspective for the judgment"

      _ ->
        nil
    end
  end
end
