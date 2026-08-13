defmodule Prismatic.AIBridge.Handoff do
  @moduledoc """
  A structured, versioned unit of work passed between two participants.

  A handoff carries an intent (analyze/implement/review/…), correlation and
  causation identifiers for lineage, a request payload, and — once answered — a
  response payload. Payloads are validated against committed JSON Schemas by
  `Prismatic.AIBridge.HandoffProtocol`.
  """

  alias Prismatic.AIBridge.ID

  @schema_version "1.0.0"

  @intents ~w(analyze implement review challenge verify reconcile summarize continue recover)a

  @statuses ~w(created queued dispatched accepted needs_context rejected running completed failed expired cancelled)a

  @type intent ::
          :analyze
          | :implement
          | :review
          | :challenge
          | :verify
          | :reconcile
          | :summarize
          | :continue
          | :recover

  @type status ::
          :created
          | :queued
          | :dispatched
          | :accepted
          | :needs_context
          | :rejected
          | :running
          | :completed
          | :failed
          | :expired
          | :cancelled

  @type t :: %__MODULE__{
          id: ID.t(),
          mission_id: ID.t() | nil,
          from_participant_id: ID.t() | nil,
          to_participant_id: ID.t() | nil,
          intent: intent(),
          status: status(),
          schema_version: String.t(),
          request_payload: map() | nil,
          response_payload: map() | nil,
          context_bundle_id: ID.t() | nil,
          attempt: pos_integer(),
          correlation_id: ID.t(),
          causation_id: ID.t() | nil,
          metadata: map()
        }

  @enforce_keys [:id, :intent, :correlation_id]
  defstruct id: nil,
            mission_id: nil,
            from_participant_id: nil,
            to_participant_id: nil,
            intent: nil,
            status: :created,
            schema_version: @schema_version,
            request_payload: nil,
            response_payload: nil,
            context_bundle_id: nil,
            attempt: 1,
            correlation_id: nil,
            causation_id: nil,
            metadata: %{}

  @doc "The current handoff schema version."
  @spec schema_version() :: String.t()
  def schema_version, do: @schema_version

  @doc "All valid handoff intents."
  @spec intents() :: [intent()]
  def intents, do: @intents

  @doc "All valid handoff statuses."
  @spec statuses() :: [status()]
  def statuses, do: @statuses

  @doc """
  Build a handoff for `intent`.

  ## Examples

      iex> h = Prismatic.AIBridge.Handoff.new(:analyze)
      iex> {h.intent, h.status, h.attempt}
      {:analyze, :created, 1}
  """
  @spec new(intent(), keyword() | map()) :: t()
  def new(intent, attrs \\ []) when intent in @intents do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      from_participant_id: Map.get(attrs, :from_participant_id),
      to_participant_id: Map.get(attrs, :to_participant_id),
      intent: intent,
      status: :created,
      schema_version: @schema_version,
      request_payload: Map.get(attrs, :request_payload),
      response_payload: nil,
      context_bundle_id: Map.get(attrs, :context_bundle_id),
      attempt: Map.get(attrs, :attempt, 1),
      correlation_id: Map.get(attrs, :correlation_id, ID.generate()),
      causation_id: Map.get(attrs, :causation_id),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc "Deterministic fingerprint (mission + intent + to-participant) for dedup."
  @spec fingerprint(t()) :: String.t()
  def fingerprint(%__MODULE__{} = h) do
    raw = "#{h.mission_id}|#{h.intent}|#{h.to_participant_id}"
    :crypto.hash(:sha256, raw) |> Base.encode16(case: :lower)
  end
end
