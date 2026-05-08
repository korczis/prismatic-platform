import Config

# ============================================================================
# AUTO-START GATING (TEST ENV)
# ============================================================================
# Apps below default to opt-in (auto_start: false) in dev/prod via their
# Application.start/2 — explicit `auto_start: true` here keeps test suites
# finding the supervisors they expect.

config :prismatic_api, :auto_start, true

config :prismatic_hawkeye, :auto_start, true

config :prismatic_hawkeye_web, :auto_start, true

config :prismatic_perimeter_web, :auto_start, true

config :sparkline, :auto_start, true
