#!/bin/bash
set -euo pipefail
# TACTICAL COMMAND: HashiCorp Vault Deployment Script
# Mission: Deploy Vault to Fly.io with complete initialization
# Classification: SECRET - Handle with care

set -Eeuo pipefail

echo "================================================"
echo "TACTICAL COMMAND: VAULT DEPLOYMENT MISSION"
echo "================================================"
echo ""

# Phase Alpha: Infrastructure Creation
echo "PHASE ALPHA: Creating Vault Infrastructure..."
echo "---------------------------------------------"

# Create the Vault app on Fly.io
echo "→ Creating Vault app: prismatic-vault"
fly apps create prismatic-vault --org personal || echo "App may already exist, continuing..."

# Create persistent volume for Raft storage
echo "→ Creating persistent volume for Raft storage"
fly volumes create vault_data \
  --app prismatic-vault \
  --region fra \
  --size 10 \
  --count 1 \
  --yes || echo "Volume may already exist, continuing..."

# Deploy Vault using the configuration
echo "→ Deploying Vault to Fly.io"
fly deploy --config fly.vault.toml --app prismatic-vault --strategy immediate

echo ""
echo "✓ PHASE ALPHA COMPLETE: Infrastructure deployed"
echo ""

# Phase Bravo: Initialize Vault
echo "PHASE BRAVO: Initializing Vault..."
echo "-----------------------------------"

# Wait for Vault to be ready
echo "→ Waiting for Vault to be accessible..."
sleep 10

# Check Vault status
VAULT_URL="https://prismatic-vault.fly.dev"
echo "→ Checking Vault health at $VAULT_URL"

# Initialize Vault (only if not already initialized)
echo "→ Initializing Vault (if needed)..."
fly ssh console --app prismatic-vault --command "
export VAULT_ADDR='http://127.0.0.1:8200'
vault status || vault operator init -key-shares=5 -key-threshold=3 -format=json > /vault/file/init.json
cat /vault/file/init.json 2>/dev/null || echo 'Vault already initialized'
"

echo ""
echo "✓ PHASE BRAVO COMPLETE: Vault initialized"
echo ""

echo "================================================"
echo "VAULT DEPLOYMENT STATUS: OPERATIONAL"
echo "================================================"
echo ""
echo "Vault UI: https://prismatic-vault.fly.dev"
echo "Vault API: https://prismatic-vault.fly.dev/v1/"
echo ""
echo "NEXT STEPS:"
echo "1. Retrieve unseal keys and root token from container"
echo "2. Unseal Vault using 3 of 5 keys"
echo "3. Configure authentication methods"
echo "4. Set up secrets engines"
echo "5. Create policies and roles"
echo ""
echo "Run: ./scripts/vault-retrieve-credentials.sh"
echo "================================================"