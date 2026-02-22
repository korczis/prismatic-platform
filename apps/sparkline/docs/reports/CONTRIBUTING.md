# Contributing to Sparkline Platform

Thank you for your interest in contributing to the Sparkline Platform! This document provides guidelines and standards for contributing to the project.

## Table of Contents
- [Code of Conduct](#code-of-conduct)
- [Getting Started](#getting-started)
- [Development Setup](#development-setup)
- [API Development Standards](#api-development-standards)
- [Testing Requirements](#testing-requirements)
- [Commit Guidelines](#commit-guidelines)
- [Pull Request Process](#pull-request-process)

## Code of Conduct

We are committed to providing a welcoming and inclusive environment. All contributors are expected to uphold professional standards and treat others with respect.

## Getting Started

1. Fork the repository
2. Clone your fork: `git clone https://github.com/yourusername/sparkline.git`
3. Add upstream remote: `git remote add upstream https://github.com/original/sparkline.git`
4. Create a feature branch: `git checkout -b feature/your-feature-name`

## Development Setup

```bash
# Install dependencies
mix deps.get

# Setup database
mix ecto.setup

# Run tests
mix test

# Start development server
iex -S mix phx.server
```

## API Development Standards

### 🔒 MANDATORY API CONTRACT GOVERNANCE

**ALL API endpoints MUST have OpenAPI specifications. NO EXCEPTIONS.**

### Requirements for API Controllers

1. **Use OpenApiSpex.ControllerSpecs**
   ```elixir
   use SparklineWeb, :controller
   use OpenApiSpex.ControllerSpecs  # REQUIRED
   ```

2. **Define operation/2 for EVERY action**
   ```elixir
   operation :create,
     summary: "Create resource",
     description: "Detailed description of what this endpoint does",
     request_body: {"Request data", "application/json", CreateRequest},
     responses: [
       created: {"Success", "application/json", CreateResponse},
       bad_request: {"Validation failed", "application/json", ErrorResponse}
     ],
     security: [%{"ApiKeyAuth" => []}],
     tags: ["ResourceName"]
   ```

3. **Create Schema Modules for ALL Request/Response Bodies**
   - Location: `lib/sparkline_web/schemas/{api_name}.ex`
   - Use nested modules for organization
   - NEVER use raw maps or `:map` type

4. **Schema Module Example**
   ```elixir
   defmodule SparklineWeb.Schemas.MyApi do
     require OpenApiSpex
     alias OpenApiSpex.Schema

     defmodule CreateRequest do
       OpenApiSpex.schema(%{
         title: "CreateRequest",
         description: "Request to create a resource",
         type: :object,
         required: [:name, :type],
         properties: %{
           name: %Schema{
             type: :string,
             description: "Resource name",
             minLength: 1,
             maxLength: 100
           },
           type: %Schema{
             type: :string,
             enum: ["type1", "type2"],
             description: "Resource type"
           }
         }
       })
     end
   end
   ```

5. **Write Contract Tests**
   - Location: `test/sparkline_web/controllers/api/v1/{controller}_contract_test.exs`
   - Test schema validation
   - Test response formats
   - Test error cases

### Validation Commands

```bash
# Generate OpenAPI specification
mix sparkline.openapi.generate

# Run contract tests
mix test test/sparkline_web/controllers/api/v1/*_contract_test.exs

# View Swagger UI (development only)
# Navigate to: http://localhost:4000/api/swaggerui
```

### Pre-commit Enforcement

The project uses a pre-commit hook to enforce API standards:

```bash
# Enable pre-commit hooks
git config core.hooksPath .githooks

# The hook will:
# - Generate OpenAPI spec
# - Run contract tests
# - Validate schema usage
# - Block commit if violations found
```

## Testing Requirements

### Minimum Test Coverage

- Unit tests for all business logic
- Integration tests for API endpoints
- Contract tests for OpenAPI compliance
- Property-based tests for critical algorithms

### Running Tests

```bash
# Run all tests
mix test

# Run specific test file
mix test test/path/to/test_file.exs

# Run with coverage
mix test --cover

# Run only contract tests
mix test test/sparkline_web/controllers/api/v1/*_contract_test.exs
```

## Commit Guidelines

We follow conventional commits specification:

```
<type>(<scope>): <subject>

<body>

<footer>
```

### Types
- **feat**: New feature
- **fix**: Bug fix
- **docs**: Documentation changes
- **style**: Code style changes (formatting, etc)
- **refactor**: Code refactoring
- **test**: Test additions or changes
- **chore**: Maintenance tasks

### Examples
```
feat(api): add user authentication endpoint
fix(billing): correct subscription calculation
docs(api): update OpenAPI schemas for v2
test(contract): add validation for new endpoints
```

## Pull Request Process

1. **Ensure all tests pass**
   ```bash
   mix test
   mix credo --strict
   mix format
   mix sparkline.openapi.generate
   ```

2. **Update documentation**
   - Update OpenAPI schemas if APIs changed
   - Update README if features added
   - Add/update tests

3. **Create Pull Request**
   - Use descriptive title following commit conventions
   - Fill out PR template completely
   - Link related issues
   - Request review from maintainers

4. **Address Review Comments**
   - Make requested changes
   - Re-run tests
   - Update PR description if scope changed

5. **Merge Requirements**
   - All CI checks must pass
   - At least one maintainer approval
   - No unresolved conversations
   - Up-to-date with main branch

## CI/CD Pipeline

The GitLab CI pipeline enforces:
- Compilation without warnings
- All tests passing
- Code formatting standards
- Credo style checks
- API contract validation
- OpenAPI spec generation

**Violations will block merge to main branch.**

## Additional Resources

- [Elixir Style Guide](https://github.com/christopheradams/elixir_style_guide)
- [Phoenix Documentation](https://hexdocs.pm/phoenix)
- [OpenApiSpex Documentation](https://hexdocs.pm/open_api_spex)
- [Conventional Commits](https://www.conventionalcommits.org)

## Questions?

If you have questions about contributing:
1. Check existing issues and discussions
2. Join our Discord/Slack channel (if applicable)
3. Open a discussion issue

Thank you for contributing to Sparkline Platform!

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
