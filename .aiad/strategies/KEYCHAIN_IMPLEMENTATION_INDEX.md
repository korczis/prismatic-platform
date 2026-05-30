# Keychain Secrets Strategy — Complete Implementation Package

**Status**: READY FOR IMPLEMENTATION | **Created**: 2026-05-30 | **Version**: 1.0.0

---

## Quick Navigation

### For Decision Makers & Architects
Start here for business context, timeline, and risk assessment:
1. **[KEYCHAIN_STRATEGY_SUMMARY.md](KEYCHAIN_STRATEGY_SUMMARY.md)** — Executive overview (18 KB)
   - 4-week implementation roadmap (60 hours)
   - Success metrics and compliance alignment
   - Team impact analysis
   - Q&A addressing common concerns

### For Engineers & Implementation Team
Start here for technical specifications and code architecture:
2. **[keychain-secrets-strategy.json](keychain-secrets-strategy.json)** — Technical specification (48 KB)
   - Complete JSON schema with all secret definitions
   - Keychain integration architecture
   - Fallback strategy with 5-tier priority chain
   - 10 helper function specifications
   - Emergency procedures (5 scenarios)
   - Audit trail configuration

3. **[docs/security/keychain-implementation-guide.md](../../../docs/security/keychain-implementation-guide.md)** — Code architecture (13 KB)
   - Module architecture (Prismatic.Secrets.KeychainLoader)
   - 7-phase implementation checklist
   - Complete Elixir code template
   - Testing strategy (unit, integration, property-based)
   - Compliance and audit procedures

### For DevOps & On-Call Engineers
Start here for operational procedures and troubleshooting:
4. **[docs/operations/secret-management-runbook.md](../../../docs/operations/secret-management-runbook.md)** — Operational procedures (16 KB)
   - New developer setup (30 minutes)
   - Daily operations checklist
   - Monthly rotation procedures with scripts
   - Emergency rotation (< 10 minutes)
   - Comprehensive troubleshooting flowcharts (7 scenarios)
   - Monthly audit checklist

---

## Document Index

### Strategic Documents

| Document | Size | Purpose | Audience | Time to Read |
|----------|------|---------|----------|--------------|
| **KEYCHAIN_STRATEGY_SUMMARY.md** | 17 KB | Executive overview, timeline, Q&A | C-level, PMs, Tech Leads | 15 min |
| **keychain-secrets-strategy.json** | 48 KB | Complete technical specification | Engineers, Architects | 30 min |

### Implementation Documents

| Document | Size | Purpose | Audience | Time to Read |
|----------|------|---------|----------|--------------|
| **keychain-implementation-guide.md** | 13 KB | Code architecture and implementation | Developers, Architects | 20 min |
| **secret-management-runbook.md** | 16 KB | Operational procedures and troubleshooting | DevOps, On-Call | 25 min |

**Total Package**: ~94 KB across 4 documents

---

## Implementation Roadmap

### Phase 1: Core Module (Week 1, 20 hours)
Create `Prismatic.Secrets.KeychainLoader` with fallback chain
- [ ] Create module file
- [ ] Implement `load_secret/3` with Keychain ↔ env fallback
- [ ] Add OS detection (`keychain_available?/0`)
- [ ] Implement validation logic
- [ ] Write unit tests (80%+ coverage)

**Deliverable**: Working module, ready for Mix tasks

### Phase 2: Tooling (Week 1, 8 hours)
Create Mix tasks for developer convenience
- [ ] `mix prismatic.keychain.add` — Add secret to Keychain
- [ ] `mix prismatic.keychain.init` — Initialize all secrets
- [ ] `mix prismatic.keychain.rotate` — Rotate a secret
- [ ] `mix prismatic.keychain.list` — List Keychain entries
- [ ] `mix prismatic.keychain.verify` — Verify setup
- [ ] `mix prismatic.keychain.interactive` — Interactive setup

**Deliverable**: 6 Mix tasks, ready for team use

### Phase 3: Telemetry & Audit (Week 2, 12 hours)
Wire telemetry and audit trail
- [ ] Define telemetry events
- [ ] Implement telemetry handlers
- [ ] Create audit log storage
- [ ] Document compliance procedures
- [ ] Set up centralized logging

**Deliverable**: Complete audit trail, compliance-ready

### Phase 4: Testing & Validation (Week 2, 16 hours)
Comprehensive testing and documentation
- [ ] Unit tests (Keychain, environment, validation)
- [ ] Integration tests (macOS, Linux, Docker)
- [ ] Manual testing and sign-off
- [ ] Performance benchmarking (< 5ms cached load)
- [ ] Create troubleshooting guide

**Deliverable**: Production-ready implementation

**Total**: 4 weeks, ~60 hours, MEDIUM complexity

---

## Secret Categories

### 1. Encryption Keys (Highest Priority)
Protect session data and authentication tokens. **Rotation**: 90 days

- `JWT_SECRET` (64-char minimum)
- `SECRET_KEY_BASE` (64-char minimum)
- `LIVE_VIEW_SIGNING_SALT` (32-char minimum)
- `PRISMATIC_SESSION_SIGNING_SALT` (32-char minimum)

**Storage**: macOS Keychain (required) | **Fallback**: Environment variables

### 2. API Keys (Medium Priority)
Access external services. **Rotation**: Annually or on compromise

- `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`
- `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`
- `MAILGUN_API_KEY`, `DEEPGRAM_API_KEY`, `ASSEMBLYAI_API_KEY`
- `GITLAB_TOKEN`, `MEILISEARCH_API_KEY`

**Storage**: macOS Keychain (optional) | **Fallback**: Environment variables

### 3. Database Credentials (High Priority)
Protect data access. **Rotation**: 90 days

- `DB_PASSWORD` (20-char minimum)
- `REDIS_PASSWORD` (20-char minimum)

**Storage**: macOS Keychain (recommended) | **Fallback**: Environment variables

### 4. Czech-Specific (Medium Priority)
ISDS (Czech Data Box) integration. **Rotation**: Annually

- `ISDS_PASSWORD`
- `ISDS_CERT_PASSWORD`

**Storage**: Keychain or environment | **Fallback**: Environment variables

---

## Fallback Strategy

```
On macOS:
1. Try Keychain (if available)
   ✓ Success → Load secret
   ✗ Not found → Continue
   
2. Try environment variable
   ✓ Set → Load secret
   ✗ Not set → Continue
   
3. Try encrypted file (.secrets/prod.exs.enc)
   ✓ Decryptable → Load secret
   ✗ Not available → Continue
   
4. Try external vault (Vault, AWS, GCP, Azure)
   ✓ Available → Load secret
   ✗ Not configured → Continue
   
5. Use test default (dev/test only)
   ✓ Test environment → Load default
   ✗ Production → Error

On Non-macOS (Linux, Windows, Docker):
1. Try environment variable
   ✓ Set → Load secret
   ✗ Not set → Continue
   
2. Try encrypted file
   ✓ Decryptable → Load secret
   ✗ Not available → Continue
   
3. Try external vault
   ✓ Available → Load secret
   ✗ Not configured → Continue
   
4. Use test default
   ✓ Test environment → Load default
   ✗ Production → Error
```

**Result**: Works everywhere (Keychain on macOS, env vars elsewhere)

---

## Success Metrics

### Security (Must Have)
- ✅ 100% of encryption keys in Keychain (or env on non-macOS)
- ✅ 0 unintended secret exposures in logs
- ✅ 0 accidental secrets committed to git
- ✅ 100% of rotations completed on schedule

### Operational (Target)
- ✅ Secret load time: < 10ms (< 5ms with cache)
- ✅ Developer setup time: < 20 minutes
- ✅ Application startup: < 30 seconds
- ✅ Secret rotation: < 15 minutes per secret

### Compliance (Audit)
- ✅ Audit trail: 100% complete, zero data loss
- ✅ Retention: 90 days minimum
- ✅ Rotation schedule: Verified monthly
- ✅ Team training: 100% completion

---

## Key Design Decisions

| Decision | Why | Trade-off |
|----------|-----|-----------|
| **Graceful Degradation** | Works on all platforms | Slight perf overhead on non-macOS |
| **Zero Log Leakage** | Prevents accidental exposure | Harder to debug secret issues |
| **Rolling Key Rotation** | Zero downtime | 7-day grace period complexity |
| **Telemetry-First Audit** | Real-time, centralized | Requires telemetry backend |
| **Mix Tasks** | No manual Keychain commands | Maintain 5+ tasks |
| **ETS Caching** | < 5ms load time | Cache invalidation complexity |
| **5-Tier Fallback** | Works everywhere | Added test complexity |

---

## File Locations

### Strategy Documents
```
.aiad/strategies/
├── keychain-secrets-strategy.json          ← Full technical spec
├── KEYCHAIN_STRATEGY_SUMMARY.md            ← Executive overview
└── KEYCHAIN_IMPLEMENTATION_INDEX.md        ← This file
```

### Documentation
```
docs/security/
└── keychain-implementation-guide.md        ← Code architecture

docs/operations/
└── secret-management-runbook.md            ← Operational procedures
```

### Code (To Be Created)
```
apps/prismatic/lib/prismatic/secrets/
├── keychain_loader.ex                      ← Main module
├── validator.ex                             ← Validation logic
├── cache.ex                                 ← ETS cache
└── supervisor.ex                            ← Cache supervisor

lib/mix/tasks/
├── prismatic.keychain.add.ex               ← Add secret
├── prismatic.keychain.init.ex              ← Initialize all
├── prismatic.keychain.rotate.ex            ← Rotate secret
├── prismatic.keychain.list.ex              ← List entries
├── prismatic.keychain.verify.ex            ← Verify setup
└── prismatic.keychain.interactive.ex       ← Interactive setup
```

---

## Getting Started

### For Review (1 hour)
1. Read: **KEYCHAIN_STRATEGY_SUMMARY.md** (15 min)
2. Skim: **keychain-secrets-strategy.json** (20 min)
3. Scan: **keychain-implementation-guide.md** (10 min)
4. Review: **secret-management-runbook.md** (15 min)

### For Implementation (4 weeks)
1. **Week 1**: Follow Phase 1 & 2 checklist in implementation guide
2. **Week 2**: Follow Phase 3 & 4 checklist
3. **Week 3**: Integration testing and team training
4. **Week 4**: Rollout to development team

### For Operations (Ongoing)
1. Use **secret-management-runbook.md** for daily operations
2. Reference **Troubleshooting** section for issues
3. Follow **Monthly Audit Checklist** for compliance
4. Execute **Rotation Procedures** on schedule

---

## Compliance & Standards

This strategy enforces platform doctrines:

✅ **SEAL** (Security Enforcement Absolute Lock)
- Secrets secured at OS level
- No fallback to insecure defaults
- Complete audit trail

✅ **ZERO** (Zero Error Runtime Operations)
- Validation prevents malformed secrets
- Error handling prevents crashes
- Telemetry monitoring

✅ **NMND** (No Mercy, No Doubts)
- Clear secret handling policies
- Strict validation, no exceptions
- Deterministic behavior

✅ **DEPS** (Dependency Engineering Protection)
- Minimal external dependencies
- Uses only Erlang/OTP stdlib
- No third-party secret libs

---

## Team Handoff

### For Developers (macOS)
**Impact**: Secrets loaded from Keychain instead of `.env` files  
**Setup**: 15 minutes (mix prismatic.keychain.init)  
**Ongoing**: No changes needed, automatic loading

### For DevOps (Linux/Docker)
**Impact**: Continue using environment variables (no change)  
**Setup**: No setup needed  
**Ongoing**: Same workflow, environment-based secrets

### For Security Team
**Impact**: New audit trail and rotation procedures  
**Setup**: 30 minutes (review runbook)  
**Ongoing**: Monthly audits, annual certification

### For QA/Testing
**Impact**: Test environment uses hard-coded defaults  
**Setup**: No setup needed  
**Ongoing**: Tests use environment variables or fixtures

---

## Emergency Contacts

| Scenario | Contact | Response Time |
|----------|---------|----------------|
| Implementation questions | #devops Slack | < 1 hour |
| Security incident | Page on-call (PagerDuty) | < 15 min |
| Operational issue | #operations Slack | < 30 min |
| Compliance question | #security Slack | < 2 hours |

---

## Next Steps

1. **Review** (This Week)
   - [ ] Share with security team
   - [ ] Architecture review meeting
   - [ ] Resolve design questions
   - [ ] Approve strategy

2. **Kickoff** (Next Week)
   - [ ] Assign implementation lead
   - [ ] Create Jira tasks
   - [ ] Set up development environment
   - [ ] Begin Phase 1

3. **Delivery** (Weeks 2-4)
   - [ ] Complete module implementation
   - [ ] Add Mix tasks
   - [ ] Wire telemetry
   - [ ] Comprehensive testing
   - [ ] Operational readiness

4. **Rollout** (Week 4-5)
   - [ ] Deploy to development team
   - [ ] Monitor adoption
   - [ ] Collect feedback
   - [ ] Optimize

---

## Document Versioning

| Version | Date | Status | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-05-30 | DRAFT | Initial comprehensive strategy package |
| (TBD) | (TBD) | IN REVIEW | Pending team feedback and approval |
| (TBD) | (TBD) | APPROVED | Ready for implementation |

---

## Related Documentation

- [Platform Security Policy](./../policies/seal-security-enforcement.policy.md)
- [Doctrine Enforcement Protocols](./../reference/protocols/core-enforcement-protocols.md)
- [Core Platform Module](./../modules/core/core-platform.md)
- [Security Domain](./../modules/domains/security/security.md)

---

**Ready for Review & Implementation**  
**Contact**: [Security Lead] | [CTO] | [DevOps Lead]  
**Questions?**: Post in #devops or #security channels
