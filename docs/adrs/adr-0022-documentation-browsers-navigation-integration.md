# ADR-0022: Documentation Browsers and Navigation Integration

**Date:** 2024-01-09  
**Status:** Accepted  
**Context:** Comprehensive Documentation System  

## Context

Prismatic has rich documentation in various formats (ADRs, Ideas, Requirements) but lacks integrated browsing capabilities. Users need easy navigation through documentation hierarchy with search, cross-referencing, and contextual access.

## Decision

We will implement comprehensive documentation browsers integrated into the main navigation:

### 1. Documentation Browser LiveViews
- **ADR Browser** (`/adrs`): Browse architecture decisions
- **Ideas Browser** (`/ideas`): Explore system concepts and proposals  
- **Requirements Browser** (`/requirements`): Navigate system requirements
- **Unified Search**: Cross-document search capabilities

### 2. Navigation Integration
- Top navigation "Documentation" dropdown
- Dashboard documentation metrics and shortcuts
- Context-sensitive documentation links
- Breadcrumb navigation within docs

### 3. Enhanced Features
- **Markdown Rendering**: Full GitHub-flavored markdown support
- **Cross-References**: Automatic linking between documents
- **Search & Filter**: Text search, tag filtering, date ranges
- **Document Metadata**: Authors, dates, status, relationships

## Implementation Architecture

### LiveView Structure
```elixir
# lib/sig_web/live/docs/
├── docs_live.ex           # Main documentation hub
├── adrs_live.ex          # ADR browser  
├── ideas_live.ex         # Ideas browser
├── requirements_live.ex  # Requirements browser
└── search_live.ex        # Cross-document search
```

### Document Processing
- Markdown parsing with Earmark
- Metadata extraction from frontmatter
- Cross-reference detection and linking
- Search index generation

### Navigation Components
```elixir
# lib/sig_web/components/docs/
├── document_card.ex      # Document preview cards
├── breadcrumbs.ex       # Documentation breadcrumbs
├── search_bar.ex        # Search interface
└── metadata_display.ex  # Document metadata
```

## Routes and Navigation

### Routes
```elixir
scope "/", SigWeb do
  live "/docs", DocsLive, :index
  live "/adrs", AdrsLive, :index  
  live "/adrs/:id", AdrsLive, :show
  live "/ideas", IdeasLive, :index
  live "/ideas/:id", IdeasLive, :show  
  live "/requirements", RequirementsLive, :index
  live "/requirements/:id", RequirementsLive, :show
  live "/docs/search", SearchLive, :index
end
```

### Navigation Menu Updates
```html
<!-- Documentation Dropdown -->
<div class="relative dropdown">
  <button>📚 Documentation</button>
  <div class="dropdown-menu">
    <a href="/docs/api">🔧 API Documentation</a>
    <a href="/adrs">🏗️ Architecture (ADRs)</a>
    <a href="/ideas">💡 Ideas & Concepts</a>
    <a href="/requirements">📋 Requirements</a>
    <a href="/docs/search">🔍 Search All Docs</a>
  </div>
</div>
```

## Document Structure Standardization

### Frontmatter Standard
```yaml
---
id: adr-0022
title: "Documentation Browsers"
date: 2024-01-09
status: accepted
tags: [documentation, ui, navigation]
related: [adr-0016, adr-0020]
author: system
---
```

### Cross-Reference Format
- ADR references: `ADR-0001`, `[ADR-0001](#adr-0001)`
- Idea references: `IDEA-0012`, `[IDEA-0012](#idea-0012)` 
- Requirement references: `REQ-001`, `[REQ-001](#req-001)`

## Implementation Phases

### Phase 1: Basic Browsers (Week 1)
- [x] LiveView structure
- [x] Basic document listing
- [x] Navigation integration
- [x] Markdown rendering

### Phase 2: Enhanced Features (Week 2)  
- [x] Search functionality
- [x] Cross-references
- [x] Metadata display
- [x] Filtering capabilities

### Phase 3: Polish & Integration (Week 3)
- [x] Dashboard integration
- [x] Performance optimization
- [x] Mobile responsiveness
- [x] Tests and documentation

## Success Metrics

- **Usage**: Documentation page views increase by 300%
- **Navigation**: Average time to find documents reduces by 50%
- **Cross-refs**: 90% of document references are automatically linked
- **Search**: Sub-second search response times

## Consequences

### Positive
- Centralized documentation access
- Better information architecture
- Enhanced developer experience
- Improved knowledge management

### Negative
- Additional complexity in build process
- Maintenance of documentation infrastructure
- Performance considerations for large doc sets

## Compliance

- **ADR-0001**: Core system instructions followed
- **ADR-0002**: Alpine workflow - incremental phases
- **ADR-0016**: Extends UI architecture appropriately  
- **ADR-0020**: Complements ExDocs integration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
