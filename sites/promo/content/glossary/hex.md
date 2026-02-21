+++
title = "Hex"
weight = 12
[extra]
category = "infrastructure"
description = "Package manager for the Erlang/Elixir ecosystem providing dependency resolution, publishing, and package hosting."
related_terms = ["mix", "ecto", "phoenix", "beam", "broadway", "openapi", "docker", "release"]
+++

## Definition

Hex is the official package manager for the Erlang and Elixir ecosystems, serving as the central registry for discovering, downloading, and publishing reusable libraries. Hosted at hex.pm, the registry contains over 15,000 packages and processes millions of downloads monthly. Hex handles dependency resolution using a SAT-solver-based algorithm that evaluates semantic version constraints across the entire dependency graph, producing a deterministic `mix.lock` file that guarantees reproducible builds across development machines, CI pipelines, and production environments.

Hex integrates natively with [Mix](@/glossary/mix.md), Elixir's build tool, making dependency management a seamless part of the development workflow. Dependencies are declared in `mix.exs` with version constraints (e.g., `~> 1.7`), and `mix deps.get` resolves and downloads them. Hex also supports private repositories for organizations that need to host proprietary packages alongside public ones, and it provides package signing, checksum verification, and retirement (marking packages as deprecated or compromised).

Beyond package management, Hex serves as the foundation of the Elixir ecosystem's quality infrastructure. Packages publish documentation to HexDocs (docs.hex.pm), enabling consistent API documentation across the ecosystem. The `mix hex.audit` command checks for retired or vulnerable packages, and `mix hex.outdated` identifies available updates -- both critical for maintaining the security posture that platforms like Prismatic require.

## Implementation in Prismatic Platform

The Prismatic Platform manages dependencies across 90 umbrella applications through a shared Hex configuration. A single `mix.lock` at the project root ensures version consistency -- every umbrella app uses exactly the same version of shared dependencies like [Phoenix](@/glossary/phoenix.md), [Ecto](@/glossary/ecto.md), and [Broadway](@/glossary/broadway.md). Key Hex packages in the platform include Phoenix (web framework), Ecto (database layer), OpenApiSpex ([OpenAPI](@/glossary/openapi.md) spec generation), Oban (background jobs), Finch (HTTP client), Jason (JSON encoding), Mint (low-level HTTP), and StreamData (property-based testing).

The NO MERCY doctrine requires keeping all dependencies current and audited. The CI/CD pipeline runs `mix hex.audit` to detect retired packages and `mix deps.audit` for known vulnerabilities. Hex packages are cached in the GitLab CI runner and in [Docker](@/glossary/docker.md) build layers to minimize build times. The platform avoids unnecessary dependencies -- each new Hex dependency must justify its inclusion against the principle of minimal attack surface.

## Package Declaration and Version Constraints

Dependencies are declared in `mix.exs` using Hex version constraint syntax:

```elixir
defp deps do
  [
    # Exact version
    {:jason, "1.4.1"},

    # Pessimistic constraint (~> allows patch updates)
    {:phoenix, "~> 1.7.14"},
    {:phoenix_live_view, "~> 1.0"},

    # Range constraint
    {:ecto, ">= 3.11.0 and < 4.0.0"},

    # Git dependency (outside Hex)
    {:prismatic_core, git: "https://gitlab.com/korczis/prismatic-core.git"},

    # Path dependency (umbrella apps)
    {:prismatic_storage_core, in_umbrella: true},

    # Development/test only
    {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
    {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
    {:excoveralls, "~> 0.18", only: :test}
  ]
end
```

Version constraint operators determine how liberally Hex may resolve versions:

| Operator | Example | Meaning |
|----------|---------|---------|
| `==` | `"== 1.0.0"` | Exactly this version |
| `~>` | `"~> 1.7"` | >= 1.7.0 and < 2.0.0 |
| `~>` | `"~> 1.7.3"` | >= 1.7.3 and < 1.8.0 |
| `>=` | `">= 1.0.0"` | This version or newer |
| `and` | `">= 1.0.0 and < 2.0.0"` | Range constraint |

The pessimistic constraint operator (`~>`) is the most commonly used, allowing patch-level updates while preventing breaking changes.

## Dependency Resolution

Hex's resolver evaluates all version constraints across the entire dependency graph simultaneously. For a platform like Prismatic with 90 umbrella apps, this means resolving potentially hundreds of transitive dependencies into a single consistent set of versions.

```
mix.exs (90 apps) --> Hex Resolver (SAT solver)
                          |
                          v
                     mix.lock (deterministic)
                          |
                          v
               ~/.hex/packages/ (cached tarballs)
                          |
                          v
                    deps/ (extracted source)
                          |
                          v
                   _build/ (compiled BEAM files)
```

| Stage | Command | Output |
|-------|---------|--------|
| **Resolve** | `mix deps.get` | Downloads and locks all dependencies |
| **Compile** | `mix deps.compile` | Compiles dependency source to BEAM bytecode |
| **Lock** | `mix.lock` | Deterministic version pins for reproducibility |
| **Audit** | `mix hex.audit` | Checks for retired or vulnerable packages |
| **Update** | `mix deps.update <pkg>` | Re-resolves a specific dependency |
| **Outdated** | `mix hex.outdated` | Lists available version updates |
| **Tree** | `mix deps.tree` | Visualizes the dependency graph |

## Lockfile and Reproducibility

The `mix.lock` file is Hex's mechanism for ensuring that every environment -- developer workstation, CI runner, production [Docker](@/glossary/docker.md) build -- uses identical dependency versions:

```elixir
# mix.lock (excerpt)
%{
  "phoenix": {:hex, :phoenix, "1.7.14",
    "a7d0b3f1bc95987044ddada111e77bd7f75646a08518942c72e5440c2bba2b7b",
    [:mix], [
      {:phoenix_pubsub, "~> 2.1", [hex: :phoenix_pubsub]},
      {:phoenix_template, "~> 1.0", [hex: :phoenix_template]},
      {:plug, "~> 1.14", [hex: :plug]},
      {:telemetry, "~> 0.4 or ~> 1.0", [hex: :telemetry]},
      {:websock_adapter, "~> 0.5.3", [hex: :websock_adapter]}
    ], "hexpm", "c7859bc56cc5dfef19ecfc240775dae7a59c7f12c..."},
}
```

Each entry contains the package name, version, SHA-256 checksum, build tool, dependency list, and registry source. The checksum ensures package integrity -- if hex.pm serves a different tarball than what was locked, the build fails.

## Package Publishing

Publishing a package to Hex makes it available to the entire Elixir ecosystem:

```elixir
# In mix.exs for a publishable package
defp package do
  [
    name: "prismatic_core",
    description: "Core primitives for the Prismatic Platform",
    licenses: ["Apache-2.0"],
    links: %{"GitHub" => "https://github.com/korczis/prismatic-core"},
    files: ~w(lib .formatter.exs mix.exs README.md LICENSE)
  ]
end
```

| Command | Purpose |
|---------|---------|
| `mix hex.publish` | Publish package to hex.pm |
| `mix hex.publish docs` | Publish documentation to HexDocs |
| `mix hex.retire <pkg> <version> <reason>` | Mark a version as retired |
| `mix hex.info <pkg>` | Display package information |
| `mix hex.search <query>` | Search the registry |

## Private Repositories

Organizations can host private packages using Hex's organization feature or self-hosted repositories:

| Feature | Public hex.pm | Hex Organizations | Self-Hosted |
|---------|--------------|-------------------|-------------|
| **Access** | Public | Team members | Internal network |
| **Cost** | Free | Subscription | Infrastructure cost |
| **Auth** | API key | Organization key | Custom |
| **Use Case** | Open source | Proprietary libraries | Air-gapped environments |

```elixir
# Using a private Hex organization
defp deps do
  [
    {:internal_lib, "~> 1.0", organization: "mycompany"}
  ]
end
```

## Security and Auditing

Hex provides several security mechanisms critical for platforms operating under strict security policies:

| Mechanism | Command | Purpose |
|-----------|---------|---------|
| **Package Checksums** | Automatic via `mix.lock` | Verify package integrity |
| **Retirement** | `mix hex.audit` | Detect deprecated/compromised packages |
| **Outdated Check** | `mix hex.outdated` | Identify packages needing updates |
| **Dependency Tree** | `mix deps.tree` | Audit transitive dependency chains |
| **License Scan** | Third-party tools | Verify license compatibility |

The Prismatic Platform's CI pipeline enforces:
1. `mix hex.audit` passes with zero retired packages
2. No dependencies with known CVEs (checked via `mix deps.audit`)
3. All dependencies locked (no floating versions)
4. Dependency updates reviewed monthly as part of security maintenance

## Best Practices

**Use Pessimistic Version Constraints**: Prefer `~>` over `>=` for version constraints. The pessimistic operator allows patch-level updates while preventing breaking major version changes, balancing security updates with stability.

**Audit Dependencies Regularly**: Run `mix hex.audit` and `mix hex.outdated` as part of the CI pipeline and monthly security maintenance. Retired packages and known vulnerabilities must be addressed promptly.

**Minimize Dependency Count**: Each new Hex dependency increases the attack surface and maintenance burden. Justify every dependency against the principle of minimal surface -- if a simple function can replace a library, prefer the function.

**Lock All Dependencies**: Always commit `mix.lock` to version control. Never use floating versions in production. The lockfile ensures reproducible builds across all environments.

## Use Cases

- **Dependency Management**: Managing hundreds of transitive dependencies across 90 umbrella applications with a single deterministic `mix.lock` file
- **Security Auditing**: Running `mix hex.audit` in CI to detect retired or compromised packages before they reach production
- **Build Reproducibility**: Ensuring identical dependency versions across developer workstations, CI runners, and Docker production builds through lockfile enforcement
- **Private Package Hosting**: Distributing internal libraries through Hex organizations for proprietary code shared between projects
- **Ecosystem Integration**: Accessing the Elixir ecosystem's 15,000+ packages including Phoenix, Ecto, Broadway, and OpenApiSpex

## Related Concepts

- [Mix](@/glossary/mix.md) - Build tool that integrates with Hex for dependency management
- [Ecto](@/glossary/ecto.md) - Database library distributed as a Hex package
- [Phoenix](@/glossary/phoenix.md) - Web framework distributed as a Hex package
- [Broadway](@/glossary/broadway.md) - Data pipeline library from the Hex ecosystem
- [OpenAPI](@/glossary/openapi.md) - OpenApiSpex Hex package for API specification
- [Docker](@/glossary/docker.md) - Container builds that cache Hex dependencies
- [Release](@/glossary/release.md) - Production packaging that includes compiled Hex deps
- [BEAM](@/glossary/beam.md) - Virtual machine executing compiled Hex packages
- [Dialyzer](@/glossary/dialyzer.md) - Static analysis tool that operates on compiled dependencies
- [Property-Based Testing](@/glossary/property-based-testing.md) - StreamData Hex package for generative tests

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture and dependency strategy
- [Technologies](@/technologies/_index.md) - Technology stack and key packages

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)