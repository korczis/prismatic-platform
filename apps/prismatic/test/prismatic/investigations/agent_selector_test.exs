defmodule Prismatic.Investigations.AgentSelectorTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Investigations.AgentSelector

  alias Prismatic.Investigations.AgentSelector
  alias Prismatic.Investigations.Case

  describe "select_agents/1" do
    test "selects email specialists for email identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "test@example.com",
        identifier_type: :email,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 3
      assert :email_intelligence_specialist in agents
      assert :osint_engines_specialist in agents
      assert :risk_intelligence_commander in agents
    end

    test "selects Czech business specialists for IČO identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "12345678",
        identifier_type: :ico,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 3
      assert :czech_business_intelligence_specialist in agents
      assert :osint_engines_specialist in agents
      assert :identity_intelligence_commander in agents
    end

    test "selects web specialists for domain identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "example.com",
        identifier_type: :domain,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 3
      assert :osint_engines_specialist in agents
      assert :google_hacking_specialist in agents
      assert :risk_intelligence_commander in agents
    end

    test "selects web specialists for URL identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "https://example.com/page",
        identifier_type: :url,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 3
      assert :web_crawler_specialist in agents
      assert :osint_engines_specialist in agents
    end

    test "selects identity specialists for phone identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "+420123456789",
        identifier_type: :phone,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 3
      assert :osint_engines_specialist in agents
      assert :identity_intelligence_commander in agents
    end

    test "selects OSINT specialists for IP identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "192.168.1.1",
        identifier_type: :ip,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 3
      assert :osint_engines_specialist in agents
      assert :risk_intelligence_commander in agents
    end

    test "selects comprehensive agents for person identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "Jan Novak",
        identifier_type: :person,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 4
      assert :osint_engines_specialist in agents
      assert :identity_intelligence_commander in agents
      assert :risk_intelligence_commander in agents
    end

    test "selects business agents for organization identifier" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "Acme Corp",
        identifier_type: :organization,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 4
      assert :osint_engines_specialist in agents
      assert :czech_business_intelligence_specialist in agents
      assert :risk_intelligence_commander in agents
    end

    test "returns default agents for unknown identifier type" do
      case_record = %Case{
        id: Ecto.UUID.generate(),
        identifier: "unknown",
        identifier_type: :unknown_type,
        status: :initialized,
        priority: :normal,
        metadata: %{},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, agents} = AgentSelector.select_agents(case_record)

      assert is_list(agents)
      assert length(agents) >= 3
      assert :osint_engines_specialist in agents
      assert :risk_intelligence_commander in agents
    end
  end

  describe "agent pool queries" do
    test "osint_agents/0 returns list of OSINT agents" do
      agents = AgentSelector.osint_agents()

      assert is_list(agents)
      assert length(agents) >= 3
      assert :email_intelligence_specialist in agents
      assert :osint_engines_specialist in agents
      assert :czech_business_intelligence_specialist in agents
    end

    test "reasoning_agents/0 returns list of reasoning agents" do
      agents = AgentSelector.reasoning_agents()

      assert is_list(agents)
      assert length(agents) >= 2
      assert :risk_intelligence_commander in agents
      assert :identity_intelligence_commander in agents
    end

    test "all_agents/0 returns combined list of all agents" do
      agents = AgentSelector.all_agents()

      assert is_list(agents)
      assert length(agents) >= 5

      osint = AgentSelector.osint_agents()
      reasoning = AgentSelector.reasoning_agents()

      # All OSINT agents should be in all_agents
      Enum.each(osint, fn agent ->
        assert agent in agents
      end)

      # All reasoning agents should be in all_agents
      Enum.each(reasoning, fn agent ->
        assert agent in agents
      end)
    end
  end

  describe "agent selection consistency" do
    test "always returns at least 3 agents" do
      identifier_types = [:email, :ico, :domain, :url, :phone, :ip, :person, :organization]

      for type <- identifier_types do
        case_record = %Case{
          id: Ecto.UUID.generate(),
          identifier: "test",
          identifier_type: type,
          status: :initialized,
          priority: :normal,
          metadata: %{},
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        {:ok, agents} = AgentSelector.select_agents(case_record)
        assert length(agents) >= 3, "Type #{type} should select at least 3 agents"
      end
    end

    test "always includes at least one reasoning agent" do
      identifier_types = [:email, :ico, :domain, :url, :phone, :ip, :person, :organization]
      reasoning = AgentSelector.reasoning_agents()

      for type <- identifier_types do
        case_record = %Case{
          id: Ecto.UUID.generate(),
          identifier: "test",
          identifier_type: type,
          status: :initialized,
          priority: :normal,
          metadata: %{},
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        {:ok, agents} = AgentSelector.select_agents(case_record)

        has_reasoning =
          Enum.any?(agents, fn agent ->
            agent in reasoning
          end)

        assert has_reasoning, "Type #{type} should include at least one reasoning agent"
      end
    end
  end
end
