# CLAUDE.md - AI Drift Calibrated Decision Layer

| **Field** | **Value** |
|-----------|-----------|
| **Version** | 0.1.0 |
| **Status** | Production Ready |
| **Domain** | Calibrated Drift Detection |
| **Architecture** | 5-Layer Pipeline, Pure Functional Core |
| **Quality Level** | Zero Compromise |

---

## Quick Navigation

| Document | Description |
|----------|-------------|
| [Platform CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| [Production Dashboard](../../apps/prismatic_web/lib/prismatic_web/live/ai_drift/production_live.ex) | Real-time production monitoring |
| [Livebook Laboratory](livebooks/domains/ai_drift_calibration/enterprise_calibration_laboratory.livemd) | Interactive calibration interface |
| [Prismatic Algorithms](../prismatic_algorithms/CLAUDE.md) | Upstream algorithm library |
| [AI Evo Monitor](../app_ai_evo_monitor/CLAUDE.md) | Drift detection primitives |

---

## Overview

`ai_drift` provides a 5-layer calibrated decision pipeline for statistically rigorous drift detection with comprehensive enterprise compliance integration and **production-ready deployment architecture**. Every threshold is derived from a cost model — no hardcoded magic constants.

### NEW: HR Decision Monitoring MVP

**Status**: Production Ready (Mission Juliet Complete)
**Target**: HR Decision Monitoring for Human Resources compliance
**Milestone**: MS-6284157 (Due: 2026-03-11)

The AI Drift platform now includes specialized HR decision monitoring capabilities:

- **Bias Detection**: Multi-algorithm bias detection for hiring, promotion, and performance decisions
- **Fairness Analysis**: Comprehensive fairness metrics (equal opportunity, demographic parity, etc.)
- **Compliance Checking**: EEOC, GDPR, ADA, Title VII, EU AI Act compliance validation
- **Audit Trail**: Cryptographically signed, tamper-evident audit records
- **Real-time Dashboard**: LiveView HR monitoring dashboard at `/ai-drift/hr`
- **Automated Alerts**: Real-time violation detection and compliance notifications

## Production Integration Architecture ✅ COMPLETE

**COSMIC CLEARANCE** - Enterprise-grade production deployment with:

### A/B Testing Framework
- **Parallel policy evaluation** with statistical significance testing
- **Traffic splitting** with configurable allocation (90/10, 80/20, 50/50)
- **Real-time performance monitoring** with automatic rollback
- **Multi-metric comparison** (FPR, TPR, ECE, business cost)

### Hot-Swappable Configuration
- **Zero-downtime parameter updates** via ETS + GenServer
- **Policy versioning** with instant rollback capability
- **Configuration validation** before activation
- **Gradual rollout** with canary deployment patterns

### Real-Time Monitoring Dashboard
- **Live calibration performance metrics** (ECE drift, threshold stability)
- **Parameter sensitivity tracking** with alerting
- **Cost model effectiveness monitoring**
- **Compliance status dashboard** with regulatory alerts

### Performance Optimization
- **Sub-100ms calibration decision latency**
- **Horizontal scaling** with distributed ETS
- **Memory-efficient parameter caching**
- **GPU acceleration** for batch processing

### Integration Architecture
- **Seamless integration** with existing Prismatic platform
- **REST API exposure** via PrismaticAPI auto-discovery
- **Event streaming** via PubSub for real-time updates
- **Telemetry integration** with comprehensive metrics

## Enterprise Compliance Integration

The AI Drift system includes comprehensive regulatory compliance covering:

- **NIS2 Directive (EU 2022/2555)**: Network and Information Security compliance
- **GDPR (EU 2016/679)**: Data Protection and Privacy by Design
- **Basel III**: Banking and Financial Risk Management
- **ISO 27001**: Information Security Management
- **SOX**: Sarbanes-Oxley Financial Reporting
- **Custom Frameworks**: User-defined compliance requirements

### Key Compliance Features

- **Automated Compliance Assessment**: Real-time validation against regulatory requirements
- **Audit Trail Infrastructure**: Immutable logging with cryptographic integrity
- **Governance Workflows**: RBAC, approval workflows, emergency procedures
- **Privacy Integration**: GDPR-compliant data handling throughout pipeline
- **Automated Reporting**: Regulatory documentation generation
- **Risk Management**: Automated risk assessment for parameter changes

### Design Principles

- **No Magic Constants**: Every threshold derived from `cost_fp / (cost_fp + cost_fn)`
- **Compose, Don't Reimplement**: All algorithms delegate to `prismatic_algorithms` and `app_ai_evo_monitor`
- **Stateless Core**: `(reference, observed, policy, calibration_params) -> Decision`
- **Invariant Gates**: Post-condition checks catch bugs like "always-true" detection
- **Artifact Stamping**: Every decision carries commit SHA, config hash, policy version

---

## Architecture: 5-Layer Pipeline

```
L1: Detection   -> raw ensemble scores (KS, PSI)
L2: Calibration -> Platt/isotonic -> P(drift) in [0,1]
L3: Uncertainty -> bootstrap CI + threshold stability
L4: Policy      -> cost(FP)/cost(FN) -> derived threshold
L5: Monitoring  -> rolling PSI on own calibration distribution
```

### Module Map

| Module | Layer | Purpose |
|--------|-------|---------|
| `AiDrift` | Facade | Public API |
| `AiDrift.Pipeline` | All | 5-layer with-chain composition |
| `AiDrift.Ensemble` | L1 | Multi-test orchestrator |
| `AiDrift.Ensemble.TestAdapter` | L1 | Behaviour for test adapters |
| `AiDrift.Ensemble.KsAdapter` | L1 | KS test via DriftDetector |
| `AiDrift.Ensemble.PsiAdapter` | L1 | PSI via Drift module |
| `AiDrift.Calibrator` | L2 | Calibration orchestrator |
| `AiDrift.Calibrator.Params` | L2 | Learned parameter struct |
| `AiDrift.Calibrator.PlattAdapter` | L2 | Platt scaling adapter |
| `AiDrift.Calibrator.IsotonicAdapter` | L2 | Isotonic regression adapter |
| `AiDrift.Uncertainty` | L3 | Bootstrap CI + stability |
| `AiDrift.Policy` | L4 | Versioned policy with cost model |
| `AiDrift.CostModel` | L4 | Bayes decision rule |
| `AiDrift.CalibrationMonitor` | L5 | Self-monitoring via rolling PSI |
| `AiDrift.Decision` | Cross | Result struct |
| `AiDrift.Artifact` | Cross | Forensic stamping |
| `AiDrift.InvariantGates` | Cross | Post-condition validation |
| `AiDrift.GoldenDataset` | Cross | Regression test cases |
| `AiDrift.Types` | Cross | Shared type definitions |

### Production Integration Modules

| Module | Purpose |
|--------|---------|
| `AiDrift.Production` | Main production GenServer with deployment management |
| `AiDrift.Production.ABTestingFramework` | Statistical A/B testing with automatic rollback |
| `AiDrift.Production.ConfigurationManager` | Hot-swappable configuration with zero downtime |
| `AiDrift.Production.MonitoringDashboard` | Real-time metrics and alerting |
| `AiDrift.Production.PerformanceOptimizer` | GPU acceleration and caching |
| `AiDrift.Production.IntegrationManager` | Platform integration and API exposure |

### Enterprise Compliance Modules

| Module | Purpose |
|--------|---------|
| `AiDrift.Enterprise.ComplianceEngine` | Automated regulatory requirement checking |
| `AiDrift.Enterprise.RegulatoryConstraints` | Framework-specific compliance constraints |
| `AiDrift.Enterprise.AuditTrail` | Enhanced immutable audit logging |
| `AiDrift.Enterprise.GovernanceWorkflow` | RBAC, approvals, emergency procedures |
| `AiDrift.Enterprise.ReportingFramework` | Automated compliance documentation |
| `AiDrift.Enterprise.PrivacyIntegration` | GDPR-compliant data handling |

### HR Decision Monitoring Modules

| Module | Purpose |
|--------|---------|
| `AiDrift.HrDecisionMonitor` | Main HR decision analysis coordinator |
| `AiDrift.HrDecisionMonitor.BiasDetector` | Multi-algorithm bias detection system |
| `AiDrift.HrDecisionMonitor.FairnessAnalyzer` | Comprehensive fairness metrics calculator |
| `AiDrift.HrDecisionMonitor.ComplianceChecker` | Multi-framework compliance validator |
| `AiDrift.HrDecisionMonitor.AuditTrail` | HR-specific audit trail with cryptographic signatures |
| `PrismaticWeb.AiDrift.HrDashboardLive` | Real-time HR monitoring LiveView dashboard |

---

## Usage

### Basic Usage

```elixir
# 1. Define policy (cost model drives threshold)
{:ok, policy} = AiDrift.Policy.new(%{
  version: "1.0.0",
  cost_fp: 10.0,
  cost_fn: 100.0,
  profile: :balanced,
  tests: [:ks, :psi],
  calibration_method: :platt
})

# 1b. Define compliance-enabled policy
{:ok, policy} = AiDrift.Policy.new(%{
  version: "1.0.0",
  cost_fp: 10.0,
  cost_fn: 100.0,
  profile: :conservative,
  tests: [:ks, :psi],
  calibration_method: :platt
}, compliance: [:nis2, :sox, :gdpr])

# 2. Train calibration from labeled data
{:ok, cal_params} = AiDrift.train_calibration(
  training_scores, training_labels, :platt
)

# 3. Detect drift (full pipeline)
{:ok, decision} = AiDrift.detect(reference, observed, policy, cal_params)

decision.detected     # => true/false
decision.probability  # => 0.73 (calibrated P(drift))
decision.threshold    # => 0.5 (derived from cost model)
decision.gates_passed # => true

# 4. Fast detection (no uncertainty/monitoring)
{:ok, decision} = AiDrift.detect_fast(reference, observed, policy, cal_params)

# 5. Batch validation
{:ok, :all_passed} = AiDrift.validate_batch(decisions)
```

### Production Usage

```elixir
# 1. Start production system
{:ok, _pid} = AiDrift.Production.start_link()

# 2. Deploy policy with A/B testing
{:ok, deployment_id} = AiDrift.Production.deploy_policy(policy, %{
  rollout_strategy: :canary,
  traffic_split: {90, 10},  # 90% existing, 10% new
  success_threshold: 0.95,
  max_rollout_time: 300_000  # 5 minutes
})

# 3. Monitor deployment
{:ok, status} = AiDrift.Production.deployment_status(deployment_id)

# 4. Production detection with optimization
{:ok, decision} = AiDrift.Production.detect_production(reference, observed, "latest")

# 5. A/B test results
{:ok, results} = AiDrift.Production.ab_test_results(deployment_id)

# 6. Hot configuration update
{:ok, :updated} = AiDrift.Production.update_configuration(%{
  decision_timeout: 80,  # Reduce from 100ms
  max_concurrent_decisions: 1500  # Increase capacity
})

# 7. Emergency rollback
{:ok, :rolled_back} = AiDrift.Production.rollback_deployment(deployment_id)

# 8. Performance optimization
{:ok, optimized_policy} = AiDrift.Production.PerformanceOptimizer.optimize_policy_parameters(
  policy, %{target_latency: 75, target_throughput: 1200}
)

# 9. Real-time monitoring
{:ok, metrics} = AiDrift.Production.monitoring_metrics()
```

### Integration Usage (Auto-exposed via PrismaticAPI)

```bash
# Health check
curl http://localhost:4004/api/v1/ai_drift/get_system_health

# Production detection via REST API
curl -X POST http://localhost:4004/api/v1/ai_drift/detect_production \
  -H "Content-Type: application/json" \
  -d '{
    "reference": [1.0, 2.0, 3.0],
    "observed": [1.1, 2.1, 3.2],
    "policy_version": "latest",
    "opts": {}
  }'

# Deploy policy via API
curl -X POST http://localhost:4004/api/v1/ai_drift/deploy_policy \
  -H "Content-Type: application/json" \
  -d '{
    "policy_attrs": {
      "version": "2.1.0",
      "cost_fp": 1.0,
      "cost_fn": 5.0,
      "profile": "balanced",
      "tests": ["ks", "psi"],
      "calibration_method": "platt"
    },
    "deployment_opts": {
      "rollout_strategy": "canary",
      "traffic_split": [90, 10]
    }
  }'

# Get monitoring metrics
curl http://localhost:4004/api/v1/ai_drift/get_monitoring_metrics
```

### Enterprise Compliance Usage

```elixir
# Compliance assessment
{:ok, assessment} = AiDrift.Enterprise.ComplianceEngine.assess_policy(
  policy, [:nis2, :sox, :gdpr]
)

# Decision validation against frameworks
{:ok, compliant} = AiDrift.Enterprise.ComplianceEngine.validate_decision(
  decision, [:nis2, :sox]
)

# Generate compliance report
{:ok, report} = AiDrift.Enterprise.ReportingFramework.generate_report(%{
  type: :compliance_assessment,
  framework: :nis2,
  date_range: {start_date, end_date},
  format: :pdf
})

# Governance workflow
{:ok, workflow_id} = AiDrift.Enterprise.GovernanceWorkflow.start_approval_workflow(%{
  initiator: "engineer_123",
  action: :policy_change,
  frameworks: [:nis2, :sox],
  justification: "Updated threshold for operational requirements"
})

# Privacy protection (GDPR)
{:ok, protected_policy} = AiDrift.Enterprise.PrivacyIntegration.apply_privacy_protection(
  policy, %{
    processing_purpose: :drift_detection,
    legal_basis: :legitimate_interests,
    data_subjects: [:system_users]
  }
)
```

---

## Dependencies

| Dependency | Purpose |
|------------|---------|
| `prismatic_algorithms` | Calibration, drift, uncertainty, integrity algorithms |
| `app_ai_evo_monitor` | KSWIN/ADWIN/Page-Hinkley drift detection |
| `jason` | JSON encoding for artifact hashing |
| `stream_data` | Property-based testing (test only) |

---

## Testing

```bash
cd apps/ai_drift
mix test                    # All tests
mix test --only property    # Property-based tests only
mix compile --warnings-as-errors  # Zero warnings
```

---

**Compliance**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)
