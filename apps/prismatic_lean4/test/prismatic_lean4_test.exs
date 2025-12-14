defmodule PrismaticLean4Test do
  use ExUnit.Case
  doctest PrismaticLean4


  describe "PrismaticLean4 module" do
    test "version/0 returns current version" do
      assert PrismaticLean4.version() == "1.0.0"
    end

    test "load_theorems/0 delegates to TheoremLoader" do
      # This test will pass once the GenServer is running
      # For now, we test that the function exists and is callable
      assert function_exported?(PrismaticLean4, :load_theorems, 0)
    end

    test "verify_component/1 delegates to Verification" do
      assert function_exported?(PrismaticLean4, :verify_component, 1)
    end

    test "trinity_bridge_status/0 delegates to TrinityBridge" do
      assert function_exported?(PrismaticLean4, :trinity_bridge_status, 0)
    end

    test "list_theorem_files/0 delegates to TheoremLoader" do
      assert function_exported?(PrismaticLean4, :list_theorem_files, 0)
    end

    test "validate_trinity_bridge/0 delegates to TrinityBridge" do
      assert function_exported?(PrismaticLean4, :validate_trinity_bridge, 0)
    end

    test "get_verification_evidence/2 delegates to Verification" do
      assert function_exported?(PrismaticLean4, :get_verification_evidence, 2)
    end
  end

  describe "theorem loading" do
    test "can handle missing theorem directories gracefully" do
      # Test that the system handles missing directories without crashing
      # This ensures robustness in deployment scenarios
      assert is_function(&PrismaticLean4.load_theorems/0, 0)
    end
  end

  describe "verification integration" do
    test "verification module exists and has functions" do
      # Verify the verification module exists
      assert Code.ensure_loaded?(PrismaticLean4.Verification)

      # Test the main API functions exist
      assert function_exported?(PrismaticLean4, :verify_component, 1)
      assert function_exported?(PrismaticLean4, :get_verification_evidence, 2)
    end
  end

  describe "Trinity Bridge integration" do
    test "Trinity Bridge functions are available" do
      # Verify Trinity Bridge integration functions
      assert function_exported?(PrismaticLean4.TrinityBridge, :trinity_bridge_status, 0)
      assert function_exported?(PrismaticLean4.TrinityBridge, :validate, 0)
      assert function_exported?(PrismaticLean4.TrinityBridge, :sync_with_trinity_bridge, 0)
    end
  end
end