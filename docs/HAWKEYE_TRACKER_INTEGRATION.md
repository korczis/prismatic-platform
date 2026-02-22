# Hawkeye Tracker Integration Guide

## Overview

The Hawkeye tracking system provides privacy-first B2B visitor intelligence with epistemic honesty. This guide covers the integration of the new v2 tracking scripts with the authentication-based ingest model.

## Quick Start

### 1. Basic Implementation

Add to your HTML `<head>`:

```html
<!-- Set your tracking key -->
<meta name="hawkeye-key" content="your-tracking-key-here">

<!-- Load the tracker -->
<script src="/hawkeye-tracker-v2.js"></script>
```

### 2. JavaScript Configuration

```javascript
// Initialize with custom configuration
Hawkeye.init({
    key: 'your-tracking-key',
    privacy: {
        fingerprinting: false,      // Disabled by default (GDPR)
        detailed_tracking: false,   // Disabled by default
        confidence_threshold: 0.7   // Abstain below this confidence
    },
    features: {
        auto_track_pageview: true,
        spa_tracking: true,
        track_visibility: true
    }
});
```

### 3. Track Custom Events

```javascript
// Track user actions
Hawkeye.track('button_clicked', {
    button_id: 'cta-main',
    section: 'hero',
    intent_signal: true
});

// Track purchase intent
Hawkeye.track('purchase_intent', {
    score: 0.85,
    product: 'enterprise',
    confidence: 0.92
});
```

## Authentication

### X-Hawkeye-Key Header

All tracking requests require authentication via the `X-Hawkeye-Key` header. The tracker automatically includes this in all requests.

#### Setting the Key

**Method 1: Meta Tag (Recommended)**
```html
<meta name="hawkeye-key" content="your-key">
```

**Method 2: JavaScript Global**
```javascript
window.HAWKEYE_KEY = 'your-key';
```

**Method 3: Init Configuration**
```javascript
Hawkeye.init({ key: 'your-key' });
```

### Obtaining a Tracking Key

1. Sign up at [hawkeye.example.com](https://hawkeye.example.com)
2. Create a workspace
3. Navigate to Settings → Tracking Keys
4. Generate a new key for your domain

## Privacy & GDPR Compliance

### Default Privacy Settings

By default, Hawkeye operates in **maximum privacy mode**:

- ❌ **No fingerprinting** without consent
- ❌ **No detailed tracking** without consent
- ❌ **No PII collection** ever
- ✅ **Respects Do Not Track**
- ✅ **Confidence-based abstention**

### Consent Management

```javascript
// Request consent for advanced features
function requestTracking() {
    // Show your consent UI
    if (userConsents) {
        Hawkeye.updateConsent({
            fingerprinting: true,
            detailed_tracking: true
        });
    }
}

// Check current consent
const consent = Hawkeye.getConsent();
console.log('Fingerprinting enabled:', consent.fingerprinting);

// Revoke all consent
Hawkeye.revokeConsent();
```

### GDPR Article 22 Compliance

Hawkeye implements automatic safeguards:

```javascript
// When confidence < 70%, PII is automatically redacted
{
    visitor_id: "v_abc123",
    company: "Acme Corp",
    confidence: 0.65,
    decision_maker: "[REDACTED - Low Confidence]",
    email: "[REDACTED - GDPR Article 22]"
}
```

## Advanced Features

### Single Page Application (SPA) Support

```javascript
Hawkeye.init({
    features: {
        spa_tracking: true  // Auto-tracks History API changes
    }
});

// Or manually track route changes
Hawkeye.pageView();  // Trigger manual page view
```

### Fingerprinting (Requires Consent)

```javascript
// Only after obtaining explicit consent
Hawkeye.updateConsent({
    fingerprinting: true
});

// Now advanced fingerprinting is enabled:
// - Canvas fingerprinting
// - WebGL parameters
// - Audio context
// - Font detection
```

### Custom Event Tracking

```javascript
// E-commerce events
Hawkeye.track('product_viewed', {
    product_id: 'PRD-123',
    category: 'Software',
    price: 999
});

// Form engagement
Hawkeye.track('form_started', {
    form_id: 'contact-sales',
    fields_total: 5
});

// Content engagement
Hawkeye.track('content_read', {
    article_id: 'blog-123',
    read_percentage: 75,
    time_spent: 180
});
```

### Batch Processing

Events are automatically batched for efficiency:

```javascript
// Configure batching
Hawkeye.init({
    batch_size: 20,        // Events per batch
    batch_interval: 5000   // Max wait time (ms)
});

// Force flush all pending events
Hawkeye.flush();
```

## Migration from Beacon v1

### Key Differences

| Feature | Beacon v1 | Tracker v2 |
|---------|-----------|------------|
| Authentication | Optional | Required (X-Hawkeye-Key) |
| Endpoint | `/api/v1/beacon` | `/api/v1/visitor-intelligence/beacon` |
| Privacy Controls | Basic | Full consent management |
| Fingerprinting | Always on | Consent-gated |
| Confidence Scoring | No | Yes (with abstention) |
| Event Batching | No | Yes (automatic) |

### Migration Steps

1. **Update Script Source**
   ```html
   <!-- Old -->
   <script src="/beacon.js"></script>

   <!-- New -->
   <script src="/hawkeye-tracker-v2.js"></script>
   ```

2. **Add Authentication**
   ```html
   <meta name="hawkeye-key" content="your-key">
   ```

3. **Update Event Calls**
   ```javascript
   // Old
   window.hawkeyeTrack('event', data);

   // New
   Hawkeye.track('event', data);
   ```

## Testing & Verification

### Test Page

Use the included test page to verify your integration:

1. Open `/hawkeye-test.html`
2. Enter your tracking key
3. Test various tracking scenarios
4. Monitor the console for events

### Browser Console Verification

```javascript
// Check if tracker is loaded
console.log('Hawkeye version:', Hawkeye.version);

// Check session
console.log('Session:', Hawkeye.getSession());

// Check consent status
console.log('Consent:', Hawkeye.getConsent());

// Test tracking
Hawkeye.track('test_event', { test: true });
```

### Network Verification

In browser DevTools Network tab, verify:

1. Requests to `/api/v1/visitor-intelligence/beacon`
2. `X-Hawkeye-Key` header present
3. Response status 200 (success) or 401 (auth failure)

## Performance Considerations

### Optimization Tips

1. **Lazy Loading**
   ```html
   <script async src="/hawkeye-tracker-v2.js"></script>
   ```

2. **Conditional Loading**
   ```javascript
   // Only load for real users
   if (!navigator.webdriver) {
       const script = document.createElement('script');
       script.src = '/hawkeye-tracker-v2.js';
       document.head.appendChild(script);
   }
   ```

3. **Minimize Event Data**
   ```javascript
   // Good - only essential data
   Hawkeye.track('click', { id: 'btn-1' });

   // Bad - excessive data
   Hawkeye.track('click', { ...entire_page_state });
   ```

### Resource Impact

- **Script size**: <10KB minified
- **Memory usage**: <100KB typical
- **Network**: Batched requests every 5s
- **CPU**: Minimal (<1% impact)

## Security Considerations

### Content Security Policy (CSP)

Add to your CSP headers:

```
script-src 'self' https://your-domain.com;
connect-src 'self' https://your-domain.com/api/;
```

### Subresource Integrity (SRI)

```html
<script src="/hawkeye-tracker-v2.js"
        integrity="sha384-[hash]"
        crossorigin="anonymous"></script>
```

### Key Security

- Never commit tracking keys to version control
- Use environment-specific keys
- Rotate keys periodically
- Restrict keys by domain/IP

## Troubleshooting

### Common Issues

**No events being tracked**
- Check tracking key is set
- Verify key is valid in console
- Check for Do Not Track settings
- Ensure script is loaded

**401 Unauthorized errors**
- Verify tracking key is correct
- Check key hasn't expired
- Ensure domain is whitelisted

**Events delayed or batched**
- This is normal behavior
- Use `Hawkeye.flush()` to send immediately
- Check batch settings in config

**Low confidence scores**
- Enable detailed tracking (with consent)
- Ensure sufficient user interaction
- Check for VPN/proxy usage

### Debug Mode

```javascript
// Enable verbose logging
Hawkeye.init({
    debug: true,
    key: 'your-key'
});
```

## Support

- Documentation: [docs.hawkeye.example.com](https://docs.hawkeye.example.com)
- API Reference: [api.hawkeye.example.com](https://api.hawkeye.example.com)
- Support: support@hawkeye.example.com

## License

Hawkeye Tracker is proprietary software. See LICENSE for details.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
