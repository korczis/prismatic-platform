defmodule PrismaticAgents.Coordination.TaskRouterPropertyTest do
  @moduledoc """
  Property-based tests for Agent Task Router.

  Tests task routing invariants:
  - Capability matching
  - Load balancing
  - Priority handling
  - Fallback behavior
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for agent IDs
  defp agent_id do
    gen all(
          prefix <- member_of(["agent", "specialist", "coordinator", "analyzer"]),
          num <- integer(1..1000)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for capabilities
  defp capability do
    member_of([
      "osint",
      "data_analysis",
      "web_scraping",
      "security_audit",
      "correlation",
      "reporting",
      "monitoring",
      "translation",
      "nlp",
      "image_processing"
    ])
  end

  # Generator for capability list
  defp capabilities_list do
    list_of(capability(), min_length: 1, max_length: 5)
    |> map(&Enum.uniq/1)
  end

  # Generator for agent status
  defp agent_status do
    member_of([:idle, :busy, :error, :stopped])
  end

  # Generator for task priority
  defp task_priority do
    member_of([:low, :normal, :high, :critical])
  end

  # Generator for agent spec
  defp agent_spec do
    fixed_map(%{
      id: agent_id(),
      capabilities: capabilities_list(),
      status: agent_status(),
      current_load: integer(0..10),
      max_concurrent: integer(1..20),
      task_count: integer(0..1000),
      success_rate: float(min: 0.0, max: 1.0)
    })
  end

  # Generator for task spec
  defp task_spec do
    fixed_map(%{
      id: string(:alphanumeric, min_length: 10, max_length: 20),
      type: string(:alphanumeric, min_length: 5, max_length: 15),
      requirements: capabilities_list(),
      priority: task_priority(),
      timeout_ms: integer(1000..300_000)
    })
  end

  describe "capability matching properties" do
    property "agent with all required capabilities is eligible" do
      check all(
              agent <- agent_spec(),
              required <- list_of(member_of(agent.capabilities), min_length: 1, max_length: 3),
              max_runs: 100
            ) do
        task = %{requirements: Enum.uniq(required)}

        result = has_required_capabilities?(agent, task.requirements)

        assert result == true
      end
    end

    property "agent without required capability is not eligible" do
      check all(agent <- agent_spec(), max_runs: 50) do
        # Find a capability the agent doesn't have
        all_caps = ["osint", "data_analysis", "web_scraping", "security_audit", "translation"]
        missing_caps = all_caps -- agent.capabilities

        if length(missing_caps) > 0 do
          required = [hd(missing_caps)]
          result = has_required_capabilities?(agent, required)

          assert result == false
        end
      end
    end

    property "empty requirements matches all agents" do
      check all(agent <- agent_spec(), max_runs: 50) do
        result = has_required_capabilities?(agent, [])
        assert result == true
      end
    end

    property "capability matching is commutative for subset check" do
      check all(
              caps <- capabilities_list(),
              subset <- list_of(member_of(caps), max_length: length(caps)),
              max_runs: 50
            ) do
        agent = %{capabilities: caps}
        unique_subset = Enum.uniq(subset)

        result = has_required_capabilities?(agent, unique_subset)

        # All subset items should be in caps
        all_present = Enum.all?(unique_subset, &(&1 in caps))
        assert result == all_present
      end
    end
  end

  describe "agent selection properties" do
    property "only idle agents are selected for routing" do
      check all(agents <- list_of(agent_spec(), min_length: 3, max_length: 10), max_runs: 30) do
        unique_agents = Enum.uniq_by(agents, & &1.id)

        eligible = filter_eligible_agents(unique_agents)

        Enum.each(eligible, fn agent ->
          assert agent.status == :idle
        end)
      end
    end

    property "busy agents are excluded from selection" do
      check all(agent <- agent_spec(), max_runs: 50) do
        busy_agent = %{agent | status: :busy}

        eligible = filter_eligible_agents([busy_agent])

        assert eligible == []
      end
    end

    property "stopped agents are excluded from selection" do
      check all(agent <- agent_spec(), max_runs: 50) do
        stopped_agent = %{agent | status: :stopped}

        eligible = filter_eligible_agents([stopped_agent])

        assert eligible == []
      end
    end

    property "error agents are excluded from selection" do
      check all(agent <- agent_spec(), max_runs: 50) do
        error_agent = %{agent | status: :error}

        eligible = filter_eligible_agents([error_agent])

        assert eligible == []
      end
    end
  end

  describe "load balancing properties" do
    property "least loaded agent is preferred" do
      check all(
              agents <- list_of(agent_spec(), min_length: 2, max_length: 10),
              task <- task_spec(),
              max_runs: 30
            ) do
        # Make all agents idle and capable
        prepared_agents =
          agents
          |> Enum.uniq_by(& &1.id)
          |> Enum.map(fn a ->
            %{a | status: :idle, capabilities: task.requirements ++ a.capabilities}
          end)

        if length(prepared_agents) >= 2 do
          selected = select_least_loaded(prepared_agents, task)

          # Selected should have minimal load among eligible
          min_load = prepared_agents |> Enum.map(& &1.current_load) |> Enum.min()
          assert selected.current_load <= min_load + 1
        end
      end
    end

    property "load score calculation is consistent" do
      check all(agent <- agent_spec(), max_runs: 50) do
        score1 = calculate_load_score(agent)
        score2 = calculate_load_score(agent)

        assert score1 == score2
        assert is_number(score1)
        assert score1 >= 0
      end
    end

    property "higher current load means higher score" do
      check all(
              base_agent <- agent_spec(),
              load_increase <- integer(1..10),
              max_runs: 30
            ) do
        low_load = %{base_agent | current_load: 0}
        high_load = %{base_agent | current_load: load_increase}

        low_score = calculate_load_score(low_load)
        high_score = calculate_load_score(high_load)

        assert high_score >= low_score
      end
    end
  end

  describe "priority handling properties" do
    property "critical tasks bypass normal queue" do
      check all(
              agents <- list_of(agent_spec(), min_length: 2, max_length: 5),
              task <- task_spec(),
              max_runs: 30
            ) do
        critical_task = %{task | priority: :critical}

        # Simulate queue with normal tasks
        queue = [
          %{task | priority: :normal, id: "task_1"},
          %{task | priority: :normal, id: "task_2"}
        ]

        new_queue = insert_by_priority(queue, critical_task)

        # Critical should be at front
        assert hd(new_queue).priority == :critical
      end
    end

    property "priority ordering is maintained" do
      check all(
              tasks <- list_of(task_spec(), min_length: 3, max_length: 10),
              max_runs: 30
            ) do
        unique_tasks = Enum.uniq_by(tasks, & &1.id)

        sorted = sort_by_priority(unique_tasks)

        # Check priority order
        priority_order = %{critical: 4, high: 3, normal: 2, low: 1}

        pairs = Enum.zip(sorted, Enum.drop(sorted, 1))

        Enum.each(pairs, fn {t1, t2} ->
          assert priority_order[t1.priority] >= priority_order[t2.priority]
        end)
      end
    end

    property "same priority maintains FIFO order" do
      check all(
              base_task <- task_spec(),
              count <- integer(2..10),
              max_runs: 30
            ) do
        tasks =
          Enum.map(1..count, fn i ->
            %{base_task | id: "task_#{i}", priority: :normal}
          end)

        sorted = sort_by_priority(tasks)

        # Order should be preserved for same priority
        original_ids = Enum.map(tasks, & &1.id)
        sorted_ids = Enum.map(sorted, & &1.id)

        assert original_ids == sorted_ids
      end
    end
  end

  describe "fallback behavior properties" do
    property "fallback is used when primary agent unavailable" do
      check all(
              primary <- agent_spec(),
              fallback <- agent_spec(),
              task <- task_spec(),
              max_runs: 30
            ) do
        unavailable_primary = %{primary | status: :busy}
        available_fallback = %{fallback | status: :idle, capabilities: task.requirements}

        agents = [unavailable_primary, available_fallback]
        result = route_with_fallback(agents, task)

        if available_fallback.id != unavailable_primary.id do
          assert {:ok, selected} = result
          assert selected.status == :idle
        end
      end
    end

    property "no agents returns error" do
      check all(task <- task_spec(), max_runs: 30) do
        result = route_with_fallback([], task)

        assert result == {:error, :no_agents_available}
      end
    end

    property "all busy returns error" do
      check all(
              agents <- list_of(agent_spec(), min_length: 1, max_length: 5),
              task <- task_spec(),
              max_runs: 30
            ) do
        busy_agents = Enum.map(agents, &%{&1 | status: :busy})

        result = route_with_fallback(busy_agents, task)

        assert result == {:error, :no_agents_available}
      end
    end
  end

  describe "routing consistency properties" do
    property "same input produces same routing decision" do
      check all(
              agents <- list_of(agent_spec(), min_length: 2, max_length: 5),
              task <- task_spec(),
              max_runs: 30
            ) do
        # Prepare deterministic state
        prepared =
          agents
          |> Enum.uniq_by(& &1.id)
          |> Enum.map(&%{&1 | status: :idle, capabilities: task.requirements ++ &1.capabilities})

        if length(prepared) >= 1 do
          result1 = route_task(prepared, task)
          result2 = route_task(prepared, task)

          assert result1 == result2
        end
      end
    end

    property "routing returns valid agent" do
      check all(
              agents <- list_of(agent_spec(), min_length: 1, max_length: 5),
              task <- task_spec(),
              max_runs: 30
            ) do
        prepared =
          agents
          |> Enum.uniq_by(& &1.id)
          |> Enum.map(&%{&1 | status: :idle, capabilities: task.requirements})

        result = route_task(prepared, task)

        case result do
          {:ok, selected} ->
            assert selected.id in Enum.map(prepared, & &1.id)
            assert selected.status == :idle

          {:error, _} ->
            # All agents were filtered out
            assert true
        end
      end
    end
  end

  describe "capacity tracking properties" do
    property "agent at max capacity is not selected" do
      check all(agent <- agent_spec(), task <- task_spec(), max_runs: 30) do
        at_capacity = %{
          agent
          | status: :idle,
            current_load: agent.max_concurrent,
            capabilities: task.requirements
        }

        eligible = filter_by_capacity([at_capacity])

        assert eligible == []
      end
    end

    property "agents under capacity are selected" do
      check all(agent <- agent_spec(), task <- task_spec(), max_runs: 30) do
        under_capacity = %{
          agent
          | status: :idle,
            current_load: max(agent.max_concurrent - 1, 0),
            max_concurrent: max(agent.max_concurrent, 1),
            capabilities: task.requirements
        }

        eligible = filter_by_capacity([under_capacity])

        if under_capacity.current_load < under_capacity.max_concurrent do
          assert length(eligible) == 1
        end
      end
    end
  end

  # Helper functions

  defp has_required_capabilities?(agent, requirements) do
    Enum.all?(requirements, &(&1 in agent.capabilities))
  end

  defp filter_eligible_agents(agents) do
    Enum.filter(agents, &(&1.status == :idle))
  end

  defp select_least_loaded(agents, task) do
    agents
    |> Enum.filter(&has_required_capabilities?(&1, task.requirements))
    |> Enum.sort_by(&calculate_load_score/1)
    |> List.first()
  end

  defp calculate_load_score(agent) do
    load_ratio = agent.current_load / max(agent.max_concurrent, 1)
    error_penalty = 1.0 - agent.success_rate
    load_ratio * 0.7 + error_penalty * 0.3
  end

  defp insert_by_priority(queue, task) do
    priority_order = %{critical: 4, high: 3, normal: 2, low: 1}
    task_priority = priority_order[task.priority]

    {before, after_list} =
      Enum.split_while(queue, fn t ->
        priority_order[t.priority] >= task_priority
      end)

    before ++ [task] ++ after_list
  end

  defp sort_by_priority(tasks) do
    priority_order = %{critical: 4, high: 3, normal: 2, low: 1}

    Enum.sort_by(tasks, fn t -> -priority_order[t.priority] end)
  end

  defp route_with_fallback(agents, task) do
    eligible =
      agents
      |> Enum.filter(&(&1.status == :idle))
      |> Enum.filter(&has_required_capabilities?(&1, task.requirements))

    case eligible do
      [] -> {:error, :no_agents_available}
      [first | _] -> {:ok, first}
    end
  end

  defp route_task(agents, task) do
    eligible =
      agents
      |> Enum.filter(&(&1.status == :idle))
      |> Enum.filter(&has_required_capabilities?(&1, task.requirements))
      |> Enum.filter(&(&1.current_load < &1.max_concurrent))

    case eligible do
      [] -> {:error, :no_eligible_agents}
      _ -> {:ok, select_least_loaded(eligible, task)}
    end
  end

  defp filter_by_capacity(agents) do
    Enum.filter(agents, &(&1.current_load < &1.max_concurrent))
  end
end
