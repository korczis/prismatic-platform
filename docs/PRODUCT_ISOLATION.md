# Product Isolation Framework

## Executive Summary

The Product Isolation Framework enables independent development, testing, and deployment of individual products within the Prismatic Platform umbrella application. It ensures complete isolation between products, preventing resource conflicts, API contamination, and accidental cross-product dependencies.

**Key Achievement**: Products can be developed in complete isolation on separate ports with separate OpenAPI specs, while maintaining the ability to run the full platform when needed.

## Why Product-Specific Commands are Required

### The Problem

Running `mix phx.server` in an umbrella application starts **ALL** applications simultaneously within the same BEAM VM:
- All configured endpoints activate on their respective ports
- All API routes are loaded into memory
- All background processes start competing for resources
- Product-specific configurations may conflict
- Testing becomes difficult due to potential cross-contamination

### The Consequences

1. **API Contamination Risk**: Without proper gating, endpoints from different products could interfere
2. **Resource Conflicts**: Multiple products compete for database connections, cache, queues
3. **Testing Complexity**: Harder to isolate issues to specific products
4. **Performance Overhead**: Unnecessary applications consume memory and CPU
5. **Configuration Complexity**: Managing multiple product configurations simultaneously

### The Solution

**Use product-specific commands for isolation**. These commands leverage the ProductGate framework to ensure only the target product's applications start:

```bash
# For Perimeter development (port 4001)
mix perimeter.server

# For AI Drift development (port 4003)
mix ai_drift.server

# For full platform (all products together)
mix phx.server  # Use only when you need everything
```

## Official Commands for Each Product

### Prismatic Perimeter (External Attack Surface Management)

```bash
# Start development server
mix perimeter.server

# Endpoints available
http://localhost:4001/perimeter         # Main dashboard
http://localhost:4001/api/perimeter/    # REST API
http://localhost:4001/api/perimeter/swagger  # Swagger UI
http://localhost:4001/api/perimeter/openapi.json  # OpenAPI spec

# Environment automatically set
PRISMATIC_PRODUCT=perimeter
PORT=4001
```

**What runs**: Applications specified in ProductConfig for `:perimeter`
**What's blocked**: Other product endpoints have `server: false` in product mode

### AI Drift (AI Model Drift Detection)

```bash
# Start development server
mix ai_drift.server

# Note: AI Drift web endpoints are not yet fully implemented
# The task will display current isolation status

# Environment automatically set
PRISMATIC_PRODUCT=ai_drift
PORT=4003
```

**What runs**: Applications specified in ProductConfig for `:ai_drift`
**What's blocked**: Other products via ProductGate

### Full Platform (Integration Only)

```bash
# Start everything (ONLY for integration testing)
mix phx.server

# All endpoints on their configured ports
http://localhost:4000/               # Main dashboard (if configured)
http://localhost:4001/perimeter      # Perimeter (if configured)
http://localhost:4002/sparkline      # Sparkline (if configured)
http://localhost:4003/ai_drift       # AI Drift (when implemented)
```

**What runs**: ALL umbrella applications
**Use case**: Integration testing, production simulation

## Architecture

### Core Components

```elixir
# 1. Product Configuration (apps/prismatic_kernel/lib/prismatic_kernel/product_config.ex)
defmodule PrismaticKernel.ProductConfig do
  # Central product registry and configuration
  def current_product() # Reads PRISMATIC_PRODUCT env
  def get_product_config(product) # Returns product config
  def app_enabled?(app) # Determines if app should start
end

# 2. Product Gate (apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex)
defmodule PrismaticKernel.ProductGate do
  # Runtime isolation enforcement
  def should_start?(app_name) # Returns boolean for app startup
  def current_product() # Gets active product
  def get_product_port() # Gets port for product
end
```

### Application Integration

Each application integrates the framework in its `application.ex`:

```elixir
defmodule AppName.Application do
  def start(_type, _args) do
    # Check if this app should start
    if not PrismaticKernel.ProductGate.should_start?(:app_name) do
      # Skip startup in isolated product mode
      :ignore
    else
      # Normal startup
      children = [
        # ... application children
      ]
      Supervisor.start_link(children, strategy: :one_for_one)
    end
  end
end
```

### Endpoint Configuration

Endpoints are controlled via configuration that can be overridden by ProductGate:

```elixir
# In product mode, non-target endpoints get server: false
# This prevents them from binding to ports even if their app starts
```

### Mix Task Structure

Product-specific server tasks follow this pattern:

```elixir
defmodule Mix.Tasks.Perimeter.Server do
  use Mix.Task

  def run(_args) do
    # 1. Set product isolation
    System.put_env("PRISMATIC_PRODUCT", "perimeter")

    # 2. Set product port
    System.put_env("PORT", "4001")

    # 3. Delegate to phx.server (ProductGate handles isolation)
    Mix.Task.run("phx.server", [])
  end
end
```

## How to Add a New Product

### Step 1: Define Product Configuration

Add your product to `apps/prismatic_kernel/lib/prismatic_kernel/product_config.ex`:

```elixir
@products %{
  # ... existing products ...

  your_product: %{
    name: "Your Product Name",
    description: "Product description",
    port: 4004,  # Unique port
    apps: %{
      core: [:your_product, :your_product_web],
      required: [:prismatic, :prismatic_storage_core],
      optional: [],
      disabled: [:sparkline, :ai_drift, :prismatic_perimeter]
    }
  }
}
```

### Step 2: Create Mix Task

Create `lib/mix/tasks/your_product.server.ex`:

```elixir
defmodule Mix.Tasks.YourProduct.Server do
  @shortdoc "Starts Your Product server in isolation (port 4004)"
  use Mix.Task

  @requirements ["compile"]

  def run(_args) do
    System.put_env("PRISMATIC_PRODUCT", "your_product")
    System.put_env("PORT", "4004")
    Mix.Task.run("phx.server", [])
  end
end
```

### Step 3: Integrate ProductGate

In your app's `application.ex`:

```elixir
defmodule YourProductWeb.Application do
  use Application

  def start(_type, _args) do
    if not PrismaticKernel.ProductGate.should_start?(:your_product_web) do
      :ignore
    else
      # Normal startup
      children = [YourProductWeb.Endpoint]
      Supervisor.start_link(children, strategy: :one_for_one)
    end
  end
end
```

### Step 4: Test Isolation

Run the verification script:

```bash
./scripts/verify-perimeter-isolation.sh
```

## Technical Reference

### Environment Variables

| Variable | Purpose | Values |
|----------|---------|--------|
| `PRISMATIC_PRODUCT` | Activates product isolation | `perimeter`, `ai_drift`, or product name |
| `PORT` | Override default product port | Any valid port number |
| `MIX_ENV` | Elixir environment | `dev`, `test`, `prod` |
| `PRISMATIC_MCP_DISABLED` | Disable MCP in product mode | `1` or `true` |

### Port Assignments

| Product | Default Port | Purpose |
|---------|-------------|---------|
| Main Platform | 4000 | Default Phoenix port |
| Perimeter | 4001 | External attack surface |
| Sparkline | 4002 | Content analysis |
| AI Drift | 4003 | Drift detection |
| Reserved | 4004-4009 | Future products |

### Application Startup Flow

```mermaid
graph TD
    A[mix product.server] --> B[Set PRISMATIC_PRODUCT env]
    B --> C[Set PORT env]
    C --> D[Run mix phx.server]
    D --> E[Applications check ProductGate]
    E --> F{Should start?}
    F -->|Yes| G[Start application]
    F -->|No| H[Return :ignore]
    G --> I[Endpoint checks config]
    I --> J[Product running in isolation]
    H --> K[Application skipped]
```

### Isolation Boundaries

1. **Process Isolation**: All apps run in the same BEAM VM, but only selected apps start
2. **Port Isolation**: Each product endpoint uses a dedicated port
3. **Route Isolation**: No route overlaps between products when properly configured
4. **API Isolation**: Separate OpenAPI specifications per product
5. **Configuration Isolation**: Product-specific configs via environment variables

## Verification and Enforcement

### Verification Commands

```bash
# Verify Perimeter isolation
./scripts/verify-perimeter-isolation.sh

# Manual verification
curl -s http://localhost:4001/api/perimeter/openapi.json | jq '.paths | keys | length'
curl -s http://localhost:4001/api/perimeter/openapi.json | jq '.paths | keys[] | select(startswith("/api/perimeter") | not)'
```

### Expected Results

When running `mix perimeter.server`:
- ✅ Port 4001 responds with Perimeter endpoints
- ✅ OpenAPI spec contains ONLY `/api/perimeter/*` paths
- ✅ Sparkline endpoints (port 4002) are unreachable
- ✅ Other product endpoints return connection refused

### CI/CD Integration

Add to your CI pipeline:
```yaml
test_product_isolation:
  script:
    - mix compile
    - ./scripts/verify-perimeter-isolation.sh
```

### Warning Detection

If `PRISMATIC_PRODUCT` is set but `mix phx.server` is used directly:
- System will still work (ProductGate handles isolation)
- Consider logging a warning for developer awareness

## Implementation Patterns

### Pattern 1: Application-Level Gating

```elixir
defmodule MyApp.Application do
  def start(_type, _args) do
    if not PrismaticKernel.ProductGate.should_start?(:my_app) do
      :ignore
    else
      # Start normally
    end
  end
end
```

### Pattern 2: Dynamic Configuration

```elixir
# Runtime configuration based on product mode
def endpoint_config do
  if PrismaticKernel.ProductGate.current_product() == :my_product do
    [server: true, port: 4001]
  else
    [server: false]
  end
end
```

### Pattern 3: Graceful Degradation

```elixir
# Handle optional dependencies gracefully
def get_external_data do
  if PrismaticKernel.ProductGate.should_start?(:external_service) do
    ExternalService.fetch_data()
  else
    {:ok, %{note: "External service disabled in product mode"}}
  end
end
```

## Best Practices

### DO ✅

1. **Use product-specific commands** for focused development
2. **Test in isolation** before integration
3. **Keep products loosely coupled** - avoid hard dependencies
4. **Document product boundaries** clearly
5. **Use ProductGate.should_start?/1** consistently
6. **Handle :ignore returns** gracefully in supervision trees

### DON'T ❌

1. **Don't assume all apps are running** - check with ProductGate
2. **Don't hardcode ports** - use ProductConfig
3. **Don't create tight coupling** between products
4. **Don't bypass ProductGate** checks
5. **Don't mix product routes** in the same router scope
6. **Don't rely on other products' databases** directly

## Testing

### Unit Tests

```bash
# Test ProductConfig
mix test test/prismatic_kernel/product_config_test.exs

# Test ProductGate
mix test test/prismatic_kernel/product_gate_test.exs
```

### Integration Tests

```bash
# Full isolation test suite
./scripts/verify-perimeter-isolation.sh

# Manual testing
mix perimeter.server  # Terminal 1
curl http://localhost:4001/api/perimeter/openapi.json  # Terminal 2
```

### Verification Checklist

- [ ] Product starts on correct port
- [ ] Only intended applications start
- [ ] OpenAPI spec contains only product endpoints
- [ ] No cross-product API contamination
- [ ] Other product ports are not bound
- [ ] Background jobs respect isolation
- [ ] Configuration doesn't leak between products

## Troubleshooting

### Issue: Port Already in Use

```bash
# Find and kill process
lsof -i :4001  # Find PID
kill -9 <PID>  # Kill process

# Or use cleanup
pkill -f "beam.*perimeter.server"
```

### Issue: Product Not Starting

```elixir
# Check ProductGate decision
iex> PrismaticKernel.ProductGate.should_start?(:your_app)
# Should return true for active product

# Verify configuration
iex> PrismaticKernel.ProductConfig.current_product()
# Should return your product atom
```

### Issue: Wrong Endpoints Available

```bash
# Check OpenAPI spec
curl http://localhost:4001/api/perimeter/openapi.json | jq '.paths | keys'

# Verify only expected paths are present
```

## Performance Considerations

### Memory Usage

| Mode | Typical Memory | Notes |
|------|----------------|-------|
| Full Platform | ~800MB+ | All apps running |
| Single Product | ~250-350MB | Significant reduction |

### Startup Time

| Mode | Typical Time | Notes |
|------|--------------|-------|
| Full Platform | 8-15s | Loads everything |
| Single Product | 3-5s | Much faster |

### Development Benefits

1. **Faster compilation**: Only compile what you're working on
2. **Quicker test runs**: Test only your product
3. **Reduced memory**: More headroom for development tools
4. **Clearer logs**: No noise from other products
5. **Focused debugging**: Isolate issues to single product

## Security Implications

### Positive Security Impact

1. **Reduced Attack Surface**: Only necessary endpoints exposed
2. **Process Isolation**: Issues in one product don't affect others directly
3. **Configuration Isolation**: Secrets scoped appropriately
4. **Audit Clarity**: Clear boundaries for security reviews

### Security Checklist

- [ ] Products use separate database schemas/prefixes
- [ ] Authentication is appropriately scoped
- [ ] Rate limiting is per-product where needed
- [ ] Secrets are scoped to products
- [ ] Logging maintains product boundaries

## Migration Guide

### From Monolithic to Isolated

1. **Identify product boundaries**: Which modules belong to which product?
2. **Create product configurations**: Add to ProductConfig
3. **Implement ProductGate checks**: Update application.ex files
4. **Create Mix tasks**: Add product.server tasks
5. **Update documentation**: Document the split
6. **Test isolation**: Run verification suite
7. **Update CI/CD**: Add product-specific pipelines

### Rollback Plan

If isolation causes issues:

1. Don't set PRISMATIC_PRODUCT environment variable
2. Use standard `mix phx.server` (everything runs)
3. ProductGate will allow all apps to start
4. System behaves as umbrella normally does

The framework is designed to be **completely backward compatible**.

## Future Enhancements

### Planned Features

1. **Dynamic product registration**: Register products at runtime
2. **Product health monitoring**: Dedicated health checks per product
3. **Cross-product communication**: Controlled API gateway
4. **Product versioning**: Run multiple versions simultaneously
5. **Blue-green deployments**: Per-product deployments

### Proposed Architecture Evolution

```
┌─────────────────────────────────────┐
│         API Gateway (4000)          │
├─────────────────────────────────────┤
│      Product Router/Load Balancer    │
├──────────┬──────────┬───────────────┤
│ Perimeter│ AI Drift │  New Product  │
│  (4001)  │  (4003)  │    (4004)     │
└──────────┴──────────┴───────────────┘
```

## Conclusion

The Product Isolation Framework is a **critical architectural component** that enables:

1. **Independent product development** without interference
2. **Clean architectural boundaries** between products
3. **Efficient resource usage** in development
4. **Clear testing boundaries** for quality assurance
5. **Scalable product addition** for future growth

**Remember: Use product-specific commands (`mix perimeter.server`, etc.) for isolated development. Use `mix phx.server` only when you need the full platform.**

## Appendix A: Quick Reference Card

```bash
# Perimeter Development
mix perimeter.server          # Start Perimeter (port 4001)
curl http://localhost:4001/perimeter  # Test dashboard
curl http://localhost:4001/api/perimeter/openapi.json  # Get API spec

# AI Drift Development (when fully implemented)
mix ai_drift.server           # Start AI Drift (port 4003)
curl http://localhost:4003/ai_drift  # Test dashboard

# Full Platform (Integration only!)
mix phx.server                # Start everything

# Verification
./scripts/verify-perimeter-isolation.sh  # Run isolation tests
mix test test/prismatic_kernel/      # Run unit tests

# Debugging
echo $PRISMATIC_PRODUCT       # Check active product
echo $PORT                    # Check active port
iex -S mix                    # Interactive console
> PrismaticKernel.ProductConfig.current_product()  # Check config
```

## Appendix B: Complete File List

```
Core Framework:
├── apps/prismatic_kernel/lib/prismatic_kernel/product_config.ex    # Product registry
├── apps/prismatic_kernel/lib/prismatic_kernel/product_gate.ex      # Isolation enforcement

Mix Tasks:
├── lib/mix/tasks/perimeter.server.ex         # Perimeter server task
├── lib/mix/tasks/ai_drift.server.ex          # AI Drift server task

Application Integration:
├── apps/sparkline/lib/sparkline/application.ex
├── apps/prismatic_web/lib/prismatic_web/application.ex
├── apps/ai_drift_web/lib/ai_drift_web/application.ex
├── apps/prismatic_mcp/lib/prismatic_mcp/application.ex
├── apps/prismatic_perimeter_web/lib/perimeter_web/application.ex

Tests:
├── test/prismatic_kernel/product_config_test.exs
├── test/prismatic_kernel/product_gate_test.exs
├── scripts/verify-perimeter-isolation.sh
├── scripts/test-product-isolation.sh

Documentation:
├── docs/PRODUCT_ISOLATION.md                 # This file
└── .claude/reports/product-isolation-implementation.md
```

---

*Product Isolation Framework v1.1.0*
*Updated: 2026-01-31*
*ARCHER SUPREME: Documentation Contradictions Eliminated*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
