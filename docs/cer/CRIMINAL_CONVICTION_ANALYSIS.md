# CER Analýza Trestních Odsouzení - Kompletní Přehled

**Datum**: 2025-12-10
**Status**: Production
**Verze**: v6.1 (ARCHER SUPREME)

## 📋 Shrnutí

CER systém analyzuje trestní odsouzení ze **3 nezávislých zdrojů** a kombinuje jejich výsledky pro maximální pokrytí:

1. **OR.justice.cz** (Obchodní rejstřík) - Sekce "Ostatní skutečnosti"
2. **Hlídač státu** - Rejstřík trestů právnických osob
3. **InfoSoud** - Databáze soudních rozhodnutí (záložní zdroj)

---

## 🎯 Zdroj 1: OR.justice.cz (Obchodní Rejstřík)

### Co hledáme

V sekci **"Ostatní skutečnosti"** (Other Facts) parsujeme text, který může obsahovat:
- Rozsudky krajských soudů
- Zákazy přijímat dotace/subvence
- Trestní odsouzení
- Soudní rozhodnutí

### Implementace

**Soubor**: `apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/commercial_register.ex`

**Funkce**: `extract_other_facts/1` (řádky 1165-1264)

**Strategie parsování** (3 vrstvy):

```elixir
# Strategie 1: Extrakce z konkrétní sekce "Ostatní skutečnosti"
ostatni_facts = extract_ostatni_skutecnosti_section(document)

# Strategie 2: Vyhledávání soudního obsahu kdekoli v dokumentu
court_content = extract_court_related_content(document)

# Strategie 3: Hledání v ostatních právních sekcích
other_sections = extract_from_legal_sections(document)
```

**Detekované patterny** (s diakritikou i bez):

```elixir
court_patterns = [
  # Soudní rozsudky
  ~r/na\s+z[áa]klad[ěe]\s+rozsudku/i,       # "na základě rozsudku"
  ~r/rozsudku.*krajsk/i,                     # "rozsudku krajského"
  ~r/krajsk[ýy].*soud/i,                     # "krajský soud"
  ~r/soudní.*rozhodnutí/i,
  ~r/pravomocn[ýy]/i,

  # Zákazy a omezení
  ~r/z[áa]kaz.*p[řr]ij[íi]mat.*dotac/i,     # "zákaz přijímat dotace"
  ~r/nem[ůu][žz]e.*p[řr]ij[íi]mat/i,        # "nemůže přijímat"
  ~r/\d+\s*let.*z[áa]kaz/i,                  # "10 let zákaz"
  ~r/dotac.*z[áa]kaz/i,

  # Trestní řízení
  ~r/trestn[íi].*[řr][íi]zen[íi]/i,         # "trestní řízení"
  ~r/odsouzen/i,
  ~r/trest/i
]
```

### Detekce v CER Vetting

**Soubor**: `apps/prismatic_cer/lib/prismatic_cer/vetting.ex`

**Funkce**: `has_criminal_court_ruling?/1` (řádky 1387-1425)

```elixir
defp has_criminal_court_ruling?(vetting_data) do
  # Získání dat z commercial_register
  commercial_register = get_in(vetting_data, [:commercial_register]) || %{}
  other_facts = Map.get(commercial_register, :other_facts) || ""

  # Enhanced criminal detection patterny (v4.0)
  criminal_patterns = [
    ~r/trestní.*řízení/i,
    ~r/trestni.*rizeni/i,
    ~r/krajský.*soud.*rozhodl/i,
    ~r/rozsudek.*soudu/i,
    ~r/odsouzení.*k/i,
    ~r/odsouzeni.*k/i,
    ~r/trestný.*čin/i,
    ~r/trestny.*cin/i
  ]

  Enum.any?(criminal_patterns, fn pattern ->
    Regex.match?(pattern, other_facts)
  end)
end
```

**Rizikové skóre**: `0.78` (HIGH risk)

---

## 🎯 Zdroj 2: Hlídač státu (Primární zdroj)

### Co hledáme

**Rejstřík trestů právnických osob** - oficiální databáze Ministerstva spravedlnosti:
- Pravomocná odsouzení
- Trestné činy (paragrafy)
- Tresty (pokuty, zákazy)
- Data právní moci

### Implementace

**Soubor**: `apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/hlidac_statu.ex`

**Funkce**: `get_criminal_records/1` (řádky 237-276)

```elixir
def get_criminal_records(ico, _opts \\ []) do
  # Dotaz na dataset "rejstrik-trestu-pravnickych-osob"
  query = "ico:#{ico}"
  url = "#{@base_url}/datasety/rejstrik-trestu-pravnickych-osob/hledat?dotaz=#{URI.encode(query)}"

  case http_get(url) do
    {:ok, %{status: 200, body: body}} ->
      records = parse_response(body)["results"]
      parsed_records = Enum.map(records, &parse_criminal_record/1)

      {:ok, %{
        has_records: length(records) > 0,
        records: parsed_records,
        total: length(records),
        checked_at: DateTime.utc_now()
      }}

    {:ok, %{status: 404}} ->
      {:ok, %{has_records: false, records: [], total: 0}}
  end
end
```

**Parsování criminal recordu** (řádky 397-462):

```elixir
defp parse_criminal_record(record) do
  # Datum odsouzení
  conviction_date = case Map.get(record, "datumPravniMoci") do
    date_str -> Date.from_iso8601(String.slice(date_str, 0, 10))
  end

  # Trestné činy (paragrafy)
  offenses = record
  |> Map.get("paragrafy", [])
  |> Enum.map(fn offense ->
    %{
      code: "§#{Map.get(offense, "zakon", %{}) |> Map.get("paragrafCislo")}",
      intent: Map.get(offense, "zavineni"),
      description: Map.get(offense, "zakonPopis")
    }
  end)

  # Tresty a zákazy
  penalties = record
  |> Map.get("tresty", [])
  |> Enum.map(fn penalty ->
    case Map.get(penalty, "druh") do
      "PT_PO" ->  # Peněžitý trest
        %{type: "financial_penalty", amount_czk: ..., paid: true}

      "ZPVZUVS" ->  # Zákaz veřejných zakázek a dotací
        %{type: "public_procurement_ban", duration_years: ...}

      "UR_PO" ->  # Uveřejnění rozsudku
        %{type: "public_announcement"}
    end
  end)

  %{
    id: Map.get(record, "id"),
    ico: Map.get(record, "ico"),
    company_name: Map.get(record, "nazevFirmy"),
    conviction_date: conviction_date,
    offenses: offenses,
    penalties: penalties,
    case_numbers: extract_case_numbers(record)
  }
end
```

### Integrace s UBO Intelligence

**Soubor**: `apps/prismatic_cer/lib/prismatic_cer/ubo_intelligence.ex`

**Funkce**: `analyze_akciova_spolecnost/2` (řádky 55-95)

```elixir
defp analyze_akciova_spolecnost(ico, company_info) do
  # Získání Hlídač státu profilu
  hlidac_intel = case HlidacStatu.get_company_profile(ico) do
    {:ok, profile} ->
      criminal_records = Map.get(profile, :criminal_records, %{
        has_records: false,
        records: []
      })

      %{
        available: true,
        contracts_count: Map.get(profile.contracts, :total, 0),
        subsidies_count: Map.get(profile.subsidies, :total, 0),
        criminal_records: criminal_records,  # <-- KLÍČOVÉ
        risk_assessment: Map.get(profile, :risk_assessment, %{})
      }
  end

  {:ok, %{
    intelligence_available: true,
    hlidac_statu_intelligence: hlidac_intel,
    criminal_records: Map.get(hlidac_intel, :criminal_records),  # <-- KLÍČOVÉ
    recommendations: build_recommendations(hlidac_intel, company_info)
  }}
end
```

### Detekce v CER Vetting

**Soubor**: `apps/prismatic_cer/lib/prismatic_cer/vetting.ex`

**Funkce**: `has_criminal_conviction?/1` (řádky 1462-1487)

```elixir
defp has_criminal_conviction?(vetting_data) do
  case get_in(vetting_data, [:ubo_intelligence]) do
    {:ok, ubo_intel} when is_map(ubo_intel) ->
      # Hledání criminal records z Hlídač státu
      criminal_records =
        get_in(ubo_intel, [:criminal_records]) ||
        get_in(ubo_intel, [:hlidac_statu_intelligence, :criminal_records])

      case criminal_records do
        %{has_records: true} -> true
        _ -> false
      end

    ubo_intel when is_map(ubo_intel) ->
      # Alternativní cesta (unwrapped)
      criminal_records =
        get_in(ubo_intel, [:criminal_records]) ||
        get_in(ubo_intel, [:hlidac_statu_intelligence, :criminal_records])

      case criminal_records do
        %{has_records: true} -> true
        _ -> false
      end

    _ -> false
  end
end
```

**Rizikové skóre**: `0.92` (CRITICAL risk) - **NEJVYŠŠÍ PRIORITA**

**Compliance**: `false` - **AUTOMATICKÝ ZÁKAZ VEŘEJNÝCH ZAKÁZEK**

---

## 🎯 Zdroj 3: InfoSoud (Záložní zdroj)

### Co hledáme

Databáze soudních rozhodnutí - všechny typy případů včetně trestních.

### Implementace

**Soubor**: `apps/prismatic_cer/lib/prismatic_cer/vetting.ex`

**Funkce**: `check_court_cases/1` (řádky 581-622)

```elixir
defp check_court_cases(ico) do
  # Získání názvu firmy podle IČO
  case get_company_name_by_ico(ico) do
    {:ok, company_name} ->
      # Vyhledání případů v InfoSoud
      case PrismaticOsintSources.Adapters.Czech.CourtCases.search(
        company_name,
        case_type: :civil  # NOTE: hledáme všechny případy, ne jen civil
      ) do
        {:ok, cases} ->
          formatted_cases = Enum.map(cases, fn case_data ->
            %{
              case_number: get_in(case_data, [:data, :case_number]),
              court: get_in(case_data, [:data, :court]),
              type: get_in(case_data, [:data, :case_type]),
              status: get_in(case_data, [:data, :status]),
              parties: get_in(case_data, [:data, :parties]),
              severity: determine_case_severity(%{
                type: get_in(case_data, [:data, :case_type])
              })
            }
          end)

          %{cases: formatted_cases, total: length(formatted_cases)}
      end
  end
end
```

**Určení závažnosti případu**:

```elixir
defp determine_case_severity(case_data) do
  case Map.get(case_data, :type) do
    type when type in ["Criminal", "Trestní", "criminal"] ->
      :high  # <-- TRESTNÍ PŘÍPADY
    type when type in ["Civil", "Občanské", "civil"] ->
      :medium
    type when type in ["Administrative", "Správní", "administrative"] ->
      :low
    _ ->
      :medium
  end
end
```

**Rizikové skóre**: Zahrnuto do `court_case_risk` (váha 10% v celkovém skóre)

---

## 🔥 Priority-Based Risk Calculation

### Hierarchie rizik (v2.0 ARCHER SUPREME)

```elixir
# Řádky 823-856 v vetting.ex
risk_floors = [
  # CRITICAL FLOOR (nejvyšší priorita)
  {has_criminal_conviction?(vetting_data),
   0.92,
   "Criminal conviction on record - public procurement ban"},

  # HIGH RISK FLOORS
  {is_in_liquidation?(vetting_data),
   0.90,
   "Company in liquidation"},
  {is_insolvent?(vetting_data),
   0.85,
   "Active insolvency proceedings"},

  # MEDIUM-HIGH RISK FLOORS
  {has_criminal_court_ruling?(vetting_data),
   0.78,
   "Criminal court proceedings on record"},
  {is_unreliable_vat_payer?(vetting_data),
   0.78,
   "Unreliable VAT payer (Tax Authority)"},
  {(get_in(vetting_data, [:court_cases, :total]) || 0) > 5,
   0.72,
   "Multiple court cases"}
]

# Výpočet: MAX(base_score, max(all_floors))
risk_score = risk_floors
  |> Enum.filter(fn {condition, _, _} -> condition end)
  |> Enum.map(fn {_, score, _} -> score end)
  |> Enum.max(fn -> base_risk_score end)
```

### Důležité poznámky

1. **Criminal conviction (Hlídač státu)** = `0.92` → **NEJVYŠŠÍ PRIORITA**
2. **Criminal court ruling (OR.justice.cz)** = `0.78` → **VYSOKÁ PRIORITA**
3. **Multiple court cases (InfoSoud)** = `0.72` → **STŘEDNÍ-VYSOKÁ PRIORITA**

---

## 📊 Kombinace Zdrojů

### Paralelní zpracování (Task.async)

**Řádky 360-380 v vetting.ex**:

```elixir
tasks = [
  Task.async(fn -> {:company_info, get_company_info(ico)} end),
  Task.async(fn -> {:isir, check_isir(ico)} end),
  Task.async(fn -> {:court_cases, check_court_cases(ico)} end),  # InfoSoud
  Task.async(fn -> {:executions, check_executions(ico)} end),
  Task.async(fn -> {:tax_authority, check_tax_authority(ico)} end),
  Task.async(fn -> {:commercial_register, check_commercial_register(ico)} end),  # OR.justice.cz
  Task.async(fn -> {:ubo_intelligence, check_ubo_intelligence(ico, company_info)} end)  # Hlídač státu
]

# Všechny zdroje se zpracovávají paralelně!
results = Task.await_many(tasks, 30_000)
```

### Vyhodnocení

```elixir
# 1. Hlídač státu má NEJVYŠŠÍ prioritu (0.92)
has_criminal_conviction?(vetting_data)  # → true/false

# 2. OR.justice.cz má VYSOKOU prioritu (0.78)
has_criminal_court_ruling?(vetting_data)  # → true/false

# 3. InfoSoud jako záložní zdroj
court_cases_total > 5  # → multiple cases indicator
```

---

## 🎯 Doporučení pro Zlepšení

### 1. Explicitní zobrazení zdrojů v reportu

Přidat do HTML reportu sekci:

```html
<h3>🔍 Zdroje trestních odsouzení</h3>
<ul>
  <li>✅ Hlídač státu - Rejstřík trestů: <strong>2 odsouzení nalezeny</strong></li>
  <li>✅ OR.justice.cz - Ostatní skutečnosti: <strong>Zákaz dotací detekován</strong></li>
  <li>⚠️ InfoSoud - Soudní případy: <strong>12 případů (3 trestní)</strong></li>
</ul>
```

### 2. Rozšíření InfoSoud hledání

Současně hledáme jen `:civil` případy. Měli bychom hledat i `:criminal`:

```elixir
# CURRENT
CourtCases.search(company_name, case_type: :civil)

# IMPROVED
results_civil = CourtCases.search(company_name, case_type: :civil)
results_criminal = CourtCases.search(company_name, case_type: :criminal)
results_all = results_civil ++ results_criminal
```

### 3. Detailnější logging

```elixir
Logger.info("Criminal record sources checked for ICO #{ico}:")
Logger.info("  - Hlídač státu: #{criminal_conviction_found}")
Logger.info("  - OR.justice.cz: #{court_ruling_found}")
Logger.info("  - InfoSoud: #{court_cases_count} cases (#{criminal_cases_count} criminal)")
```

### 4. Metadata v JSON reportu

Přidat do `metadata`:

```elixir
criminal_record_sources: %{
  hlidac_statu: %{
    checked: true,
    found: true,
    records: 2,
    severity: "critical"
  },
  commercial_register: %{
    checked: true,
    found: true,
    patterns_matched: ["zákaz dotací", "rozsudek soudu"],
    severity: "high"
  },
  infosoud: %{
    checked: true,
    found: true,
    total_cases: 12,
    criminal_cases: 3,
    severity: "medium"
  }
}
```

---

## ✅ Závěr

**Současný stav** (v6.1):
- ✅ **3 nezávislé zdroje** detekce trestních odsouzení
- ✅ **Priority-based risk calculation** (criminal conviction = 0.92)
- ✅ **Paralelní zpracování** všech zdrojů
- ✅ **Robustní pattern matching** (s diakritikou i bez)
- ✅ **Comprehensive error handling**

**Doporučené vylepšení**:
- 📊 Explicitní zobrazení zdrojů v HTML reportu
- 🔍 Rozšíření InfoSoud na criminal cases
- 📝 Detailnější logging pro audit trail
- 📄 Metadata v JSON pro transparentnost

---

**Vytvořeno**: 2025-12-10
**Verze**: v6.1 (ARCHER SUPREME)
**Status**: Production-ready s doporučeními pro enhancement

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
