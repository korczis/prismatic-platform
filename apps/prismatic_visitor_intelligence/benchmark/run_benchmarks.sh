#!/bin/bash

# HAWKEYE v2.0 Performance Benchmark Runner
# =========================================
# COSMIC CLEARANCE - Performance Excellence

set -e

echo ""
echo "🚀 HAWKEYE v2.0 PERFORMANCE BENCHMARKS"
echo "======================================"
echo ""

# Default values
TIME=10
WARMUP=2
PARALLEL=4
MODULE=""
VERBOSE=false

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --quick|-q)
      TIME=5
      WARMUP=1
      echo "⚡ Quick mode: 5s benchmarks"
      shift
      ;;
    --thorough|-t)
      TIME=30
      WARMUP=5
      echo "🔬 Thorough mode: 30s benchmarks"
      shift
      ;;
    --module|-m)
      MODULE="$2"
      echo "🎯 Module: $MODULE"
      shift 2
      ;;
    --verbose|-v)
      VERBOSE=true
      shift
      ;;
    --help|-h)
      echo "Usage: $0 [options]"
      echo ""
      echo "Options:"
      echo "  -q, --quick       Quick benchmarks (5s)"
      echo "  -t, --thorough    Thorough benchmarks (30s)"
      echo "  -m, --module NAME Run specific module"
      echo "  -v, --verbose     Verbose output"
      echo "  -h, --help        Show this help"
      echo ""
      echo "Modules:"
      echo "  feature_extractor"
      echo "  role_inference"
      echo "  candidate_scorer"
      echo "  e2e_pipeline"
      echo ""
      echo "Examples:"
      echo "  $0                    # Run all benchmarks (10s)"
      echo "  $0 --quick            # Quick run (5s)"
      echo "  $0 --thorough         # Thorough run (30s)"
      echo "  $0 -m feature_extractor  # Single module"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      echo "Use --help for usage information"
      exit 1
      ;;
  esac
done

# Navigate to project root
cd "$(dirname "$0")/../../.."

# Install dependencies if needed
echo "📦 Checking dependencies..."
mix deps.get

# Run benchmarks
echo ""
echo "⏱️  Configuration:"
echo "  • Time: ${TIME}s"
echo "  • Warmup: ${WARMUP}s"
echo "  • Parallel: ${PARALLEL}"
if [ -n "$MODULE" ]; then
  echo "  • Module: ${MODULE}"
fi
echo ""

# Build command
CMD="mix hawkeye.benchmark --time $TIME --warmup $WARMUP --parallel $PARALLEL"

if [ -n "$MODULE" ]; then
  CMD="$CMD --module $MODULE"
fi

if [ "$VERBOSE" = true ]; then
  CMD="$CMD --verbose"
fi

# Execute benchmarks
echo "🏃 Running benchmarks..."
echo "Command: $CMD"
echo ""

eval $CMD

# Open results if on macOS
if [[ "$OSTYPE" == "darwin"* ]]; then
  echo ""
  echo "📊 Opening results in browser..."
  open "apps/prismatic_visitor_intelligence/benchmark/results/hawkeye_v2_benchmarks.html"
else
  echo ""
  echo "📊 Results available at:"
  echo "   benchmark/results/hawkeye_v2_benchmarks.html"
fi

echo ""
echo "✅ Benchmarks completed!"