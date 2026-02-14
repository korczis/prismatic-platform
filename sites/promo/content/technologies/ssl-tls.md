+++
title = "SSL/TLS"
weight = 82
[extra]
category = "security"
description = "Transport Layer Security protocol for encrypted communications between clients and servers"
url = "https://www.erlang.org/doc/man/ssl.html"
version = "TLS 1.3"
icon = "ssl"
color = "green"
+++

## Overview

SSL/[TLS](@/glossary/tls.md) provides the transport layer encryption for all Prismatic Platform communications. Every HTTP connection, [WebSocket](@/glossary/websocket.md), database connection, and inter-node cluster communication is encrypted using TLS 1.3, ensuring data confidentiality and integrity across all network boundaries.

The Prismatic Platform's TLS implementation leverages Erlang's built-in `:ssl` module, which provides native support for TLS 1.3 with modern cipher suites, certificate verification, and hostname checking. On [Fly.io](@/technologies/flyio.md), the platform benefits from automatic TLS certificate provisioning and renewal through Fly's built-in certificate management, eliminating manual certificate lifecycle operations.

The platform's [EASM](@/apps/prismatic-perimeter.md) (External [Attack Surface](@/glossary/attack-surface.md) Management) module actively monitors TLS configurations of target domains, checking certificate validity, cipher suite strength, [protocol](@/glossary/protocol.md) versions, and certificate chain completeness as part of its [security rating](@/glossary/security-rating.md) calculations. A domain with an expired certificate or weak cipher suite receives a lower security grade.

## Key Features

- **TLS 1.3**: Latest protocol version with improved security (fewer round trips) and performance (0-RTT resumption)
- **Certificate Management**: Automatic provisioning and renewal on Fly.io via Let's Encrypt integration
- **Modern Cipher Suites**: AEAD ciphers only -- AES-256-GCM and ChaCha20-Poly1305 for maximum security
- **Certificate Pinning**: Pin specific certificates for high-security internal connections
- **OCSP Stapling**: Online Certificate Status Protocol for efficient revocation checking without CA round-trips
- **Mutual TLS**: Client certificate authentication for inter-service communication in the cluster
- **Erlang Native**: Zero external dependencies -- TLS is handled entirely by the [BEAM](@/glossary/beam.md)'s `:ssl` application

## Platform Integration

TLS secures all platform communications -- database connections, HTTP endpoints, and inter-node distribution.

```elixir
# TLS configuration for PostgreSQL database connections
config :prismatic, PrismaticStorage.Repo,
  ssl: true,
  ssl_opts: [
    verify: :verify_peer,
    cacertfile: CAStore.file_path(),
    server_name_indication: ~c"db.prismatic.fly.dev",
    versions: [:"tlsv1.3", :"tlsv1.2"],
    customize_hostname_check: [
      match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
    ]
  ]
```

The Perimeter EASM module scans target domains for TLS configuration quality as part of the security rating:

```elixir
defmodule PrismaticPerimeter.Scanners.TLS do
  @doc "Assess TLS configuration quality for a target domain"
  def scan(domain) do
    with {:ok, socket} <- :ssl.connect(~c"#{domain}", 443, tls_opts(), 10_000),
         {:ok, cert} <- :ssl.peercert(socket),
         {:ok, info} <- :ssl.connection_information(socket) do

      protocol = Keyword.get(info, :protocol)
      cipher = Keyword.get(info, :selected_cipher_suite)
      expiry = extract_expiry(cert)

      :ssl.close(socket)

      {:ok, %{
        protocol: protocol,
        cipher_suite: cipher,
        certificate_expiry: expiry,
        days_until_expiry: Date.diff(expiry, Date.utc_today()),
        grade: calculate_grade(protocol, cipher, expiry)
      }}
    else
      {:error, reason} -> {:error, {:tls_scan_failed, reason}}
    end
  end

  defp calculate_grade(:"tlsv1.3", _cipher, expiry) do
    if Date.diff(expiry, Date.utc_today()) > 30, do: :A, else: :B
  end

  defp calculate_grade(:"tlsv1.2", _cipher, expiry) do
    if Date.diff(expiry, Date.utc_today()) > 30, do: :B, else: :C
  end

  defp calculate_grade(_, _, _), do: :F

  defp tls_opts do
    [verify: :verify_peer, cacerts: :public_key.cacerts_get(), depth: 4]
  end
end
```

## Configuration

The [Phoenix](@/glossary/phoenix.md) endpoint TLS configuration and inter-node distribution encryption are both configured through standard [Elixir](@/glossary/elixir.md) config files.

```elixir
# Phoenix endpoint TLS configuration
config :prismatic_web, PrismaticWeb.Endpoint,
  https: [
    port: 443,
    cipher_suite: :strong,
    versions: [:"tlsv1.3"],
    certfile: "priv/cert/selfsigned.pem",
    keyfile: "priv/cert/selfsigned_key.pem"
  ]

# TLS for inter-node Distributed Erlang
config :kernel,
  inet_dist_use_interface: {0, 0, 0, 0},
  inet_dist_listen_min: 9100,
  inet_dist_listen_max: 9155
```

## Best Practices

- **Enforce TLS 1.3 where possible** -- fall back to TLS 1.2 only for legacy database connections that do not support 1.3
- **Always verify peer certificates** -- set `verify: :verify_peer` on all outbound connections to prevent MITM attacks
- **Use `CAStore` for CA certificates** -- the [Hex](@/glossary/hex.md) package bundles Mozilla's trusted CA list and stays current automatically
- **Monitor certificate expiry** -- the Perimeter scanner tracks internal certificate expiry dates alongside external targets
- **Enable HSTS** -- set `Strict-Transport-Security` headers via [Nginx](@/technologies/nginx.md) to prevent protocol downgrade attacks
- **Rotate credentials regularly** -- mutual TLS client certificates should have short lifespans and be rotated automatically

## Related Technologies

- [JOSE](@/technologies/jose.md) - Application-layer [JWT](@/glossary/jwt.md) token security complementing transport-layer TLS
- [Argon2](@/technologies/argon2.md) - Credential protection at rest
- [Nginx](@/technologies/nginx.md) - TLS termination at the reverse proxy layer
- [Fly.io](@/technologies/flyio.md) - Automatic TLS certificate provisioning in production

## Related Apps

- All Prismatic Platform network communications use TLS
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - TLS assessment scanning for external domains
- [prismatic_web](@/apps/prismatic-web.md) - HTTPS endpoint serving all dashboards
