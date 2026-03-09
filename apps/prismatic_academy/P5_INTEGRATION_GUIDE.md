# P5.js Creative Visualizations Integration Guide

**Version**: 1.0.0
**Created**: 2026-03-09
**Updated**: 2026-03-09

## Overview

This guide covers the comprehensive P5.js integration for Prismatic Academy that enhances the existing Chart.js and Alpine.js ecosystem with creative, interactive visualizations for learning and intelligence analysis.

### Key Features

- **4 Specialized P5.js Visualizations** for different Academy learning contexts
- **Seamless Integration** with existing Academy Alpine.js components
- **Real-time Data Binding** between LiveView, Alpine.js, and P5.js
- **Performance Optimization** with automatic quality adjustment
- **Mobile-Responsive** design with touch interaction support
- **No Conflicts** with existing Chart.js or Alpine.js systems

## Architecture

### Component Hierarchy

```
Academy P5.js Integration
├── Core Visualizations (academy_p5_visualizations.js)
│   ├── SignalSynthesisVisualization - OSINT signal correlation
│   ├── NetworkAnalysisVisualization - Threat hunting networks
│   ├── DataFlowVisualization - Learning process pipelines
│   └── LearningProgressVisualization - Knowledge particle system
├── Alpine.js Components (academy_p5_components.js)
│   ├── p5VisualizationManager - Global performance management
│   ├── p5VisualizationControls - Individual visualization controls
│   └── p5AcademyBridge - Integration bridge with Academy ecosystem
├── LiveView Hooks (hooks/academy_p5_hooks.js)
│   ├── AcademySignalSynthesisHook
│   ├── AcademyNetworkAnalysisHook
│   ├── AcademyDataFlowHook
│   ├── AcademyLearningProgressHook
│   ├── AcademyP5GenericHook
│   └── AcademyP5ManagerHook
└── Templates (templates/p5_visualization_examples.ex)
    ├── signal_synthesis_visualization/1
    ├── network_analysis_visualization/1
    ├── data_flow_visualization/1
    ├── learning_progress_visualization/1
    └── p5_visualization_manager/1
```

### Integration Points

1. **LiveView Events** → P5.js sketches for real-time updates
2. **Alpine.js Academy Store** → P5.js data propagation
3. **Existing Academy Components** → P5.js visualization coordination
4. **Chart.js Hooks** → Complementary visualization (no conflicts)
5. **Performance Monitoring** → Automatic quality optimization

## Quick Start

### 1. Basic Setup

Add P5.js visualization to any Academy LiveView page:

```elixir
# In your Academy LiveView module
use PrismaticAcademy.Templates.P5VisualizationExamples

def render(assigns) do
  ~H"""
  <.p5_visualization_manager>
    <.signal_synthesis_visualization
      topic_slug={@topic.slug}
      signals={@signals}
      conflicts={@conflicts} />

    <.learning_progress_visualization
      topic_slug={@topic.slug}
      progress_percentage={@progress}
      knowledge_points={@knowledge} />
  </.p5_visualization_manager>
  """
end
```

### 2. LiveView Event Handling

Connect P5.js visualizations to your LiveView logic:

```elixir
# Handle evidence recording for signal synthesis
def handle_event("evidence_recorded", evidence, socket) do
  # Update Academy store
  socket = assign(socket, evidence: evidence)

  # Push to P5.js visualization
  socket = push_event(socket, "evidence_recorded", evidence)

  {:noreply, socket}
end

# Handle signal selection from P5.js
def handle_event("signal_selected", %{"signal" => signal_id}, socket) do
  # Process signal selection logic
  updated_signals = update_signal_selection(socket.assigns.signals, signal_id)

  {:noreply, assign(socket, signals: updated_signals)}
end
```

### 3. Alpine.js Integration

P5.js automatically integrates with existing Academy Alpine.js components:

```html
<!-- Existing Academy components work seamlessly -->
<div x-data="signalMatrix">
  <!-- Signal matrix component triggers P5.js updates -->
</div>

<div x-data="confidenceTracker">
  <!-- Confidence changes propagate to P5.js particles -->
</div>

<!-- P5.js visualization with Alpine.js controls -->
<div x-data="p5VisualizationControls">
  <!-- Interactive control panel -->
</div>
```

## Visualizations

### 1. Signal Synthesis Visualization

**Purpose**: Interactive OSINT signal correlation with particle physics
**Use Case**: Academy topics involving conflicting intelligence signals
**Technology**: Force-directed particle simulation

**Features**:
- Signals represented as particles with confidence-based physics
- Conflict visualization through repulsion forces
- Real-time signal updates from Academy components
- Interactive signal selection and analysis
- Confidence field visualization

**Integration Example**:
```elixir
<.signal_synthesis_visualization
  topic_slug="osint-signal-synthesis"
  signals={[
    %{id: "whois", name: "WHOIS", confidence: 0.85, risk: "high"},
    %{id: "social", name: "Social Media", confidence: 0.70, risk: "low"}
  ]}
  conflicts={[
    %{signal1: "whois", signal2: "social", severity: "high"}
  ]} />
```

### 2. Network Analysis Visualization

**Purpose**: Interactive network topology for threat hunting
**Use Case**: Academy network analysis and threat hunting topics
**Technology**: Force-directed graph with zoom/pan controls

**Features**:
- Entities as nodes, relationships as edges
- Threat indicator overlays with pulse effects
- Camera controls (zoom, pan, reset)
- Node selection and relationship highlighting
- Real-time threat detection integration

**Integration Example**:
```elixir
<.network_analysis_visualization
  topic_slug="advanced-threat-hunting"
  nodes={[
    %{id: "attacker", type: "threat", label: "Threat Actor"},
    %{id: "victim", type: "target", label: "Target System"}
  ]}
  edges={[
    %{from: "attacker", to: "victim", type: "attacks"}
  ]} />
```

### 3. Data Flow Visualization

**Purpose**: Interactive pipeline visualization
**Use Case**: Academy learning process and data flow topics
**Technology**: Particle system with pipeline stages

**Features**:
- Learning stages as pipeline nodes
- Knowledge particles flowing between stages
- Real-time throughput and performance metrics
- Interactive stage control and monitoring
- Progress visualization with completion tracking

**Integration Example**:
```elixir
<.data_flow_visualization
  topic_slug="data-analysis-pipeline"
  stages={[
    %{id: "input", name: "Input", status: "active"},
    %{id: "process", name: "Process", status: "waiting"}
  ]}
  flow_active={true} />
```

### 4. Learning Progress Visualization

**Purpose**: Particle system for learning progress
**Use Case**: Academy progress tracking and knowledge visualization
**Technology**: Procedural particle effects with confidence fields

**Features**:
- Knowledge as floating particles with physics
- Confidence field affecting particle behavior
- Learning milestones with celebration effects
- Interactive knowledge bursts on user interaction
- Real-time progress updates from Academy progress tracking

**Integration Example**:
```elixir
<.learning_progress_visualization
  topic_slug="learning-progress"
  progress_percentage={75}
  knowledge_points={@knowledge_points}
  milestones={@completed_milestones} />
```

## Performance Optimization

### Automatic Quality Adjustment

The system automatically optimizes performance based on device capabilities:

```javascript
// Performance thresholds
- Frame rate < 30fps → Reduce quality, disable effects
- Memory > 100MB → Reduce particle count
- Frame rate > 55fps → Restore quality settings
```

### Manual Performance Controls

Users can manually adjust settings via Alpine.js controls:

```html
<!-- Global performance settings -->
<select x-model="globalSettings.quality">
  <option value="low">Low Quality</option>
  <option value="medium">Medium Quality</option>
  <option value="high">High Quality</option>
</select>

<!-- Individual visualization settings -->
<input type="range" min="25" max="100"
       x-model="settings.particleCount">
```

### Memory Management

- **Automatic cleanup** when LiveView components unmount
- **Instance tracking** with global registry
- **Performance monitoring** with frame rate and memory tracking
- **Graceful degradation** on resource-constrained devices

## Advanced Integration

### Custom P5.js Visualizations

Create new visualizations by extending the base hook system:

```javascript
// 1. Create visualization class
export const CustomVisualization = {
  mounted() {
    this.initP5Sketch();
  },

  initP5Sketch() {
    const sketch = (p) => {
      p.setup = () => {
        // Initialize your sketch
      };

      p.draw = () => {
        // Animation loop
      };
    };

    this.p5Instance = new p5(sketch);
  }
};

// 2. Create LiveView hook
export const CustomP5Hook = {
  async mounted() {
    await loadP5js();

    this.hookInstance = Object.create(CustomVisualization);
    this.hookInstance.el = this.el;
    this.hookInstance.mounted();
  }
};

// 3. Add to hooks registry
const Hooks = {
  // ... existing hooks
  CustomP5Hook
};
```

### Academy Data Integration

Connect P5.js visualizations to Academy data sources:

```javascript
// Listen for Academy store updates
this.$watch('$store.academy.evidence', (evidence) => {
  if (evidence) {
    this.propagateToVisualizations('evidence_updated', evidence);
  }
});

// Listen for confidence tracker updates
document.addEventListener('alpine:confidence-updated', (event) => {
  const data = event.detail;
  this.broadcastToP5('confidence_updated', data);
});
```

### Real-time Event Propagation

Bridge LiveView events to P5.js visualizations:

```elixir
# LiveView
def handle_info({:evidence_recorded, evidence}, socket) do
  socket = push_event(socket, "evidence_recorded", evidence)
  {:noreply, socket}
end
```

```javascript
// P5.js Hook
this.handleEvent('evidence_recorded', (evidence) => {
  this.addEvidencePoint(evidence);
});
```

## Responsive Design

### Mobile Optimization

- **Touch-friendly** controls with larger interaction areas
- **Simplified** visualizations on smaller screens
- **Performance** mode automatically enabled on mobile
- **Gesture** support for zoom/pan operations

### Adaptive Layout

```css
/* Responsive container */
.p5-visualization-container {
  height: 400px; /* Desktop */
}

@media (max-width: 768px) {
  .p5-visualization-container {
    height: 250px; /* Mobile */
  }

  .p5-controls-panel {
    position: static; /* Mobile controls below canvas */
    width: 100%;
  }
}
```

## Testing

### Unit Tests

P5.js visualizations include comprehensive test coverage:

```javascript
describe('Academy P5.js Visualizations', () => {
  test('Signal synthesis responds to evidence updates', () => {
    const visualization = new SignalSynthesisVisualization();
    const evidence = { confidence: 0.8, signal_id: 'test' };

    visualization.updateSignals(mockP5, evidence);

    expect(visualization.signals[0].confidence).toBe(0.8);
  });
});
```

### Integration Tests

```elixir
test "P5.js hooks integrate with LiveView events", %{conn: conn} do
  {:ok, view, _html} = live(conn, "/academy/topics/osint-signal-synthesis")

  # Simulate evidence recording
  evidence = %{confidence: 0.8, signal_id: "whois"}
  send(view.pid, {:evidence_recorded, evidence})

  # Verify P5.js event was pushed
  assert_push_event(view, "evidence_recorded", ^evidence)
end
```

## Troubleshooting

### Common Issues

#### P5.js Not Loading
```javascript
// Check browser console for CDN errors
// Fallback: Include P5.js locally
import p5 from 'p5'; // Local package
```

#### Performance Issues
```javascript
// Check frame rate monitoring
console.log('Current FPS:', this.getAverageFrameRate());

// Reduce quality settings
this.globalSettings.quality = 'low';
this.globalSettings.effects = false;
```

#### Alpine.js Integration Issues
```javascript
// Verify Academy store exists
if (Alpine.store('academy')) {
  // Store available
} else {
  console.error('Academy store not found');
}
```

#### LiveView Hook Errors
```elixir
# Verify hook is registered
const Hooks = {
  // ... must include P5.js hooks
  AcademySignalSynthesisHook,
  AcademyP5ManagerHook
};
```

### Debug Mode

Enable debug logging for P5.js integration:

```javascript
// Enable debug mode
window.ACADEMY_P5_DEBUG = true;

// Debug events
document.addEventListener('academy:debug', (event) => {
  console.log('Academy P5.js Debug:', event.detail);
});
```

## API Reference

### LiveView Hooks

| Hook | Purpose | Data Attributes |
|------|---------|----------------|
| `AcademySignalSynthesisHook` | Signal correlation visualization | `data-topic-slug` |
| `AcademyNetworkAnalysisHook` | Network topology visualization | `data-topic-slug` |
| `AcademyDataFlowHook` | Pipeline flow visualization | `data-topic-slug` |
| `AcademyLearningProgressHook` | Progress particle visualization | `data-topic-slug` |
| `AcademyP5GenericHook` | Generic P5.js loader | `data-p5-type` |
| `AcademyP5ManagerHook` | Global performance manager | None |

### Alpine.js Components

| Component | Purpose | Data Attributes |
|-----------|---------|----------------|
| `p5VisualizationManager` | Global performance management | None |
| `p5VisualizationControls` | Individual visualization controls | `data-visualization-id`, `data-visualization-type` |
| `p5AcademyBridge` | Academy ecosystem integration | `data-topic-slug` |

### Phoenix Components

| Component | Purpose | Required Attributes |
|-----------|---------|-------------------|
| `signal_synthesis_visualization/1` | Signal correlation template | `topic_slug` |
| `network_analysis_visualization/1` | Network topology template | `topic_slug` |
| `data_flow_visualization/1` | Pipeline flow template | `topic_slug` |
| `learning_progress_visualization/1` | Progress visualization template | `topic_slug` |
| `p5_visualization_manager/1` | Global manager template | None |

### Events

#### LiveView → P5.js

| Event | Purpose | Data |
|-------|---------|------|
| `evidence_recorded` | New evidence point | `%{confidence: float, signal_id: string}` |
| `signals_updated` | Signal data refresh | `%{signals: list}` |
| `progress_updated` | Learning progress change | `%{percentage: integer}` |
| `network_updated` | Network topology change | `%{nodes: list, edges: list}` |

#### P5.js → LiveView

| Event | Purpose | Data |
|-------|---------|------|
| `signal_selected` | User selected signal | `%{signal: string, confidence: float}` |
| `node_selected` | User selected network node | `%{node: string, type: string}` |
| `stage_selected` | User selected pipeline stage | `%{stage: string, status: string}` |

## Best Practices

### Performance

1. **Limit particle counts** based on device capabilities
2. **Use object pooling** for frequently created/destroyed particles
3. **Implement level-of-detail** for complex visualizations
4. **Monitor frame rate** and adjust quality automatically

### User Experience

1. **Provide intuitive controls** with Alpine.js integration
2. **Show loading states** during P5.js initialization
3. **Handle touch interactions** for mobile devices
4. **Maintain visual consistency** with Academy design system

### Integration

1. **Respect existing Academy components** and data flows
2. **Use Academy color schemes** and design tokens
3. **Integrate with Academy progress tracking** systems
4. **Maintain backwards compatibility** with Chart.js visualizations

## Future Enhancements

### Planned Features

- **3D visualizations** with three.js integration
- **VR/AR support** for immersive learning experiences
- **AI-generated** visualizations based on learning content
- **Collaborative** multi-user visualization sessions
- **Export capabilities** for visualization recordings
- **Advanced physics** simulations for complex scenarios

### Extension Points

- **Custom particle systems** for domain-specific visualizations
- **Shader support** for advanced visual effects
- **Audio integration** for multi-sensory learning
- **Machine learning** integration for adaptive visualizations

---

**Built with precision. Enhanced for learning. Ready for creativity.**

*Version 1.0.0 | P5.js Integration | Academy Enhancement | 2026-03-09*