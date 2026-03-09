# CLAUDE.md - Prismatic UI Components

**Version**: 1.0.0
**Status**: Production - Framework-Agnostic UI Component Library
**Created**: 2026-03-08
**Authority**: ARCHER SUPREME

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Apps Overview](../README.md) | All applications |
| [Prismatic Web](../prismatic_web/CLAUDE.md) | Primary web application integration |
| [UI Components README](README.md) | Component library documentation |

---

## Overview

**Prismatic UI Components** is a production-ready, framework-agnostic UI component library for building intelligence dashboards and security analysis interfaces. The library provides pre-built React, Vue.js, and Web Components optimized for OSINT visualization, threat intelligence displays, risk assessment interfaces, and network analysis dashboards. All components are designed with accessibility, performance, and modern security analysis workflows in mind.

### Core Principles

| Principle | Implementation |
|-----------|----------------|
| **Framework Agnostic** | Support for React, Vue.js, and Web Components with unified APIs |
| **Intelligence-Focused** | Purpose-built for security analysis and OSINT workflows |
| **Production Ready** | Battle-tested components with comprehensive test coverage |
| **Accessibility First** | WCAG 2.1 AA compliance with full keyboard navigation and screen reader support |
| **Performance Optimized** | Lightweight, tree-shakable components with minimal bundle impact |
| **Design System Consistent** | Cohesive design language across all intelligence and security interfaces |

### Key Features

- **13 Specialized Components** - Purpose-built for intelligence and security analysis workflows
- **3 Framework Targets** - React, Vue.js, and Web Components with unified component APIs
- **TypeScript Definitions** - Complete TypeScript support with comprehensive type definitions
- **CSS-in-JS Support** - Component-specific styles with theme customization capabilities
- **D3.js Integration** - Advanced visualizations for network analysis and entity relationships
- **NPM Package Generation** - Automated packaging for easy integration into existing projects
- **Interactive Documentation** - Storybook integration with live component examples

---

## Architecture

### Component Library Structure

```
Prismatic UI Components Library
├── Security Rating Components            # Security assessment and compliance visualization
│   ├── SecurityRatingCard               # Visual security grade indicators
│   ├── RiskMeter                        # Gauge-style risk level displays
│   └── ComplianceScorecard              # Compliance status and requirements
├── OSINT Data Components                 # Open source intelligence data visualization
│   ├── IntelligenceGrid                 # Sortable, filterable threat intelligence data
│   ├── ThreatFeedList                   # Threat feed item displays
│   └── DomainAnalysisPanel              # Comprehensive domain analysis results
├── Risk Visualization Components         # Interactive risk assessment displays
│   ├── RiskHeatmap                      # Risk visualization across categories
│   ├── ThreatTimeline                   # Timeline visualization for threat events
│   └── VulnerabilityChart               # Vulnerability distribution analysis
├── Network Analysis Components           # Entity relationship and network visualization
│   ├── NetworkGraph                     # D3.js-powered network visualization
│   ├── EntityGraph                      # Entity relationship displays
│   ├── RelationshipMap                  # Entity relationship mapping
│   └── AttackPathVisualizer             # Attack progression visualization
└── Framework Generators                  # Multi-framework code generation
    ├── React Generator                   # React component generation
    ├── Vue Generator                     # Vue.js component generation
    ├── Web Components Generator          # Web Components generation
    └── NPM Packager                      # Automated package creation
```

### Core Modules

| Module | Purpose |
|--------|---------|
| `PrismaticUiComponents` | Main facade - component generation and library management |
| `PrismaticUiComponents.Application` | OTP application supervisor |
| `PrismaticUiComponents.Generator` | Framework-specific component generation engine |
| `PrismaticUiComponents.ComponentRegistry` | Component definitions and metadata registry |
| `PrismaticUiComponents.FrameworkAdapters.React` | React component generation and optimization |
| `PrismaticUiComponents.FrameworkAdapters.Vue` | Vue.js component generation and optimization |
| `PrismaticUiComponents.FrameworkAdapters.WebComponents` | Web Components generation with custom elements |
| `PrismaticUiComponents.StyleEngine` | CSS generation and theme management |
| `PrismaticUiComponents.TypescriptDefinitions` | TypeScript definition generation |
| `PrismaticUiComponents.NpmPackager` | NPM package creation and optimization |

---

## Component Categories

### Security Rating Components

#### Security Rating Card (`SecurityRatingCard`)

Visual security assessment display with grade indicators and detailed metrics:

```javascript
// React implementation
import { SecurityRatingCard } from '@prismatic/ui-components-react';

<SecurityRatingCard
  rating={{
    overall: 'A+',
    score: 95,
    categories: {
      authentication: 'A',
      encryption: 'A+',
      access_control: 'A-',
      data_protection: 'A'
    },
    recommendations: [
      'Implement MFA for admin accounts',
      'Update encryption protocols to latest standards'
    ],
    last_assessment: '2026-03-08T10:30:00Z'
  }}
  showDetails={true}
  onRecommendationClick={handleRecommendationClick}
  theme="dark"
/>

// Vue.js implementation
<template>
  <SecurityRatingCard
    :rating="securityRating"
    :show-details="true"
    @recommendation-click="handleRecommendationClick"
    theme="dark"
  />
</template>

// Web Components implementation
<security-rating-card
  rating='{"overall": "A+", "score": 95, ...}'
  show-details="true"
  theme="dark">
</security-rating-card>
```

**Features**:
- **Visual Grade Display** - A+ to F grading with color-coded indicators
- **Category Breakdown** - Authentication, encryption, access control, data protection scores
- **Interactive Recommendations** - Clickable improvement recommendations
- **Historical Trending** - Score progression over time with Chart.js integration
- **Accessibility** - Full keyboard navigation and screen reader support

#### Risk Meter (`RiskMeter`)

Gauge-style meter for displaying risk levels with customizable thresholds:

```javascript
// React implementation
<RiskMeter
  value={73}
  max={100}
  thresholds={{
    low: 30,
    medium: 60,
    high: 80
  }}
  label="Overall Risk Level"
  size="large"
  animated={true}
  showValue={true}
/>

// Component features:
// - Animated gauge progression
// - Color-coded risk zones (green/yellow/orange/red)
// - Customizable threshold values
// - Multiple size variants (small/medium/large)
// - Real-time value updates with smooth animations
```

#### Compliance Scorecard (`ComplianceScorecard`)

Comprehensive compliance status display with framework-specific requirements:

```javascript
// React implementation
<ComplianceScorecard
  frameworks={[
    {
      name: 'SOC 2 Type II',
      status: 'compliant',
      score: 94,
      requirements: [
        { name: 'Access Controls', status: 'passed', score: 96 },
        { name: 'System Operations', status: 'passed', score: 92 },
        { name: 'Change Management', status: 'warning', score: 89 }
      ]
    },
    {
      name: 'ISO 27001',
      status: 'in_progress',
      score: 78,
      next_audit: '2026-06-15T00:00:00Z'
    }
  ]}
  onFrameworkClick={handleFrameworkDetail}
/>

// Features:
// - Multi-framework compliance tracking
// - Drill-down into specific requirements
// - Audit schedule and timeline visualization
// - Compliance gap identification and recommendations
```

### OSINT Data Components

#### Intelligence Grid (`IntelligenceGrid`)

Sortable, filterable data grid optimized for threat intelligence data:

```javascript
// React implementation
<IntelligenceGrid
  data={[
    {
      id: 'intel_001',
      type: 'domain',
      indicator: 'malicious-example.com',
      threat_level: 'high',
      confidence: 95,
      first_seen: '2026-03-07T14:20:00Z',
      last_seen: '2026-03-08T09:15:00Z',
      tags: ['malware', 'phishing', 'botnet'],
      sources: ['virustotal', 'malwarebytes', 'crowdstrike']
    }
  ]}
  columns={[
    { key: 'indicator', label: 'Indicator', sortable: true },
    { key: 'threat_level', label: 'Threat Level', sortable: true, filterable: true },
    { key: 'confidence', label: 'Confidence', sortable: true },
    { key: 'first_seen', label: 'First Seen', sortable: true, type: 'datetime' }
  ]}
  filters={{
    threat_level: ['low', 'medium', 'high', 'critical'],
    tags: threatTags,
    date_range: true
  }}
  onRowClick={handleIntelligenceDetail}
  exportFormats={['csv', 'json', 'pdf']}
  pageSize={25}
  virtualScroll={true}
/>

// Advanced features:
// - Virtual scrolling for large datasets (10,000+ rows)
// - Advanced filtering with multi-select and date ranges
// - Export functionality to multiple formats
// - Column customization and persistence
// - Real-time data updates via WebSocket integration
```

#### Threat Feed List (`ThreatFeedList`)

Optimized list display for streaming threat intelligence feeds:

```javascript
// React implementation
<ThreatFeedList
  feeds={[
    {
      id: 'feed_001',
      name: 'APT Indicators',
      source: 'CrowdStrike',
      status: 'active',
      last_update: '2026-03-08T11:45:00Z',
      indicator_count: 1247,
      new_indicators_today: 23,
      confidence_avg: 89
    }
  ]}
  layout="grid"  // or "list"
  showMetrics={true}
  autoRefresh={30000}  // 30 seconds
  onFeedSelect={handleFeedSelection}
/>

// Features:
// - Real-time feed status monitoring
// - Indicator count and freshness metrics
// - Auto-refresh with configurable intervals
// - Grid and list view modes
// - Feed health and performance indicators
```

### Risk Visualization Components

#### Risk Heatmap (`RiskHeatmap`)

Interactive heatmap for risk visualization across multiple dimensions:

```javascript
// React implementation
<RiskHeatmap
  data={{
    categories: ['Authentication', 'Network', 'Data', 'Applications', 'Infrastructure'],
    subcategories: ['Access Control', 'Encryption', 'Monitoring', 'Compliance'],
    values: [
      [85, 72, 91, 67],  // Authentication risks
      [78, 89, 56, 83],  // Network risks
      [92, 67, 78, 91],  // Data risks
      [69, 81, 87, 74],  // Application risks
      [83, 76, 89, 68]   // Infrastructure risks
    ]
  }}
  colorScheme="risk"  // red-yellow-green gradient
  interactive={true}
  tooltip={{
    enabled: true,
    customRenderer: renderRiskTooltip
  }}
  onCellClick={handleRiskDrillDown}
  height={400}
/>

// Advanced features:
// - Customizable color schemes and gradients
// - Interactive cell selection and drilling
// - Tooltips with detailed risk information
// - Zoom and pan capabilities for large datasets
// - Export to image formats (PNG, SVG)
```

#### Threat Timeline (`ThreatTimeline`)

Timeline visualization for threat events and activity progression:

```javascript
// React implementation
<ThreatTimeline
  events={[
    {
      id: 'event_001',
      timestamp: '2026-03-08T08:30:00Z',
      type: 'malware_detection',
      severity: 'high',
      title: 'Trojan Detection on Executive Workstation',
      description: 'Banking trojan detected via endpoint protection',
      source: 'CrowdStrike Falcon',
      affected_assets: ['EXEC-WS-001'],
      response_actions: ['isolate', 'scan', 'remediate']
    }
  ]}
  timeRange={{
    start: '2026-03-07T00:00:00Z',
    end: '2026-03-08T23:59:59Z'
  }}
  groupBy="type"  // or "severity", "source"
  zoomEnabled={true}
  filterControls={true}
  onEventClick={handleEventDetail}
/>

// Features:
// - Zoomable timeline with multiple time granularities
// - Event grouping and filtering capabilities
// - Interactive event details and drill-down
// - Timeline playback and animation
// - Multi-dimensional event visualization
```

### Network Analysis Components

#### Network Graph (`NetworkGraph`)

D3.js-powered network visualization for entity relationships:

```javascript
// React implementation
<NetworkGraph
  nodes={[
    { id: 'node_001', label: 'Domain: example.com', type: 'domain', risk: 85 },
    { id: 'node_002', label: 'IP: 192.168.1.100', type: 'ip', risk: 67 },
    { id: 'node_003', label: 'Email: user@example.com', type: 'email', risk: 72 }
  ]}
  edges={[
    { source: 'node_001', target: 'node_002', relationship: 'resolves_to', weight: 0.9 },
    { source: 'node_002', target: 'node_003', relationship: 'communicates_with', weight: 0.7 }
  ]}
  layout="force"  // or "circular", "hierarchical"
  physics={{
    enabled: true,
    gravity: 0.1,
    repulsion: 500
  }}
  nodeCustomization={{
    colorBy: 'risk',
    sizeBy: 'connections',
    labelVisible: true
  }}
  onNodeClick={handleNodeSelection}
  onEdgeClick={handleRelationshipDetail}
  height={600}
  interactive={true}
/>

// Advanced features:
// - Multiple layout algorithms (force-directed, circular, hierarchical)
// - Physics simulation for dynamic positioning
// - Customizable node appearance and sizing
// - Edge bundling and relationship visualization
// - Graph clustering and community detection
// - Export to various formats (SVG, PNG, GraphML)
```

---

## Framework Generation

### React Component Generation

```elixir
# Generate complete React component library
{:ok, react_lib_path} = PrismaticUiComponents.generate_react_library("/path/to/output")

# Generated structure:
# /path/to/output/
# ├── package.json
# ├── src/
# │   ├── index.js                    # Main library export
# │   ├── components/
# │   │   ├── SecurityRatingCard/     # Individual component directories
# │   │   │   ├── index.jsx
# │   │   │   ├── SecurityRatingCard.jsx
# │   │   │   ├── SecurityRatingCard.module.css
# │   │   │   └── SecurityRatingCard.stories.jsx
# │   │   └── ...
# │   ├── styles/
# │   │   ├── themes/
# │   │   └── variables.css
# │   └── utils/
# │       ├── helpers.js
# │       └── constants.js
# ├── types/
# │   └── index.d.ts               # TypeScript definitions
# └── README.md

# Generate single React component
{:ok, component_file} = PrismaticUiComponents.generate_component("react", "SecurityRatingCard", "/path/to/output")

# Component features generated:
# - JSX component with prop validation
# - CSS modules for component-specific styling
# - Storybook stories for documentation
# - TypeScript definitions
# - Unit test files with React Testing Library
# - Accessibility compliance (ARIA labels, keyboard navigation)
```

### Vue.js Component Generation

```elixir
# Generate complete Vue.js component library
{:ok, vue_lib_path} = PrismaticUiComponents.generate_vue_library("/path/to/output")

# Generated Vue.js structure:
# /path/to/output/
# ├── package.json
# ├── src/
# │   ├── index.js                    # Library plugin export
# │   ├── components/
# │   │   ├── SecurityRatingCard/
# │   │   │   ├── SecurityRatingCard.vue
# │   │   │   ├── SecurityRatingCard.stories.js
# │   │   │   └── index.js
# │   │   └── ...
# │   ├── styles/
# │   └── composables/                # Vue 3 composables
# ├── types/
# │   └── index.d.ts
# └── vite.config.js

# Vue component features:
# - Vue 3 Composition API with TypeScript
# - Scoped styles with CSS variables
# - Vue composables for shared logic
# - Vite-optimized build configuration
# - Vue Test Utils test files
```

### Web Components Generation

```elixir
# Generate Web Components library
{:ok, web_components_path} = PrismaticUiComponents.generate_web_components("/path/to/output")

# Generated Web Components structure:
# /path/to/output/
# ├── package.json
# ├── src/
# │   ├── index.js                    # Main export
# │   ├── components/
# │   │   ├── security-rating-card.js # Custom element definitions
# │   │   ├── risk-meter.js
# │   │   └── ...
# │   ├── base/
# │   │   ├── BaseComponent.js        # Base class for all components
# │   │   └── styles.js              # Shared styling utilities
# │   └── utils/
# └── dist/                          # Built components

# Web Components features:
# - Custom Elements v1 specification
# - Shadow DOM encapsulation
# - Framework-agnostic usage
# - CSS Custom Properties for theming
# - Lit Element base class for efficiency
```

---

## Usage

### Component Installation & Usage

```bash
# Install React components
npm install @prismatic/ui-components-react

# Install Vue.js components
npm install @prismatic/ui-components-vue

# Install Web Components
npm install @prismatic/ui-components-web
```

#### React Usage Example

```javascript
import React from 'react';
import {
  SecurityRatingCard,
  IntelligenceGrid,
  NetworkGraph,
  RiskHeatmap
} from '@prismatic/ui-components-react';

function ThreatDashboard() {
  const [threatData, setThreatData] = useState([]);
  const [networkData, setNetworkData] = useState({ nodes: [], edges: [] });

  return (
    <div className="threat-dashboard">
      <div className="dashboard-header">
        <SecurityRatingCard rating={securityRating} />
      </div>

      <div className="dashboard-grid">
        <div className="intel-section">
          <IntelligenceGrid
            data={threatData}
            onRowClick={handleThreatDetail}
            autoRefresh={30000}
          />
        </div>

        <div className="network-section">
          <NetworkGraph
            nodes={networkData.nodes}
            edges={networkData.edges}
            layout="force"
            onNodeClick={handleNodeInvestigation}
          />
        </div>

        <div className="risk-section">
          <RiskHeatmap
            data={riskMatrix}
            onCellClick={handleRiskDrillDown}
          />
        </div>
      </div>
    </div>
  );
}
```

#### Vue.js Usage Example

```vue
<template>
  <div class="threat-dashboard">
    <SecurityRatingCard
      :rating="securityRating"
      @recommendation-click="handleRecommendation"
    />

    <IntelligenceGrid
      :data="threatData"
      :auto-refresh="30000"
      @row-click="handleThreatDetail"
    />

    <NetworkGraph
      :nodes="networkData.nodes"
      :edges="networkData.edges"
      layout="force"
      @node-click="handleNodeInvestigation"
    />
  </div>
</template>

<script setup>
import {
  SecurityRatingCard,
  IntelligenceGrid,
  NetworkGraph
} from '@prismatic/ui-components-vue';
import { ref, onMounted } from 'vue';

const securityRating = ref({});
const threatData = ref([]);
const networkData = ref({ nodes: [], edges: [] });

onMounted(async () => {
  await loadDashboardData();
});
</script>
```

### NPM Package Generation

```elixir
# Create optimized NPM packages for all frameworks
{:ok, packages} = PrismaticUiComponents.package_npm_libraries("/path/to/output")

%{
  react: "/path/to/output/packages/react",
  vue: "/path/to/output/packages/vue",
  web_components: "/path/to/output/packages/web-components"
}

# Each package includes:
# - Optimized bundle with tree-shaking support
# - Source maps for debugging
# - TypeScript definitions
# - Storybook documentation
# - Unit test coverage reports
# - Performance benchmarks
# - Accessibility audit reports
```

---

## Styling & Theming

### CSS-in-JS Support

Components support multiple styling approaches:

```javascript
// CSS Modules (default)
import styles from './SecurityRatingCard.module.css';

// Styled Components
import styled from 'styled-components';
const StyledRatingCard = styled.div`
  background: ${props => props.theme.background};
  border: 1px solid ${props => props.theme.border};
`;

// Emotion
import { css } from '@emotion/react';
const ratingCardStyles = css`
  display: flex;
  flex-direction: column;
  gap: 1rem;
`;
```

### Theme Customization

```javascript
// Dark theme configuration
const darkTheme = {
  colors: {
    primary: '#3b82f6',
    secondary: '#6b7280',
    success: '#10b981',
    warning: '#f59e0b',
    danger: '#ef4444',
    background: '#111827',
    surface: '#1f2937',
    text: '#f9fafb'
  },
  typography: {
    fontFamily: "'Inter', sans-serif",
    fontSize: {
      xs: '0.75rem',
      sm: '0.875rem',
      base: '1rem',
      lg: '1.125rem',
      xl: '1.25rem'
    }
  },
  spacing: {
    xs: '0.25rem',
    sm: '0.5rem',
    base: '1rem',
    lg: '1.5rem',
    xl: '2rem'
  }
};

// Apply theme to components
<ThemeProvider theme={darkTheme}>
  <SecurityRatingCard rating={rating} />
</ThemeProvider>
```

---

## TypeScript Support

### Generated Type Definitions

```typescript
// Generated TypeScript interfaces
export interface SecurityRating {
  overall: 'A+' | 'A' | 'A-' | 'B+' | 'B' | 'B-' | 'C+' | 'C' | 'C-' | 'D' | 'F';
  score: number;
  categories: {
    authentication: SecurityGrade;
    encryption: SecurityGrade;
    access_control: SecurityGrade;
    data_protection: SecurityGrade;
  };
  recommendations: string[];
  last_assessment: string;
}

export interface SecurityRatingCardProps {
  rating: SecurityRating;
  showDetails?: boolean;
  theme?: 'light' | 'dark';
  onRecommendationClick?: (recommendation: string) => void;
}

export interface IntelligenceData {
  id: string;
  type: 'domain' | 'ip' | 'email' | 'hash' | 'url';
  indicator: string;
  threat_level: 'low' | 'medium' | 'high' | 'critical';
  confidence: number;
  first_seen: string;
  last_seen: string;
  tags: string[];
  sources: string[];
}

export interface NetworkGraphNode {
  id: string;
  label: string;
  type: 'domain' | 'ip' | 'email' | 'person' | 'organization';
  risk?: number;
  metadata?: Record<string, any>;
}

export interface NetworkGraphEdge {
  source: string;
  target: string;
  relationship: string;
  weight?: number;
  metadata?: Record<string, any>;
}

// Component prop types
export declare const SecurityRatingCard: React.FC<SecurityRatingCardProps>;
export declare const IntelligenceGrid: React.FC<IntelligenceGridProps>;
export declare const NetworkGraph: React.FC<NetworkGraphProps>;
export declare const RiskHeatmap: React.FC<RiskHeatmapProps>;
```

### Custom TypeScript Generation

```elixir
# Generate TypeScript definitions for specific components
{:ok, type_definitions} = PrismaticUiComponents.get_typescript_definitions("SecurityRatingCard")

# Generated .d.ts content includes:
# - Interface definitions for all props
# - Event handler type signatures
# - Generic type parameters for data structures
# - Utility type helpers
# - Component ref types for imperative API access
```

---

## Performance Optimization

### Bundle Optimization

```javascript
// Tree-shaking support - import only needed components
import { SecurityRatingCard } from '@prismatic/ui-components-react';
// Bundle size: ~12KB gzipped

// Full library import (not recommended for production)
import * as PrismaticComponents from '@prismatic/ui-components-react';
// Bundle size: ~89KB gzipped

// Lazy loading for large components
const NetworkGraph = React.lazy(() =>
  import('@prismatic/ui-components-react').then(module => ({
    default: module.NetworkGraph
  }))
);
```

### Virtual Scrolling

```javascript
// IntelligenceGrid with virtual scrolling for large datasets
<IntelligenceGrid
  data={largeDataset}  // 10,000+ rows
  virtualScroll={true}
  itemHeight={50}
  overscan={10}
  onRowsRendered={handleVisibleRowsChange}
/>

// Performance characteristics:
// - Renders only visible rows + overscan buffer
// - Smooth scrolling with 60fps
// - Memory usage constant regardless of dataset size
// - Initial render: <100ms for any dataset size
```

### Component-Level Optimizations

```javascript
// Memoized components for expensive calculations
const MemoizedNetworkGraph = React.memo(NetworkGraph, (prevProps, nextProps) => {
  return (
    prevProps.nodes.length === nextProps.nodes.length &&
    prevProps.edges.length === nextProps.edges.length &&
    JSON.stringify(prevProps.layout) === JSON.stringify(nextProps.layout)
  );
});

// Virtualized rendering for complex visualizations
const VirtualizedRiskHeatmap = ({ data, height, width }) => {
  const virtualizer = useVirtualizer({
    count: data.length,
    getScrollElement: () => containerRef.current,
    estimateSize: () => 30
  });

  return virtualizer.getVirtualItems().map(virtualRow => (
    <HeatmapRow key={virtualRow.index} data={data[virtualRow.index]} />
  ));
};
```

---

## Testing & Quality Assurance

### Component Testing

```javascript
// Jest + React Testing Library tests
import { render, screen, fireEvent } from '@testing-library/react';
import { SecurityRatingCard } from '../SecurityRatingCard';

describe('SecurityRatingCard', () => {
  const mockRating = {
    overall: 'A+',
    score: 95,
    categories: {
      authentication: 'A',
      encryption: 'A+',
      access_control: 'A-',
      data_protection: 'A'
    },
    recommendations: ['Enable MFA', 'Update encryption'],
    last_assessment: '2026-03-08T10:30:00Z'
  };

  test('displays security rating correctly', () => {
    render(<SecurityRatingCard rating={mockRating} />);

    expect(screen.getByText('A+')).toBeInTheDocument();
    expect(screen.getByText('95')).toBeInTheDocument();
  });

  test('handles recommendation clicks', () => {
    const handleClick = jest.fn();
    render(
      <SecurityRatingCard
        rating={mockRating}
        onRecommendationClick={handleClick}
      />
    );

    fireEvent.click(screen.getByText('Enable MFA'));
    expect(handleClick).toHaveBeenCalledWith('Enable MFA');
  });

  test('meets accessibility requirements', () => {
    render(<SecurityRatingCard rating={mockRating} />);

    expect(screen.getByRole('region')).toHaveAttribute('aria-label', 'Security Rating');
    expect(screen.getByText('A+')).toHaveAttribute('aria-label', 'Overall rating A plus');
  });
});
```

### Visual Regression Testing

```javascript
// Storybook + Chromatic visual testing
import { storiesOf } from '@storybook/react';
import { SecurityRatingCard } from './SecurityRatingCard';

storiesOf('Security/SecurityRatingCard', module)
  .add('Default', () => (
    <SecurityRatingCard rating={defaultRating} />
  ))
  .add('Dark Theme', () => (
    <div className="dark-theme">
      <SecurityRatingCard rating={defaultRating} theme="dark" />
    </div>
  ))
  .add('With Recommendations', () => (
    <SecurityRatingCard
      rating={ratingWithRecommendations}
      showDetails={true}
    />
  ))
  .add('Loading State', () => (
    <SecurityRatingCard rating={null} loading={true} />
  ));
```

---

## Configuration

### Component Library Configuration

```elixir
config :prismatic_ui_components,
  # Generation settings
  generation: %{
    output_directory: "priv/generated_components",
    frameworks: [:react, :vue, :web_components],
    typescript_enabled: true,
    storybook_enabled: true,
    test_files_enabled: true
  },

  # Component registry
  component_registry: %{
    security_components: [
      "SecurityRatingCard",
      "RiskMeter",
      "ComplianceScorecard"
    ],
    osint_components: [
      "IntelligenceGrid",
      "ThreatFeedList",
      "DomainAnalysisPanel"
    ],
    visualization_components: [
      "RiskHeatmap",
      "ThreatTimeline",
      "VulnerabilityChart"
    ],
    network_components: [
      "NetworkGraph",
      "EntityGraph",
      "RelationshipMap",
      "AttackPathVisualizer"
    ]
  },

  # Styling configuration
  styling: %{
    css_framework: :tailwind,  # or :bootstrap, :material
    theme_support: true,
    dark_mode: true,
    css_modules: true,
    styled_components_support: true
  },

  # Build optimization
  build: %{
    tree_shaking: true,
    code_splitting: true,
    minification: true,
    source_maps: true,
    bundle_analysis: true
  },

  # Package generation
  npm_packaging: %{
    registry: "https://registry.npmjs.org",
    scope: "@prismatic",
    license: "MIT",
    author: "Prismatic Platform Team",
    keywords: ["security", "osint", "intelligence", "visualization"]
  }
```

### Environment Variables

```bash
# Component generation
export PRISMATIC_UI_COMPONENTS_OUTPUT_DIR="./generated"
export PRISMATIC_UI_COMPONENTS_FRAMEWORKS="react,vue,web-components"
export PRISMATIC_UI_COMPONENTS_TYPESCRIPT=true

# Build configuration
export PRISMATIC_UI_COMPONENTS_MINIFY=true
export PRISMATIC_UI_COMPONENTS_SOURCE_MAPS=true
export PRISMATIC_UI_COMPONENTS_BUNDLE_ANALYZER=true

# NPM packaging
export NPM_REGISTRY="https://registry.npmjs.org"
export NPM_SCOPE="@prismatic"
export NPM_PUBLISH_TOKEN="npm_token_here"
```

---

## API Reference

### Main Library Functions

```elixir
# Generate complete component libraries
{:ok, paths} = PrismaticUiComponents.generate_all_libraries("/output/path")

# Generate framework-specific libraries
{:ok, react_path} = PrismaticUiComponents.generate_react_library("/output/path")
{:ok, vue_path} = PrismaticUiComponents.generate_vue_library("/output/path")
{:ok, web_path} = PrismaticUiComponents.generate_web_components("/output/path")

# Generate individual components
{:ok, file} = PrismaticUiComponents.generate_component("react", "SecurityRatingCard", "/output/path")
{:ok, file} = PrismaticUiComponents.generate_component("vue", "IntelligenceGrid", "/output/path")

# Component registry operations
components = PrismaticUiComponents.list_components()
{:ok, component} = PrismaticUiComponents.get_component("SecurityRatingCard")

# TypeScript support
{:ok, definitions} = PrismaticUiComponents.get_typescript_definitions("NetworkGraph")
{:ok, all_types} = PrismaticUiComponents.generate_all_typescript_definitions()

# NPM packaging
{:ok, packages} = PrismaticUiComponents.package_npm_libraries("/output/path")
{:ok, package_info} = PrismaticUiComponents.package_single_framework("react", "/output/path")

# Version and metadata
info = PrismaticUiComponents.version_info()
stats = PrismaticUiComponents.library_statistics()
```

---

## Links

| Category | Link | Description |
|----------|------|-------------|
| **Platform** | [Main CLAUDE.md](../../CLAUDE.md) | Platform overview and navigation |
| **Web Integration** | [Prismatic Web](../prismatic_web/CLAUDE.md) | Primary web application integration |
| **Component Docs** | [README](README.md) | Detailed component documentation |
| **Development** | [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development framework |

---

## Troubleshooting

### Common Issues

#### Component Generation Failures
```elixir
# Check component registry status
components = PrismaticUiComponents.list_components()
Logger.info("Available components: #{inspect(components)}")

# Validate output directory permissions
File.mkdir_p!("/output/path")
Logger.info("Output directory created successfully")

# Test individual component generation
case PrismaticUiComponents.generate_component("react", "SecurityRatingCard", "/tmp/test") do
  {:ok, file} -> Logger.info("Test generation successful: #{file}")
  {:error, reason} -> Logger.error("Generation failed: #{inspect(reason)}")
end
```

#### TypeScript Definition Issues
```elixir
# Regenerate TypeScript definitions
{:ok, _} = PrismaticUiComponents.generate_all_typescript_definitions()

# Validate specific component types
{:ok, types} = PrismaticUiComponents.get_typescript_definitions("SecurityRatingCard")
Logger.info("Generated types: #{types}")
```

#### NPM Package Build Issues
```elixir
# Check package configuration
package_config = PrismaticUiComponents.get_package_config()
Logger.info("Package config: #{inspect(package_config)}")

# Test package generation with verbose output
{:ok, result} = PrismaticUiComponents.package_npm_libraries("/output", [verbose: true])
```

---

**Built with precision. Designed for intelligence. Framework-agnostic excellence.**

**ARCHER SUPREME Mission: Prismatic UI Components v1.0 - Intelligence Dashboard Excellence**
*Version 1.0.0 | Framework Agnostic | Production Ready | 2026-03-08*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)