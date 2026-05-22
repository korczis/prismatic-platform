defmodule PrismaticEmbodiment.AvatarIdentityTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.AvatarIdentity

  describe "changeset/2" do
    test "accepts valid kebab-case handle" do
      attrs = %{"handle" => "claude-primary"}

      changeset = AvatarIdentity.changeset(%AvatarIdentity{}, attrs)
      assert changeset.valid?
    end

    test "rejects UPPERCASE handle" do
      attrs = %{"handle" => "CLAUDE-PRIMARY"}

      changeset = AvatarIdentity.changeset(%AvatarIdentity{}, attrs)
      refute changeset.valid?
      assert "must be lowercase alphanumeric with hyphens" in errors_on(changeset, :handle)
    end

    test "rejects handle with underscores" do
      attrs = %{"handle" => "claude_primary"}

      changeset = AvatarIdentity.changeset(%AvatarIdentity{}, attrs)
      refute changeset.valid?
    end

    test "rejects empty handle" do
      attrs = %{"handle" => ""}

      changeset = AvatarIdentity.changeset(%AvatarIdentity{}, attrs)
      refute changeset.valid?
    end

    test "rejects handle > 64 chars" do
      attrs = %{"handle" => String.duplicate("a", 65)}

      changeset = AvatarIdentity.changeset(%AvatarIdentity{}, attrs)
      refute changeset.valid?
    end

    test "accepts optional signature_id" do
      attrs = %{"handle" => "test-avatar", "current_persona_signature_id" => 123}

      changeset = AvatarIdentity.changeset(%AvatarIdentity{}, attrs)
      assert changeset.valid?
    end

    test "requires handle field" do
      attrs = %{}

      changeset = AvatarIdentity.changeset(%AvatarIdentity{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset, :handle)
    end
  end

  defp errors_on(changeset, field) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.reduce([], fn {key, errors}, acc ->
      if key == field, do: errors ++ acc, else: acc
    end)
  end
end
