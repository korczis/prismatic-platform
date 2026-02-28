defmodule PrismaticCore.Utils.UUID do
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

      iex> PrismaticCore.Utils.UUID.from_string("path/to/file.md")
      "5698ddda-06fa-5883-9d74-c46a02a445cc"

      iex> PrismaticCore.Utils.UUID.from_osint_path("data/european_osint/czech_republic/ares.md")
      "ca50adc4-35b7-52c6-8144-eca2e83e63ce"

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

      iex> PrismaticCore.Utils.UUID.from_string("hello world")
      "b94d27b9-934d-5e08-a52e-52d7da7dabfa"

      iex> PrismaticCore.Utils.UUID.from_string("hello world")
      "b94d27b9-934d-5e08-a52e-52d7da7dabfa"  # Same output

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

      iex> PrismaticCore.Utils.UUID.from_osint_path("data/european_osint/czech_republic/ares.md")
      "ca50adc4-35b7-52c6-8144-eca2e83e63ce"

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

      iex> PrismaticCore.Utils.UUID.from_prompt("czech-ares-search", 1)
      "1c6c65db-e929-5140-8609-bc8aa678f25a"

  """
  @spec from_prompt(String.t(), integer()) :: String.t()
  def from_prompt(slug, version) when is_binary(slug) and is_integer(version) do
    from_string("prompt:#{slug}:v#{version}")
  end

  @doc """
  Generates a deterministic UUID for an agent by name and type.

  ## Parameters

    - `name` - Agent name
    - `type` - Agent type or role

  ## Returns

    - String UUID

  ## Examples

      iex> PrismaticCore.Utils.UUID.from_agent("claude", "coordinator")
      "dc5c72fe-3890-5e8e-afbe-08d4b7f9492d"

  """
  @spec from_agent(String.t(), String.t()) :: String.t()
  def from_agent(name, type) when is_binary(name) and is_binary(type) do
    from_string("agent:#{name}:#{type}")
  end

  @doc """
  Generates a deterministic UUID for a storage adapter.

  ## Parameters

    - `adapter_name` - Name of the storage adapter
    - `config_hash` - Optional configuration hash for uniqueness

  ## Returns

    - String UUID

  ## Examples

      iex> PrismaticCore.Utils.UUID.from_adapter("ets", "config123")
      "8163cfe4-2600-5f2c-aa74-f7c49775b19d"

  """
  @spec from_adapter(String.t(), String.t() | nil) :: String.t()
  def from_adapter(adapter_name, config_hash \\ nil) when is_binary(adapter_name) do
    identifier = case config_hash do
      nil -> "adapter:#{adapter_name}"
      hash when is_binary(hash) -> "adapter:#{adapter_name}:#{hash}"
    end

    from_string(identifier)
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

      iex> PrismaticCore.Utils.UUID.valid_uuid?("a1b2c3d4-e5f6-5789-abcd-ef0123456789")
      true

      iex> PrismaticCore.Utils.UUID.valid_uuid?("not-a-uuid")
      false

  """
  @spec valid_uuid?(term()) :: boolean()
  def valid_uuid?(uuid) when is_binary(uuid) do
    case Ecto.UUID.cast(uuid) do
      {:ok, _} -> true
      :error -> false
    end
  end

  def valid_uuid?(_), do: false

  @doc """
  Generates a batch of deterministic UUIDs from a list of inputs.

  Useful for bulk operations where you need to generate many UUIDs efficiently.

  ## Parameters

    - `inputs` - List of strings to generate UUIDs from
    - `opts` - Options:
      - `:type` - Type of UUID generation (`:string`, `:osint_path`, `:prompt`, `:agent`, `:adapter`)
      - `:prefix` - Optional prefix for namespace isolation
      - `:extra` - Extra parameter for certain types (version for prompts, type for agents, config for adapters)

  ## Returns

    - Map of input -> UUID

  ## Examples

      iex> result = PrismaticCore.Utils.UUID.batch_generate(["file1.md", "file2.md"], type: :osint_path)
      iex> is_map(result) and map_size(result) == 2
      true

  """
  @spec batch_generate([String.t()], keyword()) :: %{String.t() => String.t()}
  def batch_generate(inputs, opts \\ []) when is_list(inputs) do
    type = Keyword.get(opts, :type, :string)
    prefix = Keyword.get(opts, :prefix, "")
    extra = Keyword.get(opts, :extra)

    inputs
    |> Enum.map(fn input ->
      uuid =
        case type do
          :osint_path -> from_osint_path(prefix <> input)
          :prompt when is_integer(extra) -> from_prompt(prefix <> input, extra)
          :agent when is_binary(extra) -> from_agent(prefix <> input, extra)
          :adapter -> from_adapter(prefix <> input, extra)
          :string -> from_string(prefix <> input)
          _ -> from_string(prefix <> input)
        end

      {input, uuid}
    end)
    |> Map.new()
  end

  @doc """
  Generates a namespace-based UUID for a specific domain.

  ## Parameters

    - `domain` - Domain name (e.g., "llm", "storage", "osint")
    - `identifier` - Unique identifier within the domain

  ## Returns

    - String UUID

  ## Examples

      iex> PrismaticCore.Utils.UUID.from_domain("llm", "memory-session-123")
      "aa8cb9fb-28a3-541a-88c8-4df53a322767"

  """
  @spec from_domain(String.t(), String.t()) :: String.t()
  def from_domain(domain, identifier) when is_binary(domain) and is_binary(identifier) do
    from_string("#{domain}:#{identifier}")
  end
end
