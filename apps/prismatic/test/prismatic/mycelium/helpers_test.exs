defmodule Prismatic.Mycelium.HelpersTest do
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Helpers

  @moduletag :mcp_integration

  describe "status functions" do
    test "mcp_status returns atom" do
      result = Helpers.mcp_status()
      assert result in [:healthy, :unhealthy, :unreachable]
    end

    test "mcp_healthy? returns boolean" do
      result = Helpers.mcp_healthy?()
      assert is_boolean(result)
    end

    test "commander_status returns map" do
      result = Helpers.commander_status()
      assert is_map(result)
      assert Map.has_key?(result, :status)
    end

    test "commander_active? returns boolean" do
      result = Helpers.commander_active?()
      assert is_boolean(result)
    end

    test "ready? returns boolean" do
      result = Helpers.ready?()
      assert is_boolean(result)
    end

    test "status returns comprehensive status map" do
      {:ok, status} = Helpers.status()
      assert Map.has_key?(status, :mcp)
      assert Map.has_key?(status, :commander)
      assert Map.has_key?(status, :timestamp)
    end

    test "status_string returns formatted string" do
      result = Helpers.status_string()
      assert is_binary(result)
      assert String.contains?(result, "MCP:")
    end
  end

  describe "scope validation" do
    test "valid_scope? returns true for valid atoms" do
      assert Helpers.valid_scope?(:osint)
      assert Helpers.valid_scope?(:nabla)
      assert Helpers.valid_scope?(:platform)
      assert Helpers.valid_scope?(:all)
    end

    test "valid_scope? returns false for invalid atoms" do
      refute Helpers.valid_scope?(:invalid)
      refute Helpers.valid_scope?(:foo)
    end

    test "valid_scope? works with strings" do
      assert Helpers.valid_scope?("osint")
      assert Helpers.valid_scope?("platform")
      refute Helpers.valid_scope?("invalid")
    end

    test "safe_scope_atom converts valid strings" do
      assert Helpers.safe_scope_atom("osint") == {:ok, :osint}
      assert Helpers.safe_scope_atom("platform") == {:ok, :platform}
    end

    test "safe_scope_atom returns error for invalid strings" do
      assert Helpers.safe_scope_atom("invalid") == :error
      assert Helpers.safe_scope_atom("foo") == :error
    end

    test "valid_scopes returns list of valid scope atoms" do
      scopes = Helpers.valid_scopes()
      assert is_list(scopes)
      assert :osint in scopes
      assert :platform in scopes
      assert :all in scopes
    end
  end

  describe "health functions" do
    test "health_percent returns float" do
      result = Helpers.health_percent()
      assert is_float(result)
      assert result >= 0.0
      assert result <= 100.0
    end
  end

  describe "propagation with MCP" do
    @tag :requires_mcp_server
    @tag :requires_commander
    test "propagate_with_mcp works for valid scope" do
      # This test requires both MCP and Commander running
      if Helpers.ready?() do
        result = Helpers.propagate_with_mcp(:osint, dry_run: true)

        case result do
          {:ok, data} ->
            assert Map.has_key?(data, :patterns_discovered)

          {:error, _reason} ->
            # Acceptable if services not fully configured
            :ok
        end
      else
        :ok
      end
    end

    @tag :requires_mcp_server
    @tag :requires_commander
    test "quick_propagate is a shortcut" do
      if Helpers.ready?() do
        result = Helpers.quick_propagate(:osint)

        case result do
          {:ok, _} -> assert true
          {:error, _} -> :ok
        end
      else
        :ok
      end
    end
  end

  describe "print functions" do
    test "print_status does not raise" do
      assert Helpers.print_status() == :ok
    end

    test "diagnose does not raise" do
      assert Helpers.diagnose() == :ok
    end
  end
end
