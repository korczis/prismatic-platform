defmodule Prismatic.Hawkeye.CustomerUsage do
  @moduledoc """
  Schema for tracking HAWKEYE customer usage metrics.

  Tracks hourly usage statistics including events, sessions, API calls,
  and performance metrics for billing and analytics.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "hawkeye_customer_usage" do
    belongs_to :customer, Prismatic.Hawkeye.Customer

    field :date, :date
    field :hour, :integer

    # Usage metrics
    field :events_count, :integer, default: 0
    field :sessions_count, :integer, default: 0
    field :unique_visitors_count, :integer, default: 0
    field :api_calls_count, :integer, default: 0
    field :enrichment_calls_count, :integer, default: 0

    # Performance metrics
    field :avg_response_time_ms, :float
    field :p95_response_time_ms, :float
    field :p99_response_time_ms, :float
    field :error_count, :integer, default: 0
    field :rate_limit_hits, :integer, default: 0

    timestamps(updated_at: false)
  end

  @doc false
  def changeset(usage, attrs) do
    usage
    |> cast(attrs, [
      :customer_id, :date, :hour, :events_count, :sessions_count,
      :unique_visitors_count, :api_calls_count, :enrichment_calls_count,
      :avg_response_time_ms, :p95_response_time_ms, :p99_response_time_ms,
      :error_count, :rate_limit_hits
    ])
    |> validate_required([:customer_id, :date, :hour])
    |> validate_number(:hour, greater_than_or_equal_to: 0, less_than: 24)
    |> validate_number(:events_count, greater_than_or_equal_to: 0)
    |> validate_number(:sessions_count, greater_than_or_equal_to: 0)
    |> validate_number(:unique_visitors_count, greater_than_or_equal_to: 0)
    |> validate_number(:api_calls_count, greater_than_or_equal_to: 0)
    |> validate_number(:enrichment_calls_count, greater_than_or_equal_to: 0)
    |> validate_number(:error_count, greater_than_or_equal_to: 0)
    |> validate_number(:rate_limit_hits, greater_than_or_equal_to: 0)
    |> unique_constraint([:customer_id, :date, :hour])
  end
end