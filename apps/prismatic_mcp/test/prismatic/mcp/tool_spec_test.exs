defmodule Prismatic.MCP.ToolSpecTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.ToolSpec

  describe "new/4" do
    test "creates a spec with default values" do
      spec = ToolSpec.new("test.tool", "A test tool", fn _ -> {:ok, %{}} end)

      assert spec.name == "test.tool"
      assert spec.summary == "A test tool"
      assert spec.read_only? == true
      assert spec.dangerous? == false
      assert spec.timeout_ms == 30_000
      assert spec.auth_scope == "mcp:read"
      assert spec.audit_class == :log
      assert spec.tags == []
    end

    test "infers category from name prefix" do
      assert ToolSpec.new("platform.describe", "x", fn _ -> {:ok, %{}} end).category == :platform
      assert ToolSpec.new("runtime.health", "x", fn _ -> {:ok, %{}} end).category == :runtime
      assert ToolSpec.new("session.get", "x", fn _ -> {:ok, %{}} end).category == :session

      assert ToolSpec.new("development.compile", "x", fn _ -> {:ok, %{}} end).category ==
               :development
    end

    test "falls back to :platform for unknown category prefix" do
      spec = ToolSpec.new("unknown_prefix.tool", "x", fn _ -> {:ok, %{}} end)
      assert spec.category == :platform
    end

    test "accepts override options" do
      spec =
        ToolSpec.new("bb.write", "Write", fn _ -> {:ok, %{}} end,
          read_only?: false,
          dangerous?: true,
          timeout_ms: 5_000,
          auth_scope: "mcp:admin",
          audit_class: :persist,
          tags: ["mutating", "dangerous"]
        )

      assert spec.read_only? == false
      assert spec.dangerous? == true
      assert spec.timeout_ms == 5_000
      assert spec.auth_scope == "mcp:admin"
      assert spec.audit_class == :persist
      assert spec.tags == ["mutating", "dangerous"]
    end

    test "accepts {module, function} handler" do
      spec = ToolSpec.new("test.mfa", "MFA handler", {String, :upcase})
      assert spec.handler == {String, :upcase}
    end
  end

  describe "to_mcp_tool/1" do
    test "converts to MCP protocol format" do
      spec =
        ToolSpec.new("platform.describe", "Describe platform", fn _ -> {:ok, %{}} end,
          input_schema: %{
            "type" => "object",
            "properties" => %{
              "verbose" => %{"type" => "boolean"}
            }
          }
        )

      mcp = ToolSpec.to_mcp_tool(spec)

      assert mcp["name"] == "platform.describe"
      assert mcp["description"] == "Describe platform"
      assert mcp["inputSchema"]["type"] == "object"
      assert mcp["inputSchema"]["properties"]["verbose"]["type"] == "boolean"
    end
  end

  describe "metadata/1" do
    test "returns metadata without handler" do
      spec =
        ToolSpec.new("test.tool", "Test", fn _ -> {:ok, %{}} end,
          dangerous?: true,
          tags: ["test"]
        )

      meta = ToolSpec.metadata(spec)

      assert meta.name == "test.tool"
      assert meta.summary == "Test"
      assert meta.dangerous? == true
      assert meta.tags == ["test"]
      refute Map.has_key?(meta, :handler)
    end
  end

  describe "to_openapi_schema/1" do
    test "converts to OpenApiSpex-compatible format" do
      spec =
        ToolSpec.new("test.tool", "Test tool", fn _ -> {:ok, %{}} end,
          input_schema: %{
            "type" => "object",
            "properties" => %{
              "name" => %{"type" => "string", "description" => "A name"},
              "count" => %{"type" => "integer", "description" => "A count"}
            }
          }
        )

      schema = ToolSpec.to_openapi_schema(spec)

      assert schema.title == "test.tool"
      assert schema.description == "Test tool"
      assert schema.type == :object
      assert schema.properties[:name].type == :string
      assert schema.properties[:count].type == :integer
    end
  end
end
