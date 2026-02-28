# GET /api/v1/history - Analysis History Endpoint

**Endpoint pro načtení historie analýz**

---

## ⚠️ IMPORTANT: Lovable UI Display Requirements

**The Lovable UI MUST display EXACTLY 10 analyses - no more, no less.**

This is an intentional UX design decision to:
- Keep the interface clean and simple
- Ensure fast load times
- Avoid overwhelming users with too much data
- Maintain consistent visual layout

**Key Requirements:**
- ✅ Always request exactly 10 items: `?limit=10`
- ❌ NO pagination implementation
- ❌ NO "load more" functionality
- ❌ NO dynamic limit configuration
- ❌ NO infinite scrolling

---

## 📋 Základní Info

| Parametr | Hodnota |
|----------|---------|
| **URL** | `https://api.viral.expert/api/v1/history` |
| **Method** | GET |
| **Auth** | Bearer Token (JWT) - POVINNÉ |
| **Content-Type** | application/json |
| **Fixed Limit** | **10 analyses (Lovable UI requirement)** |

---

## 🔐 Autentizace

Endpoint vyžaduje JWT token v Authorization headeru:

```typescript
const response = await fetch('https://api.viral.expert/api/v1/history', {
  headers: {
    'Authorization': `Bearer ${yourJwtToken}`,
    'Content-Type': 'application/json'
  }
});
```

**Poznámka**: JWT token získáte při registraci nebo přihlášení přes `/api/v1/auth/register` nebo `/api/v1/auth/login`.

---

## 📊 Request

### Query Parameters for Lovable UI

| Parameter | Type | Required | Fixed Value | Description |
|-----------|------|----------|-------------|-------------|
| `limit` | integer | Yes | **10** | **MUST be 10 for Lovable UI** - This is a UX requirement |

### Lovable UI URL Format

```
GET /api/v1/history?limit=10    # ✅ CORRECT - Always use exactly this
```

**DO NOT USE:**
```
GET /api/v1/history              # ❌ WRONG - Must explicitly set limit=10
GET /api/v1/history?limit=20     # ❌ WRONG - Must be exactly 10
GET /api/v1/history?limit=100    # ❌ WRONG - Must be exactly 10
```

---

## ✅ Response Success (200 OK)

```json
{
  "data": [
    {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "input_type": "text",
      "input_content": "This is a sample viral content...",
      "platform": "x",
      "confidence_score": 0.85,
      "result_summary": "High viral potential detected",
      "processing_time_ms": 1234,
      "created_at": "2026-01-18T12:00:00Z",
      "status": "completed",
      "permalink": "/api/v1/analyses/550e8400-e29b-41d4-a716-446655440000",
      "has_vision": false,
      "image_url": null
    }
  ],
  "meta": {
    "count": 1,
    "limit": 10
  }
}
```

### Response Fields

| Field | Type | Description |
|-------|------|-------------|
| `id` | string (UUID) | Jedinečný identifikátor analýzy |
| `input_type` | string | Typ vstupu: `"text"`, `"image"`, nebo `"combined"` |
| `input_content` | string\|null | Zkrácený obsah (max 200 znaků) |
| `platform` | string | Platforma: `"x"`, `"linkedin"`, `"instagram"`, `"tiktok"`, atd. |
| `confidence_score` | number\|null | Skóre spolehlivosti (0.0 - 1.0) |
| `result_summary` | string\|null | Stručné shrnutí výsledku analýzy |
| `processing_time_ms` | number | Čas zpracování v milisekundách |
| `created_at` | string (ISO 8601) | Datum a čas vytvoření |
| `status` | string | Status: `"completed"`, `"failed"`, atd. |
| `permalink` | string | Cesta k detailnímu zobrazení analýzy |
| `has_vision` | boolean | Obsahuje vision analýzu |
| `image_url` | string\|null | URL obrázku (pokud existuje) |

**Meta:**
- `count` - Počet vrácených analýz
- `limit` - Použitý limit

---

## ❌ Error Responses

### 401 Unauthorized

```json
{
  "error": {
    "code": "unauthorized",
    "message": "Authentication required"
  }
}
```

**Příčina**: Chybí JWT token nebo je neplatný/expirovaný.

### 403 Forbidden

```json
{
  "error": {
    "code": "workspace_required",
    "message": "No workspace context available. Please ensure you have access to a workspace."
  }
}
```

**Příčina**: Uživatel nemá workspace (nemělo by se stát po registraci).

### 500 Internal Server Error

```json
{
  "error": {
    "code": "database_error",
    "message": "Failed to retrieve analysis history",
    "details": "..."
  }
}
```

**Příčina**: Chyba na serveru.

---

## 💻 TypeScript Interface

```typescript
interface AnalysisHistoryItem {
  id: string;
  input_type: 'text' | 'image' | 'combined';
  input_content: string | null;
  platform: string;
  confidence_score: number | null;
  result_summary: string | null;
  processing_time_ms: number;
  created_at: string;
  status: string;
  permalink: string;
  has_vision: boolean;
  image_url: string | null;
}

interface AnalysisHistoryResponse {
  data: AnalysisHistoryItem[];
  meta: {
    count: number;
    limit: number;
  };
}
```

---

## 🚀 Příklady Použití

### JavaScript/TypeScript (Lovable UI)

```typescript
// ✅ CORRECT - Fixed limit of 10 for Lovable UI
async function getHistory() {
  const token = localStorage.getItem('access_token');

  const response = await fetch(
    'https://api.viral.expert/api/v1/history?limit=10', // ALWAYS 10
    {
      headers: {
        'Authorization': `Bearer ${token}`,
        'Content-Type': 'application/json'
      }
    }
  );

  if (!response.ok) {
    throw new Error('Failed to load history');
  }

  const data = await response.json();
  return data;
}

// Použití
const history = await getHistory(); // No parameter needed - always 10
console.log('Počet analýz:', history.meta.count); // Will be 10 or less
console.log('Analýzy:', history.data);
```

### React Hook (Lovable UI)

```typescript
import { useState, useEffect } from 'react';

// ✅ CORRECT - No limit parameter, always fetches exactly 10
function useAnalysisHistory() {
  const [data, setData] = useState(null);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState(null);

  useEffect(() => {
    async function fetchHistory() {
      try {
        const token = localStorage.getItem('access_token');

        const response = await fetch(
          'https://api.viral.expert/api/v1/history?limit=10', // ALWAYS 10
          {
            headers: {
              'Authorization': `Bearer ${token}`,
              'Content-Type': 'application/json'
            }
          }
        );

        if (!response.ok) throw new Error('Failed to load');

        const historyData = await response.json();
        setData(historyData);
      } catch (err) {
        setError(err.message);
      } finally {
        setIsLoading(false);
      }
    }

    fetchHistory();
  }, []); // No dependencies - fixed fetch

  return { data, isLoading, error };
}

// Použití v komponentě - LOVABLE UI VERSION
function HistoryPage() {
  const { data, isLoading, error } = useAnalysisHistory(); // No param - always 10

  if (isLoading) return <div>Loading...</div>;
  if (error) return <div>Error: {error}</div>;

  return (
    <div>
      <h1>Last 10 Analyses</h1> {/* Fixed title */}
      {data.data.map(item => (
        <div key={item.id}>
          <h3>{item.result_summary}</h3>
          <p>Confidence: {Math.round(item.confidence_score * 100)}%</p>
        </div>
      ))}
      {/* NO "Load More" button - Only 10 items displayed */}
    </div>
  );
}
```

### cURL (Lovable UI)

```bash
# ✅ CORRECT - Lovable UI always uses limit=10
curl -X GET "https://api.viral.expert/api/v1/history?limit=10" \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json"

# ❌ DO NOT USE - Lovable UI must not request different limits:
# curl -X GET "https://api.viral.expert/api/v1/history?limit=50"  # WRONG
# curl -X GET "https://api.viral.expert/api/v1/history?limit=100" # WRONG
# curl -X GET "https://api.viral.expert/api/v1/history"           # WRONG
```

---

## 🎨 React Komponenta Příklad (Lovable UI)

```typescript
import { useAnalysisHistory } from '@/hooks/useAnalysisHistory';

export function AnalysisHistory() {
  // ✅ CORRECT - No parameter, always fetches 10 items
  const { data, isLoading, error } = useAnalysisHistory();

  if (isLoading) {
    return <div className="p-12 text-center">Loading...</div>;
  }

  if (error) {
    return <div className="p-6 text-red-500">Error: {error}</div>;
  }

  if (!data || data.data.length === 0) {
    return <div className="p-6">No history yet.</div>;
  }

  return (
    <div className="space-y-4">
      <h2 className="text-2xl font-bold">
        Recent Analyses {/* Fixed title - no count needed */}
      </h2>

      {data.data.map((item) => (
        <div key={item.id} className="p-4 border rounded">
          {/* Platform & Type Badges */}
          <div className="flex gap-2 mb-2">
            <span className="px-2 py-1 bg-blue-100 text-xs rounded">
              {item.platform}
            </span>
            <span className="px-2 py-1 bg-gray-100 text-xs rounded">
              {item.input_type}
            </span>
          </div>

          {/* Content */}
          <p className="text-sm text-gray-600 mb-2">
            {item.input_content}
          </p>

          {/* Summary */}
          {item.result_summary && (
            <p className="font-medium mb-2">{item.result_summary}</p>
          )}

          {/* Metadata */}
          <div className="flex gap-4 text-xs text-gray-500">
            <span>
              Confidence: {item.confidence_score
                ? `${Math.round(item.confidence_score * 100)}%`
                : 'N/A'}
            </span>
            <span>{new Date(item.created_at).toLocaleDateString()}</span>
            <span>{item.processing_time_ms}ms</span>
          </div>
        </div>
      ))}
    </div>
  );
}
```

---

## 📝 Poznámky

### Řazení
- Analýzy jsou seřazeny od **nejnovější** k nejstarší (`created_at DESC`)

### Filtrace
- Zobrazují se pouze **nearhivované** analýzy (`archived_at IS NULL`)
- Zobrazují se analýzy POUZE z aktuálního workspace

### Lovable UI Limit Requirements
- **FIXED LIMIT: 10 analýz** - This is a UX design decision
- **NO PAGINATION** - Simple, clean interface
- **NO DYNAMIC CONFIGURATION** - Always exactly 10
- **NO "LOAD MORE" BUTTON** - What you see is what you get
- The backend supports 1-100, but **Lovable UI must always use 10**

### Why Exactly 10 Items?
1. **Optimal Screen Usage** - Fits on most screens without scrolling
2. **Fast Load Times** - Minimal data transfer
3. **User Focus** - Shows only the most relevant recent analyses
4. **Consistent Layout** - Predictable visual structure
5. **Simple Implementation** - No complex pagination logic needed

---

## 🐛 Troubleshooting

### Problém: 401 Unauthorized

```typescript
// Zkontrolovat token
const token = localStorage.getItem('access_token');
console.log('Token:', token);

// Token by měl začínat "eyJ..."
// Pokud ne nebo je undefined, přihlaste se znovu
```

### Problém: Prázdná odpověď (data: [])

**Možné příčiny:**
1. Zatím nemáte žádné analýzy → Vytvořte první analýzu
2. Všechny analýzy jsou archivované → Historie zobrazuje pouze aktivní
3. Analýzy jsou v jiném workspace → Zkontrolujte workspace context

### Problém: 403 workspace_required

**Příčina:** Uživatel nemá workspace (nemělo by se stát).

**Řešení:** Kontaktujte support.

---

## 📌 LOVABLE UI IMPLEMENTATION SUMMARY

### Must Follow Rules:
1. **Always use `?limit=10`** in all API calls
2. **No pagination controls** in the UI
3. **No "load more" buttons**
4. **No infinite scrolling**
5. **No user-configurable limits**

### Correct Implementation:
```typescript
// ✅ This is the ONLY correct way for Lovable UI:
fetch('https://api.viral.expert/api/v1/history?limit=10', options)
```

### Remember:
- This is a **UX design decision**, not a technical limitation
- The backend can handle 1-100 items, but Lovable UI **chooses** to display 10
- Simplicity and speed are prioritized over flexibility

---

**Datum**: 2026-01-18
**Verze API**: 1.0
**Endpoint**: `GET /api/v1/history`
**Lovable UI Requirement**: **EXACTLY 10 ITEMS**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
