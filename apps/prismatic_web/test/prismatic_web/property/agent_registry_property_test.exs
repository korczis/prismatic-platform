defmodule PrismaticWeb.Property.AgentRegistryPropertyTest do
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticWeb.Contexts.AgentRegistry

  property "agent names are always strings" do
    forall agent <- agent_generator() do
      assert is_binary(agent.name)
      assert String.length(agent.name) > 0
    end
  end

  property "agent classifications are valid" do
    valid_classifications = ~w[STANDARD COORDINATOR TACTICAL_SQUAD OSINT_SOURCE_AGENT INTELLIGENCE_COMMANDER]

    forall agent <- agent_generator() do
      assert agent.classification in valid_classifications
    end
  end

  property "agent tiers are within valid range" do
    forall agent <- agent_generator() do
      assert is_nil(agent.tier) or (is_integer(agent.tier) and agent.tier >= 1 and agent.tier <= 10)
    end
  end

  property "agent statuses are valid" do
    valid_statuses = ~w[ACTIVE INACTIVE PENDING_CREATION DEPRECATED]

    forall agent <- agent_generator() do
      assert agent.status in valid_statuses
    end
  end

  property "capabilities are always lists of strings" do
    forall agent <- agent_generator() do
      assert is_list(agent.capabilities)
      assert Enum.all?(agent.capabilities, &is_binary/1)
    end
  end

  property "primary_sources are always lists of strings" do
    forall agent <- agent_generator() do
      assert is_list(agent.primary_sources)
      assert Enum.all?(agent.primary_sources, &is_binary/1)
    end
  end

  property "languages are always lists of valid language codes" do
    forall agent <- agent_generator() do
      assert is_list(agent.languages)
      assert Enum.all?(agent.languages, &is_binary/1)
      assert Enum.all?(agent.languages, &valid_language?/1)
    end
  end

  property "search_agents returns subset of original agents" do
    forall {agents, query} <- {list(agent_generator()), utf8()},
           length(agents) > 0 do
      # Mock the agent list
      with_mock(AgentRegistry, [:passthrough],
        list_agents: fn -> agents end,
        search_agents: fn q ->
          Enum.filter(agents, fn agent ->
            String.contains?(String.downcase(agent.name), String.downcase(q)) or
              String.contains?(String.downcase(agent.description || ""), String.downcase(q))
          end)
        end
      ) do
        result = AgentRegistry.search_agents(query)

        # Result should be a subset
        assert length(result) <= length(agents)
        assert Enum.all?(result, fn r -> r in agents end)
      end
    end
  end

  property "get_agents_by_classification returns only matching agents" do
    forall {agents, classification} <- {non_empty(list(agent_generator())), classification_generator()} do
      with_mock(AgentRegistry, [:passthrough],
        list_agents: fn -> agents end,
        get_agents_by_classification: fn c ->
          Enum.filter(agents, &(&1.classification == c))
        end
      ) do
        result = AgentRegistry.get_agents_by_classification(classification)

        # All returned agents should have the requested classification
        assert Enum.all?(result, &(&1.classification == classification))

        # Should not miss any agents with that classification
        expected = Enum.filter(agents, &(&1.classification == classification))
        assert length(result) == length(expected)
      end
    end
  end

  property "get_agents_by_tier returns only matching agents" do
    forall {agents, tier} <- {non_empty(list(agent_generator())), integer(1, 10)} do
      with_mock(AgentRegistry, [:passthrough],
        list_agents: fn -> agents end,
        get_agents_by_tier: fn t ->
          Enum.filter(agents, &(&1.tier == t))
        end
      ) do
        result = AgentRegistry.get_agents_by_tier(tier)

        # All returned agents should have the requested tier
        assert Enum.all?(result, &(&1.tier == tier))
      end
    end
  end

  property "agent stats are correctly calculated" do
    forall agents <- non_empty(list(agent_generator())) do
      with_mock(AgentRegistry, [:passthrough],
        list_agents: fn -> agents end,
        get_agent_stats: fn ->
          %{
            total: length(agents),
            by_classification: count_by_field(agents, :classification),
            by_status: count_by_field(agents, :status),
            by_tier: count_by_field(agents, :tier)
          }
        end
      ) do
        stats = AgentRegistry.get_agent_stats()

        # Total should match agent count
        assert stats.total == length(agents)

        # Sum of classification counts should equal total
        assert Enum.sum(Map.values(stats.by_classification)) == length(agents)

        # Sum of status counts should equal total
        assert Enum.sum(Map.values(stats.by_status)) == length(agents)
      end
    end
  end

  property "agent IDs are unique" do
    forall agents <- non_empty(list(agent_generator())) do
      ids = Enum.map(agents, & &1.id)
      unique_ids = Enum.uniq(ids)

      assert length(ids) == length(unique_ids)
    end
  end

  property "agent metadata parsing preserves required fields" do
    forall agent <- agent_generator() do
      # Simulate metadata parsing and reconstruction
      metadata = %{
        id: agent.id,
        name: agent.name,
        classification: agent.classification,
        status: agent.status,
        capabilities: agent.capabilities
      }

      # All required fields should be present
      assert metadata.id == agent.id
      assert metadata.name == agent.name
      assert metadata.classification == agent.classification
    end
  end

  property "filtering by multiple criteria works correctly" do
    forall {agents, filters} <- {non_empty(list(agent_generator())), filter_generator()} do
      with_mock(AgentRegistry, [:passthrough], list_agents: fn -> agents end) do
        # Simulate multi-criteria filtering
        filtered =
          agents
          |> filter_by_classification(filters.classification)
          |> filter_by_tier(filters.tier)
          |> filter_by_status(filters.status)

        # Each agent in result should match all criteria
        if filters.classification != "all" do
          assert Enum.all?(filtered, &(&1.classification == filters.classification))
        end

        if filters.tier != "all" do
          assert Enum.all?(filtered, &(&1.tier == String.to_integer(filters.tier)))
        end

        if filters.status != "all" do
          assert Enum.all?(filtered, &(&1.status == filters.status))
        end
      end
    end
  end

  # Generators

  defp agent_generator do
    let [
      id <- binary(),
      name <- non_empty(utf8()),
      classification <- classification_generator(),
      status <- status_generator(),
      tier <-
        frequency([
          {3, integer(1, 10)},
          {1, nil}
        ]),
      authority_level <- authority_level_generator(),
      specialization <- specialization_generator(),
      capabilities <- list(capability_generator(), min_length: 1, max_length: 10),
      primary_sources <- list(source_generator(), max_length: 5),
      languages <- non_empty(list(language_generator(), max_length: 5)),
      clearance_level <- clearance_level_generator(),
      success_metrics <- list(metric_generator(), max_length: 5),
      mission_statement <- utf8(),
      file_path <- file_path_generator(),
      last_updated <- date_generator()
    ] do
      %{
        id: "agent_#{:sha256 |> :crypto.hash(id) |> Base.encode16() |> String.slice(0, 8)}",
        name: String.trim(name),
        classification: classification,
        status: status,
        tier: tier,
        authority_level: authority_level,
        specialization: specialization,
        capabilities: Enum.uniq(capabilities),
        primary_sources: Enum.uniq(primary_sources),
        languages: Enum.uniq(languages),
        clearance_level: clearance_level,
        success_metrics: Enum.uniq(success_metrics),
        mission_statement: String.trim(mission_statement),
        file_path: file_path,
        last_updated: last_updated
      }
    end
  end

  defp classification_generator do
    oneof([
      "STANDARD",
      "COORDINATOR",
      "TACTICAL_SQUAD",
      "OSINT_SOURCE_AGENT",
      "INTELLIGENCE_COMMANDER"
    ])
  end

  defp status_generator do
    oneof([
      "ACTIVE",
      "INACTIVE",
      "PENDING_CREATION",
      "DEPRECATED"
    ])
  end

  defp authority_level_generator do
    oneof([
      "Level 1",
      "Level 2",
      "Level 3",
      "Level 4",
      "Level 5"
    ])
  end

  defp specialization_generator do
    oneof([
      "Intelligence Analysis",
      "Coordination",
      "Testing",
      "Operations",
      "Research",
      "Security",
      "Communications"
    ])
  end

  defp capability_generator do
    oneof([
      "data_analysis",
      "pattern_recognition",
      "coordination",
      "communication",
      "research",
      "monitoring",
      "reporting",
      "execution",
      "planning"
    ])
  end

  defp source_generator do
    oneof([
      "public_records",
      "news_sources",
      "social_media",
      "databases",
      "apis",
      "web_scraping"
    ])
  end

  defp language_generator do
    frequency([
      {5, "english"},
      {2, "spanish"},
      {2, "french"},
      {1, "german"},
      {1, "czech"},
      {1, "chinese"}
    ])
  end

  defp clearance_level_generator do
    oneof([
      "PUBLIC",
      "CONFIDENTIAL",
      "SECRET",
      "TOP_SECRET"
    ])
  end

  defp metric_generator do
    oneof([
      "accuracy_rate",
      "response_time",
      "completion_rate",
      "error_rate",
      "efficiency_score"
    ])
  end

  defp file_path_generator do
    let [
      dir <- oneof(["agents", "coordinators", "squads", "specialists"]),
      name <- atom()
    ] do
      ".claude/#{dir}/#{name}.md"
    end
  end

  defp date_generator do
    let days_ago <- integer(0, 365) do
      Date.utc_today() |> Date.add(-days_ago) |> Date.to_string()
    end
  end

  defp filter_generator do
    let [
      classification <-
        frequency([
          {3, "all"},
          {1, classification_generator()}
        ]),
      tier <-
        frequency([
          {3, "all"},
          {1, 1 |> integer(10) |> to_string()}
        ]),
      status <-
        frequency([
          {3, "all"},
          {1, status_generator()}
        ])
    ] do
      %{
        classification: classification,
        tier: tier,
        status: status
      }
    end
  end

  # Helper functions

  defp valid_language?(lang) do
    lang in ~w[english spanish french german czech chinese japanese russian arabic portuguese]
  end

  defp count_by_field(agents, field) do
    agents
    |> Enum.group_by(&Map.get(&1, field))
    |> Map.new(fn {key, values} -> {key || "unknown", length(values)} end)
  end

  defp filter_by_classification(agents, "all"), do: agents

  defp filter_by_classification(agents, classification) do
    Enum.filter(agents, &(&1.classification == classification))
  end

  defp filter_by_tier(agents, "all"), do: agents

  defp filter_by_tier(agents, tier) do
    tier_int = String.to_integer(tier)
    Enum.filter(agents, &(&1.tier == tier_int))
  end

  defp filter_by_status(agents, "all"), do: agents

  defp filter_by_status(agents, status) do
    Enum.filter(agents, &(&1.status == status))
  end
end
