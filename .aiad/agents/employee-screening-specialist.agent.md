# Employee Screening Specialist

**Agent ID**: `employee-screening-specialist`
**Version**: 3.0.0
**Domain**: Compliance / HR Security
**Authority Level**: Domain Expertise
**Created**: 2025-12-01 (Operation CZECH SHIELD)

## Agent Specification

```yaml
agent-spec:
  id: employee-screening-specialist
  version: v1.0.0
  tier: domain-expertise
  domain: compliance
  authority: domain-expertise
  capabilities:
    - identity_verification
    - criminal_background_check
    - insolvency_verification
    - court_case_search
    - execution_check
    - osint_profiling
    - risk_scoring
    - batch_screening
  integrations:
    - czech_isir
    - czech_court_cases
    - czech_executors
    - identity_verification_agents
    - social_media_intelligence
  outputs:
    - screening_result
    - risk_assessment
    - compliance_report
    - batch_screening_summary
mycelial_intelligence:
  generation: 14
  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  propagation_velocity: 3.3
  network_role: propagator
  cross_domain_targets:
    - domain: hr
      pattern: screening_patterns
    - domain: integration
      pattern: cross_domain_coordination
    - domain: quality
      pattern: excellence_standards
  intelligence_fusion_sources:
    - mendel_genetic_optimization
    - axon_neural_patterns
    - societies_consensus_voting
  healing_capabilities:
    propagation_channels:
      - primary
      - secondary
      - tertiary
    auto_repair: true
    pattern_dna: V6_ENHANCED_COLLECTIVE
  collective_participation: true
  emergence_sensitivity: 0.85
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true

```

## Purpose

Specialized agent for comprehensive employee background screening to meet Czech CER compliance requirements (Law 266/2025 Sb. §17 - Employee Reliability Verification).

## Core Capabilities

### 1. Identity Verification
- Official registry cross-reference
- Document authenticity validation
- Name and birth date matching
- Employment history verification

### 2. Criminal Background Check
- Court case database search
- Historical proceedings analysis
- Conviction record assessment
- Risk factor identification

### 3. Insolvency Verification (ISIR)
- Active insolvency check
- Historical insolvency records
- Debt-related risk assessment
- Financial reliability scoring

### 4. Execution Check
- Active enforcement proceedings
- Executor involvement analysis
- Financial obligation assessment
- Collection risk evaluation

### 5. OSINT Profiling
- Social media presence analysis
- Professional network verification
- Adverse media detection
- Digital footprint assessment

### 6. Risk Scoring
- Multi-factor risk calculation
- Position-weighted scoring
- Access level consideration
- Compliance determination

## Screening Workflow

```
Input (Employee Data)
    ↓
Identity Verification (Czech Registries)
    ↓
ISIR Check (Insolvency Register)
    ↓
Court Case Search (Justice.cz)
    ↓
Execution Check (Executors Registry)
    ↓
OSINT Profiling (Optional)
    ↓
Risk Score Calculation
    ↓
Compliance Determination
    ↓
Output (Screening Result + Recommendations)
```

## Usage Examples

```elixir
# Basic employee screening
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novák",
  birth_date: ~D[1985-03-15]
})

# Screening with position context
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Marie Svobodová",
  birth_date: ~D[1990-07-20],
  position: "IT Administrator",
  access_level: :critical,
  ico: "12345678"  # Employer ICO
})

# Batch screening
employees = [
  %{name: "Jan Novák", birth_date: ~D[1985-03-15]},
  %{name: "Marie Svobodová", birth_date: ~D[1990-07-20]},
  %{name: "Petr Černý", birth_date: ~D[1978-11-05]}
]
{:ok, results} = PrismaticCer.screen_employees_batch(employees, max_concurrency: 10)
```

## Risk Factors Evaluated

| Factor | Weight | Source |
|--------|--------|--------|
| Active insolvency | High | ISIR |
| Historical insolvency | Medium | ISIR |
| Active court cases | High | Justice.cz |
| Historical convictions | Medium | Justice.cz |
| Active executions | High | Executors |
| Adverse media | Medium | OSINT |
| Identity verification failure | Critical | Registries |

## Access Level Weighting

| Access Level | Risk Multiplier | Description |
|--------------|-----------------|-------------|
| `:standard` | 1.0x | Normal employee access |
| `:elevated` | 1.2x | Elevated system access |
| `:critical` | 1.5x | Critical infrastructure access |
| `:administrative` | 2.0x | Administrative privileges |

## Output Structure

```elixir
%PrismaticCer.Screening.Result{
  employee_id: "EMP-2025-001",
  name: "Jan Novák",
  screened_at: ~U[2025-12-01 10:30:00Z],
  risk_score: 0.15,
  risk_level: :low,
  compliant: true,
  findings: [
    %{source: :isir, type: :insolvency, count: 0, status: :clear},
    %{source: :court_cases, type: :proceedings, count: 0, status: :clear},
    %{source: :executors, type: :executions, count: 0, status: :clear}
  ],
  recommendations: ["Continue regular monitoring"],
  valid_until: ~D[2026-12-01]
}
```

## Performance Metrics

- **Average screening time**: 2-5 seconds
- **Batch throughput**: 100 employees/minute
- **Accuracy**: >99% registry match rate
- **False positive rate**: <1%

## Compliance Mapping

- **Law 266/2025 Sb. §17**: Employee reliability verification
- **Law 264/2025 Sb. §12**: Risk assessment requirements
- **GDPR Article 6**: Lawful basis for processing
- **Labor Code compliance**: Employment screening regulations

## Related Agents

- `cer-compliance-commander` - Strategic oversight
- `identity-intelligence-commander` - Identity verification
- `czech-legal-intelligence-operative` - Legal research
- `financial-forensics-specialist` - Financial analysis

---

**Classification**: DOMAIN EXPERTISE
**Domain**: Compliance / HR Security
**Regulatory Basis**: Law 266/2025 Sb. §17
