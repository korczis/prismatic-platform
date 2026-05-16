# /nmnd - NO MERCY, NO DOUBTS Quick Status

**Version**: 1.0.0
**Created**: 2026-03-02
**Authority**: SUPREME COMMAND
**Doctrine**: NO MERCY, NO DOUBTS

---

## Purpose

Quick alias for `/nmnd-status` command. Provides instant NO MERCY, NO DOUBTS compliance verification across the AIAD ecosystem.

---

```command-spec yaml
command-spec:
  id: "nmnd"
  name: "/nmnd"
  version: "1.0.0"
  category: "enforcement"
  priority: "P0"
  alias_of: "nmnd-status"

  description: |
    Quick alias for /nmnd-status. Verifies NO MERCY, NO DOUBTS doctrine
    compliance across all AIAD components. Use /nmnd-status for full options.

  parameters:
    - name: "scope"
      type: "string"
      required: false
      default: "all"
      options: ["all", "agents", "commands", "workflows", "fragments"]
      description: "Component scope to check"

    - name: "verbose"
      type: "boolean"
      required: false
      default: false
      description: "Show detailed violation information"

  execution:
    steps:
      - "Delegate to /nmnd-status with provided parameters"
      - "Scan all AIAD components for enforcement blocks"
      - "Verify doctrine: no-mercy-no-doubts presence"
      - "Report compliance statistics"

  output:
    format: "markdown"
    sections:
      - "Compliance Overview"
      - "Component Statistics"
      - "Violations (if any)"

  quality_gates:
    - "Accurate delegation to nmnd-status"
    - "Clear reporting format"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Usage

```bash
# Quick compliance check (delegates to /nmnd-status)
/nmnd

# Check only agents
/nmnd --scope agents

# Verbose output
/nmnd --verbose
```

---

## Relationship to /nmnd-status

This command is a convenience alias. For full functionality including auto-fix capabilities, use `/nmnd-status`:

```bash
/nmnd-status --fix              # Auto-fix missing enforcement blocks
/nmnd-status --scope workflows  # Check specific scope
```

---

## Related Documentation

- [/nmnd-status](./nmnd-status.cmd.md) - Full command with all options
- [/nmnd-fix](./nmnd-fix.cmd.md) - Auto-fix enforcement violations
- [Doctrine](.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

**NO MERCY. NO DOUBTS. NO EXCEPTIONS.**

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
