# Command Flow Documentation

## Overview

The Prismatic Platform implements a secure, auditable command flow system for executing operations against external APIs (primarily RVE). All commands follow a strict lifecycle with mandatory approval gates, audit logging, and replay capabilities.

## Architecture

```
Operator/Assistant → CommandBroker → PolicyEngine → ApprovalService → Agent → RVE API
                                  ↓
                              AuditStore (append-only, signed)
```

## Command Lifecycle

### 1. PREPARED
- Command JSON validated against schema
- Policy checks executed
- Stored in audit log
- Dry run scheduled (if required)

### 2. AWAITING_APPROVAL
- Required approvers determined based on priority and policy tags
- Notifications sent to approvers
- Command cannot proceed without valid signatures

### 3. APPROVED
- All required signatures collected
- Cryptographic verification completed
- Command queued for execution

### 4. EXECUTING
- Agent fetches secrets from vault
- RVE API call executed
- Real-time status updates

### 5. EXECUTED
- Results stored in audit bundle
- Success/failure logged
- Available for replay

### 6. FAILED
- Error details captured
- Rollback procedures triggered (if applicable)
- Incident created for investigation

### 7. REPLAYED
- Command re-executed using original parameters
- Results compared with original execution
- Deterministic verification

## Command JSON Schema

All commands must conform to the JSON schema located at `priv/schemas/command.json`.

### Required Fields

```json
{
  "id": "uuid-v4",
  "created_by": "operator_id",
  "created_at": "2025-10-07T16:00:00Z",
  "intent": "rve.generate_report",
  "priority": "medium",
  "target": {
    "service": "rve",
    "endpoint": "/v1/reports/generate",
    "method": "POST"
  },
  "payload": {
    "subject": "Investigation Target",
    "scope": "public_records"
  },
  "dry_run": true,
  "policy_tags": ["osint", "safe"],
  "approval": {
    "required": true,
    "approved_by": null,
    "approved_at": null,
    "signature": null
  },
  "audit_meta": {
    "correlation_id": "uuid-v4",
    "ttl_seconds": 3600,
    "replay_seed": "deterministic-seed"
  }
}
```

## Policy Tags

Policy tags determine approval requirements and compliance checks:

- `osint` - Open source intelligence gathering
- `no-pii` - No personally identifiable information
- `pii-check` - PII present, requires pseudonymization
- `consent-check` - Requires consent evidence
- `safe` - Low risk operation
- `public-records` - Public records only
- `legal-review` - Requires legal team approval
- `compliance-required` - Requires compliance team approval

## Approval Matrix

| Priority | Required Approvers | Signature Requirements |
|----------|-------------------|----------------------|
| low | 1 (approver) | Single signature |
| medium | 1 (approver) | Single signature |
| high | 2 (approver + compliance) | Multi-signature |
| critical | 3 (approver + compliance + legal) | Multi-signature |

### Special Cases

- Commands with `legal-review` tag always require legal approval
- Commands with `pii-check` tag require compliance approval
- Commands with `compliance-required` tag require compliance approval

## Audit Bundle Structure

Each command generates a comprehensive audit bundle:

```json
{
  "command_id": "uuid",
  "command_data": {
    "id": "uuid",
    "intent": "rve.generate_report",
    "priority": "medium",
    "payload_hash": "sha256-hash",
    "status": "executed"
  },
  "audit_events": [
    {
      "event_type": "command.prepared",
      "timestamp": "2025-10-07T16:00:00Z",
      "actor_id": "operator_id",
      "metadata": {}
    }
  ],
  "bundle_created_at": "2025-10-07T16:30:00Z",
  "bundle_signature": "cryptographic-signature"
}
```

## Security Measures

### PII Protection
- All PII must be pseudonymized before storage
- Original data stored only with explicit justification and TTL
- Audit logs contain only hashed/redacted versions

### Cryptographic Integrity
- All audit events are cryptographically signed
- Bundle signatures prevent tampering
- Signature verification required before execution

### Access Control
- RBAC enforcement at all levels
- Role-based approval requirements
- Audit trail for all access attempts

## API Usage

### Prepare Command
```bash
POST /api/ops/commands
Content-Type: application/json

{
  "intent": "rve.generate_report",
  "priority": "medium",
  "target": {
    "service": "rve",
    "endpoint": "/v1/reports/generate",
    "method": "POST"
  },
  "payload": {
    "subject": "Investigation Target"
  },
  "policy_tags": ["osint", "safe"]
}
```

### Request Approval
```bash
POST /api/ops/commands/{id}/approval
```

### Approve Command
```bash
POST /api/ops/commands/{id}/approve
Content-Type: application/json

{
  "approver_id": "user_id",
  "signature": "cryptographic_signature"
}
```

### Get Audit Bundle
```bash
GET /api/ops/commands/{id}/bundle
```

## Replay System

Commands can be replayed for:
- Debugging failed executions
- Verifying deterministic behavior
- Compliance audits
- Incident investigation

### Replay Process
1. Load original command and audit bundle
2. Verify bundle integrity
3. Execute in sandbox environment
4. Compare results with original execution
5. Generate replay report

## Error Handling

### Policy Violations
- Command moved to AWAITING_APPROVAL state
- Violation details logged
- Manual review required

### Execution Failures
- Detailed error logging
- Automatic retry for transient failures
- Incident creation for persistent failures

### Approval Timeouts
- Commands expire based on TTL
- Expired commands require re-preparation
- Notification sent to original requester

## Monitoring and Metrics

### Key Performance Indicators
- Commands per hour
- Average approval time
- Policy violation rate
- Replay success rate
- Execution success rate

### Alerting
- Critical policy violations
- Execution failures
- Approval timeouts
- System health issues

## Best Practices

### Command Design
- Use descriptive intent names
- Include all necessary context in payload
- Set appropriate priority levels
- Use specific policy tags

### Security
- Never include secrets in command payload
- Use pseudonymized identifiers for PII
- Verify all signatures before execution
- Maintain audit trail integrity

### Operations
- Monitor command queues regularly
- Review policy violations promptly
- Maintain approval response times
- Perform regular replay audits

## Troubleshooting

### Common Issues

**Command Validation Failures**
- Check JSON schema compliance
- Verify required fields present
- Validate policy tag combinations

**Approval Delays**
- Check approver availability
- Verify notification delivery
- Review approval requirements

**Execution Failures**
- Check RVE API connectivity
- Verify vault secret availability
- Review payload format

**Replay Mismatches**
- Verify deterministic seed usage
- Check for external dependencies
- Review timestamp handling

## Development and Testing

### Mock Services
- RVE Mock Server for testing
- Vault Mock for secret simulation
- Deterministic response generation

### Test Coverage Requirements
- Unit tests: 80%+ for ops modules
- Integration tests: Full command lifecycle
- Property tests: Replay determinism
- Security tests: No secrets in logs

### CI/CD Pipeline
- Schema validation
- Policy rule testing
- Mock service integration
- Security scanning
- Audit bundle verification

## Compliance and Legal

### Data Retention
- Audit bundles retained per legal requirements
- PII pseudonymization mandatory
- Consent evidence required for personal data

### Export Controls
- No offensive capabilities
- Defensive operations only
- Lawful red-team testing with consent

### Audit Requirements
- Complete audit trail for all operations
- Cryptographic integrity verification
- Regular compliance reviews

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
