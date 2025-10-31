import Config

# Prismatic Platform - Constants and Limits Configuration
# Extracted numeric constants, limits, and thresholds from codebase
#
# Usage: Application.get_env(:prismatic, :constants)[:category][:key]

config :prismatic, :constants,
  # Memory and storage limits
  memory: %{
    max_file_size: 10_485_760,          # 10 MB
    buffer_size: 5_000,
    queue_length: 1_000,
    cache_limit: 100_000,
    large_list_threshold: 1_000_000
  },

  # Performance thresholds
  performance: %{
    max_concurrency: 5,
    max_network_size: 10_000,
    calibration_samples: 100_000,
    file_count_threshold: 20_000,
    operations_per_second: 1_000
  },

  # Network and connection limits
  network: %{
    max_connections: 100,
    port_range_start: 4000,
    port_range_end: 4999,
    default_port: 4000,
    test_port: 4001,
    meilisearch_port: 7700
  },

  # Database and storage configurations
  database: %{
    connection_pool_size: 10,
    max_rows: 1_000_000,
    batch_size: 5_000,
    pagination_limit: 100,
    index_threshold: 10_000
  },

  # Financial and business constants
  financial: %{
    claim_amount: 2_450_000,
    estimated_costs: 650_000,
    revenue_threshold: 1_000_000,
    budget_limit: 5_000_000
  },

  # Monitoring and alerting thresholds
  monitoring: %{
    alert_threshold: 80,              # percentage
    warning_threshold: 70,            # percentage
    critical_threshold: 95,           # percentage
    sample_rate: 0.1,                 # 10%
    retention_days: 30
  },

  # Rate limiting and throttling
  rate_limiting: %{
    requests_per_minute: 1000,
    requests_per_hour: 50_000,
    burst_size: 100,
    window_size: 60,                  # seconds
    max_retries: 3
  },

  # Version and protocol constants
  versions: %{
    api_version: "2.0",
    protocol_version: "1.0",
    schema_version: "1.2",
    compatibility_version: "2.1"
  },

  # Cryptographic and security constants
  security: %{
    salt_rounds: 12,
    token_length: 32,
    session_duration: 86_400,         # 24 hours in seconds
    refresh_interval: 3_600,          # 1 hour in seconds
    max_login_attempts: 5
  },

  # Mathematical and algorithm constants
  mathematical: %{
    pi: 3.141592653589793,
    euler: 2.718281828459045,
    golden_ratio: 1.618033988749895,
    precision_digits: 10,
    rounding_precision: 2
  },

  # File system and storage constants
  filesystem: %{
    max_filename_length: 255,
    max_path_length: 4096,
    block_size: 4096,
    chunk_size: 1_048_576,            # 1 MB
    max_files_per_directory: 10_000
  },

  # Processing and computation limits
  processing: %{
    max_iterations: 1_000_000,
    convergence_threshold: 0.001,
    timeout_multiplier: 2,
    retry_exponential_base: 2,
    max_depth: 100
  },

  # Agent and AI system constants
  agents: %{
    max_concurrent_agents: 10,
    agent_timeout: 300_000,           # 5 minutes
    max_agent_memory: 1_073_741_824,  # 1 GB
    context_window_size: 4096,
    max_tokens: 100_000
  }

# Environment-specific constant overrides
config :prismatic, :dev_constants,
  memory: %{
    buffer_size: 1_000,               # Smaller for development
    queue_length: 100,
    cache_limit: 10_000
  },
  performance: %{
    max_concurrency: 2,               # Lower for development
    calibration_samples: 1_000
  }

config :prismatic, :prod_constants,
  memory: %{
    buffer_size: 10_000,              # Larger for production
    queue_length: 5_000,
    cache_limit: 1_000_000
  },
  performance: %{
    max_concurrency: 20,              # Higher for production
    calibration_samples: 1_000_000
  }

config :prismatic, :test_constants,
  memory: %{
    buffer_size: 100,                 # Minimal for testing
    queue_length: 10,
    cache_limit: 1_000
  },
  performance: %{
    max_concurrency: 1,               # Single threaded for testing
    calibration_samples: 100
  }

# Size constants in bytes
config :prismatic, :sizes,
  # Bytes
  byte: 1,
  kilobyte: 1_024,
  megabyte: 1_048_576,
  gigabyte: 1_073_741_824,
  terabyte: 1_099_511_627_776,

  # Time in seconds
  second: 1,
  minute: 60,
  hour: 3_600,
  day: 86_400,
  week: 604_800,
  month: 2_592_000,      # 30 days
  year: 31_536_000       # 365 days

# Helper functions for constants
config :prismatic, :constant_helpers,
  # Get environment-specific constant
  get_constant: fn category, key, default ->
    env_constants = case Mix.env() do
      :dev -> Application.get_env(:prismatic, :dev_constants, %{})
      :prod -> Application.get_env(:prismatic, :prod_constants, %{})
      :test -> Application.get_env(:prismatic, :test_constants, %{})
      _ -> %{}
    end

    get_in(env_constants, [category, key]) ||
      get_in(Application.get_env(:prismatic, :constants, %{}), [category, key]) ||
      default
  end,

  # Get constant with default nil
  get_constant_default: fn category, key ->
    env_constants = case Mix.env() do
      :dev -> Application.get_env(:prismatic, :dev_constants, %{})
      :prod -> Application.get_env(:prismatic, :prod_constants, %{})
      :test -> Application.get_env(:prismatic, :test_constants, %{})
      _ -> %{}
    end

    get_in(env_constants, [category, key]) ||
      get_in(Application.get_env(:prismatic, :constants, %{}), [category, key])
  end,

  # Convert size units
  to_bytes: fn size, unit ->
    sizes = Application.get_env(:prismatic, :sizes, %{})
    size * Map.get(sizes, unit, 1)
  end,

  # Convert time units to seconds
  to_seconds: fn time, unit ->
    sizes = Application.get_env(:prismatic, :sizes, %{})
    time * Map.get(sizes, unit, 1)
  end,

  # Format bytes for display
  format_bytes: fn bytes ->
    cond do
      bytes >= 1_099_511_627_776 -> "#{Float.round(bytes / 1_099_511_627_776, 2)} TB"
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1_024 -> "#{Float.round(bytes / 1_024, 2)} KB"
      true -> "#{bytes} B"
    end
  end