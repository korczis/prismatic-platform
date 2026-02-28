defmodule Prismatic.Orchestration.Workflow.DSLTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Workflow.DSL

  describe "parse_yaml/1" do
    test "parses valid YAML workflow" do
      yaml = """
      name: test_workflow
      version: "1.0.0"
      description: "Test workflow"
      timeout_ms: 60000
      jobs:
        - id: job_a
          agent: test-agent
          inputs:
            key: value
          depends_on: []
      """

      assert {:ok, workflow} = DSL.parse_yaml(yaml)
      assert workflow.name == "test_workflow"
      assert workflow.version == "1.0.0"
      assert length(workflow.jobs) == 1
      assert hd(workflow.jobs).id == "job_a"
    end

    test "parses workflow with dependencies" do
      yaml = """
      name: test_workflow
      version: "1.0.0"
      jobs:
        - id: job_a
          agent: agent-a
          inputs: {}
          depends_on: []
        - id: job_b
          agent: agent-b
          inputs: {}
          depends_on: [job_a]
      """

      assert {:ok, workflow} = DSL.parse_yaml(yaml)
      assert length(workflow.jobs) == 2

      job_b = Enum.find(workflow.jobs, &(&1.id == "job_b"))
      assert job_b.depends_on == ["job_a"]
    end

    test "parses workflow with parallel groups" do
      yaml = """
      name: test_workflow
      version: "1.0.0"
      jobs:
        - id: job_a
          agent: agent-a
          inputs: {}
        - id: job_b
          agent: agent-b
          inputs: {}
      parallel:
        - group: parallel_group
          jobs: [job_a, job_b]
          strategy: wait_all
      """

      assert {:ok, workflow} = DSL.parse_yaml(yaml)
      assert length(workflow.parallel) == 1
      assert hd(workflow.parallel).strategy == :wait_all
    end

    test "parses workflow with retry policy" do
      yaml = """
      name: test_workflow
      version: "1.0.0"
      jobs:
        - id: job_a
          agent: agent-a
          inputs: {}
          retry:
            max_attempts: 5
            backoff_ms: 2000
            backoff_strategy: exponential
      """

      assert {:ok, workflow} = DSL.parse_yaml(yaml)
      job = hd(workflow.jobs)
      assert job.retry.max_attempts == 5
      assert job.retry.backoff_ms == 2000
      assert job.retry.backoff_strategy == :exponential
    end

    test "parses workflow with error handling" do
      yaml = """
      name: test_workflow
      version: "1.0.0"
      jobs:
        - id: job_a
          agent: agent-a
          inputs: {}
      error_handling:
        strategy: continue_on_error
        max_failures: 3
      """

      assert {:ok, workflow} = DSL.parse_yaml(yaml)
      assert workflow.error_handling.strategy == :continue_on_error
      assert workflow.error_handling.max_failures == 3
    end

    test "returns error for invalid YAML" do
      yaml = "invalid: yaml: syntax:"

      assert {:error, {:yaml_parse_error, _reason}} = DSL.parse_yaml(yaml)
    end
  end

  describe "parse_json/1" do
    test "parses valid JSON workflow" do
      json = """
      {
        "name": "test_workflow",
        "version": "1.0.0",
        "jobs": [
          {
            "id": "job_a",
            "agent": "test-agent",
            "inputs": {"key": "value"},
            "depends_on": []
          }
        ]
      }
      """

      assert {:ok, workflow} = DSL.parse_json(json)
      assert workflow.name == "test_workflow"
      assert length(workflow.jobs) == 1
    end

    test "returns error for invalid JSON" do
      json = "{invalid json"

      assert {:error, {:json_parse_error, _reason}} = DSL.parse_json(json)
    end
  end

  describe "validate/1" do
    test "validates workflow with no errors" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", inputs: %{}, depends_on: []}
        ],
        parallel: nil,
        error_handling: nil
      }

      assert :ok = DSL.validate(workflow)
    end

    test "detects missing required fields" do
      workflow = %{
        version: "1.0.0",
        jobs: []
      }

      assert {:error, errors} = DSL.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "Missing required fields"))
    end

    test "detects duplicate job IDs" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", inputs: %{}, depends_on: []},
          %{id: "job_a", agent: "agent-b", inputs: %{}, depends_on: []}
        ]
      }

      assert {:error, errors} = DSL.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "Duplicate job IDs"))
    end

    test "detects invalid dependencies" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", inputs: %{}, depends_on: ["nonexistent"]}
        ]
      }

      assert {:error, errors} = DSL.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "invalid dependencies"))
    end

    test "detects circular dependencies" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", inputs: %{}, depends_on: ["job_b"]},
          %{id: "job_b", agent: "agent-b", inputs: %{}, depends_on: ["job_a"]}
        ]
      }

      assert {:error, errors} = DSL.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "Circular dependency"))
    end

    test "detects invalid parallel group references" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", inputs: %{}, depends_on: []}
        ],
        parallel: [
          %{group: "group1", jobs: ["job_a", "nonexistent"], strategy: :wait_all}
        ]
      }

      assert {:error, errors} = DSL.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "invalid jobs"))
    end

    test "detects negative timeout" do
      workflow = %{
        name: "test",
        version: "1.0.0",
        jobs: [
          %{id: "job_a", agent: "agent-a", inputs: %{}, depends_on: [], timeout_ms: -100}
        ]
      }

      assert {:error, errors} = DSL.validate(workflow)
      assert Enum.any?(errors, &String.contains?(&1, "timeout_ms must be positive"))
    end
  end

  describe "extract_dependency_graph/1" do
    test "extracts simple dependency graph" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: []},
          %{id: "job_b", depends_on: ["job_a"]},
          %{id: "job_c", depends_on: ["job_a", "job_b"]}
        ]
      }

      graph = DSL.extract_dependency_graph(workflow)

      assert graph == %{
               "job_a" => [],
               "job_b" => ["job_a"],
               "job_c" => ["job_a", "job_b"]
             }
    end
  end

  describe "resolve_execution_order/1" do
    test "resolves execution order for linear dependencies" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: []},
          %{id: "job_b", depends_on: ["job_a"]},
          %{id: "job_c", depends_on: ["job_b"]}
        ]
      }

      assert {:ok, order} = DSL.resolve_execution_order(workflow)
      assert order == ["job_a", "job_b", "job_c"]
    end

    test "resolves execution order for parallel dependencies" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: []},
          %{id: "job_b", depends_on: []},
          %{id: "job_c", depends_on: ["job_a", "job_b"]}
        ]
      }

      assert {:ok, order} = DSL.resolve_execution_order(workflow)
      # job_a and job_b can be in any order, but both before job_c
      assert length(order) == 3
      assert Enum.at(order, 2) == "job_c"
    end

    test "returns error for circular dependencies" do
      workflow = %{
        jobs: [
          %{id: "job_a", depends_on: ["job_b"]},
          %{id: "job_b", depends_on: ["job_a"]}
        ]
      }

      assert {:error, :cycle_detected} = DSL.resolve_execution_order(workflow)
    end
  end

  describe "interpolate_inputs/3" do
    test "interpolates workflow parameters" do
      inputs = %{
        domain: "{{ workflow.params.target }}",
        port: 443
      }

      workflow_params = %{"target" => "example.com"}
      job_outputs = %{}

      result = DSL.interpolate_inputs(inputs, workflow_params, job_outputs)

      assert result.domain == "example.com"
      assert result.port == 443
    end

    test "interpolates job outputs" do
      inputs = %{
        dns_data: "{{ jobs.dns_lookup.output }}",
        status: "{{ jobs.dns_lookup.status }}"
      }

      workflow_params = %{}

      job_outputs = %{
        "dns_lookup" => %{
          output: "192.168.1.1",
          status: "completed"
        }
      }

      result = DSL.interpolate_inputs(inputs, workflow_params, job_outputs)

      assert result.dns_data == "192.168.1.1"
      assert result.status == "completed"
    end

    test "handles missing interpolation values" do
      inputs = %{
        value: "{{ workflow.params.missing }}"
      }

      workflow_params = %{}
      job_outputs = %{}

      result = DSL.interpolate_inputs(inputs, workflow_params, job_outputs)

      assert result.value == ""
    end
  end

  describe "parse_file/1" do
    setup do
      # Create temporary test files
      yaml_content = """
      name: file_test
      version: "1.0.0"
      jobs:
        - id: job_a
          agent: test-agent
          inputs: {}
      """

      yaml_path = "/tmp/test_workflow.yml"
      File.write!(yaml_path, yaml_content)

      on_exit(fn ->
        File.rm(yaml_path)
      end)

      %{yaml_path: yaml_path}
    end

    test "parses YAML file", %{yaml_path: yaml_path} do
      assert {:ok, workflow} = DSL.parse_file(yaml_path)
      assert workflow.name == "file_test"
    end

    test "returns error for nonexistent file" do
      assert {:error, {:file_read_error, :enoent}} = DSL.parse_file("/nonexistent/file.yml")
    end

    test "returns error for unsupported format" do
      unsupported_path = "/tmp/test.txt"
      File.write!(unsupported_path, "content")

      assert {:error, {:unsupported_format, ".txt"}} = DSL.parse_file(unsupported_path)

      File.rm(unsupported_path)
    end
  end
end
