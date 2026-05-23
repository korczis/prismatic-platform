import Config

# Configure PathGuard security
config :prismatic_mcp, :path_guard,
  # Project root will be computed automatically from umbrella
  project_root: nil,

  # Allowed read patterns (Foundation tools can read these)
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
    "tmp/**/*"
  ],

  # Allowed write patterns (Foundation tools can write these)
  allowed_write_patterns: [
    "apps/**/*",
    "test/**/*",
    ".claude/session-context/**/*",
    "docs/**/*",
    "tmp/**/*"
  ],

  # Denied patterns (security - never allow access)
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
    "*.pem"
  ]

# Configure ContentGuard security
config :prismatic_mcp, :content_guard,
  # File size limits
  # 10MB
  max_file_size: 10_485_760,
  # 10k chars per line
  max_line_length: 10_000,

  # Allowed encodings
  allowed_encodings: [:utf8, :latin1, :utf16, :utf32],

  # Blocked file extensions
  blocked_extensions: [".exe", ".bat", ".com", ".scr", ".pif", ".dll", ".so"],

  # Blocked MIME types
  blocked_mime_types: [
    "application/x-executable",
    "application/x-dosexec",
    "application/x-msdos-program"
  ],

  # File type specific rules
  file_type_rules: %{
    # Elixir files should contain defmodule
    ".ex" => %{
      # Disable for now to avoid false positives
      required_patterns: [],
      blocked_patterns: [
        ~r/System\.cmd\s*\(\s*["'](?:rm|del|format)/i
      ]
    },

    # Elixir scripts
    ".exs" => %{
      blocked_patterns: [
        ~r/File\.rm_rf!\s*\(\s*["']\//
      ]
    },

    # Markdown files
    ".md" => %{
      blocked_patterns: [
        ~r/<script/i,
        ~r/javascript:/i
      ]
    },

    # Config files
    ".config" => %{
      blocked_patterns: [
        ~r/password\s*[=:]\s*["\']?[\w@#$%^&*]{8,}["\']?/i
      ]
    }
  }

# Environment specific configuration
import_config "#{config_env()}.exs"
