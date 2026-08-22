defmodule PrismaticConversations.ContentBlockTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.ContentBlock

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{message_id: Ecto.UUID.generate(), kind: "text", position: 0}

      changeset = ContentBlock.changeset(%ContentBlock{}, attrs)
      assert changeset.valid?
    end

    test "invalid without message_id" do
      changeset = ContentBlock.changeset(%ContentBlock{}, %{kind: "text", position: 0})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).message_id
    end

    test "invalid without kind" do
      changeset = ContentBlock.changeset(%ContentBlock{}, %{message_id: Ecto.UUID.generate(), position: 0})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).kind
    end

    test "invalid without position" do
      changeset = ContentBlock.changeset(%ContentBlock{}, %{message_id: Ecto.UUID.generate(), kind: "text"})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).position
    end

    test "all valid kinds accepted, including unknown for forward compatibility" do
      base = %{message_id: Ecto.UUID.generate(), position: 0}

      Enum.each(ContentBlock.kinds(), fn kind ->
        changeset = ContentBlock.changeset(%ContentBlock{}, Map.put(base, :kind, kind))
        assert changeset.valid?, "kind #{kind} should be valid"
      end)
    end

    test "invalid kind rejected" do
      attrs = %{message_id: Ecto.UUID.generate(), kind: "holographic_projection", position: 0}

      changeset = ContentBlock.changeset(%ContentBlock{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).kind
    end

    test "rejects negative position" do
      attrs = %{message_id: Ecto.UUID.generate(), kind: "text", position: -1}

      changeset = ContentBlock.changeset(%ContentBlock{}, attrs)
      refute changeset.valid?
      assert "must be greater than or equal to 0" in errors_on(changeset).position
    end

    test "unknown content preserves raw provider payload in data" do
      raw_payload = %{"weird_field" => "value_from_future_provider_version"}
      attrs = %{message_id: Ecto.UUID.generate(), kind: "unknown", position: 0, data: raw_payload}

      changeset = ContentBlock.changeset(%ContentBlock{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :data) == raw_payload
    end
  end

  describe "kinds/0" do
    test "unknown is a valid kind so unrecognized content is never dropped" do
      assert "unknown" in ContentBlock.kinds()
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
