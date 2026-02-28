# Lovable Frontend Integration Documentation

**Kompletní návody pro integraci Sparkline API do Lovable aplikace**

---

## 📚 Dostupné Dokumenty

| Dokument | Popis | Čas | Obtížnost |
|----------|-------|-----|-----------|
| **[Quick Start Guide](lovable-quickstart.md)** | Copy-paste ready kód pro rychlou implementaci historie | ~15 min | ⭐⭐☆☆☆ |
| **[History Integration](lovable-history-integration.md)** | Kompletní dokumentace pro Analysis History endpoint | ~1 hod | ⭐⭐⭐☆☆ |

---

## 🎯 Doporučené Pořadí

### Pro Začátečníky
1. **Start**: [Quick Start Guide](lovable-quickstart.md) - copy-paste kód, funguje za 15 minut
2. **Deep Dive**: [History Integration](lovable-history-integration.md) - když potřebujete detaily

### Pro Pokročilé
1. **Reference**: [History Integration](lovable-history-integration.md) - kompletní API specifikace
2. **Implementation**: Přímo použít TypeScript typy a hooks z dokumentace

---

## 🚀 Quick Links

### Analysis History
- **Endpoint**: `GET https://api.viral.expert/api/v1/history`
- **Auth**: JWT Bearer Token (POVINNÉ)
- **Docs**: [lovable-history-integration.md](lovable-history-integration.md)
- **Quick Start**: [lovable-quickstart.md](lovable-quickstart.md)

### Autentizace
- **Register**: `POST https://api.viral.expert/api/v1/auth/register`
- **Login**: `POST https://api.viral.expert/api/v1/auth/login`
- **Refresh**: `POST https://api.viral.expert/api/v1/auth/refresh`
- **⚠️ STAGING**: Pouze `@futuretics.com` emails povoleny

### Swagger UI
- **URL**: https://api.viral.expert/api/docs
- **Použití**: Interaktivní testování všech endpointů

---

## 🔧 Základní Setup

### 1. TypeScript Typy

```typescript
// types/analysis.ts
export interface AnalysisHistoryItem {
  id: string;
  input_type: 'text' | 'image' | 'combined';
  platform: string;
  confidence_score: number | null;
  result_summary: string | null;
  created_at: string;
  // ... další pole
}
```

**Kompletní typy**: [lovable-history-integration.md#typescript-typy](lovable-history-integration.md#-typescript-typy)

### 2. Autentizace

```typescript
// hooks/useAuth.ts
export function useAuth() {
  const register = async (email: string, password: string) => {
    const res = await fetch('https://api.viral.expert/api/v1/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ user: { email, password } })
    });
    // ... zpracování
  };
}
```

**Kompletní kód**: [lovable-quickstart.md#krok-2-auth-hook](lovable-quickstart.md#krok-2-auth-hook-2-minuty)

### 3. History Hook

```typescript
// hooks/useAnalysisHistory.ts
export function useAnalysisHistory(limit = 10) {
  const [data, setData] = useState(null);

  useEffect(() => {
    const token = localStorage.getItem('access_token');
    fetch(`https://api.viral.expert/api/v1/history?limit=${limit}`, {
      headers: { 'Authorization': `Bearer ${token}` }
    });
  }, []);

  return { data, isLoading, error };
}
```

**Kompletní kód**: [lovable-quickstart.md#krok-3-history-hook](lovable-quickstart.md#krok-3-history-hook-3-minuty)

---

## ⚠️ Důležité Poznámky

### Staging Environment

| Aspekt | Staging (api.viral.expert) | Production |
|--------|---------------------------|------------|
| **Email Domain** | POUZE `@futuretics.com` | Všechny domény |
| **Registrace** | Omezená | Veřejná |
| **JWT Auth** | Vyžadováno | Vyžadováno |
| **Workspace** | Auto-created | Auto-created |

### Běžné Chyby

| Error Code | Příčina | Řešení |
|------------|---------|--------|
| `unauthorized` | Chybí/neplatný JWT token | Zkontrolovat Authorization header |
| `workspace_required` | User nemá workspace | Kontaktovat support |
| `registration_not_allowed` | Nepovolený email domain na stagingu | Použít `@futuretics.com` |

---

## 📖 Detailní Dokumentace

### [lovable-history-integration.md](lovable-history-integration.md)

**Obsah**:
- 🔐 Autentizace (JWT Bearer Token)
- 📊 API Endpoint Specifikace
- 💻 TypeScript Typy
- ⚛️ React Hooks
- 🎨 Příklad Komponenty
- 🔄 Kompletní Workflow
- ⚠️ Known Issues & Solutions
- 📝 Integration Checklist
- 🧪 Testing Guide

**Použití**: Když potřebujete detailní informace o API, error handling, token refresh, atd.

### [lovable-quickstart.md](lovable-quickstart.md)

**Obsah**:
- 📦 Co potřebujete
- 🚀 Copy-Paste Ready kód (5 kroků)
- ✅ Okamžitá implementace
- 🐛 Rychlé řešení problémů

**Použití**: Když chcete rychle implementovat historii bez čtení dokumentace.

---

## 🛠️ Nástroje

### Swagger UI
- **URL**: https://api.viral.expert/api/docs
- **Funkce**:
  - Interaktivní API explorer
  - Testování endpointů
  - Schémata a validace
  - Authentication testing

### cURL Příklady

```bash
# Registrace
curl -X POST https://api.viral.expert/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{"user":{"email":"test@futuretics.com","password":"Test123!"}}'

# Historie
curl https://api.viral.expert/api/v1/history?limit=10 \
  -H "Authorization: Bearer YOUR_TOKEN"
```

**Více příkladů**: [lovable-history-integration.md#testing](lovable-history-integration.md#-testování)

---

## 🆘 Podpora

### Dokumentace
- **Tento Index**: Rychlý přehled všech dokumentů
- **Quick Start**: Copy-paste kód pro okamžité použití
- **Full Guide**: Detailní dokumentace všech aspektů

### External Resources
- **Swagger UI**: https://api.viral.expert/api/docs
- **Backend Audit**: `docs/audits/history_endpoint_audit.md`
- **Security Audit**: `docs/audits/staging_registration_security_vulnerability.md`

### Kontakt
- **Email**: linh@futuretics.com
- **Issue Tracker**: GitHub Issues (pokud dostupné)

---

## 📈 Roadmap

### Připravováno
- [ ] Analysis Creation Guide
- [ ] Real-time Updates (WebSocket)
- [ ] Advanced Filtering & Search
- [ ] Export Historie (CSV, JSON)

### Plánováno
- [ ] Batch Operations
- [ ] Analytics Dashboard Integration
- [ ] Mobile App Integration

---

**Poslední aktualizace**: 2026-01-18
**Verze API**: 1.0
**Status**: ✅ Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
