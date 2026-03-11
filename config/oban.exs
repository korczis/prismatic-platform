# Oban Background Job Processing Configuration
#
# This file configures Oban workers for background job processing across the platform.
#
# Architecture:
# - :prismatic - Main discovery and extraction jobs (already configured in config.exs)
# - :prismatic_czech_courts - Czech crawler jobs (idner.cz, justice.cz, etc.)
# - :prismatic_web - Web-initiated jobs (operations, tactical ops, strategic ops)

import Config

alias Oban.Plugins.Gossip
alias Oban.Plugins.Lifeline
alias Oban.Plugins.Pruner

# Helper function for timeout conversion (must be at module level in config files)
to_timeout = fn
  [{:second, value}] -> value * 1_000
  [{:minute, value}] -> value * 60_000
  [{:hour, value}] -> value * 3_600_000
end

# Configure Oban for ai_drift (AI Drift Detection Jobs) - DISABLED
# Background maintenance, cleanup, and monitoring jobs - DISABLED until apps implemented
# config :app_ai_drift, Oban,
#   repo: AppAiDrift.Repo,
#   plugins: [
#     # Error handling and retries
#     {Lifeline, rescue_after: to_timeout.(minute: 30)},
#
#     # Pruning old jobs (keep 7 days of completed jobs)
#     {Pruner, max_age: 60 * 60 * 24 * 7}
#
#     # Periodic jobs with cron schedule (DISABLED for DD testing)
#     # {Oban.Plugins.Cron,
#     #  crontab: [
#     #    # TTL cleanup job - runs daily at 2 AM
#     #    {"0 2 * * *", AppAiDrift.Jobs.TTLCleanup},
#     #    # Baseline recomputation - runs every hour
#     #    {"0 * * * *", AppAiDrift.Jobs.BaselineComputer},
#     #    # Partition management - runs monthly on the 1st at 3 AM
#     #    {"0 3 1 * *", AppAiDrift.Jobs.PartitionManager}
#     #  ]}
#   ],
#   queues: [
#     # Default queue for general jobs
#     default: [limit: 10, paused: false],
#
#     # Maintenance queue for cleanup and partition jobs
#     maintenance: [limit: 5, paused: false],
#
#     # Critical queue for high-priority jobs
#     critical: [limit: 20, paused: false]
#   ]

# Configure Oban for prismatic_czech_courts (Czech Crawler Jobs)
# PLAT-1222: Oban supervisor for crawlers
config :prismatic_czech_courts, Oban,
  repo: Prismatic.Repo,
  plugins: [
    # Error handling and retries
    {Lifeline, rescue_after: to_timeout.(minute: 30)},

    # Pruning old jobs (keep 7 days of completed jobs)
    {Pruner, max_age: 60 * 60 * 24 * 7},

    # Rate limiting and job management
    {Gossip, interval: to_timeout.(second: 10)}
  ],
  queues: [
    # High priority crawler jobs (full crawls, time-sensitive)
    crawler_priority: [limit: 3, paused: false],

    # Standard crawler jobs (incremental crawls, category crawls)
    crawler: [limit: 5, paused: false],

    # Article processing and enrichment
    article_processing: [limit: 10, paused: false],

    # Place/location data processing
    place_processing: [limit: 5, paused: false]
  ]

# Configure Oban for prismatic_web (Web Operations Jobs)
# PLAT-008, PLAT-006, PLAT-002, PLAT-003, PLAT-010
config :prismatic_web, Oban,
  repo: Prismatic.Repo,
  plugins: [
    # Error handling and retries
    {Lifeline, rescue_after: to_timeout.(minute: 30)},

    # Pruning old jobs (keep 30 days of operation history)
    {Pruner, max_age: 60 * 60 * 24 * 30},

    # Rate limiting and job management
    {Gossip, interval: to_timeout.(second: 10)}
  ],
  queues: [
    # Gray ops tactical operations (medium risk, requires approval)
    gray_ops: [limit: 2, paused: false],

    # Strategic ops long-term campaigns
    strategic_ops: [limit: 3, paused: false],

    # General operation execution
    operations: [limit: 5, paused: false],

    # Playbook execution
    # Development-specific overrides
    playbooks: [limit: 3, paused: false]
  ]

if config_env() == :dev do
  # config :app_ai_drift, Oban,
  #   queues: [
  #     default: [limit: 3],
  #     maintenance: [limit: 2],
  #     critical: [limit: 5]
  #   ]

  # Reduce concurrency in development
  config :prismatic_czech_courts, Oban,
    queues: [
      crawler_priority: [limit: 1],
      crawler: [limit: 2],
      article_processing: [limit: 3],
      place_processing: [limit: 2]
    ]

  config :prismatic_web, Oban,
    queues: [
      gray_ops: [limit: 1],
      strategic_ops: [limit: 1],
      operations: [limit: 2],
      playbooks: [limit: 1]
    ]
end

# Test environment overrides
if config_env() == :test do
  # config :app_ai_drift, Oban,
  #   name: AppAiDrift.Oban,
  #   repo: AppAiDrift.Repo,
  #   testing: :manual

  # Use :manual testing mode for proper test isolation (doesn't start Oban processes)
  # name: ensures unique Oban instances to avoid conflicts between apps
  config :prismatic_czech_courts, Oban,
    name: PrismaticCzechCourts.Oban,
    repo: Prismatic.Repo,
    testing: :manual

  config :prismatic_web, Oban,
    name: PrismaticWeb.Oban,
    repo: Prismatic.Repo,
    # Production overrides
    testing: :manual
end

if config_env() == :prod do
  # ============================================================================
  # PRODUCTION OBAN WORKER REDUCTION (tiered-pool-architecture, 2026-03-11)
  # ============================================================================
  # Total workers reduced from 85 to 26 to operate within the background pool.
  # Reduction plan per instance:
  #   prismatic app (perf_opts):     17→8   (discovery=2, extraction=4, processing=2)
  #   prismatic_czech_courts:        45→11  (priority=2, crawler=2, articles=5, places=2)
  #   prismatic_web:                 23→7   (gray_ops=1, strategic=2, ops=2, playbooks=2)
  # Grand total: 8 + 11 + 7 = 26 workers

  config :prismatic_czech_courts, Oban,
    queues: [
      # Full crawls - time-sensitive, capped to prevent DB saturation during bursts
      crawler_priority: [limit: 2],
      # Incremental crawls and category updates
      crawler: [limit: 2],
      # Article processing and enrichment - highest volume queue, largest reduction
      article_processing: [limit: 5],
      # Place and location data processing
      place_processing: [limit: 2]
    ]

  config :prismatic_web, Oban,
    queues: [
      # Gray ops: medium-risk tactical operations requiring operator approval
      gray_ops: [limit: 1],
      # Strategic ops: long-term campaign coordination
      strategic_ops: [limit: 2],
      # General operation execution
      operations: [limit: 2],
      # Playbook execution
      playbooks: [limit: 2]
    ]
end
