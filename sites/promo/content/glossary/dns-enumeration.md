+++
title = "DNS Enumeration"
weight = 24
[extra]
category = "intelligence"
description = "Systematic discovery of DNS records to map an organization's infrastructure"
related_terms = ["easm", "osint", "attack-surface", "censys", "shodan", "penetration-testing"]
+++

## Definition

DNS enumeration is a reconnaissance technique that systematically queries the Domain Name System to discover an organization's digital infrastructure. It encompasses subdomain brute-forcing, zone transfer attempts (AXFR), reverse DNS lookups, DNS record type enumeration (A, AAAA, CNAME, MX, TXT, NS, SRV, SOA, CAA, DNSKEY, TLSA), passive DNS database queries, and certificate transparency log mining. The technique reveals hostnames, mail servers, service endpoints, cloud provider usage, content delivery networks, and security configurations (SPF, DKIM, DMARC, DNSSEC, CAA) that collectively map an organization's digital footprint. DNS enumeration is a foundational capability in External Attack Surface Management (EASM) and Open Source Intelligence (OSINT) operations.

Unlike port scanning or vulnerability assessment, DNS enumeration operates at the naming layer of the internet, discovering what exists before probing how it is configured. This makes it the natural first step in any reconnaissance workflow: you must know what assets exist before you can assess their security posture.

## Overview

The Domain Name System is a globally distributed, hierarchical database that maps human-readable domain names to IP addresses and service records. Every organization with an internet presence maintains DNS records that describe its infrastructure topology. These records are, by design, publicly queryable -- this transparency is what makes DNS enumeration both possible and valuable for security assessment.

DNS enumeration techniques fall into two broad categories: active enumeration (sending queries to DNS servers) and passive enumeration (querying third-party databases that have already collected DNS data). Active techniques provide current data but are detectable by the target organization. Passive techniques are undetectable but may return stale data.

| Technique | Type | Detection Risk | Data Freshness | Coverage |
|-----------|------|----------------|----------------|----------|
| **Forward lookup** | Active | Low | Real-time | Known hostnames only |
| **Subdomain brute-force** | Active | Medium-High | Real-time | Depends on wordlist quality |
| **Zone transfer (AXFR)** | Active | High | Real-time | Complete (if allowed) |
| **Reverse DNS** | Active | Low | Real-time | IP range dependent |
| **Certificate Transparency** | Passive | None | Hours to days | Certificate-issuing domains |
| **Passive DNS databases** | Passive | None | Days to months | Historical coverage |
| **Search engine dorking** | Passive | None | Variable | Indexed content only |
| **DNS cache snooping** | Active | Medium | Recent queries | Resolver dependent |

## Technical Details

### DNS Record Types and Intelligence Value

Each DNS record type reveals different aspects of an organization's infrastructure:

| Record Type | Purpose | Intelligence Value |
|------------|---------|-------------------|
| **A / AAAA** | Maps hostname to IPv4/IPv6 address | Server locations, hosting providers, CDN usage |
| **CNAME** | Alias pointing to canonical hostname | Third-party services, CDN configurations, potential dangling CNAMEs |
| **MX** | Mail server designation | Email infrastructure, anti-spam providers |
| **TXT** | Arbitrary text data | SPF/DKIM/DMARC policy, domain verification tokens, service integrations |
| **NS** | Authoritative nameserver | DNS hosting provider, delegation structure |
| **SOA** | Start of authority metadata | Zone admin contact, refresh intervals, serial numbers |
| **SRV** | Service location records | Internal services (LDAP, SIP, XMPP), federation endpoints |
| **CAA** | Certificate Authority Authorization | Which CAs can issue certificates for the domain |
| **PTR** | Reverse DNS mapping | Hostname discovery from IP addresses |
| **DNSKEY / DS** | DNSSEC signing keys | DNSSEC deployment status and chain of trust |

### Subdomain Discovery Techniques

Subdomain enumeration is the highest-yield DNS reconnaissance technique, as organizations often expose development, staging, internal, and legacy subdomains that were never intended to be publicly known:

```elixir
defmodule PrismaticPerimeter.DNS.SubdomainEnumerator do
  @moduledoc """
  Multi-technique subdomain discovery combining brute-force,
  certificate transparency, and passive DNS sources.
  """

  @type discovery_result :: %{
    subdomain: String.t(),
    source: atom(),
    resolved_ips: [String.t()],
    cname_chain: [String.t()],
    first_seen: DateTime.t()
  }

  @spec enumerate(String.t(), keyword()) :: {:ok, [discovery_result()]} | {:error, term()}
  def enumerate(domain, opts \\ []) do
    techniques = Keyword.get(opts, :techniques, [:brute_force, :ct_logs, :passive_dns])
    timeout = Keyword.get(opts, :timeout, :timer.minutes(5))

    tasks =
      Enum.map(techniques, fn technique ->
        Task.async(fn -> run_technique(technique, domain, opts) end)
      end)

    results =
      tasks
      |> Task.yield_many(timeout)
      |> Enum.flat_map(fn
        {_task, {:ok, {:ok, subdomains}}} -> subdomains
        {task, nil} -> Task.shutdown(task, :brutal_kill); []
        _ -> []
      end)
      |> deduplicate_results()
      |> resolve_all()

    {:ok, results}
  end

  defp run_technique(:brute_force, domain, opts) do
    wordlist = Keyword.get(opts, :wordlist, default_wordlist())

    subdomains =
      wordlist
      |> Task.async_stream(
        fn prefix -> resolve_subdomain("#{prefix}.#{domain}") end,
        max_concurrency: 50,
        timeout: :timer.seconds(5)
      )
      |> Enum.flat_map(fn
        {:ok, {:ok, result}} -> [result]
        _ -> []
      end)

    {:ok, subdomains}
  end

  defp run_technique(:ct_logs, domain, _opts) do
    PrismaticPerimeter.DNS.CTLogScanner.search(domain)
  end

  defp run_technique(:passive_dns, domain, _opts) do
    PrismaticPerimeter.DNS.PassiveDNS.query(domain)
  end

  defp resolve_subdomain(fqdn) do
    case :inet_res.lookup(to_charlist(fqdn), :in, :a) do
      [] -> {:error, :nxdomain}
      ips -> {:ok, %{subdomain: fqdn, resolved_ips: Enum.map(ips, &:inet.ntoa/1), source: :brute_force}}
    end
  end

  defp deduplicate_results(results) do
    results
    |> Enum.uniq_by(& &1.subdomain)
    |> Enum.sort_by(& &1.subdomain)
  end
end
```

### Security Configuration Analysis

DNS TXT records contain critical security policy information that reveals an organization's email security posture:

```elixir
defmodule PrismaticPerimeter.DNS.SecurityAnalyzer do
  @moduledoc """
  Analyzes DNS records for security configuration assessment.
  Evaluates SPF, DKIM, DMARC, DNSSEC, and CAA deployment.
  """

  @type security_assessment :: %{
    spf: :configured | :missing | :weak,
    dkim: :configured | :missing,
    dmarc: :configured | :missing | :monitoring_only,
    dnssec: :signed | :unsigned,
    caa: :configured | :missing,
    dangling_cnames: [String.t()],
    score: float()
  }

  @spec assess(String.t()) :: {:ok, security_assessment()} | {:error, term()}
  def assess(domain) do
    with {:ok, txt_records} <- query_txt(domain),
         {:ok, caa_records} <- query_caa(domain),
         {:ok, dnskey} <- check_dnssec(domain),
         {:ok, cnames} <- check_dangling_cnames(domain) do
      assessment = %{
        spf: analyze_spf(txt_records),
        dkim: analyze_dkim(domain),
        dmarc: analyze_dmarc(domain),
        dnssec: if(dnskey, do: :signed, else: :unsigned),
        caa: if(length(caa_records) > 0, do: :configured, else: :missing),
        dangling_cnames: cnames,
        score: 0.0
      }

      {:ok, %{assessment | score: calculate_dns_score(assessment)}}
    end
  end

  defp calculate_dns_score(assessment) do
    weights = [
      {assessment.spf == :configured, 25.0},
      {assessment.dmarc == :configured, 25.0},
      {assessment.dnssec == :signed, 20.0},
      {assessment.caa == :configured, 15.0},
      {assessment.dkim == :configured, 10.0},
      {assessment.dangling_cnames == [], 5.0}
    ]

    Enum.reduce(weights, 0.0, fn {condition, weight}, acc ->
      if condition, do: acc + weight, else: acc
    end)
  end
end
```

## Implementation in Prismatic Platform

DNS enumeration is a core capability within Prismatic Perimeter's EASM asset discovery pipeline. The platform performs automated DNS record discovery across all standard record types, identifying subdomains, mail infrastructure, and service endpoints for target organizations.

The discovery pipeline operates in three phases:

1. **Passive Collection**: Certificate Transparency logs, passive DNS databases, and search engine indices are queried for known subdomains and historical records without sending any traffic to the target.

2. **Active Enumeration**: Targeted DNS queries enumerate all record types for discovered domains and attempt subdomain brute-forcing with curated wordlists optimized for common naming patterns.

3. **Security Assessment**: Discovered DNS configurations are evaluated against security best practices, with results feeding into the A-F security rating calculation.

| Pipeline Stage | Data Source | Output |
|---------------|-------------|--------|
| CT Log Mining | Certificate Transparency | Subdomain list from issued certificates |
| Passive DNS | VirusTotal, SecurityTrails | Historical DNS records and IP associations |
| Active Brute-force | Curated wordlists | Newly discovered subdomains |
| Record Enumeration | Authoritative DNS | Complete record set per domain |
| Security Analysis | TXT, DNSKEY, CAA records | DNS hygiene score (0-100) |
| Dangling CNAME Detection | CNAME resolution | Subdomain takeover vulnerabilities |

Results feed into the security rating engine, where DNS hygiene factors (DNSSEC deployment, SPF/DKIM/DMARC configuration, dangling CNAMEs, zone transfer exposure) contribute to the A-F grade calculation.

## Comparison with Alternatives

| Tool/Approach | Strengths | Weaknesses | Integration |
|--------------|-----------|------------|-------------|
| **Prismatic Perimeter DNS** | Integrated with EASM pipeline, Elixir native | Platform-specific | Native |
| **Amass (OWASP)** | Comprehensive, many data sources | External tool, Go binary | Script integration |
| **Subfinder** | Fast, passive-only option | Limited active capabilities | API integration |
| **DNSRecon** | Full record enumeration | Python, slower at scale | Script integration |
| **Shodan DNS** | Massive historical database | API rate limits, cost | REST API |
| **SecurityTrails** | Rich historical data | Commercial API | REST API |

## Best Practices

1. **Start Passive**: Always begin with passive techniques (CT logs, passive DNS databases) before active enumeration. This provides broad coverage without alerting the target organization.

2. **Rate Limit Active Queries**: Aggressive DNS brute-forcing can trigger rate limiting or blacklisting by authoritative nameservers. The platform limits concurrent queries to 50 per target domain.

3. **Monitor Dangling CNAMEs**: CNAME records pointing to decommissioned services represent subdomain takeover vulnerabilities. Continuous monitoring catches these before attackers exploit them.

4. **Validate DNSSEC Chains**: DNSSEC deployment is only effective when the entire chain of trust from root to leaf is valid. Partial or broken DNSSEC deployments are worse than no DNSSEC.

5. **Track Changes Over Time**: DNS infrastructure changes frequently. Periodic re-enumeration detects new subdomains, changed configurations, and removed records that indicate infrastructure changes.

6. **Combine with Certificate Transparency**: CT logs provide a continuously updated source of subdomain intelligence that complements active enumeration, often revealing subdomains that brute-forcing misses.

## Use Cases

- **Attack Surface Discovery**: Mapping all externally-visible subdomains, mail servers, and service endpoints for a target organization as the first step in EASM assessment.

- **Subdomain Takeover Detection**: Identifying dangling CNAME records that point to decommissioned cloud services (S3 buckets, Azure apps, Heroku instances) vulnerable to takeover.

- **Email Security Assessment**: Evaluating SPF, DKIM, and DMARC deployment to assess email spoofing risk and phishing vulnerability.

- **Cloud Provider Identification**: Analyzing CNAME chains and IP address ranges to identify cloud providers, CDNs, and third-party services in use.

- **Compliance Verification**: Assessing DNSSEC deployment, CAA record configuration, and DNS hygiene as part of NIS2 and ZKB compliance frameworks within Prismatic Perimeter.

- **Infrastructure Change Detection**: Periodic re-enumeration detects new subdomains, decommissioned services, and configuration changes that alter the attack surface.

## Related Concepts

- [EASM](@/glossary/easm.md) - Attack surface management framework using DNS enumeration for discovery
- [OSINT](@/glossary/osint.md) - Open source intelligence discipline encompassing DNS reconnaissance
- [Attack Surface](@/glossary/attack-surface.md) - Total exposure area that DNS enumeration helps quantify
- [Shodan](@/glossary/shodan.md) - Internet scanner complementing DNS data with service fingerprinting
- [Censys](@/glossary/censys.md) - Certificate and host scanner enriching DNS discovery results
- [Security Rating](@/glossary/security-rating.md) - A-F grading system incorporating DNS hygiene scores
- [Penetration Testing](@/glossary/penetration-testing.md) - Security assessment that begins with DNS enumeration
- [NIS2](@/glossary/nis2.md) - EU compliance framework requiring attack surface visibility
- [Threat Intelligence](@/glossary/threat-intelligence.md) - Intelligence feeds enriching DNS discovery results

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)