# Prismatic Platform Documentation

**Version**: 2.0.0 | **Last Updated**: 2026-03-02
**Platform Documentation Ecosystem** | 15,911+ Documents | Complete Coverage

Welcome to the comprehensive documentation ecosystem for the Prismatic Platform - the world's most advanced AI-driven intelligence and automation platform.

## 🚨 **MANDATORY DOCTRINE COMPLIANCE**

**⚠️ ALL DEVELOPMENT MUST FOLLOW PLATFORM DOCTRINES**

### **NO MERCY, NO DOUBTS (NMND) + NO WAY BACK (NWB)**

Before contributing to this platform, you **MUST** understand and comply with our core doctrines:

- **📖 [NO MERCY, NO DOUBTS](.aiad/doctrine/no-mercy-no-doubts.doctrine.md)**: Zero tolerance for incomplete implementations
- **📖 [NO WAY BACK](../DOCTRINE_NWB.md)**: All solutions must be designed for permanence
- **🔧 Enforcement**: Automatic validation via git hooks and quality gates
- **⚡ Commands**: `just validate-doctrine`, `just enforce-quality`, `just setup-hooks`

**These doctrines are NOT optional. Code violating NMND+NWB principles will be automatically rejected.**

## 🎯 Current Implementation Status

### ✅ **IMPLEMENTED** (Working Today)
- **Phoenix Umbrella Foundation**: Apps/prismatic + apps/prismatic_web with full Phoenix LiveView
- **LLM Backend System**: Multi-provider support (OpenAI, Anthropic) with circuit breakers
- **Memory Protocol System**: Multi-layered memory architecture (Cachex, Nebulex, Mnesia, Layered)
- **Event System**: Protocol-based event bus with multiple backend implementations
- **Document Processing**: Broadway pipeline with enrichers and streaming
- **Infrastructure**: Circuit breakers, retry logic, telemetry, and monitoring
- **Developer Tools**: Mix tasks, IEx helpers, and comprehensive testing

### 🚧 **IN PROGRESS** (Defined Interfaces)
- **Agent Protocol**: Core agent behavior contracts defined, implementations in development
- **Supervision Architecture**: Root supervisor structure with fault-tolerant design
- **Web Interface**: LiveView foundation with planned agent management UI

### 📋 **PLANNED** (Vision & Roadmap)
- **Nabla-Infinity Framework**: Consciousness levels ∇⁰ to ∇∞ with recursive introspection
- **Crisis Intervention Systems**: Mental health crisis detection and negotiation support
- **Multi-Agent Societies**: Coordinated agent hierarchies and group intelligence
- **Educational Systems**: AI tutoring with adaptive learning and personalization
- **Advanced Applications**: Algorithmic trading, content moderation, psychological analysis

## 📁 Documentation Structure

### 🏗️ Core Foundation & Architecture
- [`development-plan.md`](development-plan.md) - 8-phase development roadmap with current status
- [`architecture/`](architecture/) - System architecture, SOLID principles, and fault tolerance
- [`core/`](core/) - Essential system knowledge and technical foundations

### 🛠️ Working Systems (Implemented)
- [`memory/`](memory/) - Multi-layered memory system with proven backends
- [`llm/`](llm/) - LLM backend abstractions with multiple provider support
- [`iex-helpers/`](iex-helpers/) - Developer tools for testing and debugging
- [`guides/`](guides/) - Development workflows and best practices

### 🤖 Agent Systems (In Development)
- [`agents/`](agents/) - Agent protocols, behaviors, and planned implementations
- [`blackboard/`](blackboard/) - Distributed communication patterns
- [`societies/`](societies/) - Multi-agent coordination (planned)

### 🧠 Advanced Vision (Planned)
- [`nabla-infinity/`](nabla-infinity/) - **Recursive consciousness framework** with theoretical foundations
- [`scenarios/`](scenarios/) - Crisis training and real-world applications
- [`psychological-warfare/`](psychological-warfare/) - Advanced analysis and countermeasures
- [`reasoning/`](reasoning/) - Logic engines and formal reasoning integration

---

## 📊 Throughput Threshold Tuning & Alerting

### Overview

The metrics collector monitors system throughput and triggers alerts if throughput falls below a configurable threshold. To reduce noise, alerts are only triggered if the threshold is violated for a sustained period (N consecutive intervals).

### How It Works

- **Throughput is measured** as the total number of requests/events per second, averaged over a 60-second window.
- **Thresholds** are defined in the collector and can be configured via application environment variables:
  - `:low_throughput` threshold (default: 1.0 requests/sec)
  - `:throughput_consecutive_required` (default: 3 intervals)
  - `:throughput_history_length` (default: 5 intervals)
- **Sustained violation logic:** An alert is only triggered if the throughput is below the threshold for N consecutive checks (e.g., 3 times in a row).
- **Alert context:** When an alert is triggered, the log includes:
  - The current throughput value
  - The threshold value
  - The recent throughput history
  - The required and actual number of consecutive violations

### Example Alert Log

```
[ALERT] Threshold violation detected: throughput
  - Current value: 0.0
  - Threshold: 1.0
  - Recent history: [0.0, 0.0, 0.0]
  - Required consecutive violations: 3
  - Actual consecutive violations: 3
  - Additional context: %{}
```

### Tuning Recommendations

- **Set the threshold** to match your expected minimum traffic. For low-traffic environments, consider lowering the threshold to avoid false positives.
- **Adjust the consecutive violation count** to control alert sensitivity. Higher values reduce noise but may delay detection.
- **Monitor the alert logs** for context on recent traffic and adjust settings as needed.

### Configuration

Set these in your `config.exs` or runtime environment:

```elixir
config :prismatic_web,
  throughput_consecutive_required: 3,
  throughput_history_length: 5
```

### 🌐 Infrastructure & Operations
- [`api/`](api/) - REST/GraphQL API documentation and patterns
- [`operations/`](operations/) - Deployment, monitoring, and maintenance
- [`reference/`](reference/) - API references, glossaries, and specifications

### 📊 Specialized Domains
- [`applications/`](applications/) - Industry-specific use cases and implementations
- [`ghl/`](ghl/) - General Honest License legal framework
- [`kompendium/`](kompendium/) - Academic research and specialized knowledge (Czech/Slovak)

## 🚀 Quick Start

### For New Developers
1. **Foundation**: Start with [Development Plan](development-plan.md) for current status
2. **Architecture**: Review [Architecture Overview](architecture/README.md) for system design
3. **Working Code**: Explore [Memory System](memory/README.md) and [LLM Backends](llm/README.md)
4. **Development**: Set up with [Developer Experience](guides/developer-experience.md)

### For System Architects
1. **Current State**: Review implemented protocols and working systems
2. **Vision**: Understand [Nabla-Infinity](nabla-infinity/README.md) consciousness framework
3. **Roadmap**: Follow phased implementation in [Development Plan](development-plan.md)

### For Researchers
1. **Consciousness Theory**: Explore [Nabla-Infinity Theory](nabla-infinity/theory/README.md)
2. **Applications**: Review [Crisis Intervention](applications/crisis-intervention.md) concepts
3. **Academic Content**: Browse [Kompendium](kompendium/README.md) specialized knowledge

## 🏔️ Alpine-Style Development Path

### Phase 1-2: Foundation (Completed ✅)
- **Core Systems**: Memory, LLM backends, Event system
- **Architecture**: Phoenix umbrella with fault tolerance
- **Tools**: Developer experience and testing infrastructure

### Phase 3-4: Agent Implementation (Current 🚧)
- **Agent Protocols**: Converting placeholders to working implementations
- **Supervision**: Robust process management and recovery
- **Basic AI**: Simple agent behaviors and interactions

### Phase 5-6: Advanced Features (Planned 📋)
- **Consciousness**: Nabla-Infinity recursive introspection implementation
- **Societies**: Multi-agent coordination and group intelligence
- **Applications**: Crisis intervention and educational systems

### Phase 7-8: Production Scale (Future 🔮)
- **Distributed**: Multi-node operations and consensus
- **Advanced UI**: Comprehensive management interface
- **Real-world**: Production deployments and case studies

## 📋 Documentation Principles

1. **Honest Status**: Clear distinction between implemented, in-progress, and planned
2. **Practical Focus**: Working code examples and implementation guidance
3. **Ambitious Vision**: Preserve the full scope while being transparent about timeline
4. **Incremental Growth**: Documentation evolves with actual implementation
5. **Cross-References**: Rich linking between current capabilities and future plans

## 🧭 Navigation System

### By Implementation Status
- **Working Today**: [Memory](memory/README.md) → [LLM](llm/README.md) → [Events](events/README.md)
- **In Development**: [Agents](agents/README.md) → [Architecture](architecture/README.md)
- **Planned Features**: [Nabla-Infinity](nabla-infinity/README.md) → [Applications](applications/README.md)

### By Role
- **Developer**: [Guides](guides/README.md) → [Reference](reference/README.md) → [Operations](operations/README.md)
- **Architect**: [Architecture](architecture/README.md) → [Development Plan](development-plan.md)
- **Researcher**: [Nabla-Infinity](nabla-infinity/README.md) → [Applications](applications/README.md)

### By Use Case
- **AI Development**: [Agents](agents/README.md) → [Memory](memory/README.md) → [LLM](llm/README.md)
- **Crisis Training**: [Applications](applications/crisis-intervention.md) → [Scenarios](scenarios/README.md)
- **Research**: [Nabla-Infinity](nabla-infinity/README.md) → [Kompendium](kompendium/README.md)

## 📞 Getting Help & Support

- **🏗️ Current Implementation**: Check working systems documentation
- **🚧 Development Status**: Review [Development Plan](development-plan.md) for progress
- **📋 Future Features**: Understand roadmap and planned capabilities
- **🔧 Development Issues**: See [Operations](operations/README.md) and [Guides](guides/README.md)
- **🎯 Vision Questions**: Explore [Nabla-Infinity](nabla-infinity/README.md) theoretical framework

## 🤝 Contributing

We welcome contributions at all levels - from working with current implementations to advancing the theoretical framework:

1. **Code Contributions**: Work with implemented systems (Memory, LLM, Events)
2. **Implementation Development**: Help convert agent protocols from placeholders to working code
3. **Documentation**: Maintain consistency between vision and implementation status
4. **Research**: Contribute to Nabla-Infinity consciousness framework development
5. **Applications**: Design and implement real-world use cases

### Development Workflow
- **Foundation First**: Build on working implementations
- **Clear Status**: Always indicate implementation vs. planning
- **Incremental Progress**: Move features from planned to implemented systematically
- **Vision Integrity**: Preserve ambitious goals while delivering practical value

---

**🎯 Prismatic** - *Building a revolutionary AI consciousness framework through solid engineering and transparent development*

*This documentation system combines working implementation with ambitious vision, providing clear guidance for both current development and future possibilities.*
# Documentation Index

> **Evidence-Based Documentation System** — Every claim backed by auditable sources, following Comtesse principles of zero hallucination and complete traceability.

---

## 🧭 **Navigation & Structure**

### 📋 **Architecture Decision Records (ADRs)**

> _Status: Active | Evidence Level: Complete | Last Audit: 2024-12-28_

| ADR                                                                                   | Status      | Type         | Impact | Evidence                          |
| ------------------------------------------------------------------------------------- | ----------- | ------------ | ------ | --------------------------------- |
| [ADR-0001](./adrs/adr-0001-core-system-instructions.md)                               | ✅ Accepted | Foundation   | High   | `git:commits`, `ci:validation`    |
| [ADR-0002](./adrs/adr-0002-project-instructions-and-workflow.md)                      | ✅ Accepted | Process      | High   | `workflow:alpine-climbing`        |
| [ADR-0003](./adrs/adr-0003-traits-vs-modalities.md)                                   | ✅ Accepted | Architecture | Medium | `lib:traits`, `test:coverage`     |
| [ADR-0004](./adrs/adr-0004-replay-and-scoring-engine.md)                              | ✅ Accepted | Core Feature | High   | `lib:scoring`, `test:integration` |
| [ADR-0005](./adrs/adr-0005-llm-client-architecture.md)                                | ✅ Accepted | Integration  | Medium | `lib:llm_client`                  |
| [ADR-0006](./adrs/adr-0006-documentation-synchronization-and-justfile-integration.md) | ✅ Accepted | Tooling      | Medium | `justfile:tasks`                  |
| [ADR-0007](./adrs/adr-0007-strict-compilation-and-ci-consistency.md)                  | ✅ Accepted | Quality      | High   | `ci:validation`, `mix:strict`     |
| [ADR-0008](./adrs/adr-0008-garden-read-only-legacy-integration.md)                    | ✅ Accepted | Legacy       | Low    | `garden:readonly`                 |
| [ADR-0020](./adrs/adr-0020-exdocs-integration-documentation-browser.md)            | ✅ Accepted | UI Feature   | High   | `docs:integration`, `web:browser` |
| [ADR-0021](./adrs/adr-0021-localtunnel-integration-external-access.md)           | ✅ Accepted | Development  | Medium | `mix:tunnel`, `dev:workflow`      |
| [ADR-0022](./adrs/adr-0022-documentation-browsers-navigation-integration.md)     | ✅ Accepted | UI Feature   | High   | `web:liveview`, `docs:browser`    |

**Cross-Reference Health:** ✅ 100% validated | **Template Compliance:** ✅ 100% | **Link Integrity:** ✅ All verified

### 📚 **Technical Documentation**

#### **CI/CD & Operations**

- [**CI/CD Pipeline**](./CI_CD_PIPELINE.md) — Comprehensive pipeline architecture with 5-stage validation
  - _Evidence:_ `.gitlab-ci.yml`, `job:test:results`, `deployment:gigalixir`
  - _Metrics:_ 0 errors, 0 warnings, 100% test coverage
  - _Status:_ ✅ Production-ready

- [**Documentation Ecosystem Dashboard (DocsLive)**](../lib/sig_web/live/docs_live.ex) — Real-time health monitoring and validation system
  - _Evidence:_ `SigWeb.DocsLive`, `test:docs_live_test.exs`, `regression:prevention`
  - _Metrics:_ Health score visualization, link validation workflows, tab navigation
  - _Status:_ ✅ Production-ready with comprehensive regression tests
  - _Features:_ Interactive health monitoring, automated validation, file organization analysis

- [**Documentation Tooling Summary**](./DOCUMENTATION_TOOLING_SUMMARY.md) — Complete validation and compliance system
  - _Evidence:_ `lib/mix/tasks/docs_validate.ex`, `ci:validation:jobs`
  - _Metrics:_ 100% link validation, ADR compliance enforcement
  - _Status:_ ✅ Fully implemented

#### **Environment & Setup**

- [**Environment Configuration**](./ENVIRONMENT.md) — Development environment setup and validation
  - _Evidence:_ `.envrc`, `mix:env.check`, `scripts:setup`
  - _Metrics:_ Environment validation passes
  - _Status:_ ✅ Maintained

### 📈 **Changelog & Versioning**

> _Versioned changelog system with automated generation and GitLab integration_

- [**Changelog Directory**](./changelog/) — Version-specific changelogs with commit traceability
  - _Evidence:_ `mix:changelog:generate`, `git:commit:links`
  - _Coverage:_ All releases from v0.2.0+
  - _Status:_ ✅ Automated

### 🌱 **Garden (Legacy Projects)**

> _Read-only archive of legacy concepts and explorations_

- [**Garden Index**](./garden/) — Historical project concepts and prototypes
  - _Evidence:_ `adr-0008:garden-read-only-legacy-integration`
  - _Status:_ 📚 Archived (Read-only)
  - _Notable Projects:_ Comtesse (commit analysis), Prismatic (data processing)

---

## 🎯 **Documentation Principles**

### **Evidence-First Documentation**

Following Comtesse methodology, all documentation claims must be:

1. **Traceable** — Every statement links to verifiable sources
2. **Auditable** — Evidence IDs format: `source:location:range`
3. **Deterministic** — Same input → same documentation output
4. **Minimal Context** — Only necessary information included
5. **Non-Hallucinating** — No unsupported claims or assumptions

### **Quality Gates**

- ✅ **Link Validation:** 100% internal/external links verified
- ✅ **ADR Compliance:** Template adherence enforced
- ✅ **Cross-References:** Bidirectional relationship validation
- ✅ **Version Consistency:** Synchronized across all documents
- ✅ **Evidence Verification:** All claims cite valid sources

### **AIAD Six Sigma Quality Enforcement**

> _Comprehensive quality gate system achieving 100/100 quality score through NO MERCY, NO DOUBTS doctrine_

- [**AIAD SIX SIGMA Documentation**](./AIAD_SIX_SIGMA.md) — Complete doctrine, gate descriptions, and technical guide
  - _Evidence:_ `lib/mix/tasks/quality.gates.ex`, `100/100 quality score`
  - _Status:_ ✅ Production-ready with 13/13 perfect domains

- [**Six Sigma Quick Reference**](./SIX_SIGMA_QUICK_REFERENCE.md) — Developer-friendly cheat sheet
  - _Evidence:_ Derived from AIAD_SIX_SIGMA.md
  - _Status:_ ✅ Ready for developer use

- [**Six Sigma Troubleshooting**](./SIX_SIGMA_TROUBLESHOOTING.md) — Solutions for common gate failures
  - _Evidence:_ Compiled from production experience
  - _Status:_ ✅ Covers all major failure scenarios

**Quick Commands:**
```bash
mix quality.gates                    # Run all gates
mix quality.gates --verbose          # Verbose output
mix quality.gates --suggest-healing  # Auto-healing suggestions
```

---

## 🔍 **Search & Discovery**

### **By Topic**

- **Architecture:** ADR-0001, ADR-0003, ADR-0005, ADR-0009
- **Process & Workflow:** ADR-0002, ADR-0006
- **Quality & Validation:** ADR-0007, Documentation Tooling
- **CI/CD & Operations:** CI/CD Pipeline, Environment Setup
- **Legacy & Historical:** Garden projects, ADR-0008

### **By Status**

- **Active/Implemented:** All current ADRs, CI/CD system, tooling
- **Archived:** Garden projects, superseded decisions
- **Deprecated:** None currently

### **By Impact Level**

- **High Impact:** ADR-0001, ADR-0002, ADR-0004, ADR-0007, CI/CD
- **Medium Impact:** ADR-0003, ADR-0005, ADR-0006, ADR-0009, Tooling
- **Low Impact:** ADR-0008, Legacy documentation

---

## 🛠️ **Developer Quick Reference**

### **Documentation Commands**

```bash
# Complete documentation validation
mix docs.validate

# ADR management
mix adr.validate --strict
mix adr.create "New Decision Title"
mix adr.completeness

# ADR Comment Agent (Evidence-Based Analysis)
mix adr.comment docs/adrs/adr-0001.md                    # Review analysis
mix adr.comment docs/adrs/adr-0001.md --mode validate    # Strict validation
mix adr.comment docs/adrs/adr-0001.md --mode suggest     # Improvement suggestions
mix adr.comment docs/adrs/adr-0001.md --mode cross_ref   # Cross-reference analysis
mix adr.comment docs/adrs/adr-0001.md --strict --ci      # CI mode with strict evidence

# Link checking
mix docs.validate links --external-timeout 10000

# Pre-commit validation
mix precommit
```

### **Quality Assurance**

```bash
# Comprehensive validation suite
mix check.all

# CI-optimized validation
mix docs.validate --ci
mix adr.ci.validate

# Pre-release validation
mix precommit --strict
```

### **Six Sigma Quality Gates**

```bash
# Full quality gate validation
mix quality.gates                      # Run all 13 domains
mix quality.gates --verbose            # Detailed output
mix quality.gates --save-baseline      # Save as baseline
mix quality.gates --compare-baseline   # Compare with baseline
mix quality.gates --suggest-healing    # Get fix suggestions
mix quality.gates --auto-heal          # Auto-trigger healing

# Individual gates
mix quality.memory_safety              # String.to_atom violations
mix quality.timing_patterns            # Process.sleep in lib/
mix quality.todo_triage                # TODO format validation
mix quality.typespec_coverage          # @spec coverage

# Compilation checks
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors

# Static analysis
mix credo --strict
mix dialyzer
```

### **Changelog & Versioning**

```bash
# Generate changelog
mix changelog.generate

# Version management
mix version.current
mix version.bump minor
```

---

## 📊 **Documentation Metrics**

---

## 🛡️ OSINT Source Indexing: Timeout, Retry, and Error Handling

### Timeout & Retry Strategy

- All HTTP requests to Meilisearch (and other OSINT sources) use a configurable timeout (default: 5s, can be increased in config).
- Transient timeouts (e.g., `%Req.TransportError{reason: :timeout}`) are automatically retried up to 4 times with exponential backoff (1s, 2s, 4s, 8s).
- Persistent timeouts (after all retries) are logged as errors, including the request details and source URL for operator review.

### Error Logging

- All failed source indexing attempts (including timeouts and HTTP errors) are logged with:
  - Source ID and readable ID
  - File path and source URL (if available)
  - Error details (including full `%Req.TransportError{}` struct)
- Operators can review logs for persistent failures and take corrective action.

### Parallelization & Rate Limiting

- Source indexing is performed in batches (default: 100 per batch).
- For external OSINT sources, rate limiting and parallelization are handled at the batch and request level to avoid overloading external services.
- Rate limiting and concurrency settings can be tuned in the loader and client modules.

### Configuration

- Timeout, retry, and batch size are configurable in the application environment or via loader options.
- Example (in `config.exs`):

  ```elixir
  config :prismatic_storage_meilisearch,
    timeout: 10_000, # 10 seconds
    max_results: 1000
  ```

### Operator Guidance

- Review logs for `[Meilisearch] Persistent timeout` and `[OSINT Sources] Failed to index source` for actionable errors.
- Adjust timeout and retry settings as needed for slow or unreliable sources.
- For persistent failures, verify source availability and network connectivity.

---

| Metric                 | Current | Target | Evidence                   |
| ---------------------- | ------- | ------ | -------------------------- |
| ADR Compliance         | 100%    | 100%   | `ci:adr:validation`        |
| Link Integrity         | 100%    | 100%   | `ci:docs:validate`         |
| Cross-Reference Health | 100%    | 100%   | `mix:adr.cross_ref`        |
| Template Adherence     | 100%    | 100%   | `mix:docs.validate:format` |
| Documentation Coverage | 95%+    | 90%+   | `mix:docs.completeness`    |
| Evidence Traceability  | 100%    | 100%   | Manual audit               |

**Last Audit:** 2025-01-XX | **Next Review:** Every release | **Automated Checks:** Every CI run

---

## 🔐 **Compliance & Standards**

### **Documentation Standards**

- **ADR Template:** Mandatory for all architectural decisions
- **Evidence Citations:** Format `source:location:range` for all claims
- **Version Stamps:** All documents include creation/update timestamps
- **Cross-References:** Bidirectional links maintained automatically

### **Quality Enforcement**

- **Pre-commit Hooks:** Validate documentation on every commit
- **CI/CD Gates:** Documentation validation blocks deployment
- **Automated Audits:** Weekly compliance checks with alerts
- **Evidence Verification:** Monthly manual audit of evidence chains

### **Access & Maintenance**

- **Ownership:** All ADRs have designated owners and reviewers
- **Review Cycle:** Annual review of all active documentation
- **Deprecation Process:** Formal supersession with evidence trail
- **Conflict Resolution:** Structured decision-making via CRD process

---

## 🚀 **Getting Started**

### **For New Contributors**

1. Read [ADR-0001 (Core System Instructions)](./adrs/adr-0001-core-system-instructions.md)
2. Review [ADR-0002 (Project Workflow)](./adrs/adr-0002-project-instructions-and-workflow.md)
3. Set up development environment: [Environment Setup](./ENVIRONMENT.md)
4. Install pre-commit hooks: `./scripts/install-precommit-hooks.sh`
5. Validate setup: `mix env.check && mix precommit`

### **For Documentation Changes**

1. Follow evidence-first principles
2. Validate changes: `mix docs.validate --staged-only`
3. Check ADR compliance: `mix adr.precommit`
4. Ensure cross-references: `mix adr.cross_ref`
5. Commit with validation: Pre-commit hooks enforce quality

---

## 🛡️ Documentation Scan List Maintenance & Missing Files

### Maintaining the Documentation Scan List

- The documentation scanner automatically discovers all Markdown files (`.md`, `.markdown`) under the `docs/` directory.
- To add new documentation to the scan, place your file in the appropriate subdirectory under `docs/`.
- To remove a file from scanning, delete it from the `docs/` directory or move it outside the documentation tree.
- If you rename or move files, update all links and references to avoid broken or missing file warnings.

### Handling Missing Files

- If the scanner encounters missing files (e.g., referenced in links but not present), it will **skip them gracefully** and log a summary at the end of the scan.
- The scan summary will include a list of all missing files for operator review.
- **No excessive warnings** will be logged for each missing file; only a summary is provided.
- To resolve missing file warnings:
  1. Restore or create the missing file in the correct location, **or**
  2. Update or remove links/references to the missing file in your documentation.

### Pre-Scan Validation

- The scanner performs a pre-scan check for file existence before attempting to read or analyze each file.
- This ensures that only valid, present files are processed, and missing files are reported in the summary.

**Best Practice:**  
Run `mix docs.validate` or trigger a documentation health check after making changes to ensure all files are present and all links are valid.

---
### **For Architecture Decisions**

1. Start with concept: Create IDEA document
2. Develop proposal: `mix adr.create "Decision Title"`
3. Gather evidence: Link to implementations, tests, metrics
4. Review process: Include stakeholders and evidence validation
5. Implementation: Track deliverables and acceptance criteria

---

## 📞 **Support & Contact**

- **Documentation Issues:** File GitLab issue with `documentation` label
- **ADR Process Questions:** Contact ADR owners listed in individual files
- **CI/CD Documentation:** See [CI/CD Pipeline](./CI_CD_PIPELINE.md)
- **Tool Support:** Run `mix help` for available documentation commands

---

**Last Updated:** 2025-01-XX | **Version:** 1.0.0 | **Evidence Audit:** ✅ Complete

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
