# AI Drift Trinity Config Changelog

**Governance Contract**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`
**Format**: Machine-parseable YAML entries with strict validation

Every Trinity config version MUST have a YAML entry with exact threshold changes, run_ids, and governance justification.

**WARNING**: Entries missing `old_run_id` or `new_run_id` are INVALID and will cause CI failure.

---

## Machine-Parseable Entries

```yaml
# YAML START - DO NOT MODIFY THIS COMMENT
entries:
  - config_version: "1.0.0"
    date: "2026-02-19"
    old_run_id: "N/A"  # First version
    new_run_id: "TBD"   # Will be populated after evidence generation
    verdict_required: true
    summary: "Initial implementation of versioned Trinity configs for S4 governance"
    thresholds_diff:
      balanced:
        qeve_threshold: "N/A -> 2.5"
        effect_size_threshold: "N/A -> 0.5"
        sensitivity: "N/A -> balanced"
      strict:
        qeve_threshold: "N/A -> 1.8"
        effect_size_threshold: "N/A -> 0.3"
        sensitivity: "N/A -> strict"
      lenient:
        qeve_threshold: "N/A -> 3.2"
        effect_size_threshold: "N/A -> 0.7"
        sensitivity: "N/A -> lenient"
    governance_impact:
      - "Bundle metadata includes trinity_config_version and trinity_config_hash"
      - "Run ID derivation includes config version hash"
      - "Explicit default prevents implicit latest resolution"
      - "Environment override via AI_DRIFT_TRINITY_CONFIG_VERSION"
    enforcement_rules:
      - "CI guard prevents threshold changes without new config version file"
      - "Updated CHANGELOG entry required"
      - "Evidence bundle validation required"
# YAML END - DO NOT MODIFY THIS COMMENT
```

---

## REQUIRED YAML ENTRY FORMAT

Each config version change MUST include:

```yaml
- config_version: "X.Y.Z"           # REQUIRED: Semantic version
  date: "YYYY-MM-DD"               # REQUIRED: ISO date format
  old_run_id: "run_[0-9a-f]{16}"   # REQUIRED: Previous evidence run_id (regex validated)
  new_run_id: "run_[0-9a-f]{16}"   # REQUIRED: New evidence run_id (regex validated)
  verdict_required: true           # REQUIRED: Must be true
  summary: "text"                  # REQUIRED: Change justification
  thresholds_diff:                 # REQUIRED: Exact numeric changes
    balanced:                      # Profile changes (if any)
      qeve_threshold: "old -> new" # Format: "2.5 -> 2.7"
      effect_size_threshold: "old -> new"
    strict:
      # ... similar format
    lenient:
      # ... similar format
```

### VALIDATION RULES (Enforced by CI)

1. **run_id Format**: Must match regex `^run_[0-9a-f]{16}$`
2. **Date Format**: Must be valid ISO date `YYYY-MM-DD`
3. **Version Format**: Must be valid semantic version `X.Y.Z`
4. **Required Fields**: All fields marked REQUIRED must be present
5. **Threshold Diff**: Must use exact format `"old_value -> new_value"`
6. **Evidence Verification**: `verdict.json` for `new_run_id` must exist with `passed: true`

### FUTURE ENTRY TEMPLATE

```yaml
- config_version: "1.1.0"
  date: "2026-02-20"
  old_run_id: "run_abcd12345678"
  new_run_id: "run_ef0187654321"
  verdict_required: true
  summary: "Increase balanced profile sensitivity for improved detection"
  thresholds_diff:
    balanced:
      qeve_threshold: "2.5 -> 2.7"
      effect_size_threshold: "0.5 -> 0.4"
    strict:
      qeve_threshold: "no change"
      effect_size_threshold: "no change"
    lenient:
      qeve_threshold: "no change"
      effect_size_threshold: "no change"
```

---

## DEFAULT VERSION CHANGES

Any change to `@default_version` in ConfigRegistry MUST have a corresponding YAML entry:

```yaml
- config_version: "default_change_1.2.0"
  date: "YYYY-MM-DD"
  old_run_id: "run_01d5efa12346789"
  new_run_id: "run_2e0defab2346789"
  verdict_required: true
  summary: "Change default version from 1.1.0 to 1.2.0 due to [reason]"
  default_version_change:
    old_default: "1.1.0"
    new_default: "1.2.0"
    justification: "Detailed business/technical reasoning"
```

---

**ENFORCEMENT**: This CHANGELOG is NORMATIVE per the governing contract. All entries are immutable after publication. CI will BLOCK merges for invalid entries.