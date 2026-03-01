#!/bin/bash
set -euo pipefail

# validate-benchmarks.sh - Validate benchmark coverage for performance-critical Elixir modules
#
# This script ensures that performance-critical modules have corresponding benchmarks
# in the bench/ directory following the same path structure as lib/

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🔍 Validating benchmark coverage for performance-critical modules...${NC}"

# Create bench directory if it doesn't exist
mkdir -p bench

# Performance-critical module patterns (add more as needed)
PERFORMANCE_CRITICAL_PATTERNS=(
    "*.ex:.*query.*"
    "*.ex:.*search.*"
    "*.ex:.*process.*large.*"
    "*.ex:.*calculate.*"
    "*.ex:.*transform.*"
    "*.ex:.*batch.*"
    "*.ex:.*stream.*"
    "*.ex:.*aggregate.*"
    "*.ex:.*sort.*"
    "*.ex:.*filter.*"
    "*.ex:.*encode.*"
    "*.ex:.*decode.*"
    "*.ex:.*parse.*"
)

VIOLATIONS=0
CHECKED=0
BENCHMARKED=0

# Function to check if a module needs benchmarks
needs_benchmarks() {
    local file="$1"
    local content=$(cat "$file")

    # Check for performance-critical function names
    if echo "$content" | grep -qiE "(query|search|process_large|calculate|transform|batch|stream|aggregate|sort|filter|encode|decode|parse)"; then
        return 0  # needs benchmarks
    fi

    # Check for performance annotations
    if echo "$content" | grep -qE "@performance.*critical|@benchmark.*required"; then
        return 0  # needs benchmarks
    fi

    return 1  # doesn't need benchmarks
}

# Function to get expected benchmark path
get_benchmark_path() {
    local lib_file="$1"
    echo "$lib_file" | sed 's|^lib/|bench/lib/|; s|\.ex$|_bench.exs|'
}

# Function to validate benchmark file
validate_benchmark_file() {
    local bench_file="$1"
    local module_name="$2"

    if [[ ! -f "$bench_file" ]]; then
        return 1
    fi

    local content=$(cat "$bench_file")

    # Check if benchmark file contains Benchee.run
    if ! echo "$content" | grep -q "Benchee.run"; then
        echo -e "${YELLOW}⚠️  Benchmark file exists but doesn't use Benchee.run: $bench_file${NC}"
        return 1
    fi

    # Check if benchmark references the module
    if ! echo "$content" | grep -q "$module_name"; then
        echo -e "${YELLOW}⚠️  Benchmark file doesn't reference module $module_name: $bench_file${NC}"
        return 1
    fi

    return 0
}

echo -e "${BLUE}📊 Scanning lib/ for performance-critical modules...${NC}"

# Find all Elixir files in lib/
while IFS= read -r -d '' file; do
    CHECKED=$((CHECKED + 1))

    # Skip if file doesn't need benchmarks
    if ! needs_benchmarks "$file"; then
        continue
    fi

    # Extract module name
    MODULE_NAME=$(grep -m1 "defmodule" "$file" | sed 's/.*defmodule \([A-Za-z0-9_.]*\).*/\1/')

    # Get expected benchmark file path
    BENCH_FILE=$(get_benchmark_path "$file")

    echo -e "${BLUE}🔍 Checking: $file -> $BENCH_FILE${NC}"

    if validate_benchmark_file "$BENCH_FILE" "$MODULE_NAME"; then
        BENCHMARKED=$((BENCHMARKED + 1))
        echo -e "${GREEN}✅ Benchmark found: $BENCH_FILE${NC}"
    else
        VIOLATIONS=$((VIOLATIONS + 1))
        echo -e "${RED}❌ Missing or invalid benchmark for performance-critical module: $file${NC}"
        echo -e "${YELLOW}   Expected: $BENCH_FILE${NC}"

        # Create template benchmark file
        mkdir -p "$(dirname "$BENCH_FILE")"
        if [[ ! -f "$BENCH_FILE" ]]; then
            cat > "$BENCH_FILE" << EOF
# Benchmark for $MODULE_NAME
#
# Run with: mix run $BENCH_FILE

Mix.install([
  {:benchee, "~> 1.0"}
])

# Add your module path to load path if needed
# Code.prepend_path("_build/dev/lib/your_app/ebin")

# Sample data for benchmarks
sample_data = %{
  small: [],      # Small dataset
  medium: [],     # Medium dataset
  large: []       # Large dataset
}

Benchee.run(
  %{
    # Add your benchmark functions here
    "function_name_small" => fn -> $MODULE_NAME.your_function(sample_data.small) end,
    "function_name_medium" => fn -> $MODULE_NAME.your_function(sample_data.medium) end,
    "function_name_large" => fn -> $MODULE_NAME.your_function(sample_data.large) end
  },
  time: 10,
  memory_time: 2,
  formatters: [
    Benchee.Formatters.HTML,
    Benchee.Formatters.Console
  ],
  html: %{file: "bench/results/$(basename "$BENCH_FILE" .exs).html"}
)
EOF
            echo -e "${YELLOW}📝 Created template benchmark: $BENCH_FILE${NC}"
        fi
    fi

done < <(find lib/ -name "*.ex" -type f -print0)

# Summary
echo -e "\n${BLUE}📈 Benchmark Coverage Summary:${NC}"
echo -e "${BLUE}Total modules checked: $CHECKED${NC}"
echo -e "${GREEN}Modules with benchmarks: $BENCHMARKED${NC}"
echo -e "${RED}Modules missing benchmarks: $VIOLATIONS${NC}"

if [[ $VIOLATIONS -gt 0 ]]; then
    echo -e "\n${RED}❌ Benchmark validation failed!${NC}"
    echo -e "${YELLOW}💡 To fix:${NC}"
    echo -e "   1. Implement benchmarks in the missing files"
    echo -e "   2. Use the generated templates as starting points"
    echo -e "   3. Ensure benchmarks use Benchee.run and reference the correct module"
    echo -e "   4. Run: mix run bench/lib/path/to/your_module_bench.exs"
    exit 1
else
    echo -e "\n${GREEN}✅ All performance-critical modules have benchmarks!${NC}"
    exit 0
fi