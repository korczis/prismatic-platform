#!/usr/bin/env bash
set -euo pipefail
# Start Prismatic Platform Node 1 with distributed clustering support
#
# Usage: ./scripts/start-node1.sh
#
# This script starts the first node in the Prismatic cluster with:
# - Long name for distributed Erlang
# - Phoenix web server on port 4000
# - Automatic node discovery via libcluster (Gossip strategy)
#
# The node will automatically discover and connect to other nodes running
# with compatible long names (node2@localhost, node3@localhost, etc.)

set -Eeuo pipefail

echo "==================================================================================="
echo " Starting Prismatic Platform - Node 1"
echo "==================================================================================="
echo ""
echo " Node Name:     node1@localhost"
echo " Phoenix Port:  4000"
echo " Cluster:       Auto-discovery enabled (Gossip on port 45892)"
echo ""
echo " To start additional nodes, run in separate terminals:"
echo "   ./scripts/start-node2.sh  (port 4001)"
echo "   ./scripts/start-node3.sh  (port 4002)"
echo ""
echo "==================================================================================="
echo ""

# Set Phoenix port
export PORT=4000

# Set the secret key base (for development only)
export SECRET_KEY_BASE="dev_secret_key_base_replace_in_production_with_secure_random_string"

# Start the node with long name
iex --name node1@localhost \
    --cookie prismatic_cluster_cookie \
    -S mix phx.server
