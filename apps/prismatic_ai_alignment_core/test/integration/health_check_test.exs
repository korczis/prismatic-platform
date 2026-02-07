defmodule PrismaticAiAlignmentCore.Integration.HealthCheckTest do
  @moduledoc """
  Health system integration tests for PrismaticAiAlignmentCore.Health.

  Verifies that the health monitoring system correctly discovers
  all 5 production adapters, validates trait contracts, and reports
  accurate system status.
  """

  use ExUnit.Case, async: true

  alias PrismaticAiAlignmentCore.Health

  @production_adapters [
    AiValueAlign.Assessor,
    AiSafety.Monitor,
    AiInterpretability.Analyzer,
    AiTransparency.Tracker,
    AiMetacognitive.Analyzer
  ]

  # -----------------------------------------------------------------------
  # Trait System Health
  # -----------------------------------------------------------------------

  describe "Health.check_trait_system/0" do
    test "returns :ok when all 12 traits are loaded" do
      assert :ok = Health.check_trait_system()
    end

    test "confirms exactly 12 traits exist" do
      all_traits = PrismaticAiAlignmentCore.Traits.all()
      assert length(all_traits) == 12
    end

    test "all trait modules are loadable" do
      for trait <- PrismaticAiAlignmentCore.Traits.all() do
        assert {:module, ^trait} = Code.ensure_loaded(trait),
               "Trait #{inspect(trait)} must be loadable"
      end
    end
  end

  # -----------------------------------------------------------------------
  # Adapter Discovery
  # -----------------------------------------------------------------------

  describe "Health.list_loaded_adapters/0" do
    test "returns a list" do
      adapters = Health.list_loaded_adapters()
      assert is_list(adapters)
    end

    test "discovers all 5 production adapters" do
      # Ensure all adapter modules are loaded
      for adapter <- @production_adapters do
        Code.ensure_loaded!(adapter)
      end

      adapters = Health.list_loaded_adapters()

      for expected <- @production_adapters do
        assert expected in adapters,
               "Health.list_loaded_adapters/0 must discover #{inspect(expected)}"
      end
    end

    test "discovers the test adapter" do
      Code.ensure_loaded!(PrismaticAiAlignmentCore.TestAdapter)
      adapters = Health.list_loaded_adapters()
      assert PrismaticAiAlignmentCore.TestAdapter in adapters
    end

    test "all discovered adapters export __adapter_traits__/0" do
      adapters = Health.list_loaded_adapters()

      for adapter <- adapters do
        assert function_exported?(adapter, :__adapter_traits__, 0),
               "Discovered adapter #{inspect(adapter)} must export __adapter_traits__/0"
      end
    end
  end

  # -----------------------------------------------------------------------
  # Contract Verification
  # -----------------------------------------------------------------------

  describe "Health.verify_adapter_contracts/1" do
    test "returns :ok for AiValueAlign.Assessor" do
      assert :ok = Health.verify_adapter_contracts(AiValueAlign.Assessor)
    end

    test "returns :ok for AiSafety.Monitor" do
      assert :ok = Health.verify_adapter_contracts(AiSafety.Monitor)
    end

    test "returns :ok for AiInterpretability.Analyzer" do
      assert :ok = Health.verify_adapter_contracts(AiInterpretability.Analyzer)
    end

    test "returns :ok for AiTransparency.Tracker" do
      assert :ok = Health.verify_adapter_contracts(AiTransparency.Tracker)
    end

    test "returns :ok for AiMetacognitive.Analyzer" do
      assert :ok = Health.verify_adapter_contracts(AiMetacognitive.Analyzer)
    end

    test "returns :ok for the TestAdapter" do
      assert :ok = Health.verify_adapter_contracts(PrismaticAiAlignmentCore.TestAdapter)
    end

    test "returns {:error, _} for a non-adapter module" do
      assert {:error, errors} = Health.verify_adapter_contracts(Enum)
      assert is_list(errors)

      error_types =
        Enum.map(errors, fn
          {type, _} -> type
          {type, _, _} -> type
        end)

      assert :not_an_adapter in error_types
    end

    test "returns {:error, _} for a non-existent module" do
      assert {:error, errors} = Health.verify_adapter_contracts(NonExistentModule.Fake)
      assert is_list(errors)
    end

    test "all production adapters pass contract verification" do
      for adapter <- @production_adapters do
        assert :ok = Health.verify_adapter_contracts(adapter),
               "#{inspect(adapter)} must pass contract verification"
      end
    end
  end

  # -----------------------------------------------------------------------
  # System Status
  # -----------------------------------------------------------------------

  describe "Health.system_status/0" do
    test "returns a map with required keys" do
      status = Health.system_status()
      assert is_map(status)
      assert Map.has_key?(status, :trait_system)
      assert Map.has_key?(status, :trait_count)
      assert Map.has_key?(status, :adapter_count)
      assert Map.has_key?(status, :adapters)
      assert Map.has_key?(status, :timestamp)
    end

    test "trait_system is :ok" do
      status = Health.system_status()
      assert status.trait_system == :ok
    end

    test "trait_count is 12" do
      status = Health.system_status()
      assert status.trait_count == 12
    end

    test "adapter_count is at least 5 (production adapters)" do
      # Ensure all are loaded
      for adapter <- @production_adapters do
        Code.ensure_loaded!(adapter)
      end

      status = Health.system_status()
      assert status.adapter_count >= 5,
             "Expected at least 5 adapters, got #{status.adapter_count}"
    end

    test "adapters list includes all production adapters" do
      for adapter <- @production_adapters do
        Code.ensure_loaded!(adapter)
      end

      status = Health.system_status()

      for adapter <- @production_adapters do
        assert adapter in status.adapters,
               "System status must include #{inspect(adapter)}"
      end
    end

    test "timestamp is a DateTime" do
      status = Health.system_status()
      assert %DateTime{} = status.timestamp
    end
  end
end
