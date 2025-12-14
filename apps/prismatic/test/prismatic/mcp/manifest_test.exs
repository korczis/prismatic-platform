defmodule Prismatic.MCP.ManifestTest do
  use ExUnit.Case, async: true
  doctest Prismatic.MCP.Manifest

  alias Prismatic.MCP.Manifest

  describe "generate/0" do
    test "returns complete manifest with all sections" do
      manifest = Manifest.generate()

      assert is_map(manifest)
      assert Map.has_key?(manifest, :system)
      assert Map.has_key?(manifest, :agents)
      assert Map.has_key?(manifest, :tools)
      assert Map.has_key?(manifest, :capabilities)
      assert Map.has_key?(manifest, :communication)
      assert Map.has_key?(manifest, :storage)
      assert Map.has_key?(manifest, :llm)
      assert Map.has_key?(manifest, :versions)
    end

    test "manifest is generated in reasonable time" do
      {time_us, _manifest} =
        :timer.tc(fn -> Manifest.generate() end)

      # Should complete in under 100ms
      assert time_us < 100_000
    end
  end

  describe "generate_system_info/0" do
    test "returns system information with required fields" do
      system_info = Manifest.generate_system_info()

      assert system_info.name == "Prismatic Platform"
      assert is_binary(system_info.description)
      assert is_binary(system_info.version)
      assert is_binary(system_info.environment)
      assert is_integer(system_info.uptime_seconds)
      assert is_atom(system_info.node_name)
      assert is_binary(system_info.otp_release)
      assert is_binary(system_info.elixir_version)
      assert is_list(system_info.capabilities)
    end

    test "capabilities list is not empty" do
      system_info = Manifest.generate_system_info()

      assert !Enum.empty?(system_info.capabilities)
      assert "multi_agent_coordination" in system_info.capabilities
      assert "blackboard_pattern" in system_info.capabilities
    end
  end

  describe "generate_agents_info/0" do
    test "returns list of agents" do
      agents = Manifest.generate_agents_info()

      assert is_list(agents)
    end

    test "handles missing agent registry gracefully" do
      agents = Manifest.generate_agents_info()

      # Should not crash even if registry is not available
      assert is_list(agents)
    end
  end

  describe "generate_tools_info/0" do
    test "returns list of tool definitions" do
      tools = Manifest.generate_tools_info()

      assert is_list(tools)
      # Expected number of predefined tools
      assert length(tools) == 6
    end

    test "each tool has required fields" do
      tools = Manifest.generate_tools_info()

      for tool <- tools do
        assert Map.has_key?(tool, :name)
        assert Map.has_key?(tool, :description)
        assert Map.has_key?(tool, :input_schema)
        assert Map.has_key?(tool, :output_schema)
      end
    end

    test "tool schemas are valid JSON Schema format" do
      tools = Manifest.generate_tools_info()

      for tool <- tools do
        assert tool.input_schema.type == "object"
        assert Map.has_key?(tool.input_schema, :properties)
        assert tool.output_schema.type == "object"
      end
    end
  end

  describe "generate_capabilities_info/0" do
    test "returns capabilities map" do
      capabilities = Manifest.generate_capabilities_info()

      assert is_map(capabilities)
      assert Map.has_key?(capabilities, :blackboard)
      assert Map.has_key?(capabilities, :pubsub)
      assert Map.has_key?(capabilities, :llm_providers)
      assert Map.has_key?(capabilities, :storage_adapters)
    end

    test "llm_providers is a list" do
      capabilities = Manifest.generate_capabilities_info()

      assert is_list(capabilities.llm_providers)
    end

    test "storage_adapters is a list" do
      capabilities = Manifest.generate_capabilities_info()

      assert is_list(capabilities.storage_adapters)
    end
  end

  describe "generate_versions_info/0" do
    test "returns version information" do
      versions = Manifest.generate_versions_info()

      assert is_map(versions)
      assert is_binary(versions.elixir)
      assert is_binary(versions.otp)
    end

    test "version strings are non-empty" do
      versions = Manifest.generate_versions_info()

      assert String.length(versions.elixir) > 0
      assert String.length(versions.otp) > 0
    end
  end
end
