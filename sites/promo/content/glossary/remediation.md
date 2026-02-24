+++
title = "Remediation"
weight = 50

[extra]
description = "The process of addressing and resolving identified security vulnerabilities, compliance gaps, or quality deficiencies through corrective actions and verified fixes."
category = "security"
related_terms = ["risk-management", "triage", "vulnerability", "security-rating", "compliance"]
tags = ["remediation", "security", "vulnerability", "compliance", "risk", "fix", "patching"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Remediation in Prismatic Platform follows a structured pipeline: triage, prioritization, fix implementation, verification, and regression test creation -- with NO MERCY enforcement on completeness."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Remediation", "security", "vulnerability", "fix", "compliance", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Remediation - Prismatic Platform"
word_count = 880
see_also = ["capabilities", "architecture"]
+++

## Definition

**Remediation** is the systematic process of correcting identified issues -- whether security vulnerabilities, compliance violations, quality defects, or operational failures. Unlike simple patching (which addresses symptoms), remediation encompasses root cause analysis, corrective action implementation, verification that the fix works, and prevention of recurrence through regression tests and updated policies.

In the Prismatic Platform, remediation is governed by the NO MERCY doctrine: every identified issue must be fully resolved, verified with tests, and documented. There are no deferred fixes, no "will address later" entries, and no partial remediation. The mandatory regression test protocol requires every bug fix to include tests that would have caught the original issue.

## Technical Deep Dive

Effective remediation follows a structured lifecycle. **Discovery** identifies the issue through scanning, monitoring, testing, or incident reports. **Triage** assesses severity and assigns priority (P0-P4). **Analysis** determines root cause -- not just what broke, but why the defenses failed to prevent it. **Implementation** applies the corrective fix. **Verification** confirms the fix resolves the issue without introducing new problems. **Prevention** adds regression tests, updates policies, and strengthens the defense layer that should have caught the issue.

For security vulnerabilities, remediation timelines are strictly defined by severity: critical (P0) within 24 hours, high (P1) within 72 hours, medium (P2) within 7 days, low (P3) within 30 days. The Perimeter EASM system tracks remediation timelines for discovered vulnerabilities and factors completion rates into the organization's security rating.

Compliance remediation (NIS2, ZKB) requires documented evidence of corrective actions, including before/after states, test results, and policy updates. This evidence chain is maintained in the platform's audit trail.

## Usage in Prismatic Platform

The Quality Floor Guardian triggers automatic remediation when quality metrics drop. If compilation warnings appear, the autoheal system identifies and resolves them. If Credo violations are introduced, the pre-commit hook blocks the commit and provides specific remediation guidance.

The Perimeter system generates remediation playbooks for discovered vulnerabilities -- specific, actionable steps to resolve each finding. These playbooks are prioritized by risk score and compliance impact, enabling organizations to focus remediation effort where it has the greatest security improvement.

## Code Examples

```elixir
defmodule PrismaticPerimeter.Remediation do
  @moduledoc """
  Manages vulnerability remediation lifecycle.
  Tracks discovery, triage, fix, and verification states.
  """

  @type status :: :discovered | :triaged | :in_progress | :fixed | :verified | :closed
  @type priority :: :p0_critical | :p1_high | :p2_medium | :p3_low

  @type remediation :: %{
    id: String.t(),
    vulnerability_id: String.t(),
    status: status(),
    priority: priority(),
    assigned_at: DateTime.t() | nil,
    due_at: DateTime.t(),
    fixed_at: DateTime.t() | nil,
    verified_at: DateTime.t() | nil,
    root_cause: String.t() | nil,
    fix_description: String.t() | nil,
    regression_test: String.t() | nil
  }

  @sla_hours %{p0_critical: 24, p1_high: 72, p2_medium: 168, p3_low: 720}

  @spec create(String.t(), priority()) :: {:ok, remediation()}
  def create(vulnerability_id, priority) do
    now = DateTime.utc_now()
    hours = Map.fetch!(@sla_hours, priority)
    due = DateTime.add(now, hours * 3600, :second)

    remediation = %{
      id: Ecto.UUID.generate(),
      vulnerability_id: vulnerability_id,
      status: :discovered,
      priority: priority,
      assigned_at: nil,
      due_at: due,
      fixed_at: nil,
      verified_at: nil,
      root_cause: nil,
      fix_description: nil,
      regression_test: nil
    }

    {:ok, remediation}
  end

  @spec verify(remediation()) :: {:ok, remediation()} | {:error, :missing_regression_test}
  def verify(%{regression_test: nil}), do: {:error, :missing_regression_test}
  def verify(%{status: :fixed} = r) do
    {:ok, %{r | status: :verified, verified_at: DateTime.utc_now()}}
  end
end
```

## Best Practices

1. **Always include regression tests** -- the mandatory regression test protocol exists because fixes without tests are incomplete.
2. **Fix the root cause, not the symptom** -- patching the visible error without understanding why it occurred guarantees recurrence.
3. **Track SLA compliance** -- measure time from discovery to remediation and compare against severity-based SLA targets.
4. **Verify in a production-like environment** -- fixes that work in development but fail in production are not remediation.
5. **Update defensive layers** -- if a vulnerability was missed by existing checks, add detection rules to prevent similar issues.

## Related Terms

- [Risk Management](@/glossary/risk-management.md) -- the broader framework that prioritizes remediation effort
- **Triage** -- the severity assessment that drives remediation priority
- [Vulnerability](@/glossary/vulnerability.md) -- the finding that triggers remediation
- [Regression Testing](@/glossary/regression-testing.md) -- mandatory verification after remediation

## See Also

- [Perimeter EASM](/capabilities/) -- vulnerability discovery and remediation tracking
- [Quality Gates](/architecture/) -- automated remediation enforcement

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
