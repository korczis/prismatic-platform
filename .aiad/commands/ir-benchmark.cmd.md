# /ir-benchmark - Performance Benchmarking

**Command**: `/ir-benchmark`
**Agent**: `ir-pvm-profiler`
**Domain**: Performance Analysis
**Version**: 1.0.0
**Created**: 2025-11-19

## Command Specification

```yaml
command-spec:
  name: "ir-benchmark"
  description: "Comprehensive performance benchmarking and analysis for IR/PVM workflows with optimization recommendations"
  agent: "ir-pvm-profiler"
  domain: "performance"
  version: "1.0.0"

  # Command Parameters
  parameters:
    - name: "target"
      type: "file_path"
      required: true
      description: "IR or PVM program file to benchmark"

    - name: "iterations"
      type: "integer"
      required: false
      default: 10
      description: "Number of benchmark iterations"

    - name: "mode"
      type: "enum"
      required: false
      default: "comprehensive"
      values: ["quick", "standard", "comprehensive"]
      description: "Benchmark depth and analysis level"

    - name: "compare"
      type: "file_path"
      required: false
      description: "Compare against another program file"

    - name: "profile"
      type: "boolean"
      required: false
      default: true
      description: "Include detailed profiling analysis"

    - name: "report"
      type: "string"
      required: false
      description: "Generate detailed report file"

  # Performance Analysis
  analysis_categories:
    - "execution_time"               # Timing analysis
    - "memory_usage"                 # Memory profiling
    - "instruction_analysis"         # Instruction-level analysis
    - "bottleneck_detection"         # Performance bottlenecks
    - "optimization_recommendations" # Optimization suggestions

  # Integration Points
  integrations:
    - "pvm-executor"                 # Execute benchmark programs
    - "ir-validator"                 # Validate benchmark targets
    - "pvm-compiler"                 # Compile IR for benchmarking
```

## Usage Examples

### Quick Benchmark
```bash
/ir-benchmark program.ir --mode quick
```

### Comprehensive Analysis
```bash
/ir-benchmark program.ir --mode comprehensive --iterations 50 --report analysis.json
```

### Comparative Benchmarking
```bash
/ir-benchmark optimized.ir --compare original.ir --iterations 25
```

## Benchmark Modes

### Quick Mode (30 seconds)
- **Iterations**: 3-5 runs
- **Analysis**: Basic timing and memory
- **Use Case**: Development feedback

### Standard Mode (2-5 minutes)
- **Iterations**: 10-20 runs
- **Analysis**: Detailed profiling
- **Use Case**: Performance validation

### Comprehensive Mode (10-30 minutes)
- **Iterations**: 50-100 runs
- **Analysis**: Statistical analysis, bottleneck detection
- **Use Case**: Production optimization

## Performance Metrics

### Execution Metrics
```yaml
execution_analysis:
  total_time_ms: 245.7
  instruction_count: 15_742
  instructions_per_second: 64_123
  parallel_efficiency: 0.87
  memory_peak_mb: 67.3
```

### Bottleneck Analysis
```yaml
bottlenecks:
  - instruction: "store_operation"
    time_percentage: 34.2
    optimization_potential: "high"
    recommendations: ["batch store operations", "async writes"]
```

---

**Command Status**: ✅ **PRODUCTION READY**
**Integration**: ✅ **AIAD COMPATIBLE**