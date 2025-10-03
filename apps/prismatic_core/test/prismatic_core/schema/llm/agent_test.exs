defmodule PrismaticCore.Schema.LLM.AgentTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import Ecto.Changeset

  alias PrismaticCore.Schema.LLM.Agent
  alias PrismaticCore.TestHelpers

  describe "changeset/2" do
    test "valid changeset with all fields" do
      attrs = TestHelpers.valid_agent_attrs()
      changeset = Agent.changeset(%Agent{}, attrs)

      assert changeset.valid?
    end

    test "requires name, provider, and model" do
      changeset = Agent.changeset(%Agent{}, %{})

      refute changeset.valid?
      assert Enum.any?(changeset.errors, fn {field, _} -> field == :name end)
      assert Enum.any?(changeset.errors, fn {field, _} -> field == :provider end)
      assert Enum.any?(changeset.errors, fn {field, _} -> field == :model end)
    end

    test "validates name length" do
      attrs = TestHelpers.valid_agent_attrs(%{name: ""})
      changeset = Agent.changeset(%Agent{}, attrs)

      refute changeset.valid?
      assert Enum.any?(changeset.errors, fn {field, _} -> field == :name end)
    end

    test "validates provider enum values" do
      attrs = TestHelpers.valid_agent_attrs(%{provider: :openai})
      changeset = Agent.changeset(%Agent{}, attrs)
      assert changeset.valid?

      # Invalid provider should fail validation
      attrs_invalid = Map.put(attrs, :provider, :invalid_provider)
      changeset_invalid = Agent.changeset(%Agent{}, attrs_invalid)
      refute changeset_invalid.valid?
    end

    test "trims name field" do
      attrs = TestHelpers.valid_agent_attrs(%{name: "  Test Agent  "})
      changeset = Agent.changeset(%Agent{}, attrs)

      assert get_change(changeset, :name) == "Test Agent"
    end

    test "validates memory policy" do
      attrs = TestHelpers.valid_agent_attrs(%{
        memory_policy: %{type: :vector, max_memories: 1000}
      })

      changeset = Agent.changeset(%Agent{}, attrs)
      assert changeset.valid?
    end

    test "rejects invalid memory policy" do
      attrs = TestHelpers.valid_agent_attrs(%{
        memory_policy: %{type: :invalid_type}
      })

      changeset = Agent.changeset(%Agent{}, attrs)
      refute changeset.valid?
    end
  end

  describe "update_changeset/2" do
    test "allows updating name and description" do
      agent = %Agent{
        name: "Old Name",
        provider: :openai,
        model: "gpt-4"
      }

      attrs = %{name: "New Name", description: "Updated description"}
      changeset = Agent.update_changeset(agent, attrs)

      assert changeset.valid?
      assert get_change(changeset, :name) == "New Name"
      assert get_change(changeset, :description) == "Updated description"
    end

    test "does not allow updating provider or model" do
      agent = %Agent{
        name: "Agent",
        provider: :openai,
        model: "gpt-4"
      }

      attrs = %{provider: :anthropic, model: "claude-3"}
      changeset = Agent.update_changeset(agent, attrs)

      # Provider and model should not be in changes
      refute Map.has_key?(changeset.changes, :provider)
      refute Map.has_key?(changeset.changes, :model)
    end
  end

  describe "validate_memory_policy_data/1" do
    test "validates short memory policy" do
      policy = %{type: :short, max_tokens: 2000}
      assert {:ok, normalized} = Agent.validate_memory_policy_data(policy)
      assert normalized.type == :short
      assert normalized.max_tokens == 2000
    end

    test "validates vector memory policy" do
      policy = %{type: :vector, max_memories: 1000, similarity_threshold: 0.8}
      assert {:ok, normalized} = Agent.validate_memory_policy_data(policy)
      assert normalized.type == :vector
      assert normalized.max_memories == 1000
      assert normalized.similarity_threshold == 0.8
    end

    test "returns error for invalid type" do
      policy = %{type: :invalid}
      assert {:error, _reason} = Agent.validate_memory_policy_data(policy)
    end

    test "normalizes string keys to atoms" do
      policy = %{"type" => "short", "max_tokens" => "3000"}
      assert {:ok, normalized} = Agent.validate_memory_policy_data(policy)
      assert normalized.type == :short
      assert normalized.max_tokens == 3000
    end
  end

  describe "default_memory_policy/1" do
    test "returns policy for each provider" do
      assert %{type: :short} = Agent.default_memory_policy(:openai)
      assert %{type: :long} = Agent.default_memory_policy(:anthropic)
      assert %{type: :short} = Agent.default_memory_policy(:ollama)
      assert %{type: :short} = Agent.default_memory_policy(:lmstudio)
    end

    test "includes context window" do
      policy = Agent.default_memory_policy(:anthropic)
      assert Map.has_key?(policy, :context_window)
      assert policy.context_window > 0
    end
  end

  describe "default_provider_config/1" do
    test "returns config for each provider" do
      assert %{temperature: _} = Agent.default_provider_config(:openai)
      assert %{temperature: _} = Agent.default_provider_config(:anthropic)
      assert %{temperature: _} = Agent.default_provider_config(:ollama)
      assert %{temperature: _} = Agent.default_provider_config(:lmstudio)
    end

    test "OpenAI config has expected fields" do
      config = Agent.default_provider_config(:openai)
      assert Map.has_key?(config, :temperature)
      assert Map.has_key?(config, :max_tokens)
      assert Map.has_key?(config, :top_p)
    end
  end

  describe "integration" do
    test "complete agent creation workflow" do
      # 1. Create changeset
      attrs = TestHelpers.valid_agent_attrs(%{
        name: "Integration Test Agent",
        provider: :openai,
        model: "gpt-4",
        system_prompt: "You are a test assistant",
        memory_policy: Agent.default_memory_policy(:openai),
        provider_config: Agent.default_provider_config(:openai)
      })

      changeset = Agent.changeset(%Agent{}, attrs)
      assert changeset.valid?

      # 2. Apply changeset
      agent = Ecto.Changeset.apply_changes(changeset)
      assert agent.name == "Integration Test Agent"
      assert agent.provider == :openai

      # 3. Update agent
      update_changeset = Agent.update_changeset(agent, %{
        name: "Updated Agent",
        is_active: false
      })

      assert update_changeset.valid?
      updated_agent = Ecto.Changeset.apply_changes(update_changeset)
      assert updated_agent.name == "Updated Agent"
      assert updated_agent.is_active == false
    end

    test "JSON encoding works" do
      agent = %Agent{
        name: "Test",
        provider: :openai,
        model: "gpt-4",
        metadata: %{test: "value"}
      }

      assert {:ok, json} = Jason.encode(agent)
      assert is_binary(json)
      assert json =~ "Test"
    end
  end

  describe "property-based tests" do
    property "accepts any valid provider" do
      check all provider <- member_of([:openai, :anthropic, :ollama, :lmstudio]) do
        attrs = TestHelpers.valid_agent_attrs(%{provider: provider})
        changeset = Agent.changeset(%Agent{}, attrs)
        assert changeset.valid?
      end
    end

    property "name length validation" do
      check all name_length <- integer(1..255) do
        name = String.duplicate("a", name_length)
        attrs = TestHelpers.valid_agent_attrs(%{name: name})
        changeset = Agent.changeset(%Agent{}, attrs)
        assert changeset.valid?
      end
    end
  end
end
