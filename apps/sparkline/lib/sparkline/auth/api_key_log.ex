defmodule Sparkline.Auth.ApiKeyLog do
  @moduledoc """
  Schema for API key usage logs.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "api_key_logs" do
    field :api_key_id, :binary_id
    field :workspace_id, :binary_id
    field :endpoint, :string
    field :method, :string
    field :status_code, :integer
    field :ip_address, EctoNetwork.INET
    field :user_agent, :string
    field :request_id, :string
    field :response_time_ms, :integer
    field :error_message, :string

    field :inserted_at, :utc_datetime_usec
  end

  @doc false
  def changeset(log, attrs) do
    log
    |> cast(attrs, [
      :api_key_id,
      :workspace_id,
      :endpoint,
      :method,
      :status_code,
      :ip_address,
      :user_agent,
      :request_id,
      :response_time_ms,
      :error_message,
      :inserted_at
    ])
    |> validate_required([:api_key_id, :workspace_id, :endpoint, :method])
    |> validate_inclusion(:method, ~w(GET POST PUT PATCH DELETE HEAD OPTIONS))
  end
end
