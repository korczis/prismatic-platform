# 🌍 HAWKEYE Multi-Region Testing Framework

Plugin-based architecture for adding region-specific test data to HAWKEYE visitor intelligence testing.

## Architecture Overview

```
HawkeyeTest.RegionProvider (behaviour)
    ↓
├── CzechRepublic ✅ (implemented)
├── Slovakia      🚧 (template below)
├── Germany       📝 (future)
└── UnitedStates  📝 (future)
```

## Quick Start

```elixir
# List all available regions
regions = HawkeyeTest.RegionRegistry.list_regions()
# => ["CZ"]

# Get Czech companies
companies = HawkeyeTest.RegionRegistry.get_companies("CZ", industry: "SaaS")

# Generate Czech person
person = HawkeyeTest.RegionRegistry.generate_person("CZ")

# Generate test scenarios across all regions
scenarios = HawkeyeTest.RegionRegistry.generate_scenarios(
  regions: ["CZ"],
  count_per_region: 10
)
```

## Adding a New Region

### Step 1: Create Provider Module

Create `apps/prismatic_visitor_intelligence/test/support/hawkeye_test/regions/slovakia.ex`:

```elixir
defmodule HawkeyeTest.Regions.Slovakia do
  @behaviour HawkeyeTest.RegionProvider

  alias HawkeyeTest.Types.{Company, Person, IPRange, ISP}

  # ============================================================================
  # REGION METADATA
  # ============================================================================

  @impl true
  def region_code, do: "SK"

  @impl true
  def region_name, do: "Slovakia"

  @impl true
  def locale, do: "sk"

  @impl true
  def currency, do: "EUR"

  @impl true
  def timezone, do: "Europe/Bratislava"

  # ============================================================================
  # COMPANY DATA
  # ============================================================================

  @impl true
  def get_companies(opts \\ []) do
    # Load Slovak companies from YAML or hardcode
    [
      %Company{
        name: "ESET",
        legal_name: "ESET, spol. s r.o.",
        domain: "eset.com",
        ico: "31333532",
        industry: "Cybersecurity",
        size: :enterprise,
        city: "Bratislava",
        country: "Slovakia",
        country_code: "SK",
        timezone: "Europe/Bratislava",
        region_code: "SK"
      },
      %Company{
        name: "Sygic",
        legal_name: "Sygic a.s.",
        domain: "sygic.com",
        ico: "35778334",
        industry: "SaaS",
        size: :mid_market,
        city: "Bratislava",
        country: "Slovakia",
        country_code: "SK",
        timezone: "Europe/Bratislava",
        region_code: "SK"
      }
    ]
    |> filter_by_opts(opts)
  end

  @impl true
  def random_company(opts \\ []) do
    get_companies(opts) |> Enum.random()
  end

  @impl true
  def industries do
    ["SaaS", "Cybersecurity", "Fintech", "E-commerce"]
  end

  # ============================================================================
  # PERSON DATA
  # ============================================================================

  @impl true
  def generate_person(opts \\ []) do
    gender = Keyword.get(opts, :gender, Enum.random([:male, :female]))

    {first_name, last_name} = case gender do
      :male ->
        {Enum.random(["Peter", "Ján", "Michal", "Martin"]),
         Enum.random(["Novák", "Horváth", "Kováč", "Varga"])}
      :female ->
        {Enum.random(["Jana", "Mária", "Eva", "Petra"]),
         Enum.random(["Nováková", "Horváthová", "Kováčová", "Vargová"])}
    end

    %Person{
      first_name: first_name,
      last_name: last_name,
      full_name: "#{first_name} #{last_name}",
      gender: gender,
      locale: "sk",
      region_code: "SK"
    }
  end

  @impl true
  def common_names do
    %{
      male: ["Peter", "Ján", "Michal", "Martin", "Tomáš"],
      female: ["Jana", "Mária", "Eva", "Petra", "Zuzana"]
    }
  end

  @impl true
  def common_surnames do
    ["Novák", "Horváth", "Kováč", "Varga", "Tóth"]
  end

  # ============================================================================
  # IP & NETWORK DATA
  # ============================================================================

  @impl true
  def get_ip_ranges(company) do
    # Mock data for now
    [
      %IPRange{
        cidr: "#{random_ip()}/24",
        asn: "AS#{:rand.uniform(60000)}",
        org: company.name,
        type: :corporate,
        country_code: "SK"
      }
    ]
  end

  @impl true
  def isps do
    [
      %ISP{
        name: "Orange Slovensko",
        type: :residential,
        asn: "AS5578",
        country_code: "SK",
        market_share: 0.40
      },
      %ISP{
        name: "Slovak Telekom",
        type: :residential,
        asn: "AS6855",
        country_code: "SK",
        market_share: 0.35
      }
    ]
  end

  @impl true
  def generate_residential_ip do
    "#{80 + :rand.uniform(10)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  @impl true
  def generate_mobile_ip do
    "#{195 + :rand.uniform(5)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  # ============================================================================
  # EMAIL PATTERNS
  # ============================================================================

  @impl true
  def generate_email(first_name, last_name, company) do
    first = String.downcase(first_name)
    last = String.downcase(last_name)
    "#{first}.#{last}@#{company.domain}"
  end

  # ============================================================================
  # CULTURAL PATTERNS
  # ============================================================================

  @impl true
  def business_hours do
    %{
      weekdays: 9..17,
      timezone: "Europe/Bratislava",
      lunch_break: {12, 13}
    }
  end

  @impl true
  def browsing_patterns do
    %{
      avg_pages_per_session: 4.5,
      avg_time_on_site: 155,
      bounce_rate: 0.38,
      prefers_native_language: true,
      price_sensitive: true
    }
  end

  # ============================================================================
  # DATA SOURCES
  # ============================================================================

  @impl true
  def business_registry do
    # Return module for Slovak Commercial Register client (orsr.sk)
    nil
  end

  @impl true
  def regional_osint_sources do
    []
  end

  # ============================================================================
  # VALIDATION
  # ============================================================================

  @impl true
  def validate do
    # Check if data files exist
    :ok
  end

  # Private helpers
  defp filter_by_opts(companies, opts) do
    companies
    |> maybe_filter_industry(opts[:industry])
    |> maybe_filter_size(opts[:size])
    |> maybe_limit(opts[:limit])
  end

  defp maybe_filter_industry(companies, nil), do: companies
  defp maybe_filter_industry(companies, industry) do
    Enum.filter(companies, &(&1.industry == industry))
  end

  defp maybe_filter_size(companies, nil), do: companies
  defp maybe_filter_size(companies, size) do
    Enum.filter(companies, &(&1.size == size))
  end

  defp maybe_limit(companies, nil), do: companies
  defp maybe_limit(companies, limit), do: Enum.take(companies, limit)

  defp random_ip do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end
end
```

### Step 2: Register Provider

Add to `region_registry.ex`:

```elixir
@region_provider_modules [
  HawkeyeTest.Regions.CzechRepublic,
  HawkeyeTest.Regions.Slovakia,  # ← ADD THIS
  # HawkeyeTest.Regions.Germany,
  # HawkeyeTest.Regions.UnitedStates
]
```

### Step 3: Test It

```elixir
# iex -S mix
iex> HawkeyeTest.RegionRegistry.list_regions()
["CZ", "SK"]

iex> HawkeyeTest.RegionRegistry.get_companies("SK", industry: "Cybersecurity")
[%Company{name: "ESET", ...}]

iex> HawkeyeTest.RegionRegistry.generate_person("SK")
%Person{first_name: "Peter", last_name: "Horváth", locale: "sk"}
```

## Optional: Add Data Files

Create `apps/prismatic_visitor_intelligence/test/support/hawkeye_test/data/slovakia/companies.yaml`:

```yaml
companies:
  - name: "ESET"
    legal_name: "ESET, spol. s r.o."
    domain: "eset.com"
    ico: "31333532"
    industry: "Cybersecurity"
    size: "enterprise"
    employee_count: 1800
    city: "Bratislava"

  - name: "Sygic"
    legal_name: "Sygic a.s."
    domain: "sygic.com"
    ico: "35778334"
    industry: "SaaS"
    size: "mid_market"
    employee_count: 200
    city: "Bratislava"
```

Then load it in your provider:

```elixir
defp load_companies_data do
  @data_dir
  |> Path.join("companies.yaml")
  |> YamlElixir.read_from_file!()
  |> Map.get("companies")
  |> Enum.map(&parse_company/1)
end
```

## Region Checklist

When adding a new region, implement:

- [ ] Region metadata (code, name, locale, currency, timezone)
- [ ] Company data (5-10 real companies minimum)
- [ ] Person names (common first names + surnames)
- [ ] IP ranges (corporate + ISP)
- [ ] Email patterns (regional conventions)
- [ ] Business hours (timezone-aware)
- [ ] Browsing patterns (cultural preferences)
- [ ] Validation (ensure data files exist)

## Future Enhancements

- **YAML Data Files**: Move hardcoded data to YAML files
- **API Integration**: Fetch real company data from business registries
- **IP Database**: Real ASN lookups for accurate IP ranges
- **Name Generator**: Statistical name generation based on demographics
- **Cultural Patterns**: More granular browsing behavior models

## Available Regions

| Region | Code | Status | Companies | Coverage |
|--------|------|--------|-----------|----------|
| 🇨🇿 Czech Republic | CZ | ✅ Implemented | 6 | SaaS, E-commerce, Cybersecurity |
| 🇸🇰 Slovakia | SK | 📝 Template above | - | - |
| 🇩🇪 Germany | DE | 📝 Future | - | - |
| 🇺🇸 United States | US | 📝 Future | - | - |

## Questions?

See `region_provider.ex` for full behaviour documentation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
