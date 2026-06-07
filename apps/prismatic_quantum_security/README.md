# Prismatic Quantum Security — Postkvantová kryptografická základna

## Manažerské shrnutí

`prismatic_quantum_security` poskytuje postkvantové (post-quantum) kryptografické primitivy pro platformu Prismatic — algoritmy schválené NIST, které jsou odolné vůči útokům kvantových počítačů (Shorův algoritmus). Aplikace tvoří 14. vrstvu Trinity Gate validačního systému a podporuje jak kompilaci ze zdroje (Rust NIFs přes Rustler), tak režim s předkompilovanými binárkami pro rychlé nasazení.

### Podporované algoritmy

**Key Exchange (KEM):**
- CRYSTALS-Kyber-512 (NIST Level I, 128-bit kvantová odolnost)
- CRYSTALS-Kyber-768 (NIST Level III, 192-bit)
- CRYSTALS-Kyber-1024 (NIST Level V, 256-bit)

**Digitální podpisy:**
- CRYSTALS-Dilithium-2/3/5 (standardní podpisy, NIST Level I/III/V)
- FALCON-512 / FALCON-1024 (kompaktní podpisy)
- SPHINCS+-SHA2-128s / SPHINCS+-SHA2-256s (hash-based, stateless)

### Klíčové schopnosti

- **Key lifecycle management** — generování, rotace, bezpečné mazání klíčů (`KeyManager`)
- **Session vault** — bezpečné in-memory uložení session klíčů (`SessionVault`)
- **Algorithm registry** — runtime registrace a discovery algoritmů
- **Trinity Gate Layer 14** — kvantová kryptografická validace s multi-phase proof aggregator
- **Algorithm health** — runtime monitoring zdraví algoritmů přes GenServer

### Bezpečnostní záruky

Quantum-safe (odolnost proti Shor's algorithm), NIST-approved (FIPS 203 ML-KEM Kyber, FIPS 204 ML-DSA Dilithium), forward secrecy (perfect forward secrecy v KEM), side-channel resistance (timing-constant implementace), memory safety (Rust s automatickou nulifikací klíčů).

### Výkonové cíle (p95)

Kyber-768 keygen < 100 ms, encaps/decaps < 50 ms, Dilithium-3 sign < 200 ms, verify < 100 ms. Memory overhead < 50 MB/proces, CPU overhead < 5 % průměr. Test coverage vynucen na 95 % přes ExCoveralls.

### Režimy kompilace

`PRISMATIC_QUANTUM_MODE=precompiled` (default, předkompilované NIF binárky) nebo `source` (kompilace Rust NIFs přes Rustler).

---

# Prismatic Quantum Security (`prismatic_quantum_security`) - Post-Quantum Cryptographic Foundation

[![Elixir](https://img.shields.io/badge/Elixir-1.17+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-Security-red.svg)]()

## Abstract

`prismatic_quantum_security` provides Generation 21+ post-quantum cryptographic primitives for the Prismatic Platform, implementing NIST-approved algorithms resistant to quantum computer attacks. It supports CRYSTALS-Kyber for key exchange, CRYSTALS-Dilithium and FALCON for digital signatures, and SPHINCS+ for hash-based signatures. The module integrates with the Trinity Gate Layer 14 validation system and supports both source-compiled Rust NIFs and precompiled fallback modes.

---

## 1. Supported Algorithms

### Key Exchange Mechanisms (KEM)

| Algorithm | NIST Level | Quantum Resistance |
|-----------|------------|-------------------|
| CRYSTALS-Kyber-512 | Level I | 128-bit |
| CRYSTALS-Kyber-768 | Level III | 192-bit |
| CRYSTALS-Kyber-1024 | Level V | 256-bit |

### Digital Signatures

| Algorithm | NIST Level | Notes |
|-----------|------------|-------|
| CRYSTALS-Dilithium-2 | Level I | Standard signatures |
| CRYSTALS-Dilithium-3 | Level III | Standard signatures |
| CRYSTALS-Dilithium-5 | Level V | Standard signatures |
| FALCON-512 | Level I | Compact signatures |
| FALCON-1024 | Level V | Compact signatures |
| SPHINCS+-SHA2-128s | Level I | Hash-based (stateless) |
| SPHINCS+-SHA2-256s | Level V | Hash-based (stateless) |

---

## 2. Architecture & Design

### 2.1 System Composition

```
PrismaticQuantumSecurity (Facade)
  |-- Native               -- Rust NIF bindings (or precompiled fallback)
  |-- Algorithm             -- Algorithm type definitions and metadata
  |-- AlgorithmRegistry     -- Runtime algorithm registration and discovery
  |-- KeyManager            -- Key lifecycle: generation, rotation, destruction
  |-- SessionVault          -- Secure session key storage
  |-- TrinityGate/
  |   |-- Layer14           -- Quantum cryptographic validation
  |   |-- Layer14Report     -- Validation report structure
  |   |-- ProofAggregator   -- Multi-phase proof aggregation
  |   |-- ValidationProtocol -- Validation protocol definitions
  |-- Evolution/
  |   |-- AlgorithmHealth   -- Runtime algorithm health monitoring
  |-- Application           -- OTP supervisor
```

### 2.2 Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticQuantumSecurity` | Main facade -- initialize, status, self-test, Trinity Gate |
| `PrismaticQuantumSecurity.Native` | Rust NIF bindings for cryptographic operations |
| `PrismaticQuantumSecurity.KeyManager` | Key generation, rotation, and secure destruction |
| `PrismaticQuantumSecurity.SessionVault` | Secure in-memory session key storage |
| `PrismaticQuantumSecurity.AlgorithmRegistry` | Runtime algorithm discovery and registration |
| `PrismaticQuantumSecurity.TrinityGate.Layer14` | Layer 14 quantum cryptographic validation |
| `PrismaticQuantumSecurity.Evolution.AlgorithmHealth` | Algorithm health monitoring GenServer |

### 2.3 Compilation Modes

| Mode | Env Var | Description |
|------|---------|-------------|
| `precompiled` (default) | `PRISMATIC_QUANTUM_MODE=precompiled` | Uses precompiled NIF binaries |
| `source` | `PRISMATIC_QUANTUM_MODE=source` | Compiles Rust NIFs from source via Rustler |

---

## 3. Usage

### 3.1 Initialization

```elixir
# Initialize with default settings
{:ok, :initialized} = PrismaticQuantumSecurity.initialize()

# Initialize with high security
{:ok, :initialized} = PrismaticQuantumSecurity.initialize(
  security_level: :high,
  performance_monitoring: true
)
```

### 3.2 Key Exchange (KEM)

```elixir
# Generate post-quantum key exchange keypair
{:ok, {public_key, private_key}} = PrismaticQuantumSecurity.generate_kex_keypair(:kyber_768)

# Encapsulate (sender side)
{:ok, {shared_secret, ciphertext}} = PrismaticQuantumSecurity.encapsulate(public_key)

# Decapsulate (receiver side)
{:ok, shared_secret} = PrismaticQuantumSecurity.decapsulate(private_key, ciphertext)
```

### 3.3 Digital Signatures

```elixir
# Generate signature keypair
{:ok, {sig_public, sig_private}} = PrismaticQuantumSecurity.generate_sig_keypair(:dilithium_3)

# Sign a message
{:ok, signature} = PrismaticQuantumSecurity.sign("message content", sig_private)

# Verify signature
:ok = PrismaticQuantumSecurity.verify("message content", signature, sig_public)
```

### 3.4 Health & Diagnostics

```elixir
# System status
status = PrismaticQuantumSecurity.status()
# => %{mode: :precompiled, security_level: :standard, health: :healthy, ...}

# Self-test
{:ok, %{tests_passed: 5, duration_ms: 850}} = PrismaticQuantumSecurity.self_test()

# Trinity Gate Layer 14 validation
{:ok, report} = PrismaticQuantumSecurity.trinity_gate_validate()
status = PrismaticQuantumSecurity.trinity_gate_status()
# => :passed | :failed | :degraded | :idle
```

---

## 4. Performance Characteristics

| Operation | Target (p95) |
|-----------|-------------|
| Kyber-768 keygen | < 100ms |
| Kyber-768 encaps/decaps | < 50ms |
| Dilithium-3 keygen | < 100ms |
| Dilithium-3 sign | < 200ms |
| Dilithium-3 verify | < 100ms |
| Memory overhead | < 50MB/process |
| CPU overhead | < 5% average |

---

## 5. Platform Integration

- **[Prismatic Security (`prismatic_security`)](../prismatic_security/README.md)**: Platform-wide security coordination
- **[Prismatic Core (`prismatic_core`)](../prismatic_core/README.md)**: Core platform utilities
- **[Prismatic Auth (`prismatic_auth`)](../prismatic_auth/README.md)**: Authentication subsystem
- **[Apps Overview](../README.md)**: Full umbrella application directory

---

## 6. Dependencies

| Dependency | Purpose |
|------------|---------|
| `prismatic_core` (umbrella) | Core platform utilities |
| `telemetry` ~> 1.2 | Metrics and observability |
| `jason` ~> 1.4 | JSON encoding/decoding |
| `rustler_precompiled` ~> 0.8 | Precompiled NIF support |
| `rustler` ~> 0.34+ | Rust NIF compilation (source mode only) |

---

## 7. Testing

```bash
cd apps/prismatic_quantum_security
mix test
mix test.quantum          # Quantum-specific tests only
mix quantum.self_test     # Runtime self-test
mix bench.quantum         # Performance benchmarks
```

Test coverage enforced at 95% via ExCoveralls.

---

## 8. Security Guarantees

- **Quantum-safe**: All algorithms provide security against Shor's algorithm
- **NIST-approved**: Uses only FIPS 203 (Kyber) and FIPS 204 (Dilithium) standards
- **Forward secrecy**: Key exchange provides perfect forward secrecy
- **Side-channel resistance**: Timing-constant implementations where possible
- **Memory safety**: Rust implementation with automatic key zeroization

---

## References

- [NIST Post-Quantum Cryptography](https://csrc.nist.gov/projects/post-quantum-cryptography)
- [FIPS 203 - ML-KEM (Kyber)](https://csrc.nist.gov/pubs/fips/203/final)
- [FIPS 204 - ML-DSA (Dilithium)](https://csrc.nist.gov/pubs/fips/204/final)
- **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`native/`](./native/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticQuantumSecurity`
- `PrismaticQuantumSecurity.Algorithm`
- `PrismaticQuantumSecurity.AlgorithmRegistry`
- `PrismaticQuantumSecurity.Application`
- `PrismaticQuantumSecurity.Evolution.AlgorithmHealth`
- `PrismaticQuantumSecurity.KeyManager`
- `PrismaticQuantumSecurity.Native`
- `PrismaticQuantumSecurity.SessionVault`
- `PrismaticQuantumSecurity.TrinityGate.Layer14`
- `PrismaticQuantumSecurity.TrinityGate.Layer14Report`
- `PrismaticQuantumSecurity.TrinityGate.ProofAggregator`
- `PrismaticQuantumSecurity.TrinityGate.ValidationProtocol`
<!-- /RDME:MODULE-INDEX -->
