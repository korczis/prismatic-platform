#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

echo "🔐 HashiCorp Vault Deployment to Fly.io"
echo "========================================"

# Check prerequisites
if ! command -v fly &> /dev/null; then
    echo "❌ Error: fly CLI not installed"
    echo "Install: curl -L https://fly.io/install.sh | sh"
    exit 1
fi

# Create Fly app if doesn't exist
echo "📦 Creating Vault app..."
fly apps create prismatic-vault --org personal || echo "App already exists"

# Create volume for Vault data
echo "💾 Creating persistent volume..."
fly volumes create vault_data --region fra --size 10 --app prismatic-vault || echo "Volume may already exist"

# Deploy Vault
echo "🚀 Deploying Vault to Fly.io..."
fly deploy --config fly.vault.toml --app prismatic-vault

# Wait for deployment
echo "⏳ Waiting for Vault to be healthy..."
sleep 10

# Check status
echo "📊 Vault Status:"
fly status --app prismatic-vault

echo ""
echo "✅ Vault deployed successfully!"
echo ""
echo "📋 Next Steps:"
echo "1. Initialize Vault: fly ssh console -a prismatic-vault -C 'vault operator init'"
echo "2. Save unseal keys and root token securely"
echo "3. Unseal Vault: fly ssh console -a prismatic-vault -C 'vault operator unseal'"
echo "4. Access Vault UI: https://prismatic-vault.fly.dev"
echo ""
echo "🔑 To get credentials, run:"
echo "   fly ssh console -a prismatic-vault"
echo "   vault operator init -key-shares=5 -key-threshold=3"
