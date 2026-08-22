defmodule PrismaticConversations.ImportRunTest do
  use ExUnit.Case, async: true

  alias PrismaticConversations.ImportRun

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{source_id: Ecto.UUID.generate()}

      changeset = ImportRun.changeset(%ImportRun{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all fields" do
      attrs = %{
        source_id: Ecto.UUID.generate(),
        status: "completed",
        source_hash: "abc123",
        parser_version: "chatgpt_export/v1",
        schema_version: "canonical/v1",
        dry_run: true,
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        stats: %{"conversations_seen" => 100},
        error: nil
      }

      changeset = ImportRun.changeset(%ImportRun{}, attrs)
      assert changeset.valid?
    end

    test "invalid without source_id" do
      changeset = ImportRun.changeset(%ImportRun{}, %{})
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_id
    end

    test "all valid statuses accepted" do
      base = %{source_id: Ecto.UUID.generate()}

      Enum.each(ImportRun.statuses(), fn status ->
        changeset = ImportRun.changeset(%ImportRun{}, Map.put(base, :status, status))
        assert changeset.valid?, "status #{status} should be valid"
      end)
    end

    test "invalid status rejected" do
      attrs = %{source_id: Ecto.UUID.generate(), status: "bogus"}

      changeset = ImportRun.changeset(%ImportRun{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).status
    end

    test "default status is pending" do
      changeset = ImportRun.changeset(%ImportRun{}, %{source_id: Ecto.UUID.generate()})
      assert Ecto.Changeset.get_field(changeset, :status) == "pending"
    end

    test "default dry_run is false" do
      changeset = ImportRun.changeset(%ImportRun{}, %{source_id: Ecto.UUID.generate()})
      assert Ecto.Changeset.get_field(changeset, :dry_run) == false
    end
  end

  describe "statuses/0" do
    test "returns the expected lifecycle" do
      assert ImportRun.statuses() == ~w(pending running completed partial failed)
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
