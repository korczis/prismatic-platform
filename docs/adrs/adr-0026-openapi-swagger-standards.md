# ADR-0026: OpenAPI/Swagger API Documentation Standards

**Status**: Accepted
**Date**: 2025-09-12
**Authors**: Claude Code Assistant
**Reviewers**: Project Team

## Summary

This ADR establishes comprehensive OpenAPI/Swagger API documentation standards for the Sig project, implementing a Single Source of Truth architecture that serves developers, frontend teams, QA engineers, DevOps teams, and product managers with professional, example-rich API documentation.

## Context

The Sig project requires comprehensive API documentation that serves multiple stakeholders:
- **Developers** integrating with our APIs
- **Frontend teams** building UI interfaces  
- **QA engineers** writing integration tests
- **DevOps teams** monitoring and debugging production issues
- **Product managers** understanding feature capabilities

Poor API documentation creates friction, increases support burden, and reduces adoption. 
Excellent API documentation becomes a competitive advantage and accelerates development.

## Decision

We will adopt **comprehensive OpenAPI 3.0 specifications** with **Swagger UI** as our API documentation standard, implementing the following requirements:

### 1. Documentation Quality Standards

#### ✅ REQUIRED: Comprehensive Coverage
- **All endpoints** must have OpenAPI specifications
- **All request/response schemas** must be fully documented
- **All error responses** must include examples and descriptions
- **All parameters** must have descriptions, types, and validation rules

#### ✅ REQUIRED: Rich Examples
- **Multiple realistic examples** for each endpoint
- **Success and error scenarios** with actual response data
- **Different use cases** showing endpoint versatility
- **Copy-paste ready** examples that work immediately

#### ✅ REQUIRED: User Experience Focus
- **Emoji and formatting** to make documentation engaging 📚
- **Clear headings and sections** with logical organization
- **Tables and comparisons** for feature comparisons
- **Step-by-step guides** for complex workflows

### 2. Implementation Standards

#### Schema Design
```elixir
# ✅ GOOD: Comprehensive schema with examples
defmodule SigWeb.Schemas.Chat.ChatRequest do
  @behaviour OpenApiSpex.Schema
  
  @impl true
  def schema do
    %Schema{
      title: "ChatRequest",
      description: "Request to send a message to an LLM backend",
      type: :object,
      properties: %{
        backend: %Schema{
          type: :string,
          enum: ["claude", "chatgpt", "ollama", "lm-studio"],
          description: "LLM backend to use for processing",
          example: "claude"
        },
        message: %Schema{
          type: :string,
          description: "Message content to send to the LLM",
          minLength: 1,
          maxLength: 10000,
          example: "What are the benefits of using Elixir?"
        }
      },
      required: [:backend, :message],
      example: %{
        backend: "claude",
        message: "What are the benefits of using Elixir for web development?",
        opts: %{max_tokens: 500, temperature: 0.8}
      }
    }
  end
end
```

#### Controller Operation Specifications
```elixir
# ✅ GOOD: Rich operation specification
operation(:create,
  summary: "💬 Send message to LLM backend",
  description: """
  🚀 **Send a message to any of our supported LLM backends**
  
  This endpoint supports multiple backends with comprehensive error handling...
  
  ## Supported Backends
  | Backend | Provider | Quality |
  |---------|----------|---------|
  | claude  | Anthropic| ⭐️⭐️⭐️⭐️⭐️ |
  """,
  request_body: {
    "Chat request",
    "application/json", 
    ChatRequest,
    examples: %{
      "simple_question" => %OpenApiSpex.Example{
        summary: "Simple question",
        value: %{backend: "claude", message: "Hello!"}
      }
    }
  }
)
```

### 3. Testing Requirements

#### ✅ REQUIRED: Critical Endpoint Tests
All OpenAPI endpoints must be covered by the critical test suite:

```elixir
# test/sig_web/controllers/openapi_critical_test.exs
describe "OpenAPI JSON endpoint" do
  test "returns valid JSON with all required sections" do
    # Comprehensive validation of OpenAPI spec
  end
end
```

#### ✅ REQUIRED: Response Schema Validation
```elixir
test "health endpoint response matches schema" do
  response = get(conn, "/api/health") |> json_response(200)
  
  # Validate actual response matches documented schema
  assert Map.has_key?(response, "status")
  assert response["status"] in ["ok", "degraded", "critical"]
end
```

### 4. UI/UX Best Practices

#### Swagger UI Configuration
- **Grouped endpoints** by logical functionality (health, chat, blackboard)
- **Collapsed sections** by default to prevent overwhelming users
- **Try it out** functionality enabled for all endpoints
- **Authentication handling** integrated seamlessly
- **Response examples** prominently displayed

#### Visual Design Standards
- **Consistent emoji usage** for visual recognition 🎯
- **Status indicators** for response types (✅ ❌ ⚡️ ⏰)
- **Markdown formatting** for rich documentation
- **Code syntax highlighting** in examples
- **Responsive design** for mobile/tablet usage

### 5. Maintenance Requirements

#### ✅ REQUIRED: No Regression Policy
- **OpenAPI endpoints** (`/api/openapi.json`, `/api/swagger`) must NEVER be broken
- **Automated tests** prevent regressions in critical functionality
- **CI/CD integration** blocks deployments on test failures
- **Performance monitoring** ensures fast response times (<1s for OpenAPI JSON)

#### ✅ REQUIRED: Documentation Synchronization
- **Code changes** must include corresponding documentation updates
- **Schema changes** automatically reflected in OpenAPI spec
- **Examples updated** when behavior changes
- **Deprecation warnings** for endpoints being phased out

### 6. Advanced Features

#### Request Validation
```elixir
# Automatic request validation from OpenAPI schemas
plug OpenApiSpex.Plug.CastAndValidate, json_render_error_v2: true
```

#### Response Validation (Development)
```elixir
# Validate responses match documented schemas
plug OpenApiSpex.Plug.ResponseValidator
```

#### SDK Generation
- **Client libraries** auto-generated from OpenAPI spec
- **TypeScript definitions** for frontend integration
- **Postman collections** exported for testing

## Benefits

### For Developers
- **Reduced integration time** - Clear examples and schemas
- **Fewer support requests** - Self-service documentation
- **Better testing** - Response validation and examples
- **IDE integration** - Auto-completion and validation

### For Product
- **Faster feature adoption** - Lower barrier to entry
- **Better user experience** - Professional, polished docs
- **Competitive advantage** - Superior developer experience
- **Measurable quality** - Documentation metrics and feedback

### for Operations
- **Easier debugging** - Clear API contract documentation
- **Better monitoring** - Schema validation catches issues early
- **Reduced errors** - Request validation prevents bad data
- **Faster troubleshooting** - Examples show expected behavior

## Implementation Examples

### Comprehensive Endpoint Documentation
```yaml
/api/chat/{channel}/message:
  post:
    summary: "💬 Send message to LLM backend"
    description: |
      🚀 **Send a message to any of our supported LLM backends**
      
      ## Supported Backends
      - **claude**: Anthropic Claude-3 ⭐️⭐️⭐️⭐️⭐️
      - **chatgpt**: OpenAI GPT-4 ⭐️⭐️⭐️⭐️
      - **ollama**: Local models ⭐️⭐️⭐️
    examples:
      simple_question:
        summary: "Simple question to Claude"
        value:
          backend: "claude"
          message: "What are the benefits of using Elixir?"
      creative_writing:
        summary: "Creative writing with GPT-4"
        value:
          backend: "chatgpt"
          message: "Write a short story about AI"
          opts:
            max_tokens: 500
            temperature: 0.9
    responses:
      200:
        description: "✅ Successful LLM response"
        examples:
          claude_success:
            summary: "Claude response example"
            value:
              content: "Elixir offers excellent concurrency..."
              metadata:
                tokens_used: 156
                processing_time_ms: 1247
```

### Error Response Standards
```elixir
# Consistent error response format across all endpoints
%{
  error: %{
    code: "rate_limit_exceeded",
    message: "Rate limit exceeded for this channel and backend", 
    backend: "claude",
    retry_after: 60,
    details: %{
      current_usage: 55,
      limit: 50,
      reset_time: "2024-01-15T11:00:00Z"
    }
  },
  fallback: %{
    content: "I'm currently rate limited. Try again in 1 minute.",
    type: "static"
  }
}
```

## Compliance and Monitoring

### Automated Validation
- **OpenAPI spec validation** on every commit
- **Response schema validation** in development/testing
- **Example correctness** verified by integration tests
- **Performance benchmarks** for documentation endpoints

### Quality Metrics
- **Response time** for `/api/openapi.json` < 1 second
- **Schema coverage** 100% for all documented endpoints  
- **Example coverage** minimum 2 examples per endpoint
- **Test coverage** 100% for critical documentation endpoints

### Review Requirements
- **All OpenAPI changes** require code review
- **Breaking changes** require explicit approval
- **New endpoints** must include comprehensive documentation
- **Documentation updates** reviewed for clarity and accuracy

## Migration Strategy

### Phase 1: Critical Endpoints ✅ COMPLETE
- Health monitoring endpoints
- Core chat functionality  
- Basic blackboard operations
- Comprehensive test coverage

### Phase 2: Enhanced Features (Next)
- Rate limiting implementation
- Circuit breaker policies
- Advanced error handling
- Performance optimizations

### Phase 3: Advanced Integration
- Client SDK generation
- Postman collection exports
- GraphQL introspection
- API versioning strategy

## Consequences

### Positive Consequences
- **Dramatically reduced developer integration time** through clear examples and comprehensive schemas
- **Significantly fewer support requests** due to self-service documentation excellence  
- **Enhanced system reliability** via automated schema validation and testing
- **Competitive advantage** through superior developer experience compared to alternatives
- **Future-proofed architecture** ready for GraphQL integration without documentation debt

### Negative Consequences
- **Initial development overhead** for comprehensive schema definitions and examples
- **Ongoing maintenance burden** to keep documentation synchronized with code changes
- **Performance considerations** for large OpenAPI specification files
- **Learning curve** for developers unfamiliar with OpenAPI/Swagger tooling

## Alternatives Considered

### Alternative 1: Minimal API Documentation
**Rejected** - Would create integration friction and increase support burden, ultimately costing more development time than comprehensive documentation saves.

### Alternative 2: Separate Documentation System (Gitiles/Mkdocs)
**Rejected** - Creates documentation drift, requires manual synchronization, and lacks interactive testing capabilities that Swagger UI provides.

### Alternative 3: Auto-generated Documentation Only
**Rejected** - Produces bare-bones documentation without examples or context, failing to provide the developer experience advantages we need.

### Alternative 4: GraphQL-first Documentation
**Deferred** - While GraphQL provides excellent introspection, our current REST API needs immediate comprehensive documentation. Our Single Source of Truth architecture enables future GraphQL integration.

## Conclusion

This comprehensive OpenAPI/Swagger standard ensures our API documentation becomes a competitive advantage rather than an afterthought. By implementing rich examples, comprehensive schemas, and rigorous testing, we create documentation that developers love to use and that significantly reduces integration friction.

The "no regression" policy for critical endpoints ensures this investment in developer experience is protected and maintained over time.

## References

- [OpenAPI 3.0 Specification](https://swagger.io/specification/)
- [OpenApiSpex Documentation](https://hexdocs.pm/open_api_spex/)
- [Swagger UI Best Practices](https://swagger.io/resources/articles/best-practices-in-api-documentation/)
- [API Documentation Guide](https://blog.readme.com/api-documentation-guide/)

---

**Related ADRs**: ADR-0001 (Core System), ADR-0002 (Workflow), ADR-0025 (Single Source of Truth)
**Implementation**: Complete for critical endpoints, ongoing for advanced features
**Review Date**: 2025-12-01

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
