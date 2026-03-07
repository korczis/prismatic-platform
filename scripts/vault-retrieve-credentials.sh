#!/bin/bash
set -euo pipefail
# TACTICAL COMMAND: Vault Credentials Retrieval
# Mission: Securely retrieve and store Vault credentials
# Classification: TOP SECRET - Handle with extreme care

set -Eeuo pipefail

echo "================================================"
echo "TACTICAL COMMAND: CREDENTIAL RETRIEVAL MISSION"
echo "================================================"
echo ""

# Create secure credentials directory
CREDS_DIR="$HOME/.prismatic-vault"
mkdir -p "$CREDS_DIR"
chmod 700 "$CREDS_DIR"

echo "PHASE CHARLIE: Retrieving Vault Credentials..."
echo "----------------------------------------------"

# Retrieve initialization data from Vault container
echo "→ Connecting to Vault container..."
fly ssh console --app prismatic-vault --command "cat /vault/file/init.json 2>/dev/null" > "$CREDS_DIR/vault-init.json.tmp" 2>/dev/null || true

# Check if we got valid JSON
if [ -s "$CREDS_DIR/vault-init.json.tmp" ] && grep -q "root_token" "$CREDS_DIR/vault-init.json.tmp"; then
    mv "$CREDS_DIR/vault-init.json.tmp" "$CREDS_DIR/vault-init.json"
    chmod 600 "$CREDS_DIR/vault-init.json"

    echo "✓ Credentials retrieved successfully"
    echo ""

    # Extract key information
    ROOT_TOKEN=$(grep -o '"root_token":"[^"]*' "$CREDS_DIR/vault-init.json" | cut -d'"' -f4)

    echo "================================================"
    echo "VAULT CREDENTIALS PACKAGE"
    echo "================================================"
    echo ""
    echo "Location: $CREDS_DIR/vault-init.json"
    echo ""
    echo "Root Token: $ROOT_TOKEN"
    echo ""
    echo "Unseal Keys: (See $CREDS_DIR/vault-init.json)"
    echo ""
    echo "⚠️  SECURITY NOTICE:"
    echo "   - Store these credentials securely"
    echo "   - Root token provides full admin access"
    echo "   - Need 3 of 5 unseal keys to unseal Vault"
    echo "   - NEVER commit these to version control"
    echo ""

    # Create helper script for unsealing
    cat > "$CREDS_DIR/unseal-vault.sh" << 'EOF'
#!/bin/bash
# Vault Unseal Helper Script

VAULT_ADDR="https://prismatic-vault.fly.dev"
INIT_FILE="$HOME/.prismatic-vault/vault-init.json"

if [ ! -f "$INIT_FILE" ]; then
    echo "Error: Initialization file not found at $INIT_FILE"
    exit 1
fi

echo "Unsealing Vault at $VAULT_ADDR"
echo "You will need to enter 3 of the 5 unseal keys"
echo ""

# Extract unseal keys
KEYS=$(jq -r '.unseal_keys_b64[]' "$INIT_FILE" 2>/dev/null | head -3)

if [ -z "$KEYS" ]; then
    echo "Error: Could not extract unseal keys from $INIT_FILE"
    exit 1
fi

export VAULT_ADDR="$VAULT_ADDR"

# Unseal with first 3 keys automatically
COUNT=0
for KEY in $KEYS; do
    COUNT=$((COUNT + 1))
    echo "→ Applying unseal key $COUNT/3..."
    vault operator unseal "$KEY"
done

echo ""
echo "✓ Vault unsealed successfully!"
echo ""
echo "To login as root:"
echo "export VAULT_ADDR=$VAULT_ADDR"
echo "vault login $(jq -r '.root_token' "$INIT_FILE")"
EOF

    chmod +x "$CREDS_DIR/unseal-vault.sh"

    echo "Helper Scripts Created:"
    echo "  - $CREDS_DIR/unseal-vault.sh"
    echo ""

else
    echo "⚠️  Could not retrieve credentials - Vault may not be initialized yet"
    echo ""
    echo "To initialize manually:"
    echo "1. fly ssh console --app prismatic-vault"
    echo "2. export VAULT_ADDR='http://127.0.0.1:8200'"
    echo "3. vault operator init -key-shares=5 -key-threshold=3"
    echo ""
fi

echo "================================================"
echo "MISSION STATUS: COMPLETE"
echo "================================================"