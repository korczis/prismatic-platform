# /pvm-execute - Execute PVM Programs

**Command**: `/pvm-execute`
**Agent**: `pvm-executor`
**Domain**: Execution
**Version**: 1.0.0
**Created**: 2025-11-19

## Command Specification

```yaml
command-spec:
  name: "pvm-execute"
  description: "Execute compiled PVM programs with high performance, fault tolerance, and real-time monitoring"
  agent: "pvm-executor"
  domain: "execution"
  version: "1.0.0"

  # Command Parameters
  parameters:
    - name: "program"
      type: "file_path"
      required: true
      description: "Path to compiled PVM program file"
      validation: "must_exist"

    - name: "mode"
      type: "enum"
      required: false
      default: "parallel"
      values: ["sequential", "parallel"]
      description: "Execution mode for performance optimization"

    - name: "optimization"
      type: "enum"
      required: false
      default: "aggressive"
      values: ["none", "basic", "aggressive"]
      description: "Runtime optimization level"

    - name: "trace"
      type: "boolean"
      required: false
      default: false
      description: "Enable execution tracing for debugging"

    - name: "profile"
      type: "boolean"
      required: false
      default: false
      description: "Enable performance profiling"

    - name: "output"
      type: "string"
      required: false
      description: "Output file for execution results"

  # Performance Characteristics (STEROIDS MODE)
  performance:
    instruction_dispatch: "<1μs"
    throughput: ">100k ops/sec"
    parallel_speedup: "5-10x"
    fault_recovery: "<10ms"

  # Execution Options
  execution_options:
    fault_tolerance: true
    checkpoint_frequency: 100
    memory_pooling: true
    branch_prediction: true

  # Integration Points
  integrations:
    - "pvm-tracer"                    # Real-time tracing
    - "ir-pvm-profiler"              # Performance monitoring
    - "mycelium-orchestrator"         # Multi-agent coordination

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic Execution
```bash
/pvm-execute program.pvm
```

### High-Performance Execution
```bash
/pvm-execute program.pvm --mode parallel --optimization aggressive --profile
```

### Debug Execution with Tracing
```bash
/pvm-execute program.pvm --trace --output results.json
```

## Command Arguments

### Required Arguments
- **`<program>`**: Path to compiled PVM program

### Optional Flags
- **`--mode <type>`**: Execution mode (sequential, parallel)
- **`--optimization <level>`**: Optimization level (none, basic, aggressive)
- **`--trace`**: Enable execution tracing
- **`--profile`**: Enable performance profiling
- **`--output <path>`**: Output file path
- **`--no-fault-tolerance`**: Disable fault tolerance
- **`--checkpoints <n>`**: Checkpoint frequency (default: 100)

## Execution Modes

### Sequential Mode
- **Use Case**: Debugging, small programs
- **Performance**: Baseline (1x)
- **Memory**: Minimal usage
- **Features**: Full tracing support

### Parallel Mode (Default)
- **Use Case**: Production workloads
- **Performance**: 5-10x speedup
- **Memory**: Optimized pooling
- **Features**: Automatic parallelization

## Performance Optimizations

### Steroids Mode (Automatic)
```yaml
optimizations:
  instruction_dispatch_table: true   # O(1) operation lookup
  memory_pooling: true               # Pre-allocated memory pools
  branch_prediction: true            # Optimize hot paths
  fault_tolerance: true              # <10ms recovery time
```

## Success Criteria

- ✅ **Execution Success**: Program completes without errors
- ✅ **Performance**: Meets throughput and latency targets
- ✅ **Reliability**: Fault tolerance and recovery work correctly
- ✅ **Monitoring**: Accurate metrics and tracing data

---

**Command Status**: ✅ **PRODUCTION READY**
**Integration**: ✅ **AIAD COMPATIBLE**
**Performance**: 🚀 **STEROIDS ENABLED**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
