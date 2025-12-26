defmodule PrismaticVisitorIntelligence.BroadwayIngest.CircuitBreaker do
  @moduledoc """
  Circuit breaker for Broadway Ingest pipeline.

  Stub implementation - full circuit breaker pattern planned for future release.
  """

  @spec get_health_status() :: map()
  def get_health_status do
    %{status: :healthy, circuit_breaker: :closed}
  end
end
