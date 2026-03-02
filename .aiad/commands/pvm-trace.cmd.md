# /pvm-trace - Real-time Execution Tracing

**Command**: `/pvm-trace`
**Agent**: `pvm-executor`
**Domain**: Debugging
**Version**: 1.0.0

## Command Specification

```yaml
command-spec:
  name: "pvm-trace"
  description: "Real-time execution tracing and debugging for PVM programs"
  agent: "pvm-executor"
  domain: "debugging"
  version: "1.0.0"

  parameters:
    - name: "program"
      type: "file_path"
      required: true
      description: "Path to compiled PVM program"

    - name: "level"
      type: "enum"
      required: false
      default: "instruction"
      values: ["instruction", "operation", "workflow"]
      description: "Tracing granularity level"

    - name: "output"
      type: "string"
      required: false
      description: "Output file for trace data"

    - name: "real-time"
      type: "boolean"
      required: false
      default: true
      description: "Enable real-time trace display"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

```bash
# Real-time instruction tracing
/pvm-trace program.pvm

# Operation-level tracing to file
/pvm-trace program.pvm --level operation --output trace.log

# Workflow-level tracing (minimal overhead)
/pvm-trace program.pvm --level workflow --no-real-time
```

---

**Command Status**: ✅ **PRODUCTION READY**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
