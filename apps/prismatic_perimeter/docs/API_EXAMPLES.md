# Prismatic Perimeter API - Code Examples

Comprehensive code examples in multiple languages for Prismatic Perimeter API.

## Table of Contents

- [Authentication](#authentication)
- [Discovery](#discovery)
- [Security Ratings](#security-ratings)
- [Risk Assessment](#risk-assessment)
- [Compliance](#compliance)
- [Monitoring](#monitoring)
- [Analysis](#analysis)

---

## Authentication

All API requests require an API key passed in the `X-API-Key` header.

### cURL

```bash
# Set your API key
export PERIMETER_API_KEY="***REMOVED***"

# Test authentication
curl -X GET "https://api.prismatic.com/api/perimeter/health" \
  -H "X-API-Key: $PERIMETER_API_KEY"
```

### Python

```python
import requests

# Configuration
API_KEY = "***REMOVED***"
BASE_URL = "https://api.prismatic.com/api/perimeter"

headers = {
    "X-API-Key": API_KEY,
    "Content-Type": "application/json"
}

# Test connection
response = requests.get(f"{BASE_URL}/health", headers=headers)
print(response.json())
```

### JavaScript/Node.js

```javascript
const axios = require('axios');

// Configuration
const API_KEY = '***REMOVED***';
const BASE_URL = 'https://api.prismatic.com/api/perimeter';

const headers = {
  'X-API-Key': API_KEY,
  'Content-Type': 'application/json'
};

// Test connection
async function healthCheck() {
  try {
    const response = await axios.get(`${BASE_URL}/health`, { headers });
    console.log(response.data);
  } catch (error) {
    console.error('Error:', error.response.data);
  }
}

healthCheck();
```

### Ruby

```ruby
require 'net/http'
require 'json'

# Configuration
API_KEY = '***REMOVED***'
BASE_URL = 'https://api.prismatic.com/api/perimeter'

# Helper method for API requests
def api_request(method, path, body = nil)
  uri = URI("#{BASE_URL}#{path}")

  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true

  request = method == :get ? Net::HTTP::Get.new(uri) : Net::HTTP::Post.new(uri)
  request['X-API-Key'] = API_KEY
  request['Content-Type'] = 'application/json'
  request.body = body.to_json if body

  response = http.request(request)
  JSON.parse(response.body)
end

# Test connection
puts api_request(:get, '/health')
```

### Go

```go
package main

import (
    "bytes"
    "encoding/json"
    "fmt"
    "io"
    "net/http"
)

const (
    APIKey  = "***REMOVED***"
    BaseURL = "https://api.prismatic.com/api/perimeter"
)

func apiRequest(method, path string, body interface{}) (map[string]interface{}, error) {
    var reqBody io.Reader
    if body != nil {
        jsonBody, _ := json.Marshal(body)
        reqBody = bytes.NewBuffer(jsonBody)
    }

    req, err := http.NewRequest(method, BaseURL+path, reqBody)
    if err != nil {
        return nil, err
    }

    req.Header.Set("X-API-Key", APIKey)
    req.Header.Set("Content-Type", "application/json")

    client := &http.Client{}
    resp, err := client.Do(req)
    if err != nil {
        return nil, err
    }
    defer resp.Body.Close()

    var result map[string]interface{}
    json.NewDecoder(resp.Body).Decode(&result)

    return result, nil
}

func main() {
    result, err := apiRequest("GET", "/health", nil)
    if err != nil {
        fmt.Println("Error:", err)
        return
    }

    fmt.Printf("Health check: %+v\n", result)
}
```

---

## Discovery

Discover external attack surface for a domain.

### cURL

```bash
curl -X POST "https://api.prismatic.com/api/perimeter/discover" \
  -H "X-API-Key: $PERIMETER_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "domain": "example.com",
    "depth": "deep",
    "include": ["domains", "ips", "certs", "cloud"],
    "timeout": 120
  }'
```

### Python

```python
def discover_attack_surface(domain, depth="standard"):
    """Discover external attack surface for a domain."""

    payload = {
        "domain": domain,
        "depth": depth,
        "include": ["domains", "ips", "certs", "cloud"],
        "timeout": 120
    }

    response = requests.post(
        f"{BASE_URL}/discover",
        headers=headers,
        json=payload
    )

    return response.json()

# Example usage
result = discover_attack_surface("example.com", depth="deep")
print(f"Discovered {len(result['data']['assets'])} assets")
print(f"Found {result['data']['summary']['total_findings']} findings")
```

### JavaScript/Node.js

```javascript
async function discoverAttackSurface(domain, depth = 'standard') {
  const payload = {
    domain,
    depth,
    include: ['domains', 'ips', 'certs', 'cloud'],
    timeout: 120
  };

  try {
    const response = await axios.post(
      `${BASE_URL}/discover`,
      payload,
      { headers }
    );

    console.log(`Discovered ${response.data.data.assets.length} assets`);
    console.log(`Found ${response.data.data.summary.total_findings} findings`);

    return response.data;
  } catch (error) {
    console.error('Discovery failed:', error.response.data);
    throw error;
  }
}

// Example usage
discoverAttackSurface('example.com', 'deep');
```

### Ruby

```ruby
def discover_attack_surface(domain, depth: 'standard')
  payload = {
    domain: domain,
    depth: depth,
    include: ['domains', 'ips', 'certs', 'cloud'],
    timeout: 120
  }

  api_request(:post, '/discover', payload)
end

# Example usage
result = discover_attack_surface('example.com', depth: 'deep')
puts "Discovered #{result['data']['assets'].length} assets"
```

---

## Security Ratings

Get A-F security rating for a domain.

### cURL

```bash
curl -X GET "https://api.prismatic.com/api/perimeter/rating/example.com" \
  -H "X-API-Key: $PERIMETER_API_KEY"
```

### Python

```python
def get_security_rating(domain):
    """Get security rating for a domain."""

    response = requests.get(
        f"{BASE_URL}/rating/{domain}",
        headers=headers
    )

    data = response.json()['data']

    print(f"Domain: {domain}")
    print(f"Grade: {data['grade']}")
    print(f"Score: {data['score']}/900")
    print(f"Industry Percentile: {data['industry_percentile']}%")
    print(f"Trend: {data['trend']}")

    # Category breakdown
    print("\nCategory Breakdown:")
    for category, score in data['breakdown'].items():
        print(f"  {category}: {score}/900")

    return data

# Example usage
rating = get_security_rating("example.com")
```

### JavaScript/Node.js

```javascript
async function getSecurityRating(domain) {
  try {
    const response = await axios.get(
      `${BASE_URL}/rating/${domain}`,
      { headers }
    );

    const data = response.data.data;

    console.log(`Domain: ${domain}`);
    console.log(`Grade: ${data.grade}`);
    console.log(`Score: ${data.score}/900`);
    console.log(`Industry Percentile: ${data.industry_percentile}%`);

    return data;
  } catch (error) {
    console.error('Rating failed:', error.response.data);
    throw error;
  }
}

// Example usage
getSecurityRating('example.com');
```

---

## Risk Assessment

Assess unified risk score for a domain.

### cURL

```bash
curl -X GET "https://api.prismatic.com/api/perimeter/risk/example.com" \
  -H "X-API-Key: $PERIMETER_API_KEY"
```

### Python

```python
def assess_risk(domain):
    """Assess risk for a domain."""

    response = requests.get(
        f"{BASE_URL}/risk/{domain}",
        headers=headers
    )

    data = response.json()['data']

    print(f"Domain: {domain}")
    print(f"Risk Level: {data['level'].upper()}")
    print(f"Risk Score: {data['score']:.2f}")
    print(f"Confidence: {data['confidence']:.2%}")
    print(f"Trend: {data['trend']}")

    print("\nRisk Factors:")
    for factor in data['factors']:
        print(f"  {factor['category']}: {factor['score']:.2f} (weight: {factor['weight']:.2f})")

    return data

# Example usage
risk = assess_risk("example.com")
```

### JavaScript/Node.js

```javascript
async function assessRisk(domain) {
  try {
    const response = await axios.get(
      `${BASE_URL}/risk/${domain}`,
      { headers }
    );

    const data = response.data.data;

    console.log(`Domain: ${domain}`);
    console.log(`Risk Level: ${data.level.toUpperCase()}`);
    console.log(`Risk Score: ${data.score.toFixed(2)}`);
    console.log(`Confidence: ${(data.confidence * 100).toFixed(1)}%`);

    return data;
  } catch (error) {
    console.error('Risk assessment failed:', error.response.data);
    throw error;
  }
}

// Example usage
assessRisk('example.com');
```

---

## Compliance

Assess compliance against regulatory frameworks.

### cURL

```bash
# NIS2 and ZKB compliance
curl -X POST "https://api.prismatic.com/api/perimeter/compliance/example.com" \
  -H "X-API-Key: $PERIMETER_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "frameworks": ["nis2", "zkb"],
    "include_recommendations": true
  }'
```

### Python

```python
def assess_compliance(domain, frameworks=None):
    """Assess compliance for a domain."""

    if frameworks is None:
        frameworks = ["nis2", "zkb"]

    payload = {
        "frameworks": frameworks,
        "include_recommendations": True
    }

    response = requests.post(
        f"{BASE_URL}/compliance/{domain}",
        headers=headers,
        json=payload
    )

    data = response.json()['data']

    print(f"Compliance Assessment: {domain}\n")

    for framework, details in data['frameworks'].items():
        print(f"\n{framework.upper()} Compliance:")
        print(f"  Status: {'COMPLIANT' if details['compliant'] else 'NON-COMPLIANT'}")
        print(f"  Score: {details['score']:.2f}")
        print(f"  Controls: {len(details['controls'])}")

        # Show non-compliant controls
        non_compliant = [c for c in details['controls'] if c['status'] != 'compliant']
        if non_compliant:
            print(f"\n  Non-Compliant Controls:")
            for control in non_compliant[:5]:  # Show first 5
                print(f"    - {control['name']} ({control['status']})")

    return data

# Example usage
compliance = assess_compliance("example.com", frameworks=["nis2", "zkb"])
```

### JavaScript/Node.js

```javascript
async function assessCompliance(domain, frameworks = ['nis2', 'zkb']) {
  const payload = {
    frameworks,
    include_recommendations: true
  };

  try {
    const response = await axios.post(
      `${BASE_URL}/compliance/${domain}`,
      payload,
      { headers }
    );

    const data = response.data.data;

    console.log(`Compliance Assessment: ${domain}\n`);

    for (const [framework, details] of Object.entries(data.frameworks)) {
      console.log(`${framework.toUpperCase()} Compliance:`);
      console.log(`  Status: ${details.compliant ? 'COMPLIANT' : 'NON-COMPLIANT'}`);
      console.log(`  Score: ${details.score.toFixed(2)}`);
    }

    return data;
  } catch (error) {
    console.error('Compliance assessment failed:', error.response.data);
    throw error;
  }
}

// Example usage
assessCompliance('example.com');
```

---

## Monitoring

Start continuous monitoring for a domain.

### cURL

```bash
# Start monitoring
curl -X POST "https://api.prismatic.com/api/perimeter/monitoring/example.com/start" \
  -H "X-API-Key: $PERIMETER_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "check_interval": 60,
    "alert_threshold": "medium",
    "webhook_url": "https://example.com/webhooks/perimeter"
  }'

# Get monitoring status
curl -X GET "https://api.prismatic.com/api/perimeter/monitoring/{monitor_id}/status" \
  -H "X-API-Key: $PERIMETER_API_KEY"

# Stop monitoring
curl -X DELETE "https://api.prismatic.com/api/perimeter/monitoring/{monitor_id}/stop" \
  -H "X-API-Key: $PERIMETER_API_KEY"
```

### Python

```python
class PerimeterMonitor:
    """Perimeter monitoring manager."""

    def __init__(self, base_url, api_key):
        self.base_url = base_url
        self.headers = {
            "X-API-Key": api_key,
            "Content-Type": "application/json"
        }

    def start_monitoring(self, domain, check_interval=60, alert_threshold="medium",
                        webhook_url=None):
        """Start continuous monitoring for a domain."""

        payload = {
            "check_interval": check_interval,
            "alert_threshold": alert_threshold
        }

        if webhook_url:
            payload["webhook_url"] = webhook_url

        response = requests.post(
            f"{self.base_url}/monitoring/{domain}/start",
            headers=self.headers,
            json=payload
        )

        data = response.json()['data']
        print(f"Monitoring started for {domain}")
        print(f"Monitor ID: {data['monitor_id']}")

        return data['monitor_id']

    def get_status(self, monitor_id):
        """Get monitoring status."""

        response = requests.get(
            f"{self.base_url}/monitoring/{monitor_id}/status",
            headers=self.headers
        )

        return response.json()['data']

    def stop_monitoring(self, monitor_id):
        """Stop monitoring."""

        response = requests.delete(
            f"{self.base_url}/monitoring/{monitor_id}/stop",
            headers=self.headers
        )

        print(f"Monitoring stopped: {monitor_id}")
        return response.json()

# Example usage
monitor = PerimeterMonitor(BASE_URL, API_KEY)

# Start monitoring
monitor_id = monitor.start_monitoring(
    "example.com",
    check_interval=30,
    alert_threshold="high",
    webhook_url="https://example.com/webhooks/perimeter"
)

# Check status
status = monitor.get_status(monitor_id)
print(f"Status: {status['status']}")
print(f"Last check: {status['last_check']}")

# Stop monitoring
monitor.stop_monitoring(monitor_id)
```

---

## Analysis

Comprehensive security analysis endpoints.

### Exposure Analysis

```python
def analyze_exposure(domain):
    """Analyze exposure and configuration issues."""

    response = requests.get(
        f"{BASE_URL}/exposure/{domain}",
        headers=headers
    )

    data = response.json()['data']

    print(f"Exposure Analysis: {domain}\n")

    # SSL/TLS
    print(f"SSL/TLS Grade: {data['ssl_tls']['grade']}")
    print(f"Protocol: {data['ssl_tls']['protocol_version']}")

    # Security Headers
    print(f"\nSecurity Headers Score: {data['headers']['score']:.2f}")
    print(f"Present: {', '.join(data['headers']['present'])}")
    print(f"Missing: {', '.join(data['headers']['missing_critical'])}")

    # DNS/Email
    dns = data['dns_email']
    print(f"\nDNS/Email Security:")
    print(f"  SPF: {'✓' if dns['spf'] else '✗'}")
    print(f"  DKIM: {'✓' if dns['dkim'] else '✗'}")
    print(f"  DMARC: {'✓' if dns['dmarc'] else '✗'}")
    print(f"  DNSSEC: {'✓' if dns['dnssec'] else '✗'}")

    return data

# Example usage
exposure = analyze_exposure("example.com")
```

### CVE Inference

```python
def infer_cves(domain):
    """Infer potential CVEs through passive analysis."""

    response = requests.get(
        f"{BASE_URL}/cve/{domain}",
        headers=headers
    )

    data = response.json()['data']

    print(f"CVE Inference: {domain}\n")

    print("Detected Technologies:")
    for tech in data['detected_technologies']:
        print(f"  {tech['name']} {tech['version']} (confidence: {tech['confidence']:.2%})")

    print(f"\nPotential CVEs: {data['risk_summary']['total_cves']}")
    print(f"  Critical: {data['risk_summary']['critical']}")
    print(f"  High: {data['risk_summary']['high']}")
    print(f"  Medium: {data['risk_summary']['medium']}")
    print(f"  Low: {data['risk_summary']['low']}")

    # Show top CVEs
    print("\nTop CVEs:")
    for cve in sorted(data['potential_cves'], key=lambda x: x['cvss'], reverse=True)[:5]:
        kev = " [KEV]" if cve['in_kev'] else ""
        print(f"  {cve['cve_id']}: {cve['severity'].upper()} "
              f"(CVSS: {cve['cvss']}, EPSS: {cve['epss']:.2%}){kev}")

    return data

# Example usage
cves = infer_cves("example.com")
```

### Breach Detection

```python
def detect_breaches(domain):
    """Detect credential breaches and dark web mentions."""

    response = requests.get(
        f"{BASE_URL}/breaches/{domain}",
        headers=headers
    )

    data = response.json()['data']

    print(f"Breach Detection: {domain}\n")

    summary = data['breach_summary']
    print(f"Total Breaches: {summary['total_breaches']}")
    print(f"Exposed Accounts: {summary['total_exposed_accounts']}")

    if summary['most_recent']:
        print(f"Most Recent: {summary['most_recent']}")

    # Risk assessment
    risk = data['risk_assessment']
    print(f"\nRisk Level: {risk['level'].upper()}")
    print(f"Risk Score: {risk['score']:.2f}")

    if risk['recommended_actions']:
        print("\nRecommended Actions:")
        for action in risk['recommended_actions']:
            print(f"  - {action}")

    return data

# Example usage
breaches = detect_breaches("example.com")
```

---

## Complete Workflow Example

### Python - Complete Security Assessment

```python
#!/usr/bin/env python3
"""
Complete security assessment workflow using Prismatic Perimeter API.
"""

import requests
import json
from datetime import datetime

class PerimeterClient:
    """Complete Prismatic Perimeter API client."""

    def __init__(self, api_key, base_url="https://api.prismatic.com/api/perimeter"):
        self.base_url = base_url
        self.headers = {
            "X-API-Key": api_key,
            "Content-Type": "application/json"
        }

    def comprehensive_assessment(self, domain):
        """Run complete security assessment."""

        print(f"=== Prismatic Perimeter Assessment ===")
        print(f"Domain: {domain}")
        print(f"Started: {datetime.now()}\n")

        results = {}

        # 1. Discovery
        print("1. Discovering attack surface...")
        results['discovery'] = self._discover(domain)
        print(f"   Found {len(results['discovery']['assets'])} assets\n")

        # 2. Security Rating
        print("2. Calculating security rating...")
        results['rating'] = self._rating(domain)
        print(f"   Grade: {results['rating']['grade']} ({results['rating']['score']}/900)\n")

        # 3. Risk Assessment
        print("3. Assessing risk...")
        results['risk'] = self._risk(domain)
        print(f"   Risk Level: {results['risk']['level'].upper()}\n")

        # 4. Compliance
        print("4. Checking compliance...")
        results['compliance'] = self._compliance(domain)
        print(f"   Frameworks assessed: {len(results['compliance']['frameworks'])}\n")

        # 5. Exposure Analysis
        print("5. Analyzing exposure...")
        results['exposure'] = self._exposure(domain)
        print(f"   Overall score: {results['exposure']['overall_score']:.1f}/100\n")

        # 6. CVE Inference
        print("6. Inferring CVEs...")
        results['cves'] = self._cves(domain)
        print(f"   Potential CVEs: {results['cves']['risk_summary']['total_cves']}\n")

        # 7. Breach Detection
        print("7. Detecting breaches...")
        results['breaches'] = self._breaches(domain)
        print(f"   Breaches found: {results['breaches']['breach_summary']['total_breaches']}\n")

        # Generate summary
        self._print_summary(domain, results)

        return results

    def _discover(self, domain):
        r = requests.post(f"{self.base_url}/discover",
                         headers=self.headers,
                         json={"domain": domain, "depth": "deep"})
        return r.json()['data']

    def _rating(self, domain):
        r = requests.get(f"{self.base_url}/rating/{domain}", headers=self.headers)
        return r.json()['data']

    def _risk(self, domain):
        r = requests.get(f"{self.base_url}/risk/{domain}", headers=self.headers)
        return r.json()['data']

    def _compliance(self, domain):
        r = requests.post(f"{self.base_url}/compliance/{domain}",
                         headers=self.headers,
                         json={"frameworks": ["nis2", "zkb"]})
        return r.json()['data']

    def _exposure(self, domain):
        r = requests.get(f"{self.base_url}/exposure/{domain}", headers=self.headers)
        return r.json()['data']

    def _cves(self, domain):
        r = requests.get(f"{self.base_url}/cve/{domain}", headers=self.headers)
        return r.json()['data']

    def _breaches(self, domain):
        r = requests.get(f"{self.base_url}/breaches/{domain}", headers=self.headers)
        return r.json()['data']

    def _print_summary(self, domain, results):
        """Print executive summary."""

        print("\n=== EXECUTIVE SUMMARY ===\n")

        print(f"Security Rating: {results['rating']['grade']} ({results['rating']['score']}/900)")
        print(f"Risk Level: {results['risk']['level'].upper()}")
        print(f"Risk Score: {results['risk']['score']:.2f}")

        print(f"\nAssets Discovered: {len(results['discovery']['assets'])}")
        print(f"Security Findings: {results['discovery']['summary']['total_findings']}")
        print(f"Critical Findings: {results['discovery']['summary']['critical_findings']}")

        print(f"\nPotential CVEs: {results['cves']['risk_summary']['total_cves']}")
        print(f"  Critical: {results['cves']['risk_summary']['critical']}")
        print(f"  High: {results['cves']['risk_summary']['high']}")

        print(f"\nData Breaches: {results['breaches']['breach_summary']['total_breaches']}")
        print(f"Exposed Accounts: {results['breaches']['breach_summary']['total_exposed_accounts']}")

        print(f"\nCompliance:")
        for framework, details in results['compliance']['frameworks'].items():
            status = "COMPLIANT" if details['compliant'] else "NON-COMPLIANT"
            print(f"  {framework.upper()}: {status} ({details['score']:.1f}%)")

# Example usage
if __name__ == "__main__":
    client = PerimeterClient(api_key="***REMOVED***")

    # Run comprehensive assessment
    results = client.comprehensive_assessment("example.com")

    # Save results
    with open(f"perimeter-assessment-{datetime.now().date()}.json", "w") as f:
        json.dump(results, f, indent=2, default=str)
```

---

## Error Handling

### Python Error Handling Example

```python
import requests
from requests.exceptions import HTTPError, ConnectionError, Timeout

def safe_api_call(method, url, **kwargs):
    """Safe API call with comprehensive error handling."""

    try:
        response = requests.request(method, url, **kwargs)
        response.raise_for_status()

        data = response.json()

        if not data.get('success', True):
            print(f"API Error: {data.get('error')}")
            print(f"Error Code: {data.get('code')}")
            return None

        return data

    except HTTPError as e:
        if e.response.status_code == 401:
            print("Authentication failed. Check your API key.")
        elif e.response.status_code == 429:
            print("Rate limit exceeded. Please wait before retrying.")
            # Get retry-after header
            retry_after = e.response.headers.get('Retry-After')
            if retry_after:
                print(f"Retry after: {retry_after} seconds")
        elif e.response.status_code == 404:
            print("Resource not found.")
        else:
            print(f"HTTP error: {e.response.status_code}")

        return None

    except ConnectionError:
        print("Connection error. Check your network connection.")
        return None

    except Timeout:
        print("Request timed out. Try again later.")
        return None

    except Exception as e:
        print(f"Unexpected error: {str(e)}")
        return None

# Example usage
result = safe_api_call(
    'GET',
    f"{BASE_URL}/rating/example.com",
    headers=headers,
    timeout=30
)

if result:
    print("Success:", result['data'])
```

---

## Rate Limiting

### Python Rate Limit Handler

```python
import time
from functools import wraps

def rate_limit_retry(max_retries=3, backoff_factor=2):
    """Decorator for automatic rate limit retry with exponential backoff."""

    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            retries = 0

            while retries < max_retries:
                result = func(*args, **kwargs)

                # Check if rate limited
                if result and isinstance(result, dict):
                    if result.get('code') == 'RATE_LIMIT_EXCEEDED':
                        wait_time = backoff_factor ** retries
                        print(f"Rate limited. Waiting {wait_time}s before retry...")
                        time.sleep(wait_time)
                        retries += 1
                        continue

                return result

            print(f"Max retries ({max_retries}) exceeded.")
            return None

        return wrapper
    return decorator

@rate_limit_retry(max_retries=3, backoff_factor=2)
def get_rating_with_retry(domain):
    return safe_api_call('GET', f"{BASE_URL}/rating/{domain}", headers=headers)

# Example usage
rating = get_rating_with_retry("example.com")
```

---

## Webhook Integration

### Python Webhook Server Example

```python
from flask import Flask, request, jsonify
import hmac
import hashlib

app = Flask(__name__)

# Webhook secret for signature verification
WEBHOOK_SECRET = "your-webhook-secret"

def verify_signature(payload, signature):
    """Verify webhook signature."""

    expected = hmac.new(
        WEBHOOK_SECRET.encode(),
        payload,
        hashlib.sha256
    ).hexdigest()

    return hmac.compare_digest(expected, signature)

@app.route('/webhooks/perimeter', methods=['POST'])
def perimeter_webhook():
    """Handle Perimeter webhook events."""

    # Verify signature
    signature = request.headers.get('X-Perimeter-Signature')
    if not verify_signature(request.get_data(), signature):
        return jsonify({"error": "Invalid signature"}), 401

    event = request.json

    print(f"Received event: {event['event']}")
    print(f"Severity: {event['severity']}")
    print(f"Domain: {event['domain']}")

    # Handle different event types
    if event['event'] == 'finding_detected':
        handle_finding(event)
    elif event['event'] == 'monitoring_alert':
        handle_alert(event)
    elif event['event'] == 'compliance_violation':
        handle_compliance(event)

    return jsonify({"status": "received"}), 200

def handle_finding(event):
    """Handle security finding event."""

    if event['severity'] == 'critical':
        # Send immediate alert
        send_alert(f"CRITICAL finding detected for {event['domain']}")

    # Log to database
    log_finding(event)

def handle_alert(event):
    """Handle monitoring alert."""

    print(f"Alert: {event['finding']['type']}")

def handle_compliance(event):
    """Handle compliance violation."""

    print(f"Compliance violation: {event['framework']}")

if __name__ == '__main__':
    app.run(port=5000)
```

---

For more examples and advanced usage, see:
- [API Reference](https://docs.prismatic.com/perimeter/api)
- [SDK Documentation](https://docs.prismatic.com/perimeter/sdks)
- [Integration Guides](https://docs.prismatic.com/perimeter/integrations)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
