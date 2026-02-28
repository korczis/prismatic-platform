defmodule PrismaticCoreTest do
  use ExUnit.Case
  doctest PrismaticCore

  test "returns version" do
    version = PrismaticCore.version()
    assert is_binary(version)
    assert String.match?(version, ~r/^\d+\.\d+\.\d+/)
  end

  test "returns info with all components" do
    info = PrismaticCore.info()

    assert is_map(info)
    assert Map.has_key?(info, :version)
    assert Map.has_key?(info, :schemas)
    assert Map.has_key?(info, :behaviors)
    assert Map.has_key?(info, :utilities)

    assert is_list(info.schemas)
    assert is_list(info.behaviors)
    assert is_list(info.utilities)
  end

  test "lists schemas" do
    schemas = PrismaticCore.schemas()

    assert is_list(schemas)
    assert PrismaticCore.Schema.LLM.Agent in schemas
    assert PrismaticCore.Schema.Storage.Adapter in schemas
    assert PrismaticCore.Schema.Agent.Registry in schemas
  end

  test "lists behaviors" do
    behaviors = PrismaticCore.behaviors()

    assert is_list(behaviors)
    assert PrismaticCore.Behaviour.Storage in behaviors
    assert PrismaticCore.Behaviour.LLM in behaviors
    assert PrismaticCore.Behaviour.Agent in behaviors
  end

  test "lists utilities" do
    utilities = PrismaticCore.utilities()

    assert is_list(utilities)
    assert PrismaticCore.Utils.UUID in utilities
    assert PrismaticCore.Utils.Logging in utilities
    assert PrismaticCore.Utils.Config in utilities
    assert PrismaticCore.Utils.Telemetry in utilities
  end
end
