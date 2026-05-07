defmodule PrismaticAgents.Prolog.ReasoningAgentTest do
  @moduledoc """
  Tests for Prolog ReasoningAgent.

  Verifies logical query execution, knowledge base management,
  and integration with PrismaticLogicProlog engine.
  """

  use ExUnit.Case, async: true

  alias PrismaticAgents.Prolog.ReasoningAgent

  @moduletag :prolog

  setup do
    {:ok, agent_pid} = ReasoningAgent.start_link(agent_id: "test-reasoning-agent-#{:rand.uniform(10000)}")
    %{agent: agent_pid}
  end

  describe "execute_query/2" do
    test "executes simple query and returns solutions", %{agent: agent} do
      # First assert some facts
      assert {:ok, _, _state} =
               ReasoningAgent.handle_task(
                 %{
                   type: :assert_knowledge,
                   data: %{
                     "clauses" => [
                       %{"type" => "fact", "content" => "parent(tom, bob)"},
                       %{"type" => "fact", "content" => "parent(tom, ann)"}
                     ]
                   }
                 },
                 get_agent_state(agent)
               )

      # Now query
      task = %{
        type: :execute_query,
        data: %{
          "goal" => "parent(tom, ?X)",
          "max_solutions" => 10
        }
      }

      assert {:ok, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.status == "success"
      assert is_list(result.solutions)
      assert result.count >= 2
      assert is_integer(result.execution_time_ms)
    end

    test "returns empty results when no solutions found", %{agent: agent} do
      task = %{
        type: :execute_query,
        data: %{
          "goal" => "nonexistent(foo, bar)",
          "max_solutions" => 10
        }
      }

      assert {:ok, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.status == "success"
      assert result.solutions == []
      assert result.count == 0
    end

    test "handles malformed query gracefully", %{agent: agent} do
      task = %{
        type: :execute_query,
        data: %{
          "goal" => "this is not a valid prolog goal !@#$",
          "max_solutions" => 10
        }
      }

      assert {:error, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.status == "error"
      assert is_binary(result.reason)
    end

    test "respects max_solutions limit", %{agent: agent} do
      # Assert multiple facts
      assert {:ok, _, _state} =
               ReasoningAgent.handle_task(
                 %{
                   type: :assert_knowledge,
                   data: %{
                     "clauses" =>
                       Enum.map(1..20, fn n ->
                         %{"type" => "fact", "content" => "number(#{n})"}
                       end)
                   }
                 },
                 get_agent_state(agent)
               )

      # Query with limit
      task = %{
        type: :execute_query,
        data: %{
          "goal" => "number(?X)",
          "max_solutions" => 5
        }
      }

      assert {:ok, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.count <= 5
    end
  end

  describe "assert_knowledge/2" do
    test "asserts facts successfully", %{agent: agent} do
      task = %{
        type: :assert_knowledge,
        data: %{
          "clauses" => [
            %{"type" => "fact", "content" => "parent(alice, bob)"},
            %{"type" => "fact", "content" => "parent(bob, charlie)"}
          ]
        }
      }

      assert {:ok, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.status == "success"
      assert result.clauses_added == 2
    end

    test "asserts rules successfully", %{agent: agent} do
      # First assert prerequisite facts
      assert {:ok, _, _state} =
               ReasoningAgent.handle_task(
                 %{
                   type: :assert_knowledge,
                   data: %{
                     "clauses" => [
                       %{"type" => "fact", "content" => "parent(tom, bob)"},
                       %{"type" => "fact", "content" => "parent(bob, pat)"}
                     ]
                   }
                 },
                 get_agent_state(agent)
               )

      # Now assert rule
      task = %{
        type: :assert_knowledge,
        data: %{
          "clauses" => [
            %{
              "type" => "rule",
              "content" => "grandparent(?X, ?Z) :- parent(?X, ?Y), parent(?Y, ?Z)"
            }
          ]
        }
      }

      assert {:ok, result, state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.status == "success"

      # Verify rule works by querying
      query_task = %{
        type: :execute_query,
        data: %{
          "goal" => "grandparent(tom, ?X)",
          "max_solutions" => 10
        }
      }

      assert {:ok, query_result, _state} = ReasoningAgent.handle_task(query_task, state)
      assert query_result.count >= 1
    end

    test "handles mixed facts and rules", %{agent: agent} do
      task = %{
        type: :assert_knowledge,
        data: %{
          "clauses" => [
            %{"type" => "fact", "content" => "animal(dog)"},
            %{"type" => "fact", "content" => "animal(cat)"},
            %{"type" => "rule", "content" => "mammal(?X) :- animal(?X)"}
          ]
        }
      }

      assert {:ok, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.status == "success"
      assert result.clauses_added == 3
    end
  end

  describe "retract_knowledge/2" do
    test "retracts fact successfully", %{agent: agent} do
      # First assert a fact
      assert {:ok, _, state} =
               ReasoningAgent.handle_task(
                 %{
                   type: :assert_knowledge,
                   data: %{
                     "clauses" => [
                       %{"type" => "fact", "content" => "temp_fact(test)"}
                     ]
                   }
                 },
                 get_agent_state(agent)
               )

      # Verify it exists
      query_task = %{
        type: :execute_query,
        data: %{"goal" => "temp_fact(test)"}
      }

      assert {:ok, result, state} = ReasoningAgent.handle_task(query_task, state)
      assert result.count >= 1

      # Now retract it
      retract_task = %{
        type: :retract_knowledge,
        data: %{"clause" => "temp_fact(test)"}
      }

      assert {:ok, retract_result, state} = ReasoningAgent.handle_task(retract_task, state)
      assert retract_result.status == "success"

      # Verify it no longer exists
      assert {:ok, final_result, _state} = ReasoningAgent.handle_task(query_task, state)
      assert final_result.count == 0
    end
  end

  describe "list_facts/2" do
    test "returns knowledge base statistics", %{agent: agent} do
      # Assert some facts
      assert {:ok, _, state} =
               ReasoningAgent.handle_task(
                 %{
                   type: :assert_knowledge,
                   data: %{
                     "clauses" => [
                       %{"type" => "fact", "content" => "test1(a)"},
                       %{"type" => "fact", "content" => "test2(b)"},
                       %{"type" => "rule", "content" => "test3(?X) :- test1(?X)"}
                     ]
                   }
                 },
                 get_agent_state(agent)
               )

      # List facts
      task = %{type: :list_facts, data: %{}}

      assert {:ok, result, _state} = ReasoningAgent.handle_task(task, state)
      assert result.status == "success"
      assert is_map(result.stats)
      assert result.query_count >= 0
      assert result.total_solutions >= 0
    end
  end

  describe "integration tests" do
    test "family tree reasoning workflow", %{agent: agent} do
      # Build family tree
      assert {:ok, _, state} =
               ReasoningAgent.handle_task(
                 %{
                   type: :assert_knowledge,
                   data: %{
                     "clauses" => [
                       %{"type" => "fact", "content" => "parent(tom, bob)"},
                       %{"type" => "fact", "content" => "parent(tom, ann)"},
                       %{"type" => "fact", "content" => "parent(bob, pat)"},
                       %{"type" => "fact", "content" => "male(tom)"},
                       %{"type" => "fact", "content" => "male(bob)"},
                       %{"type" => "fact", "content" => "female(ann)"},
                       %{
                         "type" => "rule",
                         "content" => "grandparent(?X, ?Z) :- parent(?X, ?Y), parent(?Y, ?Z)"
                       },
                       %{
                         "type" => "rule",
                         "content" => "sibling(?X, ?Y) :- parent(?P, ?X), parent(?P, ?Y)"
                       }
                     ]
                   }
                 },
                 get_agent_state(agent)
               )

      # Test parent query
      assert {:ok, parent_result, state} =
               ReasoningAgent.handle_task(
                 %{type: :execute_query, data: %{"goal" => "parent(tom, ?X)"}},
                 state
               )

      assert parent_result.count == 2

      # Test grandparent query
      assert {:ok, grandparent_result, state} =
               ReasoningAgent.handle_task(
                 %{type: :execute_query, data: %{"goal" => "grandparent(tom, ?X)"}},
                 state
               )

      assert grandparent_result.count >= 1

      # Test sibling query
      assert {:ok, sibling_result, _state} =
               ReasoningAgent.handle_task(
                 %{type: :execute_query, data: %{"goal" => "sibling(?X, ?Y)"}},
                 state
               )

      assert sibling_result.count >= 2
    end
  end

  describe "error handling" do
    test "handles unknown task type gracefully", %{agent: agent} do
      task = %{type: :unknown_task, data: %{}}

      assert {:error, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.status == "error"
      assert result.reason =~ "Unknown task type"
    end

    test "handles empty clause list gracefully", %{agent: agent} do
      task = %{
        type: :assert_knowledge,
        data: %{"clauses" => []}
      }

      assert {:ok, result, _state} = ReasoningAgent.handle_task(task, get_agent_state(agent))
      assert result.clauses_added == 0
    end
  end

  ## Helper Functions

  defp get_agent_state(agent_pid) do
    # For testing, we need to get the actual state
    # In production, this would be handled by GenServer
    {:ok, state} = GenServer.call(agent_pid, :get_state, 5_000)
    state
  end
end
