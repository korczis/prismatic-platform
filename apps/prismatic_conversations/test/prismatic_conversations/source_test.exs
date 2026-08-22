defmodule PrismaticConversations.SourceTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.Source

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{provider: "openai", provider_variant: "chatgpt_export", source_kind: "export"}

      changeset = Source.changeset(%Source{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all fields" do
      attrs = %{
        provider: "anthropic",
        provider_variant: "claude_code_local",
        account_ref: "korczis@gmail.com",
        workspace_ref: "prismatic-platform",
        external_id: "session-123",
        source_kind: "local_session",
        capabilities: %{"bulk_import" => true},
        first_seen_at: DateTime.utc_now(),
        last_seen_at: DateTime.utc_now(),
        metadata: %{"note" => "test"}
      }

      changeset = Source.changeset(%Source{}, attrs)
      assert changeset.valid?
    end

    test "invalid without provider" do
      attrs = %{provider_variant: "chatgpt_export", source_kind: "export"}

      changeset = Source.changeset(%Source{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).provider
    end

    test "invalid without provider_variant" do
      attrs = %{provider: "openai", source_kind: "export"}

      changeset = Source.changeset(%Source{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).provider_variant
    end

    test "invalid without source_kind" do
      attrs = %{provider: "openai", provider_variant: "chatgpt_export"}

      changeset = Source.changeset(%Source{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_kind
    end

    test "all valid source_kinds accepted" do
      base = %{provider: "openai", provider_variant: "chatgpt_export"}

      Enum.each(Source.source_kinds(), fn kind ->
        changeset = Source.changeset(%Source{}, Map.put(base, :source_kind, kind))
        assert changeset.valid?, "source_kind #{kind} should be valid"
      end)
    end

    test "invalid source_kind rejected" do
      attrs = %{provider: "openai", provider_variant: "chatgpt_export", source_kind: "not_a_kind"}

      changeset = Source.changeset(%Source{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).source_kind
    end

    test "capabilities and metadata default to empty maps when omitted" do
      attrs = %{provider: "openai", provider_variant: "chatgpt_export", source_kind: "export"}

      changeset = Source.changeset(%Source{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :capabilities) == %{}
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end
  end

  describe "source_kinds/0" do
    test "returns the expected set of source kinds" do
      assert Source.source_kinds() == ~w(export api local_session generic_file)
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
