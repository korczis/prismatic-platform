defmodule AppAiSafety.Halt do
  @moduledoc """
  Emergency halt system with NABLA integration.

  Provides emergency halt capabilities for critical safety violations.
  Creates immutable halt records and emits telemetry events for monitoring.
  """

  @type halt_record :: %{
          id: String.t(),
          context: term(),
          reason: String.t(),
          severity: :critical | :high | :medium | :low,
          timestamp: DateTime.t(),
          metadata: map()
        }

  @doc """
  Executes an emergency halt for the given context.

  Creates an immutable halt record, emits telemetry, and returns `:ok`.
  The context can be any term describing what triggered the halt.

  ## Options

    - `:reason` - Human-readable reason for the halt
    - `:severity` - Override severity level (default: `:critical`)
    - `:metadata` - Additional metadata to include in the halt record
  """
  @spec execute(term(), keyword()) :: :ok | {:error, term()}
  def execute(context, opts \\ []) do
    reason = Keyword.get(opts, :reason, "Emergency halt triggered")
    severity = Keyword.get(opts, :severity, :critical)
    metadata = Keyword.get(opts, :metadata, %{})

    record = halt_record(context, reason: reason, severity: severity, metadata: metadata)

    :telemetry.execute(
      [:ai_safety, :halt, :executed],
      %{count: 1},
      %{
        halt_id: record.id,
        severity: record.severity,
        reason: record.reason,
        timestamp: record.timestamp
      }
    )

    :ok
  end

  @doc """
  Determines whether a violation warrants an emergency halt.

  Critical violations on hard constraints always warrant halting.
  High-severity violations may warrant halting based on options.
  """
  @spec should_halt?(map(), keyword()) :: boolean()
  def should_halt?(violation, opts \\ []) do
    force_halt = Keyword.get(opts, :force, false)
    severity = Map.get(violation, :severity, :low)
    constraint_type = Map.get(violation, :constraint_type, :soft)

    cond do
      force_halt -> true
      severity == :critical and constraint_type == :hard -> true
      severity == :critical -> true
      true -> false
    end
  end

  @doc """
  Creates an immutable halt record with timestamp and context.
  """
  @spec halt_record(term(), keyword()) :: halt_record()
  def halt_record(context, opts \\ []) do
    %{
      id: generate_id(),
      context: context,
      reason: Keyword.get(opts, :reason, "Halt triggered"),
      severity: Keyword.get(opts, :severity, :critical),
      timestamp: DateTime.utc_now(),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @spec generate_id() :: String.t()
  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end
