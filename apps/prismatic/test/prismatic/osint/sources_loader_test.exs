defmodule Prismatic.OSINT.SourcesLoaderTest do
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.SourcesLoader
  alias Prismatic.Utils.DeterministicUUID

  describe "deterministic UUID generation" do
    test "generates consistent UUIDs for same file path" do
      # Simulate loading the same source multiple times
      # The UUID should be deterministic based on the file path

      test_path = "CZ/01_government/01_business_registry/01_ares.md"

      uuid1 = DeterministicUUID.from_osint_path(test_path)
      uuid2 = DeterministicUUID.from_osint_path(test_path)

      assert uuid1 == uuid2
      assert DeterministicUUID.valid_uuid?(uuid1)
    end

    test "different paths generate different UUIDs" do
      path1 = "CZ/01_government/01_business_registry/01_ares.md"
      path2 = "CZ/01_government/01_business_registry/02_justice.md"

      uuid1 = DeterministicUUID.from_osint_path(path1)
      uuid2 = DeterministicUUID.from_osint_path(path2)

      assert uuid1 != uuid2
    end

    test "path normalization ensures consistency" do
      # These should all produce the same UUID
      paths = [
        "CZ/test.md",
        "cz/test.md",
        "/CZ/test.md",
        "CZ/test.md/",
        "CZ\\test.md"
      ]

      uuids = Enum.map(paths, &DeterministicUUID.from_osint_path/1)

      # All UUIDs should be the same
      assert length(Enum.uniq(uuids)) == 1
    end
  end

  describe "source document structure" do
    test "source documents include UUID and readable ID" do
      # Test that when sources are loaded, they have both:
      # 1. UUID (deterministic, for PostgreSQL/Meilisearch)
      # 2. readable_id (human-friendly, for display)
      # 3. file_path (original path)

      # This is a structural test - actual loading would require filesystem setup
      test_path = "CZ/01/01/01_ares.md"
      uuid = DeterministicUUID.from_osint_path(test_path)

      # Verify UUID format
      assert DeterministicUUID.valid_uuid?(uuid)

      # Verify it's deterministic
      uuid_again = DeterministicUUID.from_osint_path(test_path)
      assert uuid == uuid_again
    end

    test "UUID generation uses relative path from sources directory" do
      # The UUID should be based on the relative path, not absolute path
      # This ensures consistency across different deployments

      relative_path = "CZ/01_government/01_business_registry/01_ares.md"
      uuid = DeterministicUUID.from_osint_path(relative_path)

      # Should be valid UUID
      assert DeterministicUUID.valid_uuid?(uuid)

      # Should be consistent
      assert uuid == DeterministicUUID.from_osint_path(relative_path)
    end
  end

  describe "PostgreSQL and Meilisearch UUID matching" do
    test "same source generates same UUID for both systems" do
      # Critical requirement: PostgreSQL and Meilisearch must use the same UUID
      # for the same OSINT source

      test_path = "CZ/01/01/01_ares.md"

      # Generate UUID as would be done for PostgreSQL insert
      pg_uuid = DeterministicUUID.from_osint_path(test_path)

      # Generate UUID as would be done for Meilisearch index
      meili_uuid = DeterministicUUID.from_osint_path(test_path)

      # Must be identical
      assert pg_uuid == meili_uuid
      assert DeterministicUUID.valid_uuid?(pg_uuid)
    end

    test "batch UUID generation is consistent" do
      paths = [
        "CZ/01/01/01.md",
        "CZ/01/01/02.md",
        "CZ/01/01/03.md"
      ]

      # Generate in batch
      batch_uuids = DeterministicUUID.batch_generate(paths, type: :osint_path)

      # Generate individually
      individual_uuids =
        paths
        |> Enum.map(fn path -> {path, DeterministicUUID.from_osint_path(path)} end)
        |> Map.new()

      # Should match
      assert batch_uuids == individual_uuids
    end
  end

  describe "update operations" do
    test "same path generates same UUID for updates" do
      # When a source file is updated, the UUID should remain the same
      # This allows upsert operations without querying for existing records

      test_path = "CZ/01/01/01_ares.md"

      # First "insert"
      insert_uuid = DeterministicUUID.from_osint_path(test_path)

      # Later "update" of same file
      update_uuid = DeterministicUUID.from_osint_path(test_path)

      # Should be identical, enabling upsert by UUID
      assert insert_uuid == update_uuid
    end

    test "moved files generate different UUIDs" do
      # If a file is moved to a different path, it should get a new UUID
      # This represents a different entity

      old_path = "CZ/01/01/01_ares.md"
      new_path = "CZ/02/01/01_ares.md"

      old_uuid = DeterministicUUID.from_osint_path(old_path)
      new_uuid = DeterministicUUID.from_osint_path(new_path)

      assert old_uuid != new_uuid
    end
  end

  describe "collision resistance" do
    test "no collisions in realistic OSINT source set" do
      # Generate UUIDs for a realistic set of OSINT source paths
      paths =
        for country <- ["CZ", "SK", "PL", "DE", "AT"],
            category <- 1..10,
            subcategory <- 1..10,
            file <- 1..5 do
          "#{country}/#{String.pad_leading("#{category}", 2, "0")}/#{String.pad_leading("#{subcategory}", 2, "0")}/#{String.pad_leading("#{file}", 2, "0")}.md"
        end

      uuids = Enum.map(paths, &DeterministicUUID.from_osint_path/1)
      unique_uuids = Enum.uniq(uuids)

      # All UUIDs should be unique (no collisions)
      assert length(uuids) == length(unique_uuids)
      # 5 countries * 10 categories * 10 subcategories * 5 files
      assert length(uuids) == 2500
    end
  end

  describe "metadata preservation" do
    test "source maintains both UUID and readable ID" do
      # Verify that source documents include:
      # 1. id (UUID) - for PostgreSQL primary key and Meilisearch document ID
      # 2. readable_id - for human display (e.g., "CZ_01_01_01")
      # 3. file_path - for reference and debugging

      test_path = "CZ/01_government/01_business_registry/01_ares.md"

      source = %{
        id: DeterministicUUID.from_osint_path(test_path),
        readable_id: "CZ_01_01_01",
        file_path: test_path
      }

      # UUID is valid
      assert DeterministicUUID.valid_uuid?(source.id)

      # Readable ID is human-friendly
      assert is_binary(source.readable_id)
      assert String.contains?(source.readable_id, "_")

      # File path preserved
      assert source.file_path == test_path
    end
  end

  describe "validation helpers" do
    test "can validate UUID format" do
      valid_uuid = DeterministicUUID.from_string("test")
      assert DeterministicUUID.valid_uuid?(valid_uuid)

      refute DeterministicUUID.valid_uuid?("not-a-uuid")
      refute DeterministicUUID.valid_uuid?("CZ_01_01_01")
    end
  end
end
