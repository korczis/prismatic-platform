import Config

# Development environment configuration for MCP
config :prismatic_mcp, :path_guard,
  # More permissive patterns for development
  allowed_read_patterns: [
    "lib/**/*",
    "test/**/*",
    "apps/**/*",
    "docs/**/*",
    ".claude/**/*",
    ".aiad/**/*",
    "README.md",
    "CLAUDE.md",
    "*.md",
    "mix.exs",
    "config/**/*",
    "tmp/**/*",
    "scripts/**/*",
    # Allow reading priv in dev
    "priv/**/*"
  ],
  allowed_write_patterns: [
    "apps/**/*",
    "test/**/*",
    ".claude/session-context/**/*",
    "docs/**/*",
    "tmp/**/*",
    # Allow writing scripts in dev
    "scripts/**/*"
  ]

config :prismatic_mcp, :content_guard,
  # Relaxed file size for development
  # 50MB for dev
  max_file_size: 50_485_760,

  # Less strict patterns in development
  file_type_rules: %{
    ".ex" => %{
      # No requirements in dev
      required_patterns: [],
      # No blocks in dev for easier testing
      blocked_patterns: []
    },
    ".exs" => %{
      blocked_patterns: []
    },
    ".md" => %{
      blocked_patterns: []
    }
  }
