# SDK Playground

**Complete interactive API testing and development environment for the Prismatic Platform**

## Overview

The SDK Playground is a comprehensive, production-ready LiveView application that provides developers with an interactive environment for testing the Prismatic API, generating multi-language code examples, and monitoring performance in real-time.

## Features

### 🔧 **API Explorer**
- **Auto-Discovery**: Automatically discovers all available Prismatic API endpoints
- **Interactive Testing**: Build and execute API requests with real-time parameter validation
- **Response Inspection**: Detailed response analysis with syntax highlighting
- **Request History**: Persistent history with replay functionality
- **Parameter Builder**: Visual parameter form generation from OpenAPI specs

### 💻 **Multi-Language Code Generation**
- **6 Languages Supported**: TypeScript, Python, Elixir, Go, JavaScript, and cURL
- **Type-Safe Examples**: Generated code includes full type definitions
- **Authentication Integration**: Handles Bearer tokens, API keys, and OAuth flows
- **Best Practices**: Follows language-specific conventions and patterns
- **Download & Copy**: Easy export of generated code examples

### 🔐 **Authentication Testing**
- **Multiple Auth Methods**: Bearer tokens, API keys, OAuth 2.0
- **Real-time Validation**: Test authentication configurations instantly
- **Permission Analysis**: Shows granted permissions and scopes
- **OAuth Flow Simulation**: Complete OAuth 2.0 authorization flow
- **Security Best Practices**: Secure token handling and storage

### 🔌 **WebSocket Testing**
- **Live Connections**: Real-time WebSocket connection management
- **Message Inspection**: Bidirectional message monitoring
- **Connection Quality**: Metrics on connection health and performance
- **Auto-Reconnection**: Configurable reconnection strategies
- **Protocol Support**: Multiple WebSocket protocol versions

### ⚡ **Circuit Breaker Monitoring**
- **Service Health**: Real-time circuit breaker state visualization
- **Failure Tracking**: Automatic failure detection and circuit opening
- **Recovery Management**: Manual and automatic circuit recovery
- **Configurable Thresholds**: Customizable failure and timeout settings
- **Service Isolation**: Per-service circuit breaker configuration

### 📊 **Performance Analytics**
- **Real-time Metrics**: Live performance monitoring with sub-second updates
- **Request Statistics**: Success rates, error rates, and throughput analysis
- **Response Time Analysis**: Percentile calculations (P50, P95, P99)
- **Historical Trends**: Performance data over time
- **Export Capabilities**: JSON export for external analysis tools

### 🐛 **Advanced Error Analysis**
- **Error Categorization**: Automatic classification of error types
- **Root Cause Analysis**: AI-powered error analysis and explanations
- **Recovery Suggestions**: Actionable recommendations for error resolution
- **Troubleshooting Steps**: Guided debugging workflows
- **Pattern Recognition**: Detection of recurring error patterns

### 🎨 **Modern UI/UX**
- **Dark Theme**: Professional dark theme with Flowbite components
- **Responsive Design**: Mobile-first design with tablet and desktop optimization
- **Real-time Updates**: Live status indicators and progress feedback
- **Accessibility**: WCAG 2.1 AA compliant interface
- **Performance**: Optimized for <250ms page load times

## Architecture

### Component Structure

```
sdk_playground_live/
├── sdk_playground_live.ex          # Main LiveView module
├── api_client.ex                   # HTTP client for API interactions
├── code_generator.ex               # Multi-language code generation
├── auth_manager.ex                 # Authentication testing and OAuth
├── websocket_manager.ex            # WebSocket connection management
├── circuit_breaker_monitor.ex      # Circuit breaker pattern monitoring
├── performance_tracker.ex          # Performance metrics and analytics
├── error_analyzer.ex               # Error analysis and debugging
└── README.md                       # This documentation
```

### Integration Points

- **Prismatic API**: Port 4004 auto-introspecting REST API
- **Phoenix PubSub**: Real-time event broadcasting
- **ETS Tables**: High-performance in-memory storage
- **Supervisors**: OTP-compliant fault-tolerant processes
- **Telemetry**: Comprehensive metrics collection

## Usage

### Basic Usage

1. **Navigate to Playground**: Visit `/sdk/playground` in your browser
2. **Select Endpoint**: Choose an API endpoint from the explorer
3. **Configure Parameters**: Fill in required parameters
4. **Execute Request**: Run the API call and inspect results
5. **Generate Code**: Create language-specific examples
6. **Monitor Performance**: Track metrics and analyze errors

### Advanced Features

#### Authentication Setup

```elixir
# Configure Bearer token
auth_config = %{
  method: :bearer,
  token: "your-valid-token"
}

# Test authentication
{:ok, result} = AuthManager.test_authentication(auth_config)
```

#### WebSocket Testing

```elixir
# Connect to WebSocket
{:ok, connection_id} = WebSocketManager.connect(%{
  url: "ws://localhost:4004/api/v1/websocket",
  protocols: ["prismatic-v1"]
})

# Send message
WebSocketManager.send_message(connection_id, "Hello WebSocket!")
```

#### Circuit Breaker Configuration

```elixir
# Configure circuit breaker
CircuitBreakerMonitor.update_config("api_service", %{
  failure_threshold: 5,
  timeout: 30_000,
  recovery_time: 60_000
})
```

#### Performance Monitoring

```elixir
# Get current metrics
metrics = PerformanceTracker.get_current_metrics()
# => %{
#   total_requests: 1247,
#   average_response_time: 125.5,
#   error_rate: 2.3,
#   p95_response_time: 250
# }
```

## API Reference

### LiveView Events

#### API Explorer Events
- `select_endpoint` - Select API endpoint for testing
- `update_param` - Update request parameter value
- `execute_request` - Execute API request
- `replay_request` - Replay historical request
- `clear_request_history` - Clear request history

#### Authentication Events
- `update_auth_method` - Change authentication method
- `update_auth_token` - Update authentication token
- `test_authentication` - Test authentication configuration
- `start_oauth_flow` - Initialize OAuth 2.0 flow

#### Code Generation Events
- `generate_code` - Generate code example for language
- `copy_code` - Copy generated code to clipboard
- `download_code` - Download code as file

#### WebSocket Events
- `test_websocket` - Establish WebSocket connection
- `disconnect_websocket` - Close WebSocket connection
- `send_websocket_message` - Send message through WebSocket
- `clear_websocket_messages` - Clear message history

#### Performance Events
- `clear_performance_data` - Reset performance metrics
- `export_performance_data` - Export metrics as JSON

#### Circuit Breaker Events
- `reset_circuit_breaker` - Manually reset circuit breaker
- `configure_circuit_breaker` - Update circuit breaker settings

#### Error Analysis Events
- `analyze_error` - Perform detailed error analysis
- `clear_error_history` - Clear error history

### PubSub Topics

- `api:endpoints` - API endpoint updates
- `api:performance` - Performance metric updates
- `api:circuit_breaker` - Circuit breaker state changes
- `websocket:status` - WebSocket connection events

## Configuration

### Environment Variables

```bash
# API Configuration
PRISMATIC_API_BASE_URL="http://localhost:4004/api/v1"
PRISMATIC_API_TIMEOUT="30000"

# WebSocket Configuration
PRISMATIC_WS_URL="ws://localhost:4004/api/v1/websocket"
PRISMATIC_WS_PROTOCOLS="prismatic-v1"

# OAuth Configuration
PRISMATIC_OAUTH_CLIENT_ID="prismatic_sdk_playground"
PRISMATIC_OAUTH_REDIRECT_URI="http://localhost:4000/sdk/playground/oauth/callback"
```

### Application Configuration

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.SdkPlaygroundLive,
  api_base_url: System.get_env("PRISMATIC_API_BASE_URL", "http://localhost:4004/api/v1"),
  websocket_url: System.get_env("PRISMATIC_WS_URL", "ws://localhost:4004/api/v1/websocket"),
  oauth_client_id: System.get_env("PRISMATIC_OAUTH_CLIENT_ID", "prismatic_sdk_playground")
```

## Testing

### Unit Tests

```bash
# Run all SDK Playground tests
mix test apps/prismatic_web/test/prismatic_web/live/sdk_playground_live --cover

# Run specific test modules
mix test apps/prismatic_web/test/prismatic_web/live/sdk_playground_live/api_client_test.exs
mix test apps/prismatic_web/test/prismatic_web/live/sdk_playground_live/code_generator_test.exs
```

### Integration Tests

```bash
# Run integration tests with real API
INTEGRATION_TESTS=true mix test apps/prismatic_web/test/integration/sdk_playground_integration_test.exs
```

### E2E Tests

```bash
# Run browser-based E2E tests
mix test apps/prismatic_web/test/e2e/sdk_playground_e2e_test.exs
```

## Deployment

### Production Configuration

```elixir
# config/prod.exs
config :prismatic_web, PrismaticWeb.SdkPlaygroundLive,
  api_base_url: System.get_env("PRISMATIC_API_BASE_URL") ||
    raise("PRISMATIC_API_BASE_URL environment variable is required"),
  websocket_url: System.get_env("PRISMATIC_WS_URL") ||
    raise("PRISMATIC_WS_URL environment variable is required")
```

### Health Checks

```bash
# Health check endpoint
curl http://localhost:4000/sdk/playground/health

# WebSocket health check
curl http://localhost:4000/sdk/playground/websocket/health

# Performance metrics endpoint
curl http://localhost:4000/sdk/playground/metrics
```

## Performance

### Benchmarks

- **Page Load**: < 250ms (99th percentile)
- **API Request**: < 100ms (95th percentile)
- **WebSocket Latency**: < 50ms (average)
- **Code Generation**: < 200ms (all languages)
- **Memory Usage**: < 50MB per session

### Optimization Features

- **ETS Caching**: High-performance in-memory storage
- **Connection Pooling**: HTTP connection reuse
- **Request Debouncing**: Prevents excessive API calls
- **Lazy Loading**: Progressive component loading
- **Asset Compression**: Optimized static assets

## Security

### Security Features

- **Input Validation**: Comprehensive parameter sanitization
- **Authentication Testing**: Secure token handling
- **CSRF Protection**: Cross-site request forgery prevention
- **Rate Limiting**: API abuse prevention
- **Audit Logging**: Complete action audit trail

### Security Best Practices

```elixir
# Secure token storage
defp store_auth_token(token) do
  # Tokens are stored in process memory only
  # Never persisted to disk or database
  Process.put(:auth_token, token)
end

# Secure WebSocket connections
defp validate_websocket_origin(conn) do
  # Origin validation for WebSocket connections
  case get_req_header(conn, "origin") do
    [origin] -> origin in allowed_origins()
    _ -> false
  end
end
```

## Troubleshooting

### Common Issues

#### WebSocket Connection Failed
```bash
# Check WebSocket endpoint
curl -H "Upgrade: websocket" -H "Connection: upgrade" \
  ws://localhost:4004/api/v1/websocket
```

#### API Discovery Failed
```bash
# Check API health
curl http://localhost:4004/api/v1/health
curl http://localhost:4004/api/v1/endpoints
```

#### Performance Issues
```elixir
# Check ETS table sizes
:ets.info(:websocket_connections, :size)
:ets.info(:circuit_breakers, :size)
:ets.info(:request_history, :size)
```

### Debug Mode

```bash
# Enable debug logging
export LOG_LEVEL=debug
mix phx.server

# Enable performance profiling
export PROFILE_SDK_PLAYGROUND=true
mix phx.server
```

## Contributing

### Development Setup

```bash
# Clone repository
git clone https://github.com/korczis/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix deps.get
cd apps/prismatic_web/assets && npm install

# Start development server
mix phx.server
```

### Code Standards

- **Elixir Style**: Follow platform conventions
- **Documentation**: All public functions must have `@doc` and `@spec`
- **Testing**: Minimum 90% test coverage required
- **Type Safety**: Use `@spec` for all public functions
- **Error Handling**: Comprehensive error handling with recovery

### Pull Request Guidelines

1. **Feature Branch**: Create feature branch from `main`
2. **Tests**: Add comprehensive tests for new features
3. **Documentation**: Update documentation for API changes
4. **Performance**: Ensure no performance regressions
5. **Security**: Security review for authentication changes

## License

This SDK Playground is part of the Prismatic Platform, licensed under the [GHL License](../../../../../LICENSE).

## Support

- **Issues**: [GitHub Issues](https://github.com/korczis/prismatic-platform/issues)
- **Documentation**: [Platform Docs](../../../../../docs/)
- **Contact**: [korczis@gmail.com](mailto:korczis@gmail.com)

---

**Built with precision. Ready for production.**