# HAWKEYE Visitor Intelligence - Beta Integration Guide

**Version**: 1.0.0-beta
**Last Updated**: 2025-12-17

## Table of Contents

1. [Getting Started](#getting-started)
2. [Beacon.js Installation](#beaconjs-installation)
3. [API Authentication](#api-authentication)
4. [Dashboard Access](#dashboard-access)
5. [Testing Your Integration](#testing-your-integration)
6. [Support](#support)

---

## Getting Started

Welcome to the HAWKEYE Visitor Intelligence beta program! This guide will help you integrate HAWKEYE into your website and start tracking visitor intelligence.

### Beta Account Information

Your beta account includes:

- **API Key**: Your unique identifier (starts with `hk_`)
- **API Secret**: Your authentication secret (starts with `hks_`) - Keep this secure!
- **Beacon Script ID**: Your unique beacon identifier
- **Dashboard URL**: https://prismatic-prod.fly.dev/hawkeye

### Account Tiers and Limits

| Feature | Starter | Growth | Enterprise |
|---------|---------|--------|------------|
| Events/month | 10,000 | 100,000 | 1,000,000 |
| Sessions/month | 1,000 | 10,000 | 100,000 |
| Data retention | 7 days | 30 days | 90 days |
| Rate limit/min | 30 | 60 | 300 |
| Enrichment | ❌ | ✅ | ✅ |
| Role inference | ❌ | ✅ | ✅ |
| API access | Basic | Full | Full |

---

## Beacon.js Installation

### Method 1: Script Tag (Recommended)

Add this script to your website's `<head>` section:

```html
<!-- HAWKEYE Visitor Intelligence Beacon -->
<script>
  (function() {
    var script = document.createElement('script');
    script.src = 'https://prismatic-prod.fly.dev/beacon/YOUR_BEACON_ID/beacon.js';
    script.async = true;
    script.setAttribute('data-api-key', 'YOUR_API_KEY');
    script.setAttribute('data-domain', window.location.hostname);
    document.head.appendChild(script);
  })();
</script>
<!-- End HAWKEYE Beacon -->
```

Replace:
- `YOUR_BEACON_ID` with your beacon script ID
- `YOUR_API_KEY` with your API key


### Configuration Options

The beacon supports these data attributes:

```html
<script
  data-api-key="YOUR_API_KEY"              <!-- Required -->
  data-domain="yourdomain.com"             <!-- Required -->
  data-track-clicks="true"                 <!-- Track click events (default: true) -->
  data-track-scrolls="true"                <!-- Track scroll depth (default: true) -->
  data-session-timeout="30"                <!-- Session timeout in minutes (default: 30) -->
  data-consent-mode="implicit"             <!-- Consent mode: implicit/explicit (default: implicit) -->
  data-debug="false"                       <!-- Enable debug logging (default: false) -->
>
</script>
```

### Privacy and Consent

HAWKEYE respects user privacy. For GDPR compliance, use explicit consent mode:

```javascript
// Show consent banner, then:
if (userConsents) {
  window.hawkeye?.consent.grant();
}
```

---

## API Authentication

### Authentication Headers

Include these headers in all API requests:

```http
X-API-Key: YOUR_API_KEY
X-API-Secret: YOUR_API_SECRET
Content-Type: application/json
```

### Example cURL Request

```bash
curl -X GET "https://prismatic-prod.fly.dev/api/hawkeye/sessions" \
  -H "X-API-Key: YOUR_API_KEY" \
  -H "X-API-Secret: YOUR_API_SECRET" \
  -H "Content-Type: application/json"
```

### Example JavaScript Request

```javascript
const response = await fetch('https://prismatic-prod.fly.dev/api/hawkeye/sessions', {
  method: 'GET',
  headers: {
    'X-API-Key': 'YOUR_API_KEY',
    'X-API-Secret': 'YOUR_API_SECRET',
    'Content-Type': 'application/json'
  }
});

const data = await response.json();
```

---

## Dashboard Access

### Accessing the Dashboard

1. Visit: https://prismatic-prod.fly.dev/hawkeye
2. Click "API Login"
3. Enter your API credentials:
   - API Key: `YOUR_API_KEY`
   - API Secret: `YOUR_API_SECRET`

### Dashboard Features

#### Real-Time Visitor Tracking
- Active visitors on your site
- Geographic distribution
- Device and browser breakdown
- Traffic sources

#### Visitor Intelligence
- Company identification (Growth/Enterprise tiers)
- Role inference (Growth/Enterprise tiers)
- Engagement scoring
- Intent classification

#### Analytics
- Page views and unique visitors
- Bounce rate and session duration
- Conversion tracking
- Custom events

#### Export Options
- CSV export of session data
- JSON API for programmatic access
- Webhook notifications (Enterprise tier)

---

## Testing Your Integration

### 1. Verify Beacon Installation

Open your browser's Developer Console and check for:

```javascript
// Should return true if beacon is loaded
window.hawkeye !== undefined

// Check your configuration
window.hawkeye.config
```

### 2. Test Event Tracking

Trigger a test event:

```javascript
window.hawkeye?.track('test_event', {
  category: 'testing',
  value: 123
});
```

### 3. Verify in Dashboard

1. Navigate to the dashboard
2. Go to "Real-Time" view
3. You should see your test session appear within 5 seconds

### 4. Check API Access

Test API endpoint:

```bash
curl -X GET "https://prismatic-prod.fly.dev/api/hawkeye/health" \
  -H "X-API-Key: YOUR_API_KEY" \
  -H "X-API-Secret: YOUR_API_SECRET"
```

Expected response:
```json
{
  "status": "healthy",
  "customer": "Your Company Name",
  "tier": "growth"
}
```

### 5. Test Data Flow

1. **Generate Traffic**: Visit your website from different browsers/devices
2. **Check Dashboard**: Verify sessions appear in real-time
3. **Wait for Enrichment**: Company/role data appears after 10-30 seconds (Growth/Enterprise)
4. **Export Data**: Test CSV export functionality

---

## Troubleshooting

### Common Issues

#### Beacon Not Loading

**Symptom**: `window.hawkeye` is undefined

**Solutions**:
1. Check script URL is correct
2. Verify API key is valid
3. Check browser console for errors
4. Ensure domain is in allowed_domains list

#### No Data in Dashboard

**Symptom**: Beacon loads but no sessions appear

**Solutions**:
1. Verify API credentials are correct
2. Check network tab for failed requests
3. Ensure your domain is whitelisted
4. Try clearing browser cache

#### Rate Limiting

**Symptom**: 429 errors in console

**Solutions**:
1. Check your tier's rate limits
2. Implement client-side throttling
3. Contact support for limit increase

#### Enrichment Not Working

**Symptom**: No company/role data (Growth/Enterprise tiers)

**Solutions**:
1. Verify tier has enrichment feature enabled
2. Check IP addresses are public (not localhost/VPN)
3. Allow 10-30 seconds for enrichment processing
4. Check enrichment_status field in API response

### Debug Mode

Enable debug logging:

```html
<script data-debug="true" ...>
```

Then check console for detailed logs:
```javascript
[HAWKEYE] Session initialized: abc-123-def
[HAWKEYE] Event tracked: pageview
[HAWKEYE] Enrichment requested
[HAWKEYE] Company identified: Example Corp
```

---

## API Endpoints

### Core Endpoints

#### Get Sessions
```http
GET /api/hawkeye/sessions
```

Query parameters:
- `limit` (default: 100)
- `offset` (default: 0)
- `from_date` (ISO 8601)
- `to_date` (ISO 8601)
- `status` (active/ended)

#### Get Session Details
```http
GET /api/hawkeye/sessions/{session_id}
```

Returns complete session data including events, enrichment, and inferences.

#### Get Visitor Events
```http
GET /api/hawkeye/sessions/{session_id}/events
```

#### Get Company Intelligence
```http
GET /api/hawkeye/companies
```
*(Growth/Enterprise tiers only)*

#### Export Data
```http
POST /api/hawkeye/export
```

Request body:
```json
{
  "format": "csv",
  "from_date": "2025-12-01",
  "to_date": "2025-12-17",
  "include_enrichment": true
}
```

### Webhooks (Enterprise Tier)

Configure webhooks for real-time notifications:

```http
POST /api/hawkeye/webhooks
```

```json
{
  "url": "https://your-domain.com/webhook",
  "events": ["session.started", "company.identified", "high_intent.detected"],
  "secret": "your_webhook_secret"
}
```

---

## Support

### Beta Support Channels

1. **Email**: hawkeye-beta@prismatic.ai
2. **Slack**: Join #hawkeye-beta channel
3. **Documentation**: https://prismatic-prod.fly.dev/hawkeye/docs
4. **Status Page**: https://status.prismatic.ai

### Feedback

We value your feedback! Please report:
- Bugs and issues
- Feature requests
- Performance problems
- Documentation improvements

### Beta Period

- **Duration**: 90 days from account creation
- **Data Retention**: Data retained for 30 days after beta ends
- **Migration Path**: Seamless upgrade to production account

---

## Security Best Practices

1. **Never expose your API Secret** in client-side code
2. **Use HTTPS** for all API calls
3. **Whitelist domains** in your account settings
4. **Rotate API keys** regularly (every 90 days)
5. **Monitor usage** for anomalies
6. **Implement rate limiting** in your application
7. **Use webhook secrets** for payload verification

---

## Next Steps

1. ✅ Install beacon.js on your website
2. ✅ Verify installation in dashboard
3. ✅ Test API endpoints
4. ✅ Set up monitoring alerts
5. ✅ Configure webhooks (Enterprise)
6. ✅ Review analytics daily
7. ✅ Provide feedback to beta team

---

*Thank you for participating in the HAWKEYE beta program! Your feedback helps us build better visitor intelligence tools.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
