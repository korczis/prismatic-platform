# Prismatic Perimeter - Architecture Document

**Version**: 1.0.0
**Status**: M46 MVP Implementation
**Last Updated**: 2026-01-01

## Overview

Prismatic Perimeter is an External Attack Surface Management (EASM) platform providing continuous discovery, monitoring, and risk assessment of external-facing assets. It is designed for competitive parity with BitSight, Black Kite, and SecurityScorecard, with unique advantages in NIS2/ZKB compliance automation.

## Architecture Principles

### 1. Trust Boundary Layering

The system implements three critical trust boundary layers:

```
┌─────────────────────────────────────────────────────────────────────┐
│                      TRUST BOUNDARY ARCHITECTURE                     │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │ LAYER 1: TENANT ISOLATION                                    │   │
│  │ ┌─────────────┐ ┌─────────────┐ ┌─────────────┐             │   │
│  │ │  Tenant A   │ │  Tenant B   │ │  Tenant C   │             │   │
│  │ │ ┌─────────┐ │ │ ┌─────────┐ │ │ ┌─────────┐ │             │   │
│  │ │ │Workspace│ │ │ │Workspace│ │ │ │Workspace│ │             │   │
│  │ │ └─────────┘ │ │ └─────────┘ │ │ └─────────┘ │             │   │
│  │ └─────────────┘ └─────────────┘ └─────────────┘             │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                              │                                      │
│                              ▼                                      │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │ LAYER 2: DATA IMMUTABILITY                                   │   │
│  │                                                              │   │
│  │  Evidence₁ ──SHA256──▶ Evidence₂ ──SHA256──▶ Evidence₃      │   │
│  │     │                      │                      │          │   │
│  │     └──────────────────────┴──────────────────────┘          │   │
│  │                    Hash Chain                                │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                              │                                      │
│                              ▼                                      │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │ LAYER 3: INFERENCE DETERMINISM                               │   │
│  │                                                              │   │
│  │  Inputs ──▶ [Risk Scorer] ──▶ Outputs ──▶ Replay Snapshot   │   │
│  │                  │                                           │   │
│  │           Explainable                                        │   │
│  │           Factor Chain                                       │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### 2. Component Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        PRISMATIC PERIMETER                          │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │                         API LAYER                             │  │
│  │  PrismaticPerimeterWeb.discover/2                               │  │
│  │  PrismaticPerimeterWeb.security_rating/2                        │  │
│  │  PrismaticPerimeterWeb.assess_risk/2                            │  │
│  │  PrismaticPerimeterWeb.assess_compliance/3                      │  │
│  │  PrismaticPerimeterWeb.start_monitoring/2                       │  │
│  └──────────────────────────────────────────────────────────────┘  │
│                              │                                      │
│           ┌──────────────────┼──────────────────┐                  │
│           ▼                  ▼                  ▼                  │
│  ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐      │
│  │  Attack Surface │ │  Risk Engine    │ │  Compliance     │      │
│  │  Discovery      │ │                 │ │  Assessment     │      │
│  │                 │ │  UnifiedScorer  │ │                 │      │
│  │  - Domains      │ │  - Multi-factor │ │  - NIS2         │      │
│  │  - IPs          │ │  - Evidence     │ │  - ZKB 264/2025 │      │
│  │  - Certs        │ │  - Trends       │ │  - Controls     │      │
│  │  - Services     │ │  - Grades       │ │  - Gaps         │      │
│  └─────────────────┘ └─────────────────┘ └─────────────────┘      │
│           │                  │                  │                  │
│           └──────────────────┼──────────────────┘                  │
│                              ▼                                      │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │                   EVIDENCE LAYER                              │  │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐             │  │
│  │  │ OSINT       │ │ Threat      │ │ Audit       │             │  │
│  │  │ Sources     │ │ Intelligence│ │ Trail       │             │  │
│  │  │ (120+)      │ │ Aggregator  │ │ Generator   │             │  │
│  │  └─────────────┘ └─────────────┘ └─────────────┘             │  │
│  └──────────────────────────────────────────────────────────────┘  │
│                              │                                      │
│                              ▼                                      │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │                   TRUST BOUNDARIES                            │  │
│  │  TrustBoundaries GenServer                                   │  │
│  │  - Tenant isolation                                          │  │
│  │  - Evidence hash chains                                      │  │
│  │  - Replay snapshots                                          │  │
│  │  - Cryptographic verification                                │  │
│  └──────────────────────────────────────────────────────────────┘  │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## Core Modules

### 1. PrismaticPerimeter (Main API)

Entry point for all EASM operations:

```elixir
# Asset Discovery
{:ok, surface} = PrismaticPerimeterWeb.discover("example.com", depth: :deep)

# Security Rating
{:ok, rating} = PrismaticPerimeterWeb.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}

# Risk Assessment
{:ok, risk} = PrismaticPerimeterWeb.assess_risk("example.com")
# => %{score: 0.35, level: :medium, trend: :improving}

# Compliance Assessment
{:ok, compliance} = PrismaticPerimeterWeb.assess_compliance("example.com", [:nis2, :zkb_264_2025])
```

### 2. UnifiedScorer (Risk Engine)

GenServer implementing multi-factor risk scoring:

| Factor | Weight | Description |
|--------|--------|-------------|
| Network Security | 20% | Exposed services, open ports |
| Application Security | 20% | Web vulnerabilities, headers |
| Patching Cadence | 15% | CVE remediation speed |
| DNS/Email Security | 10% | SPF, DKIM, DMARC |
| Threat Intelligence | 15% | IOCs, blocklists |
| Compliance | 10% | Framework adherence |
| Cloud Security | 10% | Cloud misconfigurations |

### 3. Assessor (Compliance Engine)

GenServer for compliance assessment:

- **NIS2 Directive**: EU 2022/2555 requirements
- **ZKB 264/2025**: Czech Cybersecurity Act

### 4. TrustBoundaries (Security Layer)

GenServer implementing trust boundary enforcement:

```elixir
# Tenant Access Control
{:ok, :authorized} = TrustBoundaries.validate_tenant_access(tenant_id, resource_id)

# Evidence with Cryptographic Verification
{:ok, evidence} = TrustBoundaries.create_evidence(data, source, tenant_id)
{:ok, :verified} = TrustBoundaries.verify_evidence(evidence)

# Deterministic Replay
{:ok, snapshot} = TrustBoundaries.create_replay_snapshot(assessment, inputs, tenant_id)
{:ok, :verified} = TrustBoundaries.replay_snapshot(snapshot)
```

## Data Flow

### Risk Assessment Flow

```
                    ┌─────────────────┐
                    │   User Request  │
                    │  assess_risk()  │
                    └────────┬────────┘
                             │
                             ▼
              ┌──────────────────────────────┐
              │     Attack Surface Fetch     │
              │   (cached or new discovery)  │
              └──────────────┬───────────────┘
                             │
              ┌──────────────┼──────────────┐
              ▼              ▼              ▼
        ┌──────────┐  ┌──────────┐  ┌──────────┐
        │ Network  │  │ App Sec  │  │ Threat   │
        │ Analysis │  │ Analysis │  │ Intel    │
        └────┬─────┘  └────┬─────┘  └────┬─────┘
             │             │             │
             └─────────────┼─────────────┘
                           ▼
              ┌──────────────────────────────┐
              │      Evidence Collection     │
              │   (immutable, hash-chained)  │
              └──────────────┬───────────────┘
                             │
                             ▼
              ┌──────────────────────────────┐
              │      UnifiedScorer           │
              │   (multi-factor weighting)   │
              └──────────────┬───────────────┘
                             │
                             ▼
              ┌──────────────────────────────┐
              │      Replay Snapshot         │
              │   (deterministic audit)      │
              └──────────────┬───────────────┘
                             │
                             ▼
              ┌──────────────────────────────┐
              │      Risk Assessment         │
              │   (score, grade, trend)      │
              └──────────────────────────────┘
```

### Compliance Assessment Flow

```
              ┌─────────────────┐
              │   User Request  │
              │assess_compliance│
              └────────┬────────┘
                       │
                       ▼
         ┌─────────────────────────────┐
         │    Framework Selection      │
         │    [:nis2, :zkb_264_2025]   │
         └─────────────┬───────────────┘
                       │
         ┌─────────────┼─────────────┐
         ▼             ▼             ▼
   ┌──────────┐ ┌──────────┐ ┌──────────┐
   │ Attack   │ │ Evidence │ │ Control  │
   │ Surface  │ │ Mapping  │ │ Matching │
   └────┬─────┘ └────┬─────┘ └────┬─────┘
        │            │            │
        └────────────┼────────────┘
                     ▼
         ┌─────────────────────────────┐
         │     Per-Framework Eval      │
         │ ┌─────────┐ ┌─────────────┐ │
         │ │  NIS2   │ │ ZKB 264/25  │ │
         │ │ Art.21  │ │ Sec. 7-17   │ │
         │ └─────────┘ └─────────────┘ │
         └─────────────┬───────────────┘
                       │
                       ▼
         ┌─────────────────────────────┐
         │    Compliance Report        │
         │  - Score per framework      │
         │  - Control gaps             │
         │  - Recommendations          │
         │  - Evidence chain           │
         └─────────────────────────────┘
```

## Security Model

### Tenant Isolation

Every operation is scoped to a tenant:

```elixir
# All resources registered to tenant
TrustBoundaries.register_resource(tenant_id, domain, %{type: :domain})

# Access validated before any operation
case TrustBoundaries.validate_tenant_access(tenant_id, resource_id) do
  {:ok, :authorized} -> proceed_with_operation()
  {:error, :unauthorized} -> deny_with_audit()
end
```

### Evidence Immutability

All evidence is hash-chained:

```
Evidence₁                Evidence₂                Evidence₃
┌──────────────┐        ┌──────────────┐        ┌──────────────┐
│ id: ev-001   │        │ id: ev-002   │        │ id: ev-003   │
│ data: {...}  │        │ data: {...}  │        │ data: {...}  │
│ prev: nil    │───────▶│ prev: hash₁  │───────▶│ prev: hash₂  │
│ hash: hash₁  │        │ hash: hash₂  │        │ hash: hash₃  │
└──────────────┘        └──────────────┘        └──────────────┘
```

### Deterministic Replay

Every assessment captures a replay snapshot:

```elixir
%{
  id: "snap-abc123",
  tenant_id: "tenant-xyz",
  assessment_id: "assess-789",
  inputs: %{
    domain: "example.com",
    attack_surface: %{...},
    evidence: [...]
  },
  outputs: %{
    score: 0.35,
    grade: :B,
    factors: [...]
  },
  hash: "sha256-...",
  created_at: ~U[2026-01-01 12:00:00Z]
}
```

## Integration Points

### Internal Dependencies

| Module | Purpose |
|--------|---------|
| `prismatic_perimeter_core` | Workspace, Evidence, Audit primitives |
| `prismatic_compliance` | NIS2/ZKB framework definitions |
| `prismatic_osint_sources` | 120+ OSINT adapters |
| `prismatic_osint_network` | Network discovery tools |
| `prismatic_cer` | Risk calculation patterns |

### External Integrations

| Service | Purpose |
|---------|---------|
| VirusTotal | Malware/reputation |
| Shodan | Exposed services |
| AlienVault OTX | Threat intelligence |
| GreyNoise | IP reputation |
| Have I Been Pwned | Breach detection |

## Scaling Considerations

### Horizontal Scaling

- GenServer per tenant for isolation
- Broadway pipelines for bulk discovery
- ETS caching for hot data
- PostgreSQL for persistence

### Performance Targets

| Operation | Target Latency |
|-----------|---------------|
| Quick Discovery | < 5s |
| Deep Discovery | < 60s |
| Risk Assessment | < 2s |
| Compliance Check | < 5s |
| Continuous Monitor | 60s interval |

## Monitoring & Observability

### Telemetry Events

```elixir
[:prismatic_perimeter, :discovery, :start]
[:prismatic_perimeter, :discovery, :complete]
[:prismatic_perimeter, :risk_assessment, :complete]
[:prismatic_perimeter, :compliance_assessment, :complete]
[:prismatic_perimeter, :trust_boundaries, :tenant_access]
[:prismatic_perimeter, :trust_boundaries, :evidence_created]
[:prismatic_perimeter, :trust_boundaries, :snapshot_created]
```

### Metrics

- Discovery count per tenant
- Assessment latency histograms
- Compliance score distributions
- Trust violation counts

## Future Considerations

1. **Real-time Streaming**: WebSocket-based live updates
2. **ML-based Scoring**: Predictive risk modeling
3. **Federated Discovery**: Cross-tenant threat sharing
4. **Automated Remediation**: Integration with SOAR platforms

---

**M46 Milestone**: MVP Prismatic Perimeter (Competitive Baseline)
**Due Date**: 2026-01-31
**Status**: Implementation Complete

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
