defmodule PrismaticStorageCore.Contracts.ArtifactContract do
  @moduledoc """
  Contract specification for Epistemic Artifacts.

  An artifact represents raw data captured from a source with complete provenance
  metadata for audit, replay, and deduplication. This contract enforces:

  - Content-addressable storage via SHA-256 hashing
  - Immutable artifact structure
  - Complete provenance chain traceability
  - Request fingerprinting for deduplication

  ## Provenance Chain

  ```
  Source → Request → Artifact → Extraction → Assertion
  ```

  ## Required Fields

  | Field | Type | Description |
  |-------|------|-------------|
  | id | String.t() | Unique artifact identifier |
  | source_id | atom() | Source that produced this artifact |
  | entity_ref | map() | Entity being investigated |
  | content_hash | String.t() | SHA-256 hash of raw_data |
  | content_type | String.t() | MIME type of content |
  | raw_data | binary() | Actual raw content |
  | fetched_at | DateTime.t() | When artifact was fetched |
  | request_fingerprint | String.t() | Hash of request parameters |

  ## Optional Fields

  | Field | Type | Description |
  |-------|------|-------------|
  | url | String.t() | Source URL if applicable |
  | metadata | map() | Additional context |
  | ttl_seconds | integer() | Time-to-live for staleness |

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #121 EP-002 Ingestion Contract Architecture

  ## Examples

      iex> artifact = %{
      ...>   id: "artifact_123",
      ...>   source_id: :dns_resolver,
      ...>   entity_ref: %{type: :domain, name: "example.com"},
      ...>   content_hash: "abc123def456...",
      ...>   content_type: "text/plain",
      ...>   raw_data: "192.168.1.1",
      ...>   fetched_at: ~U[2025-12-14 10:00:00Z],
      ...>   request_fingerprint: "fp_abc123"
      ...> }
      iex> ArtifactContract.validate(artifact)
      :ok
  """

  require Logger

  @type validation_error :: {atom(), String.t()}

  @type artifact :: %{
          required(:id) => String.t(),
          required(:source_id) => atom(),
          required(:entity_ref) => map(),
          required(:content_hash) => String.t(),
          required(:content_type) => String.t(),
          required(:raw_data) => binary(),
          required(:fetched_at) => DateTime.t(),
          required(:request_fingerprint) => String.t(),
          optional(:url) => String.t() | nil,
          optional(:metadata) => map(),
          optional(:ttl_seconds) => integer() | nil
        }

  @required_fields [
    :id,
    :source_id,
    :entity_ref,
    :content_hash,
    :content_type,
    :raw_data,
    :fetched_at,
    :request_fingerprint
  ]

  @type_specs %{
    id: :string,
    source_id: :atom,
    entity_ref: :map,
    content_hash: :string,
    content_type: :string,
    raw_data: :binary,
    fetched_at: :datetime,
    request_fingerprint: :string,
    url: {:nullable, :string},
    metadata: :map,
    ttl_seconds: {:nullable, :integer}
  }

  @constraints %{
    id: %{min_length: 1, max_length: 255, pattern: ~r/^artifact_/},
    content_hash: %{min_length: 64, max_length: 64, pattern: ~r/^[a-f0-9]{64}$/},
    content_type: %{max_length: 255},
    request_fingerprint: %{min_length: 16, max_length: 64}
  }

  @doc """
  Validates an artifact against the contract specification.

  ## Parameters

  - `artifact` - Map containing artifact fields

  ## Returns

  - `:ok` - Artifact is valid
  - `{:error, errors}` - Validation failed with list of errors

  ## Examples

      iex> ArtifactContract.validate(%{id: "artifact_1", source_id: :dns, ...})
      :ok

      iex> ArtifactContract.validate(%{})
      {:error, [{:missing_required, "id"}, ...]}
  """
  @spec validate(map()) :: :ok | {:error, [validation_error()]}
  def validate(artifact) when is_map(artifact) do
    errors =
      []
      |> validate_required_fields(artifact)
      |> validate_types(artifact)
      |> validate_constraints(artifact)
      |> validate_content_hash_integrity(artifact)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  def validate(_), do: {:error, [{:invalid_input, "artifact must be a map"}]}

  @doc """
  Validates an artifact and returns detailed validation result.

  ## Parameters

  - `artifact` - Map containing artifact fields

  ## Returns

  - `{:ok, validated_artifact}` - Artifact is valid, returns normalized artifact
  - `{:error, errors}` - Validation failed with list of errors
  """
  @spec validate_and_normalize(map()) :: {:ok, artifact()} | {:error, [validation_error()]}
  @doc """
  Validates and normalize given artifact.

    iex> PrismaticStorageCore.Contracts.ArtifactContract.validate_and_normalize(arg_1)
    {:ok, validated}

    iex> PrismaticStorageCore.Contracts.ArtifactContract.validate_and_normalize(arg_2)
    {:ok, validated}

    iex> PrismaticStorageCore.Contracts.ArtifactContract.validate_and_normalize(arg_3)
    {:ok, validated}
  """
  def validate_and_normalize(artifact) when is_map(artifact) do
    case validate(artifact) do
      :ok ->
        normalized =
          artifact
          |> Map.put_new(:metadata, %{})
          |> Map.put_new(:url, nil)
          |> Map.put_new(:ttl_seconds, nil)

        {:ok, normalized}

      error ->
        error
    end
  end

  @doc """
  Verifies that the content_hash matches the raw_data.

  ## Parameters

  - `artifact` - Artifact to verify

  ## Returns

  - `true` - Hash matches
  - `false` - Hash mismatch
  """
  @spec verify_integrity(artifact()) :: boolean()
  def verify_integrity(%{content_hash: expected_hash, raw_data: raw_data}) do
    actual_hash = compute_hash(raw_data)
    actual_hash == expected_hash
  end

  def verify_integrity(_), do: false

  @doc """
  Computes SHA-256 hash of binary data.

  ## Parameters

  - `data` - Binary data to hash

  ## Returns

  - 64-character lowercase hex string
  """
  @spec compute_hash(binary()) :: String.t()
  @doc """
  Computes hash given data.

    iex> PrismaticStorageCore.Contracts.ArtifactContract.compute_hash(arg_1)
    result

    iex> PrismaticStorageCore.Contracts.ArtifactContract.compute_hash(arg_2)
    result

    iex> PrismaticStorageCore.Contracts.ArtifactContract.compute_hash(arg_3)
    result
  """
  def compute_hash(data) when is_binary(data) do
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
  end

  @doc """
  Computes request fingerprint for deduplication.

  ## Parameters

  - `source_id` - Source identifier
  - `entity_ref` - Entity reference
  - `opts` - Additional request options

  ## Returns

  - 16-character fingerprint string
  """
  @spec compute_request_fingerprint(atom(), map(), keyword()) :: String.t()
  @doc """
  Computes request fingerprint given source id and given entity ref.

    iex> PrismaticStorageCore.Contracts.ArtifactContract.compute_request_fingerprint("id_1", make_ref(), arg_1)
    result

    iex> PrismaticStorageCore.Contracts.ArtifactContract.compute_request_fingerprint("id_2", make_ref(), arg_2)
    result

    iex> PrismaticStorageCore.Contracts.ArtifactContract.compute_request_fingerprint("id_3", make_ref(), arg_3)
    result
  """
  def compute_request_fingerprint(source_id, entity_ref, opts \\ []) do
    data =
      %{
        source_id: source_id,
        entity_ref: entity_ref,
        url: Keyword.get(opts, :url),
        headers: Keyword.get(opts, :headers, [])
      }
      |> :erlang.term_to_binary()

    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> String.slice(0, 16)
  end

  @doc """
  Returns the list of required fields for artifacts.
  """
  @spec required_fields() :: [atom()]
  def required_fields, do: @required_fields

  @doc """
  Returns the type specifications for artifact fields.
  """
  @spec type_specs() :: map()
  def type_specs, do: @type_specs

  @doc """
  Returns the constraints for artifact fields.
  """
  @spec constraints() :: map()
  def constraints, do: @constraints

  ## Private Functions

  defp validate_required_fields(errors, artifact) do
    @required_fields
    |> Enum.reduce(errors, fn field, acc ->
      if Map.has_key?(artifact, field) do
        acc
      else
        [{:missing_required, to_string(field)} | acc]
      end
    end)
  end

  defp validate_types(errors, artifact) do
    artifact
    |> Enum.reduce(errors, fn {key, value}, acc ->
      case Map.get(@type_specs, key) do
        nil ->
          # Unknown field - could be metadata, allow it
          acc

        expected_type ->
          if valid_type?(value, expected_type) do
            acc
          else
            [
              {:type_mismatch,
               "#{key}: expected #{inspect(expected_type)}, got #{inspect(value)}"}
              | acc
            ]
          end
      end
    end)
  end

  defp validate_constraints(errors, artifact) do
    @constraints
    |> Enum.reduce(errors, fn {field, field_constraints}, acc ->
      case Map.get(artifact, field) do
        nil ->
          acc

        value ->
          validate_field_constraints(acc, field, value, field_constraints)
      end
    end)
  end

  defp validate_content_hash_integrity(errors, artifact) do
    case artifact do
      %{content_hash: hash, raw_data: data} when is_binary(data) ->
        actual_hash = compute_hash(data)

        if actual_hash == hash do
          errors
        else
          [
            {:integrity_error,
             "content_hash does not match raw_data (expected: #{actual_hash}, got: #{hash})"}
            | errors
          ]
        end

      _ ->
        errors
    end
  end

  defp validate_field_constraints(errors, field, value, constraints) do
    constraints
    |> Enum.reduce(errors, fn {constraint_type, constraint_value}, acc ->
      case validate_constraint(value, constraint_type, constraint_value) do
        :ok -> acc
        {:error, msg} -> [{:constraint_violation, "#{field}: #{msg}"} | acc]
      end
    end)
  end

  defp validate_constraint(value, :min_length, min) when is_binary(value) do
    if String.length(value) >= min, do: :ok, else: {:error, "must be at least #{min} characters"}
  end

  defp validate_constraint(value, :max_length, max) when is_binary(value) do
    if String.length(value) <= max, do: :ok, else: {:error, "must be at most #{max} characters"}
  end

  defp validate_constraint(value, :pattern, pattern) when is_binary(value) do
    if Regex.match?(pattern, value), do: :ok, else: {:error, "does not match required pattern"}
  end

  defp validate_constraint(_value, _type, _constraint), do: :ok

  defp valid_type?(nil, {:nullable, _}), do: true
  defp valid_type?(value, {:nullable, type}), do: valid_type?(value, type)
  defp valid_type?(value, :string), do: is_binary(value)
  defp valid_type?(value, :binary), do: is_binary(value)
  defp valid_type?(value, :atom), do: is_atom(value)
  defp valid_type?(value, :integer), do: is_integer(value)
  defp valid_type?(value, :map), do: is_map(value)
  defp valid_type?(%DateTime{}, :datetime), do: true
  defp valid_type?(_, :datetime), do: false
  defp valid_type?(_, _), do: false
end
