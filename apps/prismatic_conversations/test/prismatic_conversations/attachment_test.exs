defmodule PrismaticConversations.AttachmentTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.Attachment

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{conversation_id: Ecto.UUID.generate(), availability: "available"}

      changeset = Attachment.changeset(%Attachment{}, attrs)
      assert changeset.valid?
    end

    test "invalid without conversation_id" do
      changeset = Attachment.changeset(%Attachment{}, %{availability: "available"})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).conversation_id
    end

    test "all valid availabilities accepted" do
      base = %{conversation_id: Ecto.UUID.generate()}

      Enum.each(Attachment.availabilities(), fn availability ->
        changeset = Attachment.changeset(%Attachment{}, Map.put(base, :availability, availability))
        assert changeset.valid?, "availability #{availability} should be valid"
      end)
    end

    test "invalid availability rejected" do
      attrs = %{conversation_id: Ecto.UUID.generate(), availability: "teleported"}

      changeset = Attachment.changeset(%Attachment{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).availability
    end

    test "default availability is unknown" do
      changeset = Attachment.changeset(%Attachment{}, %{conversation_id: Ecto.UUID.generate()})
      assert Ecto.Changeset.get_field(changeset, :availability) == "unknown"
    end

    test "an attachment not exported by the provider is representable, not silently dropped" do
      attrs = %{
        conversation_id: Ecto.UUID.generate(),
        availability: "unavailable_not_exported",
        original_filename: "screenshot.png",
        provider_asset_id: "file-abc123"
      }

      changeset = Attachment.changeset(%Attachment{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :raw_blob_sha256) == nil
    end
  end

  describe "availabilities/0" do
    test "distinguishes not-exported from expired (mission §14)" do
      assert "unavailable_not_exported" in Attachment.availabilities()
      assert "unavailable_expired" in Attachment.availabilities()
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
