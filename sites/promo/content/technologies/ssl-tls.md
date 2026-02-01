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

SSL/TLS provides the transport layer encryption for all Prismatic Platform communications. Every HTTP connection, WebSocket, database connection, and inter-node cluster communication is encrypted using TLS 1.3, ensuring data confidentiality and integrity across all network boundaries.

The Prismatic Platform's TLS implementation leverages Erlang's built-in SSL module, which provides native support for TLS 1.3 with modern cipher suites, certificate verification, and hostname checking. On Fly.io, the platform benefits from automatic TLS certificate provisioning and renewal through Fly's built-in certificate management.

The platform's EASM (External Attack Surface Management) module actively monitors TLS configurations of target domains, checking certificate validity, cipher suite strength, protocol versions, and certificate chain completeness as part of its security rating calculations.

## Key Features

- **TLS 1.3**: Latest protocol version with improved security and performance
- **Certificate Management**: Automatic provisioning and renewal on Fly.io
- **Modern Cipher Suites**: AEAD ciphers (AES-GCM, ChaCha20-Poly1305)
- **Certificate Pinning**: Pin specific certificates for high-security connections
- **OCSP Stapling**: Online Certificate Status Protocol for revocation checking
- **Mutual TLS**: Client certificate authentication for inter-service communication

## Platform Integration

TLS secures all platform communications.

```elixir
# TLS configuration for database connections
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

# TLS for inter-node distribution
config :kernel,
  inet_dist_use_interface: {0, 0, 0, 0},
  inet_dist_listen_min: 9100,
  inet_dist_listen_max: 9155
```

## Configuration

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
```

## Related Technologies

- [JOSE](@/technologies/jose.md) - Application-layer token security
- [Argon2](@/technologies/argon2.md) - Credential protection
- [Nginx](@/technologies/nginx.md) - TLS termination proxy
- [Fly.io](@/technologies/flyio.md) - Automatic TLS certificates

## Related Apps

- All Prismatic Platform network communications use TLS
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - TLS assessment scanning
