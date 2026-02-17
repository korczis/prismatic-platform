---
name: pvm-compile
description: yaml
---

# /pvm-compile - Compile IR to PVM

**Command**: `/pvm-compile`
**Agent**: `pvm-compiler`
**Domain**: Compilation
**Version**: 1.0.0

## Command Specification

```yaml
command-spec:
  name: "pvm-compile"
  description: "Compile validated IR to optimized PVM bytecode"
  agent: "pvm-compiler"
  domain: "compilation"
  version: "1.0.0"

  parameters:
    - name: "input"
      type: "file_path"
      required: true
      description: "Path to IR program file"

    - name: "output"
      type: "string"
      required: false
      description: "Output path for compiled PVM bytecode"

    - name: "optimization"
      type: "enum"
      required: false
      default: "aggressive"
      values: ["none", "basic", "aggressive"]
      description: "Compilation optimization level"
```

## Usage Examples

```bash
# Basic compilation
/pvm-compile program.ir

# Aggressive optimization
/pvm-compile program.ir --optimization aggressive --output optimized.pvm

# Development compilation (fast)
/pvm-compile program.ir --optimization none
```

---

**Command Status**: ✅ **PRODUCTION READY**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
