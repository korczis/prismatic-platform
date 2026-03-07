#!/bin/sh
set -euo pipefail
set -Eeuo pipefail

# Vault initialization script
# Runs inside the container

export VAULT_ADDR='http://127.0.0.1:8200'

# Check if already initialized
if vault status 2>/dev/null | grep -q "Initialized.*true"; then
    echo "Vault is already initialized"
    exit 0
fi

echo "Initializing Vault..."
vault operator init -key-shares=5 -key-threshold=3 -format=json > /vault/file/init.json

if [ $? -eq 0 ]; then
    echo "Vault initialized successfully"
    echo "Credentials saved to /vault/file/init.json"
    cat /vault/file/init.json
else
    echo "Failed to initialize Vault"
    exit 1
fi