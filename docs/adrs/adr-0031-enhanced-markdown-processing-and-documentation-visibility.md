# ADR-0031: Enhanced Markdown Processing and Documentation Visibility

**Date:** 2025-09-10  
**Status:** Proposed  
**Context:** Documentation Enhancement  
**Authors:** Kilo Code  
**Reviewers:** TBD  

## Context

The current documentation system has several limitations that reduce the visibility and quality of ADRs and IDEAs:

1. **Primitive markdown rendering**: Uses basic regex-based processing instead of proper markdown parsing
2. **Missing markdown dependency**: No Earmark or similar markdown processing library
3. **Inconsistent metadata formats**: Mix of YAML frontmatter (IDEAs) and simple headers (ADRs)  
4. **Limited document visibility**: Hardcoded limit shows only 5 ADRs out of referenced 30 ADRs
5. **Incomplete TOML frontmatter**: Referenced in requirements but not implemented consistently

### Current Implementation Issues

The [`AdrsLive`](lib/sig_web/live/adrs_live.ex:473) module uses a basic `render_markdown/1` function with regex patterns:

```elixir
defp render_markdown(content) do
  content
  |> String.replace(~r/^### (.+)$/m, "<h3>\\1</h3>")
  |> String.replace(~r/^## (.+)$/m, "<h2>\\1</h2>")
  # ... more basic regex patterns
end
```

This provides minimal markdown support without:
- Proper syntax highlighting
- Table rendering
- Link processing
- Code block formatting
- Extension support

## Decision

We will implement comprehensive markdown processing with proper TOML frontmatter standardization:

### 1. Add Earmark Dependency

Add `earmark` to [`mix.exs`](mix.exs:57) for proper markdown processing:
- CommonMark compliant rendering
- Syntax highlighting support  
- Extensible processing pipeline
- Better performance than regex-based approach

### 2. Standardize TOML Frontmatter

Migrate all documents to consistent TOML frontmatter format:

**Standard ADR Format:**
```toml
+++
title = "Title of ADR"  
date = "2025-09-10"
status = "proposed"
context = "Documentation Enhancement"
authors = ["Author Name"]
reviewers = ["TBD"]
tags = ["documentation", "markdown", "adr"]
related = ["adr-0029", "adr-0030"]
+++
```

**Standard IDEA Format:**
```toml
+++
title = "Title of IDEA"
date = "2025-09-10" 
status = "draft"
category = "feature"
priority = "high"
owner = "@username"
tags = ["feature", "idea"]
related = ["idea-0001", "adr-0010"]
+++
```

### 3. Enhanced Documentation Processing

Create unified markdown processing module [`Sig.Documentation.Processor`](lib/sig/documentation/processor.ex):
- TOML frontmatter parsing
- Earmark-based content rendering
- Metadata extraction and validation
- Cross-reference resolution
- Syntax highlighting integration

### 4. Remove Visibility Limitations

Update [`AdrsLive.load_adrs/0`](lib/sig_web/live/adrs_live.ex:88) to remove hardcoded 5-document limit and process all available ADRs and IDEAs.

### 5. Create Ideas Live Page

Implement [`IdeasLive`](lib/sig_web/live/ideas_live.ex) module following same patterns as [`AdrsLive`](lib/sig_web/live/adrs_live.ex) for IDEAS visibility.

## Implementation Plan

### Phase 1: Core Infrastructure (1 week)
- [ ] Add Earmark dependency to [`mix.exs`](mix.exs:57)
- [ ] Create [`Sig.Documentation.Processor`](lib/sig/documentation/processor.ex) module
- [ ] Implement TOML frontmatter parsing
- [ ] Add comprehensive tests for document processing

### Phase 2: Document Migration (1 week)  
- [ ] Migrate existing ADRs to TOML frontmatter
- [ ] Migrate existing IDEAs to TOML frontmatter
- [ ] Validate all document metadata consistency
- [ ] Update documentation templates

### Phase 3: LiveView Enhancement (1 week)
- [ ] Update [`AdrsLive`](lib/sig_web/live/adrs_live.ex) to use new processor
- [ ] Remove hardcoded document limits
- [ ] Create [`IdeasLive`](lib/sig_web/live/ideas_live.ex) module
- [ ] Add proper navigation between ADRs and IDEAs
- [ ] Implement enhanced search and filtering

### Phase 4: Integration and Testing (3 days)
- [ ] Update routing for new pages
- [ ] Test markdown rendering with complex documents
- [ ] Validate cross-references work properly
- [ ] Update navigation components

## Technical Details

### Earmark Integration

```elixir
# Add to mix.exs deps
{:earmark, "~> 1.4"}

# Usage in processor
defmodule Sig.Documentation.Processor do
  def render_markdown(content, opts \\ []) do
    content
    |> Earmark.as_html!(opts)
    |> Phoenix.HTML.raw()
  end
end
```

### TOML Frontmatter Processing

```elixir
defp parse_frontmatter(content) do
  case Regex.run(~r/^\+\+\+\n(.*?)\n\+\+\+\n(.*)$/s, content) do
    [_, toml_content, body] ->
      metadata = parse_toml_metadata(toml_content)
      {metadata, String.trim(body)}
    _ ->
      # Fallback to existing YAML parsing
      parse_yaml_frontmatter(content)
  end
end
```

### Document Discovery Enhancement

```elixir
defp load_all_documents(pattern) do
  Path.wildcard(pattern)
  # Remove hardcoded limits
  |> Enum.map(&process_document/1)
  |> Enum.reject(&is_nil/1)
  |> Enum.sort_by(& &1.date, {:desc, Date})
end
```

## Consequences

### Positive
- **Professional markdown rendering** with proper formatting, tables, code blocks
- **Consistent metadata format** across all document types using TOML  
- **Enhanced document discovery** showing all ADRs and IDEAs without limits
- **Better maintainability** with dedicated processing module
- **Improved user experience** with rich formatting and navigation
- **Future extensibility** for additional document types and rendering features

### Negative  
- **Additional dependency** on Earmark library
- **Migration overhead** for existing documents to new format
- **Temporary inconsistency** during migration period
- **Learning curve** for TOML frontmatter format vs current mixed formats

### Risks and Mitigations

1. **Risk**: Migration breaks existing document parsing
   **Mitigation**: Implement fallback parsing for legacy formats during transition

2. **Risk**: Performance impact from enhanced processing  
   **Mitigation**: Implement caching and lazy loading for large document sets

3. **Risk**: TOML parsing issues with complex metadata
   **Mitigation**: Comprehensive testing and validation of all document formats

## Compliance

- **ADR-0001**: Core system instructions followed
- **ADR-0002**: Alpine workflow maintained with incremental phases  
- **ADR-0006**: Aligns with documentation synchronization standards
- **ADR-0029**: Builds upon static documentation route foundation

## Validation Criteria

**Success Metrics:**
- All ADRs and IDEAs visible in web interface
- Consistent TOML frontmatter across all documents
- Rich markdown rendering with code highlighting and tables
- Cross-reference navigation between related documents
- Search functionality works across all document metadata and content

**Testing Requirements:**
- Comprehensive unit tests for document processor
- Integration tests for LiveView pages
- End-to-end tests for document navigation and search
- Performance tests for loading large document sets

## Related ADRs

- [ADR-0029: Static Documentation Route](./adr-0029-static-documentation-route.md) - Foundation for documentation serving
- [ADR-0030: Ideas Documentation Integration](./adr-0030-ideas-documentation-integration.md) - IDEAS system integration
- [ADR-0006: Documentation Synchronization](./adr-0006-documentation-synchronization-and-justfile-integration.md) - Documentation sync standards

---

**This ADR establishes the foundation for professional, consistent, and comprehensive documentation processing across the entire Prismatic Sig system.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
