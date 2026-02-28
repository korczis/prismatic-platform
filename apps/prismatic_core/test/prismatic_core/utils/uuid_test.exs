defmodule PrismaticCore.Utils.UUIDTest do
  use ExUnit.Case
  doctest PrismaticCore.Utils.UUID

  alias PrismaticCore.Utils.UUID

  test "generates deterministic UUIDs" do
    input = "test-input"
    uuid1 = UUID.from_string(input)
    uuid2 = UUID.from_string(input)

    assert uuid1 == uuid2
    assert String.length(uuid1) == 36
    assert String.contains?(uuid1, "-")
  end

  test "generates different UUIDs for different inputs" do
    uuid1 = UUID.from_string("input1")
    uuid2 = UUID.from_string("input2")

    assert uuid1 != uuid2
  end

  test "generates valid UUID format" do
    uuid = UUID.from_string("test")
    assert UUID.valid_uuid?(uuid)
  end

  test "validates UUID format" do
    assert UUID.valid_uuid?("550e8400-e29b-41d4-a716-446655440000")
    refute UUID.valid_uuid?("not-a-uuid")
    refute UUID.valid_uuid?(nil)
  end

  test "generates OSINT path UUIDs" do
    path = "data/european_osint/czech_republic/ares.md"
    uuid = UUID.from_osint_path(path)

    # Should normalize path
    uuid2 = UUID.from_osint_path("DATA/EUROPEAN_OSINT/CZECH_REPUBLIC/ARES.MD")
    assert uuid == uuid2

    assert UUID.valid_uuid?(uuid)
  end

  test "generates prompt UUIDs" do
    uuid = UUID.from_prompt("test-prompt", 1)
    uuid2 = UUID.from_prompt("test-prompt", 2)

    assert uuid != uuid2
    assert UUID.valid_uuid?(uuid)
    assert UUID.valid_uuid?(uuid2)
  end

  test "generates agent UUIDs" do
    uuid = UUID.from_agent("agent-name", "coordinator")
    assert UUID.valid_uuid?(uuid)

    # Same inputs should produce same UUID
    uuid2 = UUID.from_agent("agent-name", "coordinator")
    assert uuid == uuid2
  end

  test "generates adapter UUIDs" do
    uuid1 = UUID.from_adapter("ets")
    uuid2 = UUID.from_adapter("ets", "config-hash")
    uuid3 = UUID.from_adapter("redis", "config-hash")

    assert UUID.valid_uuid?(uuid1)
    assert UUID.valid_uuid?(uuid2)
    assert UUID.valid_uuid?(uuid3)

    assert uuid1 != uuid2
    assert uuid2 != uuid3
  end

  test "generates domain UUIDs" do
    uuid = UUID.from_domain("llm", "session-123")
    assert UUID.valid_uuid?(uuid)

    # Same domain and identifier should produce same UUID
    uuid2 = UUID.from_domain("llm", "session-123")
    assert uuid == uuid2

    # Different domain should produce different UUID
    uuid3 = UUID.from_domain("storage", "session-123")
    assert uuid != uuid3
  end

  test "batch generates UUIDs" do
    inputs = ["input1", "input2", "input3"]
    results = UUID.batch_generate(inputs)

    assert is_map(results)
    assert map_size(results) == 3
    assert Map.has_key?(results, "input1")
    assert Map.has_key?(results, "input2")
    assert Map.has_key?(results, "input3")

    # All UUIDs should be valid
    for {_input, uuid} <- results do
      assert UUID.valid_uuid?(uuid)
    end
  end

  test "batch generates with different types" do
    inputs = ["file1.md", "file2.md"]

    # OSINT path type
    results1 = UUID.batch_generate(inputs, type: :osint_path)

    # String type (default)
    results2 = UUID.batch_generate(inputs, type: :string)

    assert results1 != results2

    for {_input, uuid} <- results1 do
      assert UUID.valid_uuid?(uuid)
    end

    for {_input, uuid} <- results2 do
      assert UUID.valid_uuid?(uuid)
    end
  end

  test "batch generates with prefix" do
    inputs = ["test1", "test2"]
    results = UUID.batch_generate(inputs, prefix: "prefix-")

    # Should be different from non-prefixed
    results_no_prefix = UUID.batch_generate(inputs)
    assert results != results_no_prefix
  end

  test "uuid_to_string converts binary to string" do
    # Create a test binary UUID
    binary_uuid = <<1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16>>
    string_uuid = UUID.uuid_to_string(binary_uuid)

    assert is_binary(string_uuid)
    assert String.length(string_uuid) == 36
    assert String.contains?(string_uuid, "-")
  end
end
