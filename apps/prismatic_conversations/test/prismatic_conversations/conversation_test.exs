defmodule PrismaticConversations.ConversationTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.Conversation

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        provider: "openai",
        source_id: Ecto.UUID.generate(),
        first_observed_at: DateTime.utc_now(),
        last_observed_at: DateTime.utc_now()
      }

      changeset = Conversation.changeset(%Conversation{}, attrs)
      assert changeset.valid?
    end

    test "invalid without provider" do
      attrs = %{
        source_id: Ecto.UUID.generate(),
        first_observed_at: DateTime.utc_now(),
        last_observed_at: DateTime.utc_now()
      }

      changeset = Conversation.changeset(%Conversation{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).provider
    end

    test "invalid without source_id" do
      attrs = %{
        provider: "openai",
        first_observed_at: DateTime.utc_now(),
        last_observed_at: DateTime.utc_now()
      }

      changeset = Conversation.changeset(%Conversation{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_id
    end

    test "invalid without first_observed_at" do
      attrs = %{
        provider: "openai",
        source_id: Ecto.UUID.generate(),
        last_observed_at: DateTime.utc_now()
      }

      changeset = Conversation.changeset(%Conversation{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).first_observed_at
    end

    test "all valid states accepted" do
      base = %{
        provider: "openai",
        source_id: Ecto.UUID.generate(),
        first_observed_at: DateTime.utc_now(),
        last_observed_at: DateTime.utc_now()
      }

      Enum.each(Conversation.states(), fn state ->
        changeset = Conversation.changeset(%Conversation{}, Map.put(base, :state, state))
        assert changeset.valid?, "state #{state} should be valid"
      end)
    end

    test "invalid state rejected" do
      attrs = %{
        provider: "openai",
        source_id: Ecto.UUID.generate(),
        first_observed_at: DateTime.utc_now(),
        last_observed_at: DateTime.utc_now(),
        state: "vanished"
      }

      changeset = Conversation.changeset(%Conversation{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).state
    end

    test "default state is present" do
      attrs = %{
        provider: "openai",
        source_id: Ecto.UUID.generate(),
        first_observed_at: DateTime.utc_now(),
        last_observed_at: DateTime.utc_now()
      }

      changeset = Conversation.changeset(%Conversation{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :state) == "present"
    end
  end

  describe "states/0" do
    test "distinguishes missing-from-export from confirmed-deleted (mission §12)" do
      assert "not_observed" in Conversation.states()
      assert "deleted_confirmed" in Conversation.states()
      assert "unknown" in Conversation.states()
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
