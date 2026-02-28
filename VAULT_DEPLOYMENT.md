# HashiCorp Vault Deployment Guide

## Quick Start

### 1. Deploy Vault to Fly.io

```bash
chmod +x scripts/vault/deploy-vault.sh
./scripts/vault/deploy-vault.sh
```

### 2. Initialize Vault

```bash
# SSH into Vault container
fly ssh console -a prismatic-vault

# Initialize Vault (run ONCE only)
vault operator init -key-shares=5 -key-threshold=3

# Save the output! You'll get:
# - 5 unseal keys (save all 5 securely)
# - 1 root token (save this securely)
```

**CRITICAL**: Save the unseal keys and root token in a secure password manager. You cannot recover
these!

### 3. Unseal Vault

```bash
# Still in the SSH session, unseal with 3 of the 5 keys:
vault operator unseal <key-1>
vault operator unseal <key-2>
vault operator unseal <key-3>
```

### 4. Enable KV Secrets Engine

```bash
# Authenticate with root token
export VAULT_TOKEN=<your-root-token>

# Enable KV v2 secrets engine
vault secrets enable -path=secret kv-v2
```

### 5. Create Application Token

```bash
# Create a policy for the application
vault policy write prismatic-app - <<EOF
path "secret/data/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
EOF

# Create a token with this policy
vault token create -policy=prismatic-app -ttl=768h

# Save the token output
```

### 6. Configure Prismatic Platform

```bash
# Add Vault token to Fly secrets
fly secrets set VAULT_TOKEN=<app-token> --app prismatic-prod

# Add Vault URL to config
fly secrets set VAULT_URL=https://prismatic-vault.fly.dev --app prismatic-prod
```

### 7. Test Integration

```elixir
# In IEx console
iex> PrismaticVault.write_secret("test/hello", "world")
:ok

iex> PrismaticVault.get_secret("test/hello")
{:ok, "world"}

iex> PrismaticVault.health_check()
:ok
```

## Credentials Summary

After completing the setup, you will have:

### Unseal Keys (5 keys)

```
Unseal Key 1: <key-1>
Unseal Key 2: <key-2>
Unseal Key 3: <key-3>
Unseal Key 4: <key-4>
Unseal Key 5: <key-5>
```

**Storage**: Keep in password manager (e.g., 1Password, LastPass) **Usage**: Need 3 of 5 to unseal
Vault after restart

### Root Token

```
Initial Root Token: <root-token>
```

**Storage**: Keep in password manager **Usage**: Administrative tasks only (create policies, tokens)

### Application Token

```
Token: <app-token>
TTL: 768 hours (32 days)
Policy: prismatic-app
```

**Storage**: Fly.io secrets (`VAULT_TOKEN`) **Usage**: Application secret access

### Vault URLs

- **API**: https://prismatic-vault.fly.dev
- **UI**: https://prismatic-vault.fly.dev/ui
- **Internal**: http://prismatic-vault.internal:8200

## Operations

### Unseal Vault After Restart

```bash
fly ssh console -a prismatic-vault
vault operator unseal <key-1>
vault operator unseal <key-2>
vault operator unseal <key-3>
```

### Rotate Application Token

```bash
# Create new token
vault token create -policy=prismatic-app -ttl=768h

# Update Fly secret
fly secrets set VAULT_TOKEN=<new-token> --app prismatic-prod

# Revoke old token
vault token revoke <old-token>
```

### Backup Vault Data

```bash
# Create snapshot
fly ssh console -a prismatic-vault -C "vault operator raft snapshot save /tmp/vault-backup.snap"

# Download snapshot
fly ssh sftp get /tmp/vault-backup.snap ./vault-backup-$(date +%Y%m%d).snap -a prismatic-vault
```

### Restore from Backup

```bash
# Upload snapshot
fly ssh sftp shell -a prismatic-vault
put ./vault-backup-20251207.snap /tmp/restore.snap
exit

# Restore
fly ssh console -a prismatic-vault -C "vault operator raft snapshot restore -force /tmp/restore.snap"
```

## Security Best Practices

1. **Never commit tokens or keys** to version control
1. **Rotate tokens regularly** (every 30 days)
1. **Use separate tokens** for different applications
1. **Enable audit logging** for compliance
1. **Monitor Vault metrics** for suspicious activity
1. **Keep unseal keys separate** (different team members)
1. **Use auto-unseal** in production (AWS KMS, GCP KMS)

## Monitoring

### Health Check

```bash
curl https://prismatic-vault.fly.dev/v1/sys/health
```

### Metrics

```bash
curl https://prismatic-vault.fly.dev/v1/sys/metrics
```

### Logs

```bash
fly logs -a prismatic-vault
```

## Troubleshooting

### Vault is Sealed

```bash
# Check status
fly ssh console -a prismatic-vault -C "vault status"

# Unseal with 3 keys
fly ssh console -a prismatic-vault
vault operator unseal <key-1>
vault operator unseal <key-2>
vault operator unseal <key-3>
```

### Connection Timeout

```bash
# Check Vault is running
fly status -a prismatic-vault

# Restart if needed
fly machine restart <machine-id> -a prismatic-vault
```

### Token Expired

```bash
# Create new token
vault token create -policy=prismatic-app -ttl=768h

# Update secret
fly secrets set VAULT_TOKEN=<new-token> --app prismatic-prod
```

## Cost Estimate

- **Vault VM**: ~$15/month (shared-cpu-1x, 512MB RAM)
- **Persistent Volume**: ~$2/month (10GB)
- **Bandwidth**: ~$1/month (minimal usage)

**Total**: ~$18/month

## Next Steps

1. ✅ Deploy Vault infrastructure
1. ✅ Initialize and unseal Vault
1. ✅ Create application policy and token
1. ⏭️ Migrate secrets from environment variables
1. ⏭️ Set up backup automation
1. ⏭️ Enable audit logging
1. ⏭️ Configure auto-unseal (AWS KMS)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
