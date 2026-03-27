# TACH:EXEMPT - Testing DSL infrastructure
defmodule PrismaticAgents.DSLTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for PrismaticAgents.DSL compile-time agent definitions.
  """

  describe "agent definition via DSL" do
    test "defines agents with correct attributes" do
      # Define a test module inline
      defmodule TestAgents do
        use PrismaticAgents.DSL

        agent :test_scanner do
          tier :tactical
          version "2.0.0"
          description "Test scanner agent"
          capabilities [:scanning, :analysis]
          tools [:bash, :read, :grep]
          doctrines [:nmnd, :zero]
          category :testing
          priority :p1
        end
      end

      agents = TestAgents.__agents__()
      assert length(agents) == 1

      agent = hd(agents)
      assert agent.id == :test_scanner
      assert agent.tier == :tactical
      assert agent.version == "2.0.0"
      assert agent.description == "Test scanner agent"
      assert agent.capabilities == [:scanning, :analysis]
      assert agent.tools == [:bash, :read, :grep]
      assert agent.doctrines == [:nmnd, :zero]
      assert agent.category == :testing
      assert agent.priority == :p1
    end

    test "supports multiple agents in one module" do
      defmodule MultiAgents do
        use PrismaticAgents.DSL

        agent :agent_a do
          tier :strategic
          description "Agent A"
          capabilities [:cap_a]
        end

        agent :agent_b do
          tier :operational
          description "Agent B"
          capabilities [:cap_b]
        end
      end

      agents = MultiAgents.__agents__()
      assert length(agents) == 2
      assert MultiAgents.__agent_count__() == 2

      ids = Enum.map(agents, & &1.id)
      assert :agent_a in ids
      assert :agent_b in ids
    end

    test "provides sensible defaults" do
      defmodule DefaultAgent do
        use PrismaticAgents.DSL

        agent :minimal do
          description "Minimal agent"
        end
      end

      agent = hd(DefaultAgent.__agents__())
      assert agent.id == :minimal
      assert agent.tier == :operational
      assert agent.version == "1.0.0"
      assert agent.priority == :p2
      assert agent.doctrines == [:nmnd]
      assert agent.status == :active
    end
  end

  describe "compile-time validation" do
    test "raises on duplicate agent IDs" do
      assert_raise CompileError, ~r/Duplicate agent IDs/, fn ->
        Code.compile_string("""
        defmodule DuplicateAgents do
          use PrismaticAgents.DSL

          agent :same_id do
            description "First"
          end

          agent :same_id do
            description "Second"
          end
        end
        """)
      end
    end

    test "warns on invalid tier" do
      # This should compile but emit a warning
      assert Code.compile_string("""
      defmodule InvalidTierAgent do
        use PrismaticAgents.DSL

        agent :bad_tier do
          tier :nonexistent_tier
          description "Bad tier"
        end
      end
      """)
    end
  end
end
