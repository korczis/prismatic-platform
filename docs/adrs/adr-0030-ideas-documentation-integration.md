# ADR-0030: IDEAS Documentation Integration in ExDocs

**Date:** 2024-12-20  
**Status:** Accepted  
**Context:** ExDocs Documentation Enhancement  

## Context

The Prismatic system has extensive IDEAS documentation in `docs/ideas/*.md` containing innovative concepts, feature proposals, and system architecture ideas. Currently, these IDEAS are not integrated into the ExDocs generated documentation, making them difficult to discover and access alongside other system documentation.

ADR-0020 established ExDocs integration patterns, and ADR-0029 implemented static documentation routes. The system already has a working pattern for integrating Architecture Decision Records (ADRs) into ExDocs through dynamic discovery and organization functions in `mix.exs`.

## Decision

We will integrate IDEAS documentation into ExDocs generation following the established ADR pattern:

### 1. ExDocs Integration Pattern
- Add `discover_ideas_files/0` function to dynamically find IDEAS files
- Update `discover_documentation_files/0` to include IDEAS files  
- Add IDEAS section to `organize_documentation_groups/0` with appropriate emoji and grouping
- Follow existing file discovery patterns: `Path.wildcard("docs/ideas/idea-*.md")`

### 2. Documentation Organization
- Create "💡 Ideas & Innovation" section in ExDocs navigation
- Sort IDEAS files alphabetically for consistent ordering
- Include both numbered ideas (`idea-0001-*.md`) and descriptive ideas
- Position IDEAS section logically in documentation hierarchy

### 3. Discovery Function Implementation
```elixir
defp discover_ideas_files do
  Path.wildcard("docs/ideas/idea-*.md")
  |> Enum.sort()
end
```

### 4. Integration Testing
- Add tests to verify IDEAS files are discovered correctly
- Test ExDocs generation includes IDEAS content
- Verify static documentation routes serve IDEAS files
- Add regression tests to prevent IDEAS removal

## Implementation

### File Discovery Enhancement
Following the established `discover_adr_files/0` pattern:
- Add `discover_ideas_files/0` function in `mix.exs`
- Update `discover_documentation_files/0` to include ideas files
- Maintain consistent sorting and filtering patterns

### Documentation Groups Organization
Add IDEAS section to `organize_documentation_groups/0`:
- Use "💡 Ideas & Innovation" as section title
- Position after ADRs but before Development & Tooling
- Maintain alphabetical sorting within section

### Static Serving Integration
IDEAS files will automatically be accessible via static routes due to:
- ADR-0029 implementation already serving `/docs/api/*`
- ExDocs generation including IDEAS in static output
- Phoenix static asset serving handling generated HTML files

## Technical Details

### File Pattern Matching
- Pattern: `docs/ideas/idea-*.md`
- Excludes: `docs/ideas/README.md` (follows ADR pattern)
- Sorting: Alphabetical by filename for consistency
- Output: Generated HTML files in `priv/static/docs/api/`

### Integration Points
1. **Discovery**: `discover_ideas_files/0` function
2. **Inclusion**: `discover_documentation_files/0` update  
3. **Organization**: `organize_documentation_groups/0` addition
4. **Serving**: Automatic via existing static routes (ADR-0029)

### Example IDEAS Files
Current IDEAS include:
- `idea-0001-comprehensive-flowbite-liveview-ui-architecture.md`
- `idea-0003-nabla-infinity-framework.md`
- `idea-0012-prismatic-trait-engine-comprehensive.md`
- `idea-0013-modalities-system-architecture.md`

## Consequences

### Positive
- IDEAS documentation discoverable alongside ADRs and other documentation
- Centralized access to innovation concepts and proposals
- Consistent documentation experience across all content types
- Better knowledge management for system evolution
- Easier reference linking between IDEAS and implementation

### Negative
- Additional files in ExDocs output increase build size
- More documentation to maintain and keep current
- Potential information overload in documentation browser
- Ideas may become outdated without proper lifecycle management

## Compliance

- **ADR-0001**: Core system instructions followed
- **ADR-0002**: Alpine workflow maintained
- **ADR-0020**: Extends ExDocs integration architecture
- **ADR-0028**: Includes mandatory regression testing
- **ADR-0029**: Builds upon static documentation serving

## Verification

1. Generate documentation: `mix docs`
2. Verify IDEAS files discovered: Check ExDocs includes `idea-*.html` files
3. Test static serving: Access `/docs/api/idea-0001-*.html`
4. Verify navigation: IDEAS section appears in ExDocs sidebar
5. Run integration tests: `mix test test/sig_web/integration/ideas_docs_test.exs`

## Related

- **ADR-0020**: ExDocs Integration and Documentation Browser
- **ADR-0029**: Static Documentation Route Implementation  
- **ADR-0011**: Ideas System Architecture
- **Mix.Tasks.Ideas**: Existing IDEAS management tooling

This ADR extends the documentation ecosystem to include IDEAS, providing comprehensive access to both architectural decisions and innovative concepts within the unified ExDocs interface.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
