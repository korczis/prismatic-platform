defmodule Prismatic.Orchestration.WorkflowIntegrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Workflow.DSL
  alias Prismatic.Orchestration.Workflow.Validator

  @moduletag :integration

  describe "end-to-end workflow DSL" do
    test "parses and validates complete OSINT workflow" do
      yaml = """
      name: osint_investigation
      version: "1.0.0"
      description: "Complete OSINT investigation"
      timeout_ms: 300000
      jobs:
        - id: dns_lookup
          agent: osint-dns-specialist
          inputs:
            domain: "{{ workflow.params.target }}"
          timeout_ms: 30000
        - id: whois_query
          agent: osint-whois-specialist
          inputs:
            domain: "{{ workflow.params.target }}"
          timeout_ms: 30000
        - id: risk_assessment
          agent: risk-intelligence-commander
          depends_on: [dns_lookup, whois_query]
          inputs:
            dns_data: "{{ jobs.dns_lookup.output }}"
            whois_data: "{{ jobs.whois_query.output }}"
          timeout_ms: 30000
      parallel:
        - group: osint_collection
          jobs: [dns_lookup, whois_query]
          strategy: wait_all
      error_handling:
        strategy: continue_on_error
        max_failures: 2
      """

      # Parse workflow
      assert {:ok, workflow} = DSL.parse_yaml(yaml)

      # Validate workflow
      assert :ok = DSL.validate(workflow)

      # Extract execution order
      assert {:ok, order} = DSL.resolve_execution_order(workflow)
      assert length(order) == 3
      assert "risk_assessment" == List.last(order)

      # Estimate execution time
      assert {:ok, estimated_ms} = Validator.estimate_execution_time(workflow)
      # Should account for parallel execution
      # Less than sum of all jobs
      assert estimated_ms < 90_000
      # At least max of parallel jobs + risk_assessment
      assert estimated_ms >= 60_000
    end

    test "detects and reports circular dependencies" do
      yaml = """
      name: bad_workflow
      version: "1.0.0"
      jobs:
        - id: job_a
          agent: agent-a
          inputs: {}
          depends_on: [job_b]
        - id: job_b
          agent: agent-b
          inputs: {}
          depends_on: [job_a]
      """

      assert {:ok, workflow} = DSL.parse_yaml(yaml)
      assert {:error, errors} = DSL.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "Circular dependency"))
    end

    test "interpolates workflow parameters correctly" do
      workflow_params = %{
        "target" => "example.com",
        "email" => "test@example.com"
      }

      job_outputs = %{
        "dns_lookup" => %{
          output: %{"ip" => "192.168.1.1"},
          status: "completed"
        }
      }

      inputs = %{
        domain: "{{ workflow.params.target }}",
        email: "{{ workflow.params.email }}",
        dns_data: "{{ jobs.dns_lookup.output }}",
        status: "{{ jobs.dns_lookup.status }}"
      }

      result = DSL.interpolate_inputs(inputs, workflow_params, job_outputs)

      assert result.domain == "example.com"
      assert result.email == "test@example.com"
      assert result.dns_data == %{"ip" => "192.168.1.1"}
      assert result.status == "completed"
    end

    test "parses quality debt cleanup workflow from file" do
      workflow_path = "lib/prismatic/orchestration/workflows/quality_debt_cleanup.yml"

      if File.exists?(workflow_path) do
        assert {:ok, workflow} = DSL.parse_file(workflow_path)
        assert workflow.name == "quality_debt_cleanup"
        assert !Enum.empty?(workflow.jobs)

        # Validate workflow
        assert :ok = DSL.validate(workflow)

        # Should have scanning and elimination parallel groups
        assert length(workflow.parallel) == 2
      else
        # Skip if file not found
        :ok
      end
    end

    test "complex dependency graph topological sort" do
      graph = %{
        "a" => [],
        "b" => ["a"],
        "c" => ["a"],
        "d" => ["b", "c"],
        "e" => ["d"],
        "f" => ["b"],
        "g" => ["f", "e"]
      }

      assert {:ok, sorted} = Validator.topological_sort(graph)

      # Verify dependencies are respected
      a_idx = Enum.find_index(sorted, &(&1 == "a"))
      b_idx = Enum.find_index(sorted, &(&1 == "b"))
      c_idx = Enum.find_index(sorted, &(&1 == "c"))
      d_idx = Enum.find_index(sorted, &(&1 == "d"))
      e_idx = Enum.find_index(sorted, &(&1 == "e"))
      f_idx = Enum.find_index(sorted, &(&1 == "f"))
      g_idx = Enum.find_index(sorted, &(&1 == "g"))

      # Dependencies must come before dependents
      assert a_idx < b_idx
      assert a_idx < c_idx
      assert b_idx < d_idx
      assert c_idx < d_idx
      assert d_idx < e_idx
      assert b_idx < f_idx
      assert f_idx < g_idx
      assert e_idx < g_idx
    end
  end
end
