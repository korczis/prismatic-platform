# Data Processing Agreement (DPA)
## HAWKEYE Visitor Intelligence Service

**Agreement Version**: 1.0
**Template Date**: December 17, 2024
**Service**: HAWKEYE Probabilistic Decision-Maker Inference

---

## PARTIES

This Data Processing Agreement ("**DPA**") forms part of the Service Agreement ("**Principal Agreement**") between:

**Data Controller**: [Customer Legal Name] ("**Customer**" or "**Controller**")
**Data Processor**: [Provider Legal Name] ("**Provider**" or "**Processor**")

(each a "**Party**", collectively the "**Parties**")

---

## 1. DEFINITIONS

**1.1** Terms defined in the GDPR have the same meaning in this DPA.

**1.2** "**Probabilistic Inference**" means statistical assessment of likelihood rather than definitive determination, expressed as confidence percentages.

**1.3** "**Epistemic Abstention**" means the system's refusal to make inferences when confidence falls below the 70% threshold.

**1.4** "**B2B Context**" means processing limited to business-to-business purposes, excluding consumer profiling.

---

## 2. PROCESSING DETAILS

### 2.1 Subject Matter
Processor provides probabilistic inference services to identify likely B2B decision-makers visiting Controller's digital properties using the HAWKEYE system.

### 2.2 Duration
Processing shall continue for the term of the Principal Agreement and cease upon termination, subject to legal retention requirements.

### 2.3 Nature and Purpose

**Nature of Processing**:
- Collection of behavioral signals from website visitors
- Enrichment with public B2B data sources
- Statistical inference of professional roles and identities
- Confidence scoring with epistemic abstention
- Delivery of probabilistic assessments to Controller

**Purpose**:
- B2B lead identification and qualification
- Sales prospecting and prioritization
- Business intelligence and analytics
- Marketing optimization for B2B contexts

### 2.4 Type of Personal Data

**Behavioral Data**:
- Page views and navigation patterns
- Time spent and engagement metrics
- Content interactions and downloads
- Form submissions (if any)

**Technical Data**:
- IP addresses
- Device and browser information
- Session identifiers
- Timestamps

**Inferred Data** (probabilistic):
- Likely company affiliation
- Probable professional role
- Potential decision-making authority
- Estimated business intent

**Enriched Data** (from public sources):
- Business contact information
- Professional profiles
- Company information

### 2.5 Categories of Data Subjects
- Business professionals visiting Controller's website
- B2B decision-makers and influencers
- Potential customers in professional capacity
- Employees of companies in Controller's target market

### 2.6 Special Categories
**NO** special categories of data (Article 9 GDPR) shall be processed.

---

## 3. PROCESSOR OBLIGATIONS

### 3.1 General Obligations

The Processor shall:
- Process Personal Data only on documented instructions from Controller
- Ensure persons authorized to process have committed to confidentiality
- Implement appropriate technical and organizational measures
- Respect conditions for engaging sub-processors
- Assist Controller with data subject requests
- Assist Controller with compliance obligations
- Delete or return Personal Data at termination
- Provide information necessary to demonstrate compliance
- Allow and contribute to audits

### 3.2 HAWKEYE-Specific Obligations

The Processor specifically commits to:

**a) Probabilistic Integrity**
- Maintain probabilistic framing in all outputs
- Never claim definitive identification
- Include confidence scores with all inferences
- Clearly mark inferences as statistical assessments

**b) Epistemic Standards**
- Abstain from inferences below 70% confidence
- Maintain minimum 20% abstention rate
- Document abstention reasons
- Provide abstention metrics to Controller

**c) Purpose Limitation**
- Process exclusively for B2B purposes
- Prevent consumer profiling
- Block special category inference
- Enforce professional context boundaries

**d) Transparency**
- Provide clear methodology documentation
- Explain inference factors upon request
- Maintain audit logs of all inferences
- Enable Controller's transparency obligations

### 3.3 Security Measures

Processor shall implement and maintain:

**Technical Measures**:
- Encryption at rest (AES-256)
- Encryption in transit (TLS 1.3+)
- Access controls (RBAC, MFA)
- Network segmentation
- Intrusion detection systems
- Regular security patches

**Organizational Measures**:
- Security awareness training
- Incident response procedures
- Business continuity planning
- Regular security audits
- Vendor risk management
- Data classification policies

---

## 4. CONTROLLER OBLIGATIONS

Controller warrants and undertakes that:

### 4.1 Lawful Instructions
- All instructions comply with applicable law
- Processing is necessary for legitimate purposes
- Appropriate legal basis exists (Legitimate Interest)

### 4.2 Transparency
- Privacy notices disclose inference processing
- Data subjects are informed per Articles 13/14
- Methodology summary is publicly available

### 4.3 Rights Management
- Controller handles data subject requests
- Processor assistance is requested promptly
- Suppression lists are communicated

### 4.4 Use Restrictions
Controller shall NOT:
- Use inferences for consumer marketing
- Make automated decisions with legal effects
- Attempt to infer special category data
- Claim definitive identification

---

## 5. SUB-PROCESSORS

### 5.1 Authorized Sub-processors

Controller consents to the following sub-processors:

| Sub-processor | Purpose | Location | Safeguards |
|---------------|---------|----------|------------|
| Hunter.io | Email finding | France (EU) | SCCs, DPA |
| People Data Labs | Data enrichment | USA | SCCs, SOC 2 |
| Lusha | Backup enrichment | Israel | SCCs, DPA |
| Amazon Web Services | Infrastructure | EU-WEST-1 | Adequacy, DPA |
| Fly.io | Deployment platform | EU/US | SCCs, DPA |

### 5.2 New Sub-processors

Processor shall:
- Notify Controller 30 days before engaging new sub-processors
- Provide assessment of sub-processor security
- Flow down obligations via written agreement
- Remain liable for sub-processor compliance

### 5.3 Objection Rights

Controller may object to new sub-processors within 14 days by:
- Providing written objection with reasons
- Requesting alternative sub-processor
- If no resolution, terminating affected services

---

## 6. DATA SUBJECT RIGHTS

### 6.1 Processor Assistance

Processor shall assist Controller with:

**Access Requests** (Article 15):
- Provide inference data within 7 days
- Include confidence scores and factors
- Export in portable format

**Rectification** (Article 16):
- Update inferences within 48 hours
- Propagate corrections to all systems
- Maintain correction audit trail

**Erasure** (Article 17):
- Delete within 72 hours of instruction
- Confirm deletion completion
- Maintain suppression records

**Objection** (Article 21):
- Cease processing immediately
- Add to permanent suppression list
- Confirm cessation to Controller

**Explanation** (Article 22):
- Provide inference methodology
- Explain specific inference factors
- Clarify abstention decisions

### 6.2 Response Timelines

- Initial acknowledgment: 24 hours
- Information provision: 7 days
- Complex requests: 14 days with notice

---

## 7. COMPLIANCE ASSISTANCE

### 7.1 Impact Assessments

Processor shall assist with DPIAs by providing:
- Technical documentation
- Security measures description
- Risk assessment inputs
- Mitigation recommendations

### 7.2 Regulatory Inquiries

Processor shall:
- Notify Controller within 24 hours
- Coordinate response with Controller
- Provide requested information
- Not respond directly without consent

### 7.3 Audits

**Controller Audits**:
- Maximum once per year
- 30 days advance notice
- Business hours only
- Subject to confidentiality

**Certifications Provided**:
- SOC 2 Type II (annual)
- ISO 27001 (if obtained)
- Penetration test summaries

---

## 8. BREACH NOTIFICATION

### 8.1 Processor Breach Obligations

Upon becoming aware of a Personal Data Breach, Processor shall:
- Notify Controller within 24 hours
- Provide initial assessment within 48 hours
- Deliver full report within 72 hours

### 8.2 Breach Report Contents

- Nature of breach and data affected
- Categories and number of data subjects
- Likely consequences
- Measures taken or proposed
- Contact point for information

### 8.3 Breach Mitigation

Processor shall:
- Take immediate containment action
- Preserve forensic evidence
- Assist with regulatory notifications
- Implement lessons learned

---

## 9. INTERNATIONAL TRANSFERS

### 9.1 Transfer Mechanisms

For transfers outside EEA:
- Standard Contractual Clauses (2021/914/EU)
- Adequacy decisions where applicable
- Supplementary measures as required

### 9.2 Transfer Assessment

Processor maintains:
- Transfer Impact Assessments
- Supplementary measures documentation
- Government access risk evaluation

---

## 10. DATA RETENTION AND DELETION

### 10.1 Retention Periods

- **Active Inference Data**: 90 days from creation
- **Audit Logs**: 12 months
- **Suppression Records**: Indefinite
- **Backup Data**: 30 days post-deletion

### 10.2 Deletion Procedures

Upon termination or instruction:
- Production data deleted within 7 days
- Backups purged within 30 days
- Deletion certificate provided
- Controller data returned if requested

---

## 11. LIABILITY AND INDEMNIFICATION

### 11.1 Liability Allocation

- Processor liable for its processing violations
- Controller liable for unlawful instructions
- Each party liable for its negligence

### 11.2 Liability Caps

Total liability limited to:
- Greater of 12 months' fees or €1,000,000
- Excludes willful misconduct or gross negligence

### 11.3 Indemnification

Each party indemnifies the other for:
- Third-party claims from its violations
- Regulatory fines from its non-compliance
- Costs from its breach of DPA

---

## 12. TERM AND TERMINATION

### 12.1 Term
Coterminous with Principal Agreement

### 12.2 Survival
Sections on confidentiality, deletion, and liability survive termination

### 12.3 Termination Assistance
Processor provides transition assistance for up to 90 days (fees apply)

---

## 13. GOVERNANCE

### 13.1 Data Protection Contacts

**Controller DPO**:
Name: [___________]
Email: [___________]

**Processor DPO**:
Name: [___________]
Email: dpo@processor.com

### 13.2 Amendments
Only in writing signed by both parties

### 13.3 Governing Law
[Same as Principal Agreement]

### 13.4 Order of Precedence
1. This DPA
2. Standard Contractual Clauses (if applicable)
3. Principal Agreement

---

## APPENDIX 1: STANDARD CONTRACTUAL CLAUSES

[Incorporate EU SCCs 2021/914/EU by reference or attachment]

**Module Selection**: Module 2 (Controller to Processor)

**Clause 7 Docking**: Not applicable

**Clause 9 Options**:
- Option 2: General written authorization

**Clause 11 Options**:
- Option 1: Independent redress provided

---

## APPENDIX 2: TECHNICAL AND ORGANIZATIONAL MEASURES

### A. Technical Measures

**1. Access Control**
- Multi-factor authentication (MFA)
- Role-based access control (RBAC)
- Principle of least privilege
- Regular access reviews

**2. Data Protection**
- AES-256 encryption at rest
- TLS 1.3 encryption in transit
- Key management system
- Secure backup procedures

**3. System Security**
- Firewalls and IDS/IPS
- Anti-malware protection
- Vulnerability scanning
- Patch management

**4. Application Security**
- Secure development lifecycle
- Code reviews and testing
- OWASP compliance
- Dependency scanning

### B. Organizational Measures

**1. Personnel**
- Background checks
- Confidentiality agreements
- Security training
- Termination procedures

**2. Incident Management**
- Response team designation
- Escalation procedures
- Communication protocols
- Post-incident reviews

**3. Business Continuity**
- Disaster recovery plan
- Regular testing
- RPO: 24 hours
- RTO: 4 hours

**4. Compliance**
- Privacy by design
- Regular audits
- Policy maintenance
- Training programs

---

## APPENDIX 3: EPISTEMIC FRAMEWORK SPECIFICATIONS

### Confidence Thresholds

| Confidence Level | Action | Description |
|------------------|--------|-------------|
| < 70% | Abstain | No inference made |
| 70-79% | Low Confidence | Inference with warnings |
| 80-89% | Medium Confidence | Standard inference |
| 90-100% | High Confidence | Strong inference |

### Abstention Metrics

**Minimum Requirements**:
- Overall abstention rate: ≥20%
- New visitor abstention: ≥40%
- Special monitoring for drops below threshold

### Transparency Standards

Every inference includes:
1. Confidence percentage
2. Primary factors considered
3. Abstention availability
4. Correction mechanism
5. Timestamp

---

## EXECUTION

**DATA CONTROLLER**

Signature: _________________________

Name: [___________]

Title: [___________]

Date: [___________]

**DATA PROCESSOR**

Signature: _________________________

Name: [___________]

Title: [___________]

Date: [___________]

---

**DPA Template Version**: 1.0
**Last Updated**: December 17, 2024
**Next Review**: March 17, 2025

*This template should be reviewed by legal counsel before execution and customized for specific jurisdictions and requirements.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
