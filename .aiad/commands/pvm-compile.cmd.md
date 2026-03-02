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

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
