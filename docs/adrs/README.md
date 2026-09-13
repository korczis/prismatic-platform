# Architecture Decision Records

**Total ADRs**: 100  
**Location**: `docs/adrs/` — the single canonical directory  
**Numbering**: every ADR id is unique; ids are never reused.

> Previously ADRs lived in three directories (`docs/adr/`, `docs/adrs/`,
> `docs/architecture/adr/`) with 26 ids used in more than one place and
> ADR-028..034 present in all three. They were consolidated here; ADRs that
> had to give up a colliding id were renumbered into the 0059+ range and all
> inbound links were rewritten. No ADR was deleted.

| ADR | Title | Status |
|-----|-------|--------|
| [ADR-0000](adr-0000.md) | ADR-NNNN: [Title] |  |
| [ADR-0001](adr-0001-core-system-instructions.md) | Core System Instructions | ACCEPTED |
| [ADR-0002](adr-0002-project-instructions-and-workflow.md) | Project Instructions & Workflow | ACCEPTED |
| [ADR-0003](adr-0003-traits-vs-modalities.md) | Traits vs Modalities Design | ACCEPTED |
| [ADR-0004](adr-0004-replay-and-scoring-engine.md) | Replay & Scoring Engine | ACCEPTED |
| [ADR-0005](adr-0005-llm-client-architecture.md) | LLM Client Architecture | ACCEPTED |
| [ADR-0006](adr-0006-documentation-synchronization-and-justfile-integration.md) | Documentation Synchronization and Justfile Integration | ACCEPTED |
| [ADR-0007](adr-0007-strict-compilation-and-ci-consistency.md) | Strict Compilation and CI Consistency | ACCEPTED |
| [ADR-0008](adr-0008-garden-read-only-legacy-integration.md) | Garden Read-Only Legacy Integration | ACCEPTED |
| [ADR-0009](adr-0009-mix-task-architecture-dot-notation.md) | Mix Task Architecture - Dot Notation and One Module Per File | — |
| [ADR-0010](adr-0010-blackboard-system-architecture.md) | Blackboard System Architecture | ACCEPTED |
| [ADR-0011](adr-0011-ideas-system-architecture.md) | Ideas System Architecture - Innovation Management for Multi-Agent Development | — |
| [ADR-0012](ADR-0012-due-diligence-mvp.md) | Due Diligence MVP Architecture | ACCEPTED |
| [ADR-0013](adr-0013-enhanced-zed-agent-profiles.md) | Enhanced Zed Agent Profiles for Sig Project Development | — |
| [ADR-0014](adr-0014-feature-system-architecture.md) | FEATURE System Architecture - Implementation Specification Management | — |
| [ADR-0015](adr-0015-reality-driven-development.md) | Reality-Driven Development Flow | — |
| [ADR-0016](adr-0016-prismatic-ui-architecture.md) | Prismatic UI Architecture & Navigation System | ACCEPTED |
| [ADR-0017](adr-0017-multi-agent-chat-interface.md) | Multi-Agent Chat Interface Implementation | ACCEPTED |
| [ADR-0018](adr-0018-system-dashboard-implementation.md) | System Dashboard & Landing Page Implementation | ACCEPTED |
| [ADR-0019](adr-0019-ui-ux-polish-irc-improvements.md) | UI/UX Polish & IRC Chat Interface Improvements | ACCEPTED |
| [ADR-0020](adr-0020-exdocs-integration-documentation-browser.md) | ExDocs Integration and Documentation Browser | ACCEPTED |
| [ADR-0021](adr-0021-localtunnel-integration-external-access.md) | LocalTunnel Integration for External Access | ACCEPTED |
| [ADR-0022](adr-0022-documentation-browsers-navigation-integration.md) | Documentation Browsers and Navigation Integration | ACCEPTED |
| [ADR-0023](adr-0023-ollama-model-integration-architecture.md) | Ollama Model Integration Architecture | ACCEPTED |
| [ADR-0024](adr-0024-prismatic-ui-ux-design-standards.md) | Prismatic UI/UX Design Standards & Component Guidelines | ACCEPTED |
| [ADR-0025](adr-0025-anti-procrastination-system.md) | Anti-Procrastination System | ACCEPTED |
| [ADR-0026](adr-0026-openapi-swagger-standards.md) | OpenAPI/Swagger API Documentation Standards | ACCEPTED |
| [ADR-0027](adr-0027-chat-channel-url-routing.md) | Chat Channel URL Routing | ACCEPTED |
| [ADR-0028](adr-0028-mandatory-regression-testing.md) | Mandatory Regression Testing for Bug Fixes | ACCEPTED |
| [ADR-0029](adr-0029-static-documentation-route.md) | Static Documentation Route Implementation | ACCEPTED |
| [ADR-0030](adr-0030-ideas-documentation-integration.md) | IDEAS Documentation Integration in ExDocs | ACCEPTED |
| [ADR-0031](adr-0031-enhanced-markdown-processing-and-documentation-visibility.md) | Enhanced Markdown Processing and Documentation Visibility | PROPOSED |
| [ADR-0032](adr-0032-documentation-naming-convention-exdoc-enhancement.md) | 🏗️ ADR-0032: Documentation Naming Convention & ExDoc Enhancement | ACCEPTED |
| [ADR-0033](adr-0033-daisyui-removal-pure-tailwind.md) | Daisy UI Removal - Pure Tailwind CSS Architecture | IMPLEMENTED |
| [ADR-0034](adr-0034-ui-rebuild-typescript-flowbite.md) | Complete UI Rebuild - TypeScript + Flowbite Architecture | IN PROGRESS |
| [ADR-0035](adr-0035-typescript-coding-standards.md) | TypeScript Coding Standards and Best Practices | APPROVED |
| [ADR-0036](adr-0036-single-source-of-truth-documentation.md) | Single Source of Truth Documentation | ACCEPTED |
| [ADR-0037](adr-0037-comprehensive-llm-implementation.md) | Comprehensive Multi-Backend LLM Implementation | ACCEPTED |
| [ADR-0038](adr-0038-automated-git-workflow-with-tagging.md) | Automated Git Workflow with Semantic Tagging | ACCEPTED |
| [ADR-0039](adr-0039-nebulex-caching-optimization.md) | Nebulex Caching Optimization for Markdown Documentation | ACCEPTED |
| [ADR-0050](adr-0050-comprehensive-osint-system.md) | Comprehensive OSINT System for Czech Public Registries | — |
| [ADR-0051](adr-0051-multi-database-persistence-architecture.md) | Multi-Database Persistence Architecture | — |
| [ADR-0052](adr-0052-advanced-search-system-architecture.md) | Advanced Search System Architecture | PROPOSED |
| [ADR-0053](adr-0053-meilisearch-vector-search-integration.md) | MeiliSearch Vector Search Integration | ACCEPTED |
| [ADR-0054](adr-0054-rust-nifs-embedding-performance.md) | Rust NIFs for High-Performance Embedding Generation | PROPOSED |
| [ADR-0055](adr-0055-comprehensive-agent-society-osint-integration.md) | Comprehensive Agent-Society OSINT Integration with Vector Search | IMPLEMENTED |
| [ADR-0056](adr-0056-smalltalk-ide-integration.md) | Smalltalk-like IDE Integration for Live System Development | IMPLEMENTED |
| [ADR-0057](adr-0057-unified-multi-agent-platform-integration.md) | Unified Multi-Agent Platform Integration | IMPLEMENTED |
| [ADR-0058](ADR-0058-mcp-completion-and-self-healing.md) | MCP Completion & Self-Healing Architecture | PROPOSED |
| [ADR-0059](ADR-0059-phase-4-integration-test-adr.md) | ADR-NNNN: [Title] |  |
| [ADR-0060](ADR-0060-process-sleep-prohibition.md) | Process.sleep Prohibition in lib/ Directories | ACCEPTED |
| [ADR-0061](ADR-0061-decimal-guard-elimination.md) | Decimal Function Guard Clause Elimination | ACCEPTED |
| [ADR-0062](ADR-0062-ops-suite-taxonomy-implementation.md) | Ops Suite Taxonomy Implementation | PROPOSED |
| [ADR-0063](ADR-0063-apps-registry-production-deployment.md) | Apps Registry Production Deployment System | PROPOSED |
| [ADR-0064](ADR-0064-string-to-atom-whitelist-policy.md) | String.to_atom Whitelist Policy at Input Boundaries | ACCEPTED |
| [ADR-0065](ADR-0065-labs-sandboxed-environments.md) | Labs Sandboxed Environments for Cognitive Development | PROPOSED |
| [ADR-0066](ADR-0066-telemetry-standardization.md) | Telemetry Standardization for Hygiene Operations | ACCEPTED |
| [ADR-0067](ADR-0067-lean4-formal-verification-integration.md) | Lean4 Formal Verification Integration with NIF Fallback | PROPOSED |
| [ADR-0068](ADR-0068-static-analysis-enforcement.md) | Static Analysis Quality Gates Enforcement Policy | ACCEPTED |
| [ADR-0069](ADR-0069-smalltalk-cognitive-modeling-integration.md) | Smalltalk Cognitive Modeling Integration | PROPOSED |
| [ADR-0070](ADR-0070-self-improving-adr-system.md) | Self-Improving ADR System with AI Analysis | PROPOSED |
| [ADR-0071](ADR-0071-carousel-real-time-integration.md) | Carousel Real-Time Integration with Phoenix LiveView | PROPOSED |
| [ADR-0072](ADR-0072-enhanced-security-rbac-classification.md) | Enhanced Security RBAC with Classification-Based Access Control | PROPOSED |
| [ADR-0073](ADR-0073-telemetry-enhanced-monitoring.md) | Enhanced Telemetry Integration for Ops Suite | PROPOSED |
| [ADR-0074](ADR-0074-cognitive-trait-modality-system.md) | Cognitive Trait and Modality System Integration | PROPOSED |
| [ADR-0075](ADR-0075-agent-society-ops-integration.md) | Agent Society Integration with Ops Suite | PROPOSED |
| [ADR-0076](ADR-0076-to-026-comprehensive-implementation-adrs.md) | to ADR-026: Comprehensive Implementation ADRs | PROPOSED |
| [ADR-0077](ADR-0077-implementation-strategy-and-sequencing.md) | Implementation Strategy and Sequencing for Ops Suite | PROPOSED |
| [ADR-0078](ADR-0078-meilisearch-vector-memory-integration.md) | Meilisearch Vector Memory Integration for Unified Semantic Search | PROPOSED |
| [ADR-0079](ADR-0079-process-sleep-ban-in-production.md) | Process.sleep Ban in Production Code |  |
| [ADR-0080](ADR-0080-decimal-guard-function-restriction.md) | Decimal.* Function Guard Restriction |  |
| [ADR-0081](ADR-0081-string-to-atom-whitelist-policy.md) | String.to_atom Whitelist Policy |  |
| [ADR-0082](ADR-0082-claude-code-v2-integration-strategy.md) | Claude Code v2.0.42+ Comprehensive Integration Strategy |  |
| [ADR-0083](ADR-0083-telemetry-event-standardization.md) | Telemetry Event Standardization |  |
| [ADR-0084](ADR-0084-wmd-contestability-contract.md) | WMD Contestability Contract | ACCEPTED |
| [ADR-0085](ADR-0085-wmd-contestability-foundation.md) | WMD Contestability Foundation | ACCEPTED |
| [ADR-0086](ADR-0086-platform-scalability-renaissance.md) | Platform Scalability Renaissance | PROPOSED |
| [ADR-0087](ADR-0087-umbrella-structure.md) | Umbrella Application Structure | ACCEPTED |
| [ADR-0088](ADR-0088-security-model.md) | Security Model | ACCEPTED |
| [ADR-0089](ADR-0089-models-directory.md) | Models Directory Architecture | — |
| [ADR-0090](ADR-0090-osint-provider-architecture.md) | OSINT Provider Architecture for Czech Registry Integration | — |
| [ADR-0091](ADR-0091-ui-component-system-implementation.md) | UI Component System Implementation | ACCEPTED |
| [ADR-0092](ADR-0092-frontend-conventions-governance.md) | Front-end Conventions & Governance (TypeScript + Composition) | ACCEPTED |
| [ADR-0093](ADR-0093-enhanced-livedashboard-telemetry-implementation.md) | Enhanced LiveDashboard and Telemetry Implementation | ACCEPTED |
| [ADR-0094](ADR-0094-prismatic-singularity-ui-architecture.md) | Prismatic Singularity UI Architecture | ACCEPTED |
| [ADR-0095](ADR-0095-production-asset-retention-strategy.md) | Production Asset Retention Strategy for Development Artifacts | — |
| [ADR-0096](ADR-0096-hot-code-swap-module-versioning.md) | Hot Code Swap and Module Versioning System | — |
| [ADR-0097](ADR-0097-workspace-scoping-architecture.md) | Workspace Scoping Architecture | IMPLEMENTED |
| [ADR-0098](ADR-0098-browser-e2e-mcp-integration.md) | — Browser E2E + MCP browser tooling | — |
| [ADR-0099](ADR-0099-aiad-prompt-artifact-contract.md) | AIAD Prompt Artifact Contract | — |
| [ADR-0100](ADR-0100-epistemic-maintenance-control-plane.md) | — Epistemic Maintenance Control Plane | — |
| [ADR-0101](ADR-0101-docs-prompt-corpus-lifecycle.md) | docs/prompts Corpus Lifecycle | — |
| [ADR-0102](ADR-0102-provenance-spine-chain-of-custody.md) | Provenance Spine — Chain of Custody (Phase 07, slice P0) | — |
| [ADR-0103](ADR-0103-canonical-cognitive-domain-model.md) | Canonical Cognitive Domain Model (Phase 07A) | — |
| [ADR-0104](ADR-0104-transformation-architecture.md) | Transformation Architecture — One Engine, Two Kinds, Explicit Escapes (Phase 07, P1) | — |
| [ADR-0105](ADR-0105-artifact-provenance-graph-architecture.md) | Artifact, Provenance & Graph Architecture | — |
| [ADR-0106](ADR-0106-case-consolidation.md) | Case Consolidation — jeden kanonický Case (Phase 07, slice P1.3) | — |
| [ADR-0107](ADR-0107-product-positioning-competitive-landscape.md) | Product Positioning & Competitive Landscape | — |
| [ADR-0108](ADR-0108-migration-roadmap-deletion-strategy.md) | Migration Roadmap & Deletion Strategy (Phase 07) | — |
| [ADR-0109](ADR-0109-reference-topology-core.md) | Rekurzivní bidirekcionální referenční topologie — jádrová vrstva (schema + resolver + NLLB rozšíření) | — |
| [ADR-0110](ADR-0110-obsidian-knowledge-vault-and-markdown-compiler.md) | Obsidian Knowledge Vault + Markdown Knowledge Compiler (Phase 1) | — |
| [ADR-0111](ADR-0111-authority-boundary-for-self-modifying-subsystems.md) | Authority Boundary for Self-Modifying Subsystems | — |
| [ADR-0112](ADR-0112-milestone-execution-protocol.md) | Milestone Execution Protocol — planning plane over GitLab | — |
| [ADR-0113](ADR-0113-vendor-neutral-session-continuity-protocol.md) | Vendor-neutral session continuity protocol (.ai/) | SUPERSEDED by ADR-0114 |
| [ADR-0114](ADR-0114-majordomus-supervisory-control-layer.md) | Majordomus as the supervisory control layer (.ai/) | — |
