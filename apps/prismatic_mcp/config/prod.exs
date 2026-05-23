import Config

# Production environment configuration for MCP
config :prismatic_mcp, :path_guard,
  # Strict patterns for production security
  allowed_read_patterns: [
    "lib/**/*",
    "apps/**/*",
    "docs/**/*",
    ".claude/**/*",
    ".aiad/**/*",
    "README.md",
    "CLAUDE.md",
    "mix.exs"
    # No tmp, test, or scripts in production
  ],
  allowed_write_patterns: [
    ".claude/session-context/**/*",
    "docs/**/*"
    # Very restricted write access in production
  ],

  # Comprehensive denied patterns for production
  denied_patterns: [
    "_build/**/*",
    "deps/**/*",
    ".git/**/*",
    "*.beam",
    "*.ez",
    "priv/static/assets/**/*",
    "node_modules/**/*",
    ".env",
    "*.secret",
    "*.key",
    "*.pem",
    # Block test files in prod
    "test/**/*",
    # Block scripts in prod
    "scripts/**/*",
    # Block tmp in prod
    "tmp/**/*"
  ]

config :prismatic_mcp, :content_guard,
  # Strict file size limits in production
  # 5MB in production
  max_file_size: 5_485_760,
  # 5k chars per line
  max_line_length: 5_000,

  # Full security patterns in production
  file_type_rules: %{
    ".ex" => %{
      # Require defmodule
      required_patterns: [~r/defmodule\s+\w+/],
      blocked_patterns: [
        ~r/System\.cmd\s*\(\s*["'](?:rm|del|format)/i,
        ~r/File\.rm_rf!\s*\(\s*["']\//,
        ~r/Code\.eval_/
      ]
    },
    ".exs" => %{
      blocked_patterns: [
        ~r/File\.rm_rf!\s*\(\s*["']\//,
        ~r/System\.cmd/,
        ~r/Code\.eval_/
      ]
    },
    ".md" => %{
      blocked_patterns: [
        ~r/<script/i,
        ~r/javascript:/i,
        ~r/vbscript:/i
      ]
    },
    ".config" => %{
      blocked_patterns: [
        ~r/password\s*[=:]\s*["\']?[\w@#$%^&*]{3,}["\']?/i,
        ~r/secret\s*[=:]/i,
        ~r/api[_-]?key\s*[=:]/i
      ]
    }
  }
