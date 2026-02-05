defmodule AiDrift.Storage.AlertStore do
  @moduledoc """
  Storage adapter for alerts using Ecto
  """

  import Ecto.Query
  alias AiDrift.Repo
  alias AiDrift.Alerting.Alert

  @doc """
  Create a new alert
  """
  @spec create(Alert.t() | map()) :: {:ok, Alert.t()} | {:error, Ecto.Changeset.t()}
  def create(%Alert{} = alert) do
    alert
    |> Map.from_struct()
    |> create()
  end

  def create(attrs) when is_map(attrs) do
    %Alert{}
    |> Alert.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Get alert by ID and tenant
  """
  @spec get(String.t(), String.t()) :: {:ok, Alert.t()} | {:error, :not_found}
  def get(alert_id, tenant_id) do
    query =
      from(a in Alert,
        where: a.id == ^alert_id and a.tenant_id == ^tenant_id
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      alert -> {:ok, alert}
    end
  end

  @doc """
  Update an alert
  """
  @spec update(Alert.t() | map()) :: {:ok, Alert.t()} | {:error, term()}
  def update(%Alert{} = alert) do
    alert
    |> Alert.changeset(Map.from_struct(alert))
    |> Repo.update()
  end

  def update(%{id: id, tenant_id: tenant_id} = attrs) do
    with {:ok, alert} <- get(id, tenant_id) do
      alert
      |> Alert.changeset(attrs)
      |> Repo.update()
    end
  end

  @doc """
  Delete an alert
  """
  @spec delete(String.t(), String.t()) :: :ok | {:error, term()}
  def delete(alert_id, tenant_id) do
    query =
      from(a in Alert,
        where: a.id == ^alert_id and a.tenant_id == ^tenant_id
      )

    case Repo.delete_all(query) do
      {1, _} -> :ok
      {0, _} -> {:error, :not_found}
      error -> {:error, error}
    end
  end

  @doc """
  List alerts with optional filters
  """
  @spec list(map()) :: {:ok, [Alert.t()]} | {:error, term()}
  def list(filters \\ %{}) do
    base_query = from(a in Alert)

    query =
      Enum.reduce(filters, base_query, fn {key, value}, q ->
        apply_filter(q, key, value)
      end)
      |> order_by([a], desc: a.updated_at)

    {:ok, Repo.all(query)}
  rescue
    error -> {:error, error}
  end

  @doc """
  Count alerts matching filters
  """
  @spec count(map()) :: {:ok, integer()} | {:error, term()}
  def count(filters \\ %{}) do
    base_query = from(a in Alert, select: count(a.id))

    query =
      Enum.reduce(filters, base_query, fn {key, value}, q ->
        apply_filter(q, key, value)
      end)

    {:ok, Repo.one(query) || 0}
  rescue
    error -> {:error, error}
  end

  @doc """
  Update trigger information for an alert
  """
  @spec record_trigger(String.t(), String.t()) :: {:ok, Alert.t()} | {:error, term()}
  def record_trigger(alert_id, tenant_id) do
    with {:ok, alert} <- get(alert_id, tenant_id) do
      # Store trigger info in metadata since the fields don't exist in new schema
      metadata = alert.metadata || %{}
      trigger_count = Map.get(metadata, "trigger_count", 0)

      alert
      |> Alert.changeset(%{
        metadata: Map.merge(metadata, %{
          "last_triggered_at" => DateTime.utc_now(),
          "trigger_count" => trigger_count + 1
        })
      })
      |> Repo.update()
    end
  end

  # Private helpers

  defp apply_filter(query, :tenant_id, value) do
    where(query, [a], a.tenant_id == ^value)
  end

  defp apply_filter(query, :system_id, value) do
    where(query, [a], a.system_id == ^value)
  end

  defp apply_filter(query, :alert_type, value) do
    where(query, [a], a.alert_type == ^value)
  end

  defp apply_filter(query, :severity, value) do
    where(query, [a], a.severity == ^value)
  end

  defp apply_filter(query, :status, value) do
    where(query, [a], a.status == ^value)
  end

  defp apply_filter(query, :created_after, value) do
    where(query, [a], a.inserted_at >= ^value)
  end

  defp apply_filter(query, :created_before, value) do
    where(query, [a], a.inserted_at <= ^value)
  end

  defp apply_filter(query, _key, _value), do: query
end
