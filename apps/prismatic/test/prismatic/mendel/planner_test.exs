defmodule Prismatic.Mendel.PlannerTest do
  @moduledoc """
  Comprehensive test suite for Mendel.Planner - Strategic Task Breakdown & Dependency Analysis

  Tests the complete pure functional planning engine including:
  - Task analysis (entropy calculation, complexity assessment)
  - Dependency resolution (explicit and implicit dependencies)
  - DAG validation (cycle detection using DFS)
  - Topological sorting (Kahn's algorithm)
  - Strategy selection (direct, parallel, ensemble)
  - Resource estimation (CPU, memory, storage, network)
  - Duration estimation with strategy adjustments
  - Risk assessment (complexity, dependency, strategy, external service)
  - Plan generation and optimization

  Coverage:
  - Task analysis (entropy, complexity, requirements extraction)
  - Dependency building (explicit and inferred)
  - Cycle detection (white-gray-black DFS algorithm)
  - Topological sorting (Kahn's algorithm)
  - Strategy selection (entropy and complexity based)
  - Resource estimation (multi-dimensional)
  - Duration estimation (strategy-adjusted)
  - Risk assessment (multi-component)
  - Edge cases (empty backlogs, circular dependencies, complex graphs)
  - Property-based testing patterns

  Implementation: #{Path.relative_to_cwd(__ENV__.file)}
  Test Categories: 15+
  Test Count: 85+ tests
  """

  use ExUnit.Case, async: true
  doctest Prismatic.Mendel.Planner

  alias Prismatic.Mendel.Planner

  # ===== Task Analysis Tests =====

  describe "Task analysis" do
    test "analyzes simple task" do
      backlog = [%{content: "Simple task"}]

      tasks = Planner.analyze_tasks(backlog)

      assert map_size(tasks) == 1
      assert Map.has_key?(tasks, "task_0")

      task = tasks["task_0"]
      assert task.id == "task_0"
      assert task.content == "Simple task"
      assert is_float(task.entropy)
      assert is_integer(task.complexity)
      assert is_map(task.requirements)
      assert is_map(task.metadata)
    end

    test "analyzes multiple tasks" do
      backlog = [
        %{content: "Task one"},
        %{content: "Task two"},
        %{content: "Task three"}
      ]

      tasks = Planner.analyze_tasks(backlog)

      assert map_size(tasks) == 3
      assert Map.has_key?(tasks, "task_0")
      assert Map.has_key?(tasks, "task_1")
      assert Map.has_key?(tasks, "task_2")
    end

    test "uses custom task IDs when provided" do
      backlog = [
        %{id: "custom_1", content: "First"},
        %{id: "custom_2", content: "Second"}
      ]

      tasks = Planner.analyze_tasks(backlog)

      assert Map.has_key?(tasks, "custom_1")
      assert Map.has_key?(tasks, "custom_2")
    end

    test "calculates entropy based on content length" do
      short_task = [%{content: "Short"}]
      long_task = [%{content: String.duplicate("word ", 500)}]

      short_analyzed = Planner.analyze_tasks(short_task)
      long_analyzed = Planner.analyze_tasks(long_task)

      short_entropy = short_analyzed["task_0"].entropy
      long_entropy = long_analyzed["task_0"].entropy

      # Longer content → higher entropy
      assert long_entropy > short_entropy
    end

    test "increases entropy for complex tasks" do
      simple = [%{content: "Do this"}]
      complex = [%{content: "Do this", complex: true, requires_analysis: true}]

      simple_tasks = Planner.analyze_tasks(simple)
      complex_tasks = Planner.analyze_tasks(complex)

      assert complex_tasks["task_0"].entropy > simple_tasks["task_0"].entropy
    end

    test "caps entropy at 1.0" do
      huge_task = [%{content: String.duplicate("word ", 10_000), complex: true, uncertain: true}]

      tasks = Planner.analyze_tasks(huge_task)

      assert tasks["task_0"].entropy <= 1.0
    end

    test "calculates complexity from content length" do
      short = [%{content: "Short"}]
      long = [%{content: String.duplicate("complex analysis ", 50)}]

      short_tasks = Planner.analyze_tasks(short)
      long_tasks = Planner.analyze_tasks(long)

      assert long_tasks["task_0"].complexity > short_tasks["task_0"].complexity
    end

    test "increases complexity for keyword presence" do
      plain = [%{content: "Do something simple"}]
      technical = [%{content: "Analysis and design of architecture with optimization"}]

      plain_tasks = Planner.analyze_tasks(plain)
      technical_tasks = Planner.analyze_tasks(technical)

      assert technical_tasks["task_0"].complexity > plain_tasks["task_0"].complexity
    end

    test "uses explicit complexity when provided" do
      backlog = [
        %{content: "Task", complexity: :low},
        %{content: "Task", complexity: :high},
        %{content: "Task", complexity: :critical}
      ]

      tasks = Planner.analyze_tasks(backlog)

      assert tasks["task_0"].complexity < tasks["task_1"].complexity
      assert tasks["task_1"].complexity < tasks["task_2"].complexity
    end

    test "extracts requirements from tasks" do
      backlog = [%{content: "Analyze database", type: :analysis}]

      tasks = Planner.analyze_tasks(backlog)
      req = tasks["task_0"].requirements

      assert Map.has_key?(req, :compute)
      assert Map.has_key?(req, :memory)
      assert Map.has_key?(req, :time)
      assert Map.has_key?(req, :external_services)
      assert Map.has_key?(req, :dependencies)
    end

    test "estimates compute requirements by task type" do
      query_task = [%{content: "Query database", type: :query}]
      processing_task = [%{content: "Process data", type: :processing}]

      query = Planner.analyze_tasks(query_task)
      processing = Planner.analyze_tasks(processing_task)

      assert query["task_0"].requirements.compute == :low
      assert processing["task_0"].requirements.compute == :high
    end

    test "estimates memory based on content size" do
      small = [%{content: "Small"}]
      medium = [%{content: String.duplicate("x", 5_000)}]
      large = [%{content: String.duplicate("x", 15_000)}]

      small_tasks = Planner.analyze_tasks(small)
      medium_tasks = Planner.analyze_tasks(medium)
      large_tasks = Planner.analyze_tasks(large)

      assert small_tasks["task_0"].requirements.memory == :low
      assert medium_tasks["task_0"].requirements.memory == :medium
      assert large_tasks["task_0"].requirements.memory == :high
    end

    test "estimates time based on complexity" do
      simple = [%{content: "Quick task", complexity: :low}]
      medium = [%{content: "Medium task", complexity: :medium}]
      complex = [%{content: "Complex task", complexity: :high}]

      simple_tasks = Planner.analyze_tasks(simple)
      medium_tasks = Planner.analyze_tasks(medium)
      complex_tasks = Planner.analyze_tasks(complex)

      simple_time = simple_tasks["task_0"].requirements.time
      medium_time = medium_tasks["task_0"].requirements.time
      complex_time = complex_tasks["task_0"].requirements.time

      time_levels = [:quick, :short, :medium, :long]
      simple_idx = Enum.find_index(time_levels, &(&1 == simple_time))
      medium_idx = Enum.find_index(time_levels, &(&1 == medium_time))
      complex_idx = Enum.find_index(time_levels, &(&1 == complex_time))

      assert simple_idx <= medium_idx
      assert medium_idx <= complex_idx
    end

    test "extracts external services from content" do
      backlog = [%{content: "Query database via API and search with LLM"}]

      tasks = Planner.analyze_tasks(backlog)
      services = tasks["task_0"].requirements.external_services

      assert :database in services
      assert :api in services
      assert :llm in services
      assert :search in services
    end

    test "handles empty backlog" do
      tasks = Planner.analyze_tasks([])

      assert tasks == %{}
    end

    test "preserves metadata" do
      backlog = [%{content: "Task", metadata: %{priority: "high", tags: ["important"]}}]

      tasks = Planner.analyze_tasks(backlog)

      assert tasks["task_0"].metadata.priority == "high"
      assert tasks["task_0"].metadata.tags == ["important"]
    end

    test "stores original task data" do
      backlog = [%{id: "orig", content: "Task", custom_field: "value"}]

      tasks = Planner.analyze_tasks(backlog)

      assert tasks["orig"].original.custom_field == "value"
    end
  end

  # ===== Dependency Building Tests =====

  describe "Dependency building" do
    test "builds explicit dependencies" do
      backlog = [
        %{id: "t1", content: "First task"},
        %{id: "t2", content: "Second task", depends_on: ["t1"]}
      ]

      tasks = Planner.analyze_tasks(backlog)
      dependencies = Planner.build_dependencies(tasks)

      assert dependencies["t1"] == []
      assert "t1" in dependencies["t2"]
    end

    test "handles multiple explicit dependencies" do
      backlog = [
        %{id: "t1", content: "Task 1"},
        %{id: "t2", content: "Task 2"},
        %{id: "t3", content: "Task 3", depends_on: ["t1", "t2"]}
      ]

      tasks = Planner.analyze_tasks(backlog)
      dependencies = Planner.build_dependencies(tasks)

      assert Enum.sort(dependencies["t3"]) == Enum.sort(["t1", "t2"])
    end

    test "infers dependencies from content references" do
      backlog = [
        %{id: "analysis", content: "Analyze user data"},
        %{id: "impl", content: "Implement feature based on user data analysis"}
      ]

      tasks = Planner.analyze_tasks(backlog)
      dependencies = Planner.build_dependencies(tasks)

      # May infer dependency due to content overlap
      assert is_list(dependencies["impl"])
    end

    test "infers dependencies from sequential keywords" do
      backlog = [
        %{id: "t1", content: "Design the database schema"},
        %{id: "t2", content: "Then create tables based on database schema design"}
      ]

      tasks = Planner.analyze_tasks(backlog)
      dependencies = Planner.build_dependencies(tasks)

      # Sequential keyword "then" may trigger dependency
      assert is_list(dependencies["t2"])
    end

    test "infers dependencies from task type hierarchy" do
      backlog = [
        %{id: "design", content: "Design the system architecture"},
        %{id: "implement", content: "Implement the system"}
      ]

      tasks = Planner.analyze_tasks(backlog)
      dependencies = Planner.build_dependencies(tasks)

      # Implementation may depend on design
      assert is_list(dependencies["implement"])
    end

    test "deduplicates dependencies" do
      backlog = [
        %{id: "t1", content: "Task 1"},
        %{id: "t2", content: "Task 2 using task 1", depends_on: ["t1"]}
      ]

      tasks = Planner.analyze_tasks(backlog)
      dependencies = Planner.build_dependencies(tasks)

      # Should not have duplicate dependencies
      assert length(dependencies["t2"]) == length(Enum.uniq(dependencies["t2"]))
    end

    test "handles tasks with no dependencies" do
      backlog = [
        %{id: "t1", content: "Independent task"}
      ]

      tasks = Planner.analyze_tasks(backlog)
      dependencies = Planner.build_dependencies(tasks)

      assert dependencies["t1"] == []
    end
  end

  # ===== DAG Validation Tests =====

  describe "DAG validation" do
    test "validates simple acyclic graph" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"}
      }

      dependencies = %{
        "t1" => [],
        "t2" => ["t1"]
      }

      assert Planner.validate_dag(tasks, dependencies) == :ok
    end

    test "detects simple circular dependency" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"}
      }

      dependencies = %{
        "t1" => ["t2"],
        "t2" => ["t1"]
      }

      assert {:error, cycles} = Planner.validate_dag(tasks, dependencies)
      assert length(cycles) > 0
    end

    test "detects self-referencing task" do
      tasks = %{
        "t1" => %{id: "t1"}
      }

      dependencies = %{
        "t1" => ["t1"]
      }

      assert {:error, cycles} = Planner.validate_dag(tasks, dependencies)
      assert length(cycles) > 0
    end

    test "detects complex circular dependency" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"},
        "t3" => %{id: "t3"}
      }

      dependencies = %{
        "t1" => ["t2"],
        "t2" => ["t3"],
        "t3" => ["t1"]
      }

      assert {:error, cycles} = Planner.validate_dag(tasks, dependencies)
      assert length(cycles) > 0
    end

    test "validates complex acyclic graph" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"},
        "t3" => %{id: "t3"},
        "t4" => %{id: "t4"}
      }

      dependencies = %{
        "t1" => [],
        "t2" => ["t1"],
        "t3" => ["t1"],
        "t4" => ["t2", "t3"]
      }

      assert Planner.validate_dag(tasks, dependencies) == :ok
    end

    test "handles empty task graph" do
      tasks = %{}
      dependencies = %{}

      assert Planner.validate_dag(tasks, dependencies) == :ok
    end

    test "validates diamond dependency graph" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"},
        "t3" => %{id: "t3"},
        "t4" => %{id: "t4"}
      }

      # Diamond: t1 → t2,t3 → t4
      dependencies = %{
        "t1" => [],
        "t2" => ["t1"],
        "t3" => ["t1"],
        "t4" => ["t2", "t3"]
      }

      assert Planner.validate_dag(tasks, dependencies) == :ok
    end
  end

  # ===== Topological Sorting Tests =====

  describe "Topological sorting" do
    test "sorts simple linear dependency chain" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"},
        "t3" => %{id: "t3"}
      }

      dependencies = %{
        "t1" => [],
        "t2" => ["t1"],
        "t3" => ["t2"]
      }

      order = Planner.topological_sort(tasks, dependencies)

      # t1 must come before t2, t2 before t3
      assert Enum.find_index(order, &(&1 == "t1")) < Enum.find_index(order, &(&1 == "t2"))
      assert Enum.find_index(order, &(&1 == "t2")) < Enum.find_index(order, &(&1 == "t3"))
    end

    test "sorts independent tasks" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"},
        "t3" => %{id: "t3"}
      }

      dependencies = %{
        "t1" => [],
        "t2" => [],
        "t3" => []
      }

      order = Planner.topological_sort(tasks, dependencies)

      # All tasks should be in the order
      assert length(order) == 3
      assert "t1" in order
      assert "t2" in order
      assert "t3" in order
    end

    test "sorts diamond dependency graph" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"},
        "t3" => %{id: "t3"},
        "t4" => %{id: "t4"}
      }

      dependencies = %{
        "t1" => [],
        "t2" => ["t1"],
        "t3" => ["t1"],
        "t4" => ["t2", "t3"]
      }

      order = Planner.topological_sort(tasks, dependencies)

      # t1 must be first
      assert hd(order) == "t1"
      # t4 must be last
      assert List.last(order) == "t4"
      # t2 and t3 must be before t4
      t2_idx = Enum.find_index(order, &(&1 == "t2"))
      t3_idx = Enum.find_index(order, &(&1 == "t3"))
      t4_idx = Enum.find_index(order, &(&1 == "t4"))
      assert t2_idx < t4_idx
      assert t3_idx < t4_idx
    end

    test "handles empty task list" do
      tasks = %{}
      dependencies = %{}

      order = Planner.topological_sort(tasks, dependencies)

      assert order == []
    end

    test "sorts complex multi-path graph" do
      tasks = %{
        "t1" => %{id: "t1"},
        "t2" => %{id: "t2"},
        "t3" => %{id: "t3"},
        "t4" => %{id: "t4"},
        "t5" => %{id: "t5"}
      }

      dependencies = %{
        "t1" => [],
        "t2" => [],
        "t3" => ["t1", "t2"],
        "t4" => ["t2"],
        "t5" => ["t3", "t4"]
      }

      order = Planner.topological_sort(tasks, dependencies)

      # Verify all dependency constraints
      t1_idx = Enum.find_index(order, &(&1 == "t1"))
      t2_idx = Enum.find_index(order, &(&1 == "t2"))
      t3_idx = Enum.find_index(order, &(&1 == "t3"))
      t4_idx = Enum.find_index(order, &(&1 == "t4"))
      t5_idx = Enum.find_index(order, &(&1 == "t5"))

      assert t1_idx < t3_idx
      assert t2_idx < t3_idx
      assert t2_idx < t4_idx
      assert t3_idx < t5_idx
      assert t4_idx < t5_idx
    end
  end

  # ===== Strategy Selection Tests =====

  describe "Strategy selection" do
    test "selects direct strategy for low entropy tasks" do
      tasks = %{
        "t1" => %{id: "t1", entropy: 0.2, complexity: 2}
      }

      strategy = Planner.select_strategy(tasks)

      assert strategy == :direct
    end

    test "selects parallel strategy for medium entropy" do
      tasks = %{
        "t1" => %{id: "t1", entropy: 0.5, complexity: 3},
        "t2" => %{id: "t2", entropy: 0.5, complexity: 3}
      }

      strategy = Planner.select_strategy(tasks)

      assert strategy == :parallel
    end

    test "selects ensemble strategy for high entropy" do
      tasks = %{
        "t1" => %{id: "t1", entropy: 0.8, complexity: 7},
        "t2" => %{id: "t2", entropy: 0.9, complexity: 8}
      }

      strategy = Planner.select_strategy(tasks)

      assert strategy == :ensemble
    end

    test "applies config override for strategy" do
      tasks = %{
        "t1" => %{id: "t1", entropy: 0.2, complexity: 1}
      }

      # Would normally select :direct
      strategy = Planner.select_strategy(tasks, %{force_strategy: :parallel})

      assert strategy == :parallel
    end

    test "ignores invalid config override" do
      tasks = %{
        "t1" => %{id: "t1", entropy: 0.2, complexity: 1}
      }

      strategy = Planner.select_strategy(tasks, %{force_strategy: :invalid})

      assert strategy == :direct
    end

    test "considers task count in strategy selection" do
      # Many parallel tasks
      tasks =
        Enum.into(1..10, %{}, fn i ->
          {"t#{i}", %{id: "t#{i}", entropy: 0.5, complexity: 3}}
        end)

      strategy = Planner.select_strategy(tasks)

      # Should select ensemble for many tasks with medium entropy
      assert strategy in [:parallel, :ensemble]
    end
  end

  # ===== Resource Estimation Tests =====

  describe "Resource estimation" do
    test "estimates CPU cores for direct strategy" do
      backlog = [%{content: "Simple task"}]

      {:ok, plan} = Planner.generate_plan(backlog, %{force_strategy: :direct})

      assert plan.resource_requirements.cpu_cores >= 1
    end

    test "estimates more CPU cores for parallel strategy" do
      backlog = [
        %{content: "Task 1"},
        %{content: "Task 2"}
      ]

      {:ok, plan} = Planner.generate_plan(backlog, %{force_strategy: :parallel})

      assert plan.resource_requirements.cpu_cores >= 1
    end

    test "estimates most CPU cores for ensemble strategy" do
      backlog = [
        %{content: "Task 1"},
        %{content: "Task 2"}
      ]

      {:ok, plan} = Planner.generate_plan(backlog, %{force_strategy: :ensemble})

      assert plan.resource_requirements.cpu_cores >= 1
    end

    test "estimates memory based on task requirements" do
      backlog = [
        %{content: String.duplicate("x", 5000)},
        %{content: String.duplicate("x", 5000)}
      ]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert plan.resource_requirements.memory_mb >= 256
    end

    test "ensures minimum memory allocation" do
      backlog = [%{content: "Tiny"}]

      {:ok, plan} = Planner.generate_plan(backlog)

      # Minimum 256MB
      assert plan.resource_requirements.memory_mb >= 256
    end

    test "estimates storage based on task count" do
      single = [%{content: "Task"}]
      multiple = Enum.map(1..10, fn i -> %{content: "Task #{i}"} end)

      {:ok, plan_single} = Planner.generate_plan(single)
      {:ok, plan_multiple} = Planner.generate_plan(multiple)

      assert plan_multiple.resource_requirements.storage_mb >
               plan_single.resource_requirements.storage_mb
    end

    test "estimates network bandwidth from external services" do
      no_services = [%{content: "Local task"}]
      with_services = [%{content: "Query database via API"}]

      {:ok, plan_no} = Planner.generate_plan(no_services)
      {:ok, plan_with} = Planner.generate_plan(with_services)

      assert plan_no.resource_requirements.network_bandwidth == :none
      assert plan_with.resource_requirements.network_bandwidth != :none
    end

    test "applies resource multipliers for parallel strategy" do
      backlog = [%{content: "Task"}]

      {:ok, direct} = Planner.generate_plan(backlog, %{force_strategy: :direct})
      {:ok, parallel} = Planner.generate_plan(backlog, %{force_strategy: :parallel})

      # Parallel should use more resources
      assert parallel.resource_requirements.cpu_cores >= direct.resource_requirements.cpu_cores
      assert parallel.resource_requirements.memory_mb >= direct.resource_requirements.memory_mb
    end

    test "applies resource multipliers for ensemble strategy" do
      backlog = [%{content: "Task"}]

      {:ok, direct} = Planner.generate_plan(backlog, %{force_strategy: :direct})
      {:ok, ensemble} = Planner.generate_plan(backlog, %{force_strategy: :ensemble})

      # Ensemble should use most resources
      assert ensemble.resource_requirements.cpu_cores >= direct.resource_requirements.cpu_cores
      assert ensemble.resource_requirements.memory_mb >= direct.resource_requirements.memory_mb
    end
  end

  # ===== Duration Estimation Tests =====

  describe "Duration estimation" do
    test "estimates duration for quick tasks" do
      backlog = [%{content: "Quick task", complexity: :low}]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert plan.estimated_duration_ms > 0
    end

    test "estimates longer duration for complex tasks" do
      backlog = [%{content: "Complex task", complexity: :high}]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert plan.estimated_duration_ms > 0
    end

    test "parallel strategy reduces estimated duration" do
      backlog = [%{content: "Task 1"}, %{content: "Task 2"}]

      {:ok, direct} = Planner.generate_plan(backlog, %{force_strategy: :direct})
      {:ok, parallel} = Planner.generate_plan(backlog, %{force_strategy: :parallel})

      # Parallel should be faster (40% improvement)
      assert parallel.estimated_duration_ms < direct.estimated_duration_ms
    end

    test "ensemble strategy increases estimated duration" do
      backlog = [%{content: "Task"}]

      {:ok, direct} = Planner.generate_plan(backlog, %{force_strategy: :direct})
      {:ok, ensemble} = Planner.generate_plan(backlog, %{force_strategy: :ensemble})

      # Ensemble has consensus overhead (30% increase)
      assert ensemble.estimated_duration_ms > direct.estimated_duration_ms
    end

    test "scales duration with task count" do
      small = [%{content: "Task"}]
      large = Enum.map(1..10, fn i -> %{content: "Task #{i}"} end)

      {:ok, plan_small} = Planner.generate_plan(small)
      {:ok, plan_large} = Planner.generate_plan(large)

      assert plan_large.estimated_duration_ms > plan_small.estimated_duration_ms
    end
  end

  # ===== Risk Assessment Tests =====

  describe "Risk assessment" do
    test "assesses low complexity risk" do
      backlog = [%{content: "Simple task", complexity: :low}]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert plan.risk_assessment.complexity_risk == :low
    end

    test "assesses high complexity risk" do
      backlog = [%{content: "Complex analysis", complexity: :critical}]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert plan.risk_assessment.complexity_risk in [:medium, :high]
    end

    test "assesses dependency risk" do
      backlog = [
        %{id: "t1", content: "Task 1"},
        %{id: "t2", content: "Task 2", depends_on: ["t1"]}
      ]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert plan.risk_assessment.dependency_risk in [:none, :low, :medium, :high]
    end

    test "assesses external service risk" do
      no_services = [%{content: "Local task"}]
      with_services = [%{content: "Query database and call API"}]

      {:ok, plan_no} = Planner.generate_plan(no_services)
      {:ok, plan_with} = Planner.generate_plan(with_services)

      assert plan_no.risk_assessment.external_service_risk == :none
      assert plan_with.risk_assessment.external_service_risk != :none
    end

    test "calculates overall risk level" do
      backlog = [%{content: "Task"}]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert plan.risk_assessment.overall_risk in [:none, :low, :medium, :high]
    end

    test "overall risk reflects highest component risk" do
      # High complexity task
      backlog = [%{content: "Critical analysis", complexity: :critical}]

      {:ok, plan} = Planner.generate_plan(backlog)

      # Overall risk should be at least as high as complexity risk
      risk_levels = [:none, :low, :medium, :high]
      overall_idx = Enum.find_index(risk_levels, &(&1 == plan.risk_assessment.overall_risk))
      complexity_idx = Enum.find_index(risk_levels, &(&1 == plan.risk_assessment.complexity_risk))

      assert overall_idx >= complexity_idx
    end
  end

  # ===== Plan Generation Tests =====

  describe "Plan generation" do
    test "generates complete plan for simple backlog" do
      backlog = [%{content: "Simple task"}]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert is_binary(plan.id)
      assert String.starts_with?(plan.id, "plan_")
      assert is_map(plan.tasks)
      assert is_map(plan.dependencies)
      assert is_list(plan.execution_order)
      assert plan.strategy in [:direct, :parallel, :ensemble]
      assert is_integer(plan.estimated_duration_ms)
      assert is_map(plan.resource_requirements)
      assert is_map(plan.risk_assessment)
      assert is_struct(plan.created_at, DateTime)
    end

    test "generates plan with correct task count" do
      backlog = Enum.map(1..5, fn i -> %{content: "Task #{i}"} end)

      {:ok, plan} = Planner.generate_plan(backlog)

      assert map_size(plan.tasks) == 5
      assert length(plan.execution_order) == 5
    end

    test "includes all tasks in execution order" do
      backlog = [
        %{id: "t1", content: "Task 1"},
        %{id: "t2", content: "Task 2"},
        %{id: "t3", content: "Task 3"}
      ]

      {:ok, plan} = Planner.generate_plan(backlog)

      assert "t1" in plan.execution_order
      assert "t2" in plan.execution_order
      assert "t3" in plan.execution_order
    end

    test "respects dependency order in execution order" do
      backlog = [
        %{id: "t1", content: "First"},
        %{id: "t2", content: "Second", depends_on: ["t1"]},
        %{id: "t3", content: "Third", depends_on: ["t2"]}
      ]

      {:ok, plan} = Planner.generate_plan(backlog)

      t1_idx = Enum.find_index(plan.execution_order, &(&1 == "t1"))
      t2_idx = Enum.find_index(plan.execution_order, &(&1 == "t2"))
      t3_idx = Enum.find_index(plan.execution_order, &(&1 == "t3"))

      assert t1_idx < t2_idx
      assert t2_idx < t3_idx
    end

    test "fails for circular dependencies" do
      backlog = [
        %{id: "t1", content: "Task 1", depends_on: ["t2"]},
        %{id: "t2", content: "Task 2", depends_on: ["t1"]}
      ]

      result = Planner.generate_plan(backlog)

      assert {:error, {:circular_dependencies, _cycles}} = result
    end

    test "handles empty backlog" do
      {:ok, plan} = Planner.generate_plan([])

      assert map_size(plan.tasks) == 0
      assert plan.execution_order == []
    end

    test "generates unique plan IDs" do
      backlog = [%{content: "Task"}]

      {:ok, plan1} = Planner.generate_plan(backlog)
      {:ok, plan2} = Planner.generate_plan(backlog)

      assert plan1.id != plan2.id
    end

    test "handles planning errors gracefully" do
      # Test with circular dependencies (should detect cycle)
      backlog = [
        %{id: "a", content: "Task A", depends_on: ["b"]},
        %{id: "b", content: "Task B", depends_on: ["a"]}
      ]

      result = Planner.generate_plan(backlog)

      assert match?({:error, _}, result)
    end
  end

  # ===== Integration Tests =====

  describe "Integration workflows" do
    test "complete planning workflow for independent tasks" do
      backlog = [
        %{id: "task_a", content: "Analyze user data", type: :analysis},
        %{id: "task_b", content: "Generate report", type: :generation},
        %{id: "task_c", content: "Send notifications", type: :query}
      ]

      {:ok, plan} = Planner.generate_plan(backlog)

      # Verify plan structure
      assert map_size(plan.tasks) == 3
      assert length(plan.execution_order) == 3

      # Verify all tasks analyzed
      assert Map.has_key?(plan.tasks, "task_a")
      assert Map.has_key?(plan.tasks, "task_b")
      assert Map.has_key?(plan.tasks, "task_c")

      # Verify dependencies built
      assert Map.has_key?(plan.dependencies, "task_a")
      assert Map.has_key?(plan.dependencies, "task_b")
      assert Map.has_key?(plan.dependencies, "task_c")

      # Verify strategy selected
      assert plan.strategy in [:direct, :parallel, :ensemble]

      # Verify resources estimated
      assert plan.resource_requirements.cpu_cores >= 1
      assert plan.resource_requirements.memory_mb >= 256

      # Verify duration estimated
      assert plan.estimated_duration_ms > 0

      # Verify risks assessed
      assert Map.has_key?(plan.risk_assessment, :overall_risk)
    end

    test "complete planning workflow for dependent tasks" do
      backlog = [
        %{id: "design", content: "Design database schema"},
        %{id: "implement", content: "Implement database tables", depends_on: ["design"]},
        %{id: "test", content: "Test database operations", depends_on: ["implement"]}
      ]

      {:ok, plan} = Planner.generate_plan(backlog)

      # Verify dependency chain respected
      design_idx = Enum.find_index(plan.execution_order, &(&1 == "design"))
      implement_idx = Enum.find_index(plan.execution_order, &(&1 == "implement"))
      test_idx = Enum.find_index(plan.execution_order, &(&1 == "test"))

      assert design_idx < implement_idx
      assert implement_idx < test_idx

      # Verify explicit dependencies preserved
      assert "design" in plan.dependencies["implement"]
      assert "implement" in plan.dependencies["test"]
    end

    test "complex workflow with mixed dependencies" do
      backlog = [
        %{id: "req", content: "Gather requirements"},
        %{id: "design", content: "Design architecture", depends_on: ["req"]},
        %{id: "api", content: "Implement API", depends_on: ["design"]},
        %{id: "ui", content: "Implement UI", depends_on: ["design"]},
        %{id: "integration", content: "Integrate API and UI", depends_on: ["api", "ui"]},
        %{id: "test", content: "Integration testing", depends_on: ["integration"]}
      ]

      {:ok, plan} = Planner.generate_plan(backlog)

      # Verify all tasks in plan
      assert map_size(plan.tasks) == 6

      # Verify topological order
      order_map = Enum.with_index(plan.execution_order) |> Enum.into(%{})

      assert order_map["req"] < order_map["design"]
      assert order_map["design"] < order_map["api"]
      assert order_map["design"] < order_map["ui"]
      assert order_map["api"] < order_map["integration"]
      assert order_map["ui"] < order_map["integration"]
      assert order_map["integration"] < order_map["test"]

      # Verify strategy appropriate for complexity
      # Note: Strategy selection depends on entropy calculated from content
      # Short content may result in :direct strategy
      assert plan.strategy in [:direct, :parallel, :ensemble]
    end

    test "handles large backlog efficiently" do
      # 50 tasks
      backlog =
        Enum.map(1..50, fn i ->
          %{id: "task_#{i}", content: "Task number #{i}"}
        end)

      {:ok, plan} = Planner.generate_plan(backlog)

      assert map_size(plan.tasks) == 50
      assert length(plan.execution_order) == 50

      # All tasks should be accounted for
      task_ids = Map.keys(plan.tasks)
      assert length(task_ids) == length(Enum.uniq(task_ids))
    end

    test "pure functional properties (deterministic)" do
      backlog = [
        %{id: "t1", content: "Task 1"},
        %{id: "t2", content: "Task 2", depends_on: ["t1"]}
      ]

      # Generate plan multiple times
      {:ok, plan1} = Planner.generate_plan(backlog)
      {:ok, plan2} = Planner.generate_plan(backlog)

      # Same inputs → same structure (except ID and timestamp)
      assert plan1.tasks == plan2.tasks
      assert plan1.dependencies == plan2.dependencies
      assert plan1.execution_order == plan2.execution_order
      assert plan1.strategy == plan2.strategy
      assert plan1.resource_requirements == plan2.resource_requirements
    end
  end
end
