+++
title = "Data Leak"
weight = 50

[extra]
description = "Unintentional exposure of sensitive data through misconfiguration, human error, or inadequate access controls, distinct from data breaches which involve active security boundary violations."
category = "security"
related_terms = ["data-breach", "dark-web", "osint", "easm", "encryption", "input-sanitization", "data-protection", "dmarc"]
tags = ["glossary", "security", "data-leak", "exposure", "misconfiguration", "osint", "monitoring"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Data leaks from misconfigured services, exposed repositories, and careless data handling represent one of the most common attack surface exposures, detectable through continuous EASM and OSINT monitoring."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Data Leak", "exposure", "misconfiguration", "security", "glossary", "Prismatic Platform", "OSINT"]
image = "/images/sections/glossary.png"
image_alt = "Data Leak - Prismatic Platform"
word_count = 900
see_also = ["osint", "capabilities", "architecture"]
+++

## Definition

A data leak is the unintentional exposure of sensitive, confidential, or protected information to unauthorized parties, typically resulting from misconfiguration, human error, or inadequate access controls rather than deliberate attack. Common leak vectors include publicly accessible cloud storage buckets, exposed database ports, hardcoded credentials in source code repositories, unprotected API endpoints, and misconfigured network shares. While data breaches involve active exploitation of security boundaries, data leaks represent passive exposure where the data is available to anyone who looks.

Data leaks are particularly insidious because they can persist for extended periods without detection. An exposed S3 bucket or a public GitHub repository containing API keys may remain accessible for months before discovery, providing a long window for adversaries to collect sensitive information.

## Technical Deep Dive

Data leaks fall into several categories based on their vector and detection methodology.

| Leak Vector | Detection Method | Severity | Common Causes |
|------------|-----------------|----------|---------------|
| **Cloud Storage** | Bucket enumeration, S3 scanner | Critical | Public ACL, missing encryption |
| **Source Code** | Repository scanning, secret detection | Critical | Hardcoded credentials, .env files |
| **API Endpoints** | Endpoint discovery, fuzzing | High | Missing authentication, verbose errors |
| **DNS Records** | Zone transfer, subdomain enum | Medium | Exposed internal hostnames |
| **Metadata** | EXIF extraction, document metadata | Low-Medium | Unstripped file metadata |
| **Email Headers** | Header analysis, DMARC checks | Medium | Internal IP disclosure, relay info |

The distinction between a leak and a breach matters for regulatory compliance. Under GDPR, a data leak involving personal data still constitutes a personal data breach (Article 4(12)) and triggers notification obligations, but the incident classification and response procedures differ from active intrusion scenarios.

## Usage in Prismatic Platform

The Prismatic Perimeter EASM module continuously monitors organizational attack surfaces for data leak indicators, combining automated scanning with OSINT intelligence collection.

```elixir
defmodule PrismaticPerimeter.LeakDetector do
  @moduledoc """
  Automated data leak detection engine that scans for exposed
  services, credentials, and sensitive data across the
  organization's external attack surface.
  """

  use GenServer

  @type leak_finding :: %{
    vector: :cloud_storage | :source_code | :api_endpoint | :dns | :metadata | :email,
    severity: :critical | :high | :medium | :low,
    asset: String.t(),
    description: String.t(),
    remediation: String.t(),
    discovered_at: DateTime.t()
  }

  @spec scan_domain(String.t()) :: {:ok, list(leak_finding())} | {:error, term()}
  def scan_domain(domain) do
    checks = [
      Task.async(fn -> check_cloud_exposure(domain) end),
      Task.async(fn -> check_repository_leaks(domain) end),
      Task.async(fn -> check_api_exposure(domain) end),
      Task.async(fn -> check_dns_leaks(domain) end),
      Task.async(fn -> check_metadata_exposure(domain) end)
    ]

    findings =
      checks
      |> Task.await_many(60_000)
      |> List.flatten()
      |> Enum.sort_by(& &1.severity, :asc)

    {:ok, findings}
  end

  defp check_cloud_exposure(domain) do
    bucket_patterns = [
      "#{domain}-backup",
      "#{domain}-data",
      "#{domain}-assets",
      String.replace(domain, ".", "-")
    ]

    Enum.flat_map(bucket_patterns, fn pattern ->
      case probe_bucket(pattern) do
        {:ok, :public} ->
          [%{vector: :cloud_storage, severity: :critical, asset: pattern,
             description: "Publicly accessible storage bucket: #{pattern}",
             remediation: "Set bucket ACL to private, enable server-side encryption",
             discovered_at: DateTime.utc_now()}]
        _ -> []
      end
    end)
  end

  defp check_repository_leaks(_domain), do: []
  defp check_api_exposure(_domain), do: []
  defp check_dns_leaks(_domain), do: []
  defp check_metadata_exposure(_domain), do: []
  defp probe_bucket(_pattern), do: {:ok, :private}
end
```

## Best Practices

1. **Implement continuous attack surface monitoring** -- data leaks are time-sensitive; the longer exposure persists, the greater the risk.
2. **Scan repositories for secrets before commits** -- pre-commit hooks with secret detection patterns prevent credential leaks at the source.
3. **Enforce least-privilege access controls** -- cloud resources should default to private, requiring explicit public access grants.
4. **Strip metadata from published files** -- documents, images, and PDFs contain metadata that can reveal internal infrastructure details.
5. **Monitor for organizational mentions on paste sites** -- paste sites are common venues for leaked credentials and data dumps.
6. **Automate remediation workflows** -- detected leaks should trigger automated ticketing and remediation tracking.

## Related Terms

- [Data Breach](@/glossary/data-breach.md) -- Active security boundary violations, distinct from passive leaks
- [EASM](@/glossary/easm.md) -- External attack surface management for continuous leak detection
- [Dark Web](@/glossary/dark-web.md) -- Networks where leaked data is traded and distributed
- [OSINT](@/glossary/osint.md) -- Intelligence collection methodology for discovering data leaks
- **EXIF** -- Image metadata that can leak sensitive information
- [DMARC](@/glossary/dmarc.md) -- Email authentication preventing information leakage through spoofed messages

## See Also

- [OSINT Tools](@/osint/_index.md) -- Platform tools for leak detection and monitoring
- [Capabilities](@/capabilities/_index.md) -- Security monitoring capabilities
- [Architecture](@/architecture/_index.md) -- Platform security architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
