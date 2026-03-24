# PrismaticUiComponents

Production-ready React, Vue.js, and Web Components for building intelligence dashboards.

## Features

- **Framework Agnostic**: Support for React, Vue.js, and Web Components
- **Intelligence Dashboard Components**: Pre-built components for security analysis
- **OSINT Visualization**: Components for threat intelligence data display
- **Risk Assessment**: Interactive charts and graphs for risk analysis
- **Network Analysis**: D3.js-powered visualizations for entity relationships

## Component Categories

### Security Rating Components
- `SecurityRatingCard` - Display security assessments with visual grade indicators
- `RiskMeter` - Gauge-style meter for displaying risk levels
- `ComplianceScorecard` - Scorecard for compliance status and requirements

### OSINT Data Components
- `IntelligenceGrid` - Sortable, filterable grid for threat intelligence data
- `ThreatFeedList` - List component for displaying threat feed items
- `DomainAnalysisPanel` - Panel for comprehensive domain analysis results

### Risk Visualization Components
- `RiskHeatmap` - Interactive heatmap for risk visualization across categories
- `ThreatTimeline` - Timeline visualization for threat events and activity
- `VulnerabilityChart` - Chart component for vulnerability distribution analysis

### Network Analysis Components
- `NetworkGraph` - D3.js-powered network visualization for entity relationships
- `EntityGraph` - Graph visualization for entity relationships and connections
- `RelationshipMap` - Map visualization for entity relationships
- `AttackPathVisualizer` - Visualization for attack paths and progression

## Usage

### Generate React Components

```elixir
# Generate complete React library
{:ok, path} = PrismaticUiComponents.generate_react_library("/path/to/output")

# Generate single React component
{:ok, file} = PrismaticUiComponents.generate_component("react", "SecurityRatingCard", "/path/to/output")
```

### Generate Vue.js Components

```elixir
# Generate complete Vue library
{:ok, path} = PrismaticUiComponents.generate_vue_library("/path/to/output")

# Generate single Vue component
{:ok, file} = PrismaticUiComponents.generate_component("vue", "IntelligenceGrid", "/path/to/output")
```

### Generate Web Components

```elixir
# Generate complete Web Components library
{:ok, path} = PrismaticUiComponents.generate_web_components("/path/to/output")

# Generate single Web Component
{:ok, file} = PrismaticUiComponents.generate_component("web", "RiskHeatmap", "/path/to/output")
```

### Package for NPM

```elixir
# Create npm packages for all frameworks
{:ok, packages} = PrismaticUiComponents.package_npm_libraries("/path/to/output")
```

## Component Registry

List all available components:

```elixir
components = PrismaticUiComponents.list_components()
```

Get specific component definition:

```elixir
{:ok, component} = PrismaticUiComponents.get_component("SecurityRatingCard")
```

## TypeScript Support

Generate TypeScript definitions:

```elixir
{:ok, definitions} = PrismaticUiComponents.get_typescript_definitions("SecurityRatingCard")
```

## CSS Styles

Generate component-specific styles:

```elixir
{:ok, styles} = PrismaticUiComponents.get_component_styles("SecurityRatingCard")
```

## Version Information

```elixir
info = PrismaticUiComponents.version_info()
# %{
#   version: "0.6.0",
#   library_name: "Prismatic UI Components",
#   frameworks_supported: ["React", "Vue.js", "Web Components"],
#   component_count: 13,
#   license: "MIT",
#   repository: "https://github.com/prismatic-platform/prismatic-ui-components"
# }
```

## Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_ui_components, "~> 0.6.0"}
  ]
end
```

## Development

Run tests:

```bash
mix test
```

Check quality:

```bash
mix quality
```

## License

MIT

**[Back to Apps Overview](../README.md)**