defmodule PVM.StateManager.Snapshot do
  @moduledoc """
  State snapshot functionality for fault tolerance and debugging.

  Provides consistent point-in-time snapshots of PVM execution state
  with compression and validation.
  """

  require Logger

  defstruct [
    :id,
    :execution_id,
    :timestamp,
    :registers,
    :metadata,
    :checksum,
    :compressed
  ]

  @type t :: %__MODULE__{
    id: String.t(),
    execution_id: String.t(),
    timestamp: DateTime.t(),
    registers: list({atom(), term()}),
    metadata: map(),
    checksum: String.t(),
    compressed: boolean()
  }

  @doc """
  Creates a new snapshot from state data.
  """
  @spec create(map()) :: t()
  def create(%{execution_id: execution_id, registers: registers, metadata: metadata} = data) do
    timestamp = Map.get(data, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    compressed = Map.get(data, :compressed, true)

    # Process registers for storage
    processed_registers = if compressed do
      compress_registers(registers)
    else
      registers
    end

    snapshot = %__MODULE__{
      id: generate_snapshot_id(),
      execution_id: execution_id,
      timestamp: timestamp,
      registers: processed_registers,
      metadata: metadata,
      compressed: compressed
    }

    # Calculate checksum for integrity verification
    checksum = calculate_checksum(snapshot)

    %{snapshot | checksum: checksum}
  end

  @doc """
  Validates a snapshot for integrity and correctness.
  """
  @spec validate(t()) :: :ok | {:error, term()}
  @doc """
  Executes validate.

    iex> PVM.StateManager.Snapshot.validate(match_1)
    result

    iex> PVM.StateManager.Snapshot.validate(match_2)
    result

    iex> PVM.StateManager.Snapshot.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = snapshot) do
    with :ok <- validate_structure(snapshot),
         :ok <- validate_checksum(snapshot),
         :ok <- validate_timestamp(snapshot) do
      :ok
    else
      error -> error
    end
  end

  def validate(_), do: {:error, :invalid_snapshot_structure}

  @doc """
  Gets the registers from a snapshot, decompressing if necessary.
  """
  @spec get_registers(t()) :: list({atom(), term()})
  def get_registers(%__MODULE__{registers: registers, compressed: true}) do
    decompress_registers(registers)
  end

  def get_registers(%__MODULE__{registers: registers, compressed: false}) do
    registers
  end

  @doc """
  Serializes a snapshot for storage or transmission.
  """
  @spec serialize(t()) :: binary()
  @doc """
  Executes serialize.

    iex> PVM.StateManager.Snapshot.serialize(match_1)
    result

    iex> PVM.StateManager.Snapshot.serialize(match_2)
    result

    iex> PVM.StateManager.Snapshot.serialize(match_3)
    result
  """
  def serialize(%__MODULE__{} = snapshot) do
    :erlang.term_to_binary(snapshot, [:compressed])
  end

  @doc """
  Deserializes a snapshot from binary data.
  """
  @spec deserialize(binary()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes deserialize.

    iex> PVM.StateManager.Snapshot.deserialize(arg_1)
    result

    iex> PVM.StateManager.Snapshot.deserialize(arg_2)
    result

    iex> PVM.StateManager.Snapshot.deserialize(arg_3)
    result
  """
  def deserialize(binary) when is_binary(binary) do
    try do
      snapshot = :erlang.binary_to_term(binary)

      case validate(snapshot) do
        :ok -> {:ok, snapshot}
        error -> error
      end
    rescue
      error -> {:error, {:deserialization_failed, error}}
    end
  end

  def deserialize(_), do: {:error, :invalid_binary_data}

  @doc """
  Compresses a snapshot to reduce storage size.
  """
  @spec compress(t()) :: t()
  def compress(%__MODULE__{compressed: false, registers: registers} = snapshot) do
    compressed_registers = compress_registers(registers)

    updated_snapshot = %{snapshot |
      registers: compressed_registers,
      compressed: true
    }

    # Recalculate checksum after compression
    checksum = calculate_checksum(updated_snapshot)

    %{updated_snapshot | checksum: checksum}
  end

  def compress(%__MODULE__{compressed: true} = snapshot), do: snapshot

  @doc """
  Decompresses a snapshot.
  """
  @spec decompress(t()) :: t()
  def decompress(%__MODULE__{compressed: true, registers: registers} = snapshot) do
    decompressed_registers = decompress_registers(registers)

    updated_snapshot = %{snapshot |
      registers: decompressed_registers,
      compressed: false
    }

    # Recalculate checksum after decompression
    checksum = calculate_checksum(updated_snapshot)

    %{updated_snapshot | checksum: checksum}
  end

  def decompress(%__MODULE__{compressed: false} = snapshot), do: snapshot

  @doc """
  Gets snapshot size information.
  """
  @spec size_info(t()) :: map()
  @doc """
  Executes size info.

    iex> PVM.StateManager.Snapshot.size_info(match_1)
    result

    iex> PVM.StateManager.Snapshot.size_info(match_2)
    result

    iex> PVM.StateManager.Snapshot.size_info(match_3)
    result
  """
  def size_info(%__MODULE__{} = snapshot) do
    binary_size = :erlang.external_size(snapshot)
    register_count = length(snapshot.registers)

    %{
      total_size_bytes: binary_size,
      register_count: register_count,
      avg_register_size_bytes: if(register_count > 0, do: binary_size / register_count, else: 0),
      compressed: snapshot.compressed,
      metadata_size_bytes: :erlang.external_size(snapshot.metadata)
    }
  end

  @doc """
  Compares two snapshots for differences.
  """
  @spec diff(t(), t()) :: map()
  @doc """
  Executes diff.

    iex> PVM.StateManager.Snapshot.diff(match_1, match_1)
    result

    iex> PVM.StateManager.Snapshot.diff(match_2, match_2)
    result

    iex> PVM.StateManager.Snapshot.diff(match_3, match_3)
    result
  """
  def diff(%__MODULE__{} = snapshot1, %__MODULE__{} = snapshot2) do
    registers1 = get_registers(snapshot1) |> Enum.into(%{})
    registers2 = get_registers(snapshot2) |> Enum.into(%{})

    added = Map.drop(registers2, Map.keys(registers1)) |> Map.keys()
    removed = Map.drop(registers1, Map.keys(registers2)) |> Map.keys()

    changed = Map.keys(registers1)
    |> Enum.filter(fn key ->
      Map.has_key?(registers2, key) and Map.get(registers1, key) != Map.get(registers2, key)
    end)

    %{
      added_registers: added,
      removed_registers: removed,
      changed_registers: changed,
      unchanged_registers: Map.keys(registers1) -- (added ++ removed ++ changed),
      timestamp_diff_ms: DateTime.diff(snapshot2.timestamp, snapshot1.timestamp, :millisecond)
    }
  end

  # Private Implementation

  defp generate_snapshot_id do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:microsecond)
    random = :crypto.strong_rand_bytes(8) |> Base.encode64(padding: false)

    "snapshot_#{timestamp}_#{random}"
  end

  defp calculate_checksum(snapshot) do
    # Calculate checksum excluding the checksum field itself
    data = %{snapshot | checksum: nil}

    :crypto.hash(:sha256, :erlang.term_to_binary(data))
    |> Base.encode64()
  end

  defp validate_structure(%__MODULE__{id: id, execution_id: exec_id, timestamp: %DateTime{} = _timestamp})
       when is_binary(id) and is_binary(exec_id) do
    :ok
  end

  defp validate_structure(_), do: {:error, :invalid_structure}

  defp validate_checksum(%__MODULE__{checksum: stored_checksum} = snapshot) do
    calculated_checksum = calculate_checksum(snapshot)

    if stored_checksum == calculated_checksum do
      :ok
    else
      {:error, :checksum_mismatch}
    end
  end

  defp validate_timestamp(%__MODULE__{timestamp: timestamp}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Snapshots should not be from the future (allowing 5 minute clock skew)
    future_threshold = DateTime.add(now, 5, :minute)

    if DateTime.compare(timestamp, future_threshold) == :lt do
      :ok
    else
      {:error, :invalid_timestamp}
    end
  end

  defp compress_registers(registers) do
    # Simple compression: group by register type and compress similar values
    registers
    |> Enum.group_by(fn {_key, value} -> classify_value(value) end)
    |> Enum.flat_map(fn {_type, group} ->
      compress_group(group)
    end)
  end

  defp decompress_registers(compressed_registers) do
    # Decompression: the compression we use is still in the same format
    # In a real implementation, this would handle different compression schemes
    compressed_registers
  end

  defp classify_value(value) when is_integer(value), do: :integer
  defp classify_value(value) when is_float(value), do: :float
  defp classify_value(value) when is_binary(value), do: :binary
  defp classify_value(value) when is_list(value), do: :list
  defp classify_value(value) when is_map(value), do: :map
  defp classify_value(_), do: :other

  defp compress_group(group) do
    # For now, just return the group as-is
    # In a real implementation, this would apply compression algorithms
    # based on the value types (e.g., run-length encoding for similar values)
    group
  end
end
