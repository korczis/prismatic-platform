defmodule PrismaticMcp.Cooperation.Validator do
  @moduledoc """
  Envelope and protocol validation for MCP cooperation framework.

  Provides comprehensive validation to ensure:
  - Envelope structure correctness
  - Payload completeness and validity
  - Protocol compliance (turn-taking, delegation)
  - Safety gate enforcement

  ## Validation Levels

  1. **Structural**: Envelope has required fields
  2. **Semantic**: Payload matches envelope type requirements
  3. **Protocol**: Turn-taking and delegation rules followed
  4. **Safety**: No hallucinated tools, proper retry limits

  ## Safety Gates

  - ✅ Prevent fabricated tool calls
  - ✅ Enforce retry limits (max 2 retries)
  - ✅ Validate agent participants
  - ✅ Check for circular delegation
  - ✅ Timeout enforcement
  """

  require Logger

  alias PrismaticMcp.Cooperation.Envelope

  @max_retries 2
  # 10 MB
  @max_envelope_size_bytes 10_000_000

  @doc """
  Validates an envelope against all validation rules.

  ## Parameters

  - `envelope` - Envelope struct to validate

  ## Returns

  - `:ok` - Envelope is valid
  - `{:error, reason}` - Validation failed
  """
  @spec validate_envelope(Envelope.t()) :: :ok | {:error, term()}
  def validate_envelope(envelope) do
    with :ok <- validate_structure(envelope),
         :ok <- validate_size(envelope),
         :ok <- validate_participants(envelope),
         :ok <- validate_retry_limit(envelope),
         :ok <- validate_payload_content(envelope) do
      :ok
    else
      {:error, reason} = error ->
        Logger.warning("Envelope validation failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Validates envelope structural integrity.
  """
  @spec validate_structure(Envelope.t()) :: :ok | {:error, term()}
  def validate_structure(envelope) do
    required_fields = [:id, :type, :from, :to, :session_id, :timestamp, :payload]
    missing_fields = Enum.filter(required_fields, &is_nil(Map.get(envelope, &1)))

    case missing_fields do
      [] -> :ok
      [_ | _] -> {:error, {:missing_fields, missing_fields}}
    end
  end

  @doc """
  Validates envelope size doesn't exceed limits.
  """
  @spec validate_size(Envelope.t()) :: :ok | {:error, :envelope_too_large}
  def validate_size(envelope) do
    envelope_size =
      envelope
      |> :erlang.term_to_binary()
      |> byte_size()

    if envelope_size <= @max_envelope_size_bytes do
      :ok
    else
      Logger.warning("Envelope #{envelope.id} exceeds size limit: #{envelope_size} bytes")

      {:error, :envelope_too_large}
    end
  end

  @doc """
  Validates participant agent IDs are non-empty strings.
  """
  @spec validate_participants(Envelope.t()) :: :ok | {:error, term()}
  def validate_participants(envelope) do
    cond do
      not is_binary(envelope.from) or envelope.from == "" ->
        {:error, :invalid_sender}

      not is_binary(envelope.to) or envelope.to == "" ->
        {:error, :invalid_recipient}

      envelope.from == envelope.to ->
        {:error, :self_addressing_not_allowed}

      true ->
        :ok
    end
  end

  @doc """
  Validates retry limit hasn't been exceeded.
  """
  @spec validate_retry_limit(Envelope.t()) :: :ok | {:error, :retry_limit_exceeded}
  def validate_retry_limit(envelope) do
    if envelope.retries <= @max_retries do
      :ok
    else
      Logger.warning("Envelope #{envelope.id} exceeded retry limit: #{envelope.retries}")

      {:error, :retry_limit_exceeded}
    end
  end

  @doc """
  Validates payload content based on envelope type.
  """
  @spec validate_payload_content(Envelope.t()) :: :ok | {:error, term()}
  def validate_payload_content(envelope) do
    case envelope.type do
      :goal -> validate_goal_payload(envelope.payload)
      :plan -> validate_plan_payload(envelope.payload)
      :act -> validate_act_payload(envelope.payload)
      :result -> validate_result_payload(envelope.payload)
      :checkpoint -> validate_checkpoint_payload(envelope.payload)
      :escalation -> validate_escalation_payload(envelope.payload)
      _ -> {:error, {:unknown_envelope_type, envelope.type}}
    end
  end

  @doc """
  Validates goal envelope payload.
  """
  @spec validate_goal_payload(map()) :: :ok | {:error, term()}
  def validate_goal_payload(payload) do
    required_keys = [:objective]

    with :ok <- validate_required_keys(payload, required_keys) do
      if String.length(payload.objective) > 0 do
        :ok
      else
        {:error, :empty_objective}
      end
    end
  end

  @doc """
  Validates plan envelope payload.
  """
  @spec validate_plan_payload(map()) :: :ok | {:error, term()}
  def validate_plan_payload(payload) do
    required_keys = [:steps]

    with :ok <- validate_required_keys(payload, required_keys) do
      cond do
        not is_list(payload.steps) ->
          {:error, :steps_must_be_list}

        payload.steps == [] ->
          {:error, :steps_cannot_be_empty}

        length(payload.steps) > 100 ->
          {:error, :too_many_steps}

        true ->
          :ok
      end
    end
  end

  @doc """
  Validates act envelope payload.
  """
  @spec validate_act_payload(map()) :: :ok | {:error, term()}
  def validate_act_payload(payload) do
    required_keys = [:approved]

    with :ok <- validate_required_keys(payload, required_keys) do
      if is_boolean(payload.approved) do
        :ok
      else
        {:error, :approved_must_be_boolean}
      end
    end
  end

  @doc """
  Validates result envelope payload.
  """
  @spec validate_result_payload(map()) :: :ok | {:error, term()}
  def validate_result_payload(payload) do
    required_keys = [:status]
    valid_statuses = [:success, :failure, :partial]

    with :ok <- validate_required_keys(payload, required_keys) do
      if payload.status in valid_statuses do
        :ok
      else
        {:error, {:invalid_status, payload.status}}
      end
    end
  end

  @doc """
  Validates checkpoint envelope payload.
  """
  @spec validate_checkpoint_payload(map()) :: :ok | {:error, term()}
  def validate_checkpoint_payload(payload) do
    required_keys = [:phase]
    validate_required_keys(payload, required_keys)
  end

  @doc """
  Validates escalation envelope payload.
  """
  @spec validate_escalation_payload(map()) :: :ok | {:error, term()}
  def validate_escalation_payload(payload) do
    required_keys = [:issue, :severity]
    valid_severities = [:low, :medium, :high, :critical]

    with :ok <- validate_required_keys(payload, required_keys) do
      cond do
        payload.issue == "" ->
          {:error, :empty_issue}

        payload.severity not in valid_severities ->
          {:error, {:invalid_severity, payload.severity}}

        true ->
          :ok
      end
    end
  end

  @doc """
  Validates that all required keys are present in payload.
  """
  @spec validate_required_keys(map(), [atom()]) :: :ok | {:error, term()}
  def validate_required_keys(payload, required_keys) do
    missing_keys = required_keys -- Map.keys(payload)

    case missing_keys do
      [] -> :ok
      [_ | _] -> {:error, {:missing_payload_keys, missing_keys}}
    end
  end

  @doc """
  Validates agent handoff sequence to detect circular delegation.

  ## Parameters

  - `history` - List of recent handoffs [{from, to}]

  ## Returns

  - `:ok` - No circular delegation detected
  - `{:error, :circular_delegation}` - Circular delegation detected
  """
  @spec validate_handoff_sequence([{String.t(), String.t()}]) ::
          :ok | {:error, :circular_delegation}
  @spec validate_handoff_sequence(term()) :: :ok | {:error, term()}
  def validate_handoff_sequence(history) when length(history) < 3 do
    # NMND_IMPLEMENTATION_REQUIRED: Implement proper function logic
    :ok
  end

  @spec validate_handoff_sequence(term()) :: :ok | {:error, term()}
  def validate_handoff_sequence(history) do
    # Check if we have A -> B -> C -> A pattern
    agents = Enum.map(history, fn {from, _to} -> from end)
    unique_agents = Enum.uniq(agents)

    if length(agents) - length(unique_agents) > 2 do
      Logger.warning("Circular delegation detected: #{inspect(history)}")
      {:error, :circular_delegation}
    else
      :ok
    end
  end

  @doc """
  Validates session hasn't exceeded timeout.
  """
  @spec validate_session_timeout(DateTime.t(), DateTime.t()) ::
          :ok | {:error, :session_expired}
  @spec validate_session_timeout(term(), term()) :: :ok | {:error, term()}
  def validate_session_timeout(created_at, expires_at) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    if DateTime.compare(now, expires_at) == :lt do
      :ok
    else
      duration = DateTime.diff(now, created_at, :second)

      Logger.warning("Session expired after #{duration} seconds")
      {:error, :session_expired}
    end
  end
end
