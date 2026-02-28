defmodule PrismaticMcp.Cooperation.ToolContractTest do
  use ExUnit.Case, async: true
  doctest PrismaticMcp.Cooperation.ToolContract

  alias PrismaticMcp.Cooperation.ToolContract

  describe "validate/2 - blackboard.write_event" do
    test "validates valid event" do
      args = %{
        event_type: "agent.started",
        session_id: "coop_123",
        agent_id: "claude-1",
        payload: %{status: "active"}
      }

      assert :ok = ToolContract.validate("blackboard.write_event", args)
    end

    test "rejects missing required fields" do
      args = %{
        event_type: "agent.started"
      }

      assert {:error, errors} = ToolContract.validate("blackboard.write_event", args)
      assert {:missing_required, "session_id"} in errors
      assert {:missing_required, "agent_id"} in errors
      assert {:missing_required, "payload"} in errors
    end

    test "rejects invalid types" do
      args = %{
        event_type: "agent.started",
        session_id: "coop_123",
        agent_id: "claude-1",
        payload: "not a map"
      }

      assert {:error, errors} = ToolContract.validate("blackboard.write_event", args)
      assert Enum.any?(errors, &match?({:type_mismatch, _}, &1))
    end
  end

  describe "validate/2 - fs.dump" do
    test "validates valid dump" do
      args = %{
        dump_id: "dump_001",
        session_id: "coop_123",
        agent_id: "claude-1",
        content: "State dump content"
      }

      assert :ok = ToolContract.validate("fs.dump", args)
    end

    test "validates with compression" do
      args = %{
        dump_id: "dump_001",
        session_id: "coop_123",
        agent_id: "claude-1",
        content: "State dump content",
        compression: "gzip"
      }

      assert :ok = ToolContract.validate("fs.dump", args)
    end

    test "rejects invalid compression type" do
      args = %{
        dump_id: "dump_001",
        session_id: "coop_123",
        agent_id: "claude-1",
        content: "State dump content",
        compression: "invalid"
      }

      assert {:error, errors} = ToolContract.validate("fs.dump", args)
      assert Enum.any?(errors, &match?({:constraint_violation, _}, &1))
    end

    test "validates redacted_fields as list of strings" do
      args = %{
        dump_id: "dump_001",
        session_id: "coop_123",
        agent_id: "claude-1",
        content: "State dump content",
        redacted_fields: ["password", "api_key"]
      }

      assert :ok = ToolContract.validate("fs.dump", args)
    end

    test "rejects invalid redacted_fields type" do
      args = %{
        dump_id: "dump_001",
        session_id: "coop_123",
        agent_id: "claude-1",
        content: "State dump content",
        redacted_fields: "not a list"
      }

      assert {:error, errors} = ToolContract.validate("fs.dump", args)
      assert Enum.any?(errors, &match?({:type_mismatch, _}, &1))
    end
  end

  describe "validate/2 - ui.note" do
    test "validates valid note" do
      args = %{
        message: "Test notification",
        severity: "info",
        agent_id: "claude-1"
      }

      assert :ok = ToolContract.validate("ui.note", args)
    end

    test "validates all severity levels" do
      severities = ["info", "warning", "error", "critical"]

      for severity <- severities do
        args = %{
          message: "Test",
          severity: severity,
          agent_id: "claude-1"
        }

        assert :ok = ToolContract.validate("ui.note", args)
      end
    end

    test "rejects invalid severity" do
      args = %{
        message: "Test",
        severity: "invalid",
        agent_id: "claude-1"
      }

      assert {:error, errors} = ToolContract.validate("ui.note", args)
      assert Enum.any?(errors, &match?({:constraint_violation, _}, &1))
    end

    test "validates optional session_id" do
      args = %{
        message: "Test",
        severity: "info",
        agent_id: "claude-1",
        session_id: "coop_123"
      }

      assert :ok = ToolContract.validate("ui.note", args)
    end

    test "validates optional timeout_ms" do
      args = %{
        message: "Test",
        severity: "info",
        agent_id: "claude-1",
        timeout_ms: 5000
      }

      assert :ok = ToolContract.validate("ui.note", args)
    end

    test "rejects timeout_ms exceeding maximum" do
      args = %{
        message: "Test",
        severity: "info",
        agent_id: "claude-1",
        timeout_ms: 500_000
      }

      assert {:error, errors} = ToolContract.validate("ui.note", args)
      assert Enum.any?(errors, &match?({:constraint_violation, _}, &1))
    end
  end

  describe "validate/2 - unknown tool" do
    test "rejects unknown tool" do
      args = %{some: "data"}

      assert {:error, [{:unknown_tool, "unknown.tool"}]} =
               ToolContract.validate("unknown.tool", args)
    end
  end

  describe "apply_defaults/2" do
    test "applies defaults for fs.dump" do
      args = %{
        dump_id: "dump_001",
        session_id: "coop_123",
        agent_id: "claude-1",
        content: "content"
      }

      result = ToolContract.apply_defaults("fs.dump", args)

      assert result.compression == "none"
      assert result.redacted_fields == []
    end

    test "does not override provided values" do
      args = %{
        dump_id: "dump_001",
        session_id: "coop_123",
        agent_id: "claude-1",
        content: "content",
        compression: "gzip",
        redacted_fields: ["password"]
      }

      result = ToolContract.apply_defaults("fs.dump", args)

      assert result.compression == "gzip"
      assert result.redacted_fields == ["password"]
    end

    test "applies defaults for ui.note" do
      args = %{
        message: "Test",
        severity: "info",
        agent_id: "claude-1"
      }

      result = ToolContract.apply_defaults("ui.note", args)

      assert result.dismissible == true
    end
  end

  describe "list_tools/0" do
    test "returns all available tools" do
      tools = ToolContract.list_tools()

      assert "blackboard.write_event" in tools
      assert "fs.dump" in tools
      assert "ui.note" in tools
      assert length(tools) == 3
    end
  end

  describe "get_schema/1" do
    test "returns schema for valid tool" do
      assert {:ok, schema} = ToolContract.get_schema("blackboard.write_event")
      assert Map.has_key?(schema, :required)
      assert Map.has_key?(schema, :types)
    end

    test "returns error for unknown tool" do
      assert {:error, :unknown_tool} = ToolContract.get_schema("unknown.tool")
    end
  end

  describe "generate_json_schema/1" do
    test "generates valid JSON schema for blackboard.write_event" do
      assert {:ok, json_schema} = ToolContract.generate_json_schema("blackboard.write_event")

      assert json_schema["$schema"] == "http://json-schema.org/draft-07/schema#"
      assert json_schema["type"] == "object"
      assert json_schema["title"] == "blackboard.write_event"
      assert is_list(json_schema["required"])
      assert is_map(json_schema["properties"])
    end

    test "includes required fields in JSON schema" do
      assert {:ok, json_schema} = ToolContract.generate_json_schema("fs.dump")

      required = json_schema["required"]
      assert "dump_id" in required
      assert "session_id" in required
      assert "agent_id" in required
      assert "content" in required
    end

    test "includes property types in JSON schema" do
      assert {:ok, json_schema} = ToolContract.generate_json_schema("ui.note")

      properties = json_schema["properties"]
      assert properties["message"]["type"] == "string"
      assert properties["severity"]["type"] == "string"
      assert properties["dismissible"]["type"] == "boolean"
    end

    test "returns error for unknown tool" do
      assert {:error, :unknown_tool} = ToolContract.generate_json_schema("unknown.tool")
    end
  end
end
