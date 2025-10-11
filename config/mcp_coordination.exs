# MCP Inter-Instance Coordination Configuration
#
# This configuration enables multiple Claude Code instances to collaborate
# via Model Context Protocol (MCP) for parallel development workflows.

import Config

# ============================================================================
# MCP Server Configuration
# ============================================================================

config :prismatic, :mcp,
  # Server mode: :local (single machine) | :distributed | :cloud_native
  mode: :local,

  # Server settings
  server: [
    # JSON-RPC 2.0 protocol version
    protocol_version: "2.0",

    # Maximum concurrent connections
    max_connections: 10,

    # Request timeout (milliseconds)
    request_timeout: 30_000,

    # Enable debug logging
    debug: Mix.env() == :dev
  ],

  # API endpoints
  endpoints: [
    base_url: "http://localhost:4000/api/mcp",

    # Available endpoints
    describe: "/describe",
    state: "/state",
    tools: "/tools",
    exec: "/exec",
    events: "/events",
    jsonrpc: "/jsonrpc",
    health: "/health"
  ]

# ============================================================================
# Instance Discovery & Registration
# ============================================================================

config :prismatic, :mcp_discovery,
  # Discovery method: :static | :dns | :consul | :kubernetes
  method: :static,

  # Static instance registry (for local development)
  static_instances: [
    %{
      id: "claude-1",
      role: :coordinator,
      host: "localhost:4000",
      capabilities: [:coordination, :code_generation, :testing, :review]
    },
    %{
      id: "claude-2",
      role: :worker,
      host: "localhost:4000",
      capabilities: [:code_generation, :testing]
    },
    %{
      id: "claude-3",
      role: :worker,
      host: "localhost:4000",
      capabilities: [:testing, :documentation]
    },
    %{
      id: "claude-4",
      role: :worker,
      host: "localhost:4000",
      capabilities: [:review, :documentation]
    }
  ],

  # Instance health check interval (seconds)
  health_check_interval: 30,

  # Instance timeout (seconds)
  instance_timeout: 120,

  # Auto-registration enabled
  auto_register: true

# ============================================================================
# PubSub Topics Configuration
# ============================================================================

config :prismatic, :mcp_pubsub,
  # PubSub adapter: Phoenix.PubSub.PG2 (local) | Redis | RabbitMQ
  adapter: Phoenix.PubSub.PG2,

  # Topic configuration
  topics: [
    # System health and instance lifecycle
    system: [
      topic: "mcp:system",
      events: [:health_check, :instance_joined, :instance_left, :metrics_updated],
      buffer_size: 100,
      ttl: 300  # 5 minutes
    ],

    # Coordination and task management
    coordination: [
      topic: "mcp:coordination",
      events: [:task_assigned, :task_progress, :task_completed, :barrier_checkpoint, :barrier_arrival],
      buffer_size: 500,
      ttl: 600  # 10 minutes
    ],

    # Code artifact sharing
    artifacts: [
      topic: "mcp:artifacts",
      events: [:artifact_shared, :artifact_updated, :artifact_deleted],
      buffer_size: 200,
      ttl: 1800  # 30 minutes
    ],

    # Agent lifecycle events
    agents: [
      topic: "mcp:agents",
      events: [:agent_started, :agent_stopped, :agent_error],
      buffer_size: 100,
      ttl: 300
    ],

    # Tool execution events
    exec: [
      topic: "mcp:exec",
      events: [:tool_executing, :tool_completed, :tool_failed],
      buffer_size: 300,
      ttl: 600
    ]
  ],

  # Message retention
  retention_policy: :fifo,  # :fifo | :priority

  # Enable message persistence
  persist_messages: false

# ============================================================================
# Server-Sent Events (SSE) Configuration
# ============================================================================

config :prismatic, :mcp_events,
  # SSE stream settings
  stream: [
    # Heartbeat interval (milliseconds)
    heartbeat_interval: 15_000,

    # Client timeout (milliseconds)
    client_timeout: 60_000,

    # Maximum message queue size per client
    max_queue_size: 1000,

    # Event ID format
    id_format: :uuid  # :uuid | :sequential
  ],

  # Event filters
  filters: [
    # Predefined filter sets
    all: [:system, :coordination, :artifacts, :agents, :exec],
    coordination_only: [:coordination],
    artifacts_only: [:artifacts],
    system_only: [:system]
  ],

  # Compression
  compress_events: false,  # Enable for production
  compression_threshold: 1024  # bytes

# ============================================================================
# Coordination Patterns
# ============================================================================

config :prismatic, :mcp_coordination,
  # Supported patterns
  patterns: [
    # Leader-Workers pattern (most common)
    leader_workers: [
      enabled: true,
      max_workers: 9,
      task_distribution: :round_robin,  # :round_robin | :load_balanced | :capability_based
      retry_policy: [
        max_retries: 3,
        backoff: :exponential,  # :exponential | :linear | :constant
        initial_delay: 1000  # milliseconds
      ]
    ],

    # Pipeline pattern
    pipeline: [
      enabled: true,
      max_stages: 10,
      stage_timeout: 300_000,  # 5 minutes
      allow_parallel_stages: true
    ],

    # Peer-to-peer pattern
    peer_to_peer: [
      enabled: true,
      max_peers: 10,
      consensus_algorithm: :raft,  # :raft | :paxos | :simple_majority
      election_timeout: 5000
    ]
  ],

  # Session management
  session: [
    # Session timeout (milliseconds)
    timeout: 3_600_000,  # 1 hour

    # Maximum concurrent sessions
    max_concurrent: 50,

    # Session cleanup interval
    cleanup_interval: 300_000,  # 5 minutes

    # Persist session state
    persist: false
  ],

  # Barrier synchronization
  barrier: [
    # Barrier timeout (milliseconds)
    timeout: 300_000,  # 5 minutes

    # Check interval (milliseconds)
    check_interval: 1000,

    # Enable automatic barrier cleanup
    auto_cleanup: true
  ]

# ============================================================================
# Task Management
# ============================================================================

config :prismatic, :mcp_tasks,
  # Task queue configuration
  queue: [
    # Queue implementation: :ets | :redis | :postgres
    adapter: :ets,

    # Maximum queue size
    max_size: 10_000,

    # Priority levels
    priorities: [:critical, :high, :normal, :low],

    # Default priority
    default_priority: :normal
  ],

  # Task execution
  execution: [
    # Maximum concurrent tasks per worker
    max_concurrent_per_worker: 3,

    # Task timeout (milliseconds)
    default_timeout: 600_000,  # 10 minutes

    # Enable task cancellation
    allow_cancellation: true,

    # Result retention (seconds)
    result_ttl: 3600  # 1 hour
  ],

  # Task monitoring
  monitoring: [
    # Enable progress tracking
    track_progress: true,

    # Progress update interval (milliseconds)
    progress_interval: 5000,

    # Enable task metrics
    collect_metrics: true
  ]

# ============================================================================
# Artifact Management
# ============================================================================

config :prismatic, :mcp_artifacts,
  # Storage backend: :ets | :redis | :s3
  storage: :ets,

  # Artifact settings
  artifacts: [
    # Maximum artifact size (bytes)
    max_size: 10_485_760,  # 10 MB

    # Compression
    compress: true,
    compression_level: 6,  # 1-9

    # Versioning
    enable_versioning: true,
    max_versions: 10,

    # TTL (seconds)
    default_ttl: 3600  # 1 hour
  ],

  # Artifact types
  types: [
    code: [
      extensions: [".ex", ".exs", ".eex", ".heex"],
      mime_type: "text/plain",
      syntax_highlight: true
    ],
    test: [
      extensions: ["_test.exs"],
      mime_type: "text/plain",
      include_results: true
    ],
    documentation: [
      extensions: [".md", ".txt"],
      mime_type: "text/markdown",
      render_preview: true
    ],
    binary: [
      extensions: [".beam", ".so"],
      mime_type: "application/octet-stream",
      compress: true
    ]
  ]

# ============================================================================
# Security & Authentication
# ============================================================================

config :prismatic, :mcp_security,
  # Authentication
  authentication: [
    # Auth method: :token | :jwt | :oauth2
    method: :token,

    # Token settings
    token: [
      # Token lifetime (seconds)
      lifetime: 86_400,  # 24 hours

      # Token rotation interval (seconds)
      rotation_interval: 3600,  # 1 hour

      # Enable token refresh
      allow_refresh: true
    ],

    # Required capabilities for instance registration
    required_capabilities: [:read, :write]
  ],

  # Authorization
  authorization: [
    # Enable fine-grained permissions
    enable_permissions: true,

    # Permission model
    model: :rbac,  # :rbac | :abac

    # Default permissions for new instances
    default_permissions: [
      {:read, :all},
      {:write, :own_artifacts},
      {:coordinate, :assigned_tasks}
    ]
  ],

  # Rate limiting
  rate_limiting: [
    # Enable rate limiting
    enabled: true,

    # Requests per minute per instance
    requests_per_minute: 100,

    # Burst allowance
    burst_size: 20,

    # Rate limit storage: :ets | :redis
    storage: :ets
  ],

  # Security headers
  headers: [
    # CORS settings
    cors: [
      allowed_origins: ["http://localhost:4000"],
      allowed_methods: ["GET", "POST", "PUT", "DELETE"],
      allowed_headers: ["Authorization", "Content-Type"],
      max_age: 86400
    ],

    # Additional headers
    additional: [
      {"X-Frame-Options", "DENY"},
      {"X-Content-Type-Options", "nosniff"}
    ]
  ]

# ============================================================================
# Monitoring & Telemetry
# ============================================================================

config :prismatic, :mcp_telemetry,
  # Telemetry events
  events: [
    # Instance events
    {:prismatic, :mcp, :instance, :registered},
    {:prismatic, :mcp, :instance, :unregistered},

    # Coordination events
    {:prismatic, :mcp, :coordination, :session_created},
    {:prismatic, :mcp, :coordination, :task_assigned},
    {:prismatic, :mcp, :coordination, :task_completed},

    # Execution events
    {:prismatic, :mcp, :exec, :tool_started},
    {:prismatic, :mcp, :exec, :tool_completed},

    # Stream events
    {:prismatic, :mcp, :events, :stream, :start},
    {:prismatic, :mcp, :events, :stream, :stop}
  ],

  # Metrics collection
  metrics: [
    # Enable metrics
    enabled: true,

    # Metrics reporter: :console | :prometheus | :statsd
    reporter: :console,

    # Collection interval (milliseconds)
    interval: 10_000,

    # Metric retention (seconds)
    retention: 3600
  ],

  # Health checks
  health: [
    # Health check components
    components: [
      :pubsub,
      :event_stream,
      :task_queue,
      :artifact_storage
    ],

    # Health check interval (seconds)
    interval: 30,

    # Unhealthy threshold
    unhealthy_threshold: 3
  ]

# ============================================================================
# Distributed Deployment (Production)
# ============================================================================

if config_env() == :prod do
  config :prismatic, :mcp,
    mode: :distributed,

    server: [
      protocol_version: "2.0",
      max_connections: 100,
      request_timeout: 60_000,
      debug: false
    ]

  config :prismatic, :mcp_discovery,
    method: :dns,

    dns: [
      # DNS-based service discovery
      service_name: "mcp.prismatic.internal",
      port: 4000,
      refresh_interval: 30
    ]

  config :prismatic, :mcp_pubsub,
    # Use Redis for distributed PubSub
    adapter: Phoenix.PubSub.Redis,

    redis: [
      host: System.get_env("REDIS_HOST", "localhost"),
      port: String.to_integer(System.get_env("REDIS_PORT", "6379")),
      password: System.get_env("REDIS_PASSWORD")
    ]

  config :prismatic, :mcp_events,
    stream: [
      compress_events: true,
      compression_threshold: 512
    ]

  config :prismatic, :mcp_security,
    authentication: [
      method: :jwt,

      jwt: [
        secret_key: System.get_env("MCP_JWT_SECRET"),
        algorithm: "HS256",
        lifetime: 43_200  # 12 hours
      ]
    ],

    rate_limiting: [
      enabled: true,
      requests_per_minute: 1000,
      storage: :redis
    ]
end

# ============================================================================
# Development Helpers
# ============================================================================

if config_env() == :dev do
  config :prismatic, :mcp_dev,
    # Enable development helpers
    helpers: [
      # Auto-register instances on startup
      auto_register_instances: true,

      # Seed coordination sessions
      seed_sessions: false,

      # Enable debug endpoints
      debug_endpoints: true,

      # Pretty-print JSON responses
      pretty_json: true
    ],

    # Mock instances for testing
    mock_instances: [
      "claude-dev-1",
      "claude-dev-2",
      "claude-dev-3"
    ]
end

# ============================================================================
# Environment-Specific Overrides
# ============================================================================

# Import environment-specific config
import_config "#{config_env()}.exs"
