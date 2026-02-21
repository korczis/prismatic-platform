+++
title = "Encryption at Rest"
weight = 45
[extra]
category = "security"
description = "Protecting stored data by encrypting it on disk so unauthorized access yields only ciphertext"
related_terms = ["tls", "postgresql", "rbac", "jwt", "easm", "plug"]
+++

## Definition

Encryption at rest is the practice of protecting stored data by encrypting it before writing to persistent storage -- databases, file systems, backups, and archives. When properly implemented, even if an attacker gains physical access to storage media, database files, or backup tapes, they obtain only ciphertext that is computationally infeasible to decrypt without the corresponding encryption keys. This protection layer is distinct from and complementary to [TLS](@/glossary/tls.md) (encryption in transit), which protects data as it moves across networks.

Encryption at rest operates transparently to application logic in most implementations: the application reads and writes plaintext data, while the encryption and decryption operations occur at a layer below -- the database engine, file system driver, or application middleware. This transparency is critical for adoption because it means that existing business logic does not need modification to benefit from encryption protection.

The practice is a fundamental security control required by virtually every modern compliance framework. GDPR mandates "appropriate technical measures" for personal data protection (Article 32), NIS2 requires "encryption" as a cybersecurity risk-management measure (Article 21), ISO 27001 specifies cryptographic controls (Annex A.10), and SOC 2 Trust Services Criteria require encryption for data at rest. For platforms handling sensitive intelligence data, encryption at rest is not optional -- it is a baseline requirement.

## Encryption Algorithms

The choice of encryption algorithm determines the security strength, performance characteristics, and operational complexity of an encryption-at-rest implementation:

| Algorithm | Type | Key Size | Mode | Performance | Status |
|-----------|------|----------|------|-------------|--------|
| **AES-256-GCM** | Symmetric block cipher | 256-bit | AEAD | High (hardware-accelerated) | Recommended |
| **AES-256-CBC** | Symmetric block cipher | 256-bit | Block | High | Acceptable (legacy) |
| **AES-128-GCM** | Symmetric block cipher | 128-bit | AEAD | Very high | Acceptable |
| **ChaCha20-Poly1305** | Symmetric stream cipher | 256-bit | AEAD | High (no AES-NI needed) | Recommended (mobile/ARM) |
| **XChaCha20-Poly1305** | Symmetric stream cipher | 256-bit | AEAD | High | Recommended (extended nonce) |

AES-256-GCM (Galois/Counter Mode) is the industry standard for encryption at rest. GCM is an Authenticated Encryption with Associated Data (AEAD) mode, meaning it provides both confidentiality (the data is encrypted) and integrity (any tampering is detected). Unlike CBC mode, GCM does not require separate integrity verification and is resistant to padding oracle attacks.

Modern processors include AES-NI (Advanced Encryption Standard New Instructions) hardware acceleration, making AES-GCM operations effectively free from a performance perspective. On systems without AES-NI (some ARM processors, older hardware), ChaCha20-Poly1305 provides equivalent security with better software-only performance.

## Key Management

Key management is widely considered the most challenging aspect of encryption at rest. The encryption algorithm may be unbreakable, but if the keys are poorly managed, the entire scheme collapses:

| Concern | Description | Best Practice |
|---------|-------------|---------------|
| **Key generation** | Keys must be cryptographically random | Use OS CSPRNG (`/dev/urandom`, `:crypto.strong_rand_bytes/1`) |
| **Key storage** | Keys must be stored separately from encrypted data | Hardware Security Module (HSM) or dedicated key vault |
| **Key hierarchy** | Multiple layers prevent single-key compromise | Data Encryption Key (DEK) wrapped by Key Encryption Key (KEK) |
| **Key rotation** | Periodic key replacement limits exposure | Rotate KEK quarterly, re-encrypt DEKs automatically |
| **Key backup** | Recovery must be possible without compromising security | Encrypted key escrow with split knowledge |
| **Key destruction** | Retired keys must be securely destroyed | Cryptographic erasure, verified destruction |

### Key Hierarchy Architecture

A properly designed key management system uses a hierarchical structure:

```
Root Key (HSM / Hardware-Protected)
    |
    +-- Key Encryption Key (KEK) [per environment]
            |
            +-- Data Encryption Key (DEK) [per table/field]
            |       |
            |       +-- Encrypted Data (ciphertext)
            |
            +-- Data Encryption Key (DEK) [per table/field]
                    |
                    +-- Encrypted Data (ciphertext)
```

The root key never leaves the HSM. The KEK encrypts the DEKs, and the DEKs encrypt the actual data. This hierarchy means that key rotation at the KEK level only requires re-encrypting the DEKs (small), not re-encrypting all data (potentially massive).

## Encryption Levels

Encryption at rest can be implemented at multiple levels, each with different trade-offs:

| Level | Granularity | Performance Impact | Key Management Complexity | Protection Scope |
|-------|-------------|-------------------|--------------------------|-----------------|
| **Full Disk Encryption** | Entire disk/volume | Minimal (hardware) | Low | Physical theft, decommissioned drives |
| **File System Encryption** | Per-file or per-directory | Low | Medium | Unauthorized file access |
| **Database-Level (TDE)** | Entire database | Low | Medium | Database file theft, backup theft |
| **Table-Level** | Per-table | Low-medium | Medium-high | Per-table access control |
| **Column/Field-Level** | Per-column or per-field | Medium | High | Fine-grained data protection |
| **Application-Level** | Per-value | Variable | Highest | Maximum control, searchable encryption |

For platforms handling mixed-sensitivity data, the recommended approach is layered encryption: full disk encryption as a baseline, database-level TDE for defense in depth, and field-level encryption for the most sensitive data (PII, credentials, API keys, OSINT intelligence).

## Elixir Libraries for Encryption

The Elixir ecosystem provides several libraries for implementing encryption at rest:

| Library | Purpose | Approach | Prismatic Usage |
|---------|---------|----------|-----------------|
| **Cloak** | Ecto field encryption | Transparent encryption/decryption on schema fields | Primary encryption library |
| **Cloak.Ecto** | Cloak + Ecto integration | Custom Ecto types that auto-encrypt/decrypt | Field-level encryption for PII |
| **ExCrypto** | Low-level crypto wrapper | Erlang `:crypto` with Elixir ergonomics | Custom encryption operations |
| **Vault** | HashiCorp Vault client | External key management and transit encryption | Production key management |

```elixir
# Cloak configuration for field-level encryption
# config/config.exs
config :prismatic, Prismatic.Vault,
  ciphers: [
    default: {
      Cloak.Ciphers.AES.GCM,
      tag: "AES.GCM.V1",
      key: Base.decode64!(System.get_env("CLOAK_KEY")),
      iv_length: 12
    }
  ]

# Encrypted Ecto schema
defmodule Prismatic.Credentials.APIKey do
  use Ecto.Schema

  schema "api_keys" do
    field :provider, :string
    field :key_value, Prismatic.Encrypted.Binary    # Encrypted at rest
    field :key_hash, Cloak.Ecto.SHA256              # Searchable hash
    field :last_used_at, :utc_datetime_usec
    field :expires_at, :utc_datetime_usec

    belongs_to :user, Prismatic.Accounts.User
    timestamps(type: :utc_datetime_usec)
  end
end

# Custom encrypted type
defmodule Prismatic.Encrypted.Binary do
  use Cloak.Ecto.Binary, vault: Prismatic.Vault
end
```

## Context in Prismatic

The Prismatic Platform implements encryption at rest across multiple data categories, with each category receiving an appropriate encryption level based on sensitivity:

| Data Category | Sensitivity | Encryption Level | Algorithm | Key Rotation |
|--------------|-------------|-----------------|-----------|-------------|
| **User credentials** | Critical | Field-level (Cloak) | AES-256-GCM | 90 days |
| **API keys** | Critical | Field-level (Cloak) | AES-256-GCM | 90 days |
| **OSINT intelligence** | High | Field-level (Cloak) | AES-256-GCM | 180 days |
| **PII (names, emails)** | High | Field-level (Cloak) | AES-256-GCM | 180 days |
| **Session data** | Medium | Database TDE | AES-256 | 365 days |
| **Audit logs** | Medium | Database TDE | AES-256 | 365 days |
| **Configuration** | Low | Full disk encryption | Platform-provided | Platform-managed |
| **Database backups** | Critical | Backup encryption | AES-256-GCM | Per-backup key |

The platform uses [PostgreSQL](@/glossary/postgresql.md) as its primary data store, with Cloak.Ecto providing transparent field-level encryption. Encrypted fields use custom Ecto types that automatically encrypt on write and decrypt on read, making encryption invisible to business logic. Searchable encrypted fields use SHA-256 hashes stored alongside the ciphertext, enabling exact-match lookups without decryption.

For the Prismatic Perimeter [EASM](@/glossary/easm.md) module, discovered asset data containing IP addresses, hostnames, and service banners is encrypted at the field level before storage. This protects sensitive reconnaissance data from unauthorized access, even by database administrators who have access to the underlying PostgreSQL instance.

```elixir
# Searchable encrypted field pattern
defmodule Prismatic.Accounts.User do
  use Ecto.Schema

  schema "users" do
    field :email, Prismatic.Encrypted.Binary         # Encrypted value
    field :email_hash, Cloak.Ecto.SHA256             # Searchable hash
    field :name, Prismatic.Encrypted.Binary           # Encrypted value
    field :roles, {:array, :string}                   # Not encrypted (needed for queries)
    field :provider, :string                          # Not encrypted (non-sensitive)

    timestamps(type: :utc_datetime_usec)
  end

  @doc "Find user by email using hash lookup (no decryption needed)"
  def get_by_email(email) do
    email_hash = Cloak.Ecto.SHA256.hash(email)

    from(u in __MODULE__, where: u.email_hash == ^email_hash)
    |> Repo.one()
  end
end
```

## Compliance Requirements

Encryption at rest is mandated or strongly recommended by all major compliance frameworks relevant to the Prismatic Platform:

| Framework | Requirement | Article/Section | Enforcement |
|-----------|-------------|-----------------|-------------|
| **GDPR** | "Appropriate technical measures" including encryption | Article 32(1)(a) | Mandatory for personal data |
| **NIS2** | "Policies on the use of cryptography and encryption" | Article 21(2)(h) | Mandatory for essential entities |
| **ZKB 264/2025** | Data protection through cryptographic controls | Section 4.3 | Mandatory for Czech critical infrastructure |
| **ISO 27001** | Cryptographic controls policy and key management | A.10.1.1, A.10.1.2 | Required for certification |
| **SOC 2** | Encryption of sensitive information at rest | CC6.1, CC6.7 | Required for Type II report |
| **PCI DSS** | Encrypt stored cardholder data | Requirement 3 | Mandatory for payment data |

The Prismatic Perimeter EASM module assesses whether discovered assets implement encryption at rest as part of compliance scoring. Assets without encryption at rest receive significant penalty deductions in NIS2 and ZKB compliance assessments.

## Performance Considerations

| Factor | Impact | Mitigation |
|--------|--------|------------|
| **Encryption overhead** | 1-5% CPU for AES-GCM with AES-NI | Hardware acceleration (AES-NI) |
| **Key lookup latency** | Microseconds per field for cached DEKs | ETS-cached DEK lookup |
| **Searchability loss** | Encrypted fields cannot be indexed or queried | Hash columns for exact match |
| **Sorting limitation** | Encrypted fields cannot be sorted | Maintain plaintext sort columns for non-sensitive data |
| **Range query loss** | Encrypted fields defeat range indexes | Order-preserving encryption (OPE) for specific cases |
| **Backup size** | Encrypted data may be slightly larger (IV + tag) | Negligible for GCM (28 bytes per field) |

## Related Terms

- [TLS](@/glossary/tls.md) - Complementary encryption for data in transit
- [PostgreSQL](@/glossary/postgresql.md) - Primary data store implementing column-level encryption
- [RBAC](@/glossary/rbac.md) - Access control complementing encryption for defense in depth
- [JWT](@/glossary/jwt.md) - Token storage requires encryption of signing keys at rest
- [EASM](@/glossary/easm.md) - Assesses encryption at rest in compliance scoring
- [API Gateway](@/glossary/api-gateway.md) - Protects encrypted data endpoints
- [Plug](@/glossary/plug.md) - Middleware handling encryption context in request pipeline
- [Observability](@/glossary/observability.md) - Monitoring encryption key rotation and failures
- [Risk Score](@/glossary/risk-score.md) - Missing encryption at rest impacts risk calculations
- [Ecto](@/glossary/ecto.md) - ORM integration through Cloak.Ecto for transparent encryption

## See Also

- [Architecture](@/architecture/_index.md) - Storage security architecture
- [Apps](@/apps/_index.md) - Prismatic storage applications
- [Technologies](@/technologies/_index.md) - Cloak, ExCrypto, and cryptographic libraries

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)