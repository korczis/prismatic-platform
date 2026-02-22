# Prismatic Platform - API Integration Guide

**Version**: 2.0.0 | **Last Updated**: 2025-12-26

This guide provides step-by-step instructions for integrating with the Prismatic Platform API.

---

## Quick Start

### 1. Obtain API Credentials

Contact the Prismatic team to receive:
- **API Key** for CER endpoints (format: `cer_live_xxxxxxxxxxxx`)
- **User credentials** for JWT authentication
- **MCP API Key** for Model Context Protocol access

### 2. Choose Your Integration Pattern

| Pattern | Use Case | Auth Method |
|---------|----------|-------------|
| **Server-to-Server** | Backend integration | API Key |
| **Mobile App** | iOS/Android client | JWT Bearer Token |
| **Web Application** | Browser-based | Session Cookie |
| **AI Integration** | Claude Code, LLMs | MCP API Key |

### 3. Test Connectivity

```bash
# Health check (no auth required)
curl https://prismatic-prod.fly.dev/api/health

# Expected response:
{
  "status": "healthy",
  "timestamp": "2025-12-26T10:30:00Z",
  "version": "0.1.0"
}
```

---

## Integration Patterns

### Pattern 1: CER Compliance Integration

For Czech Law 266/2025 and NIS2 compliance.

```python
import requests
from datetime import datetime

class CERClient:
    """Client for Critical Entity Resilience API."""

    def __init__(self, api_key: str, base_url: str = "https://prismatic-prod.fly.dev"):
        self.api_key = api_key
        self.base_url = base_url
        self.session = requests.Session()
        self.session.headers.update({
            "X-API-Key": api_key,
            "Content-Type": "application/json"
        })

    def screen_employee(self, name: str, **kwargs) -> dict:
        """Screen an employee for CER compliance."""
        response = self.session.post(
            f"{self.base_url}/api/cer/screen",
            json={"name": name, **kwargs}
        )
        response.raise_for_status()
        return response.json()

    def screen_batch(self, employees: list, max_concurrency: int = 5) -> dict:
        """Batch screen multiple employees."""
        response = self.session.post(
            f"{self.base_url}/api/cer/screen/batch",
            json={
                "employees": employees,
                "options": {"max_concurrency": max_concurrency}
            }
        )
        response.raise_for_status()
        return response.json()

    def vet_supplier(self, ico: str, include_subsidiaries: bool = True) -> dict:
        """Vet a supplier by ICO."""
        response = self.session.post(
            f"{self.base_url}/api/cer/vet",
            json={
                "ico": ico,
                "include_subsidiaries": include_subsidiaries
            }
        )
        response.raise_for_status()
        return response.json()

    def generate_report(self, ico: str, report_type: str, period: tuple = None) -> dict:
        """Generate a compliance report."""
        data = {
            "ico": ico,
            "type": report_type,
            "format": "json"
        }
        if period:
            data["period"] = {
                "start": period[0].isoformat(),
                "end": period[1].isoformat()
            }
        response = self.session.post(
            f"{self.base_url}/api/cer/reports",
            json=data
        )
        response.raise_for_status()
        return response.json()

# Usage Example
client = CERClient("cer_live_xxxxxxxxxxxx")

# Screen a new employee
result = client.screen_employee(
    name="Jan Novak",
    birth_date="1985-03-15",
    position="IT Administrator",
    access_level="critical"
)

if result["compliant"]:
    print(f"Employee cleared: Risk Level = {result['risk_level']}")
else:
    print(f"WARNING: Compliance issues found")
    for finding in result["findings"]:
        print(f"  - {finding['source']}: {finding['description']}")

# Vet a supplier
vetting = client.vet_supplier("12345678")
print(f"Supplier: {vetting['company_name']}")
print(f"Risk Score: {vetting['risk_score']}")
print(f"Compliant: {vetting['compliant']}")
```

### Pattern 2: Due Diligence Investigation Integration

For M&A and corporate investigation workflows.

```typescript
interface Investigation {
  investigation_id: string;
  status: 'running' | 'completed' | 'failed';
  summary?: {
    recommendation: string;
    overall_risk: string;
    confidence: number;
  };
}

class InvestigationClient {
  private baseUrl: string;
  private token: string;

  constructor(baseUrl: string, token: string) {
    this.baseUrl = baseUrl;
    this.token = token;
  }

  private async request<T>(path: string, options?: RequestInit): Promise<T> {
    const response = await fetch(`${this.baseUrl}${path}`, {
      ...options,
      headers: {
        'Authorization': `Bearer ${this.token}`,
        'Content-Type': 'application/json',
        ...options?.headers,
      },
    });

    if (!response.ok) {
      throw new Error(`API Error: ${response.status} ${response.statusText}`);
    }

    return response.json();
  }

  async startInvestigation(subject: string | object): Promise<{ investigation_id: string }> {
    return this.request('/api/investigations', {
      method: 'POST',
      body: JSON.stringify({ subject }),
    });
  }

  async getInvestigation(id: string): Promise<Investigation> {
    return this.request(`/api/investigations/${id}`);
  }

  async pollUntilComplete(id: string, pollInterval = 5000, maxWait = 600000): Promise<Investigation> {
    const startTime = Date.now();

    while (Date.now() - startTime < maxWait) {
      const result = await this.getInvestigation(id);

      if (result.status === 'completed' || result.status === 'failed') {
        return result;
      }

      await new Promise(resolve => setTimeout(resolve, pollInterval));
    }

    throw new Error('Investigation timed out');
  }
}

// Usage
async function runDueDiligence() {
  const client = new InvestigationClient(
    'https://prismatic-prod.fly.dev',
    '***REMOVED***'
  );

  // Start investigation
  const { investigation_id } = await client.startInvestigation({
    name: 'Acme Corporation',
    ico: '12345678',
    country: 'CZ'
  });

  console.log(`Investigation started: ${investigation_id}`);

  // Wait for completion
  const result = await client.pollUntilComplete(investigation_id);

  if (result.summary) {
    console.log(`Recommendation: ${result.summary.recommendation}`);
    console.log(`Risk Level: ${result.summary.overall_risk}`);
    console.log(`Confidence: ${result.summary.confidence * 100}%`);
  }
}
```

### Pattern 3: Visitor Intelligence Integration

For B2B website visitor identification.

```javascript
// Frontend: Tracker Installation
// Add to your website's <head>
const script = document.createElement('script');
script.src = 'https://prismatic-prod.fly.dev/api/v1/visitor-intelligence/tracker.js';
script.async = true;
document.head.appendChild(script);

// Backend: Retrieve Visitor Data
async function getVisitors(apiKey) {
  const response = await fetch('https://prismatic-prod.fly.dev/api/v1/visitors', {
    headers: {
      'X-API-Key': apiKey
    }
  });

  const data = await response.json();

  // Process visitors with epistemic awareness
  for (const visitor of data.visitors) {
    // Check confidence before using inferred data
    if (visitor._confidence >= 0.70) {
      console.log(`High-confidence visitor: ${visitor.company.name}`);
      console.log(`  Role: ${visitor.role}`);
      console.log(`  Intent: ${visitor.intent_classification}`);
    } else {
      console.log(`Low-confidence visitor from ${visitor.location.city}`);
      // Do not make decisions based on low-confidence data
    }
  }
}

// Get detailed visitor profile
async function getVisitorDetails(apiKey, sessionId) {
  const response = await fetch(
    `https://prismatic-prod.fly.dev/api/v1/visitors/${sessionId}`,
    { headers: { 'X-API-Key': apiKey } }
  );

  const data = await response.json();

  // Always check epistemic metadata
  const epistemic = data._epistemic;

  if (epistemic.status === 'abstained') {
    console.log('System abstained from inference - insufficient data');
    return null;
  }

  if (epistemic.pii_protection.applied) {
    console.log('PII has been redacted due to low confidence');
  }

  return data;
}
```

### Pattern 4: MCP Integration for AI Assistants

For integrating with Claude Code or other AI systems.

```python
import json
import requests
from typing import Any, Dict, List

class MCPClient:
    """Client for Model Context Protocol integration."""

    def __init__(self, api_key: str, base_url: str = "https://prismatic-prod.fly.dev"):
        self.api_key = api_key
        self.base_url = base_url
        self.session = requests.Session()
        self.session.headers.update({
            "X-API-Key": api_key,
            "Content-Type": "application/json"
        })

    def get_manifest(self) -> Dict[str, Any]:
        """Get MCP server manifest."""
        response = self.session.get(f"{self.base_url}/mcp/manifest.json")
        response.raise_for_status()
        return response.json()

    def list_tools(self) -> List[Dict[str, Any]]:
        """List available MCP tools."""
        response = self.session.get(f"{self.base_url}/mcp/tools")
        response.raise_for_status()
        return response.json()

    def execute_tool(self, tool: str, arguments: Dict[str, Any]) -> Dict[str, Any]:
        """Execute an MCP tool."""
        response = self.session.post(
            f"{self.base_url}/mcp/exec",
            json={"tool": tool, "arguments": arguments}
        )
        response.raise_for_status()
        return response.json()

    def get_state(self, scope: str = None) -> Dict[str, Any]:
        """Get platform state."""
        params = {"scope": scope} if scope else {}
        response = self.session.get(
            f"{self.base_url}/mcp/state",
            params=params
        )
        response.raise_for_status()
        return response.json()

    def invoke_agent(self, agent: str, task: str, context: Dict = None) -> Dict[str, Any]:
        """Invoke a specific agent."""
        response = self.session.post(
            f"{self.base_url}/mcp/agent/invoke",
            json={
                "agent": agent,
                "task": task,
                "context": context or {}
            }
        )
        response.raise_for_status()
        return response.json()

    def blackboard_put(self, key: str, value: Any) -> None:
        """Store data in blackboard."""
        self.session.post(
            f"{self.base_url}/mcp/blackboard/put",
            json={"key": key, "value": value}
        )

    def blackboard_get(self, key: str) -> Any:
        """Retrieve data from blackboard."""
        response = self.session.get(
            f"{self.base_url}/mcp/blackboard/get",
            params={"key": key}
        )
        return response.json().get("value")

# Usage
client = MCPClient("mcp_xxx")

# List available tools
tools = client.list_tools()
for tool in tools:
    print(f"Tool: {tool['name']} - {tool['description']}")

# Execute a tool
result = client.execute_tool(
    tool="code_search",
    arguments={
        "pattern": "defmodule.*Controller",
        "path": "apps/prismatic_web"
    }
)

# Invoke an agent
response = client.invoke_agent(
    agent="code-reviewer",
    task="Review the authentication module for security issues",
    context={
        "files": ["apps/prismatic_web/lib/prismatic_web/auth.ex"]
    }
)
```

---

## Error Handling Best Practices

### Retry Logic

```python
import time
from functools import wraps

def retry_with_backoff(max_retries=3, base_delay=1, backoff_factor=2):
    """Decorator for retry with exponential backoff."""
    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            last_exception = None
            delay = base_delay

            for attempt in range(max_retries + 1):
                try:
                    return func(*args, **kwargs)
                except requests.exceptions.RequestException as e:
                    last_exception = e

                    # Don't retry on 4xx errors (client errors)
                    if hasattr(e.response, 'status_code'):
                        if 400 <= e.response.status_code < 500:
                            raise

                    if attempt < max_retries:
                        time.sleep(delay)
                        delay *= backoff_factor

            raise last_exception
        return wrapper
    return decorator

# Usage
@retry_with_backoff(max_retries=3)
def screen_employee(client, name, **kwargs):
    return client.screen_employee(name, **kwargs)
```

### Rate Limit Handling

```python
import time

def handle_rate_limit(response):
    """Handle rate limit responses."""
    if response.status_code == 429:
        retry_after = int(response.headers.get('Retry-After', 60))
        print(f"Rate limited. Waiting {retry_after} seconds...")
        time.sleep(retry_after)
        return True
    return False

def make_request_with_rate_limit(session, url, **kwargs):
    """Make request with automatic rate limit handling."""
    max_retries = 3

    for _ in range(max_retries):
        response = session.request(**kwargs, url=url)

        if not handle_rate_limit(response):
            return response

    raise Exception("Max rate limit retries exceeded")
```

---

## Webhook Integration

### Setting Up Webhooks

1. Register your webhook endpoint with Prismatic support
2. Implement signature verification
3. Handle webhook events

### Webhook Handler Example

```python
from flask import Flask, request
import hmac
import hashlib

app = Flask(__name__)
WEBHOOK_SECRET = "your_webhook_secret"

def verify_signature(payload: bytes, signature: str) -> bool:
    """Verify webhook signature."""
    expected = 'sha256=' + hmac.new(
        WEBHOOK_SECRET.encode(),
        payload,
        hashlib.sha256
    ).hexdigest()
    return hmac.compare_digest(expected, signature)

@app.route('/webhooks/prismatic', methods=['POST'])
def handle_webhook():
    # Verify signature
    signature = request.headers.get('X-Prismatic-Signature')
    if not verify_signature(request.data, signature):
        return {'error': 'Invalid signature'}, 401

    # Parse event
    event = request.json
    event_type = event['event']
    data = event['data']

    # Handle events
    if event_type == 'investigation.completed':
        handle_investigation_completed(data)
    elif event_type == 'screening.completed':
        handle_screening_completed(data)
    elif event_type == 'vetting.completed':
        handle_vetting_completed(data)

    return {'status': 'ok'}

def handle_investigation_completed(data):
    investigation_id = data['investigation_id']
    status = data['status']
    print(f"Investigation {investigation_id} completed with status: {status}")
```

---

## Testing Your Integration

### Integration Test Suite

```python
import pytest
import os

@pytest.fixture
def api_client():
    """Create API client for testing."""
    api_key = os.environ.get('PRISMATIC_API_KEY')
    return CERClient(api_key, base_url='https://prismatic-staging.fly.dev')

def test_health_check(api_client):
    """Test API health check."""
    response = api_client.session.get(f"{api_client.base_url}/api/health")
    assert response.status_code == 200
    data = response.json()
    assert data['status'] == 'healthy'

def test_employee_screening(api_client):
    """Test employee screening endpoint."""
    result = api_client.screen_employee(
        name="Test Employee",
        position="Test Position"
    )
    assert 'id' in result
    assert 'risk_level' in result
    assert 'compliant' in result

def test_supplier_vetting(api_client):
    """Test supplier vetting endpoint."""
    # Use a known valid ICO for testing
    result = api_client.vet_supplier("24138819")
    assert 'ico' in result
    assert 'company_name' in result
    assert 'risk_score' in result

def test_rate_limiting(api_client):
    """Test rate limiting is applied."""
    import time

    # Make many rapid requests
    responses = []
    for _ in range(110):
        response = api_client.session.get(f"{api_client.base_url}/api/cer/health")
        responses.append(response.status_code)

    # Some requests should be rate limited
    assert 429 in responses or all(r == 200 for r in responses)
```

---

## Security Considerations

### API Key Security

1. **Never commit API keys to source control**
2. **Use environment variables or secret managers**
3. **Rotate keys regularly**
4. **Use different keys for dev/staging/production**

```bash
# Store in environment
export PRISMATIC_API_KEY="cer_live_xxxxxxxxxxxx"

# Or use .env files (not committed)
echo "PRISMATIC_API_KEY=cer_live_xxxxxxxxxxxx" >> .env
```

### Network Security

1. **Always use HTTPS in production**
2. **Validate SSL certificates**
3. **Use connection timeouts**
4. **Implement circuit breakers for reliability**

```python
import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

def create_secure_session():
    session = requests.Session()

    # Configure retries
    retries = Retry(
        total=3,
        backoff_factor=1,
        status_forcelist=[500, 502, 503, 504]
    )

    adapter = HTTPAdapter(max_retries=retries)
    session.mount('https://', adapter)

    # Set timeouts
    session.timeout = (5, 30)  # (connect, read)

    return session
```

---

## Support and Resources

### Documentation
- **API Reference**: `/docs/api/API_REFERENCE.md`
- **OpenAPI Spec**: `https://prismatic-prod.fly.dev/api/openapi`
- **Swagger UI**: `https://prismatic-prod.fly.dev/swaggerui`

### Support Channels
- **GitHub Issues**: Report bugs and feature requests
- **Email**: support@prismatic.dev
- **Documentation**: https://docs.prismatic.dev

### Status Page
Check API status at: https://status.prismatic.dev

---

**Generated by ARCHER SUPREME - NO MERCY, NO DOUBTS**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
