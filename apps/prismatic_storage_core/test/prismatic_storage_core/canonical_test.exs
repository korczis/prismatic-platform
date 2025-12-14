defmodule PrismaticStorageCore.CanonicalTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorageCore.Canonical

  alias PrismaticStorageCore.Canonical

  describe "generate_canonical_id/2" do
    test "generates consistent IDs for the same input" do
      id1 = Canonical.generate_canonical_id("business", "12345")
      id2 = Canonical.generate_canonical_id("business", "12345")

      assert id1 == id2
      assert String.starts_with?(id1, "canonical:business:")
    end

    test "generates different IDs for different primary keys" do
      id1 = Canonical.generate_canonical_id("business", "12345")
      id2 = Canonical.generate_canonical_id("business", "67890")

      assert id1 != id2
    end

    test "generates different IDs for different entity types" do
      id1 = Canonical.generate_canonical_id("business", "12345")
      id2 = Canonical.generate_canonical_id("person", "12345")

      assert id1 != id2
      assert String.starts_with?(id1, "canonical:business:")
      assert String.starts_with?(id2, "canonical:person:")
    end

    test "uses SHA256 hash for stable IDs" do
      id = Canonical.generate_canonical_id("email", "user@example.com")

      assert String.starts_with?(id, "canonical:email:")
      # Hash portion should be 16 characters (8 bytes as hex)
      assert String.length(id) == String.length("canonical:email:") + 16
    end

    test "handles special characters in primary key" do
      id = Canonical.generate_canonical_id("user", "user@domain.com/path")

      assert is_binary(id)
      assert String.starts_with?(id, "canonical:user:")
    end

    test "handles unicode characters in primary key" do
      id = Canonical.generate_canonical_id("name", "Příklad České")

      assert is_binary(id)
      assert String.starts_with?(id, "canonical:name:")
    end

    test "generates URL-safe IDs" do
      id = Canonical.generate_canonical_id("entity", "complex!@#$%^&*()")

      # Should be lowercase hex characters only (URL-safe)
      hash_part = String.replace_prefix(id, "canonical:entity:", "")
      assert hash_part =~ ~r/^[a-f0-9]{16}$/
    end
  end

  describe "new_timestamp/1" do
    test "creates timestamp with default precision" do
      timestamp = Canonical.new_timestamp()

      assert %{utc: utc, timezone: "UTC", precision: :millisecond} = timestamp
      assert %DateTime{} = utc
    end

    test "creates timestamp with custom precision" do
      timestamp_ms = Canonical.new_timestamp(:millisecond)
      timestamp_us = Canonical.new_timestamp(:microsecond)
      timestamp_s = Canonical.new_timestamp(:second)

      assert timestamp_ms.precision == :millisecond
      assert timestamp_us.precision == :microsecond
      assert timestamp_s.precision == :second
    end

    test "timestamp includes UTC datetime" do
      timestamp = Canonical.new_timestamp()

      assert %DateTime{} = timestamp.utc
      assert DateTime.compare(timestamp.utc, DateTime.utc_now()) in [:lt, :eq]
    end

    test "creates multiple timestamps in sequence" do
      ts1 = Canonical.new_timestamp()

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      ts2 = Canonical.new_timestamp()

      # ts2 should be after ts1
      assert DateTime.compare(ts2.utc, ts1.utc) in [:gt, :eq]
    end

    test "timestamp has correct structure" do
      timestamp = Canonical.new_timestamp()

      assert Map.has_key?(timestamp, :utc)
      assert Map.has_key?(timestamp, :timezone)
      assert Map.has_key?(timestamp, :precision)
      assert map_size(timestamp) == 3
    end
  end

  describe "new_version_info/4" do
    test "creates version 1 with no previous version" do
      version_info = Canonical.new_version_info(1, :create)

      assert version_info.version == 1
      assert version_info.previous_version == nil
      assert version_info.change_type == :create
      assert version_info.change_summary == nil
      assert version_info.changed_fields == []
      assert %{utc: %DateTime{}} = version_info.timestamp
    end

    test "creates version with previous version" do
      version_info = Canonical.new_version_info(5, :update)

      assert version_info.version == 5
      assert version_info.previous_version == 4
      assert version_info.change_type == :update
    end

    test "includes change summary when provided" do
      summary = "Updated business name and address"
      version_info = Canonical.new_version_info(2, :update, summary)

      assert version_info.change_summary == summary
    end

    test "includes changed fields when provided" do
      fields = ["business_name", "address", "phone"]
      version_info = Canonical.new_version_info(3, :update, "Updated contact info", fields)

      assert version_info.changed_fields == fields
    end

    test "supports all change types" do
      create = Canonical.new_version_info(1, :create)
      update = Canonical.new_version_info(2, :update)
      delete = Canonical.new_version_info(3, :delete)
      merge = Canonical.new_version_info(4, :merge)

      assert create.change_type == :create
      assert update.change_type == :update
      assert delete.change_type == :delete
      assert merge.change_type == :merge
    end

    test "increments version correctly" do
      v1 = Canonical.new_version_info(1, :create)
      v2 = Canonical.new_version_info(2, :update)
      v10 = Canonical.new_version_info(10, :update)

      assert v1.previous_version == nil
      assert v2.previous_version == 1
      assert v10.previous_version == 9
    end

    test "timestamp is always set" do
      version_info = Canonical.new_version_info(1, :create)

      assert %{utc: %DateTime{}} = version_info.timestamp
      assert version_info.timestamp.timezone == "UTC"
    end
  end

  describe "generate_semantic_tags/2" do
    test "generates basic semantic tags structure" do
      tags = Canonical.generate_semantic_tags("Sample business content", ["business"])

      assert %{
               categories: categories,
               keywords: keywords,
               entities: entities,
               sentiment: sentiment,
               topics: topics,
               relevance_score: relevance
             } = tags

      assert is_list(categories)
      assert is_list(keywords)
      assert is_list(entities)
      assert is_list(topics)
      assert is_float(relevance)
      assert sentiment == nil
    end

    test "includes predefined categories" do
      categories = ["business", "finance", "legal"]
      tags = Canonical.generate_semantic_tags("Content", categories)

      assert tags.categories == categories
    end

    test "extracts keywords from content" do
      content = "This is important business content with multiple keywords for analysis"
      tags = Canonical.generate_semantic_tags(content)

      assert !Enum.empty?(tags.keywords)
      # Should filter words > 3 characters
      assert Enum.all?(tags.keywords, fn kw -> String.length(kw) > 3 end)
    end

    test "converts keywords to lowercase" do
      content = "IMPORTANT Business ANALYSIS"
      tags = Canonical.generate_semantic_tags(content)

      assert Enum.all?(tags.keywords, fn kw -> kw == String.downcase(kw) end)
    end

    test "limits keywords to maximum 20" do
      content = """
      This is a very long content with many different words that should be filtered
      and limited to only the first twenty unique keywords extracted from the content
      to prevent excessive keyword lists and maintain performance characteristics
      """

      tags = Canonical.generate_semantic_tags(content)

      assert length(tags.keywords) <= 20
    end

    test "filters short words from keywords" do
      content = "a an the to is are was for"
      tags = Canonical.generate_semantic_tags(content)

      # All words are 3 characters or less, should be empty
      assert tags.keywords == []
    end

    test "handles empty content" do
      tags = Canonical.generate_semantic_tags("")

      assert tags.keywords == []
      assert tags.categories == []
    end

    test "handles nil sentiment by default" do
      tags = Canonical.generate_semantic_tags("Content")

      assert tags.sentiment == nil
    end

    test "sets default relevance score to 1.0" do
      tags = Canonical.generate_semantic_tags("Content")

      assert tags.relevance_score == 1.0
    end

    test "entities and topics are empty by default" do
      tags = Canonical.generate_semantic_tags("Content")

      assert tags.entities == []
      assert tags.topics == []
    end
  end

  describe "type specifications" do
    test "timestamp type structure" do
      timestamp = Canonical.new_timestamp()

      # Verify it matches the @type timestamp spec
      assert is_map(timestamp)
      assert %DateTime{} = timestamp.utc
      assert is_binary(timestamp.timezone)
      assert timestamp.precision in [:second, :millisecond, :microsecond]
    end

    test "version_info type structure" do
      version_info = Canonical.new_version_info(1, :create)

      # Verify it matches the @type version_info spec
      assert is_integer(version_info.version)
      assert is_nil(version_info.previous_version) or is_integer(version_info.previous_version)
      assert version_info.change_type in [:create, :update, :delete, :merge]
      assert is_nil(version_info.change_summary) or is_binary(version_info.change_summary)
      assert is_list(version_info.changed_fields)
      assert %{utc: %DateTime{}} = version_info.timestamp
    end

    test "semantic_tags type structure" do
      tags = Canonical.generate_semantic_tags("Content", ["category1"])

      # Verify it matches the @type semantic_tags spec
      assert is_list(tags.categories)
      assert is_list(tags.keywords)
      assert is_list(tags.entities)
      assert tags.sentiment in [:positive, :negative, :neutral, nil]
      assert is_list(tags.topics)
      assert is_float(tags.relevance_score)
    end
  end

  describe "edge cases and error handling" do
    test "generates ID with empty primary key" do
      id = Canonical.generate_canonical_id("type", "")

      assert String.starts_with?(id, "canonical:type:")
      assert String.length(id) > String.length("canonical:type:")
    end

    test "handles very long content in semantic tags" do
      long_content = String.duplicate("word ", 10_000)
      tags = Canonical.generate_semantic_tags(long_content)

      # Should still limit keywords
      assert length(tags.keywords) <= 20
    end

    test "semantic tags with non-string content" do
      # Should handle gracefully via extract_keywords/1 guard
      tags = Canonical.generate_semantic_tags(123, [])

      assert tags.keywords == []
    end

    test "timestamp precision must be valid atom" do
      timestamp = Canonical.new_timestamp(:second)
      assert timestamp.precision == :second

      timestamp = Canonical.new_timestamp(:millisecond)
      assert timestamp.precision == :millisecond

      timestamp = Canonical.new_timestamp(:microsecond)
      assert timestamp.precision == :microsecond
    end
  end

  describe "integration scenarios" do
    test "complete canonical entity creation workflow" do
      # Simulate creating a new canonical entity
      entity_type = "business"
      primary_key = "12345678"

      canonical_id = Canonical.generate_canonical_id(entity_type, primary_key)
      created_at = Canonical.new_timestamp()
      updated_at = Canonical.new_timestamp()
      version_info = Canonical.new_version_info(1, :create, "Initial creation")

      content = "ACME Corporation software development"
      categories = ["business", "technology"]
      semantic_tags = Canonical.generate_semantic_tags(content, categories)

      # Verify all components work together
      assert is_binary(canonical_id)
      assert %{utc: %DateTime{}} = created_at
      assert %{utc: %DateTime{}} = updated_at
      assert version_info.version == 1
      assert semantic_tags.categories == categories
      assert !Enum.empty?(semantic_tags.keywords)
    end

    test "versioning workflow across multiple updates" do
      versions = [
        Canonical.new_version_info(1, :create, "Initial", []),
        Canonical.new_version_info(2, :update, "Updated name", ["name"]),
        Canonical.new_version_info(3, :update, "Updated address", ["address"]),
        Canonical.new_version_info(4, :merge, "Merged duplicate", ["all"])
      ]

      # Verify version progression
      assert Enum.at(versions, 0).previous_version == nil
      assert Enum.at(versions, 1).previous_version == 1
      assert Enum.at(versions, 2).previous_version == 2
      assert Enum.at(versions, 3).previous_version == 3

      # Verify change types
      assert Enum.at(versions, 0).change_type == :create
      assert Enum.at(versions, 3).change_type == :merge
    end

    test "multi-timezone timestamp handling" do
      # All timestamps should be UTC regardless of system timezone
      timestamps = for _ <- 1..5, do: Canonical.new_timestamp()

      assert Enum.all?(timestamps, fn ts ->
               ts.timezone == "UTC" and match?(%DateTime{}, ts.utc)
             end)
    end
  end

  describe "performance characteristics" do
    test "ID generation is fast for bulk operations" do
      {time_us, _results} =
        :timer.tc(fn ->
          for i <- 1..1000 do
            Canonical.generate_canonical_id("entity", "key_#{i}")
          end
        end)

      # Should complete 1000 IDs in under 100ms
      assert time_us < 100_000
    end

    test "timestamp creation is fast for bulk operations" do
      {time_us, _results} =
        :timer.tc(fn ->
          for _ <- 1..1000 do
            Canonical.new_timestamp()
          end
        end)

      # Should complete 1000 timestamps in under 100ms
      assert time_us < 100_000
    end

    test "semantic tag generation handles large content efficiently" do
      large_content = """
      #{String.duplicate("business enterprise company organization corporation ", 100)}
      #{String.duplicate("software technology development engineering ", 100)}
      """

      {time_us, _tags} = :timer.tc(fn -> Canonical.generate_semantic_tags(large_content) end)

      # Should complete in under 10ms even for large content
      assert time_us < 10_000
    end
  end
end
