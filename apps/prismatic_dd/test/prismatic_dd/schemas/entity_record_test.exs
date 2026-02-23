defmodule PrismaticDd.Schemas.EntityRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.EntityRecord

  # ---------------------------------------------------------------------------
  # changeset/2 - valid data
  # ---------------------------------------------------------------------------

  describe "changeset/2 with valid data" do
    test "valid changeset with required fields" do
      attrs = %{type: "person", name: "Test Entity", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all fields" do
      attrs = %{
        type: "person",
        name: "Test Entity",
        source_group: "parliament",
        source_id: "src-123",
        content_hash: "abc123def456",
        fetch_version: 2,
        status: "active",
        identifiers: %{"ico" => "12345678"},
        attributes: %{"net_worth" => 1_000_000},
        metadata: %{"last_checked" => "2026-01-01"}
      }

      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
    end

    test "valid with all allowed type values" do
      for type <- ~w(person company domain asset document) do
        attrs = %{type: type, name: "Test #{type}", source_group: "forbes"}
        changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
        assert changeset.valid?, "Expected valid for type: #{type}"
      end
    end

    test "valid with all allowed source groups" do
      for group <- EntityRecord.source_groups() do
        attrs = %{type: "person", name: "Test", source_group: group}
        changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
        assert changeset.valid?, "Expected valid for source_group: #{group}"
      end
    end

    test "valid with all allowed statuses" do
      for status <- ~w(active stale archived merged) do
        attrs = %{type: "person", name: "Test", source_group: "forbes", status: status}
        changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
        assert changeset.valid?, "Expected valid for status: #{status}"
      end
    end

    test "allows updating existing record" do
      existing = %EntityRecord{type: "person", name: "Original", source_group: "forbes"}
      changeset = EntityRecord.changeset(existing, %{name: "Updated Name"})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :name) == "Updated Name"
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - required fields validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 required fields" do
    test "invalid without type" do
      attrs = %{name: "Test", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).type
    end

    test "invalid without name" do
      attrs = %{type: "person", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).name
    end

    test "invalid without source_group" do
      attrs = %{type: "person", name: "Test"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_group
    end

    test "invalid with empty map" do
      changeset = EntityRecord.changeset(%EntityRecord{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert "can't be blank" in errors.type
      assert "can't be blank" in errors.name
      assert "can't be blank" in errors.source_group
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - type validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 type validation" do
    test "invalid with unrecognized type" do
      attrs = %{type: "organization", name: "Test", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).type
    end

    test "invalid with empty string type" do
      attrs = %{type: "", name: "Test", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid with numeric type" do
      attrs = %{type: "123", name: "Test", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).type
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - source_group validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 source_group validation" do
    test "invalid with unrecognized source_group" do
      attrs = %{type: "person", name: "Test", source_group: "invalid_group"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).source_group
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - status validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 status validation" do
    test "invalid with unrecognized status" do
      attrs = %{type: "person", name: "Test", source_group: "forbes", status: "deleted"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).status
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - name length validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 name length validation" do
    test "invalid with empty name" do
      attrs = %{type: "person", name: "", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with name at maximum length (500)" do
      attrs = %{type: "person", name: String.duplicate("a", 500), source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid with name exceeding max length" do
      attrs = %{type: "person", name: String.duplicate("a", 501), source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with single character name" do
      attrs = %{type: "person", name: "A", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - default values
  # ---------------------------------------------------------------------------

  describe "changeset/2 defaults" do
    test "defaults status to active" do
      attrs = %{type: "person", name: "Minimal", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :status) == "active"
    end

    test "defaults fetch_version to 1" do
      attrs = %{type: "person", name: "Minimal", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :fetch_version) == 1
    end

    test "defaults identifiers to empty map" do
      attrs = %{type: "person", name: "Minimal", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :identifiers) == %{}
    end

    test "defaults attributes to empty map" do
      attrs = %{type: "person", name: "Minimal", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :attributes) == %{}
    end

    test "defaults metadata to empty map" do
      attrs = %{type: "person", name: "Minimal", source_group: "forbes"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end
  end

  # ---------------------------------------------------------------------------
  # source_groups/0
  # ---------------------------------------------------------------------------

  describe "source_groups/0" do
    test "returns list of valid source group strings" do
      groups = EntityRecord.source_groups()
      assert is_list(groups)
      assert "forbes" in groups
      assert "parliament" in groups
      assert "senate" in groups
      assert "local_gov" in groups
      assert "sanctions" in groups
      assert "pep" in groups
      assert "top_firms" in groups
      assert "ares_sweep" in groups
      assert "isir" in groups
      assert "court_parties" in groups
    end

    test "contains exactly 10 groups" do
      assert length(EntityRecord.source_groups()) == 10
    end
  end

  # ---------------------------------------------------------------------------
  # entity_types/0
  # ---------------------------------------------------------------------------

  describe "entity_types/0" do
    test "returns list of valid entity type strings" do
      types = EntityRecord.entity_types()
      assert is_list(types)
      assert "person" in types
      assert "company" in types
      assert "domain" in types
      assert "asset" in types
      assert "document" in types
    end

    test "contains exactly 5 types" do
      assert length(EntityRecord.entity_types()) == 5
    end
  end

  # ---------------------------------------------------------------------------
  # compute_content_hash/1
  # ---------------------------------------------------------------------------

  describe "compute_content_hash/1" do
    test "returns hex-encoded SHA256 hash" do
      hash = EntityRecord.compute_content_hash(%{"key" => "value"})
      assert is_binary(hash)
      assert String.match?(hash, ~r/^[a-f0-9]{64}$/)
    end

    test "same input produces same hash (deterministic)" do
      attrs = %{"name" => "Test", "rank" => 1}
      hash1 = EntityRecord.compute_content_hash(attrs)
      hash2 = EntityRecord.compute_content_hash(attrs)
      assert hash1 == hash2
    end

    test "different input produces different hash" do
      hash1 = EntityRecord.compute_content_hash(%{"name" => "Alice"})
      hash2 = EntityRecord.compute_content_hash(%{"name" => "Bob"})
      assert hash1 != hash2
    end

    test "empty map produces valid hash" do
      hash = EntityRecord.compute_content_hash(%{})
      assert is_binary(hash)
      assert String.match?(hash, ~r/^[a-f0-9]{64}$/)
    end

    test "nested maps produce consistent hashes" do
      attrs = %{"a" => %{"b" => %{"c" => 1}}}
      hash1 = EntityRecord.compute_content_hash(attrs)
      hash2 = EntityRecord.compute_content_hash(attrs)
      assert hash1 == hash2
    end

    test "hash length is exactly 64 characters (SHA256)" do
      hash = EntityRecord.compute_content_hash(%{"test" => true})
      assert String.length(hash) == 64
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
