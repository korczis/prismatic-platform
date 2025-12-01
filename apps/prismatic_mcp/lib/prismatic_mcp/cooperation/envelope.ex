defmodule PrismaticMcp.Cooperation.Envelope do
  @moduledoc """
  Message envelope structure for MCP cooperation protocol.

  Envelopes are the fundamental unit of communication in the cooperation framework.
  Each envelope has a specific type that determines its role in the coordination flow.

  ## Envelope Types

  - **Goal**: Orchestrator → Specialist - Define objective and constraints
  - **Plan**: Specialist → Orchestrator - Proposed approach and steps
  - **Act**: Orchestrator → Specialist - Approval to execute plan
  - **Result**: Specialist → Orchestrator - Execution outcome
  - **Checkpoint**: Orchestrator → Auditor - Milestone validation request
  - **Escalation**: Any → Orchestrator/Auditor - Problem report

  ## Envelope Structure

  All envelopes contain:
  - `id`: Unique envelope identifier
  - `type`: Envelope type (:goal, :plan, :act, :result, :checkpoint, :escalation)
  - `from`: Sender agent ID
  - `to`: Recipient agent ID
  - `session_id`: Cooperation session identifier
  - `timestamp`: Creation timestamp
  - `payload`: Type-specific payload
  - `metadata`: Additional context
  - `status`: Envelope status (:pending, :received, :processed)
  """

  @enforce_keys [:id, :type, :from, :to, :session_id, :timestamp, :payload]
  defstruct [
    :id,
    :type,
    :from,
    :to,
    :session_id,
    :timestamp,
    :received_at,
    :processed_at,
    :payload,
    metadata: %{},
    status: :pending,
    retries: 0
  ]

  @type envelope_type :: :goal | :plan | :act | :result | :checkpoint | :escalation

  @type t :: %__MODULE__{
          id: String.t(),
          type: envelope_type(),
          from: String.t(),
          to: String.t(),
          session_id: String.t(),
          timestamp: DateTime.t(),
          received_at: DateTime.t() | nil,
          processed_at: DateTime.t() | nil,
          payload: map(),
          metadata: map(),
          status: :pending | :received | :processed,
          retries: non_neg_integer()
        }

  @doc """
  Creates a new envelope.

  ## Parameters

  - `type` - Envelope type
  - `envelope_data` - Envelope configuration with :from, :to, :payload
  - `session` - Session struct containing session_id

  ## Returns

  - `{:ok, envelope}` - Successfully created envelope
  - `{:error, reason}` - Failed to create envelope
  """
  @spec create(envelope_type(), map(), map()) :: {:ok, t()} | {:error, term()}
  def create(type, envelope_data, session) do
    with :ok <- validate_type(type),
         :ok <- validate_participants(envelope_data, session),
         :ok <- validate_payload(type, envelope_data.payload) do
      envelope = %__MODULE__{
        id: generate_id(),
        type: type,
        from: envelope_data.from,
        to: envelope_data.to,
        session_id: session.id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        payload: envelope_data.payload,
        metadata: Map.get(envelope_data, :metadata, %{})
      }

      {:ok, envelope}
    end
  end

  @doc """
  Validates envelope type.
  """
  @spec validate_type(atom()) :: :ok | {:error, :invalid_type}
  def validate_type(type)
      when type in [:goal, :plan, :act, :result, :checkpoint, :escalation] do
    :ok
  end

  def validate_type(_), do: {:error, :invalid_type}

  @doc """
  Validates that participants are part of the session.
  """
  @spec validate_participants(map(), map()) :: :ok | {:error, term()}
  def validate_participants(%{from: from, to: to}, session) do
    all_participants =
      [session.orchestrator, session.auditor | session.specialists]
      |> Enum.reject(&is_nil/1)

    cond do
      from not in all_participants -> {:error, {:invalid_sender, from}}
      to not in all_participants -> {:error, {:invalid_recipient, to}}
      true -> :ok
    end
  end

  @spec validate_participants(term(), term()) :: :ok | {:error, term()}
  def validate_participants(_envelope_data, _session) do
    {:error, :missing_participants}
  end

  @doc """
  Validates envelope payload based on type.
  """
  @spec validate_payload(envelope_type(), map()) :: :ok | {:error, term()}
  def validate_payload(:goal, payload) do
    required_keys = [:objective]
    validate_required_keys(payload, required_keys)
  end

  @spec validate_payload(term(), term()) :: :ok | {:error, term()}
  def validate_payload(:plan, payload) do
    required_keys = [:steps]

    with :ok <- validate_required_keys(payload, required_keys) do
      if is_list(payload.steps) and length(payload.steps) > 0 do
        :ok
      else
        {:error, :invalid_steps}
      end
    end
  end

  @spec validate_payload(term(), term()) :: :ok | {:error, term()}
  def validate_payload(:act, payload) do
    required_keys = [:approved]
    validate_required_keys(payload, required_keys)
  end

  @spec validate_payload(term(), term()) :: :ok | {:error, term()}
  def validate_payload(:result, payload) do
    required_keys = [:status]

    with :ok <- validate_required_keys(payload, required_keys) do
      if payload.status in [:success, :failure, :partial] do
        :ok
      else
        {:error, :invalid_status}
      end
    end
  end

  @spec validate_payload(term(), term()) :: :ok | {:error, term()}
  def validate_payload(:checkpoint, payload) do
    required_keys = [:phase]
    validate_required_keys(payload, required_keys)
  end

  @spec validate_payload(term(), term()) :: :ok | {:error, term()}
  def validate_payload(:escalation, payload) do
    required_keys = [:issue, :severity]

    with :ok <- validate_required_keys(payload, required_keys) do
      if payload.severity in [:low, :medium, :high, :critical] do
        :ok
      else
        {:error, :invalid_severity}
      end
    end
  end

  @doc """
  Marks envelope as received.
  """
  @spec mark_received(t()) :: t()
  def mark_received(envelope) do
    %{envelope | status: :received, received_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Marks envelope as processed.
  """
  @spec mark_processed(t()) :: t()
  def mark_processed(envelope) do
    %{
      envelope
      | status: :processed,
        processed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Increments retry counter.
  """
  @spec increment_retries(t()) :: t()
  def increment_retries(envelope) do
    %{envelope | retries: envelope.retries + 1}
  end

  @doc """
  Checks if envelope has exceeded retry limit.
  """
  @spec retry_limit_exceeded?(t(), non_neg_integer()) :: boolean()
  def retry_limit_exceeded?(envelope, limit \\ 2) do
    envelope.retries >= limit
  end

  ## Private Functions

  defp validate_required_keys(payload, required_keys) do
    missing_keys = required_keys -- Map.keys(payload)

    if Enum.empty?(missing_keys) do
      :ok
    else
      {:error, {:missing_keys, missing_keys}}
    end
  end

  defp generate_id do
    "env_" <> (:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false))
  end
end
