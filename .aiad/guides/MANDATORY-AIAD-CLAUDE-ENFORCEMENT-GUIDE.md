# MANDATORY AIAD/CLAUDE ENFORCEMENT - IMPLEMENTATION GUIDE

**Classification**: P0 - ABSOLUTE ENFORCEMENT
**Version**: 1.0.0 (ARCHER SUPREME)
**Authority**: COSMIC CLEARANCE
**Doctrine**: NO MERCY, NO DOUBTS

---

## Executive Summary

This document describes the comprehensive infrastructure implemented to make AIAD/Claude integration mandatory for all Claude Code sessions. **NO BYPASS FLAGS** are possible - every session MUST be AIAD-compliant.

### Enforcement Result: PERMANENT ACTIVATION

All future Claude Code sessions are now subject to mandatory AIAD compliance enforcement with blocking capabilities.

---

## 🏗️ Infrastructure Components

### Layer 1: Enforcement Configuration

| Component | Purpose | Location |
|-----------|---------|----------|
| **Hook Specification** | YAML-based enforcement rules | `.aiad/hooks/mandatory-aiad-claude-enforcement.hook.yaml` |
| **Claude Settings** | JSON enforcement configuration | `.claude/settings/mandatory-aiad-enforcement.json` |
| **Adapter Config** | Enhanced Claude adapter with enforcement | `.aiad/adapters/claude-enforce.yaml` |

### Layer 2: Session Lifecycle Hooks

| Hook | Phase | Blocking | Timeout |
|------|-------|----------|---------|
| **Pre-Session** | Session startup | YES | 300s |
| **Post-Session** | Session completion | YES | 900s |
| **Pre-Command** | Before high-risk commands | YES | 60s |
| **Post-Command** | After commands | NO | 30s |

### Layer 3: Enforcement Scripts

| Script | Purpose | Authority |
|--------|---------|-----------|
| `pre-session-aiad-enforcement.sh` | Startup compliance check | BLOCKING |
| `post-session-aiad-enforcement.sh` | Completion requirements | BLOCKING |

---

## 🛡️ Enforcement Mechanisms

### Startup Blocking Conditions

The pre-session hook will **BLOCK** session startup if any of these conditions are detected:

1. **Missing AIAD Directory**
   - `.aiad/` directory not found
   - Recovery: Run `./.aiad/bin/aiad index`

2. **Missing AIAD Manifest**
   - `.aiad/manifest.toml` not found
   - Recovery: Initialize AIAD properly

3. **Insufficient AIAD Agents**
   - Less than 10 agents in `.aiad/agents/`
   - Recovery: Add required agents

4. **Stale AIAD Index**
   - `.claude/aiad-index.json` older than 24 hours
   - Recovery: Run `./.aiad/bin/aiad index`

5. **Failed Platform Health**
   - `mix autoheal.baseline` fails
   - Recovery: Fix platform health issues

6. **Quality Gates Failure**
   - `mix quality.gates.check --fast` fails
   - Recovery: Resolve quality violations

### Session Completion Requirements

The post-session hook will **BLOCK** session completion until:

1. **Autoheal Cycle Completed**
   - `mix autoheal.cycle` executed successfully
   - Max timeout: 5 minutes

2. **Autoevolve Mega Cycle Completed**
   - `mix autoevolve.mega` executed successfully
   - Max timeout: 10 minutes

3. **Context Mandatory Save Completed**
   - Session context saved to `.claude/session-context/`
   - Includes all deliverables and decisions

4. **Enforcement Files Verified**
   - All enforcement infrastructure files exist
   - No corruption or deletion detected

---

## 🚀 Usage Examples

### Normal Session Flow

```bash
# 1. Start Claude Code session
claude

# → Pre-session hook automatically runs
# → AIAD compliance verified
# → Session authorized to proceed

# 2. Work normally with AIAD-compliant commands
/orchestrate "implement feature"
/fix "resolve bug"

# → Commands validated through AIAD framework
# → Quality monitored continuously

# 3. End session
exit

# → Post-session hook automatically runs
# → Autoheal cycle executes
# → Autoevolve mega cycle executes
# → Context saved
# → Session completion authorized
```

### Blocked Session Example

```bash
# Start Claude Code session with stale AIAD index
claude

# OUTPUT:
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# 🛑 SESSION BLOCKED - COMPLIANCE VIOLATIONS DETECTED
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#
# The following violations must be resolved:
#   • BLOCKING: AIAD index is stale (>24 hours old)
#   • Recovery: Run './.aiad/bin/aiad index' to regenerate
#
# 📋 RECOVERY PROCEDURE:
#   1. cd /Users/korczis/dev/prismatic-platform
#   2. ./.aiad/bin/aiad index
#   3. mix autoheal.baseline
#   4. mix quality.gates.check --fast
#   5. Restart Claude Code session
#
# ❌ NO BYPASS FLAGS - ABSOLUTE ENFORCEMENT

# Run recovery
./.aiad/bin/aiad index
mix autoheal.baseline

# Restart Claude Code - now succeeds
claude
```

---

## 🔧 Configuration Details

### High-Risk Commands

These commands trigger additional validation:

- `/orchestrate`
- `/mega-evolve`
- `/autoheal`
- `/autoevolve`
- `/archer-supreme`
- `/emergency`
- `/quality-enforce`
- `/evolve`
- `/fix`
- `/refactor`
- `/optimize`

### MCP Server Requirements

| Server | Priority | Blocking | Health Check |
|--------|----------|----------|--------------|
| `prismatic-mcp` | 1 | YES | YES |
| `context7` | 2 | NO | YES |
| `filesystem` | 3 | NO | YES |

### Quality Gate Integration

- **Pre-command validation** for high-risk operations
- **Real-time monitoring** during execution
- **Post-session validation** before completion

---

## 📊 Monitoring & Metrics

### Compliance Metrics Tracked

- `aiad_directory_present`
- `aiad_index_fresh`
- `autoheal_baseline_success`
- `quality_gates_passing`
- `evolution_status_loaded`
- `session_completion_success`

### Violation Tracking

- Bypass attempts (logged and escalated)
- Compliance failures (with recovery procedures)
- Recovery success rates
- Enforcement timing metrics

### Log Files

| File | Purpose |
|------|---------|
| `.claude/enforcement.log` | Enforcement events and outcomes |
| `.claude/session-context/*.md` | Session completion documentation |

---

## 🛠️ Recovery Procedures

### Full Compliance Restore

```bash
cd /Users/korczis/dev/prismatic-platform
./.aiad/bin/aiad index
mix autoheal.baseline
mix quality.gates.check --fast
mix autoevolve status --brief
```

### Emergency Recovery

```bash
mix deps.get
mix compile
./.aiad/bin/aiad index --force
mix autoheal.emergency
mix autoevolve.reset
```

### Manual Hook Testing

```bash
# Test pre-session enforcement
./.claude/hooks/pre-session-aiad-enforcement.sh

# Test post-session enforcement
./.claude/hooks/post-session-aiad-enforcement.sh
```

---

## 🚨 Troubleshooting

### Common Issues

1. **"AIAD directory not found"**
   - Solution: Run `./.aiad/bin/aiad index` to initialize

2. **"Stale AIAD index"**
   - Solution: Regenerate with `./.aiad/bin/aiad index`

3. **"Platform health check failed"**
   - Solution: Run `mix autoheal.baseline` to establish baseline

4. **"Quality gates failed"**
   - Solution: Run `mix quality.gates.fix` to resolve violations

5. **"Session completion blocked"**
   - Check `.claude/enforcement.log` for specific failures
   - Ensure autoheal and autoevolve cycles complete successfully

### Emergency Contacts

For critical enforcement failures:
- Check implementation files in `.aiad/hooks/` and `.claude/hooks/`
- Review enforcement configuration in `.claude/settings/`
- Validate AIAD adapter configuration in `.aiad/adapters/`

---

## ⚖️ Authority & Compliance

### Doctrine Compliance

This infrastructure enforces the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for compliance violations
- **NO DOUBTS**: Decisive blocking when requirements not met
- **NO BYPASS**: Absolute enforcement with no exception flags

### Authority Hierarchy

1. **COSMIC CLEARANCE** - Ultimate authority for enforcement
2. **ARCHER SUPREME** - Mission-level command authority
3. **AIAD Compliance** - Technical implementation authority

### Legal Framework

- All enforcement mechanisms are **mandatory**
- No user can bypass or disable enforcement
- All sessions must complete full compliance cycle
- Violation tracking and audit trails maintained

---

## 🎯 Success Criteria

### Deployment Success

✅ **Infrastructure Files Created**:
- Enforcement hook: `.aiad/hooks/mandatory-aiad-claude-enforcement.hook.yaml`
- Settings file: `.claude/settings/mandatory-aiad-enforcement.json`
- Pre-session script: `.claude/hooks/pre-session-aiad-enforcement.sh`
- Post-session script: `.claude/hooks/post-session-aiad-enforcement.sh`
- Enhanced adapter: `.aiad/adapters/claude-enforce.yaml`

✅ **Enforcement Mechanisms Tested**:
- Pre-session blocking works correctly
- Compliance validation detects violations
- Recovery procedures guide users
- AIAD index regeneration triggers properly

✅ **Integration Verified**:
- AIAD index includes enforcement infrastructure
- Claude adapter configuration updated
- Hook scripts executable and functional

### Ongoing Success Metrics

- **100%** session compliance rate
- **Zero** successful bypass attempts
- **Complete** autoheal/autoevolve execution
- **Full** context preservation for all sessions

---

## 📜 Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-01-21 | Initial implementation with full enforcement infrastructure |

---

## 📞 Support

For implementation questions or enforcement issues:
- Review this guide thoroughly
- Check enforcement logs in `.claude/enforcement.log`
- Validate infrastructure files are present and executable
- Run recovery procedures as documented

**This enforcement infrastructure ensures NO Claude Code session can proceed without full AIAD compliance.**

---

*Implemented by ARCHER SUPREME with COSMIC CLEARANCE authority*
*Doctrine: NO MERCY, NO DOUBTS v2.0.0*
*Classification: P0 - ABSOLUTE ENFORCEMENT*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
