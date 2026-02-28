# AI Drift SEADF Key Management and Rotation

**Version**: S12 Enterprise Key Management Pack
**Date**: 2026-02-19
**Authority**: ARCHER SUPREME
**Scope**: SEADF Ed25519 key lifecycle management for snapshot signing

---

## Executive Summary

This document establishes the enterprise key management and rotation framework for SEADF (Self-Evolving Audit Data Framework) snapshot signing. SEADF uses Ed25519 cryptographic signatures to ensure tamper-evident governance memory with cryptographic integrity.

**S12 adds enterprise-grade key rotation capabilities** including key fingerprint metadata, allowlist-based verification, rotation overlap periods, and comprehensive key lifecycle management.

---

## Table of Contents

1. [Threat Model](#threat-model)
2. [Key Architecture](#key-architecture)
3. [Roles and Responsibilities](#roles-and-responsibilities)
4. [Key Sources and Hierarchy](#key-sources-and-hierarchy)
5. [Key Lifecycle Management](#key-lifecycle-management)
6. [Rotation Procedures](#rotation-procedures)
7. [Compromise Response Playbook](#compromise-response-playbook)
8. [Audit Evidence Requirements](#audit-evidence-requirements)
9. [Key Retention and Disposal](#key-retention-and-disposal)
10. [Technical Implementation](#technical-implementation)
11. [Compliance and Governance](#compliance-and-governance)

---

## Threat Model

### Primary Threats

| Threat | Impact | Likelihood | Mitigation |
|--------|--------|------------|------------|
| **Private Key Compromise** | Critical | Medium | Key rotation, hardware security modules |
| **Insider Threat** | High | Low | Role separation, audit logging, multi-person controls |
| **Supply Chain Attack** | High | Medium | Key fingerprint validation, allowlist verification |
| **Cryptographic Weakness** | Critical | Very Low | Ed25519 algorithm strength, regular review |
| **Process Breakdown** | Medium | Medium | Documented procedures, automation, testing |

### Attack Vectors

1. **Key Theft**: Unauthorized access to private keys
2. **Key Substitution**: Replacement of legitimate keys with attacker keys
3. **Signature Replay**: Re-use of valid signatures for malicious snapshots
4. **Time-based Attacks**: Using expired or not-yet-valid keys
5. **Registry Manipulation**: Tampering with keys.json allowlist

### Security Properties

SEADF key management provides:
- **Authenticity**: Snapshots are signed by authorized keys only
- **Integrity**: Tampering with governance data is immediately detectable
- **Non-repudiation**: Signatures prove origin and prevent denial
- **Forward Security**: Compromised keys don't affect past snapshots
- **Rotation Capability**: Seamless key replacement without service disruption

---

## Key Architecture

### Cryptographic Specifications

| Parameter | Value | Rationale |
|-----------|-------|-----------|
| **Algorithm** | Ed25519 | Industry standard, FIPS 186-5 approved |
| **Key Size** | 256 bits (32 bytes) | Ed25519 standard |
| **Signature Size** | 512 bits (64 bytes) | Ed25519 standard |
| **Hash Function** | SHA-256 | For key fingerprinting |
| **Encoding** | Base64 | For storage and transport |

### Key Identification System

**Key Fingerprint**: SHA-256 hash of public key, encoded as 64-character lowercase hexadecimal
```
Example: ***REMOVED***
```

**Key ID**: Convenience identifier for operational use
```
Format: ed25519:<first-12-chars-of-fingerprint>
Example: ed25519:a1b2c3d4e5f6
```

### Snapshot Signature Metadata Format

**S12 Enhanced Format** (new snapshots):
```json
{
  "run_id": "guardian_weekly_2026_02_19",
  "timestamp": "2026-02-19T12:00:00Z",
  "fitness": 0.97,
  "verdict": "HEALTHY",
  "signature": {
    "alg": "Ed25519",
    "key_fingerprint": "***REMOVED***",
    "key_id": "ed25519:a1b2c3d4e5f6"
  }
}
```

**Legacy Format** (pre-S12 snapshots):
```json
{
  "run_id": "guardian_weekly_2026_01_15",
  "timestamp": "2026-01-15T12:00:00Z",
  "fitness": 0.95,
  "verdict": "HEALTHY"
}
```

---

## Roles and Responsibilities

### Key Management Roles

| Role | Responsibilities | Access Level | Personnel |
|------|------------------|--------------|-----------|
| **Key Custodian** | Generate, store, and protect private keys | Full key access | 1-2 senior engineers |
| **Key Operator** | Execute routine signing operations | Signing operations | 2-3 operations staff |
| **Security Officer** | Approve key rotation and revocation | Policy decisions | 1 security lead |
| **Auditor** | Verify key management procedures | Read-only audit | Internal/external auditors |
| **System Administrator** | Maintain key registry and infrastructure | Registry management | 2-3 system admins |

### Separation of Duties

- **Key Generation**: Security Officer approval + Key Custodian execution
- **Key Rotation**: Security Officer decision + System Administrator implementation
- **Key Revocation**: Immediate authority for Key Custodian, audit trail required
- **Registry Updates**: System Administrator execution + Auditor verification

### Emergency Procedures

**Immediate Revocation Authority**: Key Custodian can revoke compromised keys immediately without approval during security incidents. Post-incident review and audit trail required within 24 hours.

---

## Key Sources and Hierarchy

SEADF supports multiple key sources with a defined precedence hierarchy:

### Resolution Order (Highest to Lowest Priority)

1. **Environment Variable**: `SEADF_ED25519_PRIVATE_KEY_B64`
2. **Explicit Key Path**: `--key-path /path/to/private.key` option
3. **Development Key**: `--dev-key` option (testing only)
4. **Unsigned Mode**: `--unsigned` option (development only)

### Key Source Classifications

| Source | Environment | Security Level | Use Cases |
|--------|-------------|----------------|-----------|
| **Production Keys** | Production | High | Production snapshots, compliance reporting |
| **Staging Keys** | Staging | Medium | Pre-production testing, integration testing |
| **Development Keys** | Development | Low | Local development, unit testing |
| **Unsigned Mode** | Development | None | Initial development, debugging |

### Key Storage Requirements

| Environment | Storage Method | Protection Level |
|-------------|----------------|------------------|
| **Production** | Hardware Security Module (HSM) or secure key vault | FIPS 140-2 Level 2+ |
| **Staging** | Encrypted file system with access controls | OS-level encryption + ACLs |
| **Development** | Local encrypted files | Developer discretion |

---

## Key Lifecycle Management

### Key States

| State | Description | Signing Allowed | Verification Allowed | Transition Rules |
|-------|-------------|-----------------|----------------------|------------------|
| **active** | Current production key | ✅ Yes | ✅ Yes | → retired, revoked |
| **retired** | Phased out, no new signatures | ❌ No | ✅ Yes | → revoked only |
| **revoked** | Compromised or terminated | ❌ No | ❌ No | Terminal state |

### Key Lifecycle Stages

```
Generation → Deployment → Active Use → Rotation → Retirement → Disposal
     ↓            ↓            ↓           ↓           ↓          ↓
  Key pair    Registry    Production   New key    Archive   Secure
  created     updated     signing      overlap    mode      deletion
```

### Key Validity Periods

| Key Type | Maximum Lifetime | Rotation Frequency | Overlap Period |
|----------|------------------|-------------------|----------------|
| **Production** | 24 months | 12 months | 30 days |
| **Staging** | 12 months | 6 months | 14 days |
| **Development** | 6 months | As needed | Not required |

### Time-based Key Controls

**not_before**: Key cannot be used for verification before this date (optional)
**not_after**: Key cannot be used for verification after this date (optional)

These fields enable:
- Scheduled key activation
- Automatic key expiration
- Compliance with regulatory requirements
- Coordinated multi-system key rotation

---

## Rotation Procedures

### Standard Key Rotation Process

#### Phase 1: Preparation (T-30 days)

1. **Generate New Key Pair**
   ```bash
   # Generate new key
   openssl genpkey -algorithm ed25519 -out new_production.key

   # Extract public key
   openssl pkey -in new_production.key -pubout -out new_production.pub
   ```

2. **Add Key to Registry**
   ```bash
   mix ai_drift.seadf.keys.manage generate \
     --private-key new_production.key \
     --not-before 2026-03-01 \
     --not-after 2027-02-28
   ```

3. **Security Review**
   - Key generation process audit
   - Storage security verification
   - Access control validation

#### Phase 2: Overlap Period (T-30 to T-0 days)

1. **Deploy New Key** to all systems
2. **Update Configuration** to prefer new key for signing
3. **Verify Dual Verification** - both keys can verify existing snapshots
4. **Monitor Operations** for any verification failures

#### Phase 3: Cutover (T-0)

1. **Switch Primary Signing Key**
   ```bash
   # Update environment variable
   export SEADF_ED25519_PRIVATE_KEY_B64=$(base64 -i new_production.key)
   ```

2. **Retire Old Key**
   ```bash
   mix ai_drift.seadf.keys.manage status \
     --key-fingerprint <old-key-fingerprint> \
     --status retired
   ```

3. **Verify Operations** - confirm signing and verification work correctly

#### Phase 4: Cleanup (T+90 days)

1. **Archive Old Key** for audit purposes
2. **Update Documentation**
3. **Complete Rotation Audit**

### Emergency Key Rotation

**Trigger Conditions**:
- Suspected key compromise
- Security incident
- Regulatory requirement
- Algorithm vulnerability

**Emergency Process**:
1. **Immediate Revocation** (< 1 hour)
   ```bash
   mix ai_drift.seadf.keys.manage status \
     --key-fingerprint <compromised-key> \
     --status revoked \
     --force
   ```

2. **New Key Generation** (< 4 hours)
3. **Emergency Deployment** (< 8 hours)
4. **Incident Documentation** (< 24 hours)

---

## Compromise Response Playbook

### Detection Indicators

- Unauthorized signature files
- Unexpected snapshot modifications
- Key file access anomalies
- Failed signature verifications
- Security monitoring alerts

### Response Phases

#### Phase 1: Containment (0-1 hour)
1. **Immediate Key Revocation**
2. **System Isolation** if necessary
3. **Evidence Preservation**
4. **Incident Team Assembly**

#### Phase 2: Investigation (1-24 hours)
1. **Scope Assessment** - which keys, systems, snapshots affected
2. **Timeline Construction** - when compromise occurred
3. **Impact Analysis** - data integrity, compliance implications
4. **Root Cause Analysis** - how compromise occurred

#### Phase 3: Recovery (24-72 hours)
1. **New Key Generation** and deployment
2. **System Restoration** with new keys
3. **Snapshot Re-verification** with trusted keys
4. **Monitoring Enhancement**

#### Phase 4: Lessons Learned (1-2 weeks)
1. **Process Improvements**
2. **Technical Enhancements**
3. **Training Updates**
4. **Compliance Reporting**

### Communication Plan

| Stakeholder | Notification Timeline | Information Level |
|-------------|----------------------|-------------------|
| **Incident Team** | Immediate | Full details |
| **Management** | 1 hour | High-level status |
| **Customers/Users** | 4-8 hours | Impact and resolution |
| **Regulators** | 24-72 hours | Compliance requirements |
| **External Auditors** | 1 week | Audit trail and remediation |

---

## Audit Evidence Requirements

### Key Generation Records

- **Key Pair Creation** timestamp and parameters
- **Random Number Generation** entropy sources and quality
- **Access Controls** who generated, stored, and accessed keys
- **Security Review** approval and verification records

### Operational Audit Trail

- **Signature Operations** - when, where, what was signed
- **Verification Events** - all signature verifications with results
- **Key State Changes** - activation, retirement, revocation with reasons
- **Configuration Changes** - key source updates, registry modifications

### Compliance Documentation

- **Policy Compliance** - adherence to key management policies
- **Regulatory Requirements** - SOC 2, ISO 27001, industry standards
- **Risk Assessments** - regular key management risk reviews
- **Penetration Testing** - security testing of key management systems

### Retention Requirements

| Record Type | Retention Period | Storage Requirements |
|-------------|------------------|---------------------|
| **Key Generation Records** | 7 years after key disposal | Encrypted, access-controlled |
| **Signature Audit Logs** | 5 years | Immutable, timestamped |
| **Security Incidents** | 10 years | Secure archive |
| **Compliance Reports** | Per regulatory requirements | Regulatory-approved storage |

---

## Key Retention and Disposal

### Retention Policies

**Active Keys**: Retained in secure storage throughout lifecycle
**Retired Keys**: Archived for verification of historical snapshots
**Revoked Keys**: Retained for forensic analysis and audit purposes
**Development Keys**: No long-term retention required

### Secure Disposal Procedures

1. **Key Retirement Review**
   - Confirm no longer needed for verification
   - Check regulatory retention requirements
   - Verify backup and archive procedures

2. **Secure Deletion**
   - Overwrite key files with random data (3+ passes)
   - Clear system memory and caches
   - Destroy physical media if applicable
   - Update key registry to mark as "disposed"

3. **Disposal Verification**
   - Verify keys cannot be recovered
   - Document disposal process and verification
   - Update audit records

### Archive Requirements

**Retired Key Archives**:
- Encrypted with separate archive key
- Stored in secure, access-controlled location
- Regular integrity verification
- Disaster recovery procedures

---

## Technical Implementation

### Command Reference

#### Key Generation
```bash
# Generate from private key
mix ai_drift.seadf.keys.manage generate --private-key /path/to/private.key

# Generate with time bounds
mix ai_drift.seadf.keys.manage generate \
  --private-key /path/to/private.key \
  --not-before 2026-03-01 \
  --not-after 2027-02-28
```

#### Key Status Management
```bash
# Retire a key
mix ai_drift.seadf.keys.manage status \
  --key-fingerprint a1b2c3d4... \
  --status retired

# Revoke a key (emergency)
mix ai_drift.seadf.keys.manage status \
  --key-fingerprint a1b2c3d4... \
  --status revoked \
  --force
```

#### Key Registry Operations
```bash
# List all keys
mix ai_drift.seadf.keys.manage list --verbose

# Show active key fingerprint
mix ai_drift.seadf.keys.manage fingerprint
```

#### Verification with Allowlist
```bash
# Verify snapshot with key registry
mix ai_drift.seadf.verify_chain \
  --verify-snapshots \
  --keys .claude/quality-dna/ai_drift/keys.json
```

### Registry Format

**keys.json Structure**:
```json
{
  "format_version": "1.0.0",
  "keys": [
    {
      "key_fingerprint": "64-char-hex-sha256-of-public-key",
      "public_key_b64": "base64-encoded-32-byte-public-key",
      "status": "active|retired|revoked",
      "created_at": "2026-02-19T12:00:00Z",
      "not_before": "2026-02-19",
      "not_after": "2027-02-19",
      "description": "Human-readable key description"
    }
  ]
}
```

### Integration Points

| Component | Integration Method | Key Resolution |
|-----------|-------------------|----------------|
| **Guardian Weekly Report** | Mix task with `--keys` option | Registry-based allowlist |
| **Manual Verification** | `verify_chain` Mix task | Registry or explicit key |
| **CI/CD Pipeline** | Environment variable | `SEADF_ED25519_PRIVATE_KEY_B64` |
| **Development** | Local key files | `--key-path` option |

### Security Controls

**Access Control**:
- Registry file permissions: 600 (owner read/write only)
- Private key permissions: 600 (owner read/write only)
- Directory permissions: 700 (owner access only)

**Validation**:
- Key fingerprint verification on load
- Signature metadata consistency checks
- Time-bound validation for restricted keys
- Status enforcement (active/retired/revoked)

---

## Compliance and Governance

### Regulatory Alignment

| Framework | Requirement | SEADF Implementation |
|-----------|-------------|---------------------|
| **SOC 2 Type II** | Key lifecycle management | Full lifecycle with audit trail |
| **ISO 27001** | Cryptographic controls | Ed25519, key rotation, access controls |
| **NIST Cybersecurity** | Key management practices | Comprehensive key management |
| **GDPR** | Data integrity | Cryptographic integrity assurance |

### Governance Controls

**Policy Enforcement**:
- Mandatory key rotation schedules
- Emergency revocation procedures
- Audit trail requirements
- Access control validation

**Risk Management**:
- Regular key management risk assessments
- Threat model updates
- Vulnerability management
- Incident response planning

**Quality Assurance**:
- Key management procedure testing
- Signature verification validation
- Rotation process verification
- Compliance audit preparation

### Monitoring and Alerting

**Key Performance Indicators (KPIs)**:
- Key rotation compliance rate
- Signature verification success rate
- Emergency response time
- Audit finding resolution time

**Alert Conditions**:
- Key approaching expiration
- Signature verification failures
- Unauthorized key access attempts
- Registry modification detection

---

## Appendices

### Appendix A: Key ID Definition

**Key ID Format**: `ed25519:<first-12-chars-of-fingerprint>`

The Key ID provides a human-readable identifier for operational use while maintaining cryptographic traceability to the full fingerprint. The 12-character prefix provides sufficient uniqueness for practical operations while being compact for logs and interfaces.

**Example**:
- Fingerprint: `***REMOVED***`
- Key ID: `ed25519:a1b2c3d4e5f6`

### Appendix B: Backward Compatibility

S12 maintains full backward compatibility with pre-S12 snapshots:

**Legacy Snapshot Verification**:
- Snapshots without `signature` metadata continue to work
- Explicit key path option bypasses allowlist verification
- No breaking changes to existing verification workflows

**Migration Path**:
- New snapshots automatically include signature metadata
- Existing verification scripts work unchanged
- Gradual adoption of allowlist verification

### Appendix C: Testing and Validation

**Key Management Test Suite**:
- 25+ test cases covering all rotation scenarios
- Backward compatibility validation
- Error condition handling
- Security boundary testing

**Validation Procedures**:
- Key generation validation
- Signature verification testing
- Registry integrity checks
- Time-bound validation

---

## Summary

S12 Enterprise Key Management Pack provides comprehensive Ed25519 key lifecycle management for SEADF with enterprise-grade rotation capabilities, complete audit trails, and regulatory compliance support.

**Key Benefits**:
- **Security**: Cryptographic integrity with key rotation
- **Compliance**: Full audit trail and regulatory alignment
- **Operational**: Automated key management with emergency procedures
- **Scalability**: Registry-based allowlist for multiple keys
- **Reliability**: Backward compatibility and comprehensive testing

**Implementation Status**: ✅ Complete - Ready for Production Deployment

---

**Document Control**:
- **Version**: S12 Enterprise Key Management Pack
- **Classification**: Internal Use
- **Review Date**: 2027-02-19
- **Owner**: AI Drift Security Team
- **Approver**: ARCHER SUPREME

*This document contains proprietary and confidential information. Distribution is restricted to authorized personnel only.*