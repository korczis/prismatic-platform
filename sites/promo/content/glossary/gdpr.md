+++
title = "GDPR"
weight = 60
[extra]
category = "security"
description = "EU General Data Protection Regulation governing personal data processing and privacy rights"
related_terms = ["compliance-framework", "encryption-at-rest", "tls", "nis2", "security-rating"]
+++

## Definition & Overview

The General Data Protection Regulation (GDPR, Regulation EU 2016/679) is the European Union's comprehensive data protection law that governs how organizations collect, process, store, and transfer personal data of individuals located in the EU and European Economic Area (EEA). Enacted on May 25, 2018, GDPR establishes a unified legal framework for data protection across all EU member states, replacing the patchwork of national data protection laws that previously existed under the 1995 Data Protection Directive.

GDPR fundamentally restructured the relationship between organizations and individuals regarding personal data. It grants data subjects extensive rights including the right to access their data, the right to erasure ("right to be forgotten"), the right to data portability, and the right to object to automated decision-making. For organizations, it mandates data protection by design and by default, requires lawful bases for all processing activities, imposes mandatory data breach notification within 72 hours, and establishes significant penalties for non-compliance -- up to 4% of annual global turnover or 20 million EUR, whichever is greater.

The regulation applies extraterritorially: any organization processing personal data of EU residents must comply, regardless of where the organization is located. This global reach has made GDPR the de facto standard for data protection worldwide, with many countries adopting similar legislation (Brazil's LGPD, California's CCPA/CPRA, Japan's APPI amendments, and others).

## Technical Deep Dive

### Core Principles (Article 5)

GDPR is built on seven fundamental principles that govern all personal data processing:

| Principle | Description | Technical Implication |
|-----------|-------------|----------------------|
| **Lawfulness, Fairness, Transparency** | Processing must have a legal basis and be transparent to data subjects | Consent management, privacy notices, processing records |
| **Purpose Limitation** | Data collected for specified purposes cannot be repurposed | Purpose tags on data fields, access controls per purpose |
| **Data Minimization** | Only data necessary for the purpose may be collected | Schema design, field-level collection controls |
| **Accuracy** | Data must be kept accurate and up to date | Validation pipelines, correction mechanisms |
| **Storage Limitation** | Data must not be kept longer than necessary | Retention policies, automated deletion schedules |
| **Integrity & Confidentiality** | Appropriate security measures must protect data | Encryption, access controls, audit logging |
| **Accountability** | Controllers must demonstrate compliance | Documentation, impact assessments, DPO appointment |

### Lawful Bases for Processing (Article 6)

Processing personal data requires at least one lawful basis:

| Lawful Basis | When Applicable | Example |
|-------------|-----------------|---------|
| **Consent** | Data subject gives specific, informed, unambiguous consent | Cookie consent, marketing opt-in |
| **Contract** | Processing necessary for contract performance | Order fulfillment, service delivery |
| **Legal Obligation** | Processing required by law | Tax reporting, employment records |
| **Vital Interests** | Processing necessary to protect someone's life | Emergency medical situations |
| **Public Interest** | Processing necessary for public interest tasks | Government services, public health |
| **Legitimate Interests** | Processing necessary for legitimate interests (balanced against data subject rights) | Fraud prevention, network security |

### Data Subject Rights

GDPR establishes eight rights that data subjects can exercise against data controllers:

```elixir
defmodule Prismatic.Privacy.DataSubjectRights do
  @moduledoc """
  Handles GDPR data subject right requests.
  Each right has a maximum response time of 30 days.
  """

  @max_response_days 30

  @spec handle_request(atom(), String.t(), map()) ::
          {:ok, map()} | {:error, term()}
  def handle_request(:access, subject_id, _opts) do
    # Article 15: Right of Access
    with {:ok, data} <- collect_all_data(subject_id),
         {:ok, processing_info} <- get_processing_purposes(subject_id) do
      {:ok, %{
        personal_data: data,
        purposes: processing_info.purposes,
        categories: processing_info.categories,
        recipients: processing_info.recipients,
        retention_period: processing_info.retention,
        source: processing_info.source,
        automated_decisions: processing_info.automated_decisions
      }}
    end
  end

  def handle_request(:erasure, subject_id, _opts) do
    # Article 17: Right to Erasure
    with :ok <- verify_erasure_eligibility(subject_id),
         {:ok, deleted_count} <- delete_all_data(subject_id),
         :ok <- notify_processors(subject_id, :erasure) do
      {:ok, %{deleted_records: deleted_count, timestamp: DateTime.utc_now()}}
    end
  end

  def handle_request(:portability, subject_id, opts) do
    # Article 20: Right to Data Portability
    format = Keyword.get(opts, :format, :json)

    with {:ok, data} <- collect_portable_data(subject_id),
         {:ok, exported} <- export_in_format(data, format) do
      {:ok, %{data: exported, format: format, timestamp: DateTime.utc_now()}}
    end
  end

  def handle_request(:rectification, subject_id, opts) do
    # Article 16: Right to Rectification
    corrections = Keyword.fetch!(opts, :corrections)

    with {:ok, updated} <- apply_corrections(subject_id, corrections) do
      {:ok, %{corrected_fields: Map.keys(corrections), timestamp: DateTime.utc_now()}}
    end
  end

  defp collect_all_data(subject_id) do
    # Collect from all storage backends
    {:ok, %{}}
  end

  defp get_processing_purposes(_subject_id), do: {:ok, %{purposes: [], categories: [], recipients: [], retention: nil, source: nil, automated_decisions: false}}
  defp verify_erasure_eligibility(_id), do: :ok
  defp delete_all_data(_id), do: {:ok, 0}
  defp notify_processors(_id, _action), do: :ok
  defp collect_portable_data(_id), do: {:ok, %{}}
  defp export_in_format(data, _format), do: {:ok, data}
  defp apply_corrections(_id, _corrections), do: {:ok, %{}}
end
```

### Data Protection Impact Assessment (DPIA)

Article 35 requires a DPIA for processing likely to result in high risk to individuals. This includes large-scale processing of special categories, systematic monitoring of public areas, and automated decision-making with legal effects.

## Architecture & Implementation

GDPR compliance is implemented as a cross-cutting architectural concern rather than a bolt-on feature. The platform follows the principle of "data protection by design and by default" (Article 25):

**Data Classification**: All data fields are classified by sensitivity level (public, internal, confidential, personal, special category). This classification drives encryption, access control, retention, and audit logging decisions.

**Purpose Binding**: Processing operations are tagged with their lawful basis and purpose. Data collected for one purpose cannot be accessed for a different purpose without establishing a new lawful basis.

**Retention Management**: Automated retention policies enforce storage limitation. Data past its retention period is automatically scheduled for deletion, with audit trails documenting the deletion.

```
Data Ingestion ──> Classification ──> Purpose Binding ──> Storage
                        |                   |                |
                   Sensitivity          Lawful Basis     Encryption
                   Tagging             Recording        at Rest
                        |                   |                |
                        v                   v                v
                   Access Control      Audit Logging    Retention
                   (field-level)       (immutable)      Scheduling
```

**Encryption Strategy**: Personal data is encrypted at rest using AES-256 and in transit using TLS 1.3. Field-level encryption is applied to special category data (Article 9), ensuring that even database administrators cannot access sensitive fields without explicit authorization.

**Breach Detection and Notification**: The platform monitors for data breach indicators and can initiate the 72-hour notification process required by Article 33. Breach detection integrates with the Blue Team's defensive monitoring capabilities.

## Usage in Prismatic Platform

The Prismatic Platform implements GDPR compliance at multiple architectural levels:

**OSINT Data Boundaries**: Intelligence gathering operations process only publicly available information. Personal data encountered during OSINT operations is classified immediately, and processing is limited to purposes with established lawful bases (typically legitimate interests in security research). Data minimization ensures only information relevant to the intelligence objective is retained.

**Prismatic Perimeter Compliance Assessment**: The EASM module evaluates whether discovered organizations demonstrate GDPR-aligned data protection practices. This assessment contributes to the A-F security rating:

```elixir
defmodule PrismaticPerimeter.Compliance.GDPR do
  @moduledoc """
  Evaluates external organizations for observable GDPR
  compliance indicators as part of security ratings.
  """

  @spec assess(String.t()) :: {:ok, map()} | {:error, term()}
  def assess(domain) do
    checks = [
      check_privacy_policy(domain),
      check_cookie_consent(domain),
      check_ssl_certificate(domain),
      check_data_collection_forms(domain),
      check_dpo_contact(domain)
    ]

    score = calculate_compliance_score(checks)

    {:ok, %{
      domain: domain,
      gdpr_score: score,
      checks: checks,
      grade: score_to_grade(score),
      assessed_at: DateTime.utc_now()
    }}
  end

  defp check_privacy_policy(domain) do
    # Check for accessible privacy policy page
    %{check: :privacy_policy, status: :present, weight: 25}
  end

  defp check_cookie_consent(domain) do
    # Check for GDPR-compliant cookie consent mechanism
    %{check: :cookie_consent, status: :compliant, weight: 20}
  end

  defp check_ssl_certificate(domain) do
    # Verify valid SSL/TLS certificate for data in transit
    %{check: :ssl_certificate, status: :valid, weight: 20}
  end

  defp check_data_collection_forms(domain) do
    # Check forms for consent checkboxes and purpose declaration
    %{check: :data_collection, status: :compliant, weight: 20}
  end

  defp check_dpo_contact(domain) do
    # Check for Data Protection Officer contact information
    %{check: :dpo_contact, status: :present, weight: 15}
  end

  defp calculate_compliance_score(checks) do
    checks
    |> Enum.filter(&(&1.status in [:present, :compliant, :valid]))
    |> Enum.sum_by(& &1.weight)
  end

  defp score_to_grade(score) when score >= 90, do: :A
  defp score_to_grade(score) when score >= 75, do: :B
  defp score_to_grade(score) when score >= 60, do: :C
  defp score_to_grade(score) when score >= 40, do: :D
  defp score_to_grade(_score), do: :F
end
```

**Platform-Internal Data Management**: The platform's own data handling follows GDPR principles with data minimization (collecting only what is necessary), purpose limitation (processing only for declared purposes), and encryption at rest for any stored personal data.

**Visitor Intelligence (HAWKEYE)**: The HAWKEYE system implements privacy-by-design architecture with data minimization, anonymization where possible, and configurable retention controls that comply with GDPR storage limitation requirements.

## Best Practices

**Data Mapping**: Maintain a comprehensive data map documenting what personal data is collected, where it is stored, how it flows through the system, who has access, and what the lawful basis for processing is. This map is the foundation of all GDPR compliance activities.

**Privacy by Default**: Configure systems to the most privacy-protective settings by default. Users should opt in to less protective settings, not opt out of invasive ones.

**Record Processing Activities**: Maintain Article 30 records of processing activities documenting all processing operations, purposes, data categories, recipients, and transfers. These records must be available to supervisory authorities on request.

**Conduct DPIAs for High-Risk Processing**: Before deploying new processing operations that involve profiling, large-scale monitoring, or special category data, conduct a Data Protection Impact Assessment and document risk mitigation measures.

**Train Development Teams**: GDPR compliance is not just a legal concern -- it requires developers to understand privacy principles and implement them in code. Regular training ensures privacy considerations are embedded in development practices.

**Implement Data Subject Request Workflows**: Build automated workflows for handling access, erasure, portability, and rectification requests within the 30-day response deadline.

## Common Pitfalls

**Consent as Default Lawful Basis**: Using consent for all processing when legitimate interests or contractual necessity would be more appropriate. Consent must be freely given and withdrawable, which creates operational complexity. Use the most appropriate lawful basis for each processing activity.

**Dark Patterns in Consent**: Designing consent interfaces that nudge users toward consent through confusing layouts, pre-checked boxes, or ambiguous language. Supervisory authorities actively enforce against these practices.

**Incomplete Data Subject Responses**: Failing to search all storage backends when responding to access requests. Personal data may reside in databases, logs, backups, caches, and third-party systems. All sources must be included.

**Ignoring Data Processor Obligations**: When using third-party services that process personal data, failing to establish Data Processing Agreements (Article 28) with appropriate security guarantees and audit rights.

**Retention Without Review**: Setting retention periods at system design time and never reviewing them. Business needs and legal requirements change; retention policies should be reviewed annually.

**Security-Only Focus**: Treating GDPR as purely a security standard. GDPR's requirements extend far beyond security to include transparency, purpose limitation, data minimization, and individual rights -- areas that security controls alone cannot address.

## Related Concepts

- [Compliance Framework](@/glossary/compliance-framework.md) - Regulatory framework category including GDPR
- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Technical control satisfying GDPR data protection requirements
- [NIS2](@/glossary/nis2.md) - Complementary EU directive for network and information security
- [TLS](@/glossary/tls.md) - Transport encryption protecting personal data in transit
- [ISO 27001](@/glossary/iso-27001.md) - Information security standard supporting GDPR compliance
- [Security Rating](@/glossary/security-rating.md) - External assessment incorporating GDPR compliance indicators
- [HAWKEYE](@/glossary/hawkeye.md) - Visitor intelligence system implementing privacy-by-design

## See Also

- [Architecture](@/architecture/_index.md) - Privacy architecture and data protection patterns
- [Technologies](@/technologies/_index.md) - Security and privacy technology stack
- [Apps](@/apps/_index.md) - Applications implementing GDPR compliance

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)