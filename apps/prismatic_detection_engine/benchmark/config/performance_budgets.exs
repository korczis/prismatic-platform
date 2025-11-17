# Performance Budgets Configuration
# Detection Engine Benchmark Suite
#
# This file defines performance budgets and thresholds for automated
# regression detection and quality gates.
#
# All times are in milliseconds (ms)

%{
  # Configuration version for backward compatibility
  version: "1.0.0",
  last_updated: "2025-11-17",

  # ============================================================================
  # PERFORMANCE BUDGETS
  # ============================================================================
  #
  # These are the target maximum latencies for each benchmark scenario.
  # Budgets are enforced in CI/CD pipelines.
  #
  # Format: "Benchmark Name" => target_ms
  #
  performance_budgets: %{
    # Vector A: Entity Detection & Correlation
    "Entity Detection (Small)" => 50,
    "Entity Detection (Medium)" => 50,
    "Entity Detection (Large)" => 50,

    # Vector B: Threat Detection & Analysis
    "Threat Detection (5 indicators)" => 100,
    "Threat Detection (20 indicators)" => 100,
    "Threat Detection (50 indicators)" => 100,

    # Vector C: Data Quality Validation
    "Quality Validation (Small dataset)" => 20,
    "Quality Validation (Medium dataset)" => 20,
    "Quality Validation (Large dataset)" => 20,

    # Vector D: Pattern & Anomaly Detection
    "Pattern Detection (Small data)" => 200,
    "Pattern Detection (Medium data)" => 200,
    "Pattern Detection (Large data)" => 200,

    # Vector E: Competitive Intelligence
    "Competitive Analysis (Basic)" => 500,
    "Competitive Analysis (Standard)" => 500,
    "Competitive Analysis (Comprehensive)" => 500,

    # Unified Detection (Multiple Vectors)
    "Unified Detection (Entity only)" => 100,
    "Unified Detection (2 vectors)" => 300,
    "Unified Detection (All 5 vectors)" => 1000
  },

  # ============================================================================
  # REGRESSION THRESHOLDS
  # ============================================================================
  #
  # Thresholds for detecting performance regressions
  #
  regression_thresholds: %{
    # Standard regression: >20% slower than baseline
    # Status: WARNING
    # Action: Alert team, investigate
    standard: 0.20,

    # Critical regression: >50% slower than baseline
    # Status: CRITICAL
    # Action: Block merge, immediate investigation required
    critical: 0.50,

    # Improvement threshold: >10% faster than baseline
    # Status: IMPROVEMENT
    # Action: Log improvement, consider updating baseline
    improvement: -0.10
  },

  # ============================================================================
  # BUDGET TOLERANCE
  # ============================================================================
  #
  # Additional tolerance for performance budgets
  # Budgets are considered exceeded when: actual > budget * (1 + tolerance)
  #
  budget_tolerance: 0.20,  # 20% over budget before failing

  # ============================================================================
  # CI/CD PROFILES
  # ============================================================================
  #
  # Different benchmark profiles for different environments
  #
  profiles: %{
    # Local development profile
    # Fast iteration, HTML output
    local: %{
      time: 5,              # seconds per benchmark
      warmup: 2,            # warmup seconds
      memory_time: 2,       # memory measurement time
      formatters: [:console, :html],
      save_baseline: false,
      compare_baseline: false
    },

    # CI/CD profile
    # Fast execution, multiple outputs, regression detection
    ci: %{
      time: 3,              # seconds per benchmark
      warmup: 1,            # warmup seconds
      memory_time: 1,       # memory measurement time
      formatters: [:console, :html, :json],
      save_baseline: false,
      compare_baseline: true
    },

    # Production-like profile
    # Comprehensive benchmarking, accurate measurements
    production_like: %{
      time: 30,             # seconds per benchmark
      warmup: 5,            # warmup seconds
      memory_time: 5,       # memory measurement time
      formatters: [:console, :html, :json],
      save_baseline: true,
      compare_baseline: true
    }
  },

  # ============================================================================
  # ALERTING CONFIGURATION
  # ============================================================================
  #
  # Configure alerting behavior for performance issues
  #
  alerting: %{
    # Enable/disable alerting
    enabled: true,

    # Alert channels
    channels: [
      :telemetry,          # Emit telemetry events
      :logger,             # Log to application logger
      # :slack,            # Slack webhook (requires configuration)
      # :email,            # Email notifications (requires configuration)
      # :pagerduty         # PagerDuty (for critical only, requires configuration)
    ],

    # Alert on different severity levels
    severity_levels: %{
      critical: %{
        enabled: true,
        channels: [:telemetry, :logger],  # Add :pagerduty for production
        block_merge: true
      },
      warning: %{
        enabled: true,
        channels: [:telemetry, :logger],
        block_merge: false
      },
      improvement: %{
        enabled: true,
        channels: [:telemetry, :logger],
        block_merge: false
      }
    }
  },

  # ============================================================================
  # BASELINE MANAGEMENT
  # ============================================================================
  #
  # Configuration for baseline storage and versioning
  #
  baseline_management: %{
    # Default baseline file location
    default_baseline: "apps/prismatic_detection_engine/benchmark/results/latest_baseline.json",

    # Baseline versioning
    versioned_baselines: true,
    baseline_archive: "apps/prismatic_detection_engine/benchmark/results/baselines/",

    # Baseline retention
    max_baselines: 10,     # Keep last 10 baselines
    retention_days: 90     # Delete baselines older than 90 days
  },

  # ============================================================================
  # REPORTING
  # ============================================================================
  #
  # Configuration for benchmark reporting and artifacts
  #
  reporting: %{
    # Results directory structure
    results_base_dir: "apps/prismatic_detection_engine/benchmark/results",
    results_dir_format: "%Y-%m-%dT%H%M%SZ",  # ISO 8601 timestamp

    # Output formats
    formats: %{
      html: true,          # Interactive HTML reports
      json: true,          # Machine-readable JSON
      markdown: true,      # Markdown summaries
      csv: false           # CSV export (optional)
    },

    # Artifact retention
    artifact_retention: %{
      ci_artifacts_days: 30,        # CI artifacts retention
      manual_artifacts_days: 90,    # Manual run artifacts
      baseline_artifacts_days: 365  # Baseline retention
    }
  },

  # ============================================================================
  # PERFORMANCE TARGETS
  # ============================================================================
  #
  # Long-term performance improvement goals
  #
  performance_targets: %{
    # Phase 1: Current baseline (established)
    phase_1: %{
      entity_detection_ms: 50,
      threat_analysis_ms: 100,
      quality_validation_ms: 20,
      pattern_detection_ms: 200,
      competitive_analysis_ms: 500,
      unified_detection_ms: 1000
    },

    # Phase 2: 2x improvement (target: Q1 2026)
    phase_2: %{
      entity_detection_ms: 25,
      threat_analysis_ms: 50,
      quality_validation_ms: 10,
      pattern_detection_ms: 100,
      competitive_analysis_ms: 250,
      unified_detection_ms: 500
    },

    # Phase 3: 5x improvement (target: Q2 2026)
    phase_3: %{
      entity_detection_ms: 10,
      threat_analysis_ms: 20,
      quality_validation_ms: 4,
      pattern_detection_ms: 40,
      competitive_analysis_ms: 100,
      unified_detection_ms: 200
    },

    # Phase 4: 10x improvement (target: Q4 2026)
    phase_4: %{
      entity_detection_ms: 5,
      threat_analysis_ms: 10,
      quality_validation_ms: 2,
      pattern_detection_ms: 20,
      competitive_analysis_ms: 50,
      unified_detection_ms: 100
    }
  },

  # ============================================================================
  # ENVIRONMENT-SPECIFIC BUDGETS
  # ============================================================================
  #
  # Different performance budgets for different environments
  #
  environment_budgets: %{
    # Development environment (more lenient)
    development: %{
      multiplier: 1.5,     # 50% more lenient
      enforce_budgets: false
    },

    # Staging environment (same as production)
    staging: %{
      multiplier: 1.0,
      enforce_budgets: true
    },

    # Production environment (strict)
    production: %{
      multiplier: 1.0,
      enforce_budgets: true
    }
  },

  # ============================================================================
  # TELEMETRY CONFIGURATION
  # ============================================================================
  #
  # Telemetry event configuration for monitoring
  #
  telemetry: %{
    # Enable telemetry events
    enabled: true,

    # Event prefixes
    event_prefix: [:prismatic, :benchmark],

    # Events to emit
    events: [
      :complete,           # Benchmark run completed
      :comparison,         # Comparison completed
      :alert,              # Performance alert
      :regression,         # Regression detected
      :improvement         # Improvement detected
    ]
  }
}
