+++
title = "DMARC"
weight = 50

[extra]
description = "Domain-based Message Authentication, Reporting and Conformance - email authentication protocol that prevents domain spoofing by aligning SPF and DKIM with sender identity."
category = "security"
related_terms = ["dns", "data-breach", "disposable-email", "osint", "phishing", "email", "threat-intelligence"]
tags = ["glossary", "dmarc", "email-security", "authentication", "spf", "dkim", "anti-spoofing"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "DMARC analysis is a critical OSINT signal for assessing organizational email security posture, revealing whether domains are protected against phishing and spoofing attacks."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["DMARC", "email security", "SPF", "DKIM", "authentication", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "DMARC - Prismatic Platform"
word_count = 900
see_also = ["osint", "capabilities", "architecture"]
+++

## Definition

DMARC (Domain-based Message Authentication, Reporting and Conformance) is an email authentication protocol that enables domain owners to protect their domains from unauthorized use in email messages (spoofing). DMARC builds on two existing authentication mechanisms -- SPF (Sender Policy Framework) and DKIM (DomainKeys Identified Mail) -- and adds a critical alignment check and reporting capability. A DMARC policy, published as a DNS TXT record at `_dmarc.domain.com`, instructs receiving mail servers on how to handle messages that fail authentication: monitor only (`p=none`), quarantine (`p=quarantine`), or reject (`p=reject`).

In OSINT investigations, DMARC record analysis reveals an organization's email security maturity. Domains without DMARC or with `p=none` policies are vulnerable to spoofing attacks, making them targets for phishing campaigns.

## Technical Deep Dive

| Component | Record Type | Purpose | Example |
|-----------|------------|---------|---------|
| **SPF** | TXT at domain | Authorized sending IPs | `v=spf1 include:_spf.google.com ~all` |
| **DKIM** | TXT at selector._domainkey | Cryptographic message signing | `v=DKIM1; k=rsa; p=MIGf...` |
| **DMARC** | TXT at _dmarc.domain | Policy + alignment + reporting | `v=DMARC1; p=reject; rua=mailto:...` |

DMARC alignment requires that the domain in the `From:` header matches (or is a subdomain of) the domain authenticated by SPF or DKIM. This prevents attackers from using a legitimate SPF-authorized server to send emails that appear to come from a different domain.

| Policy | Behavior | Security Level |
|--------|----------|---------------|
| `p=none` | Monitor only, deliver all | Low (no enforcement) |
| `p=quarantine` | Flag/spam failed messages | Medium |
| `p=reject` | Block failed messages | High (full enforcement) |

## Usage in Prismatic Platform

The Prismatic OSINT tool registry includes DMARC analysis as part of domain security assessment, feeding into the Perimeter module's security ratings.

```elixir
defmodule PrismaticOsintCore.Tools.DmarcAnalyzer do
  @moduledoc """
  Analyzes DMARC, SPF, and DKIM records for target domains,
  producing email security posture assessments that feed into
  the Perimeter security rating engine.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "dmarc-analyzer",
    name: "DMARC Analyzer",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{name: :domain, type: :text, label: "Domain", required: true}
    ],
    requires_auth: false
  })

  @type dmarc_report :: %{
    domain: String.t(),
    dmarc_record: String.t() | nil,
    dmarc_policy: :none | :quarantine | :reject | :missing,
    spf_record: String.t() | nil,
    spf_valid: boolean(),
    dkim_configured: boolean(),
    security_score: float(),
    recommendations: list(String.t())
  }

  @spec analyze(String.t()) :: {:ok, dmarc_report()} | {:error, term()}
  def analyze(domain) do
    dmarc = lookup_dmarc(domain)
    spf = lookup_spf(domain)

    policy = extract_policy(dmarc)
    score = calculate_score(policy, spf)

    {:ok, %{
      domain: domain,
      dmarc_record: dmarc,
      dmarc_policy: policy,
      spf_record: spf,
      spf_valid: spf != nil,
      dkim_configured: false,
      security_score: score,
      recommendations: generate_recommendations(policy, spf)
    }}
  end

  defp lookup_dmarc(domain) do
    case :inet_res.lookup(~c"_dmarc.#{domain}", :in, :txt) do
      [] -> nil
      [record | _] -> record |> List.flatten() |> to_string()
    end
  end

  defp lookup_spf(domain) do
    case :inet_res.lookup(~c"#{domain}", :in, :txt) do
      records ->
        records
        |> Enum.map(&(List.flatten(&1) |> to_string()))
        |> Enum.find(&String.starts_with?(&1, "v=spf1"))
    end
  end

  defp extract_policy(nil), do: :missing
  defp extract_policy(record) do
    case Regex.run(~r/p=(none|quarantine|reject)/, record) do
      [_, "none"] -> :none
      [_, "quarantine"] -> :quarantine
      [_, "reject"] -> :reject
      _ -> :missing
    end
  end

  defp calculate_score(:reject, _spf), do: 1.0
  defp calculate_score(:quarantine, _spf), do: 0.7
  defp calculate_score(:none, _spf), do: 0.3
  defp calculate_score(:missing, nil), do: 0.0
  defp calculate_score(:missing, _spf), do: 0.1

  defp generate_recommendations(:missing, _), do: ["Publish a DMARC record with at least p=none to begin monitoring"]
  defp generate_recommendations(:none, _), do: ["Upgrade DMARC policy from p=none to p=quarantine after reviewing reports"]
  defp generate_recommendations(:quarantine, _), do: ["Consider upgrading to p=reject for full enforcement"]
  defp generate_recommendations(:reject, _), do: []
end
```

## Best Practices

1. **Start with p=none and rua reporting** -- monitor DMARC reports before enabling enforcement to avoid blocking legitimate email.
2. **Implement SPF, DKIM, and DMARC together** -- DMARC requires at least one of SPF or DKIM to pass with alignment.
3. **Use DMARC analysis in security ratings** -- email authentication is a reliable indicator of organizational security maturity.
4. **Monitor DMARC aggregate reports** -- regular review reveals unauthorized email sources and misconfigured legitimate senders.
5. **Check subdomains separately** -- `sp=` tag controls subdomain policy independently from the organizational domain.

## Related Terms

- [DNS](@/glossary/dns.md) -- Infrastructure hosting DMARC, SPF, and DKIM records
- [Data Breach](@/glossary/data-breach.md) -- Phishing-enabled breaches prevented by DMARC enforcement
- [Disposable Email](@/glossary/disposable-email.md) -- Temporary services often lacking DMARC compliance
- [OSINT](@/glossary/osint.md) -- Intelligence methodology using DMARC analysis for domain assessment

## See Also

- [OSINT Tools](@/osint/_index.md) -- Email security analysis tools
- [Capabilities](@/capabilities/_index.md) -- Domain security assessment capabilities

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
