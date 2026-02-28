# Sparkline History API - Lovable Integration Guide

**Version**: 1.0
**Last Updated**: 2026-01-14
**Status**: ✅ Production Ready

---

## 📋 Overview

The Sparkline History API provides access to recent analysis results for authenticated users. This endpoint enables displaying analysis history in the Lovable frontend, allowing users to review past analyses and track their activity.

### Key Features

- ✅ **JWT Authentication**: Same auth system as billing endpoints
- ✅ **Workspace Isolation**: Users only see their own analyses
- ✅ **Auto-Retention**: Keeps 10 most recent analyses per workspace
- ✅ **Pagination**: Configurable limit (1-100 results)
- ✅ **Content Truncation**: Input content limited to 200 chars for performance
- ✅ **Delete Support**: Users can remove individual analyses

---

## 🔐 Authentication

**Requires JWT Bearer Token** (same as billing endpoints)

```typescript
// Include JWT token in request headers
const response = await fetch('https://api.viral.expert/api/v1/history', {
  headers: {
    'Authorization': `Bearer ${jwtToken}`,
    'Content-Type': 'application/json'
  }
});
```

### How to Get JWT Token

**Option 1: Email/Password Login**
```typescript
const loginResponse = await fetch('https://api.viral.expert/api/v1/login', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    email: 'user@example.com',
    password: 'securePassword123'
  })
});

const { token } = await loginResponse.json();
// Use this token for history requests
```

**Option 2: API Key Provisioning**
```typescript
const provisionResponse = await fetch('https://api.viral.expert/api/v1/provision', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    email: 'user@example.com'
  })
});

const { sparkline_api_key } = await provisionResponse.json();
// Use this as Bearer token
```

---

## 📡 Endpoints

### GET /api/v1/history

**Retrieve analysis history for authenticated workspace**

#### Request

```http
GET /api/v1/history?limit=20 HTTP/1.1
Host: api.viral.expert
Authorization: Bearer ***REMOVED***
Content-Type: application/json
```

#### Query Parameters

| Parameter | Type | Required | Default | Range | Description |
|-----------|------|----------|---------|-------|-------------|
| `limit` | integer | No | 10 | 1-100 | Number of analyses to return |

#### Response (200 OK)

```json
{
  "data": [
    {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "input_type": "text",
      "input_content": "What is the weather today? This is a sample analysis that might be longer but gets truncated to 200 characters for performance reasons...",
      "platform": "anthropic",
      "confidence_score": 0.95,
      "result_summary": "Weather inquiry - informational request",
      "processing_time_ms": 234,
      "created_at": "2026-01-14T10:30:45Z"
    },
    {
      "id": "660e8400-e29b-41d4-a716-446655440001",
      "input_type": "image",
      "input_content": null,
      "platform": "anthropic",
      "confidence_score": 0.87,
      "result_summary": "Image analysis - product identification",
      "processing_time_ms": 1523,
      "created_at": "2026-01-14T09:15:22Z"
    },
    {
      "id": "770e8400-e29b-41d4-a716-446655440002",
      "input_type": "combined",
      "input_content": "Analyze this product image and tell me about pricing",
      "platform": "anthropic",
      "confidence_score": 0.92,
      "result_summary": "Combined analysis - pricing inquiry with image",
      "processing_time_ms": 1876,
      "created_at": "2026-01-14T08:42:11Z"
    }
  ],
  "meta": {
    "count": 3,
    "limit": 20
  }
}
```

#### Response Fields

| Field | Type | Description |
|-------|------|-------------|
| `data` | array | Array of analysis records |
| `data[].id` | string (UUID) | Unique analysis identifier |
| `data[].input_type` | string | Type of input: `"text"`, `"image"`, or `"combined"` |
| `data[].input_content` | string \| null | Input text (truncated to 200 chars), null for pure image analyses |
| `data[].platform` | string | Analysis platform used (typically `"anthropic"`) |
| `data[].confidence_score` | float \| null | Confidence score (0.0-1.0), rounded to 2 decimals |
| `data[].result_summary` | string \| null | Brief summary of analysis result |
| `data[].processing_time_ms` | integer \| null | Processing time in milliseconds |
| `data[].created_at` | string | ISO 8601 timestamp of analysis creation |
| `meta.count` | integer | Number of analyses returned |
| `meta.limit` | integer | Limit parameter used |

#### Error Responses

**401 Unauthorized** - Missing or invalid JWT token
```json
{
  "error": {
    "code": "unauthorized",
    "message": "Authentication required"
  }
}
```

**500 Internal Server Error** - Database or server error
```json
{
  "error": {
    "code": "database_error",
    "message": "Failed to retrieve analysis history",
    "details": "..."
  }
}
```

---

### DELETE /api/v1/history/:id

**Delete a specific analysis from history**

#### Request

```http
DELETE /api/v1/history/550e8400-e29b-41d4-a716-446655440000 HTTP/1.1
Host: api.viral.expert
Authorization: Bearer ***REMOVED***
```

#### Path Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `id` | string (UUID) | Yes | Analysis ID to delete |

#### Response (204 No Content)

```
(empty response body)
```

#### Error Responses

**404 Not Found** - Analysis doesn't exist or doesn't belong to workspace
```json
{
  "error": {
    "code": "not_found",
    "message": "Analysis not found or does not belong to this workspace"
  }
}
```

**500 Internal Server Error** - Deletion failed
```json
{
  "error": {
    "code": "deletion_failed",
    "message": "Failed to delete analysis",
    "details": "..."
  }
}
```

---

## 🎯 Key Behaviors

### 1. Automatic Retention

- **Maximum**: 10 analyses per workspace
- **Order**: Newest first (by `created_at`)
- **Auto-cleanup**: Older analyses automatically deleted when limit exceeded

### 2. Content Truncation

- **Text content**: Truncated to 200 characters with `"..."` suffix
- **Rationale**: Performance optimization for list view
- **Full content**: Available via dedicated analysis detail endpoint (if needed)

### 3. Workspace Isolation

- Users **only** see their own workspace's analyses
- JWT token determines workspace context
- No cross-workspace data leakage

### 4. Status Filtering

- Returns **only completed analyses** (status = "completed")
- Failed/pending analyses not included
- Ensures consistent, reliable history

---

## 💻 Lovable Integration Examples

### React/TypeScript Hook

```typescript
// hooks/useAnalysisHistory.ts
import { useState, useEffect } from 'react';

interface Analysis {
  id: string;
  input_type: 'text' | 'image' | 'combined';
  input_content: string | null;
  platform: string;
  confidence_score: number | null;
  result_summary: string | null;
  processing_time_ms: number | null;
  created_at: string;
}

interface HistoryResponse {
  data: Analysis[];
  meta: {
    count: number;
    limit: number;
  };
}

export function useAnalysisHistory(token: string, limit: number = 10) {
  const [history, setHistory] = useState<Analysis[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!token) return;

    const fetchHistory = async () => {
      try {
        setLoading(true);
        const response = await fetch(
          `https://api.viral.expert/api/v1/history?limit=${limit}`,
          {
            headers: {
              'Authorization': `Bearer ${token}`,
              'Content-Type': 'application/json'
            }
          }
        );

        if (!response.ok) {
          throw new Error(`HTTP ${response.status}: ${response.statusText}`);
        }

        const data: HistoryResponse = await response.json();
        setHistory(data.data);
        setError(null);
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Failed to load history');
        setHistory([]);
      } finally {
        setLoading(false);
      }
    };

    fetchHistory();
  }, [token, limit]);

  const deleteAnalysis = async (id: string) => {
    try {
      const response = await fetch(
        `https://api.viral.expert/api/v1/history/${id}`,
        {
          method: 'DELETE',
          headers: {
            'Authorization': `Bearer ${token}`
          }
        }
      );

      if (response.status === 204) {
        // Success - remove from local state
        setHistory(prev => prev.filter(a => a.id !== id));
        return true;
      }

      throw new Error(`HTTP ${response.status}`);
    } catch (err) {
      console.error('Delete failed:', err);
      return false;
    }
  };

  const refresh = () => {
    // Trigger re-fetch by toggling loading
    setLoading(true);
  };

  return { history, loading, error, deleteAnalysis, refresh };
}
```

### History List Component

```typescript
// components/AnalysisHistory.tsx
import React from 'react';
import { useAnalysisHistory } from '@/hooks/useAnalysisHistory';
import { formatDistanceToNow } from 'date-fns';

interface Props {
  token: string;
  limit?: number;
}

export function AnalysisHistory({ token, limit = 20 }: Props) {
  const { history, loading, error, deleteAnalysis, refresh } = useAnalysisHistory(token, limit);

  if (loading) {
    return (
      <div className="flex items-center justify-center p-8">
        <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary-600" />
      </div>
    );
  }

  if (error) {
    return (
      <div className="bg-red-50 border border-red-200 rounded-lg p-4 text-red-800">
        <p className="font-semibold">Failed to load history</p>
        <p className="text-sm mt-1">{error}</p>
        <button
          onClick={refresh}
          className="mt-2 text-sm underline hover:no-underline"
        >
          Try again
        </button>
      </div>
    );
  }

  if (history.length === 0) {
    return (
      <div className="text-center p-8 text-gray-500">
        <p>No analysis history yet</p>
        <p className="text-sm mt-1">Your recent analyses will appear here</p>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      {history.map((analysis) => (
        <div
          key={analysis.id}
          className="bg-white border border-gray-200 rounded-lg p-4 hover:shadow-md transition-shadow"
        >
          <div className="flex items-start justify-between">
            <div className="flex-1">
              {/* Type Badge */}
              <span className={`
                inline-block px-2 py-1 rounded text-xs font-medium mb-2
                ${analysis.input_type === 'text' ? 'bg-blue-100 text-blue-800' : ''}
                ${analysis.input_type === 'image' ? 'bg-purple-100 text-purple-800' : ''}
                ${analysis.input_type === 'combined' ? 'bg-green-100 text-green-800' : ''}
              `}>
                {analysis.input_type}
              </span>

              {/* Input Content */}
              {analysis.input_content && (
                <p className="text-gray-700 text-sm mb-2 line-clamp-2">
                  {analysis.input_content}
                </p>
              )}

              {/* Result Summary */}
              {analysis.result_summary && (
                <p className="text-gray-600 text-xs italic mb-2">
                  {analysis.result_summary}
                </p>
              )}

              {/* Metadata */}
              <div className="flex items-center gap-4 text-xs text-gray-500">
                <span>
                  {formatDistanceToNow(new Date(analysis.created_at), { addSuffix: true })}
                </span>
                {analysis.confidence_score && (
                  <span>
                    Confidence: {(analysis.confidence_score * 100).toFixed(0)}%
                  </span>
                )}
                {analysis.processing_time_ms && (
                  <span>
                    {analysis.processing_time_ms}ms
                  </span>
                )}
              </div>
            </div>

            {/* Delete Button */}
            <button
              onClick={() => {
                if (confirm('Delete this analysis?')) {
                  deleteAnalysis(analysis.id);
                }
              }}
              className="ml-4 text-gray-400 hover:text-red-600 transition-colors"
              aria-label="Delete analysis"
            >
              <svg className="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16" />
              </svg>
            </button>
          </div>
        </div>
      ))}
    </div>
  );
}
```

### Usage in Lovable App

```typescript
// In your main app component
import { AnalysisHistory } from '@/components/AnalysisHistory';
import { useAuth } from '@/hooks/useAuth'; // Your auth hook

export default function Dashboard() {
  const { token } = useAuth(); // Get JWT from your auth system

  return (
    <div className="container mx-auto px-4 py-8">
      <h1 className="text-3xl font-bold mb-6">Analysis History</h1>

      {token ? (
        <AnalysisHistory token={token} limit={20} />
      ) : (
        <p>Please log in to view your analysis history</p>
      )}
    </div>
  );
}
```

---

## 🔄 Refresh Patterns

### Option 1: Poll After New Analysis

```typescript
// After submitting new analysis
const analyzeResponse = await fetch('https://api.viral.expert/api/v1/jwt/analyze', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${token}`,
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({ content: userInput })
});

if (analyzeResponse.ok) {
  // Wait a moment for database write
  setTimeout(() => {
    refreshHistory(); // Trigger history reload
  }, 500);
}
```

### Option 2: Manual Refresh Button

```typescript
<button
  onClick={refresh}
  className="px-4 py-2 bg-primary-600 text-white rounded hover:bg-primary-700"
>
  Refresh History
</button>
```

### Option 3: Auto-Refresh on Visibility

```typescript
useEffect(() => {
  const handleVisibilityChange = () => {
    if (document.visibilityState === 'visible') {
      refresh(); // Reload when user returns to tab
    }
  };

  document.addEventListener('visibilitychange', handleVisibilityChange);
  return () => document.removeEventListener('visibilitychange', handleVisibilityChange);
}, [refresh]);
```

---

## 🧪 Testing

### Staging Environment

```bash
# Test GET /history
curl -X GET "https://sparkline-staging.fly.dev/api/v1/history?limit=5" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json"

# Test DELETE /history/:id
curl -X DELETE "https://sparkline-staging.fly.dev/api/v1/history/550e8400-e29b-41d4-a716-446655440000" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

### Production Environment

```bash
# Test GET /history
curl -X GET "https://api.viral.expert/api/v1/history?limit=5" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json"
```

---

## 📊 Performance Considerations

### Response Size

- **Default (10 items)**: ~2-5 KB (depending on content length)
- **Maximum (100 items)**: ~20-50 KB
- **Recommendation**: Use `limit=20` for typical UI needs

### Caching Strategy

- **Client-side**: Cache for 30-60 seconds
- **Refresh triggers**: After new analysis, on tab visibility, manual refresh
- **CDN**: Not recommended (workspace-specific data)

### Pagination Strategy

Since auto-retention keeps only 10 analyses per workspace:
- **No traditional pagination needed** (offset/page)
- Use `limit` parameter for initial load size
- Maximum meaningful `limit`: 10 (retention limit)
- Larger limits work but return max 10 results

---

## 🚨 Error Handling

### Recommended Error Handling

```typescript
async function fetchHistory(token: string, limit: number = 10): Promise<Analysis[]> {
  try {
    const response = await fetch(
      `https://api.viral.expert/api/v1/history?limit=${limit}`,
      {
        headers: {
          'Authorization': `Bearer ${token}`,
          'Content-Type': 'application/json'
        }
      }
    );

    if (response.status === 401) {
      // JWT expired or invalid - trigger re-auth
      throw new Error('AUTH_REQUIRED');
    }

    if (!response.ok) {
      // Server error - show user-friendly message
      throw new Error('SERVICE_UNAVAILABLE');
    }

    const data = await response.json();
    return data.data;
  } catch (error) {
    if (error.message === 'AUTH_REQUIRED') {
      // Redirect to login
      window.location.href = '/login';
    } else {
      // Show error banner
      console.error('History fetch failed:', error);
      return []; // Return empty array as fallback
    }
  }
}
```

---

## 🎉 Summary

### Quick Start Checklist

- [ ] Get JWT token via `/api/v1/login` or `/api/v1/provision`
- [ ] Call `GET /api/v1/history` with Bearer token
- [ ] Display analysis list with type badges, content, and timestamps
- [ ] Implement delete functionality via `DELETE /api/v1/history/:id`
- [ ] Add refresh mechanism (manual button or auto-refresh)
- [ ] Handle 401 errors by redirecting to login
- [ ] Test with staging environment first

### Key URLs

| Environment | History Endpoint |
|-------------|-----------------|
| **Production** | `https://api.viral.expert/api/v1/history` |
| **Staging** | `https://sparkline-staging.fly.dev/api/v1/history` |

### Support

For issues or questions:
1. Check staging logs: `fly logs --app sparkline-staging -t`
2. Review OpenAPI spec: `https://api.viral.expert/api/openapi`
3. Contact: development team

---

**Built with ❤️ by Sparkline Team**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
