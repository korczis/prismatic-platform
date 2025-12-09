# Darwin Engine Configuration
#
# This file configures the Darwin evolutionary engine for lineage selection,
# fitness scoring, and intelligent adaptation within the Prismatic platform.

import Config

# =============================================================================
# DARWIN ENGINE CORE CONFIGURATION
# =============================================================================

config :prismatic, Prismatic.Darwin.Engine,
  # Selection Strategy
  selection_strategy: :fitness_weighted,

  # Traffic Distribution
  experimental_traffic_pct: 0.10,        # 10% traffic to experimental lineages
  min_samples_for_promotion: 50,          # Minimum samples before promotion eligible
  min_samples_for_reliable_selection: 10, # Minimum for confidence factor calculation

  # Lineage Management
  auto_promotion_enabled: true,
  auto_promotion_fitness_threshold: 0.70,
  auto_deprecation_enabled: true,
  auto_deprecation_fitness_threshold: 0.30,
  max_experimental_lineages_per_task: 5,

  # Storage Configuration
  storage_mode: :hybrid,  # :ets | :ecto | :hybrid
  storage_opts: [
    ets_table_name: :darwin_lineages,
    ets_cache_ttl: :timer.hours(24),
    ecto_repo: PrismaticIrPvm.Repo,
    hybrid_hot_threshold: 100  # Keep last 100 samples in ETS
  ]

# =============================================================================
# FITNESS SCORING CONFIGURATION
# =============================================================================

config :prismatic, Prismatic.Darwin.Fitness,
  # Component Weights (must sum to 1.0)
  weights: %{
    success_weight: 0.40,      # 40% - Task success rate
    latency_weight: 0.25,      # 25% - Response latency (inverted)
    cost_weight: 0.15,         # 15% - Resource cost (inverted)
    quality_weight: 0.20       # 20% - IR quality (lint errors/warnings)
  },

  # Normalization Parameters
  normalization: %{
    # Latency normalization (clamp between min/max, then invert)
    latency_min_ms: 100.0,     # Best case latency
    latency_max_ms: 30000.0,   # Worst acceptable latency
    latency_target_ms: 2000.0, # Target latency for scoring

    # Cost normalization (resource units)
    cost_min_units: 10,        # Minimum cost
    cost_max_units: 10000,     # Maximum acceptable cost
    cost_target_units: 1000,   # Target cost for scoring

    # Quality normalization (lint penalty)
    max_lint_errors: 10,       # Maximum errors before 0 score
    max_lint_warnings: 50,     # Maximum warnings before 0 score
    error_penalty: 0.10,       # 10% penalty per lint error
    warning_penalty: 0.02      # 2% penalty per lint warning
  },

  # Confidence Factor Calculation
  confidence: %{
    min_samples_for_full_confidence: 100,  # Full confidence threshold
    confidence_curve: :sqrt                # :sqrt | :linear | :exponential
  },

  # Quality Gates
  quality_gates: %{
    min_fitness_for_promotion: 0.60,
    min_fitness_for_active_status: 0.50,
    min_confidence_for_promotion: 0.80
  }

# =============================================================================
# IR VARIANT GENERATION CONFIGURATION
# =============================================================================

config :prismatic, Prismatic.Darwin.IR.VariantGenerator,
  # Mutation Strategies
  mutation_strategies: [
    :parameter_tweaking,      # Adjust numeric parameters
    :flow_optimization,       # Reorder independent operations
    :timeout_adjustment,      # Modify timeout values
    :tool_substitution,       # Swap equivalent tools
    :agent_substitution       # Swap equivalent agents
  ],

  # Parameter Mutation Settings
  parameter_mutations: %{
    numeric_variance: 0.20,   # ±20% variance for numeric parameters
    timeout_variance: 0.30,   # ±30% variance for timeouts
    boolean_flip_probability: 0.10,  # 10% chance to flip boolean
    enum_swap_probability: 0.15      # 15% chance to try different enum value
  },

  # Flow Optimization Settings
  flow_optimization: %{
    max_reorderings_per_mutation: 3,     # Maximum flow reorderings
    independent_node_detection: true,    # Enable dependency analysis
    preserve_critical_path: true         # Maintain critical dependencies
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

# =============================================================================
# LLM EVALUATION HARNESS CONFIGURATION
# =============================================================================

config :prismatic, Prismatic.Darwin.Eval.LLMHarness,
  # Harness Control
  enabled: true,              # Set to false to disable epistemic evaluation
  evaluation_probability: 0.20, # 20% of outcomes get LLM evaluation

  # Evaluation Criteria
  evaluation_criteria: [
    :factual_accuracy,        # Check for factual correctness
    :completeness,            # Evaluate response completeness
    :coherence,               # Check logical coherence
    :hallucination_detection  # Detect potential hallucinations
  ],

  # LLM Evaluator Configuration
  evaluator_config: %{
    provider: :anthropic,
    model: "claude-3-haiku",   # Fast, cost-effective for evaluation
    max_tokens: 1000,
    temperature: 0.1,          # Low temperature for consistent evaluation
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
    evaluation_timeout_ms: 15000,  # 15 second timeout for evaluation
    retry_attempts: 2,
    backoff_ms: 1000
  }

# =============================================================================
# EVOLUTION PIPELINE CONFIGURATION
# =============================================================================

config :prismatic, Prismatic.Darwin.Evolution.Pipeline,
  # Evolution Scheduling
  auto_evolution_enabled: true,
  evolution_interval_hours: 24,    # Daily evolution cycles

  # Generation Parameters
  generation_params: %{
    max_parent_lineages: 5,        # Top N lineages to evolve from
    variants_per_parent: 3,        # Generate N variants per parent
    max_experimental_lineages: 15, # Maximum concurrent experiments

    # Selection criteria for parents
    min_samples_for_evolution: 100,
    min_fitness_for_evolution: 0.40,

    # Evaluation dataset
    evaluation_dataset_size: 50,   # Test new lineages on N cases
    evaluation_timeout_minutes: 30 # Maximum time for evaluation
  },

  # Auto-promotion/demotion Rules
  lifecycle_management: %{
    promotion_rules: %{
      min_samples: 50,
      min_fitness_advantage: 0.05,  # 5% better than current best
      min_confidence: 0.80,
      min_success_rate: 0.85
    },

    deprecation_rules: %{
      fitness_threshold: 0.30,
      consecutive_poor_performance_count: 10,
      replacement_available: true   # Only deprecate if better alternative exists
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

# =============================================================================
# INTEGRATION CONFIGURATION
# =============================================================================

config :prismatic, Prismatic.Darwin.RuntimeIntegration,
  # Integration Control
  enabled: true,               # Master switch for Darwin integration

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
      :explicit_parameter,      # Check for explicit task_type
      :context_pattern,         # Pattern match on context
      :provider_model,          # Provider + model combination
      :prompt_keywords,         # Keyword analysis
      :default_fallback        # Use default
    ],

    # Custom task type rules (beyond defaults)
    custom_rules: %{
      # Add custom detection rules here
    },

    # Default task type
    default_task_type: "general_analysis"
  },

  # Replay Configuration
  replay: %{
    replay_mode_detection: true,   # Auto-detect replay scenarios
    strict_replay_validation: true, # Validate replayed decisions
    replay_timeout_minutes: 5      # Maximum replay lookup time
  }

# =============================================================================
# ENVIRONMENT-SPECIFIC OVERRIDES
# =============================================================================

# Development Environment
if Mix.env() == :dev do
  config :prismatic, Prismatic.Darwin.Engine,
    experimental_traffic_pct: 0.30,  # More experimental traffic in dev
    min_samples_for_promotion: 10    # Lower threshold for faster iteration

  config :prismatic, Prismatic.Darwin.Eval.LLMHarness,
    evaluation_probability: 0.50     # More evaluation in dev
end

# Test Environment
if Mix.env() == :test do
  config :prismatic, Prismatic.Darwin.Engine,
    storage_mode: :ets,              # Faster ETS-only storage in tests
    experimental_traffic_pct: 0.50,  # 50/50 split for testing
    auto_promotion_enabled: false,   # Manual control in tests
    auto_deprecation_enabled: false

  config :prismatic, Prismatic.Darwin.Eval.LLMHarness,
    enabled: false                   # Disable LLM evaluation in tests

  config :prismatic, Prismatic.Darwin.Evolution.Pipeline,
    auto_evolution_enabled: false    # No automatic evolution in tests
end

# Production Environment
if Mix.env() == :prod do
  config :prismatic, Prismatic.Darwin.Engine,
    experimental_traffic_pct: 0.05,  # Conservative 5% experimental traffic
    min_samples_for_promotion: 200,  # Higher threshold for stability
    storage_mode: :hybrid            # Full hybrid storage in production

  config :prismatic, Prismatic.Darwin.Eval.LLMHarness,
    evaluation_probability: 0.10,    # 10% evaluation to reduce costs
    evaluator_config: %{
      model: "claude-3-haiku",       # Cost-effective model
      max_tokens: 500                # Reduced token usage
    }

  config :prismatic, Prismatic.Darwin.Evolution.Pipeline,
    evolution_interval_hours: 168,   # Weekly evolution in production
    evaluation_dataset_size: 20      # Smaller evaluation sets
end

# =============================================================================
# SAFETY AND MONITORING
# =============================================================================

config :prismatic, Prismatic.Darwin.Safety,
  # Circuit Breaker
  circuit_breaker: %{
    enabled: true,
    failure_threshold: 10,          # Open circuit after N failures
    recovery_time_minutes: 5,       # Try recovery after N minutes
    half_open_test_requests: 3      # Test with N requests when recovering
  },

  # Health Monitoring
  health_checks: %{
    enabled: true,
    check_interval_minutes: 5,      # Health check every 5 minutes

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