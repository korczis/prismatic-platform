defmodule PrismaticMetaRegistry.Bridges.AcademyBridge do
  @moduledoc """
  Bridge that pulls Academy topics from PrismaticAcademy.TopicRegistry
  and inserts them into the MetaRegistry as :academy_topic entities.
  """

  alias PrismaticMetaRegistry.Entity
  alias PrismaticMetaRegistry.MetaRegistry

  require Logger

  @doc """
  Loads Academy topics from `PrismaticAcademy.TopicRegistry` into the
  MetaRegistry as `:academy_topic` entities. No-ops with a warning when
  the source registry isn't running.
  """
  @spec load_entities() :: :ok
  def load_entities do
    case safe_list_topics() do
      {:ok, topics} ->
        Enum.each(topics, fn {module, config} ->
          slug = Map.get(config, :slug, Atom.to_string(module))
          entity = Entity.new(:academy_topic, slug, module, config)
          MetaRegistry.insert_entity(entity)
        end)

        Logger.debug("[AcademyBridge] Loaded #{length(topics)} Academy topics into MetaRegistry")
        :ok

      {:error, reason} ->
        Logger.warning("[AcademyBridge] Failed to load Academy topics: #{inspect(reason)}")
        :ok
    end
  end

  @spec safe_list_topics() :: {:ok, list()} | {:error, term()}
  defp safe_list_topics do
    if GenServer.whereis(PrismaticAcademy.TopicRegistry) do
      PrismaticAcademy.TopicRegistry.list_topics()
    else
      {:error, :registry_unavailable}
    end
  rescue
    e -> {:error, e}
  end
end
