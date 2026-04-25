defmodule PrismaticPatterns.ContentDiffTest do
  use ExUnit.Case, async: true

  alias PrismaticPatterns.ContentDiff

  describe "hash_content/1" do
    test "generates consistent hash for same content" do
      content = "test content"
      hash1 = ContentDiff.hash_content(content)
      hash2 = ContentDiff.hash_content(content)

      assert hash1 == hash2
      assert is_binary(hash1)
      assert String.length(hash1) == 64
    end

    test "generates different hashes for different content" do
      hash1 = ContentDiff.hash_content("content1")
      hash2 = ContentDiff.hash_content("content2")

      assert hash1 != hash2
    end

    test "handles iodata input" do
      iodata = ["test", " ", "content"]
      binary = "test content"

      hash_iodata = ContentDiff.hash_content(iodata)
      hash_binary = ContentDiff.hash_content(binary)

      assert hash_iodata == hash_binary
    end

    test "handles empty content" do
      hash = ContentDiff.hash_content("")
      assert is_binary(hash)
      assert String.length(hash) == 64
    end
  end

  describe "changed?/2" do
    test "detects when content changed" do
      content1 = "original content"
      content2 = "modified content"

      hash1 = ContentDiff.hash_content(content1)
      {changed, new_hash} = ContentDiff.changed?(content2, hash1)

      assert changed == true
      assert new_hash != hash1
      assert new_hash == ContentDiff.hash_content(content2)
    end

    test "detects when content unchanged" do
      content = "same content"
      hash = ContentDiff.hash_content(content)

      {changed, returned_hash} = ContentDiff.changed?(content, hash)

      assert changed == false
      assert returned_hash == hash
    end

    test "handles nil previous hash" do
      content = "new content"
      {changed, hash} = ContentDiff.changed?(content, nil)

      assert changed == true
      assert hash == ContentDiff.hash_content(content)
    end
  end

  describe "content_changed?/2" do
    test "returns boolean result" do
      content1 = "content1"
      content2 = "content2"
      hash1 = ContentDiff.hash_content(content1)

      assert ContentDiff.content_changed?(content2, hash1) == true
      assert ContentDiff.content_changed?(content1, hash1) == false
    end
  end

  describe "batch_filter_changed/2" do
    test "filters only changed sources" do
      sources = [
        {:source1, "content1"},
        {:source2, "content2"},
        {:source3, "content3"}
      ]

      # Create previous hashes where only source2 content changed
      previous_hashes = %{
        source1: ContentDiff.hash_content("content1"),
        source2: ContentDiff.hash_content("old_content2"),
        source3: ContentDiff.hash_content("content3")
      }

      changed_sources = ContentDiff.batch_filter_changed(sources, previous_hashes)

      assert length(changed_sources) == 1
      assert {:source2, "content2", _new_hash} = List.first(changed_sources)
    end

    test "includes new sources" do
      sources = [
        {:source1, "content1"},
        {:source2, "content2"}
      ]

      previous_hashes = %{
        source1: ContentDiff.hash_content("content1")
        # source2 is missing (new)
      }

      changed_sources = ContentDiff.batch_filter_changed(sources, previous_hashes)

      assert length(changed_sources) == 1
      assert {:source2, "content2", _hash} = List.first(changed_sources)
    end
  end

  describe "batch_hash/1" do
    test "computes hashes for multiple sources" do
      sources = [
        {:source1, "content1"},
        {:source2, "content2"},
        {:source3, "content3"}
      ]

      hashes = ContentDiff.batch_hash(sources)

      assert map_size(hashes) == 3
      assert Map.has_key?(hashes, :source1)
      assert Map.has_key?(hashes, :source2)
      assert Map.has_key?(hashes, :source3)

      # Verify hashes are correct
      assert hashes[:source1] == ContentDiff.hash_content("content1")
      assert hashes[:source2] == ContentDiff.hash_content("content2")
      assert hashes[:source3] == ContentDiff.hash_content("content3")
    end

    test "handles empty sources list" do
      assert ContentDiff.batch_hash([]) == %{}
    end
  end

  describe "diff_report/2" do
    test "categorizes sources correctly" do
      sources = [
        {:source1, "unchanged_content"},
        {:source2, "changed_content"},
        {:source3, "new_content"}
      ]

      previous_hashes = %{
        source1: ContentDiff.hash_content("unchanged_content"),
        source2: ContentDiff.hash_content("old_content")
        # source3 is missing (new)
      }

      report = ContentDiff.diff_report(sources, previous_hashes)

      assert length(report.unchanged) == 1
      assert :source1 in report.unchanged

      assert length(report.changed) == 1
      assert List.first(report.changed) |> elem(0) == :source2

      assert length(report.new) == 1
      assert :source3 in report.new
    end
  end

  describe "diff_stats/2" do
    test "computes correct statistics" do
      sources = [
        {:source1, "unchanged"},
        {:source2, "changed"},
        {:source3, "new"},
        {:source4, "another_new"}
      ]

      previous_hashes = %{
        source1: ContentDiff.hash_content("unchanged"),
        source2: ContentDiff.hash_content("old_content")
      }

      stats = ContentDiff.diff_stats(sources, previous_hashes)

      assert stats.total == 4
      assert stats.unchanged == 1
      assert stats.changed == 1
      assert stats.new == 2
      assert stats.change_rate == 0.75  # (1 changed + 2 new) / 4 total
    end

    test "handles empty sources" do
      stats = ContentDiff.diff_stats([], %{})

      assert stats.total == 0
      assert stats.change_rate == 0.0
    end
  end

  describe "valid_hash?/1" do
    test "validates correct hash format" do
      valid_hash = "***REMOVED***"
      assert ContentDiff.valid_hash?(valid_hash) == true
    end

    test "rejects invalid hash formats" do
      assert ContentDiff.valid_hash?("too_short") == false
      assert ContentDiff.valid_hash?("contains_invalid_chars_xyz!") == false
      assert ContentDiff.valid_hash?(123) == false
      assert ContentDiff.valid_hash?(nil) == false
    end

    test "validates real SHA256 hash" do
      hash = ContentDiff.hash_content("test")
      assert ContentDiff.valid_hash?(hash) == true
    end
  end
end
