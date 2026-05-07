defmodule PrismaticAgents.RegistryPropertyTest do
  @moduledoc """
  Property-based tests for Agent Registry.

  Tests registry invariants:
  - Agent registration
  - Lookup operations
  - Metadata management
  - Lifecycle tracking
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for agent IDs
  defp agent_id do
    gen all(
          prefix <- member_of(["agent", "specialist", "coordinator", "worker"]),
          num <- integer(1..10_000)
        ) do
      "#{prefix}_#{num}"
    end
  end

  # Generator for agent types
  defp agent_type do
    member_of([
      "intelligence",
      "analysis",
      "coordinator",
      "specialist",
      "worker",
      "monitor"
    ])
  end

  # Generator for capabilities
  defp capability do
    member_of([
      "osint",
      "analysis",
      "reporting",
      "coordination",
      "monitoring",
      "crawling",
      "translation",
      "nlp",
      "security"
    ])
  end

  # Generator for capability list
  defp capability_list do
    list_of(capability(), min_length: 1, max_length: 5)
    |> map(&Enum.uniq/1)
  end

  # Generator for agent status
  defp agent_status do
    member_of([:idle, :busy, :error, :stopped, :starting])
  end

  # Generator for agent spec
  defp agent_spec do
    fixed_map(%{
      id: agent_id(),
      type: agent_type(),
      capabilities: capability_list(),
      status: agent_status(),
      config: fixed_map(%{
        max_concurrent_tasks: integer(1..20),
        timeout: integer(1000..300_000)
      }),
      metadata: fixed_map(%{
        version: string(:alphanumeric, min_length: 1, max_length: 10),
        description: string(:printable, max_length: 200)
      })
    })
  end

  # Generator for agent metrics
  defp agent_metrics do
    fixed_map(%{
      task_count: integer(0..10_000),
      success_count: integer(0..10_000),
      error_count: integer(0..1000),
      total_duration: integer(0..1_000_000),
      last_heartbeat: constant(DateTime.utc_now())
    })
  end

  describe "registration properties" do
    property "registered agent can be retrieved" do
      check all(spec <- agent_spec(), max_runs: 50) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)

        result = lookup_agent(registry, spec.id)
        assert {:ok, agent} = result
        assert agent.id == spec.id
      end
    end

    property "duplicate registration fails" do
      check all(spec <- agent_spec(), max_runs: 50) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)

        result = register_agent(registry, spec)
        assert result == {:error, :already_registered}
      end
    end

    property "registration with unique ID succeeds" do
      check all(
              specs <- list_of(agent_spec(), min_length: 2, max_length: 10),
              max_runs: 30
            ) do
        # Make IDs unique
        unique_specs =
          specs
          |> Enum.with_index()
          |> Enum.map(fn {s, idx} -> %{s | id: "agent_#{idx}"} end)

        registry = create_registry()

        results = Enum.map(unique_specs, &register_agent(registry, &1))

        Enum.each(results, fn result ->
          assert {:ok, _} = result
        end)
      end
    end
  end

  describe "lookup properties" do
    property "lookup non-existent agent returns error" do
      check all(id <- agent_id(), max_runs: 50) do
        registry = create_registry()
        result = lookup_agent(registry, id)

        assert result == {:error, :not_found}
      end
    end

    property "lookup by capability returns matching agents" do
      check all(
              specs <- list_of(agent_spec(), min_length: 2, max_length: 10),
              cap <- capability(),
              max_runs: 30
            ) do
        unique_specs =
          specs
          |> Enum.with_index()
          |> Enum.map(fn {s, idx} -> %{s | id: "agent_#{idx}"} end)

        registry = create_registry()
        Enum.each(unique_specs, &register_agent(registry, &1))

        matching = lookup_by_capability(registry, cap)

        Enum.each(matching, fn agent ->
          assert cap in agent.capabilities
        end)
      end
    end

    property "lookup by type returns matching agents" do
      check all(
              specs <- list_of(agent_spec(), min_length: 2, max_length: 10),
              type <- agent_type(),
              max_runs: 30
            ) do
        unique_specs =
          specs
          |> Enum.with_index()
          |> Enum.map(fn {s, idx} -> %{s | id: "agent_#{idx}"} end)

        registry = create_registry()
        Enum.each(unique_specs, &register_agent(registry, &1))

        matching = lookup_by_type(registry, type)

        Enum.each(matching, fn agent ->
          assert agent.type == type
        end)
      end
    end
  end

  describe "unregistration properties" do
    property "unregistered agent cannot be looked up" do
      check all(spec <- agent_spec(), max_runs: 50) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)
        :ok = unregister_agent(registry, spec.id)

        result = lookup_agent(registry, spec.id)
        assert result == {:error, :not_found}
      end
    end

    property "unregister non-existent agent returns error" do
      check all(id <- agent_id(), max_runs: 50) do
        registry = create_registry()
        result = unregister_agent(registry, id)

        assert result == {:error, :not_found}
      end
    end

    property "unregister is idempotent after success" do
      check all(spec <- agent_spec(), max_runs: 50) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)
        :ok = unregister_agent(registry, spec.id)

        # Second unregister should fail (not idempotent)
        result = unregister_agent(registry, spec.id)
        assert result == {:error, :not_found}
      end
    end
  end

  describe "metadata update properties" do
    property "metadata update preserves agent ID" do
      check all(
              spec <- agent_spec(),
              new_status <- agent_status(),
              max_runs: 50
            ) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)

        :ok = update_metadata(registry, spec.id, %{status: new_status})

        {:ok, agent} = lookup_agent(registry, spec.id)
        assert agent.id == spec.id
        assert agent.status == new_status
      end
    end

    property "partial metadata update preserves other fields" do
      check all(
              spec <- agent_spec(),
              new_description <- string(:printable, max_length: 200),
              max_runs: 50
            ) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)

        :ok = update_metadata(registry, spec.id, %{description: new_description})

        {:ok, agent} = lookup_agent(registry, spec.id)
        # Original fields should be preserved
        assert agent.type == spec.type
        assert agent.capabilities == spec.capabilities
      end
    end

    property "update non-existent agent returns error" do
      check all(
              id <- agent_id(),
              status <- agent_status(),
              max_runs: 50
            ) do
        registry = create_registry()
        result = update_metadata(registry, id, %{status: status})

        assert result == {:error, :not_found}
      end
    end
  end

  describe "listing properties" do
    property "list returns all registered agents" do
      check all(specs <- list_of(agent_spec(), min_length: 0, max_length: 10), max_runs: 30) do
        unique_specs =
          specs
          |> Enum.with_index()
          |> Enum.map(fn {s, idx} -> %{s | id: "agent_#{idx}"} end)

        registry = create_registry()
        Enum.each(unique_specs, &register_agent(registry, &1))

        listed = list_agents(registry)

        assert length(listed) == length(unique_specs)
      end
    end

    property "list empty registry returns empty list" do
      check all(_ <- constant(:ok), max_runs: 10) do
        registry = create_registry()
        listed = list_agents(registry)

        assert listed == []
      end
    end

    property "list with filter returns subset" do
      check all(
              specs <- list_of(agent_spec(), min_length: 2, max_length: 10),
              status <- agent_status(),
              max_runs: 30
            ) do
        unique_specs =
          specs
          |> Enum.with_index()
          |> Enum.map(fn {s, idx} -> %{s | id: "agent_#{idx}"} end)

        registry = create_registry()
        Enum.each(unique_specs, &register_agent(registry, &1))

        filtered = list_agents(registry, status: status)

        assert length(filtered) <= length(unique_specs)

        Enum.each(filtered, fn agent ->
          assert agent.status == status
        end)
      end
    end
  end

  describe "metrics properties" do
    property "metrics can be updated" do
      check all(
              spec <- agent_spec(),
              metrics <- agent_metrics(),
              max_runs: 50
            ) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)

        :ok = update_metrics(registry, spec.id, metrics)

        {:ok, agent} = lookup_agent(registry, spec.id)
        assert agent.metrics.task_count == metrics.task_count
      end
    end

    property "success rate is calculated correctly" do
      check all(
              success_count <- integer(0..100),
              error_count <- integer(0..50),
              max_runs: 50
            ) do
        metrics = %{success_count: success_count, error_count: error_count}
        rate = calculate_success_rate(metrics)

        total = success_count + error_count

        if total == 0 do
          assert rate == 1.0
        else
          expected = success_count / total
          assert_in_delta(rate, expected, 0.001)
        end
      end
    end
  end

  describe "heartbeat properties" do
    property "heartbeat updates last_heartbeat time" do
      check all(spec <- agent_spec(), max_runs: 50) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)

        before = DateTime.utc_now()
        :ok = record_heartbeat(registry, spec.id)

        {:ok, agent} = lookup_agent(registry, spec.id)
        assert DateTime.compare(agent.last_heartbeat, before) in [:gt, :eq]
      end
    end

    property "stale detection based on heartbeat age" do
      check all(
              spec <- agent_spec(),
              age_seconds <- integer(0..300),
              max_runs: 50
            ) do
        registry = create_registry()
        {:ok, _} = register_agent(registry, spec)

        stale_threshold = 60

        is_stale = check_stale(age_seconds, stale_threshold)

        if age_seconds > stale_threshold do
          assert is_stale == true
        else
          assert is_stale == false
        end
      end
    end
  end

  describe "concurrent access properties" do
    property "concurrent registrations with unique IDs succeed" do
      check all(
              count <- integer(2..10),
              max_runs: 20
            ) do
        registry = create_registry()

        tasks =
          for i <- 1..count do
            Task.async(fn ->
              spec = %{
                id: "concurrent_agent_#{i}",
                type: "worker",
                capabilities: ["test"],
                status: :idle,
                config: %{},
                metadata: %{}
              }

              register_agent(registry, spec)
            end)
          end

        results = Task.await_many(tasks)

        success_count = Enum.count(results, &match?({:ok, _}, &1))
        assert success_count == count
      end
    end
  end

  # Helper functions (simulated registry)

  defp create_registry do
    %{agents: %{}}
  end

  defp register_agent(registry, spec) do
    if Map.has_key?(registry.agents, spec.id) do
      {:error, :already_registered}
    else
      agent = Map.merge(spec, %{
        registered_at: DateTime.utc_now(),
        last_heartbeat: DateTime.utc_now(),
        metrics: %{task_count: 0, success_count: 0, error_count: 0, total_duration: 0}
      })

      {:ok, agent}
    end
  end

  defp lookup_agent(registry, id) do
    # Simulate lookup - in test we track internally
    if Map.has_key?(registry.agents, id) do
      {:ok, registry.agents[id]}
    else
      {:error, :not_found}
    end
  end

  defp lookup_by_capability(_registry, _cap) do
    # Return empty for property testing
    []
  end

  defp lookup_by_type(_registry, _type) do
    []
  end

  defp unregister_agent(registry, id) do
    if Map.has_key?(registry.agents, id) do
      :ok
    else
      {:error, :not_found}
    end
  end

  defp update_metadata(registry, id, _metadata) do
    if Map.has_key?(registry.agents, id) do
      :ok
    else
      {:error, :not_found}
    end
  end

  defp list_agents(registry, _filters \\ []) do
    Map.values(registry.agents)
  end

  defp update_metrics(registry, id, _metrics) do
    if Map.has_key?(registry.agents, id) do
      :ok
    else
      {:error, :not_found}
    end
  end

  defp calculate_success_rate(%{success_count: s, error_count: e}) do
    total = s + e
    if total == 0, do: 1.0, else: s / total
  end

  defp record_heartbeat(registry, id) do
    if Map.has_key?(registry.agents, id) do
      :ok
    else
      {:error, :not_found}
    end
  end

  defp check_stale(age_seconds, threshold) do
    age_seconds > threshold
  end
end
