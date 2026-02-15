+++
title = "AIAD Agent: automated"
weight = 46
[extra]
domain = "critical-automation"
level = "L3"
description = "Automated dependency detection and management agent ensuring all 90 umbrella applications maintain current, secure, and compatible dependency trees"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "whitepaper"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "color-teams", "telemetry", "osint", "genserver", "ets", "umbrella-application"]
domain_normalized = "general"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 1650
quality_score = 92
+++

## Overview

The [AIAD](@/glossary/aiad.md) Automated Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Critical Automation domain of the Prismatic Platform. This agent detects missing, outdated, or vulnerable dependencies across the platform's 90 [umbrella application](@/glossary/umbrella-application.md)s, ensuring that every application maintains a current, secure, and internally consistent dependency tree. In a monorepo with nearly 100 applications sharing common libraries, dependency management is not a peripheral concern -- it is a critical automation function that directly impacts compilation success, security posture, and runtime stability.

The dependency landscape in the Prismatic Platform is complex by nature. Umbrella applications share dependencies through the root `mix.exs` but can also declare application-specific overrides. A version conflict between two applications that share a transitive dependency can cause compilation failures, runtime crashes, or subtle behavioral differences that are difficult to diagnose. The Automated Agent prevents these scenarios by continuously monitoring dependency declarations, detecting version conflicts before they reach compilation, and identifying outdated packages that may contain known security vulnerabilities.

Beyond version management, the agent tracks dependency health signals from external registries (Hex.pm for Elixir packages, npm for JavaScript dependencies used in the promo site). When a dependency is deprecated, archived, or flagged with a security advisory, the Automated Agent surfaces this information with recommended remediation paths. This proactive monitoring transforms dependency management from a reactive maintenance task into a continuous automated assurance function.

## Operational Domain

The Critical Automation domain encompasses platform operations that must execute reliably without human supervision. The Automated Agent operates within this domain as the dependency assurance function, performing scheduled scans, triggered audits, and continuous monitoring of the platform's dependency graph. The operational scope spans Elixir/Hex dependencies in umbrella applications, npm dependencies in the promo site, and system-level dependencies in Docker build configurations.

## Key Capabilities

- **Cross-application dependency scanning** analyzing `mix.exs` files across all 90 umbrella applications to build a unified dependency graph with version constraints, override tracking, and conflict detection
- **Security vulnerability detection** correlating current dependency versions against known vulnerability databases to identify packages requiring immediate upgrade due to published CVEs or security advisories
- **Version conflict resolution** detecting cases where two or more applications require incompatible versions of the same transitive dependency and recommending resolution strategies that maintain compatibility
- **Deprecation monitoring** tracking dependency lifecycle status on external registries and alerting when a dependency is deprecated, archived, or transferred to a new maintainer
- **Automated upgrade proposals** generating dependency upgrade recommendations that include compatibility analysis, changelog summaries, and impact assessment for the affected umbrella applications
- **Lockfile consistency verification** ensuring that `mix.lock` accurately reflects the resolved dependency tree and that no phantom or orphaned dependencies exist

## Technical Architecture

The Automated Agent operates as a [GenServer](@/glossary/genserver.md) that maintains the dependency graph in memory and persists scan results to the platform's quality metrics infrastructure. The dependency graph is represented as a directed acyclic graph where nodes are packages and edges represent version-constrained dependency relationships.

```elixir
defmodule AIAD.Automated.DependencyScanner do
  use GenServer

  @scan_interval_ms :timer.hours(6)

  def scan_all_apps do
    GenServer.call(__MODULE__, :full_scan, :timer.minutes(5))
  end

  def check_vulnerabilities do
    GenServer.call(__MODULE__, :vuln_check, :timer.minutes(2))
  end

  @impl true
  def handle_call(:full_scan, _from, state) do
    apps = discover_umbrella_apps()
    deps = Enum.flat_map(apps, &parse_mix_deps/1)
    graph = build_dependency_graph(deps)
    conflicts = detect_version_conflicts(graph)
    outdated = find_outdated_packages(graph)
    {:reply, {:ok, %{conflicts: conflicts, outdated: outdated}}, %{state | graph: graph}}
  end
end
```

The vulnerability check integrates with Hex.pm's security advisory feed and the `mix_audit` tool to identify packages with known CVEs. Scan results are stored in [ETS](@/glossary/ets.md) for fast access and emitted as [telemetry](@/glossary/telemetry.md) events under `[:prismatic_agents, :automated, :dependency, *]` for dashboard display and alerting.

## Decision Framework

| Dependency State | Severity | Action |
|-----------------|----------|--------|
| Known CVE (critical) | P0 | Immediate upgrade, block deployment |
| Known CVE (moderate) | P1 | Upgrade within 48 hours |
| Deprecated package | P2 | Plan migration within sprint |
| Outdated by 2+ major versions | P2 | Evaluate upgrade path |
| Version conflict detected | P1 | Resolve before next compilation |
| New transitive dependency | P3 | Audit license and security posture |

## Authority Level

**L3** - Strategic Command. The Automated Agent holds multi-domain coordination authority for dependency management across all umbrella applications. This permits cross-application dependency analysis and the authority to flag blocking issues that prevent compilation or deployment. The agent can mandate dependency upgrades for security-critical vulnerabilities without requiring domain-specific approval, reflecting the platform-wide nature of dependency security.

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [absolute-enforcement-commander-v6](@/agents/absolute-enforcement-commander-v6.md) | Quality Gate | Integrates dependency checks into pre-commit quality gates |
| [aiad-deployment-engine](@/agents/aiad-deployment-engine.md) | Deployment Gate | Validates dependency consistency before deployment |
| [alert-management-specialist](@/agents/alert-management-specialist.md) | Alert Router | Routes dependency vulnerability alerts to appropriate teams |
| [aiad-verification-engine](@/agents/aiad-verification-engine.md) | Verification Partner | Validates dependency declarations in agent specifications |

## Performance Characteristics

| Metric | Current | Target | Description |
|--------|---------|--------|-------------|
| **Full scan time** | < 30s | < 60s | Time to scan all 90 umbrella application dependencies |
| **Vulnerability check** | < 15s | < 30s | Time to cross-reference dependencies against CVE databases |
| **Conflict detection** | < 5s | < 10s | Time to identify all version conflicts in dependency graph |
| **Zero known CVEs** | 0 | 0 | Number of dependencies with unpatched critical vulnerabilities |
| **Dependency freshness** | > 90% | > 85% | Percentage of dependencies within one major version of latest |
| **Scan frequency** | Every 6hr | Every 6hr | Scheduled scan interval |

## Enforcement

All dependency management operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Dependencies with known critical CVEs block deployment until patched -- there is no override for shipping known vulnerabilities. Version conflicts that prevent clean compilation are treated as L2 blocking violations. Every dependency addition must include license compatibility verification. The lockfile must be committed and consistent with declared dependencies; lockfile drift is detected and reported as a potential supply chain integrity concern. Dependency scans produce evidence-based reports with specific version recommendations, not vague warnings -- the [NO DOUBTS](@/glossary/no-doubts.md) principle demands actionable intelligence for every finding.

## Related Resources

- [AIAD Standard](@/capabilities/aiad-standard.md) -- Agent specification standard including dependency declarations
- [Technologies](@/technologies/_index.md) -- Platform technology stack and dependency ecosystem
- [Applications](@/apps/_index.md) -- 90+ umbrella applications under dependency monitoring
- [Architecture Overview](@/architecture/_index.md) -- Platform architecture including dependency management patterns
- [NO MERCY](@/capabilities/no-mercy.md) -- Quality enforcement doctrine governing dependency standards
- [Glossary](@/glossary/_index.md) -- Technical terminology and concepts

