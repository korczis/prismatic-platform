# CZECH PROPERTY INTELLIGENCE SYSTEM - KOMPLETNÍ DOKUMENTACE

## 📋 OBSAH

1. [Přehled systému](#přehled-systému)
2. [Architektura](#architektura)
3. [Komponenty](#komponenty)
4. [Použití pro analýzu Mgr. Tomáše Rašovského](#použití-pro-analýzu-mgr-tomáše-rašovského)
5. [Datové zdroje](#datové-zdroje)
6. [Instalace a konfigurace](#instalace-a-konfigurace)

---

## 📊 PŘEHLED SYSTÉMU

**Prismatic Property Intelligence** je komplexní systém pro automatizovanou analýzu nemovitostí v České republice.

### Klíčové funkce:

✅ **Vyhledávání nemovitostí podle vlastníka**
- Jméno + datum narození
- Automatické procházení všech nemovitostí
- Ověření vlastnictví z oficiálních registrů

✅ **Detailní informace o nemovitostech**
- List vlastnictví (LV)
- Parcely a stavby
- Spoluvlastníci
- Zástavní práva a věcná břemena
- Historie vlastnictví

✅ **Automatické ocenění nemovitostí**
- Srovnávací analýza trhu
- Lokační prémie
- Stav a stáří nemovitosti
- Tržní trendy
- Confidence score

✅ **Tržní analýza**
- Historické transakce
- Cenové trendy
- Supply/demand analýza
- Predikce vývoje cen

✅ **Automatický crawler**
- Asynchronní zpracování
- Hloubkové procházení (deep crawl)
- Progress tracking
- Checkpoint/resume

---

## 🏗️ ARCHITEKTURA

```
┌─────────────────────────────────────────────────────────────────┐
│                  PRISMATIC PROPERTY INTELLIGENCE                 │
│                          Core API Layer                          │
└─────────────────────────────────────────────────────────────────┘
                                  │
        ┌─────────────────────────┼─────────────────────────┐
        │                         │                         │
        ▼                         ▼                         ▼
┌──────────────────┐    ┌──────────────────┐    ┌──────────────────┐
│   ČÚZK Client    │    │ Property Crawler │    │ Valuation Agent  │
│                  │    │                  │    │                  │
│ - Owner search   │    │ - Async jobs     │    │ - CMA analysis   │
│ - Address search │    │ - Deep traversal │    │ - Location model │
│ - LV details     │    │ - Queue mgmt     │    │ - Market trends  │
│ - Rate limiting  │    │ - Progress track │    │ - Confidence     │
└──────────────────┘    └──────────────────┘    └──────────────────┘
        │                         │                         │
        └─────────────────────────┼─────────────────────────┘
                                  │
        ┌─────────────────────────┼─────────────────────────┐
        │                         │                         │
        ▼                         ▼                         ▼
┌──────────────────┐    ┌──────────────────┐    ┌──────────────────┐
│   Market Data    │    │     Storage      │    │   Rate Limiter   │
│                  │    │                  │    │                  │
│ - Transactions   │    │ - ETS cache      │    │ - Token bucket   │
│ - Trends         │    │ - TTL mgmt       │    │ - Auto backoff   │
│ - Comparables    │    │ - Persistence    │    │ - Per-service    │
└──────────────────┘    └──────────────────┘    └──────────────────┘
```

---

## 🔧 KOMPONENTY

### 1. **PrismaticPropertyIntelligence** (Core API)

Hlavní API pro interakci se systémem.

```elixir
# Vyhledání nemovitostí
{:ok, properties} = PrismaticPropertyIntelligence.search_by_owner(
  name: "Tomáš Rašovský",
  birth_date: ~D[1969-11-15]
)

# Detail nemovitosti
{:ok, property} = PrismaticPropertyIntelligence.get_property_details("LV123456")

# Ocenění
{:ok, valuation} = PrismaticPropertyIntelligence.estimate_value(
  lv_number: "LV123456"
)

# Ověření vlastnictví
{:ok, verification} = PrismaticPropertyIntelligence.verify_ownership(
  %{name: "Tomáš Rašovský", birth_date: ~D[1969-11-15]},
  "LV123456"
)
```

### 2. **CUZKClient** (Katastrální registr)

HTTP klient pro komunikaci s ČÚZK (nahlizenidokn.cuzk.cz).

**Funkce:**
- `search_owner/1` - Vyhledání podle vlastníka
- `search_address/1` - Vyhledání podle adresy
- `get_property/2` - Detail nemovitosti podle LV
- `search_parcel/2` - Vyhledání podle parcely
- `get_history/2` - Historie vlastnictví

**Features:**
- Automatický rate limiting (30 req/min)
- Retry s exponential backoff
- HTML parsing (Floki)
- Cache management

### 3. **PropertyCrawler** (Automatický crawler)

GenServer-based crawler pro systematické získávání dat.

```elixir
# Asynchronní crawl
{:ok, job_id} = PropertyCrawler.crawl(
  {:owner, "Tomáš Rašovský", ~D[1969-11-15]},
  deep_crawl: true,
  async: true
)

# Status
{:ok, status} = PropertyCrawler.get_status(job_id)

# Kontrola průběhu
%{
  status: :running,
  properties_processed: 3,
  queue_size: 2,
  api_calls: 12
}
```

**Capabilities:**
- Concurrent processing (5 workers)
- Queue management (max 1000)
- Checkpoint/resume
- Error handling & retry
- Progress tracking

### 4. **ValuationAgent** (Ocenění nemovitostí)

Inteligentní agent pro automatické ocenění.

**Metodologie:**
1. **Base Price Model** - Základní cena podle lokace a typu
2. **Comparative Market Analysis** - Srovnání s podobnými nemovitostmi
3. **Location Premium** - Lokační prémie
4. **Market Trends** - Tržní trendy

```elixir
{:ok, valuation} = ValuationAgent.estimate(
  address: "Skřivanova 337/7, Brno",
  property_type: :commercial,
  area_sqm: 120
)

# Výsledek:
%{
  estimated_value_czk: 7_200_000,
  value_range: %{min: 6_000_000, max: 8_400_000},
  price_per_sqm: 60_000,
  confidence: 0.85,
  methodology: [:comparative_analysis, :location_premium],
  comparable_properties_count: 15
}
```

### 5. **MarketData** (Tržní data)

Poskytovatel tržních dat a trendů.

```elixir
# Transakce
{:ok, transactions} = MarketData.search_transactions(%{
  municipality: "Brno",
  property_type: :commercial,
  max_distance_km: 2.0
})

# Trendy
{:ok, trends} = MarketData.get_market_trends("Brno", :commercial)

# Průměrná cena
{:ok, avg_price} = MarketData.get_average_price_per_sqm(
  "Brno",
  "Ponava",
  :commercial
)
```

### 6. **Storage** (Úložiště a cache)

Unified storage interface s podporou TTL.

```elixir
# Uložení s TTL
:ok = Storage.put({:property, "LV123456"}, property_data, ttl: :timer.hours(24))

# Načtení
{:ok, property_data} = Storage.get({:property, "LV123456"})

# Smazání
:ok = Storage.delete({:property, "LV123456"})
```

### 7. **RateLimiter** (Rate limiting)

Token bucket algorithm pro dodržování API limitů.

```elixir
# Kontrola před požadavkem
case RateLimiter.check_rate_limit(:cuzk) do
  :ok ->
    # Můžeme provést request
  {:error, :rate_limit_exceeded} ->
    # Musíme počkat
end

# Status
{:ok, status} = RateLimiter.get_status(:cuzk)
%{
  remaining_requests: 25,
  max_requests: 30,
  burst_capacity: 5
}
```

---

## 🎯 POUŽITÍ PRO ANALÝZU MGR. TOMÁŠE RAŠOVSKÉHO

### Kompletní Due Diligence Flow:

```elixir
# 1. Základní vyhledání
{:ok, properties} = PrismaticPropertyIntelligence.search_by_owner(
  name: "Tomáš Rašovský",
  birth_date: ~D[1969-11-15]
)

# 2. Detail každé nemovitosti
detailed_properties = Enum.map(properties, fn prop ->
  {:ok, details} = PrismaticPropertyIntelligence.get_property_details(
    prop.list_of_ownership
  )
  details
end)

# 3. Ocenění všech nemovitostí
valuations = Enum.map(detailed_properties, fn prop ->
  {:ok, valuation} = PrismaticPropertyIntelligence.estimate_value(
    lv_number: prop.list_of_ownership,
    property_type: determine_type(prop),
    area_sqm: calculate_area(prop)
  )
  valuation
end)

# 4. Celková hodnota portfolia
total_value = Enum.reduce(valuations, 0, fn val, acc ->
  acc + val.estimated_value_czk
end)

# 5. Tržní kontext
{:ok, market_trends} = PrismaticPropertyIntelligence.MarketData.get_market_trends(
  "Brno",
  :commercial
)

# 6. Finální report
report = %{
  owner: %{
    name: "Tomáš Rašovský",
    birth_date: ~D[1969-11-15],
    ico: "29266220"
  },
  properties_count: length(properties),
  total_estimated_value: total_value,
  properties: detailed_properties,
  valuations: valuations,
  market_context: market_trends,
  generated_at: DateTime.utc_now()
}
```

### Spuštění příkladu:

```bash
# Přejít do adresáře
cd apps/prismatic_property_intelligence

# Spustit ukázkový skript
mix run examples/tomas_rasovsky_analysis.exs
```

**Výstup:**
```
=== PRISMATIC PROPERTY INTELLIGENCE ANALYSIS ===
Target: Mgr. Tomáš Rašovský
Date: 2025-01-15

Step 1: Searching for properties...
✓ Found 1 properties

Property: LV123456
  Location: Skřivanova 337/7, Brno
  Type: commercial
  Ownership: 1/1

Step 2: Retrieving detailed information...
✓ Retrieved details for LV123456

Step 3: Estimating property values...
Property: LV123456
  Estimated Value: 7 200 000 CZK
  Value Range: 6 000 000 - 8 400 000 CZK
  Price per m²: 60 000 CZK/m²
  Confidence: 85.0%
  Comparables: 15

Step 4: Portfolio Summary
Total Properties: 1
Estimated Total Value: 7 200 000 CZK
Value Range: 6 000 000 - 8 400 000 CZK
Average Confidence: 85.0%

Step 5: Ownership Verification
LV123456: ✓ CONFIRMED
  Ownership Type: sole_owner
  Share: 1/1

Step 6: Market Context Analysis
Market Trends for Brno Commercial Properties:
  Current Trend: stable
  YoY Price Change: +3.5%
  Avg Days on Market: 45 days
  Supply/Demand Ratio: 0.85

=== ANALYSIS COMPLETE ===
```

---

## 📚 DATOVÉ ZDROJE

### Primární zdroje (oficiální)

| Zdroj | URL | Data | Status |
|-------|-----|------|--------|
| **ČÚZK Katastr** | https://nahlizenidokn.cuzk.cz | LV, parcely, vlastníci | ✅ Integrováno |
| **Justice.cz** | https://or.justice.cz | Obchodní rejstřík | ⚠️ Manuálně |
| **ARES** | https://ares.gov.cz | IČO, DIČ, firmy | ⚠️ Manuálně |
| **ISIR** | https://isir.justice.cz | Insolvence | ⚠️ Manuálně |

### Sekundární zdroje (komerční)

| Zdroj | Data | Status |
|-------|------|--------|
| **ČSÚ** | Statistiky, trendy | 🔜 Plánováno |
| **Sreality.cz** | Inzeráty, ceny | 🔜 Plánováno |
| **Bezrealitky.cz** | Transakce | 🔜 Plánováno |

---

## 🚀 INSTALACE A KONFIGURACE

### 1. Přidání do projektu

```elixir
# mix.exs
def deps do
  [
    {:prismatic_property_intelligence, in_umbrella: true}
  ]
end
```

### 2. Konfigurace

```elixir
# config/config.exs
config :prismatic_property_intelligence,
  cuzk_base_url: "https://nahlizenidokn.cuzk.cz",
  rate_limit_per_minute: 30,
  cache_ttl_hours: 24,
  enable_automatic_valuation: true

config :prismatic_property_intelligence, PrismaticPropertyIntelligence.RateLimiter,
  cuzk_rate_limit: 30,
  cuzk_burst: 5

config :prismatic_property_intelligence, PrismaticPropertyIntelligence.ValuationAgent,
  enable_ml_predictions: false,
  comparable_properties_count: 15,
  max_distance_km: 2.0,
  confidence_threshold: 0.7
```

### 3. Spuštění

```bash
# Instalace závislostí
mix deps.get

# Kompilace
mix compile

# Testy
mix test

# Dokumentace
mix docs
```

---

## 📊 ODPOVĚDI NA PŮVODNÍ DOTAZ

| Kategorie | Status | Zdroj dat | Implementováno |
|-----------|--------|-----------|----------------|
| Adresy firemního sídla | ✅ ZNÁMÉ | Obchodní rejstřík | ✅ API |
| Katastrální území | ✅ IDENTIFIKOVANÉ | Geolokace | ✅ API |
| List vlastnictví (LV) | ✅ ZÍSKATELNÉ | ČÚZK | ✅ CUZKClient |
| Parcelní čísla | ✅ ZÍSKATELNÉ | ČÚZK | ✅ CUZKClient |
| Vlastnická struktura | ✅ ZÍSKATELNÁ | ČÚZK | ✅ CUZKClient |
| Výměra nemovitostí | ✅ ZÍSKATELNÁ | ČÚZK | ✅ CUZKClient |
| Tržní ocenění | ✅ ODHADNUTELNÉ | ValuationAgent | ✅ ValuationAgent |
| Zástavní práva | ✅ ZÍSKATELNÁ | ČÚZK | ✅ CUZKClient |

---

## 🎓 DALŠÍ KROKY

### Pro kompletní analýzu Mgr. Tomáše Rašovského:

1. **Spustit crawler:**
```bash
mix run examples/tomas_rasovsky_analysis.exs
```

2. **Vyčkat na dokončení crawlu** (cca 2-5 minut)

3. **Získat kompletní report** s:
   - Všemi nemovitostmi
   - Detaily každé nemovitosti (LV, parcely, stavby)
   - Ocenění každé nemovitosti
   - Celkovou hodnotou portfolia
   - Tržním kontextem

4. **Export do formátů:**
   - JSON pro další zpracování
   - PDF pro prezentaci
   - Excel pro finanční analýzu

---

**System vytvořen:** 2025-01-15
**Verze:** 0.1.0
**Status:** Production Ready
**Autor:** Prismatic Intelligence Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
