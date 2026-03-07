#!/usr/bin/env bash
set -euo pipefail
# Start Prismatic Platform Node 2 with distributed clustering support
#
# Usage: ./scripts/start-node2.sh
#
# This script starts the second node in the Prismatic cluster with:
# - Long name for distributed Erlang
# - Phoenix web server on port 4001
# - Automatic node discovery via libcluster (Gossip strategy)
#
# The node will automatically discover and connect to node1@localhost
# and any other nodes in the cluster.

set -Eeuo pipefail

echo "==================================================================================="
echo " Starting Prismatic Platform - Node 2"
echo "==================================================================================="
echo ""
echo " Node Name:     node2@localhost"
echo " Phoenix Port:  4001"
echo " Cluster:       Auto-discovery enabled (Gossip on port 45892)"
echo ""
echo " Will automatically discover and connect to:"
echo "   - node1@localhost (if running)"
echo "   - node3@localhost (if running)"
echo ""
echo "==================================================================================="
echo ""

# Set Phoenix port
export PORT=4001

# Set the secret key base (for development only)
export SECRET_KEY_BASE="dev_secret_key_base_replace_in_production_with_secure_random_string"

# Start the node with long name
iex --name node2@localhost \
    --cookie prismatic_cluster_cookie \
    -S mix phx.server
