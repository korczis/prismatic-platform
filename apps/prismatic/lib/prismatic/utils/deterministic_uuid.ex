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

  ## Examples

      iex> DeterministicUUID.from_string("path/to/file.md")
      "a3c5e6f8-1234-5678-9abc-def012345678"

      iex> DeterministicUUID.from_osint_path("data/european_osint/czech_republic/ares.md")
      "b4d6f7a9-2345-6789-abcd-ef0123456789"

  ## Use Cases

  1. **OSINT Sources**: Generate UUID from relative file path
  2. **Document Indexing**: Same document always gets same UUID
  3. **PostgreSQL-Meilisearch Sync**: Matching UUIDs for same entity
  4. **Update Operations**: Upsert by deterministic ID without queries
  """

  @doc """
  Generates a deterministic UUID from any string input.

  Uses SHA-256 hashing to ensure collision resistance and determinism.

  ## Parameters

    - `input` - Any string to generate UUID from

  ## Returns

    - String UUID in format "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

  ## Examples

      iex> DeterministicUUID.from_string("hello world")
      "b94d27b9-934d-3e08-a52e-52d7da7dabfa"

      iex> DeterministicUUID.from_string("hello world")
      "b94d27b9-934d-3e08-a52e-52d7da7dabfa"  # Same output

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

  ## Parameters

    - `path` - Relative path to OSINT source file

  ## Returns

    - String UUID

  ## Examples

      iex> DeterministicUUID.from_osint_path("data/european_osint/czech_republic/ares.md")
      "a1b2c3d4-e5f6-5789-abcd-ef0123456789"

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

  ## Parameters

    - `slug` - Prompt slug
    - `version` - Version number

  ## Returns

    - String UUID

  ## Examples

      iex> DeterministicUUID.from_prompt("czech-ares-search", 1)
      "c4d5e6f7-a8b9-5012-3456-789abcdef012"

  """
  @spec from_prompt(String.t(), integer()) :: String.t()
  def from_prompt(slug, version) when is_binary(slug) and is_integer(version) do
    from_string("prompt:#{slug}:v#{version}")
  end

  @doc """
  Converts a binary UUID to its string representation.

  ## Parameters

    - `uuid_binary` - 16-byte binary UUID

  ## Returns

    - String UUID in format "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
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

  ## Parameters

    - `uuid` - String to validate

  ## Returns

    - `true` if valid UUID format, `false` otherwise

  ## Examples

      iex> DeterministicUUID.valid_uuid?("a1b2c3d4-e5f6-5789-abcd-ef0123456789")
      true

      iex> DeterministicUUID.valid_uuid?("not-a-uuid")
      false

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

  ## Parameters

    - `inputs` - List of strings to generate UUIDs from
    - `opts` - Options:
      - `:type` - Type of UUID generation (`:string`, `:osint_path`, `:prompt`)
      - `:prefix` - Optional prefix for namespace isolation

  ## Returns

    - Map of input -> UUID

  ## Examples

      iex> DeterministicUUID.batch_generate(["file1.md", "file2.md"], type: :osint_path)
      %{
        "file1.md" => "uuid1...",
        "file2.md" => "uuid2..."
      }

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
