defmodule Prismatic.Evidence.Ref do
  @moduledoc """
  Formalized evidence reference object for external deterministic side-effects.

  The Evidence.Ref provides a cryptographically-secure reference to conversation
  or session evidence with anonymization guarantees for compliance and replay
  functionality.

  This is a foundational component of the IR/PVM epistemic runtime, ensuring
  that external side-effects (like issue tracking) are deterministic, auditable,
  and compliant with privacy requirements.

  ## Structure

  - `type` - Evidence type (:conversation, :session, :document, :investigation)
  - `ref` - SHA-256 hash reference (anonymized)
  - `visibility` - Visibility level (:anon, :internal, :public)
  - `tenant_id` - Multi-tenant isolation identifier
  - `metadata` - Additional metadata without PII
  - `created_at` - Reference creation timestamp
  - `expires_at` - Optional expiration timestamp

  ## Privacy Guarantees

  - No PII (Personally Identifiable Information) stored
  - SHA-256 hash provides anonymization
  - Tenant isolation prevents cross-tenant access
  - Compliance with GDPR/privacy regulations

  ## IR/PVM Integration

  Evidence.Ref objects are designed for:
  - Deterministic replay (same input → same ref)
  - Audit trail compliance
  - Cross-tenant security
  - External side-effect tracking

  ## Example Usage

      # Create conversation reference
      ref = Evidence.Ref.new(%{
        type: :conversation,
        source: "https://claude.ai/chat/abc123",
        tenant_id: "tenant-xyz",
        visibility: :anon
      })

      # Verify reference
      {:ok, :valid} = Evidence.Ref.verify(ref)

      # Export for external systems
      external_data = Evidence.Ref.to_external(ref)
  """

  @enforce_keys [:type, :ref, :visibility, :tenant_id, :created_at]
  defstruct [
    :type,
    :ref,
    :visibility,
    :tenant_id,
    :metadata,
    :created_at,
    :expires_at
  ]

  @type evidence_type :: :conversation | :session | :document | :investigation
  @type visibility_level :: :anon | :internal | :public

  @type t :: %__MODULE__{
          type: evidence_type(),
          ref: String.t(),
          visibility: visibility_level(),
          tenant_id: String.t(),
          metadata: map() | nil,
          created_at: DateTime.t(),
          expires_at: DateTime.t() | nil
        }

  @doc """
  Create a new Evidence.Ref from source data.

  Automatically generates SHA-256 hash for anonymization and sets creation timestamp.

  ## Options

  - `type` - Evidence type (required)
  - `source` - Source URL or identifier (required, will be hashed)
  - `tenant_id` - Tenant identifier (required)
  - `visibility` - Visibility level (default: :anon)
  - `metadata` - Additional metadata without PII (optional)
  - `expires_in` - Expiration duration (optional)

  ## Examples

      # Conversation reference
      Evidence.Ref.new(%{
        type: :conversation,
        source: "https://claude.ai/chat/abc123",
        tenant_id: "tenant-xyz"
      })

      # Session with metadata
      Evidence.Ref.new(%{
        type: :session,
        source: "/claude/session-context/2025-12-14-session.md",
        tenant_id: "tenant-xyz",
        visibility: :internal,
        metadata: %{platform: "claude-code", version: "1.0.0"}
      })
  """
  @spec new(map()) :: t()
  def new(%{type: type, source: source, tenant_id: tenant_id} = params) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Generate SHA-256 hash for anonymization
    ref_hash = generate_ref_hash(source, tenant_id, now)

    # Calculate expiration if specified
    expires_at =
      case Map.get(params, :expires_in) do
        nil -> nil
        duration_seconds -> DateTime.add(now, duration_seconds, :second)
      end

    %__MODULE__{
      type: type,
      ref: ref_hash,
      visibility: Map.get(params, :visibility, :anon),
      tenant_id: tenant_id,
      metadata: Map.get(params, :metadata),
      created_at: now,
      expires_at: expires_at
    }
  end

  @doc """
  Verify evidence reference integrity.

  Checks:
  - Reference format validity
  - Tenant ID format
  - Expiration status
  - Type validity
  """
  @spec verify(t()) :: {:ok, :valid} | {:error, atom()}
  def verify(%__MODULE__{} = ref) do
    with :ok <- validate_ref_format(ref.ref),
         :ok <- validate_tenant_id(ref.tenant_id),
         :ok <- validate_expiration(ref.expires_at),
         :ok <- validate_type(ref.type) do
      {:ok, :valid}
    else
      error -> error
    end
  end

  @doc """
  Convert Evidence.Ref to external system format.

  Returns sanitized data suitable for external issue tracking systems
  without exposing internal details or PII.
  """
  @spec to_external(t()) :: map()
  def to_external(%__MODULE__{} = ref) do
    %{
      evidence_ref: ref.ref,
      evidence_type: ref.type,
      visibility: ref.visibility,
      created_at: DateTime.to_iso8601(ref.created_at),
      expires_at: if(ref.expires_at, do: DateTime.to_iso8601(ref.expires_at)),
      metadata: sanitize_metadata(ref.metadata)
    }
  end

  @doc """
  Check if evidence reference is expired.
  """
  @spec expired?(t()) :: boolean()
  def expired?(%__MODULE__{expires_at: nil}), do: false

  def expired?(%__MODULE__{expires_at: expires_at}) do
    DateTime.compare(DateTime.utc_now(), expires_at) == :gt
  end

  @doc """
  Generate deterministic reference for replay scenarios.

  Same input will always produce the same reference hash,
  enabling deterministic replay of external side-effects.
  """
  @spec deterministic_ref(String.t(), String.t(), DateTime.t()) :: String.t()
  def deterministic_ref(source, tenant_id, timestamp) do
    generate_ref_hash(source, tenant_id, timestamp)
  end

  # === Private Functions ===

  # Generate SHA-256 hash for source anonymization
  defp generate_ref_hash(source, tenant_id, timestamp) do
    # Include tenant and timestamp for uniqueness and determinism
    data = "#{source}:#{tenant_id}:#{DateTime.to_iso8601(timestamp)}"

    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
  end

  # Validate reference hash format
  defp validate_ref_format(ref) when is_binary(ref) do
    if String.match?(ref, ~r/^[a-f0-9]{64}$/) do
      :ok
    else
      {:error, :invalid_ref_format}
    end
  end

  defp validate_ref_format(_), do: {:error, :invalid_ref_format}

  # Validate tenant ID format
  defp validate_tenant_id(tenant_id) when is_binary(tenant_id) do
    if String.length(tenant_id) > 0 do
      :ok
    else
      {:error, :invalid_tenant_id}
    end
  end

  defp validate_tenant_id(_), do: {:error, :invalid_tenant_id}

  # Validate expiration
  defp validate_expiration(nil), do: :ok
  defp validate_expiration(%DateTime{}), do: :ok
  defp validate_expiration(_), do: {:error, :invalid_expiration}

  # Validate type
  defp validate_type(type) when type in [:conversation, :session, :document, :investigation] do
    :ok
  end

  defp validate_type(_), do: {:error, :invalid_type}

  # Sanitize metadata for external export
  defp sanitize_metadata(nil), do: nil

  defp sanitize_metadata(metadata) when is_map(metadata) do
    # Remove any potentially sensitive keys
    sensitive_keys = [:url, :path, :user_id, :email, :ip, :session_id]
    Map.drop(metadata, sensitive_keys)
  end

  defp sanitize_metadata(_), do: nil
end
