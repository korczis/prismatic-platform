import Config

# GenServer Timeout Configuration Module
# Mycelial Node: Timeouts > GenServer
#
# This module provides timeout configurations for GenServer calls,
# varying by environment and operation criticality.

config :prismatic, :timeouts_genserver,
  # Metadata for mycelial network
  __metadata__: %{
    id: :timeouts_genserver,
    category: :timeouts,
    subcategory: :genserver,
    version: "2.0.0",
    dependencies: [],
    dependents: [:agents, :coordination, :storage],
    tags: [:critical, :otp, :processes],
    load_strategy: :eager,
    description: "GenServer call timeout configurations"
  },

  # Environment-specific timeout values
  prod: %{
    call: 10_000,                # Standard call: 10 seconds in production
    call_long: 60_000,           # Long operations: 1 minute
    call_extra_long: 300_000,    # Extra long: 5 minutes
    call_short: 3_000,           # Short operations: 3 seconds
    call_critical: 5_000,        # Critical operations: 5 seconds
    agent_coordination: 30_000,  # Agent coordination: 30 seconds
    memory_operation: 10_000,    # Memory operations: 10 seconds
    registry_operation: 5_000    # Registry operations: 5 seconds
  },

  dev: %{
    call: 5_000,                 # Standard call: 5 seconds in development
    call_long: 30_000,           # Long operations: 30 seconds
    call_extra_long: 120_000,    # Extra long: 2 minutes
    call_short: 2_000,           # Short operations: 2 seconds
    call_critical: 3_000,        # Critical operations: 3 seconds
    agent_coordination: 15_000,  # Agent coordination: 15 seconds
    memory_operation: 5_000,     # Memory operations: 5 seconds
    registry_operation: 3_000    # Registry operations: 3 seconds
  },

  test: %{
    call: 1_000,                 # Standard call: 1 second in tests
    call_long: 5_000,            # Long operations: 5 seconds
    call_extra_long: 10_000,     # Extra long: 10 seconds
    call_short: 500,             # Short operations: 500ms
    call_critical: 1_000,        # Critical operations: 1 second
    agent_coordination: 3_000,   # Agent coordination: 3 seconds
    memory_operation: 1_000,     # Memory operations: 1 second
    registry_operation: 1_000    # Registry operations: 1 second
  }

# GenServer-specific configurations
config :prismatic, :timeouts_genserver_config,
  # Default timeout if not specified
  default: 5_000,

  # Infinity timeout (use with caution!)
  infinity: :infinity,

  # Timeout multipliers for different operation types
  multipliers: %{
    io_bound: 2.0,        # I/O operations take 2x base timeout
    cpu_bound: 1.5,       # CPU operations take 1.5x base timeout
    network_bound: 3.0,   # Network operations take 3x base timeout
    database_bound: 2.5   # Database operations take 2.5x base timeout
  }

# Environment-specific overrides
config :prismatic, :timeouts_genserver_overrides,
  # Development overrides (more lenient for debugging)
  dev: %{
    allow_infinity: true,
    debug_timeout: 300_000  # 5 minutes for debugging
  },

  # Production overrides (strict)
  prod: %{
    allow_infinity: false,
    enforce_timeouts: true,
    max_timeout: 300_000    # Never exceed 5 minutes
  },

  # Test overrides (fast fail)
  test: %{
    allow_infinity: false,
    fast_fail: true,
    max_timeout: 10_000     # Never exceed 10 seconds in tests
  }
