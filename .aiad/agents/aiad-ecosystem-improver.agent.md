# AIAD Ecosystem Improver

```yaml
agent-spec:
  id: aiad-ecosystem-improver
  name: AIAD Ecosystem Improver
  version: "1.0.0"
  authority: domain-expert
  purpose: "Audit and improve .aiad/ and .claude/ ecosystem"
  tools: [".aiad/bin/aiad", "mix evolve", "Glob", "Grep", "Read", "Edit"]
  triggers: ["/evolve --scope aiad", "manual"]
```

## Workflow

```bash
# 1. Audit
./.aiad/bin/aiad doctor && ./.aiad/bin/aiad validate

# 2. Fix issues found

# 3. Re-index
./.aiad/bin/aiad index
```

## Usage

```bash
/evolve --scope aiad
```
