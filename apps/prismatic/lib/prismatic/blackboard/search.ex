defmodule Prismatic.Blackboard.Search do
  @moduledoc """
  Search-indexer hook. Default implementation is a no-op.

  Configure a Meilisearch (or other) backend by setting:

      config :prismatic, :blackboard_search, MyApp.Blackboard.SearchAdapter

  The adapter must implement the `index_entry/1` and `delete_entry/1` callbacks.
  This hook is invoked synchronously after entry write but failures are logged
  and SWALLOWED — search must never block the durable write path.
  """

  require Logger

  @callback index_entry(Prismatic.Blackboard.Entry.t()) :: :ok | {:error, term()}
  @callback delete_entry(Ecto.UUID.t()) :: :ok | {:error, term()}

  @spec index_entry(Prismatic.Blackboard.Entry.t()) :: :ok
  def index_entry(entry) do
    case configured_adapter() do
      nil ->
        :ok

      adapter ->
        try do
          case adapter.index_entry(entry) do
            :ok ->
              :ok

            {:error, reason} ->
              Logger.warning(
                "[blackboard.search] index_entry returned error: #{inspect(reason)} entry_id=#{entry.id}"
              )

              :ok
          end
        rescue
          err ->
            Logger.error(
              "[blackboard.search] index_entry raised: #{Exception.format(:error, err, __STACKTRACE__)}"
            )

            :ok
        end
    end
  end

  @spec delete_entry(Ecto.UUID.t()) :: :ok
  def delete_entry(entry_id) when is_binary(entry_id) do
    case configured_adapter() do
      nil ->
        :ok

      adapter ->
        try do
          case adapter.delete_entry(entry_id) do
            :ok ->
              :ok

            {:error, reason} ->
              Logger.warning(
                "[blackboard.search] delete_entry returned error: #{inspect(reason)} entry_id=#{entry_id}"
              )

              :ok
          end
        rescue
          err ->
            Logger.error(
              "[blackboard.search] delete_entry raised: #{Exception.format(:error, err, __STACKTRACE__)}"
            )

            :ok
        end
    end
  end

  defp configured_adapter, do: Application.get_env(:prismatic, :blackboard_search)
end
