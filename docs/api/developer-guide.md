# Developer Guide

**Version**: 2.0.0
**Status**: Production Ready
**Last Updated**: 2026-02-26
**Enterprise Ready**: ✅

---

## Overview

This comprehensive developer guide provides everything you need to integrate with the Prismatic Platform API. Whether you're building a web application, mobile app, or enterprise integration, this guide covers authentication, best practices, SDKs, and advanced integration patterns.

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Authentication & Authorization](#authentication--authorization)
3. [API Reference](#api-reference)
4. [SDKs and Libraries](#sdks-and-libraries)
5. [Integration Patterns](#integration-patterns)
6. [Error Handling](#error-handling)
7. [Rate Limiting](#rate-limiting)
8. [Webhooks](#webhooks)
9. [Best Practices](#best-practices)
10. [Troubleshooting](#troubleshooting)

---

## Quick Start

### Getting Started in 5 Minutes

#### 1. Register for API Access

```bash
# Register for API access
curl -X POST https://api.prismatic-platform.com/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "email": "developer@yourcompany.com",
    "organization": "Your Company",
    "use_case": "OSINT intelligence gathering"
  }'
```

#### 2. Obtain API Credentials

```json
{
  "status": "success",
  "api_key": "***REMOVED***",
  "api_secret": "***REMOVED***",
  "rate_limits": {
    "requests_per_hour": 1000,
    "concurrent_requests": 5
  },
  "documentation_url": "https://docs.prismatic-platform.com",
  "swagger_url": "https://api.prismatic-platform.com/swagger"
}
```

#### 3. Test API Connection

```bash
# Health check
curl -H "Authorization: Bearer ***REMOVED***" \
  https://api.prismatic-platform.com/v1/health
```

```json
{
  "status": "healthy",
  "timestamp": "2026-02-26T10:30:00Z",
  "version": "1.0.0",
  "endpoints": 766,
  "uptime": "99.95%"
}
```

#### 4. Your First API Call

```bash
# Execute OSINT tool
curl -X POST https://api.prismatic-platform.com/v1/osint/shodan/execute \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"query": "example.com"}'
```

### Development Environment Setup

#### Environment Variables

```bash
# .env file
export PRISMATIC_API_KEY="***REMOVED***"
export PRISMATIC_API_BASE_URL="https://api.prismatic-platform.com/v1"
export PRISMATIC_API_TIMEOUT=30000
export PRISMATIC_WEBHOOK_SECRET="***REMOVED***"
```

#### Base Configuration

```javascript
// config.js
const config = {
  apiKey: process.env.PRISMATIC_API_KEY,
  baseUrl: process.env.PRISMATIC_API_BASE_URL,
  timeout: parseInt(process.env.PRISMATIC_API_TIMEOUT),
  retryAttempts: 3,
  retryDelay: 1000
};

export default config;
```

---

## Authentication & Authorization

### Authentication Methods

#### 1. API Key Authentication (Recommended)

```javascript
// JavaScript/Node.js
const headers = {
  'Authorization': `Bearer ${apiKey}`,
  'Content-Type': 'application/json',
  'User-Agent': 'MyApp/1.0.0'
};

fetch('https://api.prismatic-platform.com/v1/agents', { headers })
  .then(response => response.json())
  .then(data => console.log(data));
```

```python
# Python
import requests

headers = {
    'Authorization': f'Bearer {api_key}',
    'Content-Type': 'application/json',
    'User-Agent': 'MyApp/1.0.0'
}

response = requests.get(
    'https://api.prismatic-platform.com/v1/agents',
    headers=headers
)
```

```go
// Go
client := &http.Client{Timeout: 30 * time.Second}
req, _ := http.NewRequest("GET", "https://api.prismatic-platform.com/v1/agents", nil)
req.Header.Set("Authorization", "Bearer "+apiKey)
req.Header.Set("Content-Type", "application/json")

resp, err := client.Do(req)
```

#### 2. OAuth 2.0 (Enterprise)

```javascript
// OAuth 2.0 Authorization Code Flow
const oauth2Config = {
  clientId: 'your_client_id',
  clientSecret: 'your_client_secret',
  authorizationUrl: 'https://auth.prismatic-platform.com/oauth/authorize',
  tokenUrl: 'https://auth.prismatic-platform.com/oauth/token',
  redirectUri: 'https://yourapp.com/callback',
  scopes: ['read', 'write', 'osint', 'agents']
};

// Step 1: Redirect to authorization URL
const authUrl = `${oauth2Config.authorizationUrl}?` +
  `client_id=${oauth2Config.clientId}&` +
  `redirect_uri=${encodeURIComponent(oauth2Config.redirectUri)}&` +
  `response_type=code&` +
  `scope=${oauth2Config.scopes.join(' ')}`;

// Step 2: Exchange authorization code for access token
async function exchangeCodeForToken(authorizationCode) {
  const response = await fetch(oauth2Config.tokenUrl, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      'Authorization': `Basic ${btoa(`${oauth2Config.clientId}:${oauth2Config.clientSecret}`)}`
    },
    body: new URLSearchParams({
      grant_type: 'authorization_code',
      code: authorizationCode,
      redirect_uri: oauth2Config.redirectUri
    })
  });

  return response.json();
}
```

#### 3. JWT Token Authentication

```elixir
# Elixir JWT example
defmodule MyApp.PrismaticClient do
  def authenticate(username, password) do
    credentials = %{
      username: username,
      password: password,
      client_id: Application.get_env(:my_app, :prismatic_client_id)
    }

    case HTTPoison.post(
      "https://auth.prismatic-platform.com/v1/auth/login",
      Jason.encode!(credentials),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"access_token" => token}} ->
            {:ok, token}
          error ->
            {:error, error}
        end

      {:ok, %HTTPoison.Response{status_code: status}} ->
        {:error, :authentication_failed, status}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def make_authenticated_request(token, method, path, body \\ nil) do
    headers = [
      {"Authorization", "Bearer #{token}"},
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    url = "https://api.prismatic-platform.com/v1#{path}"

    HTTPoison.request(method, url, body && Jason.encode!(body), headers)
  end
end
```

### Authorization Scopes

| Scope | Description | Example Endpoints |
|-------|-------------|-------------------|
| `read` | Read access to resources | GET /agents, GET /osint/tools |
| `write` | Write access to resources | POST /osint/execute, PUT /agents/config |
| `admin` | Administrative operations | POST /admin/rescan, DELETE /admin/cache |
| `osint` | OSINT tool execution | POST /osint/*/execute |
| `agents` | AI agent interaction | POST /agents/*/interact |
| `analytics` | Analytics and reporting | GET /analytics/*, GET /metrics/* |

---

## API Reference

### Core Endpoints

#### Platform Management

```http
GET /api/v1/health
```
**Description**: Check API health and status
**Authentication**: None required
**Rate Limit**: 1000/hour

**Response**:
```json
{
  "status": "healthy",
  "timestamp": "2026-02-26T10:30:00Z",
  "version": "1.0.0",
  "endpoints_discovered": 766,
  "uptime_percentage": 99.95
}
```

```http
GET /api/v1/endpoints
```
**Description**: List all available endpoints
**Authentication**: API Key required
**Rate Limit**: 100/hour

**Response**:
```json
{
  "endpoints": [
    {
      "app": "osint",
      "action": "execute",
      "method": "POST",
      "path": "/api/v1/osint/{tool}/execute",
      "description": "Execute OSINT tool",
      "parameters": ["tool", "query"]
    }
  ],
  "total_count": 766
}
```

#### OSINT Tools (127 Available)

```http
POST /api/v1/osint/{tool}/execute
```
**Description**: Execute specific OSINT tool
**Authentication**: API Key required
**Rate Limit**: 100/hour per tool

**Parameters**:
- `tool` (path): Tool identifier (e.g., "shodan", "virustotal")
- `query` (body): Search query or target identifier
- `options` (body, optional): Tool-specific options

**Request**:
```json
{
  "query": "example.com",
  "options": {
    "include_subdomains": true,
    "timeout": 30000
  }
}
```

**Response**:
```json
{
  "status": "success",
  "tool": "shodan",
  "query": "example.com",
  "data": {
    "results": [...],
    "count": 15
  },
  "metadata": {
    "execution_time": 2340,
    "tool_version": "1.2.3",
    "rate_limit_remaining": 95
  }
}
```

#### AI Agents (531 Available)

```http
POST /api/v1/agents/{agent_id}/interact
```
**Description**: Interact with AI agent
**Authentication**: API Key required
**Rate Limit**: 50/hour per agent

**Parameters**:
- `agent_id` (path): Agent identifier
- `message` (body): Message or instruction for the agent
- `context` (body, optional): Additional context

**Request**:
```json
{
  "message": "Analyze the security posture of example.com",
  "context": {
    "investigation_id": "inv-123",
    "priority": "high"
  }
}
```

**Response**:
```json
{
  "status": "success",
  "agent": "intelligence-analyst",
  "response": {
    "analysis": "...",
    "recommendations": [...],
    "confidence_score": 0.85
  },
  "metadata": {
    "processing_time": 5430,
    "model_version": "1.0.0"
  }
}
```

### Advanced Endpoints

#### Batch Operations

```http
POST /api/v1/batch/execute
```
**Description**: Execute multiple operations in a single request
**Authentication**: API Key required
**Rate Limit**: 10/hour

**Request**:
```json
{
  "operations": [
    {
      "id": "op1",
      "type": "osint",
      "tool": "shodan",
      "query": "example.com"
    },
    {
      "id": "op2",
      "type": "agent",
      "agent": "threat-hunter",
      "message": "Hunt for threats in example.com"
    }
  ]
}
```

**Response**:
```json
{
  "status": "success",
  "results": [
    {
      "id": "op1",
      "status": "success",
      "data": {...}
    },
    {
      "id": "op2",
      "status": "success",
      "data": {...}
    }
  ]
}
```

---

## SDKs and Libraries

### Official SDKs

#### JavaScript/TypeScript SDK

```bash
npm install @prismatic/api-client
```

```typescript
import { PrismaticClient } from '@prismatic/api-client';

const client = new PrismaticClient({
  apiKey: '***REMOVED***',
  baseUrl: 'https://api.prismatic-platform.com/v1',
  timeout: 30000,
  retryAttempts: 3
});

// Execute OSINT tool
const result = await client.osint.execute('shodan', {
  query: 'example.com',
  options: { include_subdomains: true }
});

// Interact with AI agent
const analysis = await client.agents.interact('intelligence-analyst', {
  message: 'Analyze example.com security posture'
});

// Error handling
try {
  const result = await client.osint.execute('nonexistent-tool', { query: 'test' });
} catch (error) {
  if (error instanceof PrismaticError) {
    console.error(`API Error: ${error.code} - ${error.message}`);
  }
}
```

#### Python SDK

```bash
pip install prismatic-client
```

```python
from prismatic_client import PrismaticClient
from prismatic_client.exceptions import PrismaticError

client = PrismaticClient(
    api_key='***REMOVED***',
    base_url='https://api.prismatic-platform.com/v1',
    timeout=30,
    retry_attempts=3
)

# Execute OSINT tool
result = client.osint.execute(
    tool='shodan',
    query='example.com',
    options={'include_subdomains': True}
)

# Interact with AI agent
analysis = client.agents.interact(
    agent='intelligence-analyst',
    message='Analyze example.com security posture'
)

# Async support
import asyncio
from prismatic_client.aio import AsyncPrismaticClient

async def main():
    async_client = AsyncPrismaticClient(api_key='***REMOVED***')

    result = await async_client.osint.execute('shodan', {'query': 'example.com'})
    print(result)

asyncio.run(main())
```

#### Go SDK

```bash
go get github.com/prismatic-platform/go-client
```

```go
package main

import (
    "context"
    "fmt"
    "log"

    "github.com/prismatic-platform/go-client/prismatic"
)

func main() {
    client := prismatic.NewClient(&prismatic.Config{
        APIKey:  "***REMOVED***",
        BaseURL: "https://api.prismatic-platform.com/v1",
        Timeout: 30 * time.Second,
    })

    ctx := context.Background()

    // Execute OSINT tool
    result, err := client.OSINT.Execute(ctx, &prismatic.OSINTRequest{
        Tool:  "shodan",
        Query: "example.com",
        Options: map[string]interface{}{
            "include_subdomains": true,
        },
    })
    if err != nil {
        log.Fatal(err)
    }

    fmt.Printf("Results: %+v\n", result)

    // Interact with AI agent
    analysis, err := client.Agents.Interact(ctx, &prismatic.AgentRequest{
        Agent:   "intelligence-analyst",
        Message: "Analyze example.com security posture",
    })
    if err != nil {
        log.Fatal(err)
    }

    fmt.Printf("Analysis: %+v\n", analysis)
}
```

### Community Libraries

| Language | Library | Maintainer | Status |
|----------|---------|------------|--------|
| **PHP** | prismatic/php-client | Community | Active |
| **Ruby** | prismatic-ruby | Community | Active |
| **Java** | prismatic-java-sdk | Community | Beta |
| **C#** | Prismatic.Client | Community | Beta |
| **Rust** | prismatic-rs | Community | Alpha |

---

## Integration Patterns

### Real-time Integration with WebSockets

```javascript
// WebSocket connection for real-time updates
const ws = new WebSocket('wss://api.prismatic-platform.com/v1/ws');

ws.onopen = () => {
  // Authenticate WebSocket connection
  ws.send(JSON.stringify({
    type: 'auth',
    token: '***REMOVED***'
  }));

  // Subscribe to investigation updates
  ws.send(JSON.stringify({
    type: 'subscribe',
    channels: ['investigations', 'osint-results', 'agent-responses']
  }));
};

ws.onmessage = (event) => {
  const message = JSON.parse(event.data);

  switch (message.type) {
    case 'osint-result':
      handleOSINTResult(message.data);
      break;
    case 'agent-response':
      handleAgentResponse(message.data);
      break;
    case 'investigation-update':
      handleInvestigationUpdate(message.data);
      break;
  }
};
```

### Webhook Integration

```javascript
// Webhook endpoint implementation
const express = require('express');
const crypto = require('crypto');

const app = express();

// Webhook verification middleware
const verifyWebhook = (req, res, next) => {
  const signature = req.headers['x-prismatic-signature'];
  const payload = JSON.stringify(req.body);
  const secret = process.env.PRISMATIC_WEBHOOK_SECRET;

  const expectedSignature = crypto
    .createHmac('sha256', secret)
    .update(payload)
    .digest('hex');

  if (signature !== `sha256=${expectedSignature}`) {
    return res.status(401).json({ error: 'Invalid signature' });
  }

  next();
};

app.post('/webhooks/prismatic', verifyWebhook, (req, res) => {
  const { type, data } = req.body;

  switch (type) {
    case 'osint.execution.completed':
      handleOSINTCompletion(data);
      break;
    case 'investigation.status.changed':
      handleInvestigationChange(data);
      break;
    case 'agent.interaction.finished':
      handleAgentInteraction(data);
      break;
  }

  res.status(200).json({ received: true });
});
```

### Polling Integration

```python
import time
import asyncio
from prismatic_client import PrismaticClient

class PrismaticPoller:
    def __init__(self, client):
        self.client = client
        self.polling_interval = 30  # seconds
        self.running = False

    async def start_polling(self):
        self.running = True
        while self.running:
            try:
                # Poll for investigation updates
                investigations = await self.client.investigations.list(
                    status='in_progress'
                )

                for investigation in investigations:
                    await self.check_investigation_progress(investigation)

                # Poll for completed OSINT executions
                completed_executions = await self.client.osint.list_executions(
                    status='completed',
                    since=datetime.now() - timedelta(minutes=5)
                )

                for execution in completed_executions:
                    await self.process_osint_results(execution)

            except Exception as e:
                logger.error(f"Polling error: {e}")

            await asyncio.sleep(self.polling_interval)

    def stop_polling(self):
        self.running = False
```

---

## Error Handling

### Standard Error Response Format

All API errors follow a consistent format:

```json
{
  "error": {
    "code": "VALIDATION_FAILED",
    "message": "Request validation failed",
    "details": {
      "field_errors": {
        "query": ["This field is required"],
        "timeout": ["Must be between 1000 and 300000"]
      }
    },
    "request_id": "req-abc123def456",
    "timestamp": "2026-02-26T10:30:00Z"
  }
}
```

### Error Codes

| Code | HTTP Status | Description | Retry Strategy |
|------|-------------|-------------|----------------|
| `AUTHENTICATION_FAILED` | 401 | Invalid or expired credentials | Refresh token and retry |
| `AUTHORIZATION_FAILED` | 403 | Insufficient permissions | Check scopes and permissions |
| `VALIDATION_FAILED` | 422 | Request validation errors | Fix request and retry |
| `RATE_LIMIT_EXCEEDED` | 429 | Too many requests | Wait and retry with backoff |
| `RESOURCE_NOT_FOUND` | 404 | Requested resource not found | Do not retry |
| `INTERNAL_ERROR` | 500 | Server internal error | Retry with exponential backoff |
| `SERVICE_UNAVAILABLE` | 503 | Service temporarily unavailable | Retry with exponential backoff |
| `TIMEOUT` | 504 | Request timeout | Retry with longer timeout |

### Error Handling Best Practices

```javascript
// JavaScript error handling with exponential backoff
class PrismaticAPIError extends Error {
  constructor(response, requestId) {
    super(response.error.message);
    this.name = 'PrismaticAPIError';
    this.code = response.error.code;
    this.statusCode = response.status;
    this.details = response.error.details;
    this.requestId = requestId;
  }
}

async function makeAPIRequest(url, options, maxRetries = 3) {
  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    try {
      const response = await fetch(url, options);

      if (response.ok) {
        return await response.json();
      }

      const errorData = await response.json();
      const error = new PrismaticAPIError(errorData, response.headers.get('x-request-id'));

      // Determine if error is retryable
      if (!isRetryableError(error) || attempt === maxRetries) {
        throw error;
      }

      // Calculate backoff delay
      const delay = Math.min(1000 * Math.pow(2, attempt), 30000);
      await sleep(delay);

    } catch (error) {
      if (attempt === maxRetries || !isRetryableError(error)) {
        throw error;
      }

      const delay = Math.min(1000 * Math.pow(2, attempt), 30000);
      await sleep(delay);
    }
  }
}

function isRetryableError(error) {
  const retryableCodes = [
    'RATE_LIMIT_EXCEEDED',
    'INTERNAL_ERROR',
    'SERVICE_UNAVAILABLE',
    'TIMEOUT'
  ];

  return retryableCodes.includes(error.code) || error.statusCode >= 500;
}
```

---

## Rate Limiting

### Rate Limit Headers

Every API response includes rate limiting information:

```http
HTTP/1.1 200 OK
X-RateLimit-Limit: 1000
X-RateLimit-Remaining: 999
X-RateLimit-Reset: 1640995200
X-RateLimit-Window: 3600
Content-Type: application/json
```

### Rate Limit Policies

| Plan | Requests/Hour | Concurrent | Burst |
|------|---------------|------------|-------|
| **Free** | 1,000 | 5 | 50 |
| **Professional** | 10,000 | 25 | 100 |
| **Enterprise** | 100,000 | 100 | 500 |

### Handling Rate Limits

```python
import time
from datetime import datetime

class RateLimitManager:
    def __init__(self):
        self.request_times = []
        self.rate_limit_reset = None

    def wait_if_needed(self, rate_limit_remaining, rate_limit_reset):
        """Wait if approaching rate limits"""
        now = time.time()

        # Remove old requests (outside current window)
        hour_ago = now - 3600
        self.request_times = [t for t in self.request_times if t > hour_ago]

        # If we're close to rate limit, wait
        if rate_limit_remaining < 10:
            reset_time = datetime.fromtimestamp(rate_limit_reset)
            wait_time = (reset_time - datetime.now()).total_seconds()

            if wait_time > 0:
                print(f"Rate limit approaching, waiting {wait_time} seconds")
                time.sleep(wait_time + 1)

    def record_request(self):
        """Record that a request was made"""
        self.request_times.append(time.time())
```

---

## Webhooks

### Webhook Configuration

```http
POST /api/v1/webhooks
Authorization: Bearer ***REMOVED***
Content-Type: application/json

{
  "url": "https://yourapp.com/webhooks/prismatic",
  "events": [
    "osint.execution.completed",
    "investigation.status.changed",
    "agent.interaction.finished"
  ],
  "secret": "whsec_your_webhook_secret"
}
```

### Webhook Events

| Event | Description | Payload |
|-------|-------------|---------|
| `osint.execution.completed` | OSINT tool execution finished | Tool, query, results, metadata |
| `osint.execution.failed` | OSINT tool execution failed | Tool, query, error details |
| `agent.interaction.finished` | Agent interaction completed | Agent, message, response |
| `investigation.created` | New investigation created | Investigation details |
| `investigation.status.changed` | Investigation status updated | Investigation, old/new status |
| `alert.triggered` | Security alert triggered | Alert details, severity |

### Webhook Verification

```javascript
// Webhook signature verification
const crypto = require('crypto');

function verifyWebhookSignature(payload, signature, secret) {
  const expectedSignature = crypto
    .createHmac('sha256', secret)
    .update(payload)
    .digest('hex');

  return `sha256=${expectedSignature}` === signature;
}

// Express.js webhook handler
app.post('/webhooks/prismatic', express.raw({type: 'application/json'}), (req, res) => {
  const signature = req.headers['x-prismatic-signature'];
  const secret = process.env.PRISMATIC_WEBHOOK_SECRET;

  if (!verifyWebhookSignature(req.body, signature, secret)) {
    return res.status(401).send('Unauthorized');
  }

  const event = JSON.parse(req.body);

  // Process the webhook event
  processWebhookEvent(event);

  res.status(200).send('OK');
});
```

---

## Best Practices

### API Design Principles

#### 1. Idempotency

```javascript
// Use idempotency keys for critical operations
const idempotencyKey = generateUUID();

const result = await client.request('/api/v1/investigations', {
  method: 'POST',
  headers: {
    'Idempotency-Key': idempotencyKey
  },
  body: investigationData
});
```

#### 2. Pagination

```javascript
// Handle paginated responses
async function getAllResults(endpoint, params = {}) {
  let allResults = [];
  let nextCursor = null;

  do {
    const response = await client.request(endpoint, {
      ...params,
      cursor: nextCursor,
      limit: 100
    });

    allResults.push(...response.data);
    nextCursor = response.pagination?.next_cursor;

  } while (nextCursor);

  return allResults;
}
```

#### 3. Caching

```javascript
// Implement intelligent caching
class APICache {
  constructor(ttl = 300000) { // 5 minutes default
    this.cache = new Map();
    this.ttl = ttl;
  }

  get(key) {
    const item = this.cache.get(key);
    if (!item) return null;

    if (Date.now() > item.expiry) {
      this.cache.delete(key);
      return null;
    }

    return item.data;
  }

  set(key, data) {
    this.cache.set(key, {
      data,
      expiry: Date.now() + this.ttl
    });
  }
}

// Usage
const cache = new APICache();

async function cachedApiCall(endpoint, params) {
  const cacheKey = `${endpoint}-${JSON.stringify(params)}`;

  let result = cache.get(cacheKey);
  if (result) {
    return result;
  }

  result = await client.request(endpoint, params);
  cache.set(cacheKey, result);

  return result;
}
```

### Security Best Practices

#### 1. API Key Management

```javascript
// Environment-based configuration
const config = {
  apiKey: process.env.PRISMATIC_API_KEY,
  // Never hardcode API keys in source code
  // Use environment variables or secure key management
};

// Rotate API keys regularly
async function rotateApiKey() {
  const newKey = await client.auth.rotateKey();

  // Update environment configuration
  await updateEnvironmentVariable('PRISMATIC_API_KEY', newKey.key);

  // Update client configuration
  client.updateApiKey(newKey.key);
}
```

#### 2. Request Signing

```javascript
// Sign sensitive requests
function signRequest(method, url, body, timestamp, apiSecret) {
  const payload = `${method}|${url}|${body}|${timestamp}`;

  return crypto
    .createHmac('sha256', apiSecret)
    .update(payload)
    .digest('hex');
}

// Add signature to request
const timestamp = Date.now().toString();
const signature = signRequest('POST', '/api/v1/sensitive-operation', requestBody, timestamp, apiSecret);

const headers = {
  'Authorization': `Bearer ${apiKey}`,
  'X-Timestamp': timestamp,
  'X-Signature': signature
};
```

### Performance Optimization

#### 1. Concurrent Requests

```javascript
// Process multiple requests concurrently
async function processInvestigationsConcurrently(targets) {
  const concurrencyLimit = 5;
  const results = [];

  for (let i = 0; i < targets.length; i += concurrencyLimit) {
    const batch = targets.slice(i, i + concurrencyLimit);

    const batchPromises = batch.map(target =>
      client.osint.execute('comprehensive-scan', { query: target })
    );

    const batchResults = await Promise.all(batchPromises);
    results.push(...batchResults);

    // Small delay between batches to respect rate limits
    if (i + concurrencyLimit < targets.length) {
      await sleep(1000);
    }
  }

  return results;
}
```

#### 2. Request Batching

```javascript
// Batch multiple operations
class RequestBatcher {
  constructor(client, batchSize = 10, flushInterval = 1000) {
    this.client = client;
    this.batchSize = batchSize;
    this.flushInterval = flushInterval;
    this.queue = [];
    this.timer = null;
  }

  add(operation) {
    return new Promise((resolve, reject) => {
      this.queue.push({ operation, resolve, reject });

      if (this.queue.length >= this.batchSize) {
        this.flush();
      } else if (!this.timer) {
        this.timer = setTimeout(() => this.flush(), this.flushInterval);
      }
    });
  }

  async flush() {
    if (this.queue.length === 0) return;

    const batch = this.queue.splice(0, this.batchSize);

    if (this.timer) {
      clearTimeout(this.timer);
      this.timer = null;
    }

    try {
      const operations = batch.map(item => item.operation);
      const results = await this.client.batch.execute(operations);

      batch.forEach((item, index) => {
        item.resolve(results[index]);
      });
    } catch (error) {
      batch.forEach(item => {
        item.reject(error);
      });
    }
  }
}
```

---

## Troubleshooting

### Common Issues and Solutions

#### 1. Authentication Issues

**Problem**: `AUTHENTICATION_FAILED` error

**Solutions**:
```javascript
// Check API key format
if (!apiKey.startsWith('prn_')) {
  throw new Error('Invalid API key format');
}

// Verify API key is not expired
const keyInfo = await client.auth.validateKey();
if (keyInfo.expires_at && new Date(keyInfo.expires_at) < new Date()) {
  throw new Error('API key has expired');
}

// Check for correct header format
const headers = {
  'Authorization': `Bearer ${apiKey}`, // Correct format
  // Not: 'Authorization': apiKey
};
```

#### 2. Rate Limiting

**Problem**: Frequent `RATE_LIMIT_EXCEEDED` errors

**Solutions**:
```javascript
// Implement exponential backoff
async function makeRequestWithBackoff(request, maxAttempts = 3) {
  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await request();
    } catch (error) {
      if (error.code === 'RATE_LIMIT_EXCEEDED' && attempt < maxAttempts) {
        const delay = Math.pow(2, attempt) * 1000; // Exponential backoff
        await sleep(delay);
        continue;
      }
      throw error;
    }
  }
}

// Monitor rate limits
function monitorRateLimits(response) {
  const remaining = response.headers['x-ratelimit-remaining'];
  const reset = response.headers['x-ratelimit-reset'];

  if (remaining < 10) {
    console.warn(`Rate limit running low: ${remaining} requests remaining`);
  }

  if (remaining === 0) {
    const resetTime = new Date(parseInt(reset) * 1000);
    console.warn(`Rate limit exceeded. Resets at: ${resetTime}`);
  }
}
```

#### 3. Timeout Issues

**Problem**: Requests timing out

**Solutions**:
```javascript
// Adjust timeout for different operations
const timeouts = {
  'osint.execute': 60000,      // 1 minute for OSINT tools
  'agent.interact': 120000,    // 2 minutes for AI agents
  'batch.execute': 300000,     // 5 minutes for batch operations
  default: 30000               // 30 seconds default
};

async function makeRequestWithTimeout(endpoint, data, operation) {
  const timeout = timeouts[operation] || timeouts.default;

  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), timeout);

  try {
    const response = await fetch(endpoint, {
      ...data,
      signal: controller.signal
    });

    clearTimeout(timeoutId);
    return response;
  } catch (error) {
    if (error.name === 'AbortError') {
      throw new Error(`Request timed out after ${timeout}ms`);
    }
    throw error;
  }
}
```

#### 4. Data Validation Errors

**Problem**: `VALIDATION_FAILED` errors

**Solutions**:
```javascript
// Validate data before sending
function validateOSINTRequest(data) {
  const errors = {};

  if (!data.query || typeof data.query !== 'string') {
    errors.query = 'Query is required and must be a string';
  }

  if (data.query && data.query.length > 1000) {
    errors.query = 'Query must be less than 1000 characters';
  }

  if (data.timeout && (data.timeout < 1000 || data.timeout > 300000)) {
    errors.timeout = 'Timeout must be between 1000 and 300000 milliseconds';
  }

  if (Object.keys(errors).length > 0) {
    throw new ValidationError(errors);
  }
}

// Use before API calls
try {
  validateOSINTRequest(requestData);
  const result = await client.osint.execute(tool, requestData);
} catch (error) {
  if (error instanceof ValidationError) {
    console.error('Validation errors:', error.errors);
  }
  throw error;
}
```

### Debug Mode

```javascript
// Enable debug mode for detailed logging
const client = new PrismaticClient({
  apiKey: '***REMOVED***',
  debug: true, // Enable debug logging
  logLevel: 'debug'
});

// Custom request interceptor
client.interceptors.request.use(request => {
  console.log('Request:', {
    method: request.method,
    url: request.url,
    headers: request.headers,
    data: request.data
  });
  return request;
});

client.interceptors.response.use(
  response => {
    console.log('Response:', {
      status: response.status,
      headers: response.headers,
      data: response.data
    });
    return response;
  },
  error => {
    console.error('Error:', {
      status: error.response?.status,
      data: error.response?.data,
      message: error.message
    });
    return Promise.reject(error);
  }
);
```

---

## Support and Resources

### Documentation Resources

- **[Interactive API Explorer](https://api.prismatic-platform.com/swagger)** - Test APIs in your browser
- **[OpenAPI Specification](openapi-spec.md)** - Complete API specification
- **[Performance Benchmarks](performance-benchmarks.md)** - Performance characteristics
- **[Security Compliance](security-compliance.md)** - Security and compliance information

### Community and Support

- **Developer Portal**: https://developers.prismatic-platform.com
- **Community Forum**: https://community.prismatic-platform.com
- **GitHub**: https://github.com/prismatic-platform/api-examples
- **Stack Overflow**: Tag questions with `prismatic-platform`

### Professional Support

| Support Tier | Response Time | Channel | Price |
|--------------|---------------|---------|-------|
| **Community** | Best effort | Forum, GitHub | Free |
| **Professional** | 4 hours | Email, Chat | $25,000/year |
| **Enterprise** | 1 hour | Phone, Email, Chat | $75,000/year |
| **Premium** | 15 minutes | Dedicated TAM | $200,000/year |

### Contact Information

- **Technical Support**: dev-support@prismatic-platform.com
- **Sales**: sales@prismatic-platform.com
- **Security Issues**: security@prismatic-platform.com
- **Emergency Hotline**: +1-800-PRISMATIC (Enterprise+ only)

---

## Conclusion

The Prismatic Platform API provides a comprehensive, developer-friendly interface to advanced intelligence gathering and AI analysis capabilities. With our robust SDKs, extensive documentation, and enterprise-grade support, you can quickly integrate powerful OSINT and AI functionality into your applications.

Start building today with our free tier, and scale to enterprise when you're ready. Our API is designed to grow with your needs, from prototype to production at scale.

---

*Enterprise-grade developer guide for production integration.*
*Guide Version 2.0.0 | API Version 1.0.0 | 2026-02-26*

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)