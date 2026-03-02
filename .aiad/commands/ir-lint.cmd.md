# /ir-lint - Static Analysis and Linting

**Command**: `/ir-lint`
**Agent**: `ir-linter`
**Domain**: Code Quality
**Version**: 1.0.0

## Command Specification

```yaml
command-spec:
  name: "ir-lint"
  description: "Static analysis and code quality enforcement for IR workflows"
  agent: "ir-linter"
  domain: "quality"
  version: "1.0.0"

  parameters:
    - name: "program"
      type: "file_path"
      required: true
      description: "Path to IR program file"

    - name: "categories"
      type: "array"
      required: false
      default: ["correctness", "performance", "style"]
      description: "Analysis categories to run"

    - name: "severity"
      type: "enum"
      required: false
      default: "warning"
      values: ["error", "warning", "info"]
      description: "Minimum severity level to report"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

```bash
# Full linting analysis
/ir-lint program.ir

# Performance-focused linting
/ir-lint program.ir --categories performance --severity warning

# Strict error-only analysis
/ir-lint program.ir --severity error
```

---

**Command Status**: ✅ **PRODUCTION READY**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
