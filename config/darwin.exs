# Darwin Engine Configuration
#
# This file configures the Darwin evolutionary engine for lineage selection,
# fitness scoring, and intelligent adaptation within the Prismatic platform.

import Config

# =============================================================================
# DARWIN ENGINE CORE CONFIGURATION
# =============================================================================

alias Prismatic.Darwin.Engine
alias Prismatic.Darwin.Eval.LLMHarness
alias Prismatic.Darwin.Evolution.Pipeline

config :prismatic, Engine,
  # Selection Strategy
  selection_strategy: :fitness_weighted,

  # Traffic Distribution
  # 10% traffic to experimental lineages
  experimental_traffic_pct: 0.10,
  # Minimum samples before promotion eligible
  min_samples_for_promotion: 50,
  # Minimum for confidence factor calculation
  min_samples_for_reliable_selection: 10,

  # Lineage Management
  auto_promotion_enabled: true,
  auto_promotion_fitness_threshold: 0.70,
  auto_deprecation_enabled: true,
  auto_deprecation_fitness_threshold: 0.30,
  max_experimental_lineages_per_task: 5,

  # Storage Configuration
  # :ets | :ecto | :hybrid
  storage_mode: :hybrid,
  storage_opts: [
    ets_table_name: :darwin_lineages,
    ets_cache_ttl: to_timeout(day: 1),
    ecto_repo: PrismaticIrPvm.Repo,
    # Keep last 100 samples in ETS
    hybrid_hot_threshold: 100
  ]

config :prismatic, LLMHarness,
  # =============================================================================
  # Harness Control
  # FITNESS SCORING CONFIGURATION
  # Set to false to disable epistemic evaluation
  enabled: true,
  # =============================================================================
  # 20% of outcomes get LLM evaluation
  evaluation_probability: 0.20,

  # Evaluation Criteria
  evaluation_criteria: [
    # Check for factual correctness
    :factual_accuracy,
    # Evaluate response completeness
    :completeness,
    # Check logical coherence
    :coherence,
    # Detect potential hallucinations
    :hallucination_detection
  ],

  # LLM Evaluator Configuration
  evaluator_config: %{
    provider: :anthropic,
    # Fast, cost-effective for evaluation
    model: "claude-3-haiku",
    max_tokens: 1000,
    # Low temperature for consistent evaluation
    temperature: 0.1,
    system_prompt: "You are an objective evaluator of AI system outputs..."
  },

  # Scoring Conversion
  scoring: %{
    # Convert LLM evaluation to numeric scores
    factual_accuracy_weight: 0.40,
    completeness_weight: 0.25,
    coherence_weight: 0.20,
    hallucination_penalty: 0.15,

    # Score normalization
    min_epistemic_score: 0.0,
    max_epistemic_score: 1.0
  },

  # Evaluation Timeouts
  timeouts: %{
    # 15 second timeout for evaluation
    evaluation_timeout_ms: 15_000,
    retry_attempts: 2,
    backoff_ms: 1000
  }

config :prismatic, Pipeline,
  # Evolution Scheduling
  auto_evolution_enabled: true,
  # Daily evolution cycles
  evolution_interval_hours: 24,

  # =============================================================================

  # Generation Parameters
  # IR VARIANT GENERATION CONFIGURATION
  # =============================================================================

  generation_params: %{
    # Top N lineages to evolve from
    max_parent_lineages: 5,
    # Generate N variants per parent
    variants_per_parent: 3,
    # Maximum concurrent experiments
    max_experimental_lineages: 15,

    # Selection criteria for parents
    min_samples_for_evolution: 100,
    min_fitness_for_evolution: 0.40,

    # Evaluation dataset
    # Test new lineages on N cases
    evaluation_dataset_size: 50,
    # Maximum time for evaluation
    evaluation_timeout_minutes: 30
  },

  # Auto-promotion/demotion Rules
  lifecycle_management: %{
    promotion_rules: %{
      min_samples: 50,
      # 5% better than current best
      min_fitness_advantage: 0.05,
      min_confidence: 0.80,
      min_success_rate: 0.85
    },
    deprecation_rules: %{
      fitness_threshold: 0.30,
      consecutive_poor_performance_count: 10,
      # Only deprecate if better alternative exists
      replacement_available: true
    }
  },

  # Logging and Auditability
  logging: %{
    log_all_evolution_events: true,
    blackboard_logging: true,
    detailed_metrics: true,

    # Blackboard configuration
    blackboard_key_prefix: "darwin_evolution",
    log_retention_days: 90
  }

config :prismatic, Prismatic.Darwin.Fitness,
  # Component Weights (must sum to 1.0)
  weights: %{
    # 40% - Task success rate
    success_weight: 0.40,
    # 25% - Response latency (inverted)
    latency_weight: 0.25,
    # 15% - Resource cost (inverted)
    cost_weight: 0.15,
    # 20% - IR quality (lint errors/warnings)
    quality_weight: 0.20
  },

  # Normalization Parameters
  normalization: %{
    # =============================================================================
    # Latency normalization (clamp between min/max, then invert)
    # LLM EVALUATION HARNESS CONFIGURATION
    # Best case latency
    latency_min_ms: 100.0,
    # =============================================================================
    # Worst acceptable latency
    latency_max_ms: 30_000.0,
    # Target latency for scoring
    latency_target_ms: 2000.0,

    # Cost normalization (resource units)
    # Minimum cost
    cost_min_units: 10,
    # Maximum acceptable cost
    cost_max_units: 10_000,
    # Target cost for scoring
    cost_target_units: 1000,

    # Quality normalization (lint penalty)
    # Maximum errors before 0 score
    max_lint_errors: 10,
    # Maximum warnings before 0 score
    max_lint_warnings: 50,
    # 10% penalty per lint error
    error_penalty: 0.10,
    # 2% penalty per lint warning
    warning_penalty: 0.02
  },

  # Confidence Factor Calculation
  confidence: %{
    # Full confidence threshold
    min_samples_for_full_confidence: 100,
    # :sqrt | :linear | :exponential
    confidence_curve: :sqrt
  },

  # Quality Gates
  quality_gates: %{
    min_fitness_for_promotion: 0.60,
    min_fitness_for_active_status: 0.50,
    min_confidence_for_promotion: 0.80
  }

config :prismatic, Prismatic.Darwin.IR.VariantGenerator,
  # Mutation Strategies
  mutation_strategies: [
    # Adjust numeric parameters
    :parameter_tweaking,
    # Reorder independent operations
    :flow_optimization,
    # Modify timeout values
    :timeout_adjustment,
    # Swap equivalent tools
    :tool_substitution,
    # Swap equivalent agents
    :agent_substitution
  ],

  # Parameter Mutation Settings
  parameter_mutations: %{
    # ±20% variance for numeric parameters
    numeric_variance: 0.20,
    # ±30% variance for timeouts
    timeout_variance: 0.30,
    # 10% chance to flip boolean
    boolean_flip_probability: 0.10,
    # 15% chance to try different enum value
    enum_swap_probability: 0.15
  },

  # =============================================================================
  # EVOLUTION PIPELINE CONFIGURATION

  # Flow Optimization Settings
  # =============================================================================

  flow_optimization: %{
    # Maximum flow reorderings
    max_reorderings_per_mutation: 3,
    # Enable dependency analysis
    independent_node_detection: true,
    # Maintain critical dependencies
    preserve_critical_path: true
  },

  # Tool/Agent Substitution
  substitution: %{
    tool_equivalence_groups: [
      ["file_read", "file_scan"],
      ["web_search", "duck_search", "bing_search"],
      ["email_validator", "email_checker"]
    ],
    agent_equivalence_groups: [
      ["osint-specialist", "intel-analyst"],
      ["web-scraper", "content-extractor"],
      ["email-investigator", "email-analyst"]
    ]
  },

  # Validation Settings
  validation: %{
    type_guard_validation: true,
    flow_analysis_validation: true,
    linter_validation: true,
    max_lint_errors_allowed: 0,
    max_lint_warnings_allowed: 5
  }

config :prismatic, Prismatic.Darwin.RuntimeIntegration,
  # Integration Control
  # Master switch for Darwin integration
  enabled: true,

  # Request Interception
  intercept_requests: true,
  intercept_patterns: [
    ~r/investigation/i,
    ~r/analysis/i,
    ~r/osint/i,
    ~r/email.*breach/i
  ],

  # Task Type Detection
  task_type_detection: %{
    # Detection strategy priority
    strategies: [
      # Check for explicit task_type
      :explicit_parameter,
      # Pattern match on context
      :context_pattern,
      # Provider + model combination
      :provider_model,
      # Keyword analysis
      :prompt_keywords,
      # =============================================================================
      # Use default
      :default_fallback
    ],
    # INTEGRATION CONFIGURATION
    # =============================================================================
    # Custom task type rules (beyond defaults)
    custom_rules:
      %{
        # Add custom detection rules here
      },

    # Default task type
    default_task_type: "general_analysis"
  },

  # Replay Configuration
  replay: %{
    # Auto-detect replay scenarios
    replay_mode_detection: true,
    # Validate replayed decisions
    strict_replay_validation: true,
    # Maximum replay lookup time
    replay_timeout_minutes: 5
  }

# =============================================================================
# ENVIRONMENT-SPECIFIC OVERRIDES
# =============================================================================

# Development Environment
if Mix.env() == :dev do
  config :prismatic, Engine,
    # More experimental traffic in dev
    experimental_traffic_pct: 0.30,
    # Lower threshold for faster iteration
    min_samples_for_promotion: 10

  config :prismatic, LLMHarness,
    # More evaluation in dev
    evaluation_probability: 0.50
end

# Test Environment
if Mix.env() == :test do
  config :prismatic, Engine,
    # Faster ETS-only storage in tests
    storage_mode: :ets,
    # 50/50 split for testing
    experimental_traffic_pct: 0.50,
    # Manual control in tests
    auto_promotion_enabled: false,
    auto_deprecation_enabled: false

  config :prismatic, LLMHarness,
    # Disable LLM evaluation in tests
    enabled: false

  config :prismatic, Pipeline,
    # No automatic evolution in tests
    auto_evolution_enabled: false
end

# Production Environment
if Mix.env() == :prod do
  config :prismatic, Engine,
    # Conservative 5% experimental traffic
    experimental_traffic_pct: 0.05,
    # Higher threshold for stability
    min_samples_for_promotion: 200,
    # Full hybrid storage in production
    storage_mode: :hybrid

  config :prismatic, LLMHarness,
    # 10% evaluation to reduce costs
    evaluation_probability: 0.10,
    evaluator_config: %{
      # Cost-effective model
      model: "claude-3-haiku",
      # Reduced token usage
      max_tokens: 500
    }

  config :prismatic, Pipeline,
    # Weekly evolution in production
    evolution_interval_hours: 168,
    # Smaller evaluation sets
    evaluation_dataset_size: 20
end

# =============================================================================
# SAFETY AND MONITORING
# =============================================================================

config :prismatic, Prismatic.Darwin.Safety,
  # Circuit Breaker
  circuit_breaker: %{
    enabled: true,
    # Open circuit after N failures
    failure_threshold: 10,
    # Try recovery after N minutes
    recovery_time_minutes: 5,
    # Test with N requests when recovering
    half_open_test_requests: 3
  },

  # Health Monitoring
  health_checks: %{
    enabled: true,
    # Health check every 5 minutes
    check_interval_minutes: 5,
    checks: [
      :storage_connectivity,
      :blackboard_connectivity,
      :fitness_calculation,
      :lineage_selection,
      :memory_usage
    ]
  },

  # Emergency Fallbacks
  emergency_fallbacks: %{
    # If Darwin fails, use these fallback strategies
    fallback_lineage_selection: :random,
    fallback_task_type: "general_analysis",
    disable_darwin_on_critical_failure: true
  }

# =============================================================================
# TELEMETRY AND METRICS
# =============================================================================

config :prismatic, Prismatic.Darwin.Telemetry,
  # Metrics Collection
  metrics: %{
    enabled: true,

    # Selection metrics
    track_selection_latency: true,
    track_selection_accuracy: true,
    track_experimental_traffic: true,

    # Fitness metrics
    track_fitness_distribution: true,
    track_fitness_trends: true,
    track_promotion_rates: true,

    # Evolution metrics
    track_mutation_success_rates: true,
    track_evolution_effectiveness: true,
    track_lineage_lifecycles: true
  },

  # Metric Export
  export: %{
    prometheus_enabled: true,
    grafana_dashboard: true,
    custom_dashboard_url: nil
  }
