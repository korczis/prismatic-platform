# MaxMind GeoLite2 - Quick Setup Guide

**2-minute setup pro automatické stahování MMDB databází**

## Krok 1: Vytvoř MaxMind účet (1 minuta)

1. Otevři: https://www.maxmind.com/en/geolite2/signup
2. Vyplň formulář (email, heslo, jméno)
3. Potvď email

**FREE, žádná platební karta není potřeba!**

## Krok 2: Vygeneruj License Key (30 sekund)

1. Login: https://www.maxmind.com/en/account/login
2. Jdi na: https://www.maxmind.com/en/accounts/current/license-key
3. Klikni "Generate New License Key"
4. Zkopíruj license key (začíná např. `abcdefg123456`)

## Krok 3: Nastav Environment Variable

### Development (Local)

```bash
# Přidej do .envrc nebo .env
export MAXMIND_LICENSE_KEY="tvůj_license_key_zde"

# Nebo přímo v terminálu
export MAXMIND_LICENSE_KEY="tvůj_license_key_zde"
```

### Production (Fly.io)

```bash
# Hawkeye app
fly secrets set MAXMIND_LICENSE_KEY="tvůj_license_key_zde" --app hawkeye-app

# Prismatic prod (pokud potřebuješ)
fly secrets set MAXMIND_LICENSE_KEY="tvůj_license_key_zde" --app prismatic-prod
```

## Krok 4: Spusť Aplikaci

```bash
mix phx.server
```

**Při prvním startu Geolix automaticky stáhne databáze!**

Uvidíš v logu:
```
[info] Geolix: Downloading GeoLite2-City.mmdb...
[info] Geolix: Downloading GeoLite2-ASN.mmdb...
[info] Geolix: Databases loaded successfully
```

## Ověření

### Test v IEx

```elixir
iex -S mix

# Test MaxMind enrichment
alias PrismaticVisitorIntelligence.Enrichment.Providers.MaxMind
{:ok, result} = MaxMind.enrich("8.8.8.8")

# Mělo by vrátit:
# %{
#   city: "Mountain View",
#   country: "US",
#   isp: "Google LLC",
#   asn: 15169,
#   confidence: 0.95,
#   ...
# }

# Health check
MaxMind.health_check()
# => :ok
```

### Test přes HTTP (když běží server)

```bash
# Pokud máš endpoint pro enrichment
curl http://localhost:4000/api/enrich?ip=8.8.8.8
```

## Co se stane automaticky?

1. **Při startu aplikace**:
   - Geolix zkontroluje, jestli jsou databáze stažené
   - Pokud ne, stáhne je z MaxMind API pomocí license key
   - Extrahuje `.mmdb` soubory z `.tar.gz` archivů
   - Načte databáze do paměti

2. **Při každém IP lookup**:
   - Lokální MMDB lookup (<5ms latence)
   - Žádné HTTP volání
   - Žádné další náklady
   - Offline capability

3. **Updaty**:
   - MaxMind aktualizuje GeoLite2 první úterý každého měsíce
   - Restart aplikace stáhne nové verze

## Troubleshooting

### "Database not found" error

```bash
# Zkontroluj, jestli je nastavený license key
echo $MAXMIND_LICENSE_KEY

# Zkontroluj Geolix konfiguraci
grep -A 20 "config :geolix" config/runtime.exs

# Zkontroluj stažené soubory
ls -lh apps/prismatic/priv/maxmind/
```

### Manuální download (fallback)

Pokud automatické stahování nefunguje:

```bash
# Stáhni ručně
curl -o /tmp/GeoLite2-City.tar.gz \
  "https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-City&license_key=$MAXMIND_LICENSE_KEY&suffix=tar.gz"

# Extrahuj
tar -xzf /tmp/GeoLite2-City.tar.gz -C /tmp/
find /tmp/GeoLite2-City_* -name "*.mmdb" -exec cp {} apps/prismatic/priv/maxmind/ \;

# Opakuj pro ASN
curl -o /tmp/GeoLite2-ASN.tar.gz \
  "https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-ASN&license_key=$MAXMIND_LICENSE_KEY&suffix=tar.gz"
tar -xzf /tmp/GeoLite2-ASN.tar.gz -C /tmp/
find /tmp/GeoLite2-ASN_* -name "*.mmdb" -exec cp {} apps/prismatic/priv/maxmind/ \;
```

## Výhody vs Manuální Setup

| Aspekt | Automatické | Manuální |
|--------|-------------|----------|
| Setup čas | 2 minuty | 10+ minut |
| Updaty | Automatické | Manuální každý měsíc |
| Production | `fly secrets set` | Nahrávat .mmdb do Docker image |
| Development | Jednorázový export | Stahovat a kopírovat |
| Maintenance | Zero | Vysoký |

## Next Steps

Po úspěšném setupu:

1. ✅ MaxMind provider je připravený na použití
2. ✅ Integrace do HAWKEYE enrichment pipeline
3. ✅ Fallback chain: MaxMind → IP-API → Behavioral signals
4. ✅ Cost tracking (FREE s GeoLite2!)

## Dokumentace

- **MaxMind README**: `apps/prismatic/priv/maxmind/README.md`
- **Provider Code**: `apps/prismatic/lib/prismatic/visitor_intelligence/enrichment/providers/maxmind.ex`
- **Roadmap**: `apps/prismatic/lib/prismatic/visitor_intelligence/enrichment/ENRICHMENT_ROADMAP.md`

---

**Celkový čas setupu: ~2 minuty**
**Náklady: FREE forever s GeoLite2**
**Latence: <5ms per lookup**
**Accuracy: 95% (GeoLite2) nebo 99%+ (GeoIP2 paid)**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
