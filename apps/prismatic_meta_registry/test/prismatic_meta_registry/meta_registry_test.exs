defmodule PrismaticMetaRegistry.MetaRegistryTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for PrismaticMetaRegistry.MetaRegistry.

  Tests the Entity struct creation and module-level functions that do not
  require the GenServer to be running.
  """

  alias PrismaticMetaRegistry.Entity

  describe "Entity.new/4" do
    test "creates an entity with correct fields" do
      entity = Entity.new(:osint_tool, "test-tool", SomeModule, %{
        name: "Test Tool",
        description: "A test OSINT tool",
        tags: ["test", "osint"]
      })

      assert entity.type == :osint_tool
      assert entity.slug == "test-tool"
      assert entity.name == "Test Tool"
      assert entity.description == "A test OSINT tool"
      assert entity.module == SomeModule
      assert entity.tags == ["test", "osint"]
      assert %DateTime{} = entity.registered_at
    end

    test "uses slug as name when name not provided" do
      entity = Entity.new(:agent, "my-agent", nil, %{})

      assert entity.name == "my-agent"
      assert entity.description == ""
      assert entity.tags == []
      assert entity.capabilities == [] || is_list(entity.capabilities)
    end
  end

  describe "MetaRegistry module exports" do
    test "exports GenServer start_link" do
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :start_link, 0)
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :start_link, 1)
    end

    test "exports ETS-based read functions" do
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :get_entity, 2)
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :get_all_entities, 0)
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :get_all_entities, 1)
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :find_by_capability, 1)
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :find_by_tag, 1)
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :search_entities, 1)
    end
  end
end
