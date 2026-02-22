# HashiCorp Vault Deployment Documentation

## ✅ DEPLOYMENT STATUS: OPERATIONAL

**Deployment Date**: December 7, 2025
**Platform**: Fly.io
**Status**: ✅ Deployed, Initialized, and Unsealed
**URL**: https://prismatic-vault.fly.dev

---

## 🔐 Credentials Package

### Vault Access

**Public URL**: https://prismatic-vault.fly.dev
**UI Access**: https://prismatic-vault.fly.dev/ui

### Root Token (CRITICAL - SECURE THIS)
```
[VAULT-ROOT-TOKEN-REDACTED]
```

### Unseal Keys (Store Separately - Need 3 of 5)
```
1. [REDACTED - ROTATE AND STORE SECURELY]
2. [REDACTED - ROTATE AND STORE SECURELY]
3. [REDACTED - ROTATE AND STORE SECURELY]
4. [REDACTED - ROTATE AND STORE SECURELY]
5. [REDACTED - ROTATE AND STORE SECURELY]
```

⚠️ **SECURITY NOTICE**:
- Store these credentials in a secure password manager
- NEVER commit them to version control
- Create limited-access tokens for applications
- Distribute unseal keys to different team members

---

## 📋 Quick Start Guide

### 1. Access Vault UI

Open browser to: https://prismatic-vault.fly.dev/ui

Login with root token:
```
[VAULT-ROOT-TOKEN-REDACTED]
```

### 2. Using Vault CLI

```bash
# Set environment variables
export VAULT_ADDR="https://prismatic-vault.fly.dev"
export VAULT_TOKEN="[VAULT-ROOT-TOKEN-REDACTED]"

# Check status
vault status

# Write a secret
vault kv put secret/myapp/config api_key="my-secret-key"

# Read a secret
vault kv get secret/myapp/config
```

### 3. Elixir Integration

```elixir
# In config/config.exs or runtime.exs
config :prismatic,
  vault_addr: "https://prismatic-vault.fly.dev",
  vault_token: System.get_env("VAULT_TOKEN")

# Usage
{:ok, secret} = Prismatic.VaultClient.read_secret("myapp/config")
```

---

## 🚀 Deployment Architecture

### Infrastructure
- **Provider**: Fly.io
- **Region**: Frankfurt (fra)
- **Machine**: 2GB RAM, 2 CPUs
- **Storage**: 10GB persistent volume (Raft backend)
- **High Availability**: Single node (can scale to cluster)

### Configuration
- **Storage Backend**: Raft (file-based, highly consistent)
- **Secrets Engine**: KV v2 (versioned secrets)
- **Authentication**: Token-based (root token provided)
- **TLS**: Terminated at Fly.io edge (internal HTTP)

---

## 🔧 Operations Guide

### Unsealing Vault

Vault requires unsealing after restarts. Use any 3 of the 5 unseal keys:

```bash
# Quick unseal script
./scripts/vault-unseal.sh

# Or manually via SSH
fly ssh console --app prismatic-vault
export VAULT_ADDR='http://127.0.0.1:8200'
vault operator unseal <KEY_1>
vault operator unseal <KEY_2>
vault operator unseal <KEY_3>
```

### Managing Secrets

```bash
# Create a secret
vault kv put secret/prismatic/database \
  host="db.example.com" \
  username="app_user" \
  password="secure_password"

# Read a secret
vault kv get secret/prismatic/database

# List secrets
vault kv list secret/prismatic/

# Delete a secret
vault kv delete secret/prismatic/database

# View secret versions
vault kv metadata get secret/prismatic/database
```

### Creating Application Tokens

```bash
# Create a policy file (app-policy.hcl)
path "secret/data/prismatic/*" {
  capabilities = ["read", "list"]
}

# Create the policy
vault policy write app-read app-policy.hcl

# Create a token with the policy
vault token create -policy=app-read -ttl=720h

# Use the generated token in your application
```

### Backup and Recovery

```bash
# Backup (via Raft snapshot)
fly ssh console --app prismatic-vault
vault operator raft snapshot save /vault/file/backup.snap

# Download backup
fly sftp shell --app prismatic-vault
get /vault/file/backup.snap

# Restore (if needed)
vault operator raft snapshot restore backup.snap
```

---

## 🧪 Testing

### Integration Test Script

```bash
# Run integration tests
elixir scripts/test-vault-integration.exs

# Or use Mix tests
INTEGRATION_TESTS=true VAULT_TOKEN=[VAULT-ROOT-TOKEN-REDACTED] mix test test/prismatic/vault_client_test.exs
```

### Health Check

```bash
# Check Vault health
curl https://prismatic-vault.fly.dev/v1/sys/health

# Via CLI
vault status
```

---

## 📝 Scripts and Tools

### Available Scripts

1. **vault-deployment.sh** - Initial deployment script
2. **vault-unseal.sh** - Quick unseal after restarts
3. **vault-retrieve-credentials.sh** - Retrieve stored credentials
4. **test-vault-integration.exs** - Elixir integration tests

### Elixir Client

Location: `lib/prismatic/vault_client.ex`

Features:
- Read/write secrets
- List secrets
- Delete secrets
- Health checks
- Automatic retry and error handling

---

## 🔒 Security Best Practices

### DO's
✅ Rotate root token regularly
✅ Use policies and limited-scope tokens
✅ Enable audit logging
✅ Backup Raft storage regularly
✅ Use separate tokens per environment
✅ Monitor access logs
✅ Enable MFA for production

### DON'Ts
❌ Share root token
❌ Commit tokens to git
❌ Use root token in applications
❌ Store all unseal keys together
❌ Disable TLS in production
❌ Ignore audit logs

---

## 🚨 Troubleshooting

### Common Issues

**Vault is sealed after restart**
- Solution: Run `./scripts/vault-unseal.sh`

**Connection refused errors**
- Check if Vault is running: `fly status --app prismatic-vault`
- Check if Vault is unsealed: `fly ssh console --app prismatic-vault --command "vault status"`

**Authentication errors**
- Verify token is valid: `vault token lookup`
- Check token permissions: `vault token capabilities <token> secret/data/path`

**DNS resolution issues**
- Wait 1-2 minutes after deployment for DNS propagation
- Use direct IP if urgent: `fly ips list --app prismatic-vault`

---

## 📚 Additional Resources

- [Vault Documentation](https://www.vaultproject.io/docs)
- [Fly.io Vault Guide](https://fly.io/docs/reference/secrets/)
- [Vault Best Practices](https://www.vaultproject.io/docs/internals/security)
- [Elixir Vault Libraries](https://hex.pm/packages?search=vault)

---

## 🎯 Next Steps

1. **Create application-specific policies**
   - Limit access to specific secret paths
   - Set appropriate TTLs

2. **Enable additional auth methods**
   - GitHub authentication
   - LDAP/Active Directory
   - JWT/OIDC

3. **Set up audit logging**
   ```bash
   vault audit enable file file_path=/vault/logs/audit.log
   ```

4. **Configure automatic unsealing**
   - Use Fly.io secrets for auto-unseal
   - Or implement Shamir unsealing automation

5. **Implement secret rotation**
   - Database credentials
   - API keys
   - Service tokens

---

**Deployment Complete**: All systems operational
**Support**: Contact platform team for assistance

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
