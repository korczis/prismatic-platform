# Configuration for HAWKEYE Visitor Intelligence Circuit Breakers
#
# This file configures the circuit breaker settings for each enrichment service.
# Circuit breakers provide fault tolerance and graceful degradation when external
# services experience issues.

import Config

# Production-grade circuit breaker configuration
config :prismatic, :visitor_intelligence_circuit_breakers,
  # IP-API.com configuration (primary enrichment service)
  ip_api: %{
    # Number of consecutive failures before opening the circuit
    threshold: 10,

    # Time in milliseconds to wait before attempting to re-close the circuit
    timeout: 30_000,  # 30 seconds

    # Number of test requests to make in half-open state
    half_open_requests: 5,

    # Number of consecutive successes needed to close the circuit
    success_threshold: 3
  },

  # Clearbit configuration (future use - company enrichment)
  clearbit: %{
    threshold: 5,      # More conservative due to API costs
    timeout: 60_000,   # 1 minute
    half_open_requests: 3,
    success_threshold: 2
  },

  # Apollo configuration (future use - B2B enrichment)
  apollo: %{
    threshold: 5,
    timeout: 60_000,   # 1 minute
    half_open_requests: 3,
    success_threshold: 2
  },

  # RB2B configuration (future use - person identification)
  rb2b: %{
    threshold: 15,     # Higher threshold for high-volume service
    timeout: 30_000,   # 30 seconds
    half_open_requests: 5,
    success_threshold: 3
  }

# Environment-specific overrides
if config_env() == :dev do
  # More lenient settings for development
  config :prismatic, :visitor_intelligence_circuit_breakers,
    ip_api: %{
      threshold: 3,
      timeout: 10_000,  # 10 seconds
      half_open_requests: 2,
      success_threshold: 1
    }
end

if config_env() == :test do
  # Fast circuit breakers for testing
  config :prismatic, :visitor_intelligence_circuit_breakers,
    ip_api: %{
      threshold: 2,
      timeout: 1000,  # 1 second
      half_open_requests: 1,
      success_threshold: 1
    },
    clearbit: %{
      threshold: 2,
      timeout: 1000,
      half_open_requests: 1,
      success_threshold: 1
    }
end