# Intelligence Infrastructure

Comprehensive skill for managing the platform's intelligence systems: Power Graph, OSINT toolbox, agent runtime, and investigation capabilities.

## Core Knowledge

The platform operates multiple intelligence subsystems:
- **Power Graph**: Entity-relationship intelligence system (KuzuDB graph database)
- **OSINT Toolbox**: 157 self-registering intelligence tools across 7 categories
- **Agent Runtime**: 1,085 autonomous agents across 16 specialized domains
- **Investigation Engine**: Coordinated OSINT and DD investigations
- **Intelligence Fusion**: Cross-system pattern analysis and synthesis

## Power Graph Operations

### Graph Database Management
```bash
# Power Graph status and statistics
mix power_graph.status
cat priv/power_graph/statistics.json

# Graph database operations
mix kuzu.setup
mix kuzu.migrate
mix kuzu.query --cypher "MATCH (n) RETURN count(n)"
```

### Entity and Relationship Management
```bash
# Populate Power Graph from DD system
mix dd.seed_power_graph --entities --relationships

# Direct entity creation
mix power_graph.create_entity --type Person --data '{"name": "John Doe"}'
mix power_graph.create_relationship --type WORKS_FOR --from entity_id --to entity_id

# Graph analysis and queries
mix power_graph.analyze --centrality --communities
mix power_graph.query --entity "Person" --relationships "WORKS_FOR"
```

### Graph Statistics Tracking
```bash
# Before/after statistics comparison
echo "Before: $(cat priv/power_graph/statistics.json)"
mix power_graph.populate
echo "After: $(cat priv/power_graph/statistics.json)"

# Expected statistics format:
# {"entities": {"Person": 5, "Company": 12, "Institution": 3},
#  "relationships": {"WORKS_FOR": 8, "OWNS": 3, "MEMBER_OF": 2, "BOARD_MEMBER": 4}}
```

## OSINT Toolbox Operations

### Tool Discovery and Registration
```bash
# List all registered OSINT tools (127 total)
mix osint.tools.list --count --categories

# Tool registration status by category:
# Czech: 28 adapters | Global: 84 adapters | Sanctions: 3 | EU: 1 | UK: 1 | US: 1 | Universal: 2
mix osint.tools.register --category czech --force-refresh
```

### OSINT Tool Categories
```bash
# Czech legal and business intelligence
mix osint.czech.ares --search "company_name"
mix osint.czech.justice --search "person_name"
mix osint.czech.isir --search "insolvency_proceedings"

# Global intelligence sources
mix osint.global.shodan --search "target_ip"
mix osint.global.virustotal --search "file_hash"
mix osint.global.censys --search "domain"

# Sanctions and compliance checks
mix osint.sanctions.eu --search "entity_name"
mix osint.sanctions.ofac --search "sanctions_target"
```

### OSINT API Patterns
```bash
# Czech/Sanctions/EU/UK/US sources use search/2
mix osint.adapter.search --source ares --query "search_term"

# Global providers use run/2 pattern
mix osint.adapter.run --provider shodan --params '{"ip": "target_ip"}'
```

## Agent Runtime Operations

### Agent Ecosystem Management
```bash
# Agent runtime status (1,085 agents across 16 domains)
mix agents.status --count --domains --health

# Agent deployment by domain
mix agents.deploy --domain osint --count 45
mix agents.deploy --domain security --count 78
mix agents.deploy --domain intelligence --count 92
```

### Agent Domain Distribution
```bash
# List agents by specialization
mix agents.list --domain intelligence --specialized
mix agents.list --domain security --color-team
mix agents.list --domain infrastructure --ops

# Agent coordination patterns
mix agents.coordinate --mission-type "intelligence-gathering"
mix agents.coordinate --mission-type "infrastructure-recovery"
```

### Agent Runtime Architecture
```bash
# Agent runtime supervision tree
mix agents.supervision --tree --health-check
mix agents.runtime --loader --integration --state-machine

# Agent telemetry and metrics
mix agents.telemetry --metrics --handler --collector
```

## Investigation Engine Operations

### Investigation Coordination
```bash
# Launch coordinated investigation
mix investigate --target "person_or_entity" --comprehensive

# OSINT investigation workflow
/osint-investigate "target_name"  # 120 tools across categories
mix osint.investigate --target "entity" --cross-reference

# Due diligence investigation
mix dd.investigate --entity-type person --level comprehensive
mix dd.pipeline --source "ForbesCz,Parliament,Senate,LocalGov"
```

### Investigation Result Management
```bash
# Investigation results aggregation
mix investigate.results --aggregate --cross-reference
mix investigate.export --format json --intelligence-package

# Investigation session tracking
mix investigate.session --track --timeline --evidence-chain
```

## Intelligence Fusion Operations

### Cross-System Pattern Analysis
```bash
# Fusion across Power Graph + OSINT + Agents
mix intelligence.fusion --systems all --pattern-analysis

# Cross-domain intelligence synthesis
mix intelligence.synthesize --osint --power-graph --agents
mix intelligence.correlate --entities --relationships --intelligence
```

### Intelligence Amplification
```bash
# 5x intelligence amplification mode
mix intelligence.amplify --factor 5x --fusion-mode steroids

# Meta-learning intelligence aggregation
mix intelligence.meta-learning --aggregated --cross-system
```

## Web UI and Inspector Operations

### Power Graph Inspector
```bash
# Access Power Graph web UI
# URL: http://localhost:4000/hub/power-graph
# Relations tab: Shows entity relationships and graph visualization

# Inspector UI operations
mix web.power_graph --inspector --relations-tab
mix web.power_graph --entity-browser --graph-analysis
```

### OSINT Toolbox UI
```bash
# OSINT toolbox LiveView interface
# URL: http://localhost:4000/osint/toolbox
# Categories: /osint/toolbox/:category
# Tools: /osint/toolbox/:category/:tool

mix web.osint --toolbox --liveview --categories
```

## Infrastructure Dependencies

### Compilation Dependencies
```bash
# Resolve OSINT compilation order issues
mix compile --force --osint-core-first
mix deps.resolve --circular-dependency-bypass

# Critical: PrismaticOsintCore.Tool must compile before DD seeding
mix compile apps/prismatic_osint_core/
mix dd.seed --dependency-order-safe
```

### Database Schema Management
```bash
# PostgreSQL schemas for DD and investigations
mix ecto.setup --dd-entities --dd-relationships
mix ecto.migrate --investigations --evidence-tracking

# KuzuDB schema for Power Graph
mix kuzu.setup --entities --relationships --indexes
```

## Performance Metrics

### System Performance Targets
| System | Target Latency | Current Performance | Status |
|--------|---------------|---------------------|---------|
| **Power Graph Query** | <10ms | <5ms | ✅ OPTIMAL |
| **OSINT Tool Lookup** | <50ms | <20ms | ✅ EXCELLENT |
| **Agent Coordination** | <100ms | <75ms | ✅ GOOD |
| **Investigation Launch** | <200ms | <150ms | ✅ OPTIMAL |

### Intelligence Metrics
```bash
# Current intelligence infrastructure status:
# Power Graph: 20 entities, 17 relationships (populated)
# OSINT Tools: 127 registered, 7 categories (active)
# Agent Runtime: 1,085 agents, 16 domains (operational)
# Investigation Engine: Multi-source coordination (ready)
```

## Rules and Constraints

- **Power Graph integrity**: Entity/relationship consistency required
- **OSINT tool registration**: All 127 tools must self-register via metaprogramming
- **Agent coordination**: Mission-critical operations require COSMIC CLEARANCE
- **Investigation evidence**: Complete audit trail preservation mandatory
- **Intelligence fusion**: Cross-system correlations must preserve data lineage

## Anti-Patterns to Avoid

- Manual Power Graph population without DD seeding validation
- OSINT tool usage without rate limiting and ethical constraints
- Agent deployment without proper supervision tree management
- Investigation operations without evidence trail preservation
- Intelligence fusion without data source attribution

## Related Skills

- `archer-supreme-operations.md` - Mission-critical intelligence operations
- `platform-evolution-operations.md` - Intelligence system evolution
- `session-context-management.md` - Investigation session tracking
- `quality-gates.md` - Intelligence system quality assurance