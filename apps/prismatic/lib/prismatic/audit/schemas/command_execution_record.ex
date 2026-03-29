defmodule Prismatic.Audit.Schemas.CommandExecutionRecord do
  @moduledoc """
  Ecto schema for command execution audit records.

  Stores comprehensive audit trail for all command executions across
  the platform with full compliance and integrity features.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Audit.ExecutionContext

  @type phase :: :start | :progress | :complete | :error
  @type initiator :: :mix_task | :rest_api | :aiad | :liveview | :mcp | :internal

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "command_execution_records" do
    field :execution_id, :string
    field :session_id, :string
    field :user_id, :string
    field :initiator, Ecto.Enum, values: [:mix_task, :rest_api, :aiad, :liveview, :mcp, :internal]
    field :command, :string
    field :phase, Ecto.Enum, values: [:start, :progress, :complete, :error]
    field :event_data, :map
    field :metadata, :map
    field :parent_execution_id, :string

    # Audit integrity fields
    field :record_hash, :string
    field :signature, :string

    # Compliance fields
    field :compliance_frameworks, {:array, :string}
    field :retention_date, :date
    field :sanitized, :boolean, default: false

    # Performance fields
    field :duration_ms, :integer
    field :memory_usage_mb, :float
    field :cpu_usage_percent, :float

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Create a changeset for a new command execution record.
  """
  @spec changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(record, attrs \\ %{}) do
    record
    |> cast(attrs, [
      :execution_id,
      :session_id,
      :user_id,
      :initiator,
      :command,
      :phase,
      :event_data,
      :metadata,
      :parent_execution_id,
      :compliance_frameworks,
      :retention_date,
      :sanitized,
      :duration_ms,
      :memory_usage_mb,
      :cpu_usage_percent
    ])
    |> validate_required([:execution_id, :initiator, :command, :phase])
    |> validate_inclusion(:phase, [:start, :progress, :complete, :error])
    |> validate_inclusion(:initiator, [:mix_task, :rest_api, :aiad, :liveview, :mcp, :internal])
    |> validate_length(:command, min: 1, max: 500)
    # UUID length
    |> validate_length(:execution_id, is: 36)
    |> generate_record_hash()
    |> generate_signature()
    |> set_retention_date()
    |> add_index_fields()
  end

  @doc """
  Create a record from ExecutionContext and event data.
  """
  @spec from_execution_context(ExecutionContext.t(), phase(), map()) :: map()
  def from_execution_context(context, phase, event_data \\ %{}) do
    %{
      execution_id: context.execution_id,
      session_id: context.session_id,
      user_id: context.user_id,
      initiator: context.initiator,
      command: context.command,
      phase: phase,
      event_data: event_data,
      metadata: build_metadata(context, phase, event_data),
      parent_execution_id: context.parent_execution_id
    }
  end

  @doc """
  Query builder for filtering command execution records.
  """
  @spec build_query(map()) :: Ecto.Query.t()
  def build_query(filters \\ %{}) do
    query = from(r in __MODULE__, as: :record)

    Enum.reduce(filters, query, fn {key, value}, query ->
      case key do
        :execution_id ->
          where(query, [record: r], r.execution_id == ^value)

        :session_id ->
          where(query, [record: r], r.session_id == ^value)

        :user_id ->
          where(query, [record: r], r.user_id == ^value)

        :command ->
          where(query, [record: r], ilike(r.command, ^"%#{value}%"))

        :initiator ->
          where(query, [record: r], r.initiator == ^value)

        :phase ->
          where(query, [record: r], r.phase == ^value)

        :date_from ->
          where(query, [record: r], r.inserted_at >= ^value)

        :date_to ->
          where(query, [record: r], r.inserted_at <= ^value)

        :parent_execution_id ->
          where(query, [record: r], r.parent_execution_id == ^value)

        :has_errors ->
          if value do
            where(query, [record: r], r.phase == :error)
          else
            where(query, [record: r], r.phase != :error)
          end

        :min_duration_ms ->
          where(query, [record: r], not is_nil(r.duration_ms) and r.duration_ms >= ^value)

        :max_duration_ms ->
          where(query, [record: r], not is_nil(r.duration_ms) and r.duration_ms <= ^value)

        _ ->
          query
      end
    end)
  end

  @doc """
  Get execution trail for a specific execution_id, ordered by timestamp.
  """
  @spec execution_trail_query(String.t()) :: Ecto.Query.t()
  def execution_trail_query(execution_id) do
    from(r in __MODULE__,
      where: r.execution_id == ^execution_id,
      order_by: [asc: r.inserted_at],
      limit: 1000
    )
  end

  @doc """
  Get active executions (started but not completed/errored).
  """
  @spec active_executions_query() :: Ecto.Query.t()
  def active_executions_query do
    # Subquery to find executions with start phase
    started =
      from(r in __MODULE__,
        where: r.phase == :start,
        select: r.execution_id,
        distinct: true
      )

    # Subquery to find executions with complete or error phase
    finished =
      from(r in __MODULE__,
        where: r.phase in [:complete, :error],
        select: r.execution_id,
        distinct: true
      )

    # Find started executions that are not finished
    active_execution_ids =
      from(s in subquery(started),
        left_join: f in subquery(finished),
        on: s.execution_id == f.execution_id,
        where: is_nil(f.execution_id),
        select: s.execution_id
      )

    # Get the start records for active executions
    from(r in __MODULE__,
      join: a in subquery(active_execution_ids),
      on: r.execution_id == a.execution_id,
      where: r.phase == :start,
      order_by: [desc: r.inserted_at],
      limit: 1000
    )
  end

  @doc """
  Statistics query for dashboard metrics.
  """
  @spec stats_query(atom()) :: Ecto.Query.t()
  def stats_query(time_range) do
    cutoff =
      case time_range do
        :last_hour -> DateTime.add(DateTime.utc_now(), -3600, :second)
        :last_24_hours -> DateTime.add(DateTime.utc_now(), -24 * 3600, :second)
        :last_week -> DateTime.add(DateTime.utc_now(), -7 * 24 * 3600, :second)
        :last_month -> DateTime.add(DateTime.utc_now(), -30 * 24 * 3600, :second)
        _ -> DateTime.add(DateTime.utc_now(), -24 * 3600, :second)
      end

    from(r in __MODULE__,
      where: r.inserted_at >= ^cutoff,
      group_by: [r.phase, r.initiator],
      select: %{
        phase: r.phase,
        initiator: r.initiator,
        count: count(r.id),
        avg_duration_ms: avg(r.duration_ms),
        total_duration_ms: sum(r.duration_ms)
      }
    )
  end

  @doc """
  Compliance query for audit reports.
  """
  @spec compliance_query(String.t()) :: Ecto.Query.t()
  def compliance_query(framework) do
    from(r in __MODULE__,
      where: ^framework in r.compliance_frameworks,
      where: r.inserted_at >= r.retention_date,
      order_by: [desc: r.inserted_at]
    )
  end

  @doc """
  Verify record integrity using hash and signature.
  """
  @spec verify_integrity(%__MODULE__{}) :: :valid | :invalid
  def verify_integrity(record) do
    # Recalculate hash
    expected_hash = calculate_record_hash(record)

    if record.record_hash == expected_hash do
      # Verify signature if present
      if record.signature do
        verify_signature(record)
      else
        :valid
      end
    else
      :invalid
    end
  end

  # Private Implementation

  defp build_metadata(context, phase, event_data) do
    base_metadata = %{
      node: Node.self(),
      platform_version: Application.spec(:prismatic, :vsn) || "unknown",
      elixir_version: System.version(),
      phase: phase,
      correlation_id: ExecutionContext.correlation_id(context),
      execution_chain: ExecutionContext.execution_chain(context)
    }

    Map.merge(base_metadata, Map.get(event_data, :metadata, %{}))
  end

  defp generate_record_hash(changeset) do
    if changeset.valid? do
      attrs =
        Map.take(changeset.changes, [
          :execution_id,
          :session_id,
          :user_id,
          :initiator,
          :command,
          :phase,
          :event_data,
          :parent_execution_id
        ])

      hash = calculate_record_hash(attrs)
      put_change(changeset, :record_hash, hash)
    else
      changeset
    end
  end

  defp calculate_record_hash(record_or_attrs) do
    # Create deterministic hash of record fields
    data =
      case record_or_attrs do
        %__MODULE__{} = record ->
          %{
            execution_id: record.execution_id,
            session_id: record.session_id,
            user_id: record.user_id,
            initiator: record.initiator,
            command: record.command,
            phase: record.phase,
            event_data: record.event_data,
            parent_execution_id: record.parent_execution_id
          }

        attrs when is_map(attrs) ->
          attrs
      end

    # Sort keys for deterministic hashing
    data
    |> Map.to_list()
    |> Enum.sort()
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp generate_signature(changeset) do
    if changeset.valid? and signing_key() do
      hash = get_change(changeset, :record_hash)

      if hash do
        signature =
          :crypto.mac(:hmac, :sha256, signing_key(), hash)
          |> Base.encode64()

        put_change(changeset, :signature, signature)
      else
        changeset
      end
    else
      changeset
    end
  end

  defp verify_signature(record) do
    if signing_key() and record.signature do
      expected_signature =
        :crypto.mac(:hmac, :sha256, signing_key(), record.record_hash)
        |> Base.encode64()

      if record.signature == expected_signature do
        :valid
      else
        :invalid
      end
    else
      # No signature verification if no key
      :valid
    end
  end

  defp signing_key do
    # Get signing key from application config or environment
    Application.get_env(:prismatic, :audit_signing_key) ||
      System.get_env("PRISMATIC_AUDIT_SIGNING_KEY")
  end

  defp set_retention_date(changeset) do
    # Default 7-year retention for compliance
    default_retention = Date.add(Date.utc_today(), 365 * 7)
    put_change(changeset, :retention_date, default_retention)
  end

  defp add_index_fields(changeset) do
    # Add computed fields for database indexing if needed
    changeset
  end
end
