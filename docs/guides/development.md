# Development Guide

## Project Structure

```elixir
lib/prismatic/
  backends/
    backend.ex           # Backend behaviour
    playwright.ex        # Playwright implementation
    crawlee.ex           # crawlee implementation
    tesla.ex            # Tesla implementation
    floki.ex            # Floki implementation
  browsers/
    browser_core.ex      # Core mixin module
    browser.ex          # Generic browsers implementation
    wikipedia_browser.ex # Example domain-specific implementation
  registry/
    browser_registry.ex
  supervisors/
    browser_supervisor.ex
  api/
    router.ex
    browser_controller.ex
    schemas.ex
  application.ex
```

## Development Phases

1. Core Implementation
   - Basic browser functionality
   - Backend behaviour definition
   - Generic browser implementation

2. Backend Implementation
   - Individual backend development
   - Capability detection
   - Switching mechanism

3. Distribution
   - Horde integration
   - Node clustering
   - Process management

4. Domain-Specific Development
   - Website-specific browsers
   - Content extraction
   - Error handling

5. Optimization
   - Performance tuning
   - Resource management
   - Documentation

## Testing Strategy

1. Unit Tests
   - Backend validations
   - Core functionality
   - Error handling

2. Integration Tests
   - Multi-backend scenarios
   - Distribution testing
   - Process management

3. End-to-End Tests
   - Real browser automation
   - Multi-node operations
   - Failure recovery
