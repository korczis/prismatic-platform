defmodule AppAiDrift.Core.EventSchema do
  @moduledoc """
  Core event schema for AI Drift detection system.

  Defines the structure and validation for all drift detection events.
  Supports multi-modal data with extensible payload structures.

  ## Event Types
  - `:inference` - Model prediction events
  - `:decision` - Business decision events
  - `:feedback` - Outcome feedback events
  - `:baseline` - Baseline update events
  - `:drift` - Detected drift events
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          event_type: atom(),
          system_id: String.t(),
          tenant_id: String.t(),
          timestamp: DateTime.t(),
          payload: map(),
          features: map() | nil,
          metadata: map(),
          confidence: float() | nil,
          outcome: term() | nil,
          baseline_version: String.t() | nil,
          inserted_at: DateTime.t() | nil
        }

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @timestamps_opts [type: :utc_datetime_usec]

  schema "ai_drift_events" do
    field(:event_type, Ecto.Enum, values: [:inference, :decision, :feedback, :baseline, :drift])

    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:timestamp, :utc_datetime_usec)
    field(:payload, :map)
    field(:features, :map)
    field(:metadata, :map, default: %{})
    field(:confidence, :float)
    field(:outcome, :string)
    field(:baseline_version, :string)

    timestamps(updated_at: false)
  end

  @doc """
  Creates a changeset for an AI drift event.

  ## Examples

      iex> EventSchema.changeset(%EventSchema{}, %{
      ...>   event_type: :inference,
      ...>   system_id: "model_v1",
      ...>   tenant_id: "tenant_123",
      ...>   timestamp: DateTime.utc_now(),
      ...>   payload: %{input: [1, 2, 3], output: 0.95}
      ...> })
      %Ecto.Changeset{valid?: true}
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :event_type,
      :system_id,
      :tenant_id,
      :timestamp,
      :payload,
      :features,
      :metadata,
      :confidence,
      :outcome,
      :baseline_version
    ])
    |> validate_required([:event_type, :system_id, :tenant_id, :timestamp, :payload])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_tenant_isolation()
    |> validate_timestamp_bounds()
  end

  @doc """
  Creates an inference event.
  """
  @spec inference_event(String.t(), String.t(), map(), Keyword.t()) :: t()
  def inference_event(system_id, tenant_id, payload, opts \\ []) do
    %__MODULE__{
      event_type: :inference,
      system_id: system_id,
      tenant_id: tenant_id,
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      payload: payload,
      features: Keyword.get(opts, :features),
      confidence: Keyword.get(opts, :confidence),
      metadata: Keyword.get(opts, :metadata, %{}),
      baseline_version: Keyword.get(opts, :baseline_version)
    }
  end

  @doc """
  Creates a feedback event.
  """
  @spec feedback_event(String.t(), String.t(), term(), Keyword.t()) :: t()
  def feedback_event(system_id, tenant_id, outcome, opts \\ []) do
    %__MODULE__{
      event_type: :feedback,
      system_id: system_id,
      tenant_id: tenant_id,
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      payload: Keyword.get(opts, :payload, %{}),
      outcome: to_string(outcome),
      metadata: Keyword.get(opts, :metadata, %{}),
      baseline_version: Keyword.get(opts, :baseline_version)
    }
  end

  @doc """
  Creates a drift detection event.
  """
  @spec drift_event(String.t(), String.t(), map(), Keyword.t()) :: t()
  def drift_event(system_id, tenant_id, drift_details, opts \\ []) do
    %__MODULE__{
      event_type: :drift,
      system_id: system_id,
      tenant_id: tenant_id,
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      payload: drift_details,
      confidence: Keyword.get(opts, :confidence),
      metadata: Keyword.get(opts, :metadata, %{}),
      baseline_version: Keyword.get(opts, :baseline_version)
    }
  end

  # Private validation functions

  defp validate_tenant_isolation(changeset) do
    validate_change(changeset, :tenant_id, fn :tenant_id, tenant_id ->
      if String.length(tenant_id) > 0 do
        []
      else
        [tenant_id: "must not be empty for multi-tenant isolation"]
      end
    end)
  end

  defp validate_timestamp_bounds(changeset) do
    validate_change(changeset, :timestamp, fn :timestamp, timestamp ->
      now = DateTime.utc_now()
      past_limit = DateTime.add(now, -7 * 24 * 60 * 60, :second)
      future_limit = DateTime.add(now, 60, :second)

      cond do
        DateTime.compare(timestamp, past_limit) == :lt ->
          [timestamp: "cannot be more than 7 days in the past"]

        DateTime.compare(timestamp, future_limit) == :gt ->
          [timestamp: "cannot be more than 1 minute in the future"]

        true ->
          []
      end
    end)
  end
end
