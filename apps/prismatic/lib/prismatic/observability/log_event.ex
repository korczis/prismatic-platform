defmodule Prismatic.Observability.LogEvent do
  @moduledoc """
  Canonical log/event schema for the Prismatic Platform observability
  substrate.

  Stable shape — every formatter, sink and consumer (UI explorer,
  autoheal, search index) reads from this struct or its persisted
  Ecto representation. Adding a new field is allowed (forward
  compatibility); renaming or removing requires a migration.

  See `docs/architecture/logger-metadata.md` for what each field means
  and where it is set.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type level :: :debug | :info | :notice | :warning | :error | :critical | :alert | :emergency
  @type kind :: :log | :crash | :supervisor | :sasl | :telemetry | :startup | :custom

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          timestamp: DateTime.t() | nil,
          level: level() | nil,
          message: String.t() | nil,
          event_type: String.t() | nil,
          kind: String.t() | nil,
          source: String.t() | nil,
          app: String.t() | nil,
          subsystem: String.t() | nil,
          domain: String.t() | nil,
          module: String.t() | nil,
          function: String.t() | nil,
          line: integer() | nil,
          node: String.t() | nil,
          hostname: String.t() | nil,
          pid: String.t() | nil,
          process_label: String.t() | nil,
          request_id: String.t() | nil,
          trace_id: String.t() | nil,
          span_id: String.t() | nil,
          session_id: String.t() | nil,
          user_id: String.t() | nil,
          case_id: String.t() | nil,
          entity_id: String.t() | nil,
          liveview: String.t() | nil,
          route: String.t() | nil,
          method: String.t() | nil,
          status: integer() | nil,
          duration_ms: integer() | nil,
          metadata: map() | nil,
          tags: [String.t()] | nil,
          fingerprint: String.t() | nil,
          severity_score: integer() | nil,
          autoheal_candidate: boolean() | nil,
          autoheal_status: String.t() | nil,
          inserted_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "observability_events" do
    field :timestamp, :utc_datetime_usec

    field :level, Ecto.Enum,
      values: [:debug, :info, :notice, :warning, :error, :critical, :alert, :emergency]

    field :message, :string
    field :event_type, :string
    field :kind, :string
    field :source, :string
    field :app, :string
    field :subsystem, :string
    field :domain, :string
    field :module, :string
    field :function, :string
    field :line, :integer
    field :node, :string
    field :hostname, :string
    field :pid, :string
    field :process_label, :string
    field :request_id, :string
    field :trace_id, :string
    field :span_id, :string
    field :session_id, :string
    field :user_id, :string
    field :case_id, :string
    field :entity_id, :string
    field :liveview, :string
    field :route, :string
    field :method, :string
    field :status, :integer
    field :duration_ms, :integer
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []
    field :fingerprint, :string
    field :severity_score, :integer, default: 0
    field :autoheal_candidate, :boolean, default: false
    field :autoheal_status, :string

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @required ~w(timestamp level message)a
  @optional ~w(event_type kind source app subsystem domain module function line node
               hostname pid process_label request_id trace_id span_id session_id
               user_id case_id entity_id liveview route method status duration_ms
               metadata tags fingerprint severity_score autoheal_candidate autoheal_status)a

  @doc "Build a changeset for inserting a normalized event."
  @spec changeset(t() | %__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required ++ @optional)
    |> validate_required(@required)
    |> validate_length(:message, max: 32_768)
    |> validate_length(:fingerprint, max: 64)
    |> validate_inclusion(:severity_score, 0..100)
  end

  @doc """
  Encode a `%LogEvent{}` to a plain JSON-safe map. Used by both the
  JSON formatter and the Meilisearch indexer.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = event) do
    %{
      "id" => event.id,
      "@timestamp" => event.timestamp && DateTime.to_iso8601(event.timestamp),
      "level" => event.level && Atom.to_string(event.level),
      "msg" => event.message,
      "event_type" => event.event_type,
      "kind" => event.kind,
      "source" => event.source,
      "app" => event.app,
      "subsystem" => event.subsystem,
      "domain" => event.domain,
      "module" => event.module,
      "function" => event.function,
      "line" => event.line,
      "node" => event.node,
      "hostname" => event.hostname,
      "pid" => event.pid,
      "process_label" => event.process_label,
      "request_id" => event.request_id,
      "trace_id" => event.trace_id,
      "span_id" => event.span_id,
      "session_id" => event.session_id,
      "user_id" => event.user_id,
      "case_id" => event.case_id,
      "entity_id" => event.entity_id,
      "liveview" => event.liveview,
      "route" => event.route,
      "method" => event.method,
      "status" => event.status,
      "duration_ms" => event.duration_ms,
      "metadata" => event.metadata || %{},
      "tags" => event.tags || [],
      "fingerprint" => event.fingerprint,
      "severity_score" => event.severity_score,
      "autoheal_candidate" => event.autoheal_candidate,
      "autoheal_status" => event.autoheal_status
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end
end
