defmodule Prismatic.LLM.RuntimeMetadata do
  @moduledoc """
  Metadata structure for LLM runtime operations.

  Enforces tenant isolation, session tracking, and audit trail requirements
  for all LLM interactions in the Prismatic Platform. This module provides
  the foundational metadata layer required for:

  - **Deterministic Replay**: Session-based request tracking for reproducibility
  - **Multi-tenancy Isolation**: Strict tenant boundaries for data segregation
  - **Epistemic Reasoning**: Investigation and evidence graph linkage
  - **Audit Trails**: Complete request provenance tracking

  ## Architecture Integration

  This module integrates with the RuntimeAdapter to provide comprehensive
  metadata for every LLM request:

  ```
  User Request → RuntimeMetadata.build/1 → RuntimeAdapter.send_request/1
       ↓
  RuntimeMetadata (tenant_id, session_id, investigation_id, evidence_ref)
       ↓
  Blackboard Storage → Audit Trail → Deterministic Replay
  ```

  ## Supported Providers

  - `:ollama` - Local Ollama server
  - `:openai` - OpenAI GPT models
  - `:anthropic` - Anthropic Claude models
  - `:lm_studio` - Local LM Studio server

  ## Usage

  ### Basic Metadata Construction

      iex> {:ok, metadata} = Prismatic.LLM.RuntimeMetadata.build(%{
      ...>   tenant_id: "tenant_acme",
      ...>   session_id: "session_abc123",
      ...>   provider: :ollama
      ...> })
      iex> metadata.tenant_id
      "tenant_acme"
      iex> metadata.session_id
      "session_abc123"
      iex> is_struct(metadata.timestamp, DateTime)
      true

  ### With Investigation Context

      iex> {:ok, metadata} = Prismatic.LLM.RuntimeMetadata.build(%{
      ...>   tenant_id: "tenant_corp",
      ...>   session_id: "session_xyz789",
      ...>   provider: :anthropic,
      ...>   investigation_id: "inv_12345",
      ...>   evidence_ref: "evd_67890",
      ...>   tags: %{priority: "high", domain: "osint"}
      ...> })
      iex> metadata.investigation_id
      "inv_12345"
      iex> metadata.evidence_ref
      "evd_67890"
      iex> metadata.tags
      %{priority: "high", domain: "osint"}

  ### Validation

      iex> {:error, reason} = Prismatic.LLM.RuntimeMetadata.build(%{
      ...>   tenant_id: "",
      ...>   session_id: "session_123",
      ...>   provider: :ollama
      ...> })
      iex> reason
      :tenant_id_required

      iex> {:error, reason} = Prismatic.LLM.RuntimeMetadata.build(%{
      ...>   tenant_id: "tenant_1",
      ...>   session_id: "session_1",
      ...>   provider: :invalid_provider
      ...> })
      iex> reason
      :invalid_provider

  ## Struct Fields

  | Field | Type | Required | Description |
  |-------|------|----------|-------------|
  | `tenant_id` | binary | Yes | Multi-tenancy enforcement identifier |
  | `session_id` | binary | Yes | Session tracking for replay capability |
  | `investigation_id` | binary | No | Investigation context linkage |
  | `evidence_ref` | binary | No | Evidence graph reference |
  | `provider` | atom | Yes | LLM provider (:ollama, :openai, :anthropic, :lm_studio) |
  | `timestamp` | DateTime | Yes | Event ordering timestamp (auto-generated) |
  | `tags` | map | No | Additional metadata tags (default: %{}) |
  """

  @enforce_keys [:tenant_id, :session_id, :provider, :timestamp]
  defstruct [
    :tenant_id,
    :session_id,
    :investigation_id,
    :evidence_ref,
    :provider,
    :timestamp,
    tags: %{}
  ]

  @type provider :: :ollama | :openai | :anthropic | :lm_studio

  @type t :: %__MODULE__{
          tenant_id: binary(),
          session_id: binary(),
          investigation_id: binary() | nil,
          evidence_ref: binary() | nil,
          provider: provider(),
          timestamp: DateTime.t(),
          tags: map()
        }

  @valid_providers [:ollama, :openai, :anthropic, :lm_studio]

  @doc """
  Builds a RuntimeMetadata struct from an options map.

  Automatically sets the timestamp to the current UTC time if not provided.
  Tags default to an empty map if not specified.

  ## Parameters

  - `opts` - Map with the following keys:
    - `:tenant_id` (required) - Multi-tenancy identifier (non-empty binary)
    - `:session_id` (required) - Session identifier (non-empty binary)
    - `:provider` (required) - LLM provider atom (:ollama, :openai, :anthropic, :lm_studio)
    - `:investigation_id` (optional) - Investigation context reference
    - `:evidence_ref` (optional) - Evidence graph linkage
    - `:tags` (optional) - Additional metadata map (default: %{})
    - `:timestamp` (optional) - Custom timestamp (default: DateTime.utc_now())

  ## Returns

  - `{:ok, %RuntimeMetadata{}}` - Successfully constructed metadata
  - `{:error, reason}` - Validation failure with descriptive reason

  ## Examples

      iex> {:ok, meta} = Prismatic.LLM.RuntimeMetadata.build(%{
      ...>   tenant_id: "acme",
      ...>   session_id: "sess_1",
      ...>   provider: :ollama
      ...> })
      iex> meta.tenant_id
      "acme"

      iex> {:error, reason} = Prismatic.LLM.RuntimeMetadata.build(%{
      ...>   session_id: "sess_1",
      ...>   provider: :ollama
      ...> })
      iex> reason
      :tenant_id_required
  """
  @spec build(map()) :: {:ok, t()} | {:error, atom()}
  def build(opts) when is_map(opts) do
    with {:ok, tenant_id} <- validate_binary_field(opts, :tenant_id, :tenant_id_required),
         {:ok, session_id} <- validate_binary_field(opts, :session_id, :session_id_required),
         {:ok, provider} <- validate_provider(opts),
         {:ok, investigation_id} <- validate_optional_binary(opts, :investigation_id),
         {:ok, evidence_ref} <- validate_optional_binary(opts, :evidence_ref),
         {:ok, timestamp} <- validate_timestamp(opts),
         {:ok, tags} <- validate_tags(opts) do
      metadata = %__MODULE__{
        tenant_id: tenant_id,
        session_id: session_id,
        provider: provider,
        investigation_id: investigation_id,
        evidence_ref: evidence_ref,
        timestamp: timestamp,
        tags: tags
      }

      {:ok, metadata}
    end
  end

  def build(_opts), do: {:error, :invalid_options}

  @doc """
  Validates a RuntimeMetadata struct, raising on validation failure.

  This function is useful when you have a pre-constructed struct that needs
  validation before use. It performs all the same validations as `build/1`
  but operates on an existing struct.

  ## Parameters

  - `metadata` - A RuntimeMetadata struct to validate

  ## Returns

  - `{:ok, %RuntimeMetadata{}}` - The validated metadata (unchanged)

  ## Raises

  - `ArgumentError` - If validation fails, with a descriptive message

  ## Examples

      iex> metadata = %Prismatic.LLM.RuntimeMetadata{
      ...>   tenant_id: "tenant_1",
      ...>   session_id: "session_1",
      ...>   provider: :ollama,
      ...>   timestamp: DateTime.utc_now()
      ...> }
      iex> {:ok, validated} = Prismatic.LLM.RuntimeMetadata.validate!(metadata)
      iex> validated.tenant_id
      "tenant_1"

      iex> metadata = %Prismatic.LLM.RuntimeMetadata{
      ...>   tenant_id: "",
      ...>   session_id: "session_1",
      ...>   provider: :ollama,
      ...>   timestamp: DateTime.utc_now()
      ...> }
      iex> Prismatic.LLM.RuntimeMetadata.validate!(metadata)
      ** (ArgumentError) Validation failed: tenant_id_required
  """
  @spec validate!(t()) :: {:ok, t()} | no_return()
  def validate!(%__MODULE__{} = metadata) do
    validations = [
      {&validate_binary_value/2, [metadata.tenant_id, :tenant_id_required]},
      {&validate_binary_value/2, [metadata.session_id, :session_id_required]},
      {&validate_provider_value/1, [metadata.provider]},
      {&validate_optional_binary_value/2, [metadata.investigation_id, :invalid_investigation_id]},
      {&validate_optional_binary_value/2, [metadata.evidence_ref, :invalid_evidence_ref]},
      {&validate_timestamp_value/1, [metadata.timestamp]},
      {&validate_tags_value/1, [metadata.tags]}
    ]

    Enum.each(validations, fn {validator, args} ->
      case apply(validator, args) do
        :ok -> :ok
        {:error, reason} -> raise ArgumentError, "Validation failed: #{reason}"
      end
    end)

    {:ok, metadata}
  end

  @doc """
  Returns the list of valid LLM providers.

  ## Examples

      iex> Prismatic.LLM.RuntimeMetadata.valid_providers()
      [:ollama, :openai, :anthropic, :lm_studio]
  """
  @spec valid_providers() :: [provider()]
  def valid_providers, do: @valid_providers

  @doc """
  Checks if a given provider is valid.

  ## Examples

      iex> Prismatic.LLM.RuntimeMetadata.valid_provider?(:ollama)
      true

      iex> Prismatic.LLM.RuntimeMetadata.valid_provider?(:invalid)
      false
  """
  @spec valid_provider?(atom()) :: boolean()
  def valid_provider?(provider) when is_atom(provider) do
    provider in @valid_providers
  end

  def valid_provider?(_), do: false

  @doc """
  Converts metadata to a map suitable for Blackboard storage.

  This function serializes the metadata struct to a plain map that can be
  stored in the Blackboard knowledge system for audit trails and replay.

  ## Examples

      iex> metadata = %Prismatic.LLM.RuntimeMetadata{
      ...>   tenant_id: "tenant_1",
      ...>   session_id: "session_1",
      ...>   provider: :ollama,
      ...>   timestamp: ~U[2025-01-01 12:00:00Z],
      ...>   tags: %{key: "value"}
      ...> }
      iex> map = Prismatic.LLM.RuntimeMetadata.to_blackboard_map(metadata)
      iex> map.tenant_id
      "tenant_1"
      iex> map.provider
      :ollama
  """
  @spec to_blackboard_map(t()) :: map()
  def to_blackboard_map(%__MODULE__{} = metadata) do
    %{
      tenant_id: metadata.tenant_id,
      session_id: metadata.session_id,
      investigation_id: metadata.investigation_id,
      evidence_ref: metadata.evidence_ref,
      provider: metadata.provider,
      timestamp: metadata.timestamp,
      tags: metadata.tags
    }
  end

  @doc """
  Creates a copy of metadata with updated fields.

  Useful for creating related metadata entries while preserving tenant and
  session context.

  ## Parameters

  - `metadata` - Base RuntimeMetadata struct
  - `updates` - Map of fields to update

  ## Examples

      iex> {:ok, base} = Prismatic.LLM.RuntimeMetadata.build(%{
      ...>   tenant_id: "tenant_1",
      ...>   session_id: "session_1",
      ...>   provider: :ollama
      ...> })
      iex> {:ok, updated} = Prismatic.LLM.RuntimeMetadata.update(base, %{
      ...>   investigation_id: "inv_new",
      ...>   tags: %{updated: true}
      ...> })
      iex> updated.investigation_id
      "inv_new"
      iex> updated.tenant_id
      "tenant_1"
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, atom()}
  def update(%__MODULE__{} = metadata, updates) when is_map(updates) do
    merged_opts =
      metadata
      |> to_blackboard_map()
      |> Map.merge(updates)

    build(merged_opts)
  end

  # Private validation functions

  @spec validate_binary_field(map(), atom(), atom()) :: {:ok, binary()} | {:error, atom()}
  defp validate_binary_field(opts, key, error_reason) do
    case Map.get(opts, key) do
      value when is_binary(value) and byte_size(value) > 0 ->
        {:ok, value}

      _ ->
        {:error, error_reason}
    end
  end

  @spec validate_binary_value(binary() | nil, atom()) :: :ok | {:error, atom()}
  defp validate_binary_value(value, error_reason) do
    if is_binary(value) and byte_size(value) > 0 do
      :ok
    else
      {:error, error_reason}
    end
  end

  @spec validate_provider(map()) :: {:ok, provider()} | {:error, atom()}
  defp validate_provider(opts) do
    case Map.get(opts, :provider) do
      provider when provider in @valid_providers ->
        {:ok, provider}

      nil ->
        {:error, :provider_required}

      _ ->
        {:error, :invalid_provider}
    end
  end

  @spec validate_provider_value(atom()) :: :ok | {:error, atom()}
  defp validate_provider_value(provider) do
    if provider in @valid_providers do
      :ok
    else
      {:error, :invalid_provider}
    end
  end

  @spec validate_optional_binary(map(), atom()) :: {:ok, binary() | nil} | {:error, atom()}
  defp validate_optional_binary(opts, key) do
    case Map.get(opts, key) do
      nil ->
        {:ok, nil}

      value when is_binary(value) and byte_size(value) > 0 ->
        {:ok, value}

      "" ->
        {:error, :"invalid_#{key}"}

      _ ->
        {:error, :"invalid_#{key}"}
    end
  end

  @spec validate_optional_binary_value(binary() | nil, atom()) :: :ok | {:error, atom()}
  defp validate_optional_binary_value(nil, _error_reason), do: :ok

  defp validate_optional_binary_value(value, error_reason) do
    if is_binary(value) and byte_size(value) > 0 do
      :ok
    else
      {:error, error_reason}
    end
  end

  @spec validate_timestamp(map()) :: {:ok, DateTime.t()} | {:error, atom()}
  defp validate_timestamp(opts) do
    case Map.get(opts, :timestamp) do
      nil ->
        {:ok, DateTime.truncate(DateTime.utc_now(), :second)}

      %DateTime{} = timestamp ->
        {:ok, timestamp}

      _ ->
        {:error, :invalid_timestamp}
    end
  end

  @spec validate_timestamp_value(DateTime.t() | nil) :: :ok | {:error, atom()}
  defp validate_timestamp_value(%DateTime{}), do: :ok
  defp validate_timestamp_value(_), do: {:error, :invalid_timestamp}

  @spec validate_tags(map()) :: {:ok, map()} | {:error, atom()}
  defp validate_tags(opts) do
    case Map.get(opts, :tags, %{}) do
      tags when is_map(tags) ->
        {:ok, tags}

      _ ->
        {:error, :invalid_tags}
    end
  end

  @spec validate_tags_value(map() | nil) :: :ok | {:error, atom()}
  defp validate_tags_value(nil), do: :ok
  defp validate_tags_value(tags) when is_map(tags), do: :ok
  defp validate_tags_value(_), do: {:error, :invalid_tags}
end
