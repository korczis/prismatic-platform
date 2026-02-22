# Vision Analysis API Key Setup Guide

**Component**: Sparkline Vision Analysis
**Last Updated**: 2025-12-31

## Table of Contents
- [OpenAI GPT-4V Setup](#openai-gpt-4v-setup)
- [Anthropic Claude Vision Setup](#anthropic-claude-vision-setup)
- [Security Best Practices](#security-best-practices)
- [Testing Your Keys](#testing-your-keys)
- [Troubleshooting](#troubleshooting)

---

## OpenAI GPT-4V Setup

### Step 1: Create OpenAI Account

1. Navigate to [OpenAI Platform](https://platform.openai.com/)
2. Sign up or log in to your account
3. Verify your email address

### Step 2: Add Payment Method

1. Go to [Billing Settings](https://platform.openai.com/account/billing/overview)
2. Add a payment method (credit card required)
3. Set up usage limits:
   - **Recommended**: Set monthly budget to $100-500
   - **Important**: Enable email alerts at 50% and 80% of budget

### Step 3: Generate API Key

1. Navigate to [API Keys](https://platform.openai.com/api-keys)
2. Click **"Create new secret key"**
3. Name your key (e.g., "sparkline-vision-prod")
4. **IMPORTANT**: Copy the key immediately (shown only once)
5. Store securely (see [Security Best Practices](#security-best-practices))

### Step 4: Verify GPT-4V Access

```bash
# Test your API key with curl
curl https://api.openai.com/v1/models \
  -H "Authorization: Bearer YOUR_API_KEY_HERE" \
  | grep "gpt-4-vision"

# Should show: "id": "gpt-4-vision-preview"
```

### Step 5: Configure Rate Limits

1. Go to [Rate Limits](https://platform.openai.com/account/rate-limits)
2. Review your tier and limits:
   - **Tier 1**: 500 RPM, 10,000 TPM
   - **Tier 2**: 3,500 RPM, 80,000 TPM
   - **Tier 3**: 7,500 RPM, 300,000 TPM
3. Request tier increase if needed (based on usage)

---

## Anthropic Claude Vision Setup

### Step 1: Create Anthropic Account

1. Navigate to [Anthropic Console](https://console.anthropic.com/)
2. Sign up for an account
3. Complete verification process

### Step 2: Request API Access

1. Fill out the [API Access Form](https://www.anthropic.com/api)
2. Describe your use case (vision analysis for Sparkline)
3. Wait for approval (typically 1-3 business days)

### Step 3: Generate API Key

1. Once approved, go to [API Keys](https://console.anthropic.com/settings/keys)
2. Click **"Create Key"**
3. Name your key (e.g., "sparkline-vision-prod")
4. Copy and store the key securely

### Step 4: Configure Billing

1. Navigate to [Billing](https://console.anthropic.com/settings/billing)
2. Add payment method
3. Set spending limits:
   - **Recommended**: $100-500 monthly limit
   - Enable notifications at thresholds

### Step 5: Verify Claude 3 Access

```bash
# Test your API key
curl https://api.anthropic.com/v1/messages \
  -H "x-api-key: YOUR_API_KEY_HERE" \
  -H "anthropic-version: 2023-06-01" \
  -H "content-type: application/json" \
  -d '{
    "model": "claude-3-haiku-20240307",
    "max_tokens": 10,
    "messages": [{"role": "user", "content": "Hello"}]
  }'

# Should return a valid response
```

---

## Security Best Practices

### 1. Never Commit Keys to Git

```bash
# Add to .gitignore
.env
.env.*
!.env.example

# Check for exposed keys
git secrets --install
git secrets --register-aws
```

### 2. Use Environment Variables

```bash
# Development (.env.local)
OPENAI_API_KEY=sk-dev-XXXXX

# Production (secure vault)
# Use HashiCorp Vault, AWS Secrets Manager, or similar
```

### 3. Rotate Keys Regularly

- **Schedule**: Rotate every 90 days
- **Process**:
  1. Generate new key
  2. Update production environment
  3. Verify new key works
  4. Revoke old key

### 4. Implement Key Restrictions

#### OpenAI
- Use different keys for dev/staging/prod
- Set IP whitelist if possible
- Monitor usage dashboard daily

#### Anthropic
- Configure allowed models
- Set rate limits per key
- Enable audit logging

### 5. Monitor for Leaked Keys

```bash
# Install and configure GitGuardian
pip install ggshield
ggshield auth login
ggshield secret scan repo .
```

---

## Testing Your Keys

### Quick Test Script

Create `test_api_keys.exs`:

```elixir
# Test OpenAI Key
defmodule TestAPIKeys do
  def test_openai(api_key) do
    url = "https://api.openai.com/v1/models"
    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"}
    ]

    case HTTPoison.get(url, headers) do
      {:ok, %{status_code: 200, body: body}} ->
        if String.contains?(body, "gpt-4-vision") do
          IO.puts("✅ OpenAI key valid with GPT-4V access")
        else
          IO.puts("⚠️  OpenAI key valid but no GPT-4V access")
        end

      {:ok, %{status_code: 401}} ->
        IO.puts("❌ OpenAI key invalid")

      error ->
        IO.puts("❌ Error testing OpenAI: #{inspect(error)}")
    end
  end

  def test_anthropic(api_key) do
    url = "https://api.anthropic.com/v1/messages"
    headers = [
      {"x-api-key", api_key},
      {"anthropic-version", "2023-06-01"},
      {"Content-Type", "application/json"}
    ]

    body = Jason.encode!(%{
      model: "claude-3-haiku-20240307",
      max_tokens: 10,
      messages: [%{role: "user", content: "test"}]
    })

    case HTTPoison.post(url, body, headers) do
      {:ok, %{status_code: 200}} ->
        IO.puts("✅ Anthropic key valid with Claude 3 access")

      {:ok, %{status_code: 401}} ->
        IO.puts("❌ Anthropic key invalid")

      {:ok, %{status_code: 403}} ->
        IO.puts("⚠️  Anthropic key valid but no Claude 3 access")

      error ->
        IO.puts("❌ Error testing Anthropic: #{inspect(error)}")
    end
  end
end

# Run tests
openai_key = System.get_env("OPENAI_API_KEY")
anthropic_key = System.get_env("ANTHROPIC_API_KEY")

if openai_key, do: TestAPIKeys.test_openai(openai_key)
if anthropic_key, do: TestAPIKeys.test_anthropic(anthropic_key)
```

Run with:
```bash
elixir test_api_keys.exs
```

---

## Troubleshooting

### Common Issues

#### "Invalid API Key"
- **Check**: Key copied correctly (no spaces)
- **Check**: Key not revoked
- **Fix**: Generate new key

#### "Model not found: gpt-4-vision-preview"
- **Check**: Account has GPT-4 access
- **Check**: Billing is active
- **Fix**: Contact OpenAI support

#### "Rate limit exceeded"
- **Check**: Current usage vs limits
- **Fix**: Implement exponential backoff
- **Fix**: Request tier increase

#### "Insufficient credits"
- **Check**: Account balance
- **Check**: Spending limits
- **Fix**: Add payment method or increase limits

### Error Response Handling

```elixir
defmodule VisionErrorHandler do
  def handle_api_error({:error, %{status_code: status, body: body}}) do
    case status do
      401 -> {:error, :invalid_api_key}
      403 -> {:error, :access_denied}
      429 -> {:error, :rate_limit_exceeded}
      500 -> {:error, :provider_error}
      503 -> {:error, :service_unavailable}
      _ -> {:error, :unknown_error}
    end
  end
end
```

### Monitoring Checklist

Daily:
- [ ] Check API usage dashboard
- [ ] Review error logs
- [ ] Monitor cost accumulation

Weekly:
- [ ] Review rate limit usage
- [ ] Check for unusual patterns
- [ ] Verify backup provider works

Monthly:
- [ ] Audit API key access logs
- [ ] Review and optimize costs
- [ ] Update rate limits if needed

---

## Support Contacts

### OpenAI Support
- **Documentation**: https://platform.openai.com/docs
- **Status Page**: https://status.openai.com
- **Support**: https://help.openai.com

### Anthropic Support
- **Documentation**: https://docs.anthropic.com
- **Status Page**: https://status.anthropic.com
- **Support Email**: support@anthropic.com

### Internal Support
- **Slack Channel**: #sparkline-vision
- **On-call**: Check PagerDuty schedule
- **Escalation**: See [PRODUCTION_DEPLOYMENT_CHECKLIST.md](./PRODUCTION_DEPLOYMENT_CHECKLIST.md)

---

**Note**: This guide contains sensitive configuration information. Ensure it's only accessible to authorized personnel.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
