defmodule PrismaticWeb.Billing.Schemas.UsageRecord do
  @moduledoc """
  Usage record schema for tracking metered billing and usage analytics.

  Tracks daily/hourly usage metrics for:
  - API calls
  - Storage consumption
  - Investigation runs
  - User seats
  - Custom metered features

  Enables usage-based billing, overage calculation, and consumption analytics.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Tenants.Tenant

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @usage_types [
    :api_calls,
    :storage_bytes,
    :investigations_run,
    :active_users,
    :llm_tokens,
    :mcp_operations,
    :crawler_requests,
    :search_queries
  ]

  schema "usage_records" do
    belongs_to(:tenant, Tenant)
    belongs_to(:subscription, Subscription)

    # Usage identification
    field(:usage_type, Ecto.Enum, values: @usage_types)
    field(:recorded_at, :utc_datetime)
    field(:period_start, :utc_datetime)
    field(:period_end, :utc_datetime)

    # Usage metrics
    field(:quantity, :integer)
    field(:unit_price_cents, :integer)
    field(:total_cost_cents, :integer)
    field(:currency, :string, default: "USD")

    # Stripe integration
    field(:stripe_usage_record_id, :string)
    field(:stripe_subscription_item_id, :string)
    field(:reported_to_stripe, :boolean, default: false)
    field(:reported_at, :utc_datetime)

    # Quota tracking
    field(:quota_limit, :integer)
    field(:quota_exceeded, :boolean, default: false)
    field(:overage_quantity, :integer, default: 0)

    # Metadata
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a usage record.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(record, attrs) do
    record
    |> cast(attrs, [
      :tenant_id,
      :subscription_id,
      :usage_type,
      :recorded_at,
      :period_start,
      :period_end,
      :quantity,
      :unit_price_cents,
      :total_cost_cents,
      :currency,
      :stripe_usage_record_id,
      :stripe_subscription_item_id,
      :reported_to_stripe,
      :reported_at,
      :quota_limit,
      :quota_exceeded,
      :overage_quantity,
      :metadata
    ])
    |> validate_required([
      :tenant_id,
      :usage_type,
      :recorded_at,
      :quantity
    ])
    |> validate_inclusion(:usage_type, @usage_types)
    |> validate_number(:quantity, greater_than_or_equal_to: 0)
    |> validate_number(:unit_price_cents, greater_than_or_equal_to: 0)
    |> validate_number(:total_cost_cents, greater_than_or_equal_to: 0)
    |> validate_number(:overage_quantity, greater_than_or_equal_to: 0)
    |> calculate_total_cost()
    |> check_quota_exceeded()
  end

  @doc """
  Marks usage record as reported to Stripe.
  """
  @spec mark_reported(term()) :: term()
  def mark_reported(record) do
    record
    |> change()
    |> put_change(:reported_to_stripe, true)
    |> put_change(:reported_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Aggregates usage records by type and period.
  """
  @spec aggregate_by_period(term(), term(), term(), term()) :: term()
  def aggregate_by_period(records, usage_type, period_start, period_end) do
    records
    |> Enum.filter(fn r ->
      r.usage_type == usage_type &&
        DateTime.compare(r.recorded_at, period_start) != :lt &&
        DateTime.compare(r.recorded_at, period_end) != :gt
    end)
    |> Enum.reduce(0, fn r, acc -> acc + r.quantity end)
  end

  @doc """
  Calculates overage cost based on quota limits.
  """
  @spec calculate_overage_cost(term()) :: term()
  def calculate_overage_cost(%__MODULE__{} = record) do
    if record.quota_exceeded && record.overage_quantity > 0 do
      record.overage_quantity * (record.unit_price_cents || 0)
    else
      0
    end
  end

  # Private functions

  defp calculate_total_cost(changeset) do
    case {get_field(changeset, :quantity), get_field(changeset, :unit_price_cents)} do
      {nil, _} ->
        changeset

      {_, nil} ->
        changeset

      {quantity, unit_price} ->
        put_change(changeset, :total_cost_cents, quantity * unit_price)
    end
  end

  defp check_quota_exceeded(changeset) do
    case {get_field(changeset, :quantity), get_field(changeset, :quota_limit)} do
      {nil, _} ->
        changeset

      {_, nil} ->
        changeset

      {quantity, quota_limit} when quantity > quota_limit ->
        changeset
        |> put_change(:quota_exceeded, true)
        |> put_change(:overage_quantity, quantity - quota_limit)

      {_, _} ->
        changeset
        |> put_change(:quota_exceeded, false)
        |> put_change(:overage_quantity, 0)
    end
  end
end
