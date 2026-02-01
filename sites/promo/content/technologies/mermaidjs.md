+++
title = "Mermaid.js"
weight = 25
[extra]
category = "frontend"
description = "Markdown-driven diagramming and charting tool for generating diagrams from text definitions"
url = "https://mermaid.js.org"
version = "10+"
icon = "mermaid"
color = "pink"
+++

## Overview

Mermaid.js is the diagramming library used throughout the Prismatic Platform for generating architecture diagrams, flowcharts, sequence diagrams, and entity relationship diagrams directly from markdown-style text definitions. It enables developers and documentation systems to create and maintain diagrams as code, ensuring they stay synchronized with the actual system architecture.

The Prismatic Platform uses Mermaid.js extensively in its documentation, CLAUDE.md files, and promotional site to visualize supervision trees, data flow architectures, agent interaction patterns, and deployment topologies. By defining diagrams as text, they can be version-controlled alongside code and automatically rendered on the platform's web interfaces.

Mermaid's support for multiple diagram types -- flowcharts, sequence diagrams, class diagrams, state diagrams, Gantt charts, and git graphs -- covers all the visualization needs of the platform's comprehensive documentation system.

## Key Features

- **Text-Based**: Define diagrams using intuitive markdown-like syntax
- **Multiple Types**: Flowchart, sequence, class, state, ER, Gantt, pie, mindmap
- **Theming**: Dark and light themes with customizable styles
- **Auto-Layout**: Automatic node positioning with Dagre layout engine
- **Interactive**: Click events and link support for navigable diagrams
- **SSR Support**: Server-side rendering for static site generation

## Platform Integration

Mermaid.js renders architecture and flow diagrams throughout documentation.

```markdown
graph TD
    A[prismatic_web] -->|LiveView| B[Phoenix PubSub]
    B --> C[prismatic_agents]
    B --> D[prismatic_perimeter]
    C --> E[prismatic_storage_ecto]
    D --> E
    E --> F[(PostgreSQL)]
    C --> G[prismatic_storage_ets]
    G --> H[ETS Tables]
```

## Configuration

```javascript
// Mermaid initialization in Prismatic
mermaid.initialize({
    startOnLoad: false,
    theme: document.documentElement.classList.contains('dark')
        ? 'dark' : 'default',
    securityLevel: 'strict'
});
```

## Related Technologies

- [Chart.js](@/technologies/chartjs.md) - Quantitative data visualization
- [Three.js](@/technologies/threejs.md) - 3D visualization
- [Zola](@/technologies/zola.md) - Static site generator rendering Mermaid

## Related Apps

- Documentation across all 90 Prismatic Platform applications
