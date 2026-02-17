---
name: ir-validate
description: yaml
---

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

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
