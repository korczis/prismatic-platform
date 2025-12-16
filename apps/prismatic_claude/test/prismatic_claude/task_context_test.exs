defmodule PrismaticClaude.TaskContextTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.TaskContext

  describe "struct creation" do
    test "creates task context with required fields" do
      context = %TaskContext{
        uuid: "test-uuid",
        content: "test content",
        origin: "test",
        purpose: "testing",
        temperature: 0.7,
        metadata: %{},
        traces: [],
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert context.uuid == "test-uuid"
      assert context.content == "test content"
      assert context.origin == "test"
      assert context.purpose == "testing"
      assert context.temperature == 0.7
      assert is_map(context.metadata)
      assert is_list(context.traces)
      assert %DateTime{} = context.created_at
    end

    test "supports default values" do
      context = %TaskContext{
        uuid: "test",
        content: "test",
        origin: "test",
        purpose: "test"
      }

      assert context.uuid == "test"
    end
  end

  describe "validation" do
    test "accepts valid task context" do
      context = %TaskContext{
        uuid: PrismaticClaude.UuidV4.uuid4(),
        content: "Test content",
        origin: "api",
        purpose: "chat",
        temperature: 0.5,
        metadata: %{key: "value"},
        traces: [],
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert is_binary(context.uuid)
      assert String.length(context.uuid) == 36
    end
  end
end
