# 🚀 HOTEL SQUAD: Additional Phoenix development optimizations
# Import this in dev.exs for maximum development server performance

import Config

# Optimized Ecto development settings
config :ecto,
  # Reduce query timeouts for faster development
  ownership_timeout: 30_000,
  # Faster test database cleanup
  pool_timeout: 5_000

# Advanced Phoenix hot reload optimizations
config :phoenix,
  # Disable expensive checks in development
  enable_code_reloader_debug: false,
  # Faster template compilation
  template_engines: [
    eex: Phoenix.Template.EExEngine,
    exs: Phoenix.Template.ExsEngine,
    leex: Phoenix.LiveView.Engine
  ]

# LiveView development optimizations
config :phoenix_live_view,
  # Faster template recompilation
  template_cache: false,
  # Optimized WebSocket settings
  websocket_timeout: 45_000
