defmodule Prismatic.Autoevolve.ScoringModel do
  @moduledoc """
  INTELLIGENT ISSUE SCORING MODEL
  ==============================

  AI-powered scoring model for ranking GitLab issues by autonomous processability.
  Uses multi-factor analysis with machine learning patterns to identify issues
  most suitable for autonomous evolution cycles.

  ## Scoring Factors

  **IMPACT** (30% weight):
  - Quality improvement potential
  - User experience enhancement
  - Technical debt reduction
  - Performance gains

  **LEVERAGE** (25% weight):
  - Code reusability
  - Pattern applicability
  - Knowledge amplification
  - Ecosystem benefits

  **RISK** (20% weight):
  - Implementation complexity
  - Breaking change potential
  - Rollback difficulty
  - Testing coverage

  **EFFORT** (15% weight):
  - Time to implement
  - Resource requirements
  - Dependencies
  - Validation complexity

  **CONTEXT** (10% weight):
  - Platform state alignment
  - Previous success patterns
  - Timing suitability
  - Resource availability

  ## Scoring Algorithm

  ```
  Final Score = (Impact × 0.30) + (Leverage × 0.25) + (Risk × 0.20) +
                (Effort × 0.15) + (Context × 0.10)

  Range: 0.0 - 1.0 (higher is better for autonomous processing)
  Threshold: 0.7 (minimum score for autonomous processing)
  ```

  ## Issue shape

  `IssueScanner` enriches every issue with `:title`, `:description`, `:labels`,
  `:complexity`, `:priority`, `:estimated_effort` and `:context`, but `score_single_issue/2`
  accepts any map. A missing or nil title or description scores as empty text, missing
  labels as no labels and a missing context as an empty one. A missing or unknown
  `:complexity`, `:estimated_effort` or `:priority` scores as the least favourable known value
  (`:critical`, `:xlarge`, `:low`), so missing data never ranks an issue higher. The scored
  issue reports these fields as given (`nil` when absent), never as the substituted values.
  """

  require Logger

  @type scoring_context :: %{
          current_quality_score: float(),
          previous_cycles: map(),
          platform_state: map(),
          resource_availability: map(),
          recent_patterns: [map()]
        }

  @type scored_issue :: %{
          # Original issue data, as given (nil when the issue lacks the field)
          id: integer() | nil,
          title: String.t() | nil,
          description: String.t() | nil,
          labels: [String.t()] | nil,
          complexity: atom() | nil,
          priority: atom() | nil,
          estimated_effort: atom() | nil,

          # Scoring results
          score: float(),
          impact_score: float(),
          leverage_score: float(),
          risk_score: float(),
          effort_score: float(),
          context_score: float(),

          # Scoring rationale
          scoring_rationale: String.t(),
          autonomous_recommended: boolean(),
          confidence: float()
        }

  # Scoring weights (must sum to 1.0)
  @scoring_weights %{
    impact: 0.30,
    leverage: 0.25,
    risk: 0.20,
    effort: 0.15,
    context: 0.10
  }

  # Minimum score threshold for autonomous processing
  @autonomous_threshold 0.7

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Scores a list of issues for autonomous processing suitability.

  ## Examples

      issues = [
        %{id: 1, title: "Fix typo in README", labels: ["documentation"], complexity: :simple},
        %{id: 2, title: "Add new authentication method", labels: ["feature"], complexity: :complex}
      ]

      context = %{
        current_quality_score: 95.8,
        previous_cycles: %{successful_cycles: 5, failed_cycles: 1}
      }

      scored_issues = ScoringModel.score_issues(issues, context)
      # => [%{id: 1, score: 0.85, autonomous_recommended: true}, ...]
  """
  @spec score_issues([map()], scoring_context()) :: [scored_issue()]
  def score_issues(issues, context \\ %{}) when is_list(issues) do
    issues_count = Enum.count(issues)
    Logger.info("Scoring #{issues_count} issues for autonomous processing")

    scored_issues =
      Enum.map(issues, fn issue ->
        score_single_issue(issue, context)
      end)

    # Sort by score (highest first)
    sorted_issues = Enum.sort_by(scored_issues, & &1.score, :desc)

    Logger.debug(
      "Scored #{issues_count} issues, top score: #{(List.first(sorted_issues) || %{score: 0}).score}"
    )

    sorted_issues
  end

  @doc """
  Scores a single issue with detailed analysis.
  """
  @spec score_single_issue(map(), scoring_context()) :: scored_issue()
  def score_single_issue(given_issue, context \\ %{}) do
    issue = scorable_issue(given_issue)

    # Calculate individual factor scores
    impact_score = calculate_impact_score(issue, context)
    leverage_score = calculate_leverage_score(issue, context)
    risk_score = calculate_risk_score(issue, context)
    effort_score = calculate_effort_score(issue, context)
    context_score = calculate_context_score(issue, context)

    # Calculate weighted final score
    final_score =
      impact_score * @scoring_weights.impact +
        leverage_score * @scoring_weights.leverage +
        risk_score * @scoring_weights.risk +
        effort_score * @scoring_weights.effort +
        context_score * @scoring_weights.context

    # Calculate confidence based on data quality
    confidence = calculate_scoring_confidence(issue)

    # Generate rationale
    rationale =
      generate_scoring_rationale(
        issue,
        %{
          impact: impact_score,
          leverage: leverage_score,
          risk: risk_score,
          effort: effort_score,
          context: context_score,
          final: final_score
        }
      )

    # Build scored issue
    %{
      # Original issue data, as given: a substituted default must not read as issue data.
      id: Map.get(given_issue, :id),
      title: Map.get(given_issue, :title),
      description: Map.get(given_issue, :description),
      labels: Map.get(given_issue, :labels),
      complexity: Map.get(given_issue, :complexity),
      priority: Map.get(given_issue, :priority),
      estimated_effort: Map.get(given_issue, :estimated_effort),

      # Scoring results
      score: round_score(final_score),
      impact_score: round_score(impact_score),
      leverage_score: round_score(leverage_score),
      risk_score: round_score(risk_score),
      effort_score: round_score(effort_score),
      context_score: round_score(context_score),

      # Scoring analysis
      scoring_rationale: rationale,
      autonomous_recommended: final_score >= @autonomous_threshold,
      confidence: round_score(confidence)
    }
  end

  @doc """
  Explains scoring factors and weights.
  """
  @spec explain_scoring_model() :: String.t()
  def explain_scoring_model do
    """
    ## Autonomous Issue Scoring Model

    **Scoring Factors and Weights:**

    1. **Impact (#{@scoring_weights.impact * 100}%)** - Potential positive effect
       - Quality improvement potential
       - User experience enhancement
       - Technical debt reduction
       - Performance gains

    2. **Leverage (#{@scoring_weights.leverage * 100}%)** - Knowledge and pattern reusability
       - Code reusability across platform
       - Pattern applicability to other issues
       - Knowledge amplification effect
       - Ecosystem-wide benefits

    3. **Risk (#{@scoring_weights.risk * 100}%)** - Implementation and rollback safety
       - Implementation complexity and unknowns
       - Breaking change potential
       - Rollback difficulty and safety
       - Testing coverage and validation

    4. **Effort (#{@scoring_weights.effort * 100}%)** - Resource requirements
       - Time to implement and test
       - Resource requirements and availability
       - Dependency complexity
       - Validation and verification effort

    5. **Context (#{@scoring_weights.context * 100}%)** - Platform state alignment
       - Alignment with current platform state
       - Previous success patterns match
       - Timing and resource suitability
       - Strategic priority alignment

    **Autonomous Threshold:** #{@autonomous_threshold}
    **Range:** 0.0 - 1.0 (higher is better)
    """
  end

  # ============================================================================
  # IMPACT SCORING (30% weight)
  # ============================================================================

  defp calculate_impact_score(issue, _context) do
    # Neutral starting point
    base_score = 0.5

    # Quality improvement potential
    quality_impact = assess_quality_impact(issue)
    base_score = base_score + quality_impact * 0.3

    # User experience enhancement
    ux_impact = assess_ux_impact(issue)
    base_score = base_score + ux_impact * 0.25

    # Technical debt reduction
    tech_debt_impact = assess_tech_debt_impact(issue)
    base_score = base_score + tech_debt_impact * 0.25

    # Performance gains
    performance_impact = assess_performance_impact(issue)
    base_score = base_score + performance_impact * 0.2

    # Cap at 1.0
    min(1.0, base_score)
  end

  defp assess_quality_impact(issue) do
    title_text = String.downcase(issue.title)
    description_text = String.downcase(issue.description || "")
    combined_text = title_text <> " " <> description_text

    quality_keywords = [
      "quality",
      "clean",
      "improve",
      "enhance",
      "optimize",
      "refactor",
      "code style",
      "best practice",
      "maintainability",
      "readability",
      "test coverage",
      "documentation",
      "error handling",
      "validation"
    ]

    keyword_matches = Enum.count(quality_keywords, &String.contains?(combined_text, &1))

    label_bonus =
      if Enum.any?(issue.labels, &(&1 in ["code-quality", "improvement", "refactor"])),
        do: 0.2,
        else: 0.0

    # Normalize to 0.0 - 1.0 range
    min(1.0, keyword_matches * 0.1 + label_bonus)
  end

  defp assess_ux_impact(issue) do
    ux_keywords = [
      "user experience",
      "ui",
      "interface",
      "usability",
      "accessibility",
      "performance",
      "speed",
      "responsive",
      "mobile",
      "frontend"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    keyword_matches = Enum.count(ux_keywords, &String.contains?(combined_text, &1))

    label_bonus =
      if Enum.any?(issue.labels, &(&1 in ["ui", "ux", "frontend", "accessibility"])),
        do: 0.3,
        else: 0.0

    min(1.0, keyword_matches * 0.15 + label_bonus)
  end

  defp assess_tech_debt_impact(issue) do
    debt_keywords = [
      "technical debt",
      "legacy",
      "deprecated",
      "outdated",
      "cleanup",
      "remove",
      "eliminate",
      "modernize",
      "upgrade",
      "migration"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    keyword_matches = Enum.count(debt_keywords, &String.contains?(combined_text, &1))

    label_bonus =
      if Enum.any?(issue.labels, &(&1 in ["technical-debt", "cleanup", "modernization"])),
        do: 0.25,
        else: 0.0

    min(1.0, keyword_matches * 0.12 + label_bonus)
  end

  defp assess_performance_impact(issue) do
    performance_keywords = [
      "performance",
      "optimize",
      "speed",
      "memory",
      "cpu",
      "latency",
      "throughput",
      "efficiency",
      "cache",
      "database",
      "query"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    keyword_matches = Enum.count(performance_keywords, &String.contains?(combined_text, &1))

    label_bonus =
      if Enum.any?(issue.labels, &(&1 in ["performance", "optimization"])), do: 0.3, else: 0.0

    min(1.0, keyword_matches * 0.1 + label_bonus)
  end

  # ============================================================================
  # LEVERAGE SCORING (25% weight)
  # ============================================================================

  defp calculate_leverage_score(issue, _context) do
    # Slightly lower starting point
    base_score = 0.4

    # Code reusability potential
    reusability = assess_reusability_potential(issue)
    base_score = base_score + reusability * 0.35

    # Pattern applicability
    pattern_applicability = assess_pattern_applicability(issue)
    base_score = base_score + pattern_applicability * 0.3

    # Knowledge amplification
    knowledge_amplification = assess_knowledge_amplification(issue)
    base_score = base_score + knowledge_amplification * 0.2

    # Ecosystem benefits
    ecosystem_benefits = assess_ecosystem_benefits(issue)
    base_score = base_score + ecosystem_benefits * 0.15

    min(1.0, base_score)
  end

  defp assess_reusability_potential(issue) do
    reusable_keywords = [
      "component",
      "module",
      "utility",
      "helper",
      "function",
      "library",
      "framework",
      "pattern",
      "template",
      "mixin",
      "trait"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    keyword_matches = Enum.count(reusable_keywords, &String.contains?(combined_text, &1))

    # Higher score for documentation and testing improvements (highly reusable patterns)
    label_bonus =
      cond do
        Enum.any?(issue.labels, &(&1 in ["documentation", "tests"])) -> 0.4
        Enum.any?(issue.labels, &(&1 in ["component", "utility", "library"])) -> 0.3
        true -> 0.0
      end

    min(1.0, keyword_matches * 0.1 + label_bonus)
  end

  defp assess_pattern_applicability(issue) do
    # Issues that establish or improve patterns score higher
    pattern_keywords = [
      "pattern",
      "standard",
      "convention",
      "guideline",
      "best practice",
      "template",
      "boilerplate",
      "example",
      "archetype"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    keyword_matches = Enum.count(pattern_keywords, &String.contains?(combined_text, &1))

    # Complexity bonus - moderate complexity often creates good patterns
    complexity_bonus =
      case issue.complexity do
        :moderate -> 0.2
        :simple -> 0.1
        _ -> 0.0
      end

    min(1.0, keyword_matches * 0.15 + complexity_bonus)
  end

  defp assess_knowledge_amplification(issue) do
    learning_keywords = [
      "learn",
      "knowledge",
      "education",
      "tutorial",
      "guide",
      "example",
      "documentation",
      "explanation",
      "understanding",
      "insight"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    keyword_matches = Enum.count(learning_keywords, &String.contains?(combined_text, &1))

    # Documentation issues have high knowledge amplification
    label_bonus =
      if Enum.any?(issue.labels, &(&1 in ["documentation", "tutorial", "guide"])),
        do: 0.4,
        else: 0.0

    min(1.0, keyword_matches * 0.12 + label_bonus)
  end

  defp assess_ecosystem_benefits(issue) do
    ecosystem_keywords = [
      "ecosystem",
      "platform",
      "infrastructure",
      "architecture",
      "system",
      "integration",
      "compatibility",
      "interoperability",
      "standard"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    keyword_matches = Enum.count(ecosystem_keywords, &String.contains?(combined_text, &1))

    # Architecture and infrastructure improvements benefit entire ecosystem
    label_bonus =
      if Enum.any?(issue.labels, &(&1 in ["architecture", "infrastructure", "platform"])),
        do: 0.3,
        else: 0.0

    min(1.0, keyword_matches * 0.1 + label_bonus)
  end

  # ============================================================================
  # RISK SCORING (20% weight) - Higher score = Lower risk
  # ============================================================================

  defp calculate_risk_score(issue, _context) do
    # Start with high score (low risk)
    base_score = 0.8

    # Implementation complexity risk
    complexity_risk = assess_implementation_complexity_risk(issue)
    base_score = base_score - complexity_risk * 0.4

    # Breaking change risk
    breaking_change_risk = assess_breaking_change_risk(issue)
    base_score = base_score - breaking_change_risk * 0.3

    # Rollback difficulty risk
    rollback_risk = assess_rollback_difficulty_risk(issue)
    base_score = base_score - rollback_risk * 0.2

    # Testing coverage risk
    testing_risk = assess_testing_coverage_risk(issue)
    base_score = base_score - testing_risk * 0.1

    max(0.0, base_score)
  end

  defp assess_implementation_complexity_risk(issue) do
    # Higher complexity = higher risk
    complexity_risk =
      case issue.complexity do
        :simple -> 0.1
        :moderate -> 0.3
        :complex -> 0.7
        :critical -> 1.0
        # Unknown complexity carries the risk of the riskiest known one.
        _unknown -> 1.0
      end

    # Additional risk from risky keywords
    risky_keywords = [
      "architecture",
      "refactor",
      "rewrite",
      "migration",
      "database",
      "security",
      "authentication",
      "authorization",
      "breaking",
      "major"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    risky_keyword_count = Enum.count(risky_keywords, &String.contains?(combined_text, &1))

    min(1.0, complexity_risk + risky_keyword_count * 0.1)
  end

  defp assess_breaking_change_risk(issue) do
    breaking_keywords = [
      "breaking",
      "incompatible",
      "deprecate",
      "remove",
      "delete",
      "major version",
      "api change",
      "interface change"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    breaking_keyword_count = Enum.count(breaking_keywords, &String.contains?(combined_text, &1))

    # Labels indicating breaking changes
    label_risk =
      if Enum.any?(issue.labels, &(&1 in ["breaking-change", "major", "deprecation"])),
        do: 0.8,
        else: 0.0

    min(1.0, breaking_keyword_count * 0.2 + label_risk)
  end

  defp assess_rollback_difficulty_risk(issue) do
    # Database and configuration changes are hard to roll back
    difficult_rollback_keywords = [
      "database",
      "migration",
      "schema",
      "configuration",
      "deployment",
      "infrastructure",
      "environment",
      "settings",
      "persist"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))

    difficult_keyword_count =
      Enum.count(difficult_rollback_keywords, &String.contains?(combined_text, &1))

    # Simple changes like documentation are easy to roll back
    easy_rollback_labels = ["documentation", "tests", "style", "formatting"]

    easy_rollback_bonus =
      if Enum.any?(issue.labels, &(&1 in easy_rollback_labels)), do: -0.3, else: 0.0

    max(0.0, difficult_keyword_count * 0.15 + easy_rollback_bonus)
  end

  defp assess_testing_coverage_risk(issue) do
    # Issues affecting areas with poor testing coverage are riskier
    low_coverage_keywords = [
      "ui",
      "frontend",
      "integration",
      "deployment",
      "configuration"
    ]

    high_coverage_keywords = [
      "unit test",
      "spec",
      "test coverage",
      "automated test"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    low_coverage_count = Enum.count(low_coverage_keywords, &String.contains?(combined_text, &1))
    high_coverage_count = Enum.count(high_coverage_keywords, &String.contains?(combined_text, &1))

    # Test-related issues are inherently low risk
    test_bonus = if Enum.any?(issue.labels, &(&1 in ["tests", "testing"])), do: -0.5, else: 0.0

    risk_score = low_coverage_count * 0.1 - high_coverage_count * 0.1 + test_bonus
    max(0.0, min(1.0, risk_score))
  end

  # ============================================================================
  # EFFORT SCORING (15% weight) - Higher score = Lower effort
  # ============================================================================

  defp calculate_effort_score(issue, _context) do
    # Start with moderate score
    base_score = 0.7

    # Time estimation based on complexity and effort
    time_effort = assess_time_effort(issue)
    base_score = base_score - time_effort * 0.4

    # Resource requirements
    resource_effort = assess_resource_requirements(issue)
    base_score = base_score - resource_effort * 0.3

    # Dependency complexity
    dependency_effort = assess_dependency_complexity(issue)
    base_score = base_score - dependency_effort * 0.2

    # Validation effort
    validation_effort = assess_validation_effort(issue)
    base_score = base_score - validation_effort * 0.1

    max(0.0, base_score)
  end

  defp assess_time_effort(issue) do
    # Convert effort estimate to effort score (inverted)
    case issue.estimated_effort do
      # < 1 hour
      :xsmall -> 0.1
      # < 2 hours
      :small -> 0.2
      # 2-8 hours
      :medium -> 0.4
      # 1-3 days
      :large -> 0.7
      # > 3 days
      :xlarge -> 1.0
      # Unknown effort costs as much as the largest known estimate.
      _unknown -> 1.0
    end
  end

  defp assess_resource_requirements(issue) do
    high_resource_keywords = [
      "infrastructure",
      "deployment",
      "environment",
      "server",
      "database",
      "performance",
      "load testing",
      "stress testing"
    ]

    low_resource_keywords = [
      "documentation",
      "comment",
      "typo",
      "style",
      "format",
      "readme"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    high_resource_count = Enum.count(high_resource_keywords, &String.contains?(combined_text, &1))
    low_resource_count = Enum.count(low_resource_keywords, &String.contains?(combined_text, &1))

    resource_score = high_resource_count * 0.15 - low_resource_count * 0.2
    max(0.0, min(1.0, resource_score))
  end

  defp assess_dependency_complexity(issue) do
    dependency_keywords = [
      "dependency",
      "integration",
      "external",
      "third party",
      "api",
      "service",
      "library",
      "framework",
      "compatibility"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))
    dependency_count = Enum.count(dependency_keywords, &String.contains?(combined_text, &1))

    # Self-contained issues have low dependency complexity
    self_contained_labels = ["documentation", "tests", "style", "cleanup"]

    self_contained_bonus =
      if Enum.any?(issue.labels, &(&1 in self_contained_labels)), do: -0.3, else: 0.0

    max(0.0, dependency_count * 0.1 + self_contained_bonus)
  end

  defp assess_validation_effort(issue) do
    # Some types of changes require extensive validation
    high_validation_keywords = [
      "security",
      "performance",
      "compatibility",
      "regression",
      "integration"
    ]

    low_validation_keywords = [
      "documentation",
      "comment",
      "typo",
      "style",
      "format"
    ]

    combined_text = String.downcase(issue.title <> " " <> (issue.description || ""))

    high_validation_count =
      Enum.count(high_validation_keywords, &String.contains?(combined_text, &1))

    low_validation_count =
      Enum.count(low_validation_keywords, &String.contains?(combined_text, &1))

    validation_score = high_validation_count * 0.15 - low_validation_count * 0.2
    max(0.0, min(1.0, validation_score))
  end

  # ============================================================================
  # CONTEXT SCORING (10% weight)
  # ============================================================================

  defp calculate_context_score(issue, context) do
    # Neutral starting point
    base_score = 0.5

    # Platform state alignment
    platform_alignment = assess_platform_alignment(issue, context)
    base_score = base_score + platform_alignment * 0.4

    # Previous success patterns
    success_pattern_match = assess_success_pattern_match(issue, context)
    base_score = base_score + success_pattern_match * 0.3

    # Timing suitability
    timing_suitability = assess_timing_suitability(issue, context)
    base_score = base_score + timing_suitability * 0.2

    # Strategic priority
    strategic_priority = assess_strategic_priority(issue, context)
    base_score = base_score + strategic_priority * 0.1

    min(1.0, base_score)
  end

  defp high_quality?(score) when is_number(score), do: score > 95.0
  defp high_quality?(_unmeasured), do: false

  defp assess_platform_alignment(issue, context) do
    # If quality is high, focus on enhancements
    # If quality is low, focus on fixes and improvements
    # Why: an unmeasured score is nil (AutonomousEngine records none until a gate run yields
    # a verdict), and `nil > 95.0` is true in Erlang term order. Only a measured number may
    # count as high quality.
    if high_quality?(Map.get(context, :current_quality_score)) do
      # High quality - favor enhancements and new features
      if Enum.any?(issue.labels, &(&1 in ["enhancement", "feature", "optimization"])) do
        0.6
      else
        0.3
      end
    else
      # Lower quality - favor bug fixes and improvements
      if Enum.any?(issue.labels, &(&1 in ["bug", "fix", "improvement", "code-quality"])) do
        0.7
      else
        0.2
      end
    end
  end

  defp assess_success_pattern_match(_issue, context) do
    previous_cycles = Map.get(context, :previous_cycles, %{})
    successful_cycles = Map.get(previous_cycles, :successful_cycles, 0)
    total_cycles = Map.get(previous_cycles, :total_cycles, 0)

    if total_cycles == 0 do
      # No history, neutral score
      0.5
    else
      success_rate = successful_cycles / total_cycles

      # If we have high success rate, be more confident
      # If low success rate, be more conservative
      if success_rate > 0.8 do
        # High confidence
        0.7
      else
        # Lower confidence
        0.3
      end
    end
  end

  defp assess_timing_suitability(_issue, _context) do
    # For now, all issues have neutral timing suitability
    # This could be enhanced with calendar integration, release cycles, etc.
    0.5
  end

  defp assess_strategic_priority(issue, _context) do
    # Priority labels indicate strategic importance
    case issue.priority do
      :urgent -> 0.9
      :high -> 0.7
      :normal -> 0.5
      :low -> 0.3
      # Unknown priority weighs no more than :low.
      _unknown -> 0.3
    end
  end

  # ============================================================================
  # UTILITIES
  # ============================================================================

  defp calculate_scoring_confidence(issue) do
    # Base confidence on amount and quality of available data
    confidence_factors = []

    # Title quality
    title_quality = if String.length(issue.title) > 10, do: 0.2, else: 0.1
    confidence_factors = [title_quality | confidence_factors]

    # Description quality
    description_quality =
      case String.length(issue.description || "") do
        len when len > 200 -> 0.3
        len when len > 50 -> 0.2
        len when len > 0 -> 0.1
        _ -> 0.0
      end

    confidence_factors = [description_quality | confidence_factors]

    # Labels quality
    labels_quality = if not Enum.empty?(issue.labels), do: 0.2, else: 0.05
    confidence_factors = [labels_quality | confidence_factors]

    # Context data quality
    context_quality =
      cond do
        Map.has_key?(issue, :context) and Map.get(issue.context, :has_detailed_description, false) ->
          0.2

        Map.has_key?(issue, :related_mrs) ->
          0.1

        true ->
          0.05
      end

    confidence_factors = [context_quality | confidence_factors]

    # Age appropriateness
    age_quality =
      if Map.get(issue.context, :has_recent_activity, false), do: 0.1, else: 0.05

    confidence_factors = [age_quality | confidence_factors]

    # Sum and normalize
    total_confidence = Enum.sum(confidence_factors)
    min(1.0, total_confidence)
  end

  defp generate_scoring_rationale(_issue, scores) do
    rationale_parts = []

    # Impact rationale
    rationale_parts =
      cond do
        scores.impact > 0.7 ->
          ["High impact potential for quality/UX improvements" | rationale_parts]

        scores.impact < 0.3 ->
          ["Limited impact on platform quality" | rationale_parts]

        true ->
          rationale_parts
      end

    # Leverage rationale
    rationale_parts =
      if scores.leverage > 0.7 do
        ["High reusability and pattern applicability" | rationale_parts]
      else
        rationale_parts
      end

    # Risk rationale
    rationale_parts =
      cond do
        scores.risk < 0.3 -> ["Higher implementation risk due to complexity" | rationale_parts]
        scores.risk > 0.8 -> ["Low risk with good rollback safety" | rationale_parts]
        true -> rationale_parts
      end

    # Effort rationale
    rationale_parts =
      cond do
        scores.effort > 0.7 -> ["Low implementation effort required" | rationale_parts]
        scores.effort < 0.3 -> ["Significant implementation effort needed" | rationale_parts]
        true -> rationale_parts
      end

    # Overall recommendation
    final_rationale =
      if scores.final >= @autonomous_threshold do
        "Recommended for autonomous processing"
      else
        "Manual review recommended"
      end

    rationale_parts = [final_rationale | rationale_parts]

    Enum.join(Enum.reverse(rationale_parts), ". ") <> "."
  end

  # Why: every factor reads `issue.field`, so an issue without one of these keys raised
  # KeyError (#2125), while IssueScanner's issues carry them all. The substitutes match no
  # keyword or label, and unknown enum values are handled where they are scored.
  defp scorable_issue(issue) do
    Map.merge(issue, %{
      title: text_or_empty(Map.get(issue, :title)),
      description: text_or_empty(Map.get(issue, :description)),
      labels: list_or_empty(Map.get(issue, :labels)),
      context: map_or_empty(Map.get(issue, :context)),
      complexity: Map.get(issue, :complexity),
      priority: Map.get(issue, :priority),
      estimated_effort: Map.get(issue, :estimated_effort)
    })
  end

  defp text_or_empty(text) when is_binary(text), do: text
  defp text_or_empty(_absent), do: ""

  defp list_or_empty(list) when is_list(list), do: list
  defp list_or_empty(_absent), do: []

  defp map_or_empty(map) when is_map(map), do: map
  defp map_or_empty(_absent), do: %{}

  defp round_score(score) when is_float(score) do
    Float.round(score, 3)
  end

  defp round_score(score), do: score
end
