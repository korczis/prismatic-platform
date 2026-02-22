# ADR-0029: Static Documentation Route Implementation

**Date:** 2024-12-20  
**Status:** Accepted  
**Context:** ExDocs Integration Enhancement  

## Context

The Prismatic system has comprehensive ExDocs configuration (ADR-0020) and extensive documentation available, but generated API documentation is not accessible through a static route. Users need direct access to generated ExDocs via the web interface with clear navigation from the top bar.

## Decision

We will implement static serving of generated ExDocs through Phoenix static assets:

### 1. Static Route Configuration
- Configure Phoenix to serve ExDocs from `priv/static/docs/api`
- Add static route `/docs/api` that serves generated HTML documentation
- Ensure proper MIME types and caching headers for documentation assets

### 2. Navigation Integration
- Add "API Documentation" link to the Tools menu in top navigation
- Ensure link is prominently displayed and accessible
- Update mobile navigation to include documentation access

### 3. Documentation Generation
- Ensure `mix docs` generates files to correct static directory
- Add documentation generation to build pipeline if not present
- Verify generated docs are properly structured for static serving

### 4. Testing
- Add integration tests for static documentation route
- Test navigation links and accessibility
- Verify documentation renders correctly through static route

## Implementation

### Static Asset Configuration
Phoenix already serves static assets from `priv/static/`. ExDocs configuration in `mix.exs` outputs to `priv/static/docs/api`, making documentation automatically available at `/docs/api`.

### Navigation Update
The `top_nav` component in `SigWeb.Components.Navigation` already includes an "API Documentation" entry in the Tools menu, but the route needs verification.

### Route Verification
Current router.ex includes static asset serving via Phoenix defaults. No additional route configuration needed as static assets are automatically served.

### Testing Strategy
- Integration tests for `/docs/api` route accessibility
- Tests for navigation link functionality
- Verification that generated docs load correctly

## Technical Details

### Static File Structure
```
priv/static/docs/api/
├── index.html           # Main documentation page
├── assets/              # CSS, JS, images
├── modules/             # Module documentation
└── search.html          # Search functionality
```

### Mix Task Integration
Documentation generation integrated with:
- `mix docs` - Generate documentation
- `mix assets.deploy` - Include docs in deployment assets
- CI pipeline for automated doc generation

## Consequences

### Positive
- Direct access to generated API documentation
- Seamless integration with existing navigation
- No additional server overhead (static serving)
- Consistent with Phoenix conventions
- Better developer experience

### Negative
- Documentation must be regenerated for updates
- Static assets increase build size
- No real-time documentation updates
- Dependency on ExDocs generation process

## Compliance

- **ADR-0001**: Core system instructions followed
- **ADR-0002**: Alpine workflow maintained  
- **ADR-0020**: Builds upon existing ExDocs integration
- **ADR-0028**: Includes mandatory regression testing

## Verification

1. Generate documentation: `mix docs`
2. Verify static files exist: `ls -la priv/static/docs/api/`
3. Access documentation: Navigate to `/docs/api`
4. Test navigation: Click "API Documentation" in Tools menu
5. Run integration tests: `mix test test/sig_web/integration/`

## Related

- **ADR-0020**: ExDocs Integration and Documentation Browser
- **ADR-0016**: Prismatic UI Architecture
- **ADR-0006**: Documentation Synchronization

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
