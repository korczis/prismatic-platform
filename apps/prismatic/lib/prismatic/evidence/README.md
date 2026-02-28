# Evidence Vault - Court-Admissible Investigation Intelligence

## Overview

The Evidence Vault system provides cryptographically-secure, tamper-proof evidence storage for investigation intelligence with court-admissible guarantees. Built on blockchain-inspired chain validation and Merkle tree proofs, it ensures complete integrity and auditability for legal proceedings.

## Architecture

### Core Components

#### 1. Vault (`Prismatic.Evidence.Vault`)

GenServer-based tamper-proof evidence storage with cryptographic chaining.

**Key Features:**
- SHA3-512 cryptographic hashing
- Blockchain-inspired immutable chain
- Multi-tier archival strategy
- ETS caching for performance
- Automatic snapshot generation

**Usage:**
```elixir
# Start vault for investigation
{:ok, vault} = Vault.start_link(investigation_id: "inv-123")

# Store evidence with automatic chaining
{:ok, entry} = Vault.store_evidence(vault, %{
  type: :document,
  content: document_data,
  source: "Czech Court Registry",
  metadata: %{acquired_at: DateTime.utc_now()}
})

# Verify chain integrity
{:ok, :valid} = Vault.verify_chain(vault)

# Create archival snapshot
{:ok, snapshot} = Vault.create_snapshot(vault)
```

#### 2. Chain Validator (`Prismatic.Evidence.ChainValidator`)

Complete chain integrity verification with tampering detection.

**Validation Guarantees:**
- Hash integrity for every entry
- Chain linkage verification
- Chronological ordering
- Sequential index validation

**Usage:**
```elixir
# Verify entire chain
case ChainValidator.verify_chain(chain) do
  {:ok, :valid} -> :ok
  {:error, {:tampering_detected, details}} -> handle_tampering(details)
end

# Generate court-ready proof
{:ok, proof} = ChainValidator.generate_proof(entry, chain)
```

#### 3. Snapshot (`Prismatic.Evidence.Snapshot`)

Periodic archival snapshots with Merkle tree proofs.

**Snapshot Features:**
- Merkle root commitment
- Complete timestamp range
- Inclusion proofs (O(log n))
- External timestamping preparation
- JSON serialization for archival

**Usage:**
```elixir
# Create snapshot
{:ok, snapshot} = Snapshot.create(investigation_id, chain)

# Generate inclusion proof for specific evidence
{:ok, proof} = Snapshot.generate_inclusion_proof(snapshot, evidence_id)

# Export for court submission
json = Snapshot.to_json(snapshot, pretty: true)
File.write!("evidence-snapshot.json", json)
```

## Cryptographic Guarantees

### Hash Chain Structure

Each evidence entry is cryptographically linked to its predecessor:

```
Entry N:   {data, hash(data + prev_hash + timestamp), prev_hash, timestamp}
Entry N+1: {data, hash(data + hash_N + timestamp), hash_N, timestamp}
```

This creates an immutable chain where any tampering breaks verification.

### Hash Algorithm

**SHA3-512** (FIPS 202 standard) for cryptographic strength:
- 512-bit hash output
- Resistant to length extension attacks
- Post-quantum security considerations
- Industry-standard for legal applications

### Merkle Tree Structure

Snapshots build complete Merkle trees for efficient verification:

```
                Root Hash
               /          \
      H(H1+H2)              H(H3+H4)
     /        \            /        \
   H1         H2         H3         H4
   |          |          |          |
Entry1    Entry2     Entry3     Entry4
```

**Benefits:**
- O(log n) inclusion proof
- Compact representation
- Tamper-evident

## Court Admissibility

### Chain of Custody

Complete provenance tracking:
- **Acquisition timestamp**: Precise evidence collection time
- **Source attribution**: Clear origin documentation
- **Cryptographic linkage**: Immutable chain relationships
- **Metadata preservation**: Complete context retention

### Integrity Verification

Multiple layers of verification:
1. **Individual entry hash**: Detects data tampering
2. **Chain linkage**: Ensures sequence integrity
3. **Merkle proof**: Proves inclusion in snapshot
4. **External timestamp**: Third-party time certification

### Documentation

Court-ready artifacts:
- **Integrity reports**: Complete validation results
- **Inclusion proofs**: Specific evidence verification
- **Snapshot exports**: Archival packages (JSON)
- **Audit trails**: Complete operation history

## Performance Characteristics

### Operations

| Operation | Complexity | Typical Latency |
|-----------|------------|-----------------|
| Store Evidence | O(1) | ~1ms (with crypto overhead) |
| Retrieve Evidence | O(1) | <1ms (ETS cache) |
| Verify Chain | O(n) | ~1ms per entry |
| Create Snapshot | O(n log n) | Depends on chain length |
| Inclusion Proof | O(log n) | <1ms |

### Memory Usage

- **Vault State**: ~1KB base + ~1KB per entry (metadata only)
- **ETS Cache**: ~1KB per cached entry
- **Snapshot (hashes only)**: ~64 bytes per entry
- **Snapshot (full data)**: Depends on evidence size

### Scalability

- **Concurrent Vaults**: Thousands (GenServer-based isolation)
- **Entries per Vault**: Millions (ETS-backed, O(1) lookup)
- **Snapshot Size**: Efficient for 100K+ entries
- **Verification Speed**: 1000+ entries/second

## Integration Patterns

### With PrismaticStorage

Evidence Vault integrates with the unified storage layer:

```elixir
# Store in persistent storage (PostgreSQL)
defmodule EvidenceStorage do
  def persist_vault_state(vault_state) do
    PrismaticStorage.put(:database, "vault:#{vault_state.investigation_id}", vault_state)
  end

  def load_vault_state(investigation_id) do
    PrismaticStorage.get(:database, "vault:#{investigation_id}")
  end
end
```

### With Investigation Workflows

Evidence collection during investigations:

```elixir
defmodule InvestigationWorkflow do
  def collect_evidence(investigation_id, evidence_data) do
    {:ok, vault} = get_or_create_vault(investigation_id)

    # Store with automatic chaining
    {:ok, entry} = Vault.store_evidence(vault, evidence_data)

    # Log for audit trail
    Logger.info("Evidence collected: #{entry.id} for investigation: #{investigation_id}")

    {:ok, entry}
  end
end
```

### With External Timestamping

RFC 3161 timestamp authority integration:

```elixir
defmodule TimestampService do
  def certify_snapshot(snapshot) do
    # Prepare request
    request = Snapshot.prepare_timestamp_request(snapshot)

    # Submit to timestamp authority
    {:ok, response} = submit_to_timestamp_authority(request)

    # Attach to snapshot
    {:ok, certified} = Snapshot.attach_timestamp(snapshot, response)

    certified
  end
end
```

## Testing

### Test Coverage

- **Vault**: 28 tests covering storage, retrieval, chaining, verification
- **ChainValidator**: 27 tests covering validation, tampering detection, proofs
- **Snapshot**: 28 tests covering creation, verification, Merkle trees

### Property-Based Testing

Recommended properties to test:
- Hash determinism
- Chain linkage integrity
- Merkle tree correctness
- Timestamp monotonicity

### Integration Testing

Test with real investigation workflows:
```elixir
test "complete evidence collection workflow" do
  {:ok, vault} = Vault.start_link(investigation_id: "test-inv")

  # Collect multiple evidence items
  evidence_ids = for i <- 1..100 do
    {:ok, entry} = Vault.store_evidence(vault, create_test_evidence(i))
    entry.id
  end

  # Verify chain integrity
  assert {:ok, :valid} = Vault.verify_chain(vault)

  # Create snapshot
  {:ok, snapshot} = Vault.create_snapshot(vault)

  # Verify snapshot
  assert {:ok, :valid} = Snapshot.verify(snapshot)

  # Generate proofs for random entries
  for _i <- 1..10 do
    random_id = Enum.random(evidence_ids)
    assert {:ok, _proof} = Snapshot.generate_inclusion_proof(snapshot, random_id)
  end
end
```

## Production Deployment

### Configuration

```elixir
# config/config.exs
config :prismatic, :evidence_vault,
  snapshot_interval: 100,  # Automatic snapshot every N entries
  persistence_adapter: :postgresql,  # Or :s3, :filesystem
  compression: true,  # Compress snapshots
  encryption_at_rest: true  # Encrypt stored evidence
```

### Monitoring

Key metrics to track:
- Evidence storage rate (entries/second)
- Verification latency (ms per verification)
- Snapshot generation time (seconds)
- Chain length distribution
- Tampering detection alerts

### Backup Strategy

Multi-tier archival:
1. **Hot storage**: ETS cache (immediate access)
2. **Warm storage**: PostgreSQL (persistent, queryable)
3. **Cold storage**: S3/filesystem (snapshots, long-term)
4. **External**: Blockchain anchoring (optional, immutable)

## Security Considerations

### Threat Model

Protected against:
- ✅ Data tampering (cryptographic hashing)
- ✅ Chain manipulation (linkage verification)
- ✅ Evidence deletion (immutable chain)
- ✅ Timestamp forgery (monotonic ordering + external certification)

Not protected against:
- ❌ Initial evidence authenticity (requires external validation)
- ❌ Physical compromise of server (use hardware security modules)
- ❌ Private key compromise (use key rotation)

### Best Practices

1. **External Timestamping**: Use RFC 3161 timestamp authorities
2. **Blockchain Anchoring**: Publish merkle roots to Bitcoin/Ethereum
3. **Air-Gapped Backups**: Store snapshots offline
4. **Access Logging**: Complete audit trail of all operations
5. **Encryption**: Encrypt evidence at rest and in transit

## Future Enhancements

### Planned Features

- [ ] **Zero-Knowledge Proofs**: Prove evidence properties without revealing content
- [ ] **Multi-Signature**: Require multiple parties to approve evidence
- [ ] **Distributed Vaults**: Replicate across multiple nodes
- [ ] **Smart Contract Integration**: Automatic blockchain publication
- [ ] **Advanced Search**: Full-text search of evidence metadata
- [ ] **Machine Learning**: Anomaly detection in evidence patterns

### Research Areas

- **Post-Quantum Cryptography**: Future-proof hash algorithms
- **Homomorphic Encryption**: Compute on encrypted evidence
- **Differential Privacy**: Statistical analysis without revealing data
- **Federated Learning**: Train ML models across distributed vaults

## References

### Standards

- **FIPS 202**: SHA-3 Standard
- **RFC 3161**: Time-Stamp Protocol (TSP)
- **RFC 6962**: Certificate Transparency (Merkle Trees)

### Research Papers

- S. Nakamoto. "Bitcoin: A Peer-to-Peer Electronic Cash System." 2008
- R. Merkle. "A Digital Signature Based on a Conventional Encryption Function." 1987
- NIST. "SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions." 2015

### Legal References

- Federal Rules of Evidence (FRE) - Evidence Authentication
- Czech Civil Procedure Code - Electronic Evidence
- GDPR - Data Protection and Integrity

## Support

For questions or issues:
- GitHub Issues: [prismatic-platform/issues](https://github.com/prismatic-platform/issues)
- Documentation: `.claude/knowledge/evidence-vault/`
- Internal Wiki: `docs/evidence-vault/`

---

**Version**: 1.0.0
**Last Updated**: 2025-10-18
**Maintainer**: Prismatic Platform Team
**License**: Proprietary - Prismatic Intelligence Platform

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
