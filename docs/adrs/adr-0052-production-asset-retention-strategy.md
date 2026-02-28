# ADR-0052: Production Asset Retention Strategy for Development Artifacts

## Status

**ACCEPTED** - Implementation Required

**Date:** 2025-01-13

## Context

The current production deployment process optimizes for minimal container size and performance by excluding development artifacts like documentation, test coverage reports, and development tools. However, this creates operational challenges:

1. **Observability Gap**: Critical system documentation and test reports are unavailable in production environments
2. **Debugging Difficulty**: Development artifacts that aid in troubleshooting are stripped from production containers
3. **Compliance Requirements**: Audit trails and documentation may need to be accessible in production systems
4. **Operational Transparency**: Teams need access to current system documentation and test coverage in production

The user has specifically requested: "keep docs, tests, etc output assets event in docker image, in prod environment, so it can be accessed as static assets."

## Decision

We will implement a comprehensive production asset retention strategy that preserves critical development artifacts while maintaining production security and performance:

### 1. Asset Categories for Retention

#### **Tier 1: Essential Operational Assets** (Always Retained)
- System documentation (`doc/`)
- ADR reports (`priv/static/adr-report/`)
- API documentation (`priv/static/swagger/`)
- Health check and monitoring dashboards
- Test coverage reports (`priv/static/test-results/`)

#### **Tier 2: Development Support Assets** (Configurable Retention)
- Mix task documentation and help text
- Provider validation reports (`priv/static/osint-validation/`)
- Performance benchmarks and metrics
- System architecture diagrams

#### **Tier 3: Debug Assets** (Environment-Controlled)
- Detailed test output and logs
- Source code documentation with examples
- Development workflow documentation
- Interactive system browser data

### 2. Implementation Strategy

#### **Docker Multi-Stage Build Enhancement**

```dockerfile
# Production stage with asset retention
FROM base AS production
COPY --from=app-builder /app/_build/prod/rel/sig ./
COPY --from=assets-builder /app/priv/static ./priv/static

# Retain documentation and reports
COPY --from=app-builder /app/doc ./doc
COPY --from=app-builder /app/priv/static/test-results ./priv/static/test-results
COPY --from=app-builder /app/priv/static/adr-report ./priv/static/adr-report

# Environment-controlled asset inclusion
ARG RETAIN_DEBUG_ASSETS=false
RUN if [ "$RETAIN_DEBUG_ASSETS" = "true" ]; then \
    mkdir -p ./priv/static/debug && \
    cp -r /app/priv/static/debug/* ./priv/static/debug/ 2>/dev/null || true; \
fi
```

#### **Static Asset Routing**

```elixir
# In router.ex - Production asset serving
scope "/", SigWeb do
  pipe_through :browser

  # Always available in production
  get "/docs/*path", StaticAssetController, :serve_docs
  get "/adr-report/*path", StaticAssetController, :serve_adr_report
  get "/test-results/*path", StaticAssetController, :serve_test_results
  get "/api-docs/*path", StaticAssetController, :serve_api_docs
end

# Environment-controlled access
if Application.compile_env(:sig, :serve_debug_assets, false) do
  scope "/debug", SigWeb do
    pipe_through [:browser, :require_admin]

    get "/system/*path", StaticAssetController, :serve_debug_assets
  end
end
```

#### **Asset Generation Pipeline**

```elixir
# Enhanced mix task for production asset preparation
defmodule Mix.Tasks.Assets.PrepareProduction do
  def run(_args) do
    # Generate essential documentation
    Mix.Task.run("docs", ["--output", "doc"])
    Mix.Task.run("adr.generate_report", ["--output", "priv/static/adr-report"])
    Mix.Task.run("test.ui_coverage", ["--output", "priv/static/test-results"])
    Mix.Task.run("osint.validate_providers", ["--report", "priv/static/osint-validation"])

    # Generate API documentation
    Mix.Task.run("openapi.generate", ["--output", "priv/static/swagger"])

    # System health documentation
    generate_system_health_dashboard()
  end
end
```

### 3. Security and Performance Considerations

#### **Access Control**
- Public access: System documentation, ADRs, test coverage
- Admin access: Debug assets, detailed system internals
- API key access: Programmatic access to reports

#### **Performance Optimization**
- Asset compression for large documentation files
- CDN-friendly caching headers
- Lazy loading for heavy debug assets
- Size limits and cleanup policies

#### **Security Measures**
- No source code exposure in production assets
- Sanitized test data without sensitive information
- Audit logging for debug asset access
- Regular cleanup of temporary debug artifacts

### 4. Configuration Management

#### **Environment Variables**

```bash
# Production asset control
RETAIN_DOCS=true
RETAIN_TEST_REPORTS=true
RETAIN_ADR_REPORTS=true
RETAIN_DEBUG_ASSETS=false

# Access control
ENABLE_DEBUG_ASSETS=false
REQUIRE_ADMIN_FOR_DEBUG=true
```

#### **Build-Time Configuration**

```elixir
# config/prod.exs
config :sig, :asset_retention,
  docs: true,
  test_reports: true,
  adr_reports: true,
  debug_assets: System.get_env("RETAIN_DEBUG_ASSETS") == "true"

config :sig, :static_assets,
  serve_docs: true,
  serve_reports: true,
  require_auth: [:debug_assets]
```

### 5. Integration with Existing Systems

#### **Mix Tasks Enhancement**
- `mix assets.prepare_production` - Generate all production assets
- `mix docs.validate_production` - Ensure asset completeness
- `mix adr.generate_production_report` - Production-ready ADR reports

#### **CI/CD Integration**
```yaml
# GitHub Actions workflow addition
- name: Prepare Production Assets
  run: |
    mix assets.prepare_production
    mix docs.validate_production

- name: Build with Asset Retention
  run: |
    docker build --build-arg RETAIN_DEBUG_ASSETS=false \
                 --build-arg PRODUCTION_ASSETS=true \
                 -t $IMAGE_NAME .
```

#### **Monitoring and Health Checks**
```elixir
# Health check for asset availability
defmodule SigWeb.HealthController do
  def assets_health(conn, _params) do
    asset_status = %{
      docs_available: File.exists?("doc/index.html"),
      adr_reports_available: File.exists?("priv/static/adr-report/index.html"),
      test_results_available: File.exists?("priv/static/test-results/index.html"),
      api_docs_available: File.exists?("priv/static/swagger/index.html")
    }

    all_available = Enum.all?(Map.values(asset_status))
    status = if all_available, do: "healthy", else: "degraded"

    conn
    |> put_status(if all_available, do: 200, else: 503)
    |> json(%{status: status, assets: asset_status})
  end
end
```

## Consequences

### **Positive**
- ✅ Enhanced operational transparency and debugging capabilities
- ✅ Improved compliance and audit trail in production
- ✅ Better integration between development and production environments
- ✅ Maintained system documentation accessibility
- ✅ Configurable asset retention for different deployment scenarios

### **Negative**
- ⚠️ Slightly increased container size (estimated 10-50MB depending on assets)
- ⚠️ Additional complexity in build and deployment processes
- ⚠️ Potential security considerations for debug assets
- ⚠️ Need for asset management and cleanup policies

### **Risks and Mitigations**

| Risk | Mitigation |
|------|------------|
| Container size bloat | Tiered asset strategy with compression |
| Security exposure | Access control and asset sanitization |
| Build complexity | Automated asset preparation tasks |
| Performance impact | CDN caching and lazy loading |

## Implementation Plan

### **Phase 1: Core Asset Retention** (Week 1)
- Implement Tier 1 assets (docs, ADRs, test reports)
- Update Dockerfile with multi-stage asset retention
- Add static asset serving routes

### **Phase 2: Enhanced Asset Management** (Week 2)
- Implement configurable asset retention
- Add access control for debug assets
- Create asset health monitoring

### **Phase 3: CI/CD Integration** (Week 3)
- Update deployment pipelines
- Add asset validation checks
- Implement cleanup policies

### **Phase 4: Monitoring and Optimization** (Week 4)
- Add asset usage metrics
- Optimize asset serving performance
- Document operational procedures

## Related ADRs

- **ADR-0001**: Core System Instructions - Asset management aligns with system transparency
- **ADR-0002**: Alpine-Climbing Methodology - Incremental asset retention implementation
- **ADR-0025**: Single Source of Truth - Documentation consistency across environments
- **ADR-0050**: Comprehensive OSINT System - Integration with OSINT documentation assets

## References

- [Phoenix Static Asset Serving](https://hexdocs.pm/phoenix/Phoenix.Endpoint.html#module-static-assets)
- [Docker Multi-Stage Builds](https://docs.docker.com/develop/dev-best-practices/dockerfile_best-practices/#use-multi-stage-builds)
- [Fly.io Production Best Practices](https://fly.io/docs/reference/builders/)
- [ExDoc Production Documentation](https://hexdocs.pm/ex_doc/)

---

**Keywords:** production assets, documentation retention, static serving, development artifacts, operational transparency, Docker optimization

**Impact:** Medium - Enhances operational capabilities while maintaining production performance

**Implementation Effort:** Medium - Requires Docker, routing, and CI/CD updates

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
