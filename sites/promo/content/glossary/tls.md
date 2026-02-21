+++
title = "TLS"
weight = 44
[extra]
category = "security"
description = "Transport Layer Security protocol encrypting data in transit between client and server"
related_terms = ["encryption-at-rest", "oauth2", "jwt", "easm", "attack-surface", "api-gateway"]
+++

## Definition

Transport Layer Security (TLS) is a cryptographic protocol that provides privacy, data integrity, and authentication between communicating applications over a network. Operating at the transport layer (between TCP and application protocols like HTTP), TLS encrypts data in transit so that eavesdroppers see only ciphertext, authenticates the server (and optionally the client) via X.509 certificates, and ensures message integrity through cryptographic message authentication codes (MACs). TLS is the successor to SSL (Secure Sockets Layer) and is the foundation of HTTPS, securing virtually all modern web communication.

TLS 1.3, ratified as RFC 8446 in August 2018, represents a significant evolution of the protocol. It eliminates support for insecure cipher suites, reduces the handshake from two round trips to one (and zero for resumed connections via 0-RTT), removes vulnerable features like renegotiation and compression, and mandates forward secrecy for all cipher suites. These improvements make TLS 1.3 both faster and more secure than its predecessors, and it is the recommended minimum version for modern deployments.

In the context of security platforms performing External Attack Surface Management ([EASM](@/glossary/easm.md)), TLS configuration analysis is a critical assessment dimension. Weak TLS configurations -- outdated protocol versions, insecure cipher suites, expired certificates, missing certificate transparency logs -- are among the most common and most impactful vulnerabilities discovered during attack surface assessments. A platform's TLS posture directly affects its security rating and compliance standing.

## TLS 1.3 Protocol

TLS 1.3 simplifies the protocol significantly compared to TLS 1.2, removing entire categories of vulnerabilities by eliminating legacy features:

| Feature | TLS 1.2 | TLS 1.3 | Security Impact |
|---------|---------|---------|-----------------|
| **Handshake round trips** | 2 RTT | 1 RTT (0-RTT resumption) | Reduced latency |
| **Key exchange** | RSA, DHE, ECDHE | ECDHE, DHE only | Mandatory forward secrecy |
| **Cipher suites** | 37+ options | 5 options | Eliminated weak algorithms |
| **Compression** | Supported | Removed | Prevents CRIME/BREACH attacks |
| **Renegotiation** | Supported | Removed | Prevents renegotiation attacks |
| **Record padding** | Not available | Supported | Traffic analysis resistance |
| **0-RTT resumption** | Not available | Supported | Fast reconnection |

### TLS 1.3 Cipher Suites

TLS 1.3 supports only five cipher suites, all providing authenticated encryption with associated data (AEAD):

| Cipher Suite | Key Exchange | Encryption | Hash | Status |
|-------------|-------------|------------|------|--------|
| `TLS_AES_256_GCM_SHA384` | ECDHE/DHE | AES-256-GCM | SHA-384 | Recommended |
| `TLS_AES_128_GCM_SHA256` | ECDHE/DHE | AES-128-GCM | SHA-256 | Recommended |
| `TLS_CHACHA20_POLY1305_SHA256` | ECDHE/DHE | ChaCha20-Poly1305 | SHA-256 | Recommended (mobile) |
| `TLS_AES_128_CCM_SHA256` | ECDHE/DHE | AES-128-CCM | SHA-256 | Optional |
| `TLS_AES_128_CCM_8_SHA256` | ECDHE/DHE | AES-128-CCM-8 | SHA-256 | IoT only |

## TLS Handshake

The TLS 1.3 handshake establishes a secure connection in a single round trip:

```
Client                                           Server

ClientHello
  + key_share
  + signature_algorithms
  + supported_versions    -------->
                                              ServerHello
                                              + key_share
                                    {EncryptedExtensions}
                                    {CertificateRequest*}
                                           {Certificate}
                                     {CertificateVerify}
                          <--------           {Finished}
{Certificate*}
{CertificateVerify*}
{Finished}                -------->
[Application Data]        <------->   [Application Data]
```

The key improvement over TLS 1.2 is that encrypted application data can begin flowing after just one round trip. The server's Certificate and CertificateVerify messages are encrypted (shown in `{}`), unlike TLS 1.2 where the server certificate was sent in plaintext, enabling passive observers to identify the server.

## Certificate Management

X.509 certificates are the trust anchors of TLS, binding a public key to a domain identity. Certificate management involves issuance, validation, renewal, and revocation:

| Aspect | Description | Best Practice |
|--------|-------------|---------------|
| **Issuance** | Obtaining a certificate from a Certificate Authority (CA) | Use ACME protocol (Let's Encrypt) for automation |
| **Validation** | Certificate chain verification against trusted CA roots | Validate full chain, check revocation (OCSP) |
| **Renewal** | Replacing certificates before expiration | Automate with 30-day pre-expiration renewal |
| **Revocation** | Invalidating compromised certificates | OCSP stapling preferred over CRL |
| **Transparency** | Public logging of issued certificates | Monitor CT logs for unauthorized issuance |
| **Key rotation** | Periodic replacement of private keys | Rotate with each renewal cycle |

```elixir
# TLS configuration for Phoenix endpoint
# config/prod.exs
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: "prismatic-prod.fly.dev", port: 443],
  https: [
    port: 4001,
    cipher_suite: :strong,
    versions: [:"tlsv1.3", :"tlsv1.2"],
    certfile: System.get_env("TLS_CERT_PATH"),
    keyfile: System.get_env("TLS_KEY_PATH"),
    cacertfile: System.get_env("TLS_CA_PATH"),
    # HSTS header
    transport_options: [
      socket_opts: [:inet6]
    ]
  ],
  force_ssl: [
    hsts: true,
    rewrite_on: [:x_forwarded_proto]
  ]
```

## HTTPS Enforcement

HTTPS (HTTP over TLS) is the standard mechanism for securing web traffic. Proper HTTPS enforcement requires several complementary measures:

| Mechanism | Purpose | Implementation |
|-----------|---------|----------------|
| **HTTP-to-HTTPS redirect** | Force all traffic to encrypted channel | 301 redirect on port 80 |
| **HSTS** | Prevent protocol downgrade attacks | `Strict-Transport-Security` header |
| **HSTS Preload** | Browser-level HTTPS enforcement | Submit to HSTS preload list |
| **HPKP** (deprecated) | Certificate pinning | Replaced by Certificate Transparency |
| **Certificate Transparency** | Public audit of certificate issuance | CT log monitoring |
| **OCSP Stapling** | Efficient certificate revocation checking | Server-side OCSP response caching |

HTTP Strict Transport Security (HSTS) is particularly important because it instructs browsers to always use HTTPS for the domain, even if the user types `http://` or follows an HTTP link. The `max-age` directive specifies how long the browser should remember this preference, and `includeSubDomains` extends the policy to all subdomains.

```
Strict-Transport-Security: max-age=63072000; includeSubDomains; preload
```

## Context in Prismatic

The Prismatic Platform enforces TLS across all external communication paths. Production deployments on [Fly.io](@/glossary/fly-io.md) terminate TLS at the edge with automatic certificate management via Let's Encrypt. The platform's Phoenix endpoints are configured with `force_ssl: true`, redirecting all HTTP requests to HTTPS and setting HSTS headers with a two-year max-age.

Internally, the platform uses TLS for inter-service communication when services are distributed across nodes. The Erlang/OTP distribution protocol can be configured with TLS for cluster communication, ensuring that BEAM-level messages between nodes are encrypted in transit.

The Prismatic Perimeter [EASM](@/glossary/easm.md) module actively assesses TLS configurations of discovered [attack surface](@/glossary/attack-surface.md) assets, factoring certificate validity, protocol versions, cipher suite strength, and certificate transparency compliance into security ratings. The assessment engine checks:

| Check | Weight | Finding Examples |
|-------|--------|------------------|
| **Protocol version** | High | TLS 1.0/1.1 present (critical), TLS 1.3 missing (warning) |
| **Certificate validity** | Critical | Expired certificate, wrong hostname, self-signed |
| **Certificate chain** | High | Incomplete chain, untrusted CA, missing intermediates |
| **Cipher suite strength** | High | RC4, DES, export-grade ciphers (critical) |
| **Forward secrecy** | Medium | Non-ECDHE key exchange (warning) |
| **HSTS configuration** | Medium | Missing HSTS, short max-age, missing preload |
| **Certificate transparency** | Low | Missing CT logs (informational) |
| **OCSP stapling** | Low | Missing OCSP staple (informational) |

Weak or expired TLS is flagged as a critical finding in compliance assessments for both [NIS2 Directive](https://eur-lex.europa.eu/eli/dir/2022/2555) and ZKB 264/2025 frameworks, which mandate encryption of data in transit for all network-accessible services.

## TLS in the Elixir/OTP Ecosystem

The BEAM virtual machine provides TLS support through the Erlang `:ssl` application, which wraps OpenSSL (or LibreSSL on some platforms). Phoenix applications configure TLS at the endpoint level, and the Erlang runtime handles all cryptographic operations:

```elixir
# Custom TLS verification for API clients
defmodule PrismaticPerimeter.TLSChecker do
  @doc "Assess TLS configuration of a target host"
  @spec check_tls(String.t(), pos_integer()) ::
    {:ok, tls_assessment()} | {:error, term()}
  def check_tls(hostname, port \\ 443) do
    ssl_opts = [
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      depth: 4,
      server_name_indication: String.to_charlist(hostname),
      customize_hostname_check: [
        match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
      ]
    ]

    case :ssl.connect(String.to_charlist(hostname), port, ssl_opts, 10_000) do
      {:ok, socket} ->
        assessment = %{
          protocol: :ssl.protocol_info(socket) |> extract_version(),
          cipher_suite: :ssl.connection_information(socket, [:selected_cipher_suite]),
          certificate: :ssl.peercert(socket) |> analyze_certificate(),
          chain_valid: true
        }
        :ssl.close(socket)
        {:ok, assessment}

      {:error, reason} ->
        {:error, {:connection_failed, reason}}
    end
  end
end
```

## Common TLS Misconfigurations

| Misconfiguration | Risk | Detection | Remediation |
|-----------------|------|-----------|-------------|
| **Legacy protocol support** | Downgrade attacks (POODLE, BEAST) | Protocol version scan | Disable TLS 1.0/1.1 |
| **Weak cipher suites** | Cryptographic attacks (SWEET32, LUCKY13) | Cipher enumeration | Restrict to TLS 1.3 suites |
| **Expired certificates** | Trust failure, user warnings | Certificate expiry check | Automated renewal (ACME) |
| **Self-signed certificates** | No third-party trust validation | CA chain verification | Use public CA (Let's Encrypt) |
| **Incomplete certificate chain** | Intermittent trust failures | Chain validation | Include all intermediate certificates |
| **Missing HSTS** | Protocol downgrade risk | Header inspection | Add HSTS with preload |
| **Wildcard certificate overuse** | Expanded blast radius | Certificate scope analysis | Scoped certificates per service |
| **No OCSP stapling** | Revocation check latency | OCSP configuration check | Enable OCSP stapling |

## Related Terms

- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Complementary protection for stored data
- [EASM](@/glossary/easm.md) - External attack surface management assessing TLS configurations
- [Attack Surface](@/glossary/attack-surface.md) - TLS posture as a key component of exposed surface
- [JWT](@/glossary/jwt.md) - Tokens that must be transported over TLS
- [OAuth2](@/glossary/oauth2.md) - Authorization protocol requiring TLS for secure token exchange
- [API Gateway](@/glossary/api-gateway.md) - TLS termination point for API traffic
- [Shodan](@/glossary/shodan.md) - Discovers exposed services including TLS configurations
- [Censys](@/glossary/censys.md) - Certificate transparency and TLS scanning platform
- [Risk Score](@/glossary/risk-score.md) - TLS findings weighted in overall risk calculations
- [Observability](@/glossary/observability.md) - Monitoring TLS certificate expiry and handshake errors

## See Also

- [Architecture](@/architecture/_index.md) - Network security architecture
- [Apps](@/apps/_index.md) - Prismatic Web and API TLS configuration
- [Technologies](@/technologies/_index.md) - Erlang :ssl and Phoenix HTTPS

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)