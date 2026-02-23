defmodule PrismaticWeb.DevToolTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DevTool
  alias PrismaticWeb.DevTools.Coverage

  describe "behaviour callbacks" do
    test "Coverage implements all required callbacks" do
      module = Coverage

      assert function_exported?(module, :get_config, 0)
      assert function_exported?(module, :get_summary, 0)
      assert function_exported?(module, :refresh, 0)
    end

    test "get_config returns expected shape" do
      config = Coverage.get_config()

      assert is_map(config)
      assert Map.has_key?(config, :slug)
      assert Map.has_key?(config, :title)
      assert Map.has_key?(config, :icon)
      assert Map.has_key?(config, :description)

      assert is_binary(config.slug)
      assert is_binary(config.title)
      assert is_binary(config.icon)
      assert is_binary(config.description)
    end
  end

  describe "validate_config/1 - config shape" do
    test "Coverage config has valid slug format" do
      config = Coverage.get_config()
      assert config.slug =~ ~r/^[a-z0-9-]+$/
    end

    test "Coverage config has hero icon" do
      config = Coverage.get_config()
      assert String.starts_with?(config.icon, "hero-")
    end
  end

  describe "__after_compile__/2 integration" do
    test "DevTool module defines __after_compile__" do
      assert function_exported?(DevTool, :__after_compile__, 2)
    end
  end
end
