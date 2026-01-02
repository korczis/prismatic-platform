defmodule PVM.Checkpoint.Serializer do
  @moduledoc """
  State serialization and deserialization for PVM checkpoints.

  PVM 3.0 Core Component - Phase 3.2

  ## Purpose

  Provides robust state serialization for:
  - Checkpoint persistence to disk
  - Network transfer of checkpoints
  - Long-term archival storage
  - Cross-version compatibility

  ## Serialization Formats

  - `:erlang_term` - Native Erlang term format (default, fastest)
  - `:json` - JSON format (portable, human-readable)
  - `:msgpack` - MessagePack format (compact, cross-language)
  - `:compressed_term` - Compressed Erlang term (smallest)

  ## Versioning

  All serialized data includes version information for forward compatibility.
  Old versions can be upgraded through migration functions.

  ## Example

      # Serialize to binary
      {:ok, binary} = Serializer.serialize(execution_state)

      # Deserialize from binary
      {:ok, state} = Serializer.deserialize(binary)

      # Export to JSON
      {:ok, json_string} = Serializer.to_json(execution_state)

  """

  require Logger

  # ============================================================================
  # Types
  # ============================================================================

  @type format :: :erlang_term | :json | :msgpack | :compressed_term
  @type version :: {non_neg_integer(), non_neg_integer(), non_neg_integer()}

  @type serialized_state :: %{
          version: version(),
          format: format(),
          checksum: binary(),
          data: binary(),
          metadata: map()
        }

  # Current serialization version
  @current_version {1, 0, 0}

  # Magic bytes for format identification
  @magic_erlang_term <<0xEB, 0x42>>
  @magic_json <<0x4A, 0x53>>
  @magic_msgpack <<0x4D, 0x50>>
  @magic_compressed <<0x5A, 0x4C>>

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Serializes an execution state to binary format.

  ## Options

  - `:format` - Serialization format (default: :erlang_term)
  - `:compress` - Enable compression (default: false for erlang_term)
  - `:include_metadata` - Include timestamp and other metadata (default: true)
  """
  @spec serialize(map(), keyword()) :: {:ok, binary()} | {:error, term()}
  @doc """
  Executes serialize.

    iex> PVM.Checkpoint.Serializer.serialize(%{}, arg_1)
    result

    iex> PVM.Checkpoint.Serializer.serialize(%{}, arg_2)
    result

    iex> PVM.Checkpoint.Serializer.serialize(%{}, arg_3)
    result
  """
  def serialize(state, opts \\ []) do
    format = Keyword.get(opts, :format, :erlang_term)
    compress = Keyword.get(opts, :compress, format == :compressed_term)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    try do
      # Build metadata
      metadata =
        if include_metadata do
          %{
            serialized_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            source_node: node()
          }
        else
          %{}
        end

      # Serialize data based on format
      {:ok, data} = encode_state(state, format)

      # Optionally compress
      final_data =
        if compress and format != :compressed_term do
          :zlib.compress(data)
        else
          data
        end

      # Calculate checksum
      checksum = :crypto.hash(:sha256, final_data)

      # Build serialized structure
      serialized = %{
        version: @current_version,
        format: format,
        checksum: checksum,
        data: final_data,
        metadata: metadata,
        compressed: compress
      }

      # Encode with magic bytes for format identification
      magic = get_magic_bytes(format, compress)
      binary = magic <> :erlang.term_to_binary(serialized)

      {:ok, binary}
    rescue
      error ->
        Logger.error("[PVM.Checkpoint.Serializer] Serialization failed: #{inspect(error)}")
        {:error, {:serialization_failed, error}}
    end
  end

  @doc """
  Deserializes a binary back to execution state.

  Automatically detects format from magic bytes.
  """
  @spec deserialize(binary()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes deserialize.

    iex> PVM.Checkpoint.Serializer.deserialize(arg_1)
    result

    iex> PVM.Checkpoint.Serializer.deserialize(arg_2)
    result

    iex> PVM.Checkpoint.Serializer.deserialize(arg_3)
    result
  """
  def deserialize(binary) when is_binary(binary) and byte_size(binary) > 2 do
    try do
      # Extract magic bytes
      <<magic::binary-size(2), rest::binary>> = binary

      # Determine format
      {format, _compressed} = identify_format(magic)

      # Decode the serialized structure
      serialized = :erlang.binary_to_term(rest, [:safe])

      # Verify checksum
      case verify_checksum(serialized) do
        :ok ->
          # Handle compression
          # Note: compressed_term format uses term_to_binary compression, not zlib
          # So only decompress if it's zlib compressed (compressed flag from serialize)
          data =
            if Map.get(serialized, :compressed, false) and format != :compressed_term do
              :zlib.uncompress(serialized.data)
            else
              serialized.data
            end

          # Decode state
          decode_state(data, format, serialized.version)

        {:error, :checksum_mismatch} = error ->
          error
      end
    rescue
      error ->
        Logger.error("[PVM.Checkpoint.Serializer] Deserialization failed: #{inspect(error)}")
        {:error, {:deserialization_failed, error}}
    end
  end

  def deserialize(_invalid), do: {:error, :invalid_binary}

  @doc """
  Exports execution state to JSON string.
  """
  @spec to_json(map()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Converts to json given state.

    iex> PVM.Checkpoint.Serializer.to_json(%{})
    converted_value

    iex> PVM.Checkpoint.Serializer.to_json(%{})
    converted_value

    iex> PVM.Checkpoint.Serializer.to_json(%{})
    converted_value
  """
  def to_json(state) do
    case serialize(state, format: :json, compress: false) do
      {:ok, binary} ->
        # Extract JSON data from serialized structure
        <<_magic::binary-size(2), rest::binary>> = binary
        serialized = :erlang.binary_to_term(rest, [:safe])
        {:ok, serialized.data}

      error ->
        error
    end
  end

  @doc """
  Imports execution state from JSON string.
  """
  @spec from_json(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Creates from json given json string.

    iex> PVM.Checkpoint.Serializer.from_json(arg_1)
    created_value

    iex> PVM.Checkpoint.Serializer.from_json(arg_2)
    created_value

    iex> PVM.Checkpoint.Serializer.from_json(arg_3)
    created_value
  """
  def from_json(json_string) when is_binary(json_string) do
    try do
      decoded = Jason.decode!(json_string)
      # Convert string keys to atoms for known fields
      state = atomize_keys(decoded)
      {:ok, state}
    rescue
      error ->
        {:error, {:json_parse_failed, error}}
    end
  end

  @doc """
  Returns the current serialization version.
  """
  @spec current_version() :: version()
  def current_version, do: @current_version

  @doc """
  Checks if a binary is a valid serialized state.
  """
  @spec valid?(binary()) :: boolean()
  def valid?(binary) when is_binary(binary) and byte_size(binary) > 2 do
    <<magic::binary-size(2), _rest::binary>> = binary

    case identify_format(magic) do
      {:unknown, _} -> false
      _ -> true
    end
  end

  def valid?(_), do: false

  @doc """
  Gets format information from serialized binary.
  """
  @spec get_format_info(binary()) :: {:ok, map()} | {:error, :invalid_binary}
  @doc """
  Gets format info given binary.

    iex> PVM.Checkpoint.Serializer.get_format_info(arg_1)
    {:ok, result}

    iex> PVM.Checkpoint.Serializer.get_format_info(arg_2)
    {:ok, result}

    iex> PVM.Checkpoint.Serializer.get_format_info(arg_3)
    {:ok, result}
  """
  def get_format_info(binary) when is_binary(binary) and byte_size(binary) > 2 do
    <<magic::binary-size(2), rest::binary>> = binary
    {format, compressed} = identify_format(magic)

    try do
      serialized = :erlang.binary_to_term(rest, [:safe])

      {:ok,
       %{
         format: format,
         compressed: compressed,
         version: serialized.version,
         checksum: Base.encode16(serialized.checksum, case: :lower),
         data_size: byte_size(serialized.data),
         metadata: serialized.metadata
       }}
    rescue
      _ -> {:error, :invalid_binary}
    end
  end

  def get_format_info(_), do: {:error, :invalid_binary}

  @doc """
  Migrates state from an older version to current version.
  """
  @spec migrate(map(), version()) :: {:ok, map()} | {:error, :unsupported_version}
  @doc """
  Executes migrate.

    iex> PVM.Checkpoint.Serializer.migrate(%{}, arg_1)
    result

    iex> PVM.Checkpoint.Serializer.migrate(%{}, arg_2)
    result

    iex> PVM.Checkpoint.Serializer.migrate(%{}, arg_3)
    result
  """
  def migrate(state, version) do
    case version do
      {1, 0, 0} ->
        # Current version, no migration needed
        {:ok, state}

      {0, _, _} ->
        # Version 0.x.x - apply legacy migrations
        migrated = apply_legacy_migrations(state)
        {:ok, migrated}

      _ ->
        {:error, :unsupported_version}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp encode_state(state, :erlang_term) do
    {:ok, :erlang.term_to_binary(state)}
  end

  defp encode_state(state, :compressed_term) do
    binary = :erlang.term_to_binary(state, [:compressed])
    {:ok, binary}
  end

  defp encode_state(state, :json) do
    prepared = prepare_for_json(state)
    case Jason.encode(prepared) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode_failed, reason}}
    end
  end

  defp encode_state(state, :msgpack) do
    # MessagePack encoding using Erlang term serialization as fallback
    # In production, use msgpax or similar library
    binary = :erlang.term_to_binary(state)
    {:ok, binary}
  end

  defp decode_state(data, :erlang_term, _version) do
    state = :erlang.binary_to_term(data, [:safe])
    {:ok, state}
  end

  defp decode_state(data, :compressed_term, _version) do
    state = :erlang.binary_to_term(data, [:safe])
    {:ok, state}
  end

  defp decode_state(data, :json, _version) do
    case Jason.decode(data) do
      {:ok, decoded} ->
        {:ok, atomize_keys(decoded)}

      {:error, reason} ->
        {:error, {:json_decode_failed, reason}}
    end
  end

  defp decode_state(data, :msgpack, _version) do
    state = :erlang.binary_to_term(data, [:safe])
    {:ok, state}
  end

  defp get_magic_bytes(:erlang_term, false), do: @magic_erlang_term
  defp get_magic_bytes(:erlang_term, true), do: @magic_compressed
  defp get_magic_bytes(:compressed_term, _), do: @magic_compressed
  defp get_magic_bytes(:json, _), do: @magic_json
  defp get_magic_bytes(:msgpack, _), do: @magic_msgpack

  defp identify_format(@magic_erlang_term), do: {:erlang_term, false}
  defp identify_format(@magic_compressed), do: {:compressed_term, true}
  defp identify_format(@magic_json), do: {:json, false}
  defp identify_format(@magic_msgpack), do: {:msgpack, false}
  defp identify_format(_), do: {:unknown, false}

  defp verify_checksum(%{checksum: expected, data: data}) do
    actual = :crypto.hash(:sha256, data)

    if actual == expected do
      :ok
    else
      {:error, :checksum_mismatch}
    end
  end

  defp prepare_for_json(state) when is_map(state) do
    state
    |> Enum.map(fn {k, v} -> {to_string(k), prepare_for_json(v)} end)
    |> Enum.into(%{})
  end

  defp prepare_for_json(list) when is_list(list) do
    Enum.map(list, &prepare_for_json/1)
  end

  defp prepare_for_json(tuple) when is_tuple(tuple) do
    tuple |> Tuple.to_list() |> prepare_for_json()
  end

  defp prepare_for_json(pid) when is_pid(pid) do
    inspect(pid)
  end

  defp prepare_for_json(ref) when is_reference(ref) do
    inspect(ref)
  end

  defp prepare_for_json(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  defp prepare_for_json(%Date{} = date) do
    Date.to_iso8601(date)
  end

  defp prepare_for_json(binary) when is_binary(binary) do
    if String.printable?(binary) do
      binary
    else
      Base.encode64(binary)
    end
  end

  defp prepare_for_json(atom) when is_atom(atom), do: Atom.to_string(atom)
  defp prepare_for_json(value), do: value

  defp atomize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn
      {k, v} when is_binary(k) ->
        key =
          try do
            String.to_existing_atom(k)
          rescue
            ArgumentError -> k
          end

        {key, atomize_keys(v)}

      {k, v} ->
        {k, atomize_keys(v)}
    end)
    |> Enum.into(%{})
  end

  defp atomize_keys(list) when is_list(list) do
    Enum.map(list, &atomize_keys/1)
  end

  defp atomize_keys(value), do: value

  defp apply_legacy_migrations(state) do
    # Add any legacy state migrations here
    state
    |> ensure_required_fields()
  end

  defp ensure_required_fields(state) do
    defaults = %{
      instruction_pointer: 0,
      variables: %{},
      stack: [],
      execution_context: %{},
      metrics: %{}
    }

    Map.merge(defaults, state)
  end
end
