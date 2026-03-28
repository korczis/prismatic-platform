defmodule PrismaticWeb.Schemas.LlmConversationsTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Schemas.LlmConversations

  test "module is loaded" do
    assert Code.ensure_loaded?(LlmConversations)
  end

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        agent_ref: "test-agent-001",
        title: "Test Conversation"
      }

      changeset = LlmConversations.changeset(%LlmConversations{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset missing required fields" do
      changeset = LlmConversations.changeset(%LlmConversations{}, %{})
      refute changeset.valid?
      assert %{agent_ref: ["can't be blank"]} = errors_on(changeset)
      assert %{title: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates agent_ref length" do
      attrs = %{
        agent_ref: String.duplicate("a", 256),
        title: "Test"
      }

      changeset = LlmConversations.changeset(%LlmConversations{}, attrs)
      refute changeset.valid?
    end

    test "validates title length" do
      attrs = %{
        agent_ref: "agent-001",
        title: String.duplicate("a", 256)
      }

      changeset = LlmConversations.changeset(%LlmConversations{}, attrs)
      refute changeset.valid?
    end

    test "accepts optional tags" do
      attrs = %{
        agent_ref: "agent-001",
        title: "Test",
        tags: ["osint", "research"]
      }

      changeset = LlmConversations.changeset(%LlmConversations{}, attrs)
      assert changeset.valid?
    end

    test "accepts optional status" do
      attrs = %{
        agent_ref: "agent-001",
        title: "Test",
        status: :archived
      }

      changeset = LlmConversations.changeset(%LlmConversations{}, attrs)
      assert changeset.valid?
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
