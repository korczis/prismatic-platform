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

The Prismatic Platform uses Mermaid.js extensively in its documentation, CLAUDE.md files, and promotional site to visualize [supervision tree](@/glossary/supervision-tree.md)s, data flow architectures, agent interaction patterns, and deployment topologies. By defining diagrams as text, they can be version-controlled alongside code in [Git](@/technologies/git.md) and automatically rendered on the platform's web interfaces. When a supervision tree changes, the corresponding Mermaid diagram in the app's CLAUDE.md is updated in the same commit.

Mermaid's support for multiple diagram types -- flowcharts, sequence diagrams, class diagrams, state diagrams, Gantt charts, and git graphs -- covers all the visualization needs of the platform's comprehensive documentation system spanning 90 applications and 404 agents.

## Key Features

- **Text-Based**: Define diagrams using intuitive markdown-like syntax that diffs cleanly in version control
- **Multiple Types**: Flowchart, sequence, class, state, ER, Gantt, pie, mindmap, timeline, and git graph
- **Theming**: Dark and light themes with customizable styles, matching the platform's dark-mode-first design
- **Auto-Layout**: Automatic node positioning with the Dagre layout engine, no manual coordinate placement
- **Interactive**: Click events and link support for navigable diagrams that link to platform documentation
- **SSR Support**: Server-side rendering capability for static site generation with [Zola](@/technologies/zola.md)
- **Security**: Strict security level prevents script injection through diagram definitions

## Platform Integration

Mermaid.js renders architecture and data flow diagrams throughout the platform's documentation and dashboards.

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
    D --> I[prismatic_storage_meilisearch]
    I --> J[(Meilisearch)]
```

Sequence diagrams document the interaction flow for complex operations like the [EASM](@/glossary/easm.md) [security rating](@/glossary/security-rating.md) pipeline:

```markdown
sequenceDiagram
    participant C as Client
    participant W as PrismaticWeb
    participant P as Perimeter
    participant S as Scanner
    participant DB as PostgreSQL

    C->>W: Request security rating
    W->>P: assess(domain)
    P->>S: scan_ssl(domain)
    P->>S: scan_headers(domain)
    P->>S: scan_dns(domain)
    S-->>P: scan results
    P->>P: calculate_rating()
    P->>DB: store_assessment()
    P-->>W: {:ok, rating}
    W-->>C: Rating dashboard
```

## Configuration

Mermaid is initialized after page load with theme detection to match the platform's dark mode setting. The `strict` security level prevents any embedded scripts from executing within diagram definitions.

```javascript
// Mermaid initialization in Prismatic base template
document.addEventListener('DOMContentLoaded', function() {
    mermaid.initialize({
        startOnLoad: false,
        theme: 'dark',
        securityLevel: 'strict',
        flowchart: { curve: 'basis', padding: 15 },
        sequence: { actorMargin: 50, messageMargin: 40 }
    });
    mermaid.run();
});
```

For [LiveView](@/glossary/liveview.md) pages where the DOM is dynamically updated, Mermaid is re-run via a [Phoenix](@/glossary/phoenix.md) hook to render diagrams inserted after the initial page load.

## Best Practices

- **Use `graph TD` for architecture** -- top-down layout matches how developers think about supervision trees
- **Use `sequenceDiagram` for workflows** -- sequence diagrams clearly show the order of operations across services
- **Keep diagrams focused** -- one diagram per concept; do not combine unrelated flows into a single diagram
- **Version diagrams with code** -- when a module's structure changes, update its Mermaid diagram in the same commit
- **Use strict security level** -- always set `securityLevel: 'strict'` to prevent diagram-based injection

## Related Technologies

- [Chart.js](@/technologies/chartjs.md) - Quantitative data visualization for [metrics](@/glossary/metrics.md) and analytics
- [Three.js](@/technologies/threejs.md) - 3D visualization for network topology views
- [Zola](@/technologies/zola.md) - Static site generator that renders pages containing Mermaid diagrams

## Related Apps

- Documentation across all 90 Prismatic Platform applications
- [prismatic_web](@/apps/prismatic-web.md) - LiveView dashboards with embedded Mermaid diagrams
