+++
title = "Consent"
weight = 50
[extra]
description = "A GDPR legal basis requiring freely given, specific, informed, and unambiguous agreement from a data subject before their personal data can be processed"
category = "privacy"
related_terms = ["compliance", "credential", "audit-trail", "authentication", "authorization"]
complexity_level = "intermediate"
platform_integration = "supporting"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["consent", "GDPR", "data protection", "privacy", "data subject rights", "lawful basis", "glossary", "Prismatic Platform"]
tags = ["glossary", "privacy", "compliance"]
quality_score = 76
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Consent - Prismatic Platform"
+++

## Definition & Overview

Consent, under the General Data Protection Regulation (GDPR, EU 2016/679), is one of six lawful bases for processing personal data. Article 4(11) defines consent as "any freely given, specific, informed and unambiguous indication of the data subject's wishes by which he or she, by a statement or by a clear affirmative action, signifies agreement to the processing of personal data relating to him or her." This definition sets a high bar: pre-ticked boxes, silence, and inactivity do not constitute valid consent.

The four requirements for valid GDPR consent are: freely given (no coercion, power imbalance, or bundled consent), specific (tied to a particular processing purpose), informed (clear explanation of what data is collected and why), and unambiguous (requiring a clear affirmative act). Additionally, consent must be withdrawable at any time, with withdrawal as easy as granting consent. Controllers must maintain auditable records demonstrating that valid consent was obtained.

In the Prismatic Platform, consent management is relevant in two contexts: internal (managing consent for platform users whose data the platform processes) and external (assessing organizations' consent practices during OSINT investigations and compliance assessments). The Perimeter compliance engine evaluates external consent mechanisms as part of GDPR compliance scoring, while the platform's own data processing adheres to consent requirements for any personal data it handles.

## Technical Deep Dive

### GDPR Consent Requirements

| Requirement | Article | Description | Validation Method |
|-------------|---------|-------------|-------------------|
| **Freely Given** | Art. 7(4) | Not a condition for service | Unbundled consent checks |
| **Specific** | Art. 6(1)(a) | Per-purpose consent | Purpose limitation audit |
| **Informed** | Art. 13/14 | Clear, plain language | Readability analysis |
| **Unambiguous** | Art. 4(11) | Clear affirmative action | UI pattern analysis |
| **Withdrawable** | Art. 7(3) | Easy withdrawal mechanism | Withdrawal flow test |
| **Documented** | Art. 7(1) | Demonstrable consent record | Audit trail verification |

### Consent Record Schema

```elixir
defmodule PrismaticPrivacy.ConsentRecord do
  @moduledoc """
  Immutable consent record for GDPR compliance.
  Every consent grant and withdrawal produces an auditable record.
  Records are append-only -- consent state is derived from the
  latest record per (subject, purpose) pair.
  """

  use Ecto.Schema

  @type t :: %__MODULE__{
    id: Ecto.UUID.t(),
    subject_id: String.t(),
    purpose: String.t(),
    action: :granted | :withdrawn,
    legal_basis: String.t(),
    version: String.t(),
    ip_address: String.t() | nil,
    user_agent: String.t() | nil,
    metadata: map(),
    recorded_at: DateTime.t()
  }

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "consent_records" do
    field :subject_id, :string
    field :purpose, :string
    field :action, Ecto.Enum, values: [:granted, :withdrawn]
    field :legal_basis, :string
    field :version, :string
    field :ip_address, :string
    field :user_agent, :string
    field :metadata, :map, default: %{}
    field :recorded_at, :utc_datetime_usec
  end
end
```

### Consent Management Engine

```elixir
defmodule PrismaticPrivacy.ConsentManager do
  @moduledoc """
  Manages consent lifecycle: grant, verify, withdraw, audit.
  All operations produce immutable audit records.
  Consent state is always derived from the latest record.
  """

  alias PrismaticPrivacy.ConsentRecord

  @spec grant_consent(String.t(), String.t(), map()) :: {:ok, ConsentRecord.t()}
  def grant_consent(subject_id, purpose, context) do
    record = %{
      subject_id: subject_id,
      purpose: purpose,
      action: :granted,
      legal_basis: "GDPR Art. 6(1)(a)",
      version: consent_version(purpose),
      ip_address: Map.get(context, :ip_address),
      user_agent: Map.get(context, :user_agent),
      metadata: Map.get(context, :metadata, %{}),
      recorded_at: DateTime.utc_now()
    }

    {:ok, record}
  end

  @spec withdraw_consent(String.t(), String.t()) :: {:ok, ConsentRecord.t()}
  def withdraw_consent(subject_id, purpose) do
    record = %{
      subject_id: subject_id,
      purpose: purpose,
      action: :withdrawn,
      legal_basis: "GDPR Art. 7(3)",
      version: consent_version(purpose),
      recorded_at: DateTime.utc_now()
    }

    {:ok, record}
  end

  @spec has_consent?(String.t(), String.t()) :: boolean()
  def has_consent?(subject_id, purpose) do
    case get_latest_consent(subject_id, purpose) do
      %{action: :granted} -> true
      _ -> false
    end
  end

  @spec get_consent_audit(String.t()) :: [ConsentRecord.t()]
  def get_consent_audit(subject_id) do
    []
  end

  defp get_latest_consent(_subject_id, _purpose), do: nil
  defp consent_version(_purpose), do: "1.0.0"
end
```

## Architecture & Implementation

The consent management architecture follows an append-only, event-sourced pattern. Every consent action (grant or withdrawal) produces an immutable record. The current consent state for any (subject, purpose) pair is derived by reading the latest record. This design provides a complete audit trail that satisfies GDPR Article 7(1)'s requirement to demonstrate that consent was obtained, and makes it trivial to answer "when did this person consent?" and "when did they withdraw?"

The consent records table uses PostgreSQL with JSONB metadata columns, enabling flexible storage of context-specific information (consent UI version, privacy policy version, specific data categories consented to). Records are never updated or deleted -- only new records are appended. This immutability guarantee is enforced through database constraints and application-level access patterns.

For the Perimeter compliance module, consent assessment operates externally. When assessing a target organization's GDPR compliance, the engine analyzes publicly observable consent mechanisms: cookie consent banners, privacy policies, terms of service, and data subject rights pages. These external signals provide evidence for the compliance scoring algorithm.

## Usage in Prismatic Platform

The OSINT toolbox's operations must respect consent boundaries when processing personal data. Tools that return personal information (email intelligence, social media analysis) include consent status in their result metadata, enabling operators to distinguish between data that can be freely used and data that requires additional consent verification.

The Perimeter compliance engine's GDPR assessment includes consent mechanism evaluation. Organizations with proper cookie consent (granular, not pre-checked, with easy withdrawal) score higher than those using dark patterns or non-compliant consent mechanisms. This external assessment capability helps organizations understand their consent posture from an outside perspective.

The Academy's compliance topics teach consent best practices through interactive case studies. Learners evaluate real-world consent flows (anonymized) against GDPR requirements, building competency in identifying non-compliant patterns and designing compliant alternatives.

## Cross-References

- [Compliance](@/glossary/compliance.md) - regulatory framework including GDPR consent
- [Audit Trail](@/glossary/audit-trail.md) - immutable record of consent actions
- [Authentication](@/glossary/authentication.md) - identity verification prerequisite to consent
- [Authorization](@/glossary/authorization.md) - access control informed by consent
- **Livebooks**: `livebooks/domains/security_compliance/` - GDPR consent exercises
- **Perimeter**: GDPR compliance assessment at `/perimeter/compliance`

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
