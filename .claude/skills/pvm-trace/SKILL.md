---
name: pvm-trace
description: yaml
---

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

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
