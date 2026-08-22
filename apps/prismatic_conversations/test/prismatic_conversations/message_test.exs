defmodule PrismaticConversations.MessageTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.Message

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{conversation_id: Ecto.UUID.generate(), role: "user"}

      changeset = Message.changeset(%Message{}, attrs)
      assert changeset.valid?
    end

    test "invalid without conversation_id" do
      changeset = Message.changeset(%Message{}, %{role: "user"})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).conversation_id
    end

    test "invalid without role" do
      changeset = Message.changeset(%Message{}, %{conversation_id: Ecto.UUID.generate()})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).role
    end

    test "all valid roles accepted" do
      base = %{conversation_id: Ecto.UUID.generate()}

      Enum.each(Message.roles(), fn role ->
        changeset = Message.changeset(%Message{}, Map.put(base, :role, role))
        assert changeset.valid?, "role #{role} should be valid"
      end)
    end

    test "invalid role rejected" do
      attrs = %{conversation_id: Ecto.UUID.generate(), role: "narrator"}

      changeset = Message.changeset(%Message{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).role
    end

    test "accepts a parent_id for DAG construction" do
      attrs = %{
        conversation_id: Ecto.UUID.generate(),
        role: "assistant",
        parent_id: Ecto.UUID.generate(),
        branch_path: "0.1"
      }

      changeset = Message.changeset(%Message{}, attrs)
      assert changeset.valid?
    end

    test "is_active_branch defaults to true" do
      attrs = %{conversation_id: Ecto.UUID.generate(), role: "user"}

      changeset = Message.changeset(%Message{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :is_active_branch) == true
    end

    test "default status is unknown" do
      attrs = %{conversation_id: Ecto.UUID.generate(), role: "user"}

      changeset = Message.changeset(%Message{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :status) == "unknown"
    end
  end

  describe "roles/0" do
    test "includes tool and unknown for forward compatibility" do
      assert "tool" in Message.roles()
      assert "unknown" in Message.roles()
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
