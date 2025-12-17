defmodule Prismatic.Hawkeye.ApiAuditLog do
  @moduledoc """
  Schema for HAWKEYE API audit logging.

  Tracks all API requests for security auditing, debugging, and compliance.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "hawkeye_api_audit_log" do
    belongs_to :customer, Prismatic.Hawkeye.Customer

    field :endpoint, :string
    field :method, :string
    field :status_code, :integer
    field :request_id, :string
    field :ip_address, EctoNetwork.INET
    field :user_agent, :string
    field :request_body, :string
    field :response_body, :string
    field :response_time_ms, :integer
    field :error_message, :string

    timestamps(updated_at: false)
  end

  @doc false
  def changeset(audit_log, attrs) do
    audit_log
    |> cast(attrs, [
      :customer_id, :endpoint, :method, :status_code, :request_id,
      :ip_address, :user_agent, :request_body, :response_body,
      :response_time_ms, :error_message
    ])
    |> validate_required([:endpoint, :method])
    |> validate_inclusion(:method, ["GET", "POST", "PUT", "DELETE", "PATCH", "HEAD", "OPTIONS"])
    |> validate_number(:status_code, greater_than_or_equal_to: 100, less_than: 600)
    |> validate_number(:response_time_ms, greater_than_or_equal_to: 0)
  end
end