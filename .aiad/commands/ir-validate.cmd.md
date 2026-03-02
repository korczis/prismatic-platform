# /ir-validate - Validate IR Programs

**Command**: `/ir-validate`
**Agent**: `ir-validator`
**Domain**: Quality Assurance
**Version**: 1.0.0

## Command Specification

```yaml
command-spec:
  name: "ir-validate"
  description: "Comprehensive validation of IR workflows with DAG analysis and type safety"
  agent: "ir-validator"
  domain: "quality"
  version: "1.0.0"

  parameters:
    - name: "program"
      type: "file_path"
      required: true
      description: "Path to IR program file"

    - name: "mode"
      type: "enum"
      required: false
      default: "standard"
      values: ["fast", "standard", "strict"]
      description: "Validation thoroughness level"

    - name: "security"
      type: "boolean"
      required: false
      default: false
      description: "Enable security vulnerability checks"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

```bash
# Basic validation
/ir-validate program.ir

# Strict validation with security checks
/ir-validate program.ir --mode strict --security

# Fast validation for development
/ir-validate program.ir --mode fast
```

---

**Command Status**: ✅ **PRODUCTION READY**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
