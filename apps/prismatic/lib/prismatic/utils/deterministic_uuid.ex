defmodule Prismatic.Utils.DeterministicUUID do
  import Bitwise

  @moduledoc """
  Generates deterministic UUIDs from strings using SHA-256 hashing.

  This module provides a way to generate consistent, predictable UUIDs from any string input,
  particularly useful for file paths, URLs, or other identifiers that need to be stable across
  system updates and re-indexing operations.

  ## UUID Generation Strategy

  The UUID is generated using:
  1. SHA-256 hash of the input string
  2. UUID v5 namespace (DNS namespace) for consistency
  3. First 128 bits (16 bytes) of the hash formatted as UUID v5

  ## Why This Approach?

  - **Deterministic**: Same input always produces the same UUID
  - **Collision-resistant**: SHA-256 provides strong collision resistance
  - **Standard-compliant**: Uses UUID v5 format (name-based with SHA-1, but we use SHA-256)
  - **Idempotent**: Re-running indexing won't create duplicates
  - **Updateable**: Can update existing records by path without lookup

  ## Usage Examples

      iex> # Basic string UUID generation
      iex> uuid = DeterministicUUID.from_string("hello world")
      iex> String.length(uuid)
      36
      iex> String.contains?(uuid, "-")
      true

      iex> # Deterministic property - same input = same output
      iex> uuid1 = DeterministicUUID.from_string("test input")
      iex> uuid2 = DeterministicUUID.from_string("test input")
      iex> uuid1 == uuid2
      true

      iex> # Different inputs produce different UUIDs
      iex> uuid_a = DeterministicUUID.from_string("input a")
      iex> uuid_b = DeterministicUUID.from_string("input b")
      iex> uuid_a != uuid_b
      true

      iex> # OSINT path normalization
      iex> path1 = DeterministicUUID.from_osint_path("Data/European_OSINT/Czech_Republic/Ares.md")
      iex> path2 = DeterministicUUID.from_osint_path("/data/european_osint/czech_republic/ares.md/")
      iex> path1 == path2
      true

      iex> # Prompt UUID generation with versioning
      iex> prompt_uuid = DeterministicUUID.from_prompt("czech-ares-search", 1)
      iex> String.length(prompt_uuid)
      36

      iex> # UUID validation
      iex> valid_uuid = DeterministicUUID.from_string("test")
      iex> DeterministicUUID.valid_uuid?(valid_uuid)
      true
      iex> DeterministicUUID.valid_uuid?("not-a-uuid")
      false

      iex> # Batch generation
      iex> inputs = ["file1.md", "file2.md", "file3.md"]
      iex> batch_result = DeterministicUUID.batch_generate(inputs, type: :string)
      iex> Map.size(batch_result)
      3
      iex> Map.has_key?(batch_result, "file1.md")
      true

      iex> # Batch generation with prefix
      iex> prefixed_batch = DeterministicUUID.batch_generate(["a", "b"], prefix: "test:")
      iex> Map.size(prefixed_batch)
      2

      iex> # Binary UUID conversion
      iex> test_binary = <<1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16>>
      iex> string_uuid = DeterministicUUID.uuid_to_string(test_binary)
      iex> String.length(string_uuid)
      36

  ## Use Cases

  1. **OSINT Sources**: Generate UUID from relative file path
  2. **Document Indexing**: Same document always gets same UUID
  3. **PostgreSQL-Meilisearch Sync**: Matching UUIDs for same entity
  4. **Update Operations**: Upsert by deterministic ID without queries
  5. **Batch Processing**: Efficient UUID generation for large datasets
  6. **Cross-System Consistency**: Same UUIDs across different deployments
  """

  @doc """
  Generates a deterministic UUID from any string input.

  Uses SHA-256 hashing to ensure collision resistance and determinism.
  This is the core function that all other UUID generation functions use internally.

  ## Parameters

    - `input` - Any string to generate UUID from

  ## Returns

    - String UUID in format "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  ## Examples

      iex> # Basic deterministic generation
      iex> uuid = DeterministicUUID.from_string("hello world")
      iex> String.match?(uuid, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/)
      true

      iex> # Deterministic property verification
      iex> uuid1 = DeterministicUUID.from_string("hello world")
      iex> uuid2 = DeterministicUUID.from_string("hello world")
      iex> uuid1 == uuid2
      true

      iex> # Different inputs produce different UUIDs
      iex> uuid_a = DeterministicUUID.from_string("string a")
      iex> uuid_b = DeterministicUUID.from_string("string b")
      iex> uuid_a != uuid_b
      true

      iex> # Empty string handling
      iex> empty_uuid = DeterministicUUID.from_string("")
      iex> String.length(empty_uuid)
      36

      iex> # Unicode string support
      iex> unicode_uuid = DeterministicUUID.from_string("Příšerně žluťoučký kůň")
      iex> String.length(unicode_uuid)
      36

      iex> # Long string handling
      iex> long_string = String.duplicate("a", 1000)
      iex> long_uuid = DeterministicUUID.from_string(long_string)
      iex> String.length(long_uuid)
      36

      iex> # Special characters
      iex> special_uuid = DeterministicUUID.from_string("!@#$%^&*()_+-={}[]|\\:;\"'<>?,./")
      iex> String.length(special_uuid)
      36

  """
  @spec from_string(String.t()) :: String.t()
  def from_string(input) when is_binary(input) do
    # Generate SHA-256 hash
    hash = :crypto.hash(:sha256, input)

    # Take first 16 bytes (128 bits) for UUID
    <<
      a1::32,
      a2::16,
      a3::16,
      a4::16,
      a5::48
    >> = :binary.part(hash, 0, 16)

    # Format as UUID v5 (name-based)
    # Set version bits (4 bits) to 5 (0101)
    # Set variant bits (2 bits) to RFC 4122 (10)
    version = (a3 &&& 0x0FFF) ||| 0x5000
    variant = (a4 &&& 0x3FFF) ||| 0x8000

    # Format as UUID string
    <<a1::32, a2::16, version::16, variant::16, a5::48>>
    |> uuid_to_string()
  end

  @doc """
  Generates a deterministic UUID from an OSINT file path.

  Normalizes the path by:
  - Converting to lowercase
  - Removing leading/trailing slashes
  - Normalizing path separators
  - Adding "osint:" prefix for namespace isolation

  ## Parameters

    - `path` - Relative path to OSINT source file

  ## Returns

    - String UUID

  ## Examples

      iex> # Basic OSINT path
      iex> path_uuid = DeterministicUUID.from_osint_path("data/european_osint/czech_republic/ares.md")
      iex> String.length(path_uuid)
      36

      iex> # Path normalization - different formats produce same UUID
      iex> path1 = DeterministicUUID.from_osint_path("Data/European_OSINT/Czech_Republic/Ares.md")
      iex> path2 = DeterministicUUID.from_osint_path("/data/european_osint/czech_republic/ares.md/")
      iex> path3 = DeterministicUUID.from_osint_path("data\\european_osint\\czech_republic\\ares.md")
      iex> path1 == path2 and path2 == path3
      true

      iex> # Leading/trailing whitespace handling
      iex> trimmed = DeterministicUUID.from_osint_path("  /path/to/file.md  ")
      iex> normal = DeterministicUUID.from_osint_path("path/to/file.md")
      iex> trimmed == normal
      true

      iex> # Empty path handling
      iex> empty_path_uuid = DeterministicUUID.from_osint_path("")
      iex> String.length(empty_path_uuid)
      36

      iex> # Different from generic string (due to osint: prefix)
      iex> osint_uuid = DeterministicUUID.from_osint_path("test/file.md")
      iex> string_uuid = DeterministicUUID.from_string("test/file.md")
      iex> osint_uuid != string_uuid
      true

  """
  @spec from_osint_path(String.t()) :: String.t()
  def from_osint_path(path) when is_binary(path) do
    normalized_path =
      path
      |> String.trim()
      |> String.trim("/")
      |> String.downcase()
      |> String.replace("\\", "/")

    from_string("osint:#{normalized_path}")
  end

  @doc """
  Generates a deterministic UUID for a prompt by slug and version.

  Creates UUIDs for prompt system with versioning support. Uses "prompt:" prefix
  for namespace isolation from other UUID types.

  ## Parameters

    - `slug` - Prompt slug identifier
    - `version` - Version number (integer)

  ## Returns

    - String UUID

  ## Examples

      iex> # Basic prompt UUID
      iex> prompt_uuid = DeterministicUUID.from_prompt("czech-ares-search", 1)
      iex> String.length(prompt_uuid)
      36

      iex> # Version consistency
      iex> v1_uuid = DeterministicUUID.from_prompt("test-prompt", 1)
      iex> v1_uuid_2 = DeterministicUUID.from_prompt("test-prompt", 1)
      iex> v1_uuid == v1_uuid_2
      true

      iex> # Version differentiation
      iex> v1 = DeterministicUUID.from_prompt("test-prompt", 1)
      iex> v2 = DeterministicUUID.from_prompt("test-prompt", 2)
      iex> v1 != v2
      true

      iex> # Different slugs produce different UUIDs
      iex> slug_a = DeterministicUUID.from_prompt("prompt-a", 1)
      iex> slug_b = DeterministicUUID.from_prompt("prompt-b", 1)
      iex> slug_a != slug_b
      true

      iex> # Zero version handling
      iex> zero_version = DeterministicUUID.from_prompt("test", 0)
      iex> String.length(zero_version)
      36

      iex> # Negative version handling
      iex> neg_version = DeterministicUUID.from_prompt("test", -1)
      iex> String.length(neg_version)
      36

      iex> # Large version numbers
      iex> large_version = DeterministicUUID.from_prompt("test", 999_999)
      iex> String.length(large_version)
      36

  """
  @spec from_prompt(String.t(), integer()) :: String.t()
  def from_prompt(slug, version) when is_binary(slug) and is_integer(version) do
    from_string("prompt:#{slug}:v#{version}")
  end

  @doc """
  Converts a binary UUID to its string representation.

  Formats 16-byte binary UUID data into the standard hyphenated string format.
  This is an internal function used by other UUID generation functions.

  ## Parameters

    - `uuid_binary` - 16-byte binary UUID

  ## Returns

    - String UUID in format "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  ## Examples

      iex> # Convert known binary pattern
      iex> test_binary = <<1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16>>
      iex> result = DeterministicUUID.uuid_to_string(test_binary)
      iex> String.length(result)
      36

      iex> # Result contains proper hyphens
      iex> test_binary = <<1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16>>
      iex> result = DeterministicUUID.uuid_to_string(test_binary)
      iex> String.split(result, "-") |> length()
      5

      iex> # All lowercase hex format
      iex> test_binary = <<1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16>>
      iex> result = DeterministicUUID.uuid_to_string(test_binary)
      iex> result == String.downcase(result)
      true

      iex> # Standard UUID format validation
      iex> test_binary = <<255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255>>
      iex> result = DeterministicUUID.uuid_to_string(test_binary)
      iex> String.match?(result, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/)
      true

  """
  @spec uuid_to_string(binary()) :: String.t()
  def uuid_to_string(<<
        a1::32,
        a2::16,
        a3::16,
        a4::16,
        a5::48
      >>) do
    [
      Base.encode16(<<a1::32>>, case: :lower),
      Base.encode16(<<a2::16>>, case: :lower),
      Base.encode16(<<a3::16>>, case: :lower),
      Base.encode16(<<a4::16>>, case: :lower),
      Base.encode16(<<a5::48>>, case: :lower)
    ]
    |> Enum.join("-")
  end

  @doc """
  Validates that a UUID string is properly formatted.

  Uses Ecto.UUID validation for standard RFC 4122 compliance checking.
  This function can validate UUIDs generated by this module or external sources.

  ## Parameters

    - `uuid` - String to validate

  ## Returns

    - `true` if valid UUID format, `false` otherwise

  ## Examples

      iex> # Valid UUIDs pass validation
      iex> valid_uuid = DeterministicUUID.from_string("test")
      iex> DeterministicUUID.valid_uuid?(valid_uuid)
      true

      iex> # Standard UUID format
      iex> DeterministicUUID.valid_uuid?("550e8400-e29b-41d4-a716-446655440000")
      true

      iex> # Invalid format strings
      iex> DeterministicUUID.valid_uuid?("not-a-uuid")
      false

      iex> # Empty string
      iex> DeterministicUUID.valid_uuid?("")
      false

      iex> # Too short
      iex> DeterministicUUID.valid_uuid?("123-456-789")
      false

      iex> # Too long
      iex> DeterministicUUID.valid_uuid?("550e8400-e29b-41d4-a716-446655440000-extra")
      false

      iex> # Missing hyphens
      iex> DeterministicUUID.valid_uuid?("550e8400e29b41d4a716446655440000")
      false

      iex> # Wrong hyphen positions
      iex> DeterministicUUID.valid_uuid?("550e-8400-e29b-41d4-a716-446655440000")
      false

      iex> # Invalid hex characters
      iex> DeterministicUUID.valid_uuid?("550g8400-e29b-41d4-a716-446655440000")
      false

      iex> # Uppercase (should still be valid)
      iex> DeterministicUUID.valid_uuid?("550E8400-E29B-41D4-A716-446655440000")
      true

  """
  @spec valid_uuid?(String.t()) :: boolean()
  def valid_uuid?(uuid) when is_binary(uuid) do
    case Ecto.UUID.cast(uuid) do
      {:ok, _} -> true
      :error -> false
    end
  end

  @doc """
  Generates a batch of deterministic UUIDs from a list of inputs.

  Useful for bulk operations where you need to generate many UUIDs efficiently.
  Supports different generation types and optional prefixing for namespace isolation.

  ## Parameters

    - `inputs` - List of strings to generate UUIDs from
    - `opts` - Options:
      - `:type` - Type of UUID generation (`:string`, `:osint_path`, `:prompt`)
      - `:prefix` - Optional prefix for namespace isolation

  ## Returns

    - Map of input -> UUID

  ## Examples

      iex> # Basic batch generation
      iex> result = DeterministicUUID.batch_generate(["file1.md", "file2.md"], type: :string)
      iex> Map.size(result)
      2

      iex> # OSINT path batch processing
      iex> osint_inputs = ["data/source1.md", "data/source2.md"]
      iex> osint_batch = DeterministicUUID.batch_generate(osint_inputs, type: :osint_path)
      iex> Map.has_key?(osint_batch, "data/source1.md")
      true

      iex> # With prefix for namespace isolation
      iex> prefixed = DeterministicUUID.batch_generate(["a", "b", "c"], prefix: "namespace:")
      iex> Map.size(prefixed)
      3

      iex> # Empty input list
      iex> empty_result = DeterministicUUID.batch_generate([], type: :string)
      iex> Map.size(empty_result)
      0

      iex> # Single input
      iex> single_result = DeterministicUUID.batch_generate(["single"], type: :string)
      iex> Map.size(single_result)
      1

      iex> # Default type (string)
      iex> default_result = DeterministicUUID.batch_generate(["test1", "test2"])
      iex> Map.size(default_result)
      2

      iex> # Deterministic batch results
      iex> batch1 = DeterministicUUID.batch_generate(["a", "b"], type: :string)
      iex> batch2 = DeterministicUUID.batch_generate(["a", "b"], type: :string)
      iex> batch1 == batch2
      true

      iex> # Different types produce different UUIDs
      iex> string_batch = DeterministicUUID.batch_generate(["test"], type: :string)
      iex> osint_batch = DeterministicUUID.batch_generate(["test"], type: :osint_path)
      iex> Map.get(string_batch, "test") != Map.get(osint_batch, "test")
      true

      iex> # Large batch handling (example with multiple files)
      iex> large_inputs = for i <- 1..100, do: "file\#{i}.md"
      iex> large_batch = DeterministicUUID.batch_generate(large_inputs)
      iex> Map.size(large_batch)
      100

  """
  @spec batch_generate([String.t()], keyword()) :: %{String.t() => String.t()}
  def batch_generate(inputs, opts \\ []) when is_list(inputs) do
    type = Keyword.get(opts, :type, :string)
    prefix = Keyword.get(opts, :prefix, "")

    inputs
    |> Enum.map(fn input ->
      uuid =
        case type do
          :osint_path -> from_osint_path(prefix <> input)
          :string -> from_string(prefix <> input)
          _ -> from_string(prefix <> input)
        end

      {input, uuid}
    end)
    |> Map.new()
  end
end
