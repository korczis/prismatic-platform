+++
title = "Disposable Email"
weight = 50

[extra]
description = "Temporary email addresses from services like Guerrilla Mail or Mailinator, used to bypass registration requirements and commonly flagged in OSINT investigations as indicators of suspicious activity."
category = "osint"
related_terms = ["dmarc", "osint", "email", "disposable-email", "threat-intelligence", "data-quality", "ioc"]
tags = ["glossary", "disposable-email", "osint", "email", "validation", "threat-intelligence"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Detecting disposable email addresses is essential for OSINT investigation quality, fraud prevention, and data integrity, using maintained domain lists and provider API detection patterns."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Disposable Email", "temporary email", "OSINT", "validation", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Disposable Email - Prismatic Platform"
word_count = 830
see_also = ["osint", "capabilities", "architecture"]
+++

## Definition

Disposable email addresses (also known as temporary, throwaway, or burner emails) are email addresses provided by services that offer temporary inboxes requiring no registration. These addresses typically expire after a set period (minutes to days) and are commonly used to bypass email verification requirements, maintain anonymity during online registrations, and avoid spam. In OSINT investigations, disposable email detection is a critical intelligence signal: accounts registered with disposable emails often indicate temporary personas, automated bot activity, or deliberate anonymization efforts.

Common disposable email providers include Guerrilla Mail, Mailinator, TempMail, 10MinuteMail, and YOPmail. The ecosystem includes thousands of domains, with new ones appearing regularly to evade detection.

## Technical Deep Dive

| Detection Method | Accuracy | Maintenance | Performance |
|-----------------|----------|-------------|-------------|
| **Domain Blocklist** | High (known domains) | Requires updates | O(1) ETS lookup |
| **MX Record Analysis** | Medium | Self-maintaining | DNS query latency |
| **Provider API Patterns** | High | Low maintenance | HTTP request |
| **Domain Age Analysis** | Medium | Self-maintaining | WHOIS query |
| **Registration Pattern** | Low-Medium | ML model training | Compute-intensive |

## Usage in Prismatic Platform

The Prismatic OSINT tool registry includes email intelligence adapters that detect disposable email usage as part of entity verification workflows.

```elixir
defmodule PrismaticOsintCore.Tools.DisposableEmailDetector do
  @moduledoc """
  Detects disposable email addresses using a multi-layered approach:
  domain blocklist (ETS), MX record analysis, and provider pattern matching.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "disposable-email-detector",
    name: "Disposable Email Detector",
    category: :universal,
    api_style: :provider,
    input_fields: [
      %{name: :email, type: :text, label: "Email Address", required: true}
    ],
    requires_auth: false
  })

  @disposable_domains_table :disposable_email_domains

  @spec check(String.t()) :: {:ok, map()} | {:error, term()}
  def check(email) do
    domain = email |> String.split("@") |> List.last() |> String.downcase()

    results = %{
      email: email,
      domain: domain,
      is_disposable: false,
      confidence: 0.0,
      checks: %{
        blocklist: check_blocklist(domain),
        mx_pattern: check_mx_pattern(domain),
        domain_age: check_domain_age(domain)
      }
    }

    disposable? = Enum.any?(Map.values(results.checks), &(&1 == true))
    confidence = calculate_confidence(results.checks)

    {:ok, %{results | is_disposable: disposable?, confidence: confidence}}
  end

  defp check_blocklist(domain) do
    case :ets.lookup(@disposable_domains_table, domain) do
      [{^domain, true}] -> true
      _ -> false
    end
  end

  defp check_mx_pattern(domain) do
    case :inet_res.lookup(~c"#{domain}", :in, :mx) do
      [] -> true
      mx_records ->
        known_disposable_mx = ["mx.disposable.email", "mail.temp-provider.com"]
        Enum.any?(mx_records, fn {_priority, host} ->
          Enum.any?(known_disposable_mx, &String.contains?(to_string(host), &1))
        end)
    end
  end

  defp check_domain_age(_domain), do: false

  defp calculate_confidence(checks) do
    positives = Enum.count(checks, fn {_k, v} -> v == true end)
    positives / max(map_size(checks), 1)
  end
end
```

## Best Practices

1. **Maintain updated domain blocklists** -- new disposable email domains appear daily; automate blocklist updates from community-maintained sources.
2. **Combine multiple detection methods** -- no single method catches all disposable emails; layered detection increases accuracy.
3. **Flag rather than block** -- in OSINT contexts, disposable email usage is an intelligence signal, not necessarily a reason to reject data.
4. **Cache detection results in ETS** -- disposable status does not change; caching prevents repeated DNS and API queries.
5. **Track disposable email trends** -- patterns in disposable email usage across investigations can reveal coordinated activity.

## Related Terms

- [DMARC](@/glossary/dmarc.md) -- Email authentication that disposable services often lack
- [OSINT](@/glossary/osint.md) -- Intelligence methodology where disposable email detection is a key signal
- **IOC** -- Disposable emails as indicators of suspicious activity
- [Data Quality](@/glossary/data-quality.md) -- Email validation as a data quality dimension

## See Also

- [OSINT Tools](@/osint/_index.md) -- Email intelligence collection tools
- [Capabilities](@/capabilities/_index.md) -- Email analysis capabilities

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
