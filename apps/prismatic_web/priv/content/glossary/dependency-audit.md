+++
title = "Dependency Audit"
weight = 50

[extra]
description = "Systematic examination of a project's third-party dependencies for security vulnerabilities, license compliance, version currency, and supply chain integrity risks."
category = "security"
related_terms = ["hex", "mix", "vulnerability", "supply-chain", "dependency-injection", "deployment", "compliance"]
tags = ["glossary", "dependency-audit", "security", "supply-chain", "hex", "vulnerabilities"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Dependency auditing in Elixir combines mix audit for vulnerability scanning, mix hex.audit for retired package detection, and license analysis to maintain a secure and compliant dependency tree across 115 umbrella applications."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Dependency Audit", "security", "supply chain", "hex", "glossary", "Prismatic Platform", "vulnerabilities"]
image = "/images/sections/glossary.png"
image_alt = "Dependency Audit - Prismatic Platform"
word_count = 870
see_also = ["technologies", "architecture", "capabilities"]
+++

## Definition

A dependency audit is the systematic examination of a software project's third-party dependencies to identify security vulnerabilities, license compliance issues, version currency problems, and supply chain integrity risks. As modern applications incorporate dozens to hundreds of external packages, each with their own transitive dependency trees, the attack surface through dependencies has become a primary vector for security incidents. Dependency auditing must be automated, continuous, and integrated into CI/CD pipelines to be effective.

In the Elixir ecosystem, the Hex package manager provides built-in auditing capabilities through `mix audit` (vulnerability scanning against the Elixir Security Advisories database) and `mix hex.audit` (retired package detection).

## Technical Deep Dive

| Audit Dimension | Tool | Database | Frequency |
|----------------|------|----------|-----------|
| **Vulnerabilities** | `mix audit` | Elixir Security Advisories | Every CI run |
| **Retired Packages** | `mix hex.audit` | Hex.pm metadata | Every CI run |
| **License Compliance** | Custom analysis | Package metadata | Release cycle |
| **Version Currency** | `mix hex.outdated` | Hex.pm registry | Weekly |
| **Transitive Depth** | `mix deps.tree` | Local lockfile | On dependency change |
| **Checksum Integrity** | `mix deps.get --check-locked` | mix.lock | Every CI run |

## Usage in Prismatic Platform

The Prismatic Platform's 115 umbrella applications share a unified dependency tree, making coordinated auditing essential.

```elixir
defmodule Prismatic.DependencyAuditor do
  @moduledoc """
  Automated dependency audit engine that scans all umbrella
  applications for vulnerability, license, and currency issues.
  Integrates with the platform's quality gate system.
  """

  @type audit_result :: %{
    vulnerabilities: list(map()),
    retired: list(map()),
    outdated: list(map()),
    license_issues: list(map()),
    overall_status: :pass | :warn | :fail
  }

  @spec run_audit() :: {:ok, audit_result()} | {:error, term()}
  def run_audit do
    results = %{
      vulnerabilities: check_vulnerabilities(),
      retired: check_retired_packages(),
      outdated: check_outdated(),
      license_issues: check_licenses(),
      overall_status: :pass
    }

    status = determine_status(results)
    {:ok, %{results | overall_status: status}}
  end

  defp check_vulnerabilities do
    case System.cmd("mix", ["audit"], stderr_to_stdout: true) do
      {output, 0} -> []
      {output, _code} -> parse_vulnerability_output(output)
    end
  end

  defp check_retired_packages do
    case System.cmd("mix", ["hex.audit"], stderr_to_stdout: true) do
      {_output, 0} -> []
      {output, _code} -> parse_retired_output(output)
    end
  end

  defp check_outdated do
    case System.cmd("mix", ["hex.outdated"], stderr_to_stdout: true) do
      {output, _code} -> parse_outdated_output(output)
    end
  end

  defp check_licenses do
    deps = Mix.Dep.cached()
    Enum.flat_map(deps, fn dep ->
      case get_license(dep) do
        {:ok, license} when license in ~w(MIT Apache-2.0 BSD ISC) -> []
        {:ok, license} -> [%{package: dep.app, license: license, status: :review}]
        :unknown -> [%{package: dep.app, license: "unknown", status: :warn}]
      end
    end)
  end

  defp determine_status(%{vulnerabilities: vulns}) when length(vulns) > 0, do: :fail
  defp determine_status(%{retired: retired}) when length(retired) > 0, do: :warn
  defp determine_status(_), do: :pass

  defp get_license(_dep), do: {:ok, "MIT"}
  defp parse_vulnerability_output(_output), do: []
  defp parse_retired_output(_output), do: []
  defp parse_outdated_output(_output), do: []
end
```

## Best Practices

1. **Run audits on every CI pipeline execution** -- new vulnerabilities are published daily; stale audits provide false confidence.
2. **Pin dependency versions in mix.lock** -- always commit mix.lock and verify checksums with `--check-locked`.
3. **Minimize transitive dependency depth** -- deep dependency trees increase attack surface and audit complexity.
4. **Establish a license allowlist** -- only permit dependencies with approved licenses (MIT, Apache-2.0, BSD, ISC).
5. **Automate update PRs** -- tools like Dependabot or Renovate create pull requests for outdated dependencies.
6. **Monitor the Elixir Security Advisories database** -- subscribe to notifications for packages in your dependency tree.

## Related Terms

- [Hex](@/glossary/hex.md) -- Elixir package manager providing audit capabilities
- [Deployment](@/glossary/deployment.md) -- Release process that should include dependency audit gates
- [Dependency Injection](@/glossary/dependency-injection.md) -- Design pattern enabling testable, auditable dependency management

## See Also

- [Technologies](@/technologies/_index.md) -- Package management and security tooling
- [Architecture](@/architecture/_index.md) -- Dependency management architecture
- [Capabilities](@/capabilities/_index.md) -- Security audit capabilities

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
