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
word_count = 2100
quality_score = 95
+++

## Overview

The [AIAD](@/glossary/aiad.md) Automated Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Critical Automation domain of the Prismatic Platform. This agent detects missing, outdated, or vulnerable dependencies across the platform's 90 [umbrella application](@/glossary/umbrella-application.md)s, ensuring that every application maintains a current, secure, and internally consistent dependency tree. In a monorepo with nearly 100 applications sharing common libraries, dependency management is not a peripheral concern -- it is a critical automation function that directly impacts compilation success, security posture, and runtime stability.

The dependency landscape in the Prismatic Platform is complex by nature. Umbrella applications share dependencies through the root `mix.exs` but can also declare application-specific overrides. A version conflict between two applications that share a transitive dependency can cause compilation failures, runtime crashes, or subtle behavioral differences that are difficult to diagnose. The Automated Agent prevents these scenarios by continuously monitoring dependency declarations, detecting version conflicts before they reach compilation, and identifying outdated packages that may contain known security vulnerabilities.

Beyond version management, the agent tracks dependency health signals from external registries (Hex.pm for Elixir packages, npm for JavaScript dependencies used in the promo site). When a dependency is deprecated, archived, or flagged with a security advisory, the Automated Agent surfaces this information with recommended remediation paths. This proactive monitoring transforms dependency management from a reactive maintenance task into a continuous automated assurance function.

## Architecture

The Automated Agent operates as a [GenServer](@/glossary/genserver.md) that maintains the dependency graph in memory and persists scan results to the platform's quality metrics infrastructure. The dependency graph is represented as a directed acyclic graph where nodes are packages and edges represent version-constrained dependency relationships.

The graph construction process begins by scanning all `mix.exs` files across the 90 umbrella applications, extracting dependency declarations with version constraints. Each dependency is resolved to its actual version from the `mix.lock` file, and transitive dependencies are expanded to build the complete dependency closure. The resulting graph enables rapid conflict detection: if two applications require incompatible versions of the same transitive dependency, the graph structure immediately reveals the conflict path.

Scan results are stored in [ETS](@/glossary/ets.md) for fast access by the enforcement commander and dashboard systems. [Telemetry](@/glossary/telemetry.md) events under `[:prismatic_agents, :automated, :dependency, *]` provide real-time visibility into dependency health metrics. The agent maintains a vulnerability cache that correlates current dependency versions against known CVE databases, with cache invalidation triggered by external registry polling on a 6-hour cycle.

The architecture separates scanning (reading and parsing dependency files), analysis (conflict detection, vulnerability correlation, freshness evaluation), and reporting (structured output for dashboards and alerting). This separation enables each concern to evolve independently and supports parallel execution of analysis functions.

## Core Capabilities

- **Cross-application dependency scanning** analyzing `mix.exs` files across all 90 umbrella applications to build a unified dependency graph with version constraints, override tracking, and conflict detection
- **Security vulnerability detection** correlating current dependency versions against known vulnerability databases to identify packages requiring immediate upgrade due to published CVEs or security advisories
- **Version conflict resolution** detecting cases where two or more applications require incompatible versions of the same transitive dependency and recommending resolution strategies that maintain compatibility
- **Deprecation monitoring** tracking dependency lifecycle status on external registries and alerting when a dependency is deprecated, archived, or transferred to a new maintainer
- **Automated upgrade proposals** generating dependency upgrade recommendations that include compatibility analysis, changelog summaries, and impact assessment for the affected umbrella applications
- **Lockfile consistency verification** ensuring that `mix.lock` accurately reflects the resolved dependency tree and that no phantom or orphaned dependencies exist

## Implementation

The core implementation provides a GenServer-based dependency scanner with scheduled scanning and vulnerability correlation.

```elixir
defmodule AIAD.Automated.DependencyScanner do
  use GenServer

  @scan_interval_ms :timer.hours(6)
  @vulnerability_sources [:hex_advisories, :mix_audit, :cve_database]

  def scan_all_apps do
    GenServer.call(__MODULE__, :full_scan, :timer.minutes(5))
  end

  def check_vulnerabilities do
    GenServer.call(__MODULE__, :vuln_check, :timer.minutes(2))
  end

  def get_dependency_graph do
    GenServer.call(__MODULE__, :get_graph)
  end

  def check_conflicts do
    GenServer.call(__MODULE__, :check_conflicts)
  end

  @impl true
  def handle_call(:full_scan, _from, state) do
    apps = discover_umbrella_apps()
    deps = Enum.flat_map(apps, &parse_mix_deps/1)
    graph = build_dependency_graph(deps)
    conflicts = detect_version_conflicts(graph)
    outdated = find_outdated_packages(graph)
    deprecated = check_deprecation_status(graph)

    scan_result = %{
      conflicts: conflicts,
      outdated: outdated,
      deprecated: deprecated,
      total_deps: graph_size(graph),
      scanned_at: DateTime.utc_now()
    }

    store_in_ets(scan_result)
    emit_scan_telemetry(scan_result)
    {:reply, {:ok, scan_result}, %{state | graph: graph, last_scan: scan_result}}
  end

  @impl true
  def handle_call(:vuln_check, _from, state) do
    vulnerabilities = Enum.flat_map(@vulnerability_sources, fn source ->
      correlate_dependencies(state.graph, source)
    end)

    classified = classify_vulnerabilities(vulnerabilities)
    {:reply, {:ok, classified}, %{state | last_vuln_check: classified}}
  end

  defp classify_vulnerabilities(vulns) do
    Enum.group_by(vulns, fn vuln ->
      case vuln.severity do
        s when s >= 9.0 -> :critical
        s when s >= 7.0 -> :high
        s when s >= 4.0 -> :moderate
        _ -> :low
      end
    end)
  end
end
```

The vulnerability check integrates with Hex.pm's security advisory feed and the `mix_audit` tool to identify packages with known CVEs. Vulnerability classification uses CVSS scores to determine severity, with critical vulnerabilities (9.0+) triggering immediate deployment blocks and high vulnerabilities (7.0+) requiring remediation within 48 hours.

## Integration Points

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [absolute-enforcement-commander-v6](@/agents/absolute-enforcement-commander-v6.md) | Quality Gate | Integrates dependency checks into pre-commit quality gates |
| [aiad-deployment-engine](@/agents/aiad-deployment-engine.md) | Deployment Gate | Validates dependency consistency before deployment |
| [alert-management-specialist](@/agents/alert-management-specialist.md) | Alert Router | Routes dependency vulnerability alerts to appropriate teams |
| [aiad-verification-engine](@/agents/aiad-verification-engine.md) | Verification Partner | Validates dependency declarations in agent specifications |
| [aiad-dashboard-commander](@/agents/aiad-dashboard-commander.md) | Visibility | Displays dependency health metrics on monitoring dashboards |

## Operational Workflow

The dependency management workflow operates on a continuous scan-analyze-report cycle with event-driven escalation for critical findings.

| Dependency State | Severity | Action |
|-----------------|----------|--------|
| Known CVE (critical) | P0 | Immediate upgrade, block deployment |
| Known CVE (moderate) | P1 | Upgrade within 48 hours |
| Deprecated package | P2 | Plan migration within sprint |
| Outdated by 2+ major versions | P2 | Evaluate upgrade path |
| Version conflict detected | P1 | Resolve before next compilation |
| New transitive dependency | P3 | Audit license and security posture |

Scheduled scans run every 6 hours during normal operation, with on-demand scans triggered by dependency file modifications. Each scan produces a structured report comparing current state against the previous scan, highlighting new conflicts, newly discovered vulnerabilities, and changes in dependency freshness. The workflow integrates with the session lifecycle system -- session start triggers a focused dependency check for applications modified in the current session scope.

## NABLA Compliance

The Automated Agent operates under NABLA Infinity axiom compliance for dependency management decisions.

**Signal Plurality.** Vulnerability assessments combine multiple independent sources: Hex.pm advisories, mix_audit results, and CVE database correlations. No vulnerability classification relies on a single source. This plurality reduces both false positives (alerts for non-existent vulnerabilities) and false negatives (missed actual vulnerabilities).

**Provenance Mandatory.** Every dependency recommendation includes traceable provenance: the specific CVE identifier, the advisory source, the affected version range, and the recommended remediation version. Operators can trace any recommendation back to its originating evidence.

**Time Decay.** Vulnerability assessments carry timestamps and freshness indicators. Advisory databases are refreshed on each scan cycle, and cached vulnerability data older than 24 hours is marked as potentially stale. This prevents operators from acting on outdated vulnerability information.

## Configuration

```elixir
config :prismatic_agents, AIAD.Automated.DependencyScanner,
  scan_interval_ms: :timer.hours(6),
  vulnerability_sources: [:hex_advisories, :mix_audit, :cve_database],
  critical_cve_blocks_deploy: true,
  lockfile_consistency_check: true,
  deprecation_monitoring: true,
  telemetry_prefix: [:prismatic_agents, :automated, :dependency]
```

The AIAD specification at `.aiad/agents/aiad-agent-automated.agent.md` defines L3 strategic command authority with enforcement block requiring `no-mercy-no-doubts` doctrine compliance. The `critical_cve_blocks_deploy` flag is enabled by default and cannot be disabled in production environments.

## Performance

| Metric | Current | Target | Description |
|--------|---------|--------|-------------|
| **Full scan time** | < 30s | < 60s | Time to scan all 90 umbrella application dependencies |
| **Vulnerability check** | < 15s | < 30s | Time to cross-reference dependencies against CVE databases |
| **Conflict detection** | < 5s | < 10s | Time to identify all version conflicts in dependency graph |
| **Zero known CVEs** | 0 | 0 | Number of dependencies with unpatched critical vulnerabilities |
| **Dependency freshness** | > 90% | > 85% | Percentage of dependencies within one major version of latest |
| **Scan frequency** | Every 6hr | Every 6hr | Scheduled scan interval |

## Related Resources

- [AIAD Standard](@/capabilities/aiad-standard.md) -- Agent specification standard including dependency declarations
- [Technologies](@/technologies/_index.md) -- Platform technology stack and dependency ecosystem
- [Applications](@/apps/_index.md) -- 90+ umbrella applications under dependency monitoring
- [Architecture Overview](@/architecture/_index.md) -- Platform architecture including dependency management patterns
- [NO MERCY](@/capabilities/no-mercy.md) -- Quality enforcement doctrine governing dependency standards
- [Glossary](@/glossary/_index.md) -- Technical terminology and concepts
