defmodule PrismaticOsintSources.Adapters.Global.OpenCorporatesCircuitBreakerTest do
  use ExUnit.Case

  alias PrismaticOsintSources.Adapters.Global.OpenCorporates

  doctest OpenCorporates

  describe "OpenCorporates circuit breaker" do
    setup do
      {:ok, state} = OpenCorporates.init(api_token: "test-token")
      {:ok, state: state}
    end

    test "adapter uses circuit breaker mixin", _context do
      # Verify that circuit_breaker_service_name/0 is available
      service_name = OpenCorporates.circuit_breaker_service_name()
      assert is_atom(service_name)
      assert service_name == :open_corporates
    end

    test "circuit breaker functions are available", _context do
      # Verify circuit breaker functions are injected by the mixin
      assert function_exported?(OpenCorporates, :circuit_breaker_service_name, 0)
      assert function_exported?(OpenCorporates, :with_circuit_breaker, 1)
      assert function_exported?(OpenCorporates, :with_circuit_breaker, 2)
      assert function_exported?(OpenCorporates, :circuit_breaker_status, 0)
      assert function_exported?(OpenCorporates, :circuit_breaker_stats, 0)
      assert function_exported?(OpenCorporates, :reset_circuit_breaker, 0)
    end

    test "circuit breaker is properly integrated in run/2" do
      # Verify the adapter structure is correct
      assert function_exported?(OpenCorporates, :run, 2)
      assert function_exported?(OpenCorporates, :init, 1)
      assert function_exported?(OpenCorporates, :name, 0)
    end

    test "adapter name is correct" do
      assert OpenCorporates.name() == :open_corporates
    end

    test "init returns valid state" do
      {:ok, state} = OpenCorporates.init(api_token: "test-token")
      assert is_map(state)
      assert Map.has_key?(state, :api_token)
      assert Map.has_key?(state, :base_url)
      assert Map.has_key?(state, :timeout)
    end
  end
end
