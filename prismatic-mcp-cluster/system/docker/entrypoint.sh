#!/bin/bash
set -e

# Prismatic MCP Cluster Docker Entrypoint

echo "Starting Prismatic MCP Cluster..."
echo "Node: $RELEASE_NODE"
echo "HTTP Port: $PRISMATIC_MCP_CLUSTER_HTTP_PORT"
echo "Log Level: $PRISMATIC_MCP_CLUSTER_LOG_LEVEL"

# Set cookie if not provided
if [ -z "$RELEASE_COOKIE" ]; then
    export RELEASE_COOKIE="prismatic-mcp-cluster-$(openssl rand -hex 16)"
    echo "Generated cookie: $RELEASE_COOKIE"
fi

# Ensure log directory exists
mkdir -p /app/log

# Wait for network connectivity (useful in Docker Compose)
if [ -n "$WAIT_FOR_HOST" ]; then
    echo "Waiting for $WAIT_FOR_HOST to be available..."
    while ! nc -z "$WAIT_FOR_HOST" "${WAIT_FOR_PORT:-80}"; do
        sleep 1
    done
    echo "$WAIT_FOR_HOST is available"
fi

# Set up clustering based on environment
if [ "$PRISMATIC_MCP_CLUSTER_CLUSTER_STRATEGY" = "kubernetes" ]; then
    echo "Using Kubernetes clustering strategy"
    export RELEASE_DISTRIBUTION=name
    export RELEASE_NODE="prismatic_mcp_cluster@$(hostname -f)"
elif [ "$PRISMATIC_MCP_CLUSTER_CLUSTER_STRATEGY" = "dns" ]; then
    echo "Using DNS clustering strategy"
    export RELEASE_DISTRIBUTION=name
    # Node name will be set based on DNS resolution
elif [ "$PRISMATIC_MCP_CLUSTER_CLUSTER_STRATEGY" = "epmd" ]; then
    echo "Using EPMD clustering strategy"
    export RELEASE_DISTRIBUTION=name
else
    echo "Using local/single-node strategy"
    export RELEASE_DISTRIBUTION=none
fi

# Print final configuration
echo "=== Configuration ==="
echo "Release Name: $RELEASE_NAME"
echo "Release Node: $RELEASE_NODE"
echo "Distribution: $RELEASE_DISTRIBUTION"
echo "HTTP Port: $PRISMATIC_MCP_CLUSTER_HTTP_PORT"
echo "===================="

# Start the application
exec ./bin/prismatic_mcp_cluster start