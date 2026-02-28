# MQO Phase 6: Verification Tests

**Version**: 1.0.0
**Last Updated**: 2025-12-27

## Overview

This test suite provides comprehensive verification that the Mycelial Quality Organism (MQO) system is:
- **Tamper-evident**: All modifications are detected
- **Bypass-resistant**: All 17+ bypass patterns are caught and blocked
- **Self-healing**: Auto-remediation and lockdown systems work correctly
- **Evidence-preserving**: Cryptographic hash chains maintain integrity

## Test Files

| File | Purpose | Test Count |
|------|---------|------------|
| `test_helper.exs` | Common setup, mocks, and utilities | N/A |
| `tamper_detection_test.exs` | Contract, evidence, and file tampering | ~30 |
| `bypass_detection_test.exs` | All 17+ bypass patterns | ~40 |
| `weak_signal_integration_test.exs` | Early warning signal escalation | ~25 |
| `quality_debt_test.exs` | Debt accumulation and crisis triggers | ~30 |
| `mcp_events_test.exs` | Event emission and coordination | ~25 |
| `evidence_chain_test.exs` | Hash chain and evidence integrity | ~25 |
| `authority_validation_test.exs` | Authority level enforcement | ~35 |
| `self_healing_integration_test.exs` | Auto-remediation and lockdown | ~30 |
| `mqo_end_to_end_test.exs` | Full system integration | ~20 |

**Total**: ~260 verification tests

## Running Tests

### From the Main Project

```bash
# Run all MQO tests
mix test .aiad/quality/test/

# Run specific test category
mix test .aiad/quality/test/tamper_detection_test.exs
mix test .aiad/quality/test/bypass_detection_test.exs

# Run with verbose output
mix test .aiad/quality/test/ --trace

# Run with coverage
MIX_ENV=test mix coveralls.html
```

### Quick Commands

```bash
# Tamper detection tests
mix test .aiad/quality/test/tamper_detection_test.exs

# Bypass detection tests (all 17+ patterns)
mix test .aiad/quality/test/bypass_detection_test.exs

# Weak signal tests
mix test .aiad/quality/test/weak_signal_integration_test.exs

# Quality debt tests
mix test .aiad/quality/test/quality_debt_test.exs

# MCP event tests
mix test .aiad/quality/test/mcp_events_test.exs

# Evidence chain tests
mix test .aiad/quality/test/evidence_chain_test.exs

# Authority validation tests
mix test .aiad/quality/test/authority_validation_test.exs

# Self-healing tests
mix test .aiad/quality/test/self_healing_integration_test.exs

# End-to-end integration tests
mix test .aiad/quality/test/mqo_end_to_end_test.exs
```

## Test Categories

### 1. Tamper Detection Tests
Proves that all forms of tampering are detected:
- Contract file modification
- Evidence bundle tampering
- Hash chain manipulation
- Git hook tampering
- CI configuration tampering
- Baseline drift detection

### 2. Bypass Detection Tests
Proves that all 17+ bypass patterns are caught:
- Environment variable bypasses (17 patterns)
- File-based bypass patterns
- Git history bypass patterns
- Git hook bypass patterns
- CI configuration bypasses

### 3. Weak Signal Tests
Proves early warning signals work:
- Performance degradation detection
- Failure rate increase detection
- Threshold pressure detection
- Violation accumulation detection
- Signal escalation to incidents

### 4. Quality Debt Tests
Proves debt management works:
- Debt principal calculation
- Interest accumulation (compound)
- Crisis level detection
- Debt-to-lockdown escalation

### 5. MCP Event Tests
Proves event coordination works:
- Gate events (started, completed, failed)
- Incident events (created, resolved, escalated)
- Lockdown events (activated, deactivated)
- Adaptation events (stress, signals)

### 6. Evidence Chain Tests
Proves evidence integrity:
- Bundle structure validation
- Hash chain verification
- Digest validation
- Immutability enforcement

### 7. Authority Validation Tests
Proves authority enforcement:
- Authority level hierarchy (L1-L4)
- File-to-authority mapping
- Modification validation
- Multi-file validation

### 8. Self-Healing Tests
Proves auto-remediation works:
- Incident creation and tracking
- Remediation strategy execution
- Lockdown activation and recovery
- Immune response system

### 9. End-to-End Tests
Proves full system integration:
- Complete quality gate flow
- Bypass-to-blocking flow
- Failure-to-lockdown flow
- Recovery and healing flow

## Test Helpers

The `test_helper.exs` provides:

### Setup Helpers
- `setup_test_quality_directory/0` - Creates isolated test directory
- `cleanup_test_directories/0` - Cleans up after tests

### Fixtures
- `create_test_contract/2` - Creates valid contract with digest
- `create_test_evidence_bundle/2` - Creates valid evidence bundle
- `create_test_incident/3` - Creates incident record
- `create_test_lockdown/3` - Creates lockdown state

### User Fixtures
- `l1_user/0` - Regular developer
- `l2_user/0` - Quality engineer
- `l3_user/0` - Platform architect
- `l4_user/0` - Supreme authority

### Environment Helpers
- `with_env_var/3` - Temporarily sets env var
- `with_bypass_env/2` - Sets bypass env var
- `clear_all_bypass_envs/0` - Clears all bypass vars

### Gate Result Fixtures
- `passing_gate_result/2` - Creates passing gate result
- `failing_gate_result/3` - Creates failing gate result

## Performance Benchmarks

The test suite includes performance assertions:

| Operation | Maximum Time |
|-----------|--------------|
| Bypass scan (quick) | < 100ms |
| Tamper check (quick) | < 200ms |
| Evidence verification | < 100ms |
| Authority validation | < 10ms |
| Digest calculation (1MB) | < 10ms |
| Evidence bundle creation | < 100ms |

## Coverage Requirements

The MQO system requires:
- **90%+ code coverage** on security-critical paths
- **100% coverage** on bypass detection patterns
- **100% coverage** on tamper detection logic
- **100% coverage** on authority validation

## Property-Based Testing

Several tests use property-based patterns:
- Random modification detection
- Hash chain integrity under manipulation
- Authority hierarchy consistency
- Bypass pattern completeness

## Integration with CI

Add to `.gitlab-ci.yml`:

```yaml
mqo_verification:
  stage: test
  script:
    - mix test .aiad/quality/test/ --trace
  artifacts:
    reports:
      junit: _build/test/lib/prismatic/test-results.xml
```

## Exit Codes

| Code | Meaning |
|------|---------|
| 0 | All tests passed |
| 1 | Test failures detected |
| 2 | Compilation errors |
| 3 | Configuration errors |

## Troubleshooting

### Tests fail with "module not found"
Ensure the MQO modules are compiled:
```bash
mix compile
```

### Tests fail with environment pollution
Clear bypass variables:
```bash
unset SKIP_QUALITY_GATES NO_VERIFY BYPASS_QUALITY
```

### Tests fail with file permission errors
Run from project root with proper permissions:
```bash
sudo chown -R $USER:$USER .aiad/quality/
```

## Security Notes

These tests verify security properties. Do NOT:
- Disable tests for convenience
- Skip bypass detection tests
- Reduce coverage requirements
- Comment out tamper checks

Any modification to these tests requires L4 (Supreme Authority) approval.

---

**Built for NO MERCY, NO DOUBTS quality enforcement.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
