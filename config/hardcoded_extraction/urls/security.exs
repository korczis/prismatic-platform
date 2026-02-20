import Config

# Security URLs Configuration Module
# Mycelial Node: URLs > Security
#
# This module provides security-related URL configurations including
# CORS allowed origins, CSP directives, and security headers.

config :prismatic, :urls_security,
  # Metadata for mycelial network
  __metadata__: %{
    id: :urls_security,
    category: :urls,
    subcategory: :security,
    version: "2.0.0",
    dependencies: [:urls_base],
    dependents: [:web, :cors],
    tags: [:security, :cors, :csp],
    load_strategy: :eager,
    description: "Security URLs and CORS configurations"
  },

  # CSP (Content Security Policy) directives (static)
  csp_default_src: ["'self'"],
  csp_script_src: ["'self'", "'unsafe-inline'", "'unsafe-eval'"],
  csp_style_src: ["'self'", "'unsafe-inline'", "https://fonts.googleapis.com"],
  csp_font_src: ["'self'", "https://fonts.gstatic.com"],
  csp_img_src: ["'self'", "data:", "https:"],

  # Environment-specific configurations
  prod: %{
    allowed_origins: [
      "https://prismatic-prod.fly.dev",
      System.get_env("ALLOWED_ORIGIN_1"),
      System.get_env("ALLOWED_ORIGIN_2"),
      System.get_env("ALLOWED_ORIGIN_3")
    ] |> Enum.reject(&is_nil/1),
    csp_connect_src: ["'self'", "wss://prismatic-prod.fly.dev"],
    trusted_proxies: [
      {10, 0, 0, 0, 8},      # Fly.io internal network
      {172, 16, 0, 0, 12}    # Docker internal network
    ],
    oauth_callback_base: "https://prismatic-prod.fly.dev/auth/callback",
    webhook_base: "https://prismatic-prod.fly.dev/webhooks"
  },

  staging: %{
    allowed_origins: [
      "https://prismatic-staging.fly.dev",
      System.get_env("ALLOWED_ORIGIN_1")
    ] |> Enum.reject(&is_nil/1),
    csp_connect_src: ["'self'", "wss://prismatic-staging.fly.dev"],
    trusted_proxies: [],
    oauth_callback_base: "https://prismatic-staging.fly.dev/auth/callback",
    webhook_base: "https://prismatic-staging.fly.dev/webhooks"
  },

  dev: %{
    allowed_origins: [
      "http://localhost:4000",
      "http://localhost:3000",  # For separate frontend dev server
      "http://127.0.0.1:4000"
    ],
    csp_connect_src: ["'self'", "ws://localhost:4000", "http://localhost:4000"],
    trusted_proxies: [],
    oauth_callback_base: "http://localhost:4000/auth/callback",
    webhook_base: "http://localhost:4000/webhooks"
  },

  test: %{
    allowed_origins: [
      "http://localhost:4001",
      "http://127.0.0.1:4001"
    ],
    csp_connect_src: ["'self'", "ws://localhost:4001", "http://localhost:4001"],
    trusted_proxies: [],
    oauth_callback_base: "http://localhost:4001/auth/callback",
    webhook_base: "http://localhost:4001/webhooks"
  }

# Security header configurations
config :prismatic, :urls_security_headers,
  # Frame options
  x_frame_options: "DENY",

  # Content type sniffing
  x_content_type_options: "nosniff",

  # XSS protection
  x_xss_protection: "1; mode=block",

  # Referrer policy
  referrer_policy: "strict-origin-when-cross-origin",

  # Permissions policy
  permissions_policy: [
    "camera=()",
    "microphone=()",
    "geolocation=()",
    "interest-cohort=()"
  ] |> Enum.join(", ")

# Rate limiting configurations per origin
config :prismatic, :urls_security_rate_limits,
  global_requests_per_minute: 1000,
  per_ip_requests_per_minute: 100,
  per_ip_requests_per_hour: 1000,
  api_requests_per_minute: 500,
  webhook_requests_per_minute: 50
