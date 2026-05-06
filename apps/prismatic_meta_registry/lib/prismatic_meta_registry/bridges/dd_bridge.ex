defmodule PrismaticMetaRegistry.Bridges.DdBridge do
  @moduledoc """
  Bridge that pulls DD sources from PrismaticDd.SourceRegistry
  and inserts them into the MetaRegistry as :dd_source entities.
  """

  alias PrismaticMetaRegistry.Entity
  alias PrismaticMetaRegistry.MetaRegistry

  require Logger

  @doc """
  Loads DD sources from `PrismaticDd.SourceRegistry` into the MetaRegistry
  as `:dd_source` entities. No-ops with a warning when the source
  registry isn't running.
  """
  @spec load_entities() :: :ok
  def load_entities do
    case safe_list_sources() do
      {:ok, sources} ->
        Enum.each(sources, fn {module, config} ->
          entity = Entity.new(:dd_source, config.slug, module, config)
          MetaRegistry.insert_entity(entity)
        end)

        Logger.debug("[DdBridge] Loaded #{length(sources)} DD sources into MetaRegistry")
        :ok

      {:error, reason} ->
        Logger.warning("[DdBridge] Failed to load DD sources: #{inspect(reason)}")
        :ok
    end
  end

  @spec safe_list_sources() :: {:ok, list()} | {:error, term()}
  defp safe_list_sources do
    if GenServer.whereis(PrismaticDd.SourceRegistry) do
      PrismaticDd.SourceRegistry.list_sources()
    else
      {:error, :registry_unavailable}
    end
  rescue
    e -> {:error, e}
  end
end
