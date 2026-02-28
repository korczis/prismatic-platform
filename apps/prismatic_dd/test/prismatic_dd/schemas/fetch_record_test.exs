defmodule PrismaticDd.Schemas.FetchRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.FetchRecord

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "forbes-cz",
        source_id: "rank-1",
        raw_data: %{"name" => "Test Person", "rank" => 1},
        content_hash: "abc123def456",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all fields" do
      attrs = %{
        source_group: "parliament",
        source_adapter: "parliament",
        source_id: "mp-123",
        raw_data: %{"name" => "Test MP", "party" => "ODS"},
        content_hash: "hash123",
        fetched_at: DateTime.utc_now(),
        fetch_version: 3,
        status: "loaded",
        load_run_id: Ecto.UUID.generate()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid without source_group" do
      attrs = %{
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_group
    end

    test "invalid without source_adapter" do
      attrs = %{
        source_group: "forbes",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_adapter
    end

    test "invalid without source_id" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "test",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).source_id
    end

    test "raw_data defaults to empty map when omitted" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "test",
        source_id: "1",
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      # raw_data has a default of %{} in schema, so omitting it is valid
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :raw_data) == %{}
    end

    test "invalid without content_hash" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).content_hash
    end

    test "invalid without fetched_at" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash"
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).fetched_at
    end

    test "all valid statuses accepted" do
      base = %{
        source_group: "forbes",
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      Enum.each(~w(pending loaded failed skipped), fn status ->
        changeset = FetchRecord.changeset(%FetchRecord{}, Map.put(base, :status, status))
        assert changeset.valid?, "Status #{status} should be valid"
      end)
    end

    test "invalid status rejected" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now(),
        status: "invalid_status"
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).status
    end

    test "invalid source_group rejected" do
      attrs = %{
        source_group: "invalid_group",
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).source_group
    end

    test "default status is pending" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :status) == "pending"
    end

    test "default fetch_version is 1" do
      attrs = %{
        source_group: "forbes",
        source_adapter: "test",
        source_id: "1",
        raw_data: %{},
        content_hash: "hash",
        fetched_at: DateTime.utc_now()
      }

      changeset = FetchRecord.changeset(%FetchRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :fetch_version) == 1
    end
  end

  describe "compute_hash/1" do
    test "returns hex-encoded SHA256 hash" do
      hash = FetchRecord.compute_hash(%{"key" => "value"})
      assert is_binary(hash)
      assert String.match?(hash, ~r/^[a-f0-9]{64}$/)
    end

    test "same input produces same hash" do
      data = %{"name" => "Test", "rank" => 1}
      hash1 = FetchRecord.compute_hash(data)
      hash2 = FetchRecord.compute_hash(data)
      assert hash1 == hash2
    end

    test "different input produces different hash" do
      hash1 = FetchRecord.compute_hash(%{"a" => 1})
      hash2 = FetchRecord.compute_hash(%{"a" => 2})
      assert hash1 != hash2
    end

    test "hash is deterministic for complex nested data" do
      data = %{
        "name" => "Test",
        "attributes" => %{"inner" => [1, 2, 3]},
        "tags" => ["a", "b"]
      }

      hash1 = FetchRecord.compute_hash(data)
      hash2 = FetchRecord.compute_hash(data)
      assert hash1 == hash2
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
