defmodule PrismaticWeb.LandingDemoSeed do
  @moduledoc """
  Ensures demo agents, adapters, crawlers, memory, and synthetic activity for a rich, live landing page.
  """

  # If not present, inject demo content to all subsystems periodically (DEV/TEST only)

  @demo_adapters ~w(ets_cache postgres_db meilisearch redis_cache)a
  defp demo_agents do
    [
      %{id: "alice", name: "Alice", modality: "strategist", last_active: ago(3), color: "indigo"},
      %{id: "bob", name: "Bob", modality: "crawler", last_active: ago(8), color: "rose"},
      %{id: "eve", name: "Eve", modality: "analyst", last_active: ago(11), color: "emerald"},
      %{id: "zoe", name: "Zoe", modality: "explorer", last_active: ago(2), color: "cyan"}
    ]
  end

  @demo_docs [
    %{id: "url-1", title: "Acme Corp Financials", tags: ["finance", "company"], minutes: 3},
    %{id: "url-2", title: "Neural Model Advances", tags: ["ml", "ai"], minutes: 9},
    %{id: "url-3", title: "Emerging Threats Report", tags: ["osint", "threat"], minutes: 12}
  ]

  def ensure_demo_state! do
    ensure_adapters!()
    ensure_agents!()
    ensure_osint_docs!()
    :ok
  end

  defp ensure_adapters! do
    for adapter <- @demo_adapters do
      if !Enum.member?(PrismaticStorage.Registry.list_adapters(), adapter) do
        PrismaticStorage.Registry.register(adapter, %{})
      end
    end
  end

  defp ensure_agents! do
    # Store to Blackboard or Agent registry if present (simulate memory)
    if !Process.whereis(:prismatic_agent_presence) do
      Agent.start_link(fn -> %{agents: demo_agents(), tick: 0} end,
        name: :prismatic_agent_presence
      )
    end
  end

  defp ensure_osint_docs! do
    if !Process.whereis(:prismatic_doc_stream) do
      Agent.start_link(fn -> %{docs: @demo_docs, tick: 0} end, name: :prismatic_doc_stream)
    end
  end

  @spec get_agent_demo_list() :: {:ok, term()} | {:error, term()}
  def get_agent_demo_list do
    Agent.get(:prismatic_agent_presence, fn s -> s.agents end)
  rescue
    _ -> demo_agents()
  end

  @spec get_doc_demo_list() :: {:ok, term()} | {:error, term()}
  def get_doc_demo_list do
    Agent.get(:prismatic_doc_stream, fn s -> s.docs end)
  rescue
    _ -> @demo_docs
  end

  defp ago(n), do: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-n * 60, :second)
end
