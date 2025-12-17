defmodule Prismatic.Auth.ApiKey do
  @moduledoc """
  Schema and management for API keys with secure hashing.
  """
  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query
  alias Prismatic.Repo

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "api_keys" do
    field :key_hash, :string
    field :customer_id, :string
    field :name, :string
    field :active, :boolean, default: true
    field :rate_limit_per_minute, :integer, default: 100
    field :rate_limit_per_hour, :integer, default: 1000
    field :last_used_at, :utc_datetime
    field :request_count, :integer, default: 0

    # Virtual field for the raw key (only available on creation)
    field :raw_key, :string, virtual: true

    timestamps()
  end

  @doc false
  def changeset(api_key, attrs) do
    api_key
    |> cast(attrs, [:customer_id, :name, :active, :rate_limit_per_minute, :rate_limit_per_hour])
    |> validate_required([:customer_id, :name])
    |> validate_number(:rate_limit_per_minute, greater_than: 0)
    |> validate_number(:rate_limit_per_hour, greater_than: 0)
  end

  @doc """
  Generates a new API key for a customer.
  Returns the raw key only on creation - it cannot be recovered later.
  """
  def generate(customer_id, name, opts \\ []) do
    raw_key = generate_raw_key()
    key_hash = hash_key(raw_key)

    attrs = %{
      key_hash: key_hash,
      customer_id: customer_id,
      name: name,
      rate_limit_per_minute: Keyword.get(opts, :rate_limit_per_minute, 100),
      rate_limit_per_hour: Keyword.get(opts, :rate_limit_per_hour, 1000)
    }

    result =
      %__MODULE__{}
      |> cast(attrs, [
        :key_hash,
        :customer_id,
        :name,
        :rate_limit_per_minute,
        :rate_limit_per_hour
      ])
      |> validate_required([:key_hash, :customer_id, :name])
      |> validate_number(:rate_limit_per_minute, greater_than: 0)
      |> validate_number(:rate_limit_per_hour, greater_than: 0)
      |> Repo.insert()

    case result do
      {:ok, api_key} ->
        # Return the raw key in the virtual field
        {:ok, %{api_key | raw_key: "api_#{raw_key}"}}

      error ->
        error
    end
  end

  @doc """
  Validates an API key and returns the associated record if valid.
  """
  def validate_key(raw_api_key) do
    with "api_" <> raw_key <- raw_api_key,
         key_hash <- hash_key(raw_key),
         api_key when not is_nil(api_key) <-
           Repo.get_by(__MODULE__, key_hash: key_hash, active: true) do
      # Update last_used_at and request_count
      api_key
      |> Ecto.Changeset.change(%{
        last_used_at: DateTime.utc_now() |> DateTime.truncate(:second),
        request_count: api_key.request_count + 1
      })
      |> Repo.update()

      {:ok, api_key}
    else
      _ -> {:error, :invalid_api_key}
    end
  end

  @doc """
  Deactivates an API key.
  """
  def deactivate(api_key) do
    api_key
    |> Ecto.Changeset.change(active: false)
    |> Repo.update()
  end

  @doc """
  Lists all API keys for a customer.
  """
  def list_for_customer(customer_id) do
    query =
      from(k in __MODULE__,
        where: k.customer_id == ^customer_id,
        order_by: [desc: k.inserted_at]
      )

    Repo.all(query)
  end

  # Private functions

  defp generate_raw_key do
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
  end

  defp hash_key(raw_key) do
    :crypto.hash(:sha256, raw_key)
    |> Base.encode16(case: :lower)
  end
end
