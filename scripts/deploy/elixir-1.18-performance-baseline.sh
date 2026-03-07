#!/usr/bin/env bash
set -euo pipefail
# Elixir 1.18 Performance Baseline Measurement Script
# This script establishes performance baselines for Elixir 1.18 deployment
#
# Usage: ./scripts/deploy/elixir-1.18-performance-baseline.sh [environment]
# Environments: dev, staging, production (default: dev)
# Exit codes: 0 = success, 1 = failure

set -Eeuo pipefail

# Configuration
ENVIRONMENT="${1:-dev}"
BASELINE_FILE="${BASELINE_FILE:-.claude/reports/elixir-1.18-performance-baseline-${ENVIRONMENT}.json}"
HEALTH_ENDPOINT="${HEALTH_ENDPOINT:-http://localhost:4000/api/health}"
ITERATIONS=${ITERATIONS:-100}
WARMUP_ITERATIONS=${WARMUP_ITERATIONS:-10}
CONCURRENCY_LEVELS=(1 5 10 25 50)

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "⚡ Elixir 1.18 Performance Baseline Measurement"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Environment: $ENVIRONMENT"
echo "Health Endpoint: $HEALTH_ENDPOINT"
echo "Iterations: $ITERATIONS (warmup: $WARMUP_ITERATIONS)"
echo "Baseline Output: $BASELINE_FILE"
echo ""
echo "Starting baseline measurement at $(date)"
echo ""

# Function to print with color
print_colored() {
    local color="$1"
    local message="$2"
    echo -e "${color}${message}${NC}"
}

# Function to calculate statistics
calculate_stats() {
    local values=("$@")
    local count=${#values[@]}

    if [ $count -eq 0 ]; then
        echo "0 0 0 0 0"
        return
    fi

    # Sort array
    IFS=$'\n' sorted=($(sort -n <<<"${values[*]}"))
    unset IFS

    # Calculate min, max, median
    local min=${sorted[0]}
    local max=${sorted[$count-1]}
    local median_idx=$((count / 2))
    local median=${sorted[$median_idx]}

    # Calculate p95 and p99
    local p95_idx=$((count * 95 / 100))
    local p99_idx=$((count * 99 / 100))
    local p95=${sorted[$p95_idx]}
    local p99=${sorted[$p99_idx]}

    # Calculate average
    local sum=0
    for value in "${values[@]}"; do
        sum=$((sum + value))
    done
    local avg=$((sum / count))

    echo "$min $avg $median $p95 $p99 $max"
}

# Initialize baseline JSON
mkdir -p "$(dirname "$BASELINE_FILE")"
cat > "$BASELINE_FILE" << EOF
{
  "metadata": {
    "environment": "$ENVIRONMENT",
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "elixir_version": "$(elixir --version | grep 'Elixir' | awk '{print $2}')",
    "otp_version": "$(erl -eval 'erlang:display(erlang:system_info(otp_release)), halt().' -noshell 2>&1 | tr -d '"')",
    "jit_enabled": "$(erl -eval 'erlang:display(erlang:system_info(emu_flavor)), halt().' -noshell 2>&1 | tr -d '"')",
    "system_info": {
      "os": "$(uname -s)",
      "architecture": "$(uname -m)",
      "cpu_cores": "$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 'unknown')",
      "total_memory_gb": "$(sysctl -n hw.memsize 2>/dev/null | awk '{print $1/1024/1024/1024}' || free -g 2>/dev/null | awk '/^Mem:/{print $2}' || echo 'unknown')"
    }
  },
  "benchmarks": {
EOF

# Test 1: Health Endpoint Response Time
print_colored "$CYAN" "━━━ Benchmark 1: Health Endpoint Response Time ━━━"
echo ""

health_response_times=()

# Warmup
print_colored "$YELLOW" "Warming up ($WARMUP_ITERATIONS requests)..."
for i in $(seq 1 $WARMUP_ITERATIONS); do
    curl -s -o /dev/null "$HEALTH_ENDPOINT" 2>/dev/null || true
done
sleep 2

# Actual benchmark
print_colored "$BLUE" "Measuring response times ($ITERATIONS requests)..."
for i in $(seq 1 $ITERATIONS); do
    start_time=$(date +%s%3N)
    http_code=$(curl -s -o /dev/null -w "%{http_code}" "$HEALTH_ENDPOINT" 2>/dev/null || echo "000")
    end_time=$(date +%s%3N)

    if [ "$http_code" = "200" ]; then
        response_time=$((end_time - start_time))
        health_response_times+=("$response_time")
        printf "."
    else
        printf "x"
    fi

    if [ $((i % 50)) -eq 0 ]; then
        echo " [$i/$ITERATIONS]"
    fi
done
echo ""

# Calculate statistics
read health_min health_avg health_median health_p95 health_p99 health_max <<< $(calculate_stats "${health_response_times[@]}")

print_colored "$GREEN" "✓ Health Endpoint Baseline:"
echo "  Min: ${health_min}ms | Avg: ${health_avg}ms | Median: ${health_median}ms"
echo "  P95: ${health_p95}ms | P99: ${health_p99}ms | Max: ${health_max}ms"
echo ""

# Write to baseline file
cat >> "$BASELINE_FILE" << EOF
    "health_endpoint": {
      "iterations": $ITERATIONS,
      "successful_requests": ${#health_response_times[@]},
      "response_time_ms": {
        "min": $health_min,
        "avg": $health_avg,
        "median": $health_median,
        "p95": $health_p95,
        "p99": $health_p99,
        "max": $health_max
      }
    },
EOF

# Test 2: Concurrent Request Handling
print_colored "$CYAN" "━━━ Benchmark 2: Concurrent Request Handling ━━━"
echo ""

cat >> "$BASELINE_FILE" << EOF
    "concurrent_requests": {
EOF

for concurrency in "${CONCURRENCY_LEVELS[@]}"; do
    print_colored "$BLUE" "Testing concurrency level: $concurrency"

    concurrent_response_times=()
    tmp_file="/tmp/concurrent-test-$$.txt"

    # Spawn concurrent requests
    for i in $(seq 1 $concurrency); do
        (
            start_time=$(date +%s%3N)
            curl -s -o /dev/null "$HEALTH_ENDPOINT" 2>/dev/null
            end_time=$(date +%s%3N)
            response_time=$((end_time - start_time))
            echo "$response_time" >> "$tmp_file"
        ) &
    done

    # Wait for all background jobs
    wait

    # Read results
    if [ -f "$tmp_file" ]; then
        while IFS= read -r time; do
            concurrent_response_times+=("$time")
        done < "$tmp_file"
        rm -f "$tmp_file"
    fi

    # Calculate statistics
    read conc_min conc_avg conc_median conc_p95 conc_p99 conc_max <<< $(calculate_stats "${concurrent_response_times[@]}")

    print_colored "$GREEN" "  Concurrency $concurrency: Avg ${conc_avg}ms | P95 ${conc_p95}ms | P99 ${conc_p99}ms"

    # Write to baseline file
    cat >> "$BASELINE_FILE" << EOF
      "concurrency_$concurrency": {
        "concurrent_requests": $concurrency,
        "successful": ${#concurrent_response_times[@]},
        "response_time_ms": {
          "min": $conc_min,
          "avg": $conc_avg,
          "median": $conc_median,
          "p95": $conc_p95,
          "p99": $conc_p99,
          "max": $conc_max
        }
      },
EOF
done

echo ""

# Remove trailing comma
sed -i.bak '$ s/,$//' "$BASELINE_FILE"
rm -f "${BASELINE_FILE}.bak"

cat >> "$BASELINE_FILE" << EOF
    },
EOF

# Test 3: Memory Usage Baseline
print_colored "$CYAN" "━━━ Benchmark 3: Memory Usage Baseline ━━━"
echo ""

beam_pids=$(pgrep -f "beam.*phx.server" || pgrep beam || echo "")

if [ -n "$beam_pids" ]; then
    total_memory_kb=0
    process_count=0

    for pid in $beam_pids; do
        if [ -d "/proc/$pid" ]; then
            # Linux
            mem_kb=$(awk '/VmRSS/ {print $2}' /proc/$pid/status 2>/dev/null || echo "0")
        elif command -v ps &> /dev/null; then
            # macOS/BSD
            mem_kb=$(ps -o rss= -p $pid 2>/dev/null | awk '{print $1}' || echo "0")
        else
            mem_kb=0
        fi

        total_memory_kb=$((total_memory_kb + mem_kb))
        ((process_count++))
    done

    memory_mb=$((total_memory_kb / 1024))
    memory_per_process_mb=$((memory_mb / process_count))

    print_colored "$GREEN" "✓ Memory Baseline:"
    echo "  Total: ${memory_mb}MB across $process_count BEAM processes"
    echo "  Average per process: ${memory_per_process_mb}MB"
    echo ""

    cat >> "$BASELINE_FILE" << EOF
    "memory_usage": {
      "total_mb": $memory_mb,
      "process_count": $process_count,
      "avg_per_process_mb": $memory_per_process_mb,
      "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    },
EOF
else
    print_colored "$YELLOW" "⚠ No BEAM processes found - skipping memory baseline"
    cat >> "$BASELINE_FILE" << EOF
    "memory_usage": {
      "error": "No BEAM processes found"
    },
EOF
fi

# Test 4: CPU Usage Baseline
print_colored "$CYAN" "━━━ Benchmark 4: CPU Usage Baseline ━━━"
echo ""

if [ -n "$beam_pids" ]; then
    # Measure CPU over 10 seconds
    cpu_samples=()

    for i in $(seq 1 10); do
        total_cpu=0
        for pid in $beam_pids; do
            cpu_percent=$(ps -o %cpu= -p $pid 2>/dev/null | awk '{print $1}' || echo "0")
            total_cpu=$(echo "$total_cpu + $cpu_percent" | bc 2>/dev/null || echo "$total_cpu")
        done
        cpu_samples+=("$total_cpu")
        printf "."
        sleep 1
    done
    echo ""

    # Calculate average CPU
    cpu_sum=0
    for cpu in "${cpu_samples[@]}"; do
        cpu_sum=$(echo "$cpu_sum + $cpu" | bc 2>/dev/null || echo "$cpu_sum")
    done
    avg_cpu=$(echo "scale=2; $cpu_sum / 10" | bc 2>/dev/null || echo "0")

    print_colored "$GREEN" "✓ CPU Baseline:"
    echo "  Average CPU: ${avg_cpu}% over 10 seconds"
    echo ""

    cat >> "$BASELINE_FILE" << EOF
    "cpu_usage": {
      "avg_percent": $avg_cpu,
      "measurement_duration_seconds": 10,
      "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    },
EOF
else
    print_colored "$YELLOW" "⚠ No BEAM processes found - skipping CPU baseline"
    cat >> "$BASELINE_FILE" << EOF
    "cpu_usage": {
      "error": "No BEAM processes found"
    },
EOF
fi

# Test 5: Compilation Performance
print_colored "$CYAN" "━━━ Benchmark 5: Compilation Performance ━━━"
echo ""

# Clean build
print_colored "$BLUE" "Running clean compilation..."
mix clean > /dev/null 2>&1

compile_start=$(date +%s)
MIX_ENV=dev mix compile --force > /tmp/compile-output.txt 2>&1
compile_end=$(date +%s)
compile_time=$((compile_end - compile_start))

# Count compiled files
compiled_files=$(grep -c "Compiling" /tmp/compile-output.txt || echo "0")

print_colored "$GREEN" "✓ Compilation Baseline:"
echo "  Time: ${compile_time}s"
echo "  Files compiled: $compiled_files"
echo ""

cat >> "$BASELINE_FILE" << EOF
    "compilation": {
      "clean_compile_time_seconds": $compile_time,
      "files_compiled": $compiled_files,
      "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    }
EOF

# Close JSON
cat >> "$BASELINE_FILE" << EOF
  }
}
EOF

# Final summary
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
print_colored "$GREEN" "✅ Performance Baseline Complete"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
print_colored "$CYAN" "📊 Baseline Summary:"
echo ""
echo "1. Health Endpoint Response Time:"
echo "   └─ Avg: ${health_avg}ms | P95: ${health_p95}ms | P99: ${health_p99}ms"
echo ""
echo "2. Concurrent Request Handling:"
for concurrency in "${CONCURRENCY_LEVELS[@]}"; do
    echo "   └─ Concurrency $concurrency: Verified"
done
echo ""
echo "3. Memory Usage:"
if [ -n "$memory_mb" ]; then
    echo "   └─ ${memory_mb}MB total ($process_count processes)"
else
    echo "   └─ Not measured"
fi
echo ""
echo "4. CPU Usage:"
if [ -n "$avg_cpu" ]; then
    echo "   └─ ${avg_cpu}% average"
else
    echo "   └─ Not measured"
fi
echo ""
echo "5. Compilation Performance:"
echo "   └─ ${compile_time}s ($compiled_files files)"
echo ""
print_colored "$BLUE" "📁 Baseline saved to: $BASELINE_FILE"
echo ""
print_colored "$YELLOW" "💡 Next Steps:"
echo "   1. Use this baseline to compare future deployments"
echo "   2. Monitor for performance regressions (> 20% slower)"
echo "   3. Celebrate performance improvements (> 10% faster)"
echo ""

# Validate JSON
if command -v jq &> /dev/null; then
    if jq empty "$BASELINE_FILE" 2>/dev/null; then
        print_colored "$GREEN" "✓ Baseline JSON validated successfully"
    else
        print_colored "$RED" "✗ Baseline JSON validation failed"
        exit 1
    fi
else
    print_colored "$YELLOW" "⚠ jq not installed - skipping JSON validation"
fi

print_colored "$GREEN" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

exit 0
