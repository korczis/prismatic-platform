# Prismatic Lean4

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Lean4 formal verification integration for Prismatic Platform Trinity Bridge.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Logic Prolog](../prismatic_logic_prolog/README.md)** - Prolog inference engine
- **[IR/PVM](../prismatic_ir_pvm/README.md)** - Workflow compilation

---

## Overview

PrismaticLean4 provides Elixir integration for Lean4 formal verification theorems used in the Trinity Bridge verification framework. It manages loading, validation, and execution of Lean4 theorem files for formal verification of platform components.

## Trinity Bridge Integration

The Lean4 integration is part of the Trinity Bridge verification framework:

- **Lean4**: Formal theorem proving (this module)
- **Prolog**: Logic inference (`PrismaticLogicProlog`)
- **KuzuDB**: Graph validation (`PrismaticStorageKuzudb`)
- **Monte Carlo**: Randomized testing (`Prismatic.Test.MonteCarlo`)

## Verification Levels

- **Critical**: Lean4 theorem proving required (formal-reasoning-specialist, etc.)
- **High**: Prolog inference required (strategic-command, coordinators)
- **Medium**: KuzuDB validation required (customization specialists)
- **Basic**: Monte Carlo testing required (all other entities)

## Installation

This application is part of the Prismatic Platform umbrella. It's automatically included when you set up the platform.

## Usage

### Basic API

```elixir
# Load all theorems
{:ok, theorems} = PrismaticLean4.load_theorems()

# Verify a specific component
{:ok, result} = PrismaticLean4.verify_component("formal-reasoning-specialist")

# Check Trinity Bridge status
status = PrismaticLean4.trinity_bridge_status()

# Get verification evidence for cross-system integration
{:ok, evidence} = PrismaticLean4.get_verification_evidence("component", format: :prolog)
```

### Theorem Management

```elixir
# List available theorem files
files = PrismaticLean4.list_theorem_files()

# Reload theorems from disk
PrismaticLean4.TheoremLoader.reload_theorems()

# Get specific theorem content
{:ok, content} = PrismaticLean4.TheoremLoader.get_theorem("theorems/formal_reasoning.lean")
```

### Trinity Bridge Coordination

```elixir
# Validate Trinity Bridge components
{:ok, report} = PrismaticLean4.validate_trinity_bridge()

# Sync with other Trinity Bridge systems
:ok = PrismaticLean4.TrinityBridge.sync_with_trinity_bridge()
```

## Architecture

### Components

1. **TheoremLoader**: GenServer for loading and caching Lean4 theorem files
2. **Verification**: Core verification engine using Lean4 formal proofs
3. **TrinityBridge**: Coordination with other Trinity Bridge systems
4. **Application**: Supervision tree and startup coordination

### File Structure

```
apps/prismatic_lean4/
├── lib/
│   ├── prismatic_lean4.ex              # Main API module
│   └── prismatic_lean4/
│       ├── application.ex              # Application supervisor
│       ├── theorem_loader.ex           # Theorem loading GenServer
│       ├── verification.ex             # Verification engine
│       └── trinity_bridge.ex           # Trinity Bridge coordinator
├── theorems/
│   └── formal_reasoning.lean           # Core formal reasoning theorems
├── trinity_bridge/
│   ├── formal-reasoning-specialist.lean
│   ├── supreme-coordinator.lean
│   ├── prolog-*.lean
│   └── *.lean                          # Component-specific theorems
└── test/
    ├── test_helper.exs
    └── prismatic_lean4_test.exs
```

## Theorem Files

### Core Theorems

- `theorems/formal_reasoning.lean`: Fundamental formal reasoning theorems
- `trinity_bridge/*.lean`: Component-specific verification theorems

### Component Mappings

The system maps component names to their corresponding Lean4 theorem files:

```elixir
%{
  "formal-reasoning-specialist" => "trinity_bridge/formal-reasoning-specialist.lean",
  "supreme-coordinator" => "trinity_bridge/supreme-coordinator.lean",
  "supreme-commander" => "trinity_bridge/supreme-commander.lean",
  # ... additional mappings
}
```

## Cross-System Integration

### Evidence Formats

The verification system can export evidence in multiple formats for integration with other Trinity Bridge components:

#### Lean4 Format
```elixir
%{
  type: "lean4_formal_proof",
  component: "formal-reasoning-specialist",
  proof_evidence: %{...},
  verification_level: "CRITICAL"
}
```

#### Prolog Format
```elixir
%{
  type: "prolog_fact",
  predicate: "verified_component",
  args: ["component", "lean4_proof", "critical"]
}
```

#### KuzuDB Format
```elixir
%{
  type: "cypher_node",
  labels: ["Component", "VerifiedComponent"],
  properties: %{...}
}
```

#### Monte Carlo Format
```elixir
%{
  type: "test_property",
  property: "formal_verification_holds",
  verification_method: "lean4_theorem_proving",
  confidence: 1.0
}
```

## Development

### Running Tests

```bash
mix test apps/prismatic_lean4
```

### Adding New Theorems

1. Create `.lean` file in `theorems/` or `trinity_bridge/`
2. Add component mapping in `Verification` module if needed
3. Test verification with `PrismaticLean4.verify_component/1`

### Health Monitoring

The Trinity Bridge coordinator performs periodic health checks and reports status:

```elixir
status = PrismaticLean4.trinity_bridge_status()
# => %{
#   status: :operational,
#   theorems_loaded: 12,
#   verifications_available: [...],
#   trinity_bridge_connections: %{...},
#   integration_health: :excellent
# }
```

## Configuration

The application uses default configuration. Custom settings can be added to your umbrella's config files as needed.

## AIAD Integration

### Related Agents
- **[formal-reasoning-specialist](.aiad/agents/)** - Formal verification expertise
- **[trinity-bridge-coordinator](.aiad/agents/)** - Cross-system verification
- **[theorem-proving-agent](.aiad/agents/)** - Theorem proving support

### Related Commands
- **/lean** - Execute Lean 4 code or prove a theorem

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **Trinity Bridge** - Core formal verification layer
- **NABLA Integration** - Epistemic certainty validation

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Logic Prolog](../prismatic_logic_prolog/README.md)** - Inference engine
- **[IR/PVM](../prismatic_ir_pvm/README.md)** - Workflow engine
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

## License

MIT License - see the main Prismatic Platform license file.