# macOS Keychain-Backed Secrets Strategy — Summary & Index

**Version**: 1.0.0  
**Date**: 2026-05-30  
**Status**: DRAFT (Ready for Implementation)  
**Classification**: INTERNAL  
**Owner**: Security Team  
**SLA**: P0 implementation within 2 weeks

---

## Executive Summary

The Prismatic Platform will implement a comprehensive, macOS Keychain-backed secrets management strategy that provides:

1. **Secure Storage**: Secrets stored in encrypted macOS Keychain with OS-level protection
2. **Cross-Platform Support**: Graceful fallback to environment variables for non-macOS systems
3. **Zero Log Leakage**: No secret values logged; only metadata and audit events
4. **Audit Trail**: Complete telemetry for compliance and forensics
5. **Operational Readiness**: Mix tasks for setup, rotation, and verification

---

## Implementation Roadmap

### Phase 1: Core Module (Week 1)
- Create `Prismatic.Secrets.KeychainLoader` module
- Implement Keychain ↔ environment variable fallback chain
- Add validation and error handling
- **Effort**: 20 hours | **Complexity**: Medium

### Phase 2: Tooling (Week 1)
- Create `mix prismatic.keychain.*` Mix tasks
- Implement interactive setup (`mix prismatic.keychain.interactive`)
- Add secret rotation support
- **Effort**: 8 hours | **Complexity**: Low

### Phase 3: Telemetry & Audit (Week 2)
- Wire telemetry events for audit trail
- Implement audit log handlers
- Create compliance reporting
- **Effort**: 12 hours | **Complexity**: Medium

### Phase 4: Testing & Validation (Week 2)
- Unit tests (80%+ coverage)
- Integration tests (macOS, Linux, Docker)
- Manual testing and validation
- **Effort**: 16 hours | **Complexity**: Medium

### Total: **4 weeks, ~60 hours, MEDIUM complexity**

---

## Key Documents

### Strategic Documents

| Document | Purpose | Audience |
|----------|---------|----------|
| **[keychain-secrets-strategy.json](.aiad/strategies/keychain-secrets-strategy.json)** | Complete technical specification with JSON schema | Architects, Engineers |
| **[KEYCHAIN_STRATEGY_SUMMARY.md](KEYCHAIN_STRATEGY_SUMMARY.md)** | This document - executive overview | Everyone |

### Implementation Documents

| Document | Purpose | Audience |
|----------|---------|----------|
| **[keychain-implementation-guide.md](../../docs/security/keychain-implementation-guide.md)** | Code architecture and implementation patterns | Developers |
| **[secret-management-runbook.md](../../docs/operations/secret-management-runbook.md)** | Operational procedures and troubleshooting | DevOps, On-Call |

---

## Secret Categories

### 1. Encryption Keys (Highest Priority)

These protect session data and authentication tokens. Rotation every **90 days**.

- `JWT_SECRET` — JWT token signing (45-day grace period on rotation)
- `SECRET_KEY_BASE` — Phoenix session encryption
- `LIVE_VIEW_SIGNING_SALT` — WebSocket signing salt
- `PRISMATIC_SESSION_SIGNING_SALT` — Session cookie signing

**Storage**: macOS Keychain (required)  
**Fallback**: Environment variables  
**Rotation**: Rolling (accept both old/new for grace period)

### 2. API Keys (Medium Priority)

These provide access to external services. Rotation **annually** or on compromise.

- `ANTHROPIC_API_KEY` — Claude API
- `OPENAI_API_KEY` — GPT integration
- `STRIPE_SECRET_KEY` / `STRIPE_WEBHOOK_SECRET` — Payment processing
- `MAILGUN_API_KEY` — Email delivery
- `DEEPGRAM_API_KEY` / `ASSEMBLYAI_API_KEY` — Audio processing
- `GITLAB_TOKEN` — Issue integration
- `MEILISEARCH_API_KEY` — Search indexing

**Storage**: macOS Keychain (optional, env fallback)  
**Fallback**: Environment variables  
**Rotation**: Atomic (no grace period)

### 3. Database Credentials (High Priority)

These protect data access. Rotation every **90 days**.

- `DB_PASSWORD` — PostgreSQL password
- `REDIS_PASSWORD` — Redis authentication
- `DB_HOST`, `DB_PORT`, `DB_USER` — Connection params (non-secret)

**Storage**: macOS Keychain (recommended)  
**Fallback**: Environment variables  
**Rotation**: Zero-downtime (new pool, drain old)

### 4. Czech-Specific Credentials (Medium Priority)

Used by ISDS (Czech Data Box) integration.

- `ISDS_USERNAME` — Data Box account
- `ISDS_PASSWORD` — Data Box password
- `ISDS_CERT_PASSWORD` — Client certificate password

**Storage**: macOS Keychain or environment  
**Fallback**: Environment variables  
**Rotation**: Annually per Czech regulations

---

## Implementation Checklist

### Development Environment Setup

```
□ Install Command Line Tools (xcode-select --install)
□ Run mix prismatic.keychain.init
□ Generate encryption keys (mix phx.gen.secret)
□ Store in Keychain (security add-generic-password)
□ Verify setup (mix prismatic.keychain.verify)
□ Start application (mix phx.server)
```

### Module Implementation

```
□ Create Prismatic.Secrets.KeychainLoader
□ Implement load_secret/3 with fallback chain
□ Add keychain_available?/0 detection
□ Wire query_keychain/2 with System.cmd
□ Add validation logic for each secret type
□ Implement ETS caching (< 5ms hits)
□ Add telemetry event emission
```

### Mix Tasks

```
□ mix prismatic.keychain.add      (add secret to Keychain)
□ mix prismatic.keychain.init     (initialize all secrets)
□ mix prismatic.keychain.rotate   (rotate a secret)
□ mix prismatic.keychain.list     (list Keychain entries)
□ mix prismatic.keychain.verify   (verify setup)
□ mix prismatic.keychain.interactive (interactive setup)
```

### Operational Readiness

```
□ Write operational runbook
□ Create emergency response procedures
□ Set up audit logging
□ Configure telemetry handlers
□ Create compliance report templates
□ Document troubleshooting guide
□ Train team on secret management
```

---

## Fallback Strategy

### System Detection

```
macOS (Darwin)
├─ Keychain available?
│  ├─ YES → Load from Keychain ✓
│  └─ NO → Fall back to step 2
└─ Environment variable set?
   ├─ YES → Load from env ✓
   └─ NO → Fall back to step 3

Non-macOS (Linux, Windows)
├─ Environment variable set?
│  ├─ YES → Load from env ✓
│  └─ NO → Fall back to step 3
└─ Continue...

Step 3: Optional sources
├─ Encrypted file (.secrets/prod.exs.enc)
├─ External vault (HashiCorp, AWS, GCP, Azure)
└─ Hard-coded test defaults

Step 4: Failure handling
└─ Raise error or use fallback default
```

### Priority Order

1. **Keychain** (macOS only) — Most secure, OS-managed
2. **Environment Variables** — All systems, CI/CD standard
3. **Encrypted Files** — Local development fallback
4. **External Vault** — Enterprise deployments
5. **Test Defaults** — Development/testing only

---

## Security Guarantees

### What We Protect

✅ Secret values never logged to files or stdout  
✅ Secret access audited via telemetry (who, when, success/failure)  
✅ Rotation tracked in audit trail  
✅ Keychain stores encrypted with macOS kernel (T2/Apple Silicon security)  
✅ Validation prevents malformed secrets from being used  
✅ Cross-platform support without compromising security  

### What We Don't Protect

❌ Memory access during runtime (kernel-level, beyond scope)  
❌ Physical device access (assume trusted machine)  
❌ Compromised environment variables (must set via secure channel)  
❌ Accidental secrets in git history (must use git hooks + BFG)  

### Compliance

- ✅ **SEAL Pillar**: Security Enforcement Absolute Lock
- ✅ **ZERO Pillar**: Zero Error Runtime Operations
- ✅ **NMND Pillar**: No Mercy, No Doubts (no fallback to insecure defaults)
- ✅ **Audit Requirements**: 100% event logging, 90-day retention

---

## Rotation Schedule

| Secret Type | Interval | Trigger | Grace Period |
|------------|----------|---------|--------------|
| Encryption Keys | 90 days | Scheduled | 7 days |
| API Keys | 365 days | Scheduled or incident | None |
| Database Passwords | 90 days | Scheduled | None (zero-downtime) |
| ISDS Credentials | 365 days | Scheduled or renewal | None |

### Example Calendar

```
2026-06-30  Rotation due: JWT_SECRET (90 days)
2026-07-31  Rotation due: SECRET_KEY_BASE (90 days)
2026-07-15  Rotation due: All API keys (annual)
2026-08-31  Rotation due: DB_PASSWORD (90 days)
2026-09-30  Rotation due: JWT_SECRET (90 days) — second rotation
```

---

## Emergency Procedures

### Scenario: Keychain Compromised

**Response Time**: < 15 minutes

```
1. Disable compromised account (< 5 min)
2. Rotate all encryption keys (< 10 min)
3. Rotate API keys with service providers (< 20 min)
4. Force user re-authentication (< 5 min)
5. Notify security team + compliance
6. Post-incident review in 24-48 hours
```

### Scenario: Secret Exposed in Git

**Response Time**: < 30 minutes

```
1. Rotate exposed secret immediately
2. Scan git history (bfg, truffleHog)
3. Force git history rewrite (notify team)
4. Implement pre-commit hooks to prevent recurrence
5. Document incident for compliance
```

### Scenario: Application Won't Start

**Response Time**: < 5 minutes

```
1. Check Keychain access: security find-generic-password -s prismatic_platform -a jwt_secret
2. Check environment variables: echo $JWT_SECRET
3. Verify secret format and length
4. Fall back to environment variable as workaround
5. Investigate Keychain/permissions issue
```

---

## Audit & Compliance

### What Gets Audited

Every secret access event is logged with:
- **Timestamp**: ISO 8601 format
- **Service**: Which app/service requested secret
- **Account**: Which secret (not the value!)
- **Source**: Keychain, environment, fallback
- **Status**: Success, not found, validation failed, etc.
- **User/Process**: Who executed the request

### Audit Retention

- **Real-time**: Telemetry events (in-memory)
- **Application Log**: 30-day rolling (logs/prismatic.log)
- **Syslog**: 90-day retention (system policy)
- **Compliance DB**: 1 year (audit_logs table)

### Monthly Audit Report

```
Metrics:
- Total secret accesses: X
- Success rate: Y%
- Fallback rate: Z%
- Validation failures: N
- Secrets overdue for rotation: 0

Incidents:
- Unauthorized access attempts: 0
- Keychain errors: 0
- Failed rotations: 0
```

---

## Team Impact

### Developers (macOS)

**Change**: Secrets loaded from Keychain instead of `.env` files

```bash
# Before (not secure for dev)
export JWT_SECRET="hardcoded-value"

# After (Keychain-backed)
mix prismatic.keychain.init  # One-time setup
# Application loads from Keychain automatically
```

**Setup Time**: 15 minutes  
**Ongoing**: No changes needed

### DevOps (Linux/Docker)

**Change**: Continue using environment variables; Keychain not used

```bash
# Linux: Still uses environment variables
export JWT_SECRET="generated-value"
docker-compose up

# No changes to existing workflow
```

### Security Team

**Change**: New audit trail and rotation procedures

```bash
# New capabilities:
mix prismatic.keychain.verify    # Health check
mix prismatic.keychain.rotate    # Controlled rotation
# Audit logs automatically generated
```

### CI/CD Pipeline

**Change**: Secrets injected via CI/CD platform (GitHub Secrets, GitLab CI Variables, etc.)

```yaml
# GitHub Actions example
jobs:
  deploy:
    env:
      JWT_SECRET: ${{ secrets.JWT_SECRET }}
      STRIPE_SECRET_KEY: ${{ secrets.STRIPE_SECRET_KEY }}
```

---

## Success Metrics

### Security

- ✅ 100% of encryption keys use Keychain (or environment on non-macOS)
- ✅ 0 unintended secret exposures in logs
- ✅ 0 accidental secrets in git commits
- ✅ 100% of rotations completed on schedule

### Operational

- ✅ Secret load time: < 10ms (< 5ms with cache)
- ✅ Setup time: < 20 minutes per developer
- ✅ Application startup: < 30 seconds (including secret loads)
- ✅ Rotation duration: < 15 minutes per secret

### Compliance

- ✅ Audit trail: 100% complete, zero data loss
- ✅ Retention: 90-day minimum, 1-year recommended
- ✅ SEAL compliance: Verified monthly
- ✅ Training: 100% team completion

---

## Files & Locations

### Strategy Documents

```
.aiad/strategies/
├── keychain-secrets-strategy.json           ← Full technical spec
└── KEYCHAIN_STRATEGY_SUMMARY.md            ← This document
```

### Implementation Documents

```
docs/security/
└── keychain-implementation-guide.md        ← Code architecture guide

docs/operations/
└── secret-management-runbook.md            ← Operational procedures
```

### Code (To Be Created)

```
apps/prismatic/lib/prismatic/secrets/
├── keychain_loader.ex                      ← Main loader module
├── validator.ex                             ← Validation logic
├── cache.ex                                 ← ETS cache
└── supervisor.ex                            ← Cache supervisor

lib/mix/tasks/
├── prismatic.keychain.add.ex               ← Add secret
├── prismatic.keychain.init.ex              ← Initialize all
├── prismatic.keychain.rotate.ex            ← Rotate a secret
├── prismatic.keychain.list.ex              ← List entries
└── prismatic.keychain.verify.ex            ← Verify setup
```

---

## Next Steps

### Week 1: Design Review

1. **Monday**: Present strategy to security team
2. **Tuesday**: Architecture review meeting
3. **Wednesday**: Implementation planning
4. **Thursday**: Resolve design questions
5. **Friday**: Kickoff development

### Week 2: Core Implementation

1. **Monday-Wednesday**: Implement `KeychainLoader` module
2. **Thursday**: Add Mix tasks
3. **Friday**: Unit tests and CI integration

### Week 3: Operational Readiness

1. **Monday-Tuesday**: Telemetry and audit logging
2. **Wednesday**: Create operational runbook
3. **Thursday**: Team training
4. **Friday**: Dry run / pilot testing

### Week 4: Deployment & Monitoring

1. **Monday-Tuesday**: Roll out to development team
2. **Wednesday**: Monitor adoption, collect feedback
3. **Thursday-Friday**: Resolve issues, optimize

---

## Questions & Answers

### Q: Why not use HashiCorp Vault?

**A**: Vault is great for production deployments, but adds operational overhead. Keychain is ideal for macOS development (< 15 min setup, zero maintenance). We can use Vault in production if needed, with the same `KeychainLoader` API (just different backend).

### Q: What if I'm on Linux for development?

**A**: No problem! The strategy uses environment variables on non-macOS systems. Your workflow doesn't change—just set env vars as usual. If you prefer, you can use an encrypted `.secrets` file or external vault.

### Q: How do we prevent secrets from being committed to git?

**A**: Three layers:
1. **Git hooks**: `.githooks/pre-commit.d/` scans for secret patterns (truffleHog)
2. **SAST in CI**: Detects secrets in pull requests
3. **`.gitignore`**: Excludes `.env*` and `.secrets/` files

### Q: What happens during Keychain rotation?

**A**: Rolling rotation with grace period—the application accepts both old and new secrets for 7 days. All users' sessions remain valid. Zero downtime.

### Q: Can team members share a Keychain?

**A**: Yes! Keychain access controls allow this. Each team member can have read access to a shared keychain with `security set-generic-password-partition-list`. However, we recommend personal Keychains for development, shared secrets in CI/CD.

---

## Support & Escalation

### For Questions

- **Strategy questions**: Post in `#security` Slack channel
- **Implementation questions**: Post in `#devops` Slack channel
- **Emergency issues**: Page on-call engineer via PagerDuty

### For Incidents

1. **Keychain unavailable**: Use environment variable fallback
2. **Secret compromise**: Initiate emergency rotation (10-30 min)
3. **Application won't start**: Check `mix prismatic.keychain.verify`
4. **Audit log missing**: Check syslog and application logs

---

## Related Policies & Standards

- **[SEAL Pillar](.aiad/policies/seal-security-enforcement.policy.md)** — Security enforcement standards
- **[ZERO Pillar](.aiad/policies/zero-error-runtime.policy.md)** — Runtime error prevention
- **[NMND Pillar](.aiad/policies/nmnd-no-mercy-no-doubts.policy.md)** — No fallback to insecure defaults
- **[DEPS Pillar](.aiad/policies/deps-dependency-hygiene.policy.md)** — Dependency security

---

## Approval & Sign-Off

| Role | Name | Date | Approval |
|------|------|------|----------|
| Security Lead | [TBD] | — | ⏳ Pending |
| CTO | [TBD] | — | ⏳ Pending |
| DevOps Lead | [TBD] | — | ⏳ Pending |
| Compliance Officer | [TBD] | — | ⏳ Pending |

---

**Document Status**: DRAFT (Ready for Review)  
**Last Updated**: 2026-05-30  
**Next Review**: 2026-08-30 (Quarterly)
