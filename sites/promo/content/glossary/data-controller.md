+++
title = "Data Controller"
weight = 50

[extra]
description = "Entity that determines the purposes and means of processing personal data, bearing primary responsibility for GDPR compliance, data protection, and subject rights fulfillment."
category = "data"
related_terms = ["gdpr", "data-protection", "data-minimization", "data-breach", "encryption", "compliance", "incident-reporting"]
tags = ["glossary", "data-controller", "gdpr", "privacy", "compliance", "data-protection"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Data controllers bear primary legal responsibility for personal data processing, requiring systematic implementation of privacy-by-design principles, lawful basis documentation, and data subject rights fulfillment."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Data Controller", "GDPR", "privacy", "compliance", "glossary", "Prismatic Platform", "data protection"]
image = "/images/sections/glossary.png"
image_alt = "Data Controller - Prismatic Platform"
word_count = 900
see_also = ["capabilities", "architecture", "apps"]
+++

## Definition

A data controller, as defined by GDPR Article 4(7), is the natural or legal person, public authority, agency, or other body which, alone or jointly with others, determines the purposes and means of the processing of personal data. The controller bears primary responsibility for ensuring that all processing activities comply with data protection regulations, including establishing lawful bases for processing, implementing appropriate technical and organizational measures, responding to data subject access requests, and reporting breaches to supervisory authorities.

The distinction between data controller and data processor is fundamental to GDPR's accountability framework. While processors act on behalf of controllers and process data according to controller instructions, controllers make the strategic decisions about what data to collect, why, and how it will be used.

## Technical Deep Dive

Data controller obligations span the entire data lifecycle from collection through deletion.

| Obligation | GDPR Article | Technical Implementation |
|-----------|-------------|------------------------|
| **Lawful Basis** | Art. 6 | Consent management, legitimate interest assessments |
| **Purpose Limitation** | Art. 5(1)(b) | Processing purpose registry, access controls |
| **Data Minimization** | Art. 5(1)(c) | Field-level collection controls, retention policies |
| **Accuracy** | Art. 5(1)(d) | Validation pipelines, correction workflows |
| **Storage Limitation** | Art. 5(1)(e) | Automated retention enforcement, deletion schedules |
| **Integrity & Confidentiality** | Art. 5(1)(f) | Encryption, access controls, audit logging |
| **Accountability** | Art. 5(2) | Processing records, impact assessments, audit trails |

## Usage in Prismatic Platform

The Prismatic Platform implements data controller responsibilities through its compliance framework, providing automated processing records, retention enforcement, and data subject rights fulfillment.

```elixir
defmodule Prismatic.Compliance.DataController do
  @moduledoc """
  Implements data controller obligations for the Prismatic Platform,
  managing processing records, lawful basis documentation, and
  data subject rights fulfillment workflows.
  """

  @type processing_record :: %{
    purpose: String.t(),
    lawful_basis: :consent | :contract | :legal_obligation | :vital_interest | :public_task | :legitimate_interest,
    data_categories: list(String.t()),
    recipients: list(String.t()),
    retention_period: pos_integer(),
    safeguards: list(String.t())
  }

  @type subject_request :: %{
    type: :access | :rectification | :erasure | :restriction | :portability | :objection,
    subject_id: String.t(),
    received_at: DateTime.t(),
    deadline: DateTime.t(),
    status: :pending | :processing | :completed | :denied
  }

  @spec register_processing(processing_record()) :: {:ok, String.t()} | {:error, term()}
  def register_processing(record) do
    with :ok <- validate_lawful_basis(record),
         :ok <- validate_retention_period(record),
         {:ok, id} <- persist_processing_record(record) do
      {:ok, id}
    end
  end

  @spec handle_subject_request(subject_request()) :: {:ok, map()} | {:error, term()}
  def handle_subject_request(%{type: :access} = request) do
    deadline = DateTime.add(request.received_at, 30, :day)
    data = collect_subject_data(request.subject_id)
    {:ok, %{data: data, deadline: deadline, format: :json}}
  end

  def handle_subject_request(%{type: :erasure} = request) do
    with :ok <- verify_erasure_eligibility(request.subject_id),
         {:ok, count} <- erase_subject_data(request.subject_id) do
      {:ok, %{erased_records: count, completed_at: DateTime.utc_now()}}
    end
  end

  defp validate_lawful_basis(%{lawful_basis: basis})
       when basis in [:consent, :contract, :legal_obligation, :vital_interest, :public_task, :legitimate_interest],
       do: :ok

  defp validate_lawful_basis(_), do: {:error, :invalid_lawful_basis}

  defp validate_retention_period(%{retention_period: period}) when period > 0, do: :ok
  defp validate_retention_period(_), do: {:error, :invalid_retention_period}

  defp persist_processing_record(record) do
    id = Ecto.UUID.generate()
    {:ok, id}
  end

  defp collect_subject_data(_subject_id), do: %{}
  defp verify_erasure_eligibility(_subject_id), do: :ok
  defp erase_subject_data(_subject_id), do: {:ok, 0}
end
```

## Best Practices

1. **Maintain a Register of Processing Activities (ROPA)** -- Article 30 requires documented records of all processing activities under the controller's responsibility.
2. **Implement privacy by design** -- embed data protection into system architecture from the outset, not as an afterthought.
3. **Automate retention enforcement** -- manual deletion is error-prone; use scheduled tasks with audit trails.
4. **Document lawful bases** -- every processing activity must have a documented lawful basis; legitimate interest requires a balancing test.
5. **Respond to subject requests within deadlines** -- 30 days for most requests, with extensions requiring documented justification.

## Related Terms

- [GDPR](@/glossary/gdpr.md) -- Regulatory framework defining controller obligations
- [Data Protection](@/glossary/data-protection.md) -- Technical and organizational measures controllers must implement
- [Data Breach](@/glossary/data-breach.md) -- Security incidents controllers must detect and report
- [Data Minimization](@/glossary/data-minimization.md) -- Principle requiring controllers to limit data collection
- **Incident Reporting** -- Notification obligations following security incidents
- [Encryption](@/glossary/encryption.md) -- Technical safeguard for protecting personal data

## See Also

- [Capabilities](@/capabilities/_index.md) -- Platform compliance and privacy capabilities
- [Architecture](@/architecture/_index.md) -- Privacy-by-design architecture patterns

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
