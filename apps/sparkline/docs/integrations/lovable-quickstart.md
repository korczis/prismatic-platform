# Lovable Quick Start - Analysis History Integration

**5 minut do fungující historie** ⚡

---

## 📦 Co budete potřebovat

- ✅ Lovable projekt (React + TypeScript)
- ✅ Email s doménou `@futuretics.com` (pro staging)
- ✅ Základní znalost React hooks

---

## 🚀 Quick Start (Copy-Paste Ready)

### Krok 1: TypeScript Typy (2 minuty)

Vytvořte soubor `src/types/analysis.ts`:

```typescript
export interface AnalysisHistoryItem {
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

export interface AnalysisHistoryResponse {
  data: AnalysisHistoryItem[];
  meta: { count: number; limit: number };
}
```

### Krok 2: Auth Hook (2 minuty)

Vytvořte soubor `src/hooks/useAuth.ts`:

```typescript
import { useState, useCallback } from 'react';

export function useAuth() {
  const [isAuthenticated, setIsAuthenticated] = useState(
    () => !!localStorage.getItem('access_token')
  );

  const register = useCallback(async (email: string, password: string) => {
    const res = await fetch('https://api.viral.expert/api/v1/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ user: { email, password } })
    });

    if (!res.ok) throw new Error('Registration failed');

    const { access_token, refresh_token } = await res.json();
    localStorage.setItem('access_token', access_token);
    localStorage.setItem('refresh_token', refresh_token);
    setIsAuthenticated(true);
  }, []);

  const login = useCallback(async (email: string, password: string) => {
    const res = await fetch('https://api.viral.expert/api/v1/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });

    if (!res.ok) throw new Error('Login failed');

    const { access_token, refresh_token } = await res.json();
    localStorage.setItem('access_token', access_token);
    localStorage.setItem('refresh_token', refresh_token);
    setIsAuthenticated(true);
  }, []);

  return { isAuthenticated, register, login };
}
```

### Krok 3: History Hook (3 minuty)

Vytvořte soubor `src/hooks/useAnalysisHistory.ts`:

```typescript
import { useState, useEffect } from 'react';
import type { AnalysisHistoryResponse } from '@/types/analysis';

export function useAnalysisHistory(limit = 10) {
  const [data, setData] = useState<AnalysisHistoryResponse | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const fetchHistory = async () => {
      try {
        const token = localStorage.getItem('access_token');
        if (!token) {
          setError('Not authenticated');
          setIsLoading(false);
          return;
        }

        const res = await fetch(
          `https://api.viral.expert/api/v1/history?limit=${limit}`,
          {
            headers: {
              'Authorization': `Bearer ${token}`,
              'Content-Type': 'application/json'
            }
          }
        );

        if (!res.ok) {
          const errorData = await res.json();
          throw new Error(errorData.error?.message || 'Failed to load history');
        }

        const historyData = await res.json();
        setData(historyData);
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Unknown error');
      } finally {
        setIsLoading(false);
      }
    };

    fetchHistory();
  }, [limit]);

  return { data, isLoading, error };
}
```

### Krok 4: React Komponenta (5 minut)

Vytvořte soubor `src/components/AnalysisHistory.tsx`:

```typescript
import { useAnalysisHistory } from '@/hooks/useAnalysisHistory';
import { Card } from '@/components/ui/card';
import { Button } from '@/components/ui/button';

export function AnalysisHistory() {
  const { data, isLoading, error } = useAnalysisHistory(20);

  if (isLoading) {
    return <div className="p-12 text-center">Loading...</div>;
  }

  if (error) {
    return (
      <Card className="p-6 border-red-500">
        <p className="text-red-500">Error: {error}</p>
      </Card>
    );
  }

  if (!data || data.data.length === 0) {
    return (
      <Card className="p-6">
        <p className="text-gray-500">No analysis history yet.</p>
      </Card>
    );
  }

  return (
    <div className="space-y-4">
      <h2 className="text-2xl font-bold">
        Analysis History ({data.meta.count})
      </h2>

      <div className="grid gap-4">
        {data.data.map((item) => (
          <Card key={item.id} className="p-4">
            <div className="flex justify-between items-start">
              <div className="flex-1">
                {/* Badges */}
                <div className="flex gap-2 mb-2">
                  <span className="px-2 py-1 bg-blue-100 text-blue-700 text-xs rounded">
                    {item.platform}
                  </span>
                  <span className="px-2 py-1 bg-gray-100 text-gray-700 text-xs rounded">
                    {item.input_type}
                  </span>
                  {item.has_vision && (
                    <span className="px-2 py-1 bg-purple-100 text-purple-700 text-xs rounded">
                      📸 Vision
                    </span>
                  )}
                </div>

                {/* Content */}
                <p className="text-sm text-gray-600 mb-2 line-clamp-2">
                  {item.input_content}
                </p>

                {/* Summary */}
                {item.result_summary && (
                  <p className="text-sm font-medium mb-2">
                    {item.result_summary}
                  </p>
                )}

                {/* Meta */}
                <div className="flex gap-4 text-xs text-gray-500">
                  <span>
                    Confidence: {item.confidence_score
                      ? `${Math.round(item.confidence_score * 100)}%`
                      : 'N/A'}
                  </span>
                  <span>
                    {new Date(item.created_at).toLocaleDateString()}
                  </span>
                  <span>{item.processing_time_ms}ms</span>
                </div>
              </div>

              {/* Image */}
              {item.image_url && (
                <img
                  src={item.image_url}
                  alt="Preview"
                  className="w-20 h-20 rounded object-cover ml-4"
                />
              )}
            </div>

            {/* View button */}
            <div className="mt-3 pt-3 border-t">
              <Button variant="ghost" size="sm" asChild>
                <a href={item.permalink}>View Details →</a>
              </Button>
            </div>
          </Card>
        ))}
      </div>
    </div>
  );
}
```

### Krok 5: Použití v App (1 minuta)

```typescript
// src/App.tsx nebo src/pages/History.tsx

import { AnalysisHistory } from '@/components/AnalysisHistory';
import { useAuth } from '@/hooks/useAuth';

export function App() {
  const { isAuthenticated, register } = useAuth();

  // Pokud není přihlášen, ukázat registraci
  if (!isAuthenticated) {
    return (
      <div className="p-8">
        <h1 className="text-2xl font-bold mb-4">Register</h1>
        <button
          onClick={() => register('test@futuretics.com', 'Test123!')}
          className="px-4 py-2 bg-blue-500 text-white rounded"
        >
          Register & Login
        </button>
      </div>
    );
  }

  // Pokud je přihlášen, ukázat historii
  return (
    <div className="p-8 max-w-4xl mx-auto">
      <AnalysisHistory />
    </div>
  );
}
```

---

## ✅ Hotovo!

Teď máte fungující integraci historie. Můžete:
- ✅ Zobrazit seznam analýz
- ✅ Vidět metadata (confidence, platform, timing)
- ✅ Zobrazit náhledy obrázků
- ✅ Kliknout na detail analýzy

---

## 🐛 Rychlé Řešení Problémů

### Problém: 401 Unauthorized

```typescript
// Zkontrolujte token
console.log('Token:', localStorage.getItem('access_token'));

// Mělo by začínat "eyJ..."
// Pokud ne, zaregistrujte se znovu
```

### Problém: 403 Registration Forbidden

```typescript
// Na STAGINGU použijte POUZE @futuretics.com
register('user@futuretics.com', 'password');  // ✅ OK
register('user@gmail.com', 'password');       // ❌ FAIL
```

### Problém: Prázdná Historie

```typescript
// Historie obsahuje pouze "completed" analýzy
// Vytvořte první analýzu přes POST /api/v1/sparkline/v1/analyze
```

---

## 📚 Další Kroky

1. **Token Refresh**: Implementujte automatické obnovování tokenů
2. **Error Handling**: Přidejte lepší error messages
3. **Loading States**: Animované loadery
4. **Pagination**: "Load more" funkcionalita
5. **Filters**: Filtrování podle platformy/typu

Kompletní dokumentace: `docs/integrations/lovable-history-integration.md`

---

**Čas implementace**: ~15 minut
**Obtížnost**: ⭐⭐☆☆☆ (Easy)
**Status**: ✅ Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
