+++
title = "Data Breach"
weight = 50

[extra]
description = "Unauthorized access, disclosure, or acquisition of sensitive data that compromises confidentiality, integrity, or availability, requiring detection, containment, and regulatory notification."
category = "security"
related_terms = ["data-leak", "incident-response", "gdpr", "data-controller", "dark-web", "encryption", "threat-intelligence", "ioc", "dmarc"]
tags = ["glossary", "security", "data-breach", "incident-response", "compliance", "gdpr", "threat-intelligence"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "7 min"
difficulty = "intermediate"
quality_score = 86
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Effective data breach detection requires continuous monitoring across surface web, dark web, and paste site sources, combined with automated alerting and regulatory compliance workflows."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Data Breach", "security", "incident response", "GDPR", "glossary", "Prismatic Platform", "compliance"]
image = "/images/sections/glossary.png"
image_alt = "Data Breach - Prismatic Platform"
word_count = 950
see_also = ["capabilities", "osint", "architecture"]
+++

## Definition

A data breach is a security incident in which sensitive, protected, or confidential data is accessed, disclosed, or acquired by unauthorized parties. Breaches can result from external attacks (exploitation of vulnerabilities, phishing, credential stuffing), insider threats (malicious or negligent employees), or third-party compromise (supply chain attacks). Under GDPR Article 4(12), a personal data breach is defined as "a breach of security leading to the accidental or unlawful destruction, loss, alteration, unauthorised disclosure of, or access to, personal data."

Data breaches are distinct from data leaks in that breaches imply a security boundary was violated, while leaks may result from misconfiguration or unintentional exposure. Both require detection, assessment, containment, and potentially regulatory notification within strict timelines (72 hours under GDPR).

## Technical Deep Dive

Breach detection operates across multiple intelligence domains, each providing different visibility into compromise indicators.

| Detection Domain | Sources | Latency | Confidence |
|-----------------|---------|---------|------------|
| **Network Monitoring** | IDS/IPS, NetFlow, DNS logs | Real-time | High |
| **Endpoint Detection** | EDR agents, system logs | Minutes | High |
| **Dark Web Monitoring** | Tor forums, paste sites, marketplaces | Hours-Days | Medium |
| **OSINT Collection** | Breach databases, leak aggregators | Hours-Weeks | Medium |
| **Third-Party Notification** | Vendor alerts, CERT advisories | Days-Weeks | High |
| **Regulatory Disclosure** | Public breach notifications | Weeks-Months | High |

The breach lifecycle follows a predictable pattern: initial compromise, lateral movement, data staging, exfiltration, and eventual detection. The mean time to detect a breach was 204 days in 2023, highlighting the critical importance of automated detection capabilities.

## Usage in Prismatic Platform

The Prismatic Platform provides automated breach detection through its OSINT tool registry and Perimeter EASM module. The platform continuously monitors for organizational exposure across breach databases, dark web marketplaces, and paste sites, correlating findings with asset inventories from the Perimeter module.

```elixir
defmodule PrismaticPerimeter.BreachDetector do
  @moduledoc """
  Continuous breach detection engine that correlates OSINT findings
  with organizational asset inventories to identify potential
  data breach indicators.
  """

  use GenServer

  @check_interval :timer.minutes(15)

  @type breach_indicator :: %{
    source: String.t(),
    severity: :critical | :high | :medium | :low,
    affected_assets: list(String.t()),
    discovered_at: DateTime.t(),
    data_types: list(:credentials | :pii | :financial | :intellectual_property)
  }

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  def init(opts) do
    monitored_domains = Keyword.fetch!(opts, :domains)
    schedule_check()
    {:ok, %{domains: monitored_domains, indicators: [], last_check: nil}}
  end

  @impl GenServer
  def handle_info(:check_breaches, state) do
    indicators = check_all_sources(state.domains)

    Enum.each(indicators, fn indicator ->
      if indicator.severity in [:critical, :high] do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "alerts:breach",
          {:breach_indicator, indicator}
        )
      end
    end)

    schedule_check()
    {:noreply, %{state | indicators: indicators, last_check: DateTime.utc_now()}}
  end

  defp check_all_sources(domains) do
    tasks = Enum.map(domains, fn domain ->
      Task.async(fn -> query_breach_sources(domain) end)
    end)

    tasks
    |> Task.await_many(30_000)
    |> List.flatten()
    |> Enum.sort_by(& &1.severity, :desc)
  end

  defp query_breach_sources(domain) do
    PrismaticOsintCore.ToolRegistry.list_tools()
    |> Enum.filter(&(&1.category in [:global, :sanctions]))
    |> Enum.flat_map(fn tool ->
      case PrismaticOsintCore.execute(tool.slug, %{query: domain}) do
        {:ok, results} -> Enum.map(results, &to_indicator(&1, domain))
        {:error, _reason} -> []
      end
    end)
  end

  defp to_indicator(result, domain) do
    %{
      source: result.source,
      severity: classify_severity(result),
      affected_assets: [domain],
      discovered_at: DateTime.utc_now(),
      data_types: extract_data_types(result)
    }
  end

  defp classify_severity(%{type: :credentials}), do: :critical
  defp classify_severity(%{type: :pii}), do: :high
  defp classify_severity(%{type: :financial}), do: :critical
  defp classify_severity(_), do: :medium

  defp extract_data_types(result), do: Map.get(result, :data_types, [:unknown])
  defp schedule_check, do: Process.send_after(self(), :check_breaches, @check_interval)
end
```

## Best Practices

1. **Implement continuous monitoring** -- automated breach detection across OSINT sources reduces mean time to detection from months to hours.
2. **Maintain asset inventories** -- breach detection is only effective when you know what assets to monitor; integrate with the Perimeter EASM module.
3. **Classify data sensitivity** -- not all breaches carry equal risk; classify data types to prioritize response efforts.
4. **Automate notification workflows** -- GDPR requires 72-hour notification; automated workflows prevent compliance violations.
5. **Preserve forensic evidence** -- use immutable logging to maintain chain of custody for breach evidence.
6. **Test incident response plans** -- regular tabletop exercises using simulated breach scenarios improve response effectiveness.

## Related Terms

- [Data Leak](@/glossary/data-leak.md) -- Unintentional exposure of data without active security boundary violation
- [Dark Web](@/glossary/dark-web.md) -- Encrypted networks where breach data is frequently traded
- [DMARC](@/glossary/dmarc.md) -- Email authentication preventing phishing-based breach vectors
- **IOC** -- Indicators of compromise associated with breach activity
- [Incident Response](@/glossary/incident-response.md) -- Structured response procedures following breach detection
- [GDPR](@/glossary/gdpr.md) -- Regulatory framework governing breach notification requirements

## See Also

- [OSINT Tools](@/osint/_index.md) -- Intelligence collection tools for breach monitoring
- [Capabilities](@/capabilities/_index.md) -- Platform security monitoring capabilities
- [Architecture](@/architecture/_index.md) -- Security architecture and monitoring infrastructure

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
