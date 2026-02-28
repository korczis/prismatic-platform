# 🎯 HAWKEYE Multi-Region Testing Framework

**Version**: 1.0.0
**Status**: ✅ Production Ready
**Author**: ARCHER SUPREME (Prismatic Platform)
**Date**: 2025-12-17

Comprehensive testing framework for HAWKEYE visitor intelligence system with multi-region support.

---

## 📚 Table of Contents

1. [Quick Start](#quick-start)
2. [Architecture Overview](#architecture-overview)
3. [Core Components](#core-components)
4. [Usage Examples](#usage-examples)
5. [Running Tests](#running-tests)
6. [Adding New Regions](#adding-new-regions)
7. [Advanced Topics](#advanced-topics)

---

## ⚡ Quick Start

### 1. Generate a Test Scenario

```elixir
# Start iex
iex -S mix

# Import modules
alias HawkeyeTest.{ScenarioBuilder, RegionRegistry}

# Generate Avast CTO scenario
scenario = ScenarioBuilder.avast_cto_high_intent()

# Inspect scenario
scenario.company.name        # => "Avast Software"
scenario.person.title        # => "Chief Technology Officer"
scenario.journey.page_views  # => [{"/", 15}, {"/pricing", 45}, ...]
scenario.expected_confidence # => 0.90
```

### 2. Run E2E Tests

```bash
# Run all E2E tests
mix test test/hawkeye_test_e2e_example_test.exs

# Run specific test
mix test test/hawkeye_test_e2e_example_test.exs:26

# Run with detailed trace
mix test test/hawkeye_test_e2e_example_test.exs --trace
```

### 3. Generate Multiple Scenarios

```elixir
# Generate 10 random Czech scenarios
scenarios = ScenarioBuilder.build_scenarios(
  region_code: "CZ",
  count: 10,
  journey_types: [:high_intent, :evaluation, :casual_browse]
)

# Statistics
Enum.count(scenarios, & &1.expected_status == :green)  # High confidence
Enum.count(scenarios, & &1.person.decision_maker?)     # Decision makers
```

---

## 🏗️ Architecture Overview

```
┌──────────────────────────────────────────────────────────────────┐
│                    HAWKEYE Testing Framework                      │
└──────────────────────────────────────────────────────────────────┘
                              │
        ┌─────────────────────┼─────────────────────┐
        │                     │                     │
   ┌────▼────┐          ┌─────▼──────┐      ┌──────▼───────┐
   │ Region  │          │ Generators │      │   Scenario   │
   │ Registry│          │            │      │   Builder    │
   └────┬────┘          └─────┬──────┘      └──────┬───────┘
        │                     │                     │
   ┌────▼────────┐      ┌─────▼─────────┐    ┌─────▼────────┐
   │ Czech Rep.  │      │ Journey Gen.  │    │ E2E Tests    │
   │ Provider    │      │ IP Simulator  │    │              │
   └─────────────┘      └───────────────┘    └──────────────┘
```

### Key Design Principles

1. **Modularity** - Each region is a separate, pluggable module
2. **Realism** - Uses real company data and realistic browsing patterns
3. **Testability** - Pure functions, easy to test and validate
4. **Extensibility** - Add new regions with minimal code
5. **Type Safety** - Elixir behaviours ensure API consistency

---

## 🧩 Core Components

### 1. Region Provider System

**Location**: `test/support/hawkeye_test/`

- **`region_provider.ex`** - Behaviour definition (18 callbacks)
- **`region_registry.ex`** - Auto-discovery and unified API
- **`regions/czech_republic.ex`** - Czech implementation (6 companies)

**Key Features**:
- Company data from real business registries
- Locale-specific person names
- Corporate IP ranges from ASN databases
- Regional browsing patterns

### 2. Generators

**Location**: `test/support/hawkeye_test/generators/`

#### Visitor Journey Generator

Generates realistic browsing patterns based on role and intent.

**Supported Journey Types**:
- `:high_intent` - Pricing → Enterprise → Demo (decision-makers)
- `:evaluation` - Features → Pricing → Comparison
- `:technical_research` - API Docs → GitHub → Blog
- `:casual_browse` - Homepage → About → Blog
- `:job_seeker` - Careers → Team → Culture
- `:quick_check` - Single page bounce

**Role-Based Patterns**:
- **C-Level** - Early morning browsing, focus on ROI/case studies
- **Engineers** - API docs, technical content, longer sessions
- **Managers** - Balanced between business and technical content

#### IP Simulator

Generates IP addresses and mocks enrichment APIs.

**Location Types**:
- **`:corporate_office`** - Real company IP ranges (high confidence)
- **`:home_office`** - Residential ISP (medium confidence)
- **`:mobile`** - Mobile carrier IP (medium confidence)
- **`:vpn`** - VPN exit node (low confidence)
- **`:datacenter`** - Cloud/hosting IP (suspicious)

**Mock Enrichment Data**:
- IPInfo-style responses
- MaxMind-compatible format
- Company data, geolocation, ASN, privacy flags

### 3. Scenario Builder

**Location**: `test/support/hawkeye_test/scenario_builder.ex`

Combines all components into complete test scenarios.

**Pre-defined Scenarios**:
- `avast_cto_high_intent()` - Avast CTO, corporate IP, high intent
- `productboard_pm_home_office()` - PM from home, medium confidence
- `junior_dev_vpn()` - Junior dev via VPN, low confidence

### 4. Type Definitions

**Location**: `test/support/hawkeye_test/types.ex`

**Core Types**:
- `Company` - Company profile with industry, size, location
- `Person` - Employee with title, seniority, department
- `IPRange` - CIDR blocks with ASN data
- `ISP` - Internet service provider info
- `VisitorJourney` - Complete browsing session
- `TestScenario` - Full test scenario with expected outcomes

---

## 💡 Usage Examples

### Example 1: Basic Scenario Generation

```elixir
alias HawkeyeTest.{ScenarioBuilder, RegionRegistry}

# Get available regions
RegionRegistry.list_regions()
# => ["CZ"]

# Get Czech SaaS companies
companies = RegionRegistry.get_companies("CZ", industry: "SaaS")
# => [%Company{name: "Productboard"}, %Company{name: "GoodData"}, ...]

# Generate person
person = RegionRegistry.generate_person("CZ", gender: :female)
# => %Person{first_name: "Jana", last_name: "Nováková", ...}

# Build custom scenario
scenario = ScenarioBuilder.build_scenario(
  region_code: "CZ",
  company_filter: [industry: "Cybersecurity"],
  person_opts: [seniority: :vp],
  journey_type: :high_intent,
  location_type: :corporate_office
)
```

### Example 2: Pre-defined Scenarios

```elixir
# Use ready-made scenarios
avast_cto = ScenarioBuilder.avast_cto_high_intent()
productboard_pm = ScenarioBuilder.productboard_pm_home_office()
junior_vpn = ScenarioBuilder.junior_dev_vpn()

# Get all pre-defined scenarios
all_predefined = ScenarioBuilder.predefined_scenarios()
# => [avast_cto, productboard_pm, junior_vpn]
```

### Example 3: Batch Generation

```elixir
# Generate 50 diverse scenarios
scenarios = ScenarioBuilder.build_scenarios(
  region_code: "CZ",
  count: 50,
  journey_types: [:high_intent, :evaluation, :technical_research]
)

# Filter by priority
critical_scenarios = Enum.filter(scenarios, & &1.priority == :critical)
high_scenarios = Enum.filter(scenarios, & &1.priority == :high)

# Group by industry
by_industry = Enum.group_by(scenarios, & &1.company.industry)
```

### Example 4: IP Simulation

```elixir
alias HawkeyeTest.Generators.IPSimulator

company = RegionRegistry.random_company("CZ")

# Corporate IP
corp_ip = IPSimulator.generate_ip(company, location_type: :corporate_office)
# => "185.225.18.45"

# Home office IP
home_ip = IPSimulator.generate_ip(company, location_type: :home_office)
# => "78.102.45.123"

# VPN IP
vpn_ip = IPSimulator.generate_ip(company, location_type: :vpn)
# => "104.28.15.234"

# Mock enrichment data
enrichment = IPSimulator.mock_enrichment(corp_ip, company)
# => %{
#   ip: "185.225.18.45",
#   city: "Prague",
#   company: %{name: "Avast Software", domain: "avast.com"},
#   privacy: %{vpn: false, proxy: false},
#   ...
# }
```

### Example 5: Journey Analysis

```elixir
alias HawkeyeTest.Generators.VisitorJourneyGenerator

person = %Person{title: "CTO", seniority: :c_level, department: :executive}
company = RegionRegistry.random_company("CZ")

journey = VisitorJourneyGenerator.generate(
  person: person,
  company: company,
  journey_type: :high_intent,
  ip_address: "185.225.18.45"
)

# Analyze journey
journey.page_views
# => [
#   {"/", 15},
#   {"/pricing", 60},        # Long time on pricing (KEY SIGNAL)
#   {"/enterprise", 90},     # Enterprise page
#   {"/demo", 120}           # Demo request (HIGH VALUE)
# ]

journey.expected_confidence  # => 0.90
journey.expected_status      # => :green
journey.scroll_depth         # => 0.92
journey.form_interactions    # => true
```

---

## 🧪 Running Tests

### Quick Test Commands

```bash
# Run all HAWKEYE tests
mix test --only hawkeye

# Run E2E tests only
mix test --only e2e

# Run critical tests only
mix test --only critical

# Run with detailed output
mix test test/hawkeye_test_e2e_example_test.exs --trace

# Run specific test
mix test test/hawkeye_test_e2e_example_test.exs:26
```

### Test Structure

```
test/
├── hawkeye_test_e2e_example_test.exs    # E2E integration tests
│
└── support/
    └── hawkeye_test/
        ├── region_provider.ex           # Behaviour
        ├── region_registry.ex           # Registry
        ├── types.ex                     # Type definitions
        ├── scenario_builder.ex          # Scenario builder
        │
        ├── regions/
        │   ├── czech_republic.ex        # 🇨🇿 Provider
        │   └── README.md                # How to add regions
        │
        └── generators/
            ├── visitor_journey_generator.ex
            └── ip_simulator.ex
```

### Expected Test Coverage

- ✅ **Unit Tests** - Each generator and provider
- ✅ **Integration Tests** - Scenario building end-to-end
- ✅ **E2E Tests** - Full HAWKEYE identification flow
- ✅ **Performance Tests** - Concurrent visitors, response times

---

## 🌍 Adding New Regions

### Step 1: Create Provider Module

Create `test/support/hawkeye_test/regions/slovakia.ex`:

```elixir
defmodule HawkeyeTest.Regions.Slovakia do
  @behaviour HawkeyeTest.RegionProvider

  # Implement all 18 callbacks
  @impl true
  def region_code, do: "SK"

  @impl true
  def region_name, do: "Slovakia"

  # ... (see regions/README.md for complete template)
end
```

### Step 2: Register Provider

Edit `region_registry.ex`:

```elixir
@region_provider_modules [
  HawkeyeTest.Regions.CzechRepublic,
  HawkeyeTest.Regions.Slovakia,  # ← ADD THIS LINE
]
```

### Step 3: Test It

```elixir
iex> HawkeyeTest.RegionRegistry.list_regions()
["CZ", "SK"]

iex> HawkeyeTest.RegionRegistry.get_companies("SK")
[%Company{name: "ESET", ...}]
```

**See `regions/README.md` for complete guide with Slovakia template!**

---

## 🎓 Advanced Topics

### Multi-Region Testing

```elixir
# Test across multiple regions
all_regions = RegionRegistry.list_regions()

for region <- all_regions do
  scenarios = ScenarioBuilder.build_scenarios(
    region_code: region,
    count: 10
  )

  IO.puts("Generated #{length(scenarios)} scenarios for #{region}")
end
```

### Custom Journey Patterns

```elixir
# Define custom journey in your test
custom_journey = %VisitorJourney{
  page_views: [
    {"/", 10},
    {"/your-custom-page", 60},
    {"/another-page", 45}
  ],
  # ... other fields
}
```

### Mocking OSINT Sources

```elixir
# Mock Hunter.io response
defmodule HunterMock do
  def email_finder(domain, first_name, last_name) do
    {:ok, %{
      email: "#{first_name}.#{last_name}@#{domain}",
      confidence: 90
    }}
  end
end
```

### Performance Benchmarking

```elixir
# Benchmark scenario generation
Benchee.run(%{
  "generate_scenario" => fn ->
    ScenarioBuilder.build_scenario(region_code: "CZ")
  end,
  "generate_100_scenarios" => fn ->
    ScenarioBuilder.build_scenarios(region_code: "CZ", count: 100)
  end
})
```

---

## 📊 Statistics

```elixir
# Get framework statistics
stats = RegionRegistry.statistics()
# => %{
#   total_regions: 1,
#   total_companies: 6,
#   companies_by_region: %{"CZ" => 6},
#   industries: ["SaaS", "E-commerce", "Cybersecurity"],
#   regions: [...]
# }
```

---

## 🔗 Related Documentation

- **[HAWKEYE Epistemic Engine](../../../docs/hawkeye/EPISTEMIC-ENGINE-OVERVIEW.md)** - How visitor identification works
- **[Region Provider Behaviour](region_provider.ex)** - Full API documentation
- **[Adding Regions Guide](regions/README.md)** - Step-by-step region addition
- **[E2E Test Example](../../hawkeye_test_e2e_example_test.exs)** - Complete test examples

---

## ✨ Key Features

✅ **Multi-Region Support** - Extensible plugin architecture
✅ **Realistic Data** - Real companies, names, IP ranges
✅ **Role-Based Patterns** - Different browsing behavior by job title
✅ **IP Simulation** - Corporate, home, mobile, VPN variants
✅ **Mock Enrichment** - IPInfo/MaxMind compatible responses
✅ **Expected Outcomes** - Pre-calculated confidence and status
✅ **E2E Testing** - Complete integration test framework
✅ **Performance Tests** - Concurrent visitors, response times
✅ **Type Safety** - Elixir behaviours for consistent API

---

## 📝 License

Part of Prismatic Platform - Internal Testing Framework

---

**Built with precision by ARCHER SUPREME** 🏆
**Version 1.0.0 - Production Ready** ✅
**Date: 2025-12-17**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
