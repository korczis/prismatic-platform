+++
title = "Cookie"
weight = 50
[extra]
description = "In the Erlang/OTP context, a shared secret token used to authenticate distributed nodes, enabling secure inter-node communication in a BEAM cluster"
category = "distributed-systems"
related_terms = ["cluster", "authentication", "credential", "configuration", "cipher-suite"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["Erlang cookie", "distributed node", "BEAM cluster", "node authentication", "epmd", "glossary", "Prismatic Platform"]
tags = ["glossary", "distributed-systems", "erlang"]
quality_score = 76
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Cookie - Prismatic Platform"
+++

## Definition & Overview

In the Erlang/OTP distributed computing context, a cookie is a shared secret token that authenticates nodes in a BEAM (Bogdan/Bjorn's Erlang Abstract Machine) cluster. Before two Erlang nodes can communicate, they must share the same cookie value. If the cookies do not match, the connection is refused. This simple authentication mechanism provides a basic trust boundary for distributed Erlang clusters, ensuring that only authorized nodes can join the cluster and exchange messages.

The cookie mechanism predates modern authentication systems and is intentionally simple -- it provides node-level authentication, not user-level authentication or message-level encryption. For production deployments, the cookie should be combined with TLS for distribution (`:inet_tls_dist`) to add encryption and stronger authentication. The cookie alone prevents accidental connections between unrelated clusters but should not be relied upon as the sole security measure for internet-facing deployments.

In the Prismatic Platform, the Erlang cookie is configured for three scenarios: development (a default cookie for local nodes), production on Fly.io (a secret cookie set via environment variables), and Livebook integration (shared cookie for distributed connection to the running platform). The PrismaticSupervisor's cluster formation and Horde-based distributed registry both depend on proper cookie configuration for inter-node communication.

## Technical Deep Dive

### Cookie Configuration Methods

| Method | Scope | Priority | Use Case |
|--------|-------|----------|----------|
| `~/.erlang.cookie` | User-wide | Lowest | Development default |
| `-setcookie <value>` | VM flag | Medium | Explicit per-node |
| `Node.set_cookie/2` | Runtime | Highest | Dynamic configuration |
| `RELEASE_COOKIE` env | Release | Medium | Elixir releases |

### Elixir Release Cookie Configuration

```elixir
# rel/env.sh.eex (Elixir release environment)
# Sets the Erlang cookie for distributed clustering
export RELEASE_COOKIE="${RELEASE_COOKIE:-$(cat /run/secrets/erlang_cookie 2>/dev/null || echo 'prismatic_dev_cookie')}"
export RELEASE_DISTRIBUTION=name
export RELEASE_NODE="prismatic@${FLY_PRIVATE_IP:-127.0.0.1}"
```

### Distributed Connection with Cookie

```elixir
defmodule PrismaticCluster.NodeConnector do
  @moduledoc """
  Manages distributed node connections using Erlang cookies.
  Verifies cookie authentication before establishing connections.
  Used by PrismaticSupervisor for Horde registry cluster formation.
  """

  @type connection_result :: {:ok, atom()} | {:error, atom()}

  @spec connect_node(atom()) :: connection_result()
  def connect_node(node_name) do
    case Node.connect(node_name) do
      true ->
        :telemetry.execute(
          [:prismatic, :cluster, :connected],
          %{count: 1},
          %{node: node_name}
        )
        {:ok, node_name}

      false ->
        {:error, :connection_failed}

      :ignored ->
        {:error, :not_distributed}
    end
  end

  @spec verify_cookie_match(atom()) :: boolean()
  def verify_cookie_match(node_name) do
    local_cookie = Node.get_cookie()
    case :rpc.call(node_name, Node, :get_cookie, []) do
      ^local_cookie -> true
      {:badrpc, _} -> false
      _ -> false
    end
  end

  @spec configure_distribution(keyword()) :: :ok | {:error, term()}
  def configure_distribution(opts) do
    cookie = Keyword.get(opts, :cookie, Application.get_env(:prismatic, :erlang_cookie))
    node_name = Keyword.get(opts, :node_name)

    if cookie do
      Node.set_cookie(node_name || Node.self(), String.to_atom(cookie))
      :ok
    else
      {:error, :no_cookie_configured}
    end
  end
end
```

### Security Considerations

| Concern | Risk Level | Mitigation |
|---------|-----------|------------|
| **Cookie in plaintext** | Medium | Use file permissions (0400), env vars |
| **No encryption** | High | Enable TLS distribution (`:inet_tls_dist`) |
| **Cookie brute-force** | Low | Use 64+ character random cookies |
| **Cookie leakage** | Medium | Never commit cookies to git, use secrets manager |
| **Same cookie for all envs** | High | Unique cookies per environment |

## Architecture & Implementation

The Prismatic Platform configures cookies at multiple layers. In development, the default cookie is set in `rel/env.sh.eex` with a fallback for local development. In production on Fly.io, the `RELEASE_COOKIE` environment variable is set via `fly secrets set`, ensuring the cookie never appears in code or configuration files.

For Horde-based distributed coordination (used in production by PrismaticSupervisor), all nodes in the Fly.io cluster must share the same cookie. Fly.io's private networking ensures that inter-node Erlang communication stays within the private network, adding a network-level containment layer on top of cookie authentication.

Livebook integration requires special cookie handling. When launching Livebook in distributed mode (`just livebook-distributed`), the Livebook instance must use the same cookie as the running Prismatic application to connect and interact with live processes. This enables the interactive computational notebooks to access the OSINT ToolRegistry, Academy TopicRegistry, and other ETS-backed registries in real time.

## Usage in Prismatic Platform

The PrismaticSupervisor's Horde registry backend (`PrismaticSupervisor.Registry.Horde`) relies on cookie-authenticated Erlang distribution for cluster-wide process registration. When a new node joins the Fly.io cluster, it uses `libcluster` with Fly.io DNS-based discovery to find peers, and the shared cookie authenticates the connection.

The release configuration (`rel/env.sh.eex`) sets up the node name and cookie for production deployments. The naming convention `prismatic@${FLY_PRIVATE_IP}` ensures unique node names within the cluster while using Fly.io's private IPv6 addresses for distribution.

For local development with multiple nodes (e.g., testing Horde coordination), developers can start multiple iex sessions with matching cookies: `iex --sname node1 --cookie dev_cookie -S mix` and `iex --sname node2 --cookie dev_cookie -S mix`.

## Cross-References

- [Cluster](@/glossary/cluster.md) - distributed node group using cookie authentication
- [Authentication](@/glossary/authentication.md) - identity verification mechanism
- **Credential** - authentication artifact (cookie is one form)
- [Configuration](@/glossary/configuration.md) - cookie configuration management
- [Cipher Suite](@/glossary/cipher-suite.md) - TLS distribution encryption
- **Livebooks**: `livebooks/domains/platform_administration/` - cluster management
- **Academy**: Distributed Erlang and cluster coordination topics

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
