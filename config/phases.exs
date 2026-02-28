# Phase Configuration for Prismatic Perimeter
#
# Controls which phases are enabled in the canonical architecture.
# Start with Phase 1 only and progressively enable more phases.

import Config

# CANONICAL CONFIGURATION: Start with only Phase 1 enabled
#
# Phase 1: Health monitoring only
# Phase 2: Network discovery (no database)
# Phase 3: Security rating computation (memory-based)
# Phase 4: Query interface (memory store)
# Phase 5: Database persistence layer

# Start with minimal configuration (Phase 1 only)
config :prismatic_perimeter_web,
  enabled_phases: [1]

# Progressive enablement examples:
#
# Health + Discovery:
# config :prismatic_perimeter_web, enabled_phases: [1, 2]
#
# Health + Discovery + Rating:
# config :prismatic_perimeter_web, enabled_phases: [1, 2, 3]
#
# Health + Discovery + Rating + Query:
# config :prismatic_perimeter_web, enabled_phases: [1, 2, 3, 4]
#
# Full system (with database):
# config :prismatic_perimeter_web, enabled_phases: [1, 2, 3, 4, 5]
