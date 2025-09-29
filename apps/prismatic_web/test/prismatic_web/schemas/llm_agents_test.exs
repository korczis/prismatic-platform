defmodule PrismaticWeb.LlmAgentsTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmSocieties

  describe "changeset/2" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Test Society",
          description: "A test society"
        })

      %{society: society}
    end

    @valid_attrs %{
      name: "Test Agent",
      description: "A test agent for LLM interactions",
      provider: "openai",
      model: "gpt-4",
      system_prompt: "You are a helpful assistant.",
      memory_policy: %{"max_short_term" => 100, "max_long_term" => 1000},
      provider_config: %{"temperature" => 0.7, "max_tokens" => 2000}
    }

    test "changeset with valid attributes", %{society: society} do
      attrs = Map.put(@valid_attrs, :society_id, society.id)
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert changeset.valid?
    end

    test "changeset requires name" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "changeset requires society_id", %{society: _society} do
      changeset = LlmAgents.changeset(%LlmAgents{}, @valid_attrs)
      assert %{society_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "changeset validates provider inclusion" do
      attrs = %{@valid_attrs | provider: "invalid_provider"}
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert %{provider: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset validates valid providers", %{society: society} do
      valid_providers = ["openai", "anthropic", "ollama", "lm_studio"]

      Enum.each(valid_providers, fn provider ->
        attrs = %{@valid_attrs | provider: provider}
        attrs = Map.put(attrs, :society_id, society.id)
        changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
        assert changeset.valid?, "Provider #{provider} should be valid"
      end)
    end

    test "changeset validates name length" do
      attrs = %{@valid_attrs | name: String.duplicate("a", 256)}
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert %{name: ["should be at most 255 character(s)"]} = errors_on(changeset)
    end

    test "changeset validates model length" do
      attrs = %{@valid_attrs | model: String.duplicate("a", 101)}
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert %{model: ["should be at most 100 character(s)"]} = errors_on(changeset)
    end

    test "changeset validates system_prompt length" do
      attrs = %{@valid_attrs | system_prompt: String.duplicate("a", 5001)}
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert %{system_prompt: ["should be at most 5000 character(s)"]} = errors_on(changeset)
    end

    test "changeset trims whitespace from name" do
      attrs = %{@valid_attrs | name: "  Test Agent  "}
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert changeset.changes.name == "Test Agent"
    end

    test "changeset accepts empty memory_policy" do
      attrs = %{@valid_attrs | memory_policy: %{}}
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert changeset.valid?
    end

    test "changeset accepts empty provider_config" do
      attrs = %{@valid_attrs | provider_config: %{}}
      changeset = LlmAgents.changeset(%LlmAgents{}, attrs)
      assert changeset.valid?
    end
  end

  describe "create_agent/1" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Test Society",
          description: "A test society"
        })

      %{society: society}
    end

    test "creates agent with valid attributes", %{society: society} do
      attrs = Map.put(@valid_attrs, :society_id, society.id)
      assert {:ok, agent} = LlmAgents.create_agent(attrs)
      assert agent.name == "Test Agent"
      assert agent.provider == "openai"
      assert agent.model == "gpt-4"
      assert agent.society_id == society.id
      assert agent.is_active
    end

    test "returns error changeset with invalid attributes" do
      assert {:error, changeset} = LlmAgents.create_agent(%{})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
      assert %{society_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "returns error with invalid society_id" do
      attrs = Map.put(@valid_attrs, :society_id, Ecto.UUID.generate())
      assert {:error, changeset} = LlmAgents.create_agent(attrs)
      assert %{society_id: ["does not exist"]} = errors_on(changeset)
    end
  end

  describe "update_agent/2" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Test Society",
          description: "A test society"
        })

      attrs = Map.put(@valid_attrs, :society_id, society.id)
      {:ok, agent} = LlmAgents.create_agent(attrs)
      %{society: society, agent: agent}
    end

    test "updates agent with valid attributes", %{agent: agent} do
      update_attrs = %{name: "Updated Agent", model: "gpt-3.5-turbo"}
      assert {:ok, updated_agent} = LlmAgents.update_agent(agent, update_attrs)
      assert updated_agent.name == "Updated Agent"
      assert updated_agent.model == "gpt-3.5-turbo"
    end

    test "returns error changeset with invalid attributes", %{agent: agent} do
      assert {:error, changeset} = LlmAgents.update_agent(agent, %{name: ""})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "delete_agent/1" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Test Society",
          description: "A test society"
        })

      attrs = Map.put(@valid_attrs, :society_id, society.id)
      {:ok, agent} = LlmAgents.create_agent(attrs)
      %{society: society, agent: agent}
    end

    test "soft deletes agent", %{agent: agent} do
      assert {:ok, deleted_agent} = LlmAgents.delete_agent(agent)
      refute deleted_agent.is_active
    end
  end

  describe "list_active_agents/0" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Test Society",
          description: "A test society"
        })

      %{society: society}
    end

    test "returns only active agents", %{society: society} do
      active_attrs = Map.put(@valid_attrs, :society_id, society.id)
      inactive_attrs = %{active_attrs | name: "Inactive Agent"}

      {:ok, active_agent} = LlmAgents.create_agent(active_attrs)
      {:ok, inactive_agent} = LlmAgents.create_agent(inactive_attrs)
      {:ok, _deleted} = LlmAgents.delete_agent(inactive_agent)

      active_agents = LlmAgents.list_active_agents()
      assert length(active_agents) == 1
      assert hd(active_agents).id == active_agent.id
    end
  end

  describe "list_agents_by_society/1" do
    setup do
      {:ok, society1} =
        LlmSocieties.create_society(%{
          name: "Society 1",
          description: "First society"
        })

      {:ok, society2} =
        LlmSocieties.create_society(%{
          name: "Society 2",
          description: "Second society"
        })

      %{society1: society1, society2: society2}
    end

    test "returns agents for specific society", %{society1: society1, society2: society2} do
      attrs1 = Map.put(@valid_attrs, :society_id, society1.id)
      attrs2 = %{@valid_attrs | name: "Agent 2", society_id: society2.id}

      {:ok, agent1} = LlmAgents.create_agent(attrs1)
      {:ok, _agent2} = LlmAgents.create_agent(attrs2)

      society1_agents = LlmAgents.list_agents_by_society(society1.id)
      assert length(society1_agents) == 1
      assert hd(society1_agents).id == agent1.id
    end
  end

  describe "get_agent!/1" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Test Society",
          description: "A test society"
        })

      attrs = Map.put(@valid_attrs, :society_id, society.id)
      {:ok, agent} = LlmAgents.create_agent(attrs)
      %{society: society, agent: agent}
    end

    test "returns agent with valid id", %{agent: agent} do
      found_agent = LlmAgents.get_agent!(agent.id)
      assert found_agent.id == agent.id
    end

    test "raises when agent not found" do
      assert_raise Ecto.NoResultsError, fn ->
        LlmAgents.get_agent!(Ecto.UUID.generate())
      end
    end
  end
end
