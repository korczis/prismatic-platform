defmodule Prismatic.Orchestrator.DeterministicUUID do
  import Bitwise

  @moduledoc """
  Generates deterministic UUIDs for orchestrator entities.

  Provides content-based UUID generation ensuring identical inputs always
  produce identical UUIDs, enabling deterministic replay and audit trails.

  ## Usage

      iex> DeterministicUUID.generate("session", %{user: "test"}, ~U[2025-11-26 10:00:00Z])
      "886283b4-88c8-43a5-b3c7-319d2d480e07"

      # Same inputs always produce same UUID
      iex> DeterministicUUID.generate("session", %{user: "test"}, ~U[2025-11-26 10:00:00Z])
      "886283b4-88c8-43a5-b3c7-319d2d480e07"

  ## Deterministic Properties

  - **Content-based**: UUID derived from entity type + data + timestamp
  - **Reproducible**: Identical inputs always produce identical UUIDs
  - **Collision-resistant**: SHA256 hash prevents collisions
  - **Audit-friendly**: UUID encodes creation context for traceability

  """

  @doc """
  Generate deterministic UUID from entity type, data, and timestamp.

  ## Parameters

    * `entity_type` - Type of entity ("session", "job", "artifact")
    * `data` - Entity data (map or struct)
    * `timestamp` - Creation timestamp (DateTime)

  ## Returns

  String UUID in standard format (8-4-4-4-12)

  ## Examples

      iex> DeterministicUUID.generate("session", %{request: "analysis"}, ~U[2025-11-26 10:00:00Z])
      "d68fee6b-d26d-4f10-a1f2-976e3c2ff724"

      # Job UUIDs include session context
      iex> DeterministicUUID.generate("job", %{session_id: "abc", seq: 1}, ~U[2025-11-26 10:01:00Z])
      "04c3e5e5-8c13-497c-be1e-c5ca56c63c33"

  """
  @spec generate(String.t(), map() | struct(), DateTime.t()) :: String.t()
  def generate(entity_type, data, timestamp)
      when is_binary(entity_type) and is_struct(timestamp, DateTime) do
    # Create deterministic hash input
    hash_input = create_hash_input(entity_type, data, timestamp)

    # Generate SHA256 hash
    hash = :crypto.hash(:sha256, hash_input)

    # Convert to UUID format
    hash_to_uuid(hash)
  end

  @doc """
  Generate session UUID from request data and timestamp.

  Session UUIDs are deterministic based on request context and creation time.

  ## Examples

      iex> DeterministicUUID.session_uuid(%{type: "analysis", user: "test"}, ~U[2025-11-26 10:00:00Z])
      "session-20ffa2a6-45b4-4b1c-9a7f-3e8a8c9b3271"

  """
  @spec session_uuid(map(), DateTime.t()) :: String.t()
  def session_uuid(request_data, timestamp) do
    uuid = generate("session", request_data, timestamp)
    "session-#{uuid}"
  end

  @doc """
  Generate job UUID from session context and job sequence.

  Job UUIDs include session ID and sequence number for deterministic ordering.

  ## Examples

      iex> DeterministicUUID.job_uuid("session-abc", 1, %{type: "ir_execution"}, ~U[2025-11-26 10:01:00Z])
      "job-b1b403d7-6e20-426e-ad34-baa0a156e742"

  """
  @spec job_uuid(String.t(), non_neg_integer(), map(), DateTime.t()) :: String.t()
  def job_uuid(session_id, sequence, job_data, timestamp) do
    data =
      Map.merge(job_data, %{
        session_id: session_id,
        seq: sequence
      })

    uuid = generate("job", data, timestamp)
    "job-#{uuid}"
  end

  @doc """
  Generate artifact UUID from job context and artifact sequence.

  Artifact UUIDs include job ID and sequence for deterministic artifact ordering.

  ## Examples

      iex> DeterministicUUID.artifact_uuid("job-xyz", 1, %{type: "ir_result"}, ~U[2025-11-26 10:02:00Z])
      "artifact-78b9129e-27e6-4bc5-afda-5a92bacf75ac"

  """
  @spec artifact_uuid(String.t(), non_neg_integer(), map(), DateTime.t()) :: String.t()
  def artifact_uuid(job_id, sequence, artifact_data, timestamp) do
    data =
      Map.merge(artifact_data, %{
        job_id: job_id,
        seq: sequence
      })

    uuid = generate("artifact", data, timestamp)
    "artifact-#{uuid}"
  end

  @doc """
  Generate workflow UUID from workflow name, metadata, and timestamp.

  Workflow UUIDs are deterministic based on workflow definition and creation time.

  ## Examples

      iex> DeterministicUUID.workflow_uuid("osint_investigation", %{version: "1.0.0"}, ~U[2025-11-27 10:00:00Z])
      "workflow-abc123..."

  """
  @spec workflow_uuid(String.t(), map(), DateTime.t()) :: String.t()
  def workflow_uuid(workflow_name, metadata, timestamp) do
    data = Map.merge(metadata, %{name: workflow_name})
    uuid = generate("workflow", data, timestamp)
    "workflow-#{uuid}"
  end

  # Private functions

  defp create_hash_input(entity_type, data, timestamp) do
    # Convert data to deterministic string representation
    data_string =
      data
      |> normalize_data()
      |> Jason.encode!()

    # ISO timestamp for deterministic representation
    timestamp_string = DateTime.to_iso8601(timestamp)

    # Combine components for hash
    "#{entity_type}:#{data_string}:#{timestamp_string}"
  end

  defp normalize_data(data) when is_map(data) do
    # Sort keys for deterministic JSON encoding
    data
    |> Enum.sort_by(fn {key, _value} -> to_string(key) end)
    |> Enum.into(%{})
    |> Map.new(fn {key, value} -> {key, normalize_data(value)} end)
  end

  defp normalize_data(data) when is_list(data) do
    Enum.map(data, &normalize_data/1)
  end

  defp normalize_data(data) when is_struct(data) do
    data
    |> Map.from_struct()
    |> normalize_data()
  end

  defp normalize_data(data), do: data

  defp hash_to_uuid(hash) when byte_size(hash) >= 16 do
    # Extract 16 bytes from SHA256 hash
    <<
      a1::32,
      a2::16,
      a3::16,
      a4::16,
      a5::48
    >> = binary_part(hash, 0, 16)

    # Set version (4) and variant bits for UUID v4 format
    a3_with_version = (a3 &&& 0x0FFF) ||| 0x4000
    a4_with_variant = (a4 &&& 0x3FFF) ||| 0x8000

    # Format as UUID string
    :io_lib.format(
      "~8.16.0b-~4.16.0b-~4.16.0b-~4.16.0b-~12.16.0b",
      [a1, a2, a3_with_version, a4_with_variant, a5]
    )
    |> to_string()
    |> String.downcase()
  end
end
