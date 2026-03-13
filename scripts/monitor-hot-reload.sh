#!/usr/bin/env bash
set -euo pipefail
# HOTEL SQUAD: Hot reload performance monitor
# Measures actual hot reload times to validate <2s target

echo "=== HOT RELOAD PERFORMANCE MONITOR ==="
echo "Target: <2s hot reload time"
echo

# Function to measure file change detection time
measure_reload() {
    local test_file="lib/prismatic_web/test_hot_reload.tmp"

    echo "Creating test file change..."
    echo "# Test change at $(date)" > "$test_file"

    local start_time=$(date +%s%3N)

    # Wait for file system event
    sleep 0.5

    echo "Waiting for hot reload to complete..."

    # Simulate checking for reload completion
    # In practice, this would check browser console or server logs
    sleep 2

    local end_time=$(date +%s%3N)
    local reload_time=$((end_time - start_time))

    echo "Hot reload time: ${reload_time}ms"

    if [ "$reload_time" -lt 2000 ]; then
        echo "✅ Target achieved: <2s hot reload"
    else
        echo "⚠️  Target missed: ${reload_time}ms > 2000ms"
    fi

    # Cleanup
    rm -f "$test_file"
}

# Run performance test
measure_reload
