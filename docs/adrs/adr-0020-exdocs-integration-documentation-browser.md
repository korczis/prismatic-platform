# ADR-0020: ExDocs Integration and Documentation Browser

**Date:** 2024-01-09  
**Status:** Accepted  
**Context:** Prismatic UI Architecture Enhancement  

## Context

The Prismatic system needs comprehensive documentation accessibility directly within the web interface. Currently, documentation exists as markdown files, but there's no integrated way to browse generated ExDocs or navigate through ADRs, ideas, and requirements systematically.

## Decision

We will integrate ExDocs generation and browsing directly into the Prismatic web interface:

### 1. ExDocs Integration
- Generate ExDocs as static assets during build
- Serve ExDocs through Phoenix static assets at `/docs/api`
- Add ExDocs link to navigation menu
- Configure ExDocs generation in mix tasks

### 2. Documentation Browser
- Create LiveView-based browsers for:
  - ADRs (Architecture Decision Records) at `/adrs`
  - Ideas at `/ideas` 
  - Requirements at `/requirements`
- Implement search and filtering capabilities
- Add cross-references between documents

### 3. Navigation Integration
- Add "Documentation" dropdown in top navigation
- Include quick access to API docs, ADRs, Ideas, Requirements
- Integrate with dashboard for documentation metrics

## Implementation

### ExDocs Configuration
```elixir
# mix.exs
def docs do
  [
    name: "Prismatic Sig",
    source_url: "https://gitlab.com/korczis/sig",
    homepage_url: "https://gitlab.com/korczis/sig",
    output: "priv/static/docs/api",
    main: "Sig"
  ]
end
```

### Static Asset Serving
- Configure Phoenix to serve generated docs
- Add route for docs serving
- Include docs generation in build pipeline

### LiveView Browsers
- Create `DocsLive` for ADR/Ideas/Requirements browsing
- Implement document parsing and rendering
- Add search and navigation capabilities

## Consequences

### Positive
- Centralized documentation access
- Better developer experience
- Integrated documentation workflow
- Real-time doc updates

### Negative
- Additional build complexity
- Storage requirements for generated docs
- Maintenance of documentation infrastructure

## Compliance

- **ADR-0001**: Core system instructions followed
- **ADR-0002**: Alpine workflow maintained
- **ADR-0016**: UI architecture extended appropriately

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
