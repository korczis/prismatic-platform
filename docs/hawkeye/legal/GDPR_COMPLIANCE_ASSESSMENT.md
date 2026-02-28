# GDPR Compliance Assessment: Probabilistic Decision-Maker Inference

**Document Version**: 1.0
**Date**: December 17, 2024
**Classification**: CONFIDENTIAL - Legal Review
**Authority**: COSMIC CLEARANCE
**System**: HAWKEYE Visitor Intelligence v2.6

---

## Executive Summary

This document provides a comprehensive GDPR compliance assessment for the HAWKEYE probabilistic decision-maker inference system. The assessment confirms that the system can operate lawfully under **Article 6(1)(f) - Legitimate Interest** as its legal basis, subject to implementing the documented safeguards and transparency measures.

**Key Finding**: The system's probabilistic framing and epistemic honesty framework provide strong technical safeguards that support GDPR compliance when combined with appropriate transparency and rights management.

---

## 1. Legal Basis Validation

### 1.1 Selected Legal Basis: Legitimate Interest (Art. 6(1)(f))

**Determination**: HAWKEYE operates under Legitimate Interest as its lawful basis for processing.

**Justification**:
- **Business Purpose**: B2B lead qualification and sales prospecting
- **Necessity**: Essential for identifying potential business decision-makers visiting websites
- **Proportionality**: Limited to business context, not consumer profiling
- **Safeguards**: Probabilistic framing prevents definitive identification claims

### 1.2 Alternative Legal Bases Considered

| Legal Basis | Applicability | Reason for Rejection |
|-------------|---------------|----------------------|
| Consent (Art. 6(1)(a)) | Not practical | Cannot obtain prior consent from unknown visitors |
| Contract (Art. 6(1)(b)) | Not applicable | No contractual relationship with visitors |
| Legal Obligation (Art. 6(1)(c)) | Not applicable | No legal requirement to identify visitors |
| Vital Interests (Art. 6(1)(d)) | Not applicable | Not life-or-death situations |
| Public Task (Art. 6(1)(e)) | Not applicable | Not a public authority function |

### 1.3 Three-Part Test for Legitimate Interest

✅ **Purpose Test**: Identifying B2B decision-makers is a legitimate business interest
✅ **Necessity Test**: No less intrusive method achieves the same B2B prospecting goal
✅ **Balancing Test**: Business interests outweigh limited privacy impact (see Section 2)

---

## 2. Legitimate Interest Assessment (LIA)

### 2.1 Purpose and Benefits

**Legitimate Interest Pursued**:
- Identifying potential B2B customers visiting company websites
- Qualifying leads for sales outreach
- Understanding visitor intent for business development

**Benefits**:
- **Data Controller**: Improved sales efficiency, reduced cold outreach
- **Data Subjects**: More relevant business communications
- **Third Parties**: Better market insights for B2B ecosystem

### 2.2 Necessity Assessment

**Why Processing is Necessary**:
1. Anonymous website traffic provides no actionable business intelligence
2. Manual qualification is not scalable for modern B2B operations
3. Probabilistic inference is the least intrusive method for B2B identification

**Less Intrusive Alternatives Considered**:
- ❌ **Mandatory Registration**: Too high friction, reduces legitimate traffic
- ❌ **Cookie Consent Walls**: Poor user experience, regulatory concerns
- ❌ **IP-Only Analysis**: Insufficient accuracy for B2B use cases
- ✅ **Probabilistic Inference**: Optimal balance of utility and privacy

### 2.3 Impact Assessment

**Nature of Data Processed**:
- Public company information (domain, industry, size)
- Behavioral signals (pages viewed, time spent, actions taken)
- Inferred professional role (with confidence scores)
- No special category data (Art. 9) processed

**Scope and Scale**:
- Limited to B2B context (professional capacity only)
- Time-limited retention (90 days default)
- Probabilistic, not deterministic identification

**Privacy Impact Level**: **MEDIUM**
- Professional context reduces sensitivity
- Public data sources minimize intrusion
- Probabilistic nature provides inherent privacy protection

### 2.4 Balancing of Interests

| Factor | Controller Interest | Individual Impact | Weight |
|--------|-------------------|------------------|---------|
| **Data Type** | Business contact info | Professional only | Favors Controller |
| **Data Source** | Public + behavioral | Limited intrusion | Neutral |
| **Purpose** | B2B sales | Business context | Favors Controller |
| **Transparency** | Full disclosure | Clear information | Favors Individual |
| **Control** | Opt-out available | Rights exercisable | Favors Individual |
| **Safeguards** | Probabilistic only | No definitive claims | Favors Individual |

**Balancing Conclusion**: ✅ Legitimate interests NOT overridden by individual rights

### 2.5 Safeguards and Mitigation Measures

1. **Technical Safeguards**:
   - Epistemic honesty framework (abstention when uncertain)
   - SafeCandidate pattern (70% confidence threshold)
   - Probabilistic framing in all outputs
   - No automated decision-making with legal effects

2. **Organizational Safeguards**:
   - Regular training on probabilistic vs deterministic claims
   - Clear internal policies on inference use
   - Audit logging of all inferences
   - Regular accuracy monitoring

3. **Transparency Safeguards**:
   - Clear privacy notices
   - Inference methodology disclosure
   - Confidence score transparency
   - Right to explanation implementation

---

## 3. Probabilistic Framing Compliance

### 3.1 Required Framing Standards

**Compliant Language Examples**:
- ✅ "Based on behavioral analysis, there's a 72% likelihood this visitor is Jan Novák"
- ✅ "Our inference suggests (confidence: 68%) a senior decision-maker role"
- ✅ "Probabilistic assessment indicates potential CTO-level visitor"

**Non-Compliant Language (MUST AVOID)**:
- ❌ "This visitor IS Jan Novák"
- ❌ "We have identified the CTO"
- ❌ "Confirmed: Senior Executive visiting"

### 3.2 Implementation Requirements

```elixir
defmodule HAWKEYE.Compliance.ProbabilisticFraming do
  @moduledoc """
  Ensures all outputs use probabilistic language
  """

  def format_inference(candidate, confidence) do
    %{
      inference_type: "probabilistic",
      confidence_percentage: confidence,
      disclaimer: "This is a statistical inference, not a factual determination",
      candidate: sanitize_candidate(candidate),
      evidence_basis: list_evidence_types()
    }
  end

  defp sanitize_candidate(candidate) do
    %{
      likely_name: candidate.name,
      probable_role: candidate.role,
      inference_timestamp: DateTime.utc_now(),
      abstention_available: true
    }
  end
end
```

### 3.3 User Interface Requirements

All UI elements MUST include:
1. Confidence percentage display
2. "Likely" or "Probable" qualifiers
3. Tooltip explaining probabilistic nature
4. Link to methodology documentation

---

## 4. Transparency Requirements (Art. 13/14)

### 4.1 Privacy Notice Requirements

**Mandatory Disclosures**:
- Identity of controller and DPO contact
- Purposes (B2B lead qualification)
- Legal basis (Legitimate Interest with LIA summary)
- Data categories (public, behavioral, inferred)
- Recipients (sales teams, CRM systems)
- Retention (90 days default)
- Rights available (access, erasure, objection)
- Inference methodology overview

### 4.2 Proposed Privacy Policy Addition

```markdown
## 6. Visitor Intelligence and Probabilistic Inference

We use advanced analytics to make probabilistic inferences about business visitors to our website. This helps us identify potential B2B customers and qualify leads for our sales team.

### What We Infer
- Likely company affiliation
- Probable professional role
- Potential decision-making authority
- Business intent signals

### How We Infer
Our system combines:
- Public company information
- Behavioral patterns on our website
- Industry-standard B2B data sources
- Statistical modeling techniques

### Important: Probabilistic Nature
All inferences are **probabilistic assessments**, not factual determinations. We assign confidence scores to each inference and abstain from conclusions when confidence is below 70%.

### Your Rights
You have the right to:
- Access any inferences made about you
- Correct inaccurate inferences
- Object to inference processing
- Request inference deletion
- Receive an explanation of our methodology

To exercise these rights, contact: privacy@company.com
```

### 4.3 Just-in-Time Notifications

Implement contextual notices when inferences are displayed:

```html
<div class="inference-notice">
  ℹ️ This is a probabilistic inference with 72% confidence.
  <a href="/privacy/inference-methodology">Learn how we make inferences</a>
</div>
```

---

## 5. Data Subject Rights Implementation (Art. 15-22)

### 5.1 Right to Access (Art. 15)

**Implementation Requirements**:

```elixir
defmodule HAWKEYE.GDPR.AccessRequest do
  def handle_access_request(email) do
    %{
      inferences_made: get_all_inferences(email),
      confidence_scores: get_confidence_history(email),
      data_sources: list_data_sources_used(email),
      processing_purposes: ["B2B lead qualification"],
      retention_period: "90 days from last activity",
      recipients: ["Internal sales team", "CRM system"],
      safeguards: describe_safeguards()
    }
  end
end
```

**Response Timeline**: Within 30 days of verified request

### 5.2 Right to Erasure (Art. 17)

**Erasure Triggers**:
- Data no longer necessary (after 90 days)
- Individual objects to processing
- Data unlawfully processed
- Legal obligation to erase

**Implementation**:
```elixir
defmodule HAWKEYE.GDPR.Erasure do
  def process_erasure_request(identifier) do
    # Cascade deletion through all systems
    delete_visitor_sessions(identifier)
    delete_candidates(identifier)
    delete_inferences(identifier)
    delete_enrichment_cache(identifier)

    # Maintain erasure log for compliance
    log_erasure_request(identifier, DateTime.utc_now())

    # Confirm deletion
    {:ok, "All inferences and associated data erased"}
  end
end
```

### 5.3 Right to Object (Art. 21)

**Objection Handling Process**:

1. **Immediate Suppression**: Stop processing upon objection
2. **Compelling Grounds Test**: Assess if we have overriding legitimate grounds
3. **Default to Cessation**: Unless legal claims establish/exercise/defense
4. **Confirmation**: Notify individual of processing cessation

```elixir
defmodule HAWKEYE.GDPR.Objection do
  def handle_objection(email) do
    # Immediate suppression
    add_to_suppression_list(email)

    # Stop all inference processing
    halt_inference_pipeline(email)

    # Unless compelling legitimate grounds (rare in B2B context)
    unless compelling_grounds?(email) do
      permanent_suppression(email)
    end

    send_confirmation(email)
  end
end
```

### 5.4 Right to Rectification (Art. 16)

**Correction Mechanism**:

```elixir
defmodule HAWKEYE.GDPR.Rectification do
  def correct_inference(inference_id, corrections) do
    # Update inference with corrections
    updated = apply_corrections(inference_id, corrections)

    # Propagate to all systems
    sync_to_crm(updated)
    update_dashboards(updated)

    # Maintain audit trail
    log_rectification(inference_id, corrections)

    {:ok, updated}
  end
end
```

### 5.5 Right to Explanation (Art. 22)

While HAWKEYE doesn't make fully automated decisions with legal effects, we provide transparency:

```elixir
defmodule HAWKEYE.GDPR.Explanation do
  def explain_inference(inference_id) do
    %{
      methodology: "Probabilistic inference using public and behavioral data",
      factors: [
        "Company domain match",
        "Behavioral patterns",
        "Time spent on pricing pages",
        "Content engagement"
      ],
      confidence_calculation: "Weighted average of signal strengths",
      human_involvement: "All outreach requires human review",
      abstention_logic: "System abstains below 70% confidence"
    }
  end
end
```

---

## 6. Special Considerations for Probabilistic Systems

### 6.1 Epistemic Honesty as Privacy Protection

The epistemic honesty framework provides inherent privacy protection:

- **Abstention Engine**: Refuses to make inferences below 70% confidence
- **Transparent Uncertainty**: Always discloses confidence levels
- **No False Certainty**: Never claims definitive identification
- **Audit Trail**: Complete record of inference reasoning

### 6.2 Automated Decision-Making (Art. 22)

**Assessment**: HAWKEYE does NOT engage in prohibited automated decision-making

| Criterion | HAWKEYE Status | Compliant? |
|-----------|----------------|------------|
| Fully automated? | No - requires human review | ✅ Yes |
| Legal effects? | No - B2B prospecting only | ✅ Yes |
| Similarly significant effects? | No - professional context | ✅ Yes |
| Profiling for decisions? | Inference only, not decision | ✅ Yes |

### 6.3 Data Protection by Design (Art. 25)

**Privacy-Preserving Features**:

1. **SafeCandidate Pattern**: Compile-time PII protection
2. **Confidence Thresholds**: Automatic abstention below 70%
3. **Time-Limited Processing**: 90-day automatic expiry
4. **Purpose Limitation**: B2B context only
5. **Data Minimization**: Only professional inferences

---

## 7. Data Processing Agreement (DPA) Template

### 7.1 Key Clauses for HAWKEYE DPA

```markdown
## Data Processing Agreement - HAWKEYE Visitor Intelligence

### 1. Processing Scope
Processor shall perform probabilistic inference services to identify likely B2B decision-makers visiting Controller's website, strictly limited to professional capacity assessments.

### 2. Nature of Processing
- Behavioral analysis of website interactions
- Enrichment with public B2B data sources
- Probabilistic role and identity inference
- Confidence scoring and abstention logic

### 3. Special Obligations
Processor commits to:
- Maintain probabilistic framing in all outputs
- Abstain from inferences below 70% confidence
- Provide transparency on inference methodology
- Enable all GDPR rights for data subjects
- Delete data after 90 days unless instructed otherwise

### 4. Sub-processors
Approved sub-processors:
- Hunter.io (email finding)
- People Data Labs (enrichment)
- Lusha (backup enrichment)
[Controller notification required for changes]

### 5. Security Measures
- Encryption at rest and in transit
- Access controls and audit logging
- Regular penetration testing
- Incident response procedures
- Annual security audits

### 6. International Transfers
Data remains within EU/EEA unless:
- Standard Contractual Clauses executed
- Adequacy decision in place
- Other valid transfer mechanism
```

---

## 8. Risk Assessment and Mitigation

### 8.1 Identified Risks

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| **Over-confidence in inference** | Medium | High | Epistemic framework with abstention |
| **Misuse for consumer profiling** | Low | High | Technical controls limiting to B2B |
| **Data breach of inferences** | Low | Medium | Encryption, access controls |
| **Regulatory challenge** | Medium | High | Strong LIA documentation |
| **Accuracy complaints** | High | Low | Clear probabilistic disclaimers |
| **Scope creep to B2C** | Low | High | Policy and technical barriers |

### 8.2 Residual Risk Assessment

After implementing all safeguards:
- **Overall Residual Risk**: **LOW-MEDIUM**
- **Acceptability**: Within risk appetite for B2B operations
- **Monitoring**: Quarterly risk review required

---

## 9. Compliance Recommendations

### 9.1 Immediate Actions (Priority 1)

1. **Update Privacy Policy** with inference disclosure (Section 4.2)
2. **Implement Rights Management** system (Section 5)
3. **Deploy Probabilistic Framing** validation (Section 3.2)
4. **Create Suppression List** for objections
5. **Document LIA** publicly (summary version)

### 9.2 Short-term Actions (30 days)

1. **Train Sales Team** on probabilistic language
2. **Audit UI Elements** for compliance
3. **Establish DPO Oversight** for inference operations
4. **Create Template Responses** for rights requests
5. **Implement Retention Automation** (90-day deletion)

### 9.3 Long-term Actions (90 days)

1. **Privacy Impact Assessment** (PIA) for full system
2. **Third-party Audit** of inference methodology
3. **Establish Accuracy Monitoring** program
4. **Create Public Transparency Report**
5. **ISO 27001 Certification** consideration

### 9.4 Implementation Changes

**Code-level Requirements**:

```elixir
defmodule HAWKEYE.Compliance.Requirements do
  @doc """
  Mandatory compliance checks before any inference use
  """
  def pre_inference_checks(visitor_data) do
    with :ok <- check_suppression_list(visitor_data),
         :ok <- verify_b2b_context(visitor_data),
         :ok <- validate_data_age(visitor_data),
         :ok <- check_purpose_limitation(visitor_data) do
      {:ok, :proceed}
    else
      {:error, reason} -> {:error, :must_abstain, reason}
    end
  end

  def post_inference_checks(inference) do
    with :ok <- validate_probabilistic_language(inference),
         :ok <- verify_confidence_threshold(inference),
         :ok <- ensure_audit_logged(inference) do
      {:ok, inference}
    else
      {:error, reason} -> {:error, :compliance_failed, reason}
    end
  end
end
```

---

## 10. Legal Opinion and Sign-off

### 10.1 Overall Assessment

The HAWKEYE probabilistic decision-maker inference system **CAN operate in compliance with GDPR**, subject to implementing the safeguards and recommendations in this assessment.

**Key Strengths**:
- Strong technical safeguards (epistemic framework)
- Clear B2B purpose limitation
- Transparent probabilistic approach
- Comprehensive rights implementation plan

**Key Requirements**:
- Maintain probabilistic framing at all times
- Implement all data subject rights
- Ensure transparency in all processing
- Regular compliance monitoring

### 10.2 Conditional Approval

This assessment provides **conditional approval** for HAWKEYE deployment, contingent upon:

1. ✅ Implementation of Priority 1 recommendations
2. ✅ Privacy policy updates before go-live
3. ✅ Rights management system operational
4. ✅ Staff training on probabilistic language
5. ✅ Quarterly compliance reviews

### 10.3 Review Schedule

- **Initial Review**: Before production deployment
- **First Audit**: 90 days post-deployment
- **Regular Reviews**: Quarterly thereafter
- **Major Review**: Annual or upon significant changes

---

## Appendices

### A. Legitimate Interest Assessment Checklist

✅ Legitimate interest identified and documented
✅ Processing necessary for that interest
✅ Balancing test performed and documented
✅ Safeguards implemented
✅ Transparency measures in place
✅ Rights management operational
✅ Regular review scheduled

### B. Compliance Monitoring Metrics

Monitor monthly:
- Abstention rate (target: >20% for epistemic honesty)
- Rights request response time (target: <30 days)
- Inference accuracy (target: >70% when not abstaining)
- Suppression list effectiveness (target: 100%)
- Data deletion compliance (target: 100% at 90 days)

### C. Incident Response Plan

In case of compliance incident:
1. Immediate processing cessation
2. Impact assessment within 24 hours
3. DPO notification within 48 hours
4. Regulatory notification if required (72 hours)
5. Remediation plan within 7 days
6. Lessons learned documentation

### D. Training Materials Required

1. "Probabilistic vs Deterministic Language" guide
2. "GDPR Rights Handling" procedures
3. "Epistemic Honesty in Practice" training
4. "B2B vs B2C Boundaries" policy
5. "Inference Transparency" customer communication guide

---

**Document Control**

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2024-12-17 | HAWKEYE Legal Team | Initial assessment |

**Review and Approval**

- Legal Review: [Pending]
- DPO Review: [Pending]
- Technical Review: [Pending]
- Business Approval: [Pending]

---

*This assessment is based on GDPR requirements as of December 2024 and should be reviewed regularly for regulatory updates.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
