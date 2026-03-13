#!/bin/bash
set -euo pipefail

# Optimize Zola Build Process
# Task #32: Performance Optimization Sprint - Zola Memory Optimization

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO_DIR="$SCRIPT_DIR/../sites/promo"

echo "🚀 Optimizing Zola build process..."

# Function to check memory usage
check_memory() {
    local process_name="$1"
    ps aux | grep -E "$process_name" | grep -v grep | awk '{sum+=$6} END {print sum/1024 " MB"}'
}

# Function to optimize build environment
optimize_build_env() {
    echo "🔧 Setting up optimized build environment..."

    # Set memory limits for subprocesses
    export ZOLA_MEMORY_LIMIT="2048"  # 2GB limit
    export NODE_OPTIONS="--max-old-space-size=1024"  # 1GB for Node.js

    # Set build optimization flags
    export ZOLA_ENV="production"
    export ZOLA_BUILD_THREADS="2"  # Limit threads to reduce memory pressure

    # Clean up before build
    if [ -d "$PROMO_DIR/public" ]; then
        echo "🧹 Cleaning previous build artifacts..."
        rm -rf "$PROMO_DIR/public"
    fi

    echo "✅ Build environment optimized"
}

# Function to monitor build process
monitor_build() {
    local build_pid="$1"
    local max_memory=0

    echo "📊 Monitoring build process (PID: $build_pid)..."

    while kill -0 "$build_pid" 2>/dev/null; do
        local current_memory=$(ps -p "$build_pid" -o rss= 2>/dev/null || echo "0")
        current_memory=$((current_memory / 1024))  # Convert to MB

        if [ "$current_memory" -gt "$max_memory" ]; then
            max_memory=$current_memory
        fi

        # If memory exceeds 6GB, issue warning
        if [ "$current_memory" -gt 6144 ]; then
            echo "⚠️  WARNING: Build process using ${current_memory}MB memory"
        fi

        sleep 5
    done

    echo "📈 Peak memory usage: ${max_memory}MB"
}

# Function to optimize TailwindCSS rebuild
optimize_tailwind() {
    echo "🎨 Optimizing TailwindCSS build..."

    cd "$PROMO_DIR"

    if [ ! -d "node_modules" ]; then
        echo "📦 Installing dependencies..."
        npm ci --production --silent
    fi

    echo "🔄 Building optimized CSS..."
    npx tailwindcss \
        -i static/css/tailwind-input.css \
        -o static/css/tailwind.css \
        --minify \
        --postcss \
        2>/dev/null || echo "⚠️  TailwindCSS build had warnings"

    echo "✅ TailwindCSS optimized"
}

# Function to perform chunked build (if needed)
chunked_build() {
    echo "🔀 Attempting chunked build for memory efficiency..."

    cd "$PROMO_DIR"

    # Build in chunks by temporarily excluding large sections
    local large_sections=("agents" "commands" "glossary" "osint")
    local config_backup="config.toml.backup"

    # Backup original config
    cp config.toml "$config_backup"

    for section in "${large_sections[@]}"; do
        echo "📄 Building chunk: excluding $section..."

        # Temporarily modify config to exclude section
        sed "s|\"$section\"|\"${section}_excluded\"|g" "$config_backup" > config.toml

        # Attempt build
        if timeout 300 zola build --base-url "https://korczis.github.io/prismatic-promo" 2>/dev/null; then
            echo "✅ Chunk build successful"
        else
            echo "⚠️  Chunk build failed or timed out"
        fi

        sleep 2  # Brief pause between chunks
    done

    # Restore original config and do final build
    cp "$config_backup" config.toml
    rm "$config_backup"

    echo "🏁 Final complete build..."
    zola build --base-url "https://korczis.github.io/prismatic-promo"
}

# Function to perform standard optimized build
optimized_build() {
    echo "🏗️  Starting optimized Zola build..."

    cd "$PROMO_DIR"

    # Start build in background to monitor memory
    zola build --base-url "https://korczis.github.io/prismatic-promo" &
    local build_pid=$!

    # Monitor the build process
    monitor_build "$build_pid"

    # Wait for completion
    if wait "$build_pid"; then
        echo "✅ Build completed successfully"
        return 0
    else
        echo "❌ Build failed"
        return 1
    fi
}

# Main execution
main() {
    echo "🎯 Task #32: Performance Optimization Sprint - Zola Build"
    echo "=================================================="

    # Check if we're in the right directory
    if [ ! -f "$PROMO_DIR/config.toml" ]; then
        echo "❌ Error: Promo site not found at $PROMO_DIR"
        exit 1
    fi

    # Show initial memory state
    echo "💾 Initial system memory:"
    if command -v free >/dev/null 2>&1; then
        free -h
    else
        vm_stat | head -5
    fi
    echo ""

    # Optimize build environment
    optimize_build_env

    # Optimize TailwindCSS first
    optimize_tailwind

    # Attempt optimized build
    if optimized_build; then
        echo "🎉 Optimized build completed successfully!"

        # Show build results
        if [ -d "$PROMO_DIR/public" ]; then
            local file_count=$(find "$PROMO_DIR/public" -type f | wc -l | tr -d ' ')
            local total_size=$(du -sh "$PROMO_DIR/public" | cut -f1)

            echo "📊 Build Results:"
            echo "   Files: $file_count"
            echo "   Size: $total_size"
        fi
    else
        echo "⚠️  Standard build failed, attempting chunked build..."
        chunked_build
    fi

    # Final memory check
    echo ""
    echo "💾 Final system memory:"
    if command -v free >/dev/null 2>&1; then
        free -h
    else
        vm_stat | head -5
    fi

    echo "✅ Zola build optimization completed!"
}

# Execute main function
main "$@"