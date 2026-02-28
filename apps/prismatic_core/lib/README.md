# lib/ - Prismatic Core Source Root

Root source directory for `prismatic_core`, the foundational shared library providing architectural contracts, data structures, and utilities for the entire Prismatic Platform ecosystem.

**Quick Links**: [Main README](../README.md) | [CLAUDE.md](../CLAUDE.md) | [Platform Documentation](../../../CLAUDE.md)

## Architecture Overview

`prismatic_core/lib/` implements a carefully designed layered architecture that serves as the foundation for 115+ umbrella applications comprising ~2.8M lines of code. The structure enforces strict dependency hierarchies and prevents circular dependencies while providing comprehensive functionality.

## Directory Structure & Organization

| Directory | Purpose | Dependencies | Core Function |
|-----------|---------|--------------|---------------|
| **`prismatic_core.ex`** | Main facade module | None | Entry point, `info/0`, global type definitions |
| **`prismatic_core/`** | Core library modules | Organized by domain | Primary functionality implementation |
| **`ep_run/`** | Epistemic reasoning engine | Standalone | EpRun data structures for reasoning chains |
| **`prismatic/runtime/`** | Runtime coordination | Phoenix PubSub | Event system and topic registry |
| **`support/`** | Cross-cutting utilities | Minimal | Atom validation, scheduling helpers |
| **`mix/tasks/`** | Development tooling | Mix framework | Forensics, benchmarks, coverage analysis |

## Domain-Driven Module Hierarchy

```
prismatic_core.ex                           # 🏛️  Main facade & type definitions
│
├── prismatic_core/                         # 📚 Core library implementation
│   ├── schema/                            # 🗂️  Data structure definitions (Ecto schemas)
│   │   ├── llm/                          # 🤖 LLM agent configurations & memory
│   │   ├── storage/                      # 💾 Storage adapter configurations
│   │   ├── agent/                        # 🎯 Agent registry & execution tracking
│   │   └── auth/                         # 🔐 Authentication & authorization
│   │
│   ├── behaviour/                         # 📋 Behavioral contracts (zero internal deps)
│   │   ├── storage.ex                    # Storage interface contract
│   │   ├── llm.ex                        # LLM service contract
│   │   ├── agent.ex                      # Agent coordination contract
│   │   └── integration.ex                # Cross-system integration contract
│   │
│   ├── utils/                             # 🔧 Foundational utilities (minimal deps)
│   │   ├── uuid.ex                       # Deterministic UUID generation
│   │   ├── logging.ex                    # Structured logging & telemetry
│   │   ├── config.ex                     # Environment-specific configuration
│   │   └── telemetry.ex                  # Event emission & measurement
│   │
│   ├── auth/                              # 🛡️  Authentication & access control
│   │   ├── jwt.ex                        # JWT token management
│   │   ├── rbac.ex                       # Role-based access control
│   │   └── rate_limiting.ex              # API rate limiting
│   │
│   ├── integration/                       # 🔌 Advanced integration capabilities
│   │   ├── gateway.ex                    # API gateway coordination
│   │   ├── event_bus.ex                  # Cross-app event coordination
│   │   └── telemetry.ex                  # Platform-wide telemetry
│   │
│   ├── monte_carlo/                       # 🎲 Probabilistic simulation engine
│   │   ├── distributions/                # 25 probability distributions
│   │   ├── simulation.ex                 # Core simulation engine
│   │   ├── statistics.ex                 # Statistical analysis
│   │   └── risk_metrics.ex               # VaR, Expected Shortfall, etc.
│   │
│   ├── bifurcation/                       # 🌊 Dynamical systems analysis
│   ├── quantum_optimizer/                 # ⚛️  Quantum-inspired optimization
│   ├── mycelial/                          # 🕸️  Cross-domain coordination
│   ├── session_context/                   # 📝 Context management
│   ├── telemetry/                         # 📊 Comprehensive telemetry
│   └── zero_downtime_evolution/           # 🔄 Live system transformation
│
├── ep_run/                                # 🧠 Epistemic reasoning (standalone)
│   ├── data_structures.ex                # EpRun core data types
│   ├── reasoning_chain.ex                # Evidence chain management
│   └── confidence_tracking.ex            # Uncertainty quantification
│
├── prismatic/runtime/                     # ⚡ Runtime coordination (standalone)
│   ├── event_system.ex                   # Real-time event processing
│   ├── pubsub_topics.ex                  # Topic registry & management
│   └── node_coordination.ex              # Multi-node coordination
│
└── support/                               # 🎛️  Cross-cutting utilities (standalone)
    ├── atom_validation.ex                # Safe atom handling
    ├── scheduling.ex                     # Task scheduling helpers
    └── system_info.ex                    # Runtime system information
```

## Architectural Design Principles

### 🔄 Zero Circular Dependencies
The dependency graph forms a strict DAG (Directed Acyclic Graph) where:
- **Leaf modules** (schemas, behaviours, utils) depend on nothing internal
- **Intermediate modules** (auth, integration) compose from leaf modules
- **Advanced modules** (Monte Carlo, quantum optimizer) build on intermediate layers
- **External apps** depend on `prismatic_core`; it depends on none of them

### 🏗️ Compile-Time Dependency Injection
Unlike runtime service architectures, `prismatic_core` provides compile-time contracts that are injected into consuming applications, ensuring:
- **Zero runtime overhead** for dependency resolution
- **Compile-time validation** of interface compliance
- **Static analysis support** for behavior implementations
- **Predictable performance** characteristics

### 🎯 Domain-Driven Organization
Each directory represents a distinct domain with:
- **Clear boundaries** and responsibilities
- **Minimal coupling** between domains
- **Maximum cohesion** within domains
- **Explicit interfaces** for cross-domain communication

### 📐 Behavioral Polymorphism
The behavior system enables:
- **Interface segregation** - behaviors define minimal, focused contracts
- **Dependency inversion** - high-level modules depend on abstractions
- **Liskov substitution** - implementations are truly interchangeable
- **Open/closed principle** - extensible without modification

## Implementation Guidelines

### Adding New Modules
1. **Identify the appropriate domain** (schema, behavior, util, integration, etc.)
2. **Follow the dependency hierarchy** (lower layers cannot depend on higher layers)
3. **Implement comprehensive typespecs** for all public functions
4. **Add behavioral contracts** if the module provides services to other apps
5. **Include comprehensive testing** (unit, property-based, integration)

### Domain-Specific Patterns
- **Schema modules**: Use Ecto changesets with comprehensive validation
- **Behavior modules**: Define minimal, focused interfaces with clear contracts
- **Utility modules**: Provide stateless, pure functions where possible
- **Integration modules**: Handle cross-system coordination and error recovery

### Performance Considerations
- **Hot path optimization**: Critical utilities are optimized for sub-microsecond latency
- **Memory efficiency**: Minimize garbage collection pressure in high-frequency operations
- **Concurrency safety**: All modules support concurrent access patterns
- **Resource cleanup**: Automatic resource management for system resources

## Quality Assurance

### Testing Strategy
- **100% test coverage** across all modules and functions
- **Property-based testing** for mathematical invariants
- **Contract testing** for all behavior implementations
- **Performance regression testing** for critical paths

### Static Analysis
```bash
# Comprehensive quality gates
mix compile --warnings-as-errors --force  # Zero compilation warnings
mix credo --strict                          # Code quality analysis
mix dialyzer --halt-exit-status             # Static type analysis
mix quality.gates                           # Platform-specific checks
```

### Documentation Standards
- **Comprehensive module documentation** with examples
- **Function-level documentation** with parameter descriptions
- **Type specifications** for all public functions
- **Usage examples** in doctest format

---

**Integration**: This source tree provides the foundation for all platform applications
**Quality**: 100% test coverage, zero warnings, comprehensive static analysis
**Performance**: Optimized for sub-microsecond latency on critical paths
**Documentation**: [Main README](../README.md) | [Development Guide](../CLAUDE.md)
