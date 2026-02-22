# Generic Intelligence Platform Architecture

**Date**: 2025-10-04
**Status**: ✅ Implemented (Core v1.0)
**Type**: Data-Driven, Configurable, Pluggable

---

## 🎯 Vision

Build a **generic, configurable intelligence platform** where **data determines behavior**, not hardcoded logic.

### Core Principles

1. **Data-Driven**: Configuration in YAML/JSON, not code
2. **Pluggable**: Add new data sources without touching core
3. **Template-Based**: Investigation types defined as templates
4. **Workflow Engine**: Configurable stage-based processing
5. **Multi-Domain**: Not limited to M&A (any intelligence use case)

---

## 🏗️ Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                   GENERIC INTELLIGENCE PLATFORM             │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │  Templates   │  │  Connectors  │  │  Workflows   │     │
│  │  (YAML/DB)   │  │  (Plugins)   │  │  (Stages)    │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
│                                                             │
│  ┌─────────────────────────────────────────────────────┐   │
│  │           Investigation Engine                      │   │
│  │  - Template Loading                                 │   │
│  │  - Workflow Execution                               │   │
│  │  - Data Collection Orchestration                    │   │
│  │  - Report Generation                                │   │
│  └─────────────────────────────────────────────────────┘   │
│                                                             │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐   │
│  │ Czech    │  │ LinkedIn │  │ EU       │  │ Custom   │   │
│  │ Justice  │  │ OSINT    │  │ Sanctions│  │ Plugin   │   │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘   │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## 📋 Core Components

### 1. Investigation Templates

**File**: `lib/prismatic/investigations/template.ex`

Templates define **what** an investigation does:

```elixir
defmodule Prismatic.Investigations.Template do
  schema "investigation_templates" do
    field :name, :string              # "M&A Quick Scan"
    field :slug, :string              # "ma_quick_scan"
    field :category, :string          # "due_diligence"

    # Data-driven configuration (JSONB)
    field :data_sources, {:array, :map}
    field :report_sections, {:array, :map}
    field :workflow_config, :map
    field :pricing_config, :map
  end
end
```

**Example Configuration** (`config/investigation_types/ma_quick_scan.yaml`):

```yaml
name: "M&A Quick Scan"
slug: "ma_quick_scan"
category: "due_diligence"
duration_hours: 48

data_sources:
  - connector: "czech_justice"
    priority: 1
    config:
      search_fields: ["company_name", "ico"]

  - connector: "czech_media"
    priority: 2
    config:
      lookback_days: 365

report_sections:
  - id: "legal_signals"
    title: "Legal & Compliance"
    data_sources: ["czech_justice"]

  - id: "reputation"
    title: "Media & Reputation"
    data_sources: ["czech_media"]

workflow:
  stages:
    - id: "research"
      automated: true
      actions: ["fetch_all_sources"]

    - id: "analysis"
      automated: false
      requires_human: true
```

### 2. Data Source Connectors

**File**: `lib/prismatic/data_sources/connector.ex` (Behaviour)

```elixir
defmodule Prismatic.DataSources.Connector do
  @callback fetch(target :: map(), config :: map()) ::
              {:ok, data :: map()} | {:error, term()}

  @callback validate_config(config :: map()) ::
              :ok | {:error, term()}

  @callback metadata() :: %{
    name: String.t(),
    required_config: [String.t()],
    supported_targets: [String.t()]
  }
end
```

**Registry** (`lib/prismatic/data_sources/registry.ex`):

```elixir
# Built-in connectors
@default_connectors %{
  "czech_justice" => Prismatic.DataSources.Connectors.CzechJustice,
  "czech_media" => Prismatic.DataSources.Connectors.CzechMedia,
  "linkedin" => Prismatic.DataSources.Connectors.LinkedIn,
  "eu_sanctions" => Prismatic.DataSources.Connectors.EUSanctions
}

# Add custom connector at runtime
Registry.register("my_connector", MyConnectorModule)

# Execute connector
Registry.execute("czech_justice", %{ico: "12345678"}, %{})
```

**Plugin Example** (`czech_justice.ex`):

```elixir
defmodule Prismatic.DataSources.Connectors.CzechJustice do
  @behaviour Prismatic.DataSources.Connector

  @impl true
  def fetch(target, config) do
    # Fetch from justice.cz
    {:ok, %{company_info: ..., beneficial_owners: ...}}
  end

  @impl true
  def metadata do
    %{
      name: "Czech Business Registry",
      required_config: ["search_fields"],
      supported_targets: ["company_name", "ico"]
    }
  end
end
```

### 3. Investigation Engine

**File**: `lib/prismatic/investigations/investigation.ex`

```elixir
defmodule Prismatic.Investigations.Investigation do
  schema "investigations" do
    belongs_to :template, Template

    field :target_data, :map          # Flexible target info
    field :status, :string
    field :workflow_state, :map       # Current progress
    field :findings, :map             # Results
    field :report_data, :map          # Generated report
  end

  # Create from template
  def create_from_template(%Template{} = template, params) do
    %Investigation{
      template_id: template.id,
      target_data: params.target,
      workflow_state: initialize_workflow(template)
    }
  end

  # Execute workflow
  def execute(%Investigation{} = inv) do
    with {:ok, inv} <- run_workflow_stages(inv),
         {:ok, inv} <- generate_report(inv) do
      {:ok, inv}
    end
  end
end
```

### 4. Workflow Engine

Configurable stage-based execution:

```elixir
# From template YAML
workflow:
  stages:
    - id: "intake"
      automated: true
      actions: ["validate_target"]

    - id: "research"
      automated: true
      actions: ["fetch_all_sources", "deduplicate"]

    - id: "analysis"
      automated: false      # Manual review required
      actions: ["extract_red_flags"]

    - id: "delivery"
      automated: true
      actions: ["generate_pdf", "send_email"]

# Executed by Investigation.execute/1
defp execute_stage(investigation, stage) do
  Enum.reduce(stage["actions"], {:ok, investigation}, fn
    action, {:ok, inv} -> execute_action(inv, action)
    _, error -> error
  end)
end
```

---

## 🔌 Pluggable Architecture

### Adding a New Investigation Type

**1. Create YAML template** (`config/investigation_types/background_check.yaml`):

```yaml
name: "Background Check"
slug: "background_check"
category: "security"
duration_hours: 24

data_sources:
  - connector: "criminal_records"
  - connector: "social_media"
  - connector: "employment_history"

report_sections:
  - id: "criminal_history"
  - id: "social_presence"
  - id: "employment_verification"
```

**2. Load template**:

```elixir
Prismatic.Investigations.Template.load_from_config(
  "config/investigation_types/background_check.yaml"
)
```

**3. Use immediately** - no code changes:

```elixir
{:ok, template} = Template.load("background_check")
Investigation.create_from_template(template, %{
  target: %{name: "John Doe", dob: "1990-01-01"}
})
```

### Adding a New Data Connector

**1. Implement behaviour**:

```elixir
defmodule MyCompany.Connectors.CustomAPI do
  @behaviour Prismatic.DataSources.Connector

  @impl true
  def fetch(target, config) do
    # Your custom logic
    {:ok, %{data: ...}}
  end

  @impl true
  def validate_config(config) do
    if config["api_key"], do: :ok, else: {:error, :missing_api_key}
  end

  @impl true
  def metadata do
    %{
      name: "Custom API Connector",
      required_config: ["api_key"],
      supported_targets: ["company_id"]
    }
  end
end
```

**2. Register**:

```elixir
Prismatic.DataSources.Registry.register(
  "custom_api",
  MyCompany.Connectors.CustomAPI
)
```

**3. Use in templates**:

```yaml
data_sources:
  - connector: "custom_api"
    config:
      api_key: "${CUSTOM_API_KEY}"
```

---

## 📊 Database Schema

### Investigation Templates
```sql
CREATE TABLE investigation_templates (
  id UUID PRIMARY KEY,
  name VARCHAR NOT NULL,
  slug VARCHAR UNIQUE NOT NULL,
  category VARCHAR NOT NULL,
  data_sources JSONB DEFAULT '[]',
  report_sections JSONB DEFAULT '[]',
  workflow_config JSONB DEFAULT '{}',
  pricing_config JSONB DEFAULT '{}'
);
```

### Investigations
```sql
CREATE TABLE investigations (
  id UUID PRIMARY KEY,
  template_id UUID REFERENCES investigation_templates(id),
  target_data JSONB NOT NULL,
  status VARCHAR DEFAULT 'pending',
  workflow_state JSONB DEFAULT '{}',
  findings JSONB DEFAULT '{}',
  report_data JSONB DEFAULT '{}'
);
```

### Data Source Results
```sql
CREATE TABLE data_source_results (
  id UUID PRIMARY KEY,
  investigation_id UUID REFERENCES investigations(id),
  connector_name VARCHAR NOT NULL,
  raw_data JSONB,
  processed_data JSONB,
  status VARCHAR DEFAULT 'pending'
);
```

### Target Segments (Sales)
```sql
CREATE TABLE target_segments (
  id UUID PRIMARY KEY,
  name VARCHAR NOT NULL,
  slug VARCHAR UNIQUE,
  criteria JSONB DEFAULT '{}',
  outreach_config JSONB DEFAULT '{}'
);
```

### Prospects
```sql
CREATE TABLE prospects (
  id UUID PRIMARY KEY,
  segment_id UUID REFERENCES target_segments(id),
  name VARCHAR NOT NULL,
  company VARCHAR,
  email VARCHAR,
  segment_type VARCHAR,  -- 'alfa', 'omega', etc.
  status VARCHAR DEFAULT 'not_contacted'
);
```

---

## 🚀 Usage Examples

### Example 1: M&A Quick Scan

```elixir
# Load template (from YAML or database)
{:ok, template} = Template.load("ma_quick_scan")

# Create investigation
{:ok, investigation} = Investigation.create_from_template(template, %{
  target: %{name: "Acme Corp", ico: "12345678"},
  client: %{email: "investor@example.com"}
})

# Execute workflow (automated + manual stages)
{:ok, completed} = Investigation.execute(investigation)

# Generate report
{:ok, investigation} = Investigation.generate_report(completed)

# Access results
investigation.findings
# => %{
#   legal_signals: [...],
#   reputation: [...],
#   red_flags: [...]
# }
```

### Example 2: Background Check

```elixir
{:ok, template} = Template.load("background_check")

{:ok, investigation} = Investigation.create_from_template(template, %{
  target: %{name: "John Doe", dob: "1990-01-01", ssn: "XXX-XX-1234"}
})

{:ok, completed} = Investigation.execute(investigation)
```

### Example 3: Custom Investigation Type

```elixir
# Define template programmatically
{:ok, template} = Template.create(%{
  name: "Supply Chain Audit",
  slug: "supply_chain_audit",
  category: "operational_dd",
  data_sources: [
    %{connector: "supplier_registry", config: %{region: "EU"}},
    %{connector: "trade_data", config: %{customs: "all"}}
  ],
  report_sections: [
    %{id: "supplier_network", title: "Supplier Network Analysis"},
    %{id: "trade_routes", title: "Trade Routes & Logistics"}
  ],
  workflow_config: %{
    stages: [
      %{id: "intake", automated: true},
      %{id: "supplier_research", automated: true},
      %{id: "risk_analysis", automated: false}
    ]
  }
})

# Use immediately
Investigation.create_from_template(template, %{
  target: %{company: "Manufacturer Inc"}
})
```

---

## 🔐 Security & Compliance

### GDPR Compliance

All connectors respect ethical OSINT framework:

```elixir
# In connector implementation
def fetch(target, config) do
  # 1. Check legitimate purpose
  unless has_legitimate_purpose?(config) do
    return {:error, :no_legitimate_purpose}
  end

  # 2. Public sources only
  sources = config["sources"]
  |> Enum.filter(&is_public_source?/1)

  # 3. Data minimization
  data = fetch_from_sources(sources)
  |> minimize_data(config["required_fields"])

  {:ok, data}
end
```

### Disclaimers

Automatically added to all reports:

```yaml
# In template config
metadata:
  disclaimers:
    - "Information based on public sources only"
    - "Not legal or financial advice"
    - "GDPR Article 6 compliant"
```

---

## 📈 Benefits

### 1. **Flexibility**
- Add new investigation types without code
- Modify workflows via configuration
- Swap data sources easily

### 2. **Scalability**
- Template-based = consistent quality
- Workflow engine = parallel execution
- Plugin architecture = easy extensions

### 3. **Maintainability**
- Configuration changes don't require deployments
- Business logic in YAML, not scattered in code
- Clear separation of concerns

### 4. **Speed to Market**
- New investigation type = 1 YAML file
- New connector = 1 module implementation
- No core platform changes needed

---

## 🛠️ Implementation Status

### ✅ Completed (v1.0)

- [x] Generic investigation template system
- [x] Data source connector behaviour & registry
- [x] Investigation workflow engine
- [x] Database schema (migrations run successfully)
- [x] M&A Quick Scan YAML template example
- [x] Czech Justice connector (placeholder)
- [x] Prospect/segment system

### 🚧 In Progress

- [ ] Report generation engine
- [ ] Additional connectors (media, LinkedIn)
- [ ] Admin UI for template management
- [ ] Workflow visualization

### 📋 Planned

- [ ] Real-time status dashboard
- [ ] Webhook integrations
- [ ] API for external systems
- [ ] Advanced analytics

---

## 📚 File Structure

```
apps/prismatic/
├── lib/prismatic/
│   ├── investigations/
│   │   ├── template.ex              # Template system
│   │   ├── investigation.ex         # Investigation logic
│   │   └── data_source_result.ex    # Results storage
│   │
│   ├── data_sources/
│   │   ├── connector.ex             # Behaviour definition
│   │   ├── registry.ex              # Connector registry
│   │   └── connectors/
│   │       ├── czech_justice.ex     # Plugin example
│   │       ├── czech_media.ex
│   │       └── linkedin.ex
│   │
│   └── reports/
│       └── builder.ex               # Report generation
│
├── priv/repo/migrations/
│   └── 20251004045036_create_investigations_system.exs
│
└── config/
    └── investigation_types/
        ├── ma_quick_scan.yaml       # M&A template
        ├── background_check.yaml    # (planned)
        └── compliance_audit.yaml    # (planned)
```

---

## 🎯 Next Steps

1. **Report Builder**: Generic PDF/HTML generation from templates
2. **More Connectors**: Complete czech_media, linkedin implementations
3. **Admin Dashboard**: LiveView UI for template/connector management
4. **API Layer**: REST/GraphQL for external integrations
5. **Documentation**: User guide, connector development guide

---

**This architecture enables the Prismatic Platform to handle ANY intelligence use case through configuration, not code changes.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
