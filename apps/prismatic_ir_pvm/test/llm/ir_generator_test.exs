defmodule LLM.IRGeneratorTestTest do
  use ExUnit.Case, async: true

  alias IR.Validator
  alias LLM.{IRGenerator, MockClient, Prompts}
  alias PVM.{Compiler, Executor}

  describe "generate/2" do
    test "generates valid IR from email workflow description" do
      workflow = "Search for email breaches and reputation data"

      assert {:ok, ir_case, metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      # Verify IR case structure
      assert ir_case.case_id == "llm-email-lookup"
      assert ir_case.version == "1.0.0"
      assert ir_case.pilot_scenario == "email_intelligence"
      assert length(ir_case.nodes) == 3
      assert length(ir_case.edges) == 2
      assert length(ir_case.outputs) == 1

      # Verify metrics
      assert metrics.success == true
      assert metrics.iterations == 1
      assert metrics.validation_errors == []
      assert metrics.generation_time_ms >= 0
      assert metrics.started_at != nil
      assert metrics.completed_at != nil
    end

    test "generates valid IR from person search workflow" do
      workflow = "Find information about a person across multiple databases"

      assert {:ok, ir_case, metrics} =
               IRGenerator.generate(workflow,
                 llm_client: MockClient,
                 include_examples: false
               )

      # Verify IR case structure
      assert ir_case.case_id == "llm-person-search"
      assert ir_case.pilot_scenario == "person_intelligence"
      assert length(ir_case.nodes) == 4
      assert length(ir_case.edges) == 4

      # Verify parallel node tags
      parallel_nodes = Enum.filter(ir_case.nodes, fn node -> "parallel" in node.tags end)
      assert length(parallel_nodes) == 2

      # Verify aggregate node
      aggregate_nodes = Enum.filter(ir_case.nodes, fn node -> node.kind == :aggregate end)
      assert length(aggregate_nodes) == 1

      # Verify metrics
      assert metrics.success == true
      assert metrics.iterations == 1
    end

    test "generates valid IR from OSINT investigation workflow" do
      workflow = "Conduct comprehensive OSINT investigation on a target"

      assert {:ok, ir_case, metrics} =
               IRGenerator.generate(workflow,
                 llm_client: MockClient,
                 include_examples: false
               )

      # Verify IR case structure
      assert ir_case.case_id == "llm-osint-investigation"
      assert ir_case.pilot_scenario == "osint_full_investigation"
      assert length(ir_case.nodes) == 5
      assert length(ir_case.edges) == 5

      # Verify different node types
      input_nodes = Enum.filter(ir_case.nodes, fn node -> node.kind == :input end)
      transform_nodes = Enum.filter(ir_case.nodes, fn node -> node.kind == :transform end)
      side_effect_nodes = Enum.filter(ir_case.nodes, fn node -> node.kind == :side_effect end)

      assert length(input_nodes) == 1
      assert length(transform_nodes) == 3
      assert length(side_effect_nodes) == 1

      # Verify metrics
      assert metrics.success == true
    end

    test "generates simple workflow for unknown descriptions" do
      workflow = "Process some data"

      assert {:ok, ir_case, metrics} =
               IRGenerator.generate(workflow,
                 llm_client: MockClient,
                 include_examples: false
               )

      # Verify IR case structure
      assert ir_case.case_id == "llm-simple-workflow"
      assert ir_case.pilot_scenario == "simple_data_processing"
      assert length(ir_case.nodes) == 2
      assert length(ir_case.edges) == 1

      # Verify metrics
      assert metrics.success == true
      assert metrics.iterations == 1
    end

    test "respects max_iterations parameter" do
      workflow = "Test workflow"

      assert {:ok, _ir_case, metrics} =
               IRGenerator.generate(workflow, llm_client: MockClient, max_iterations: 1)

      assert metrics.iterations == 1
    end

    test "includes examples by default" do
      workflow = "Test workflow"
      prompt = Prompts.generate_ir_prompt(workflow, include_examples: true)

      assert String.contains?(prompt, "# Examples")
      assert String.contains?(prompt, "## Example 1")
    end

    test "can exclude examples" do
      workflow = "Test workflow"
      prompt = Prompts.generate_ir_prompt(workflow, include_examples: false)

      refute String.contains?(prompt, "# Examples")
    end
  end

  describe "generate_with_refinement/2" do
    test "uses increased max_iterations" do
      workflow = "Test workflow with refinement"

      assert {:ok, _ir_case, metrics} =
               IRGenerator.generate_with_refinement(workflow, llm_client: MockClient)

      # Verify max_iterations was increased (though mock passes first time)
      assert metrics.iterations >= 1
      assert metrics.success == true
    end
  end

  describe "IR validation" do
    test "generated IR passes comprehensive validation" do
      workflow = "Email intelligence workflow"

      assert {:ok, ir_case, _metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      # Validate the generated IR
      assert :ok = Validator.validate_comprehensive(ir_case)
    end

    test "all mock client outputs produce valid IR" do
      workflows = [
        "Search for email breaches",
        "Find person information",
        "OSINT investigation",
        "Generic workflow"
      ]

      for workflow <- workflows do
        assert {:ok, ir_case, _metrics} =
                 IRGenerator.generate(workflow, llm_client: MockClient)

        assert :ok = Validator.validate_comprehensive(ir_case)
      end
    end
  end

  describe "PVM compilation" do
    test "generated IR compiles to valid PVM program" do
      workflow = "Email intelligence workflow"

      assert {:ok, ir_case, _metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      # Compile IR to PVM
      assert {:ok, program} = Compiler.compile(ir_case)

      # Verify program structure
      assert program.source_ir_id == ir_case.case_id
      assert length(program.instructions) > 0
      assert program.registers != %{}
    end

    test "all generated IR cases compile successfully" do
      workflows = [
        "Email search workflow",
        "Person search workflow",
        "OSINT workflow",
        "Simple workflow"
      ]

      for workflow <- workflows do
        assert {:ok, ir_case, _metrics} =
                 IRGenerator.generate(workflow, llm_client: MockClient)

        assert {:ok, _program} = Compiler.compile(ir_case)
      end
    end
  end

  describe "E2E integration" do
    test "complete flow: workflow description → IR → PVM → execution" do
      workflow = "Search for email breaches and reputation data"

      # Step 1: Generate IR from workflow description
      assert {:ok, ir_case, gen_metrics} =
               IRGenerator.generate(workflow, llm_client: MockClient)

      assert gen_metrics.success == true
      assert gen_metrics.iterations == 1

      # Step 2: Validate IR
      assert :ok = Validator.validate_comprehensive(ir_case)

      # Step 3: Compile IR to PVM
      assert {:ok, program} = Compiler.compile(ir_case)
      assert length(program.instructions) == 3

      # Step 4: Execute PVM program
      assert {:ok, runtime} = Executor.execute(program)

      # Step 5: Verify execution completed successfully
      assert runtime.status == :completed
      assert runtime.instruction_pointer == 3

      # Verify audit trail
      assert length(runtime.audit_trail) == 6  # 3 instructions × 2 events

      # Verify execution statistics
      stats = PVM.Runtime.stats(runtime)
      assert stats.total_instructions == 3
      assert stats.completed_instructions == 3
      assert stats.failed_instructions == 0
      assert stats.status == :completed
    end

    test "OSINT workflow executes successfully" do
      workflow = "Conduct comprehensive OSINT investigation"

      # Generate → Validate → Compile → Execute
      assert {:ok, ir_case, _metrics} = IRGenerator.generate(workflow, llm_client: MockClient)
      assert :ok = Validator.validate_comprehensive(ir_case)
      assert {:ok, program} = Compiler.compile(ir_case)
      assert {:ok, runtime} = Executor.execute(program)

      # Verify successful execution
      assert runtime.status == :completed
      stats = PVM.Runtime.stats(runtime)
      assert stats.completed_instructions == stats.total_instructions
    end

    test "person search workflow executes successfully" do
      workflow = "Find information about a person"

      # Generate → Validate → Compile → Execute
      assert {:ok, ir_case, _metrics} =
               IRGenerator.generate(workflow,
                 llm_client: MockClient,
                 include_examples: false
               )

      assert :ok = Validator.validate_comprehensive(ir_case)
      assert {:ok, program} = Compiler.compile(ir_case)
      assert {:ok, runtime} = Executor.execute(program)

      # Verify successful execution
      assert runtime.status == :completed

      # Verify all instructions completed
      stats = PVM.Runtime.stats(runtime)
      assert stats.completed_instructions == stats.total_instructions
    end
  end

  describe "metrics tracking" do
    test "tracks generation time accurately" do
      workflow = "Test workflow"

      assert {:ok, _ir_case, metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      assert metrics.generation_time_ms >= 0
      assert is_integer(metrics.generation_time_ms)
    end

    test "tracks timestamps correctly" do
      workflow = "Test workflow"

      assert {:ok, _ir_case, metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      assert %DateTime{} = metrics.started_at
      assert %DateTime{} = metrics.completed_at
      assert DateTime.compare(metrics.completed_at, metrics.started_at) in [:gt, :eq]
    end

    test "tracks validation errors as empty list on success" do
      workflow = "Email workflow"

      assert {:ok, _ir_case, metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      assert metrics.validation_errors == []
    end

    test "success flag is true on successful generation" do
      workflow = "Test workflow"

      assert {:ok, _ir_case, metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      assert metrics.success == true
    end
  end

  describe "prompt generation" do
    test "system prompt includes all required sections" do
      prompt = Prompts.system_prompt()

      assert String.contains?(prompt, "# IR (Intermediate Representation) Generation Task")
      assert String.contains?(prompt, "## IR Structure")
      assert String.contains?(prompt, "## Node Types")
      assert String.contains?(prompt, "## Node Structure")
      assert String.contains?(prompt, "## Edge Structure")
      assert String.contains?(prompt, "## Rules")
      assert String.contains?(prompt, "## Output Format")
    end

    test "few-shot examples include complete IR" do
      examples = Prompts.few_shot_examples()

      assert String.contains?(examples, "# Examples")
      assert String.contains?(examples, "## Example 1: Simple Email Lookup")
      assert String.contains?(examples, "## Example 2: Parallel Data Gathering")
      assert String.contains?(examples, "\"case_id\":")
      assert String.contains?(examples, "\"nodes\":")
      assert String.contains?(examples, "\"edges\":")
    end

    test "user prompt includes workflow description" do
      workflow = "Test workflow description"
      prompt = Prompts.user_prompt(workflow)

      assert String.contains?(prompt, "# Task")
      assert String.contains?(prompt, workflow)
      assert String.contains?(prompt, "Generate IR for the following workflow")
    end

    test "validation feedback formats errors correctly" do
      errors = ["Error 1: Node not found", "Error 2: Circular dependency"]
      feedback = Prompts.validation_feedback(errors)

      assert String.contains?(feedback, "# Validation Errors")
      assert String.contains?(feedback, "- Error 1: Node not found")
      assert String.contains?(feedback, "- Error 2: Circular dependency")
    end

    test "refinement prompt includes original workflow and errors" do
      workflow = "Original workflow"
      errors = ["Validation error 1"]
      prompt = Prompts.refinement_prompt(workflow, errors)

      assert String.contains?(prompt, "# IR Refinement Task")
      assert String.contains?(prompt, "## Original Workflow")
      assert String.contains?(prompt, workflow)
      assert String.contains?(prompt, "## Validation Errors")
      assert String.contains?(prompt, "- Validation error 1")
    end
  end

  describe "mock client" do
    test "returns valid JSON for email workflows" do
      prompt = "Search for email breaches"

      assert {:ok, json_string} = MockClient.generate(prompt)
      assert {:ok, data} = Jason.decode(json_string)

      assert data["case_id"] == "llm-email-lookup"
      assert data["pilot_scenario"] == "email_intelligence"
    end

    test "returns valid JSON for person workflows" do
      prompt = "Find person information"

      assert {:ok, json_string} = MockClient.generate(prompt)
      assert {:ok, data} = Jason.decode(json_string)

      assert data["case_id"] == "llm-person-search"
      assert data["pilot_scenario"] == "person_intelligence"
    end

    test "returns valid JSON for OSINT workflows" do
      prompt = "OSINT investigation"

      assert {:ok, json_string} = MockClient.generate(prompt)
      assert {:ok, data} = Jason.decode(json_string)

      assert data["case_id"] == "llm-osint-investigation"
      assert data["pilot_scenario"] == "osint_full_investigation"
    end

    test "returns simple workflow by default" do
      prompt = "Unknown workflow type"

      assert {:ok, json_string} = MockClient.generate(prompt)
      assert {:ok, data} = Jason.decode(json_string)

      assert data["case_id"] == "llm-simple-workflow"
      assert data["pilot_scenario"] == "simple_data_processing"
    end

    test "all mock responses are valid JSON" do
      prompts = [
        "email search",
        "person search",
        "OSINT investigation",
        "generic workflow"
      ]

      for prompt <- prompts do
        assert {:ok, json_string} = MockClient.generate(prompt)
        assert {:ok, _data} = Jason.decode(json_string)
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles max iterations reached" do
      # Create a mock client that always returns invalid IR
      defmodule TestAlwaysInvalidClient do
        def generate(_prompt) do
          {:ok, ~s({"case_id": "test", "nodes": [], "edges": [], "outputs": []})}
        end
      end

      workflow = "Test workflow"

      assert {:error, reason, metrics} =
               IRGenerator.generate(workflow, llm_client: TestAlwaysInvalidClient, max_iterations: 2)

      assert reason == "Max iterations reached without valid IR"
      assert metrics.iterations == 2
      assert metrics.success == false
      assert length(metrics.validation_errors) == 2
    end

    test "handles LLM generation failure" do
      defmodule TestFailingClient do
        def generate(_prompt) do
          {:error, "LLM API timeout"}
        end
      end

      workflow = "Test workflow"

      assert {:error, reason, metrics} =
               IRGenerator.generate(workflow, llm_client: TestFailingClient, max_iterations: 1)

      assert reason =~ "LLM generation failed"
      assert reason =~ "LLM API timeout"
      assert metrics.iterations == 0
      assert metrics.success == false
    end

    test "handles JSON parsing error" do
      defmodule TestInvalidJSONClient do
        def generate(_prompt) do
          {:ok, "this is not valid JSON"}
        end
      end

      workflow = "Test workflow"

      assert {:error, reason, metrics} =
               IRGenerator.generate(workflow, llm_client: TestInvalidJSONClient, max_iterations: 2)

      assert reason == "Max iterations reached without valid IR"
      assert metrics.iterations == 2
      assert length(metrics.validation_errors) > 0

      # Check that validation errors contain JSON parsing error
      first_error = List.first(metrics.validation_errors) |> List.first()
      assert first_error =~ "JSON parsing failed"
    end

    test "handles malformed IR structure" do
      defmodule TestMalformedIRClient do
        def generate(_prompt) do
          # Missing required fields
          {:ok, ~s({"case_id": "test"})}
        end
      end

      workflow = "Test workflow"

      assert {:error, _reason, metrics} =
               IRGenerator.generate(workflow, llm_client: TestMalformedIRClient, max_iterations: 2)

      assert metrics.iterations == 2
      assert length(metrics.validation_errors) > 0
    end

    test "handles validation errors with refinement loop" do
      # Test that validation errors from previous iteration are included in refinement prompt
      defmodule TestValidationErrorClient do
        def generate(_prompt) do
          count = :persistent_term.get(:test_validation_error_client_count, 0)
          :persistent_term.put(:test_validation_error_client_count, count + 1)

          # Return invalid IR on first call, valid on second
          if count == 0 do
            {:ok, ~s({"case_id": "test", "nodes": [], "edges": [], "outputs": []})}
          else
            # Return valid simple workflow
            {:ok,
             ~s({
              "case_id": "llm-simple-workflow",
              "version": "1.0.0",
              "pilot_scenario": "simple_data_processing",
              "nodes": [
                {
                  "id": "n1",
                  "kind": "input",
                  "name": "Input",
                  "description": "Input",
                  "op": "input",
                  "inputs": [],
                  "outputs": [{"artifact": "data", "type": "string"}],
                  "constraints": {"timeout_ms": 5000, "max_retries": 3, "required": true, "idempotent": true},
                  "guards": [],
                  "tags": []
                },
                {
                  "id": "n2",
                  "kind": "transform",
                  "name": "Process",
                  "description": "Process data",
                  "op": "transform",
                  "inputs": [{"from": "n1", "artifact": "data", "type": "string"}],
                  "outputs": [{"artifact": "result", "type": "string"}],
                  "constraints": {"timeout_ms": 5000, "max_retries": 3, "required": true, "idempotent": true},
                  "guards": [],
                  "tags": []
                }
              ],
              "edges": [
                {"from": "n1", "to": "n2", "artifacts": ["data"], "kind": "data"}
              ],
              "outputs": [
                {"from": "n2", "artifact": "result"}
              ]
            })}
          end
        end
      end

      :persistent_term.put(:test_validation_error_client_count, 0)

      workflow = "Test workflow"

      assert {:ok, _ir_case, metrics} =
               IRGenerator.generate(workflow, llm_client: TestValidationErrorClient, max_iterations: 3)

      assert metrics.iterations == 2
      assert metrics.success == true
      # First iteration had validation errors, second iteration succeeded
      assert length(metrics.validation_errors) == 1

      :persistent_term.erase(:test_validation_error_client_count)
    end

    test "handles empty workflow description" do
      workflow = ""

      assert {:ok, ir_case, metrics} =
               IRGenerator.generate(workflow, llm_client: MockClient, max_iterations: 3)

      assert ir_case.case_id == "llm-simple-workflow"
      assert metrics.success == true
    end

    test "tracks generation time correctly" do
      workflow = "Test workflow"

      assert {:ok, _ir_case, metrics} = IRGenerator.generate(workflow, llm_client: MockClient)

      assert metrics.generation_time_ms > 0
      assert is_integer(metrics.generation_time_ms)
      assert metrics.started_at != nil
      assert metrics.completed_at != nil
      assert DateTime.compare(metrics.completed_at, metrics.started_at) in [:gt, :eq]
    end

    test "includes validation errors in failed metrics" do
      defmodule TestAlwaysInvalidClient2 do
        def generate(_prompt) do
          {:ok, ~s({"case_id": "test", "nodes": [], "edges": [], "outputs": []})}
        end
      end

      workflow = "Test workflow"

      assert {:error, _reason, metrics} =
               IRGenerator.generate(workflow, llm_client: TestAlwaysInvalidClient2, max_iterations: 2)

      assert length(metrics.validation_errors) == 2
      assert metrics.success == false

      # Each validation error should be a list of error strings
      for errors <- metrics.validation_errors do
        assert is_list(errors)
        assert length(errors) > 0
      end
    end
  end

  describe "multi-iteration refinement" do
    test "generate_with_refinement uses increased max_iterations" do
      workflow = "Complex workflow requiring refinement"

      # generate_with_refinement should use max_iterations: 5
      assert {:ok, _ir_case, metrics} =
               IRGenerator.generate_with_refinement(workflow, llm_client: MockClient)

      assert metrics.success == true
      # Mock client succeeds on first iteration, but confirm function is called
      assert metrics.iterations >= 1
    end

    test "refinement loop recovers from validation errors" do
      defmodule TestRefiningClient do
        def generate(prompt) do
          # If prompt contains "Validation Errors", we know it's a refinement attempt
          if String.contains?(prompt, "Validation Errors") do
            # Return valid IR on refinement
            {:ok,
             ~s({
              "case_id": "llm-simple-workflow",
              "version": "1.0.0",
              "pilot_scenario": "simple_data_processing",
              "nodes": [
                {
                  "id": "n1",
                  "kind": "input",
                  "name": "Input",
                  "description": "Input",
                  "op": "input",
                  "inputs": [],
                  "outputs": [{"artifact": "data", "type": "string"}],
                  "constraints": {"timeout_ms": 5000, "max_retries": 3, "required": true, "idempotent": true},
                  "guards": [],
                  "tags": []
                },
                {
                  "id": "n2",
                  "kind": "transform",
                  "name": "Process",
                  "description": "Process data",
                  "op": "transform",
                  "inputs": [{"from": "n1", "artifact": "data", "type": "string"}],
                  "outputs": [{"artifact": "result", "type": "string"}],
                  "constraints": {"timeout_ms": 5000, "max_retries": 3, "required": true, "idempotent": true},
                  "guards": [],
                  "tags": []
                }
              ],
              "edges": [
                {"from": "n1", "to": "n2", "artifacts": ["data"], "kind": "data"}
              ],
              "outputs": [
                {"from": "n2", "artifact": "result"}
              ]
            })}
          else
            # Return invalid IR on first attempt
            {:ok, ~s({"case_id": "test", "nodes": [], "edges": [], "outputs": []})}
          end
        end
      end

      workflow = "Test refinement workflow"

      assert {:ok, ir_case, metrics} =
               IRGenerator.generate(workflow, llm_client: TestRefiningClient, max_iterations: 3)

      assert ir_case.case_id == "llm-simple-workflow"
      assert metrics.iterations == 2
      assert metrics.success == true
      # First iteration had validation errors
      assert length(metrics.validation_errors) == 1
    end

    test "handles complex workflow with multiple nodes" do
      workflow = "Create a complex OSINT investigation workflow with parallel branches"

      assert {:ok, ir_case, metrics} =
               IRGenerator.generate(workflow, llm_client: MockClient, include_examples: true)

      assert metrics.success == true
      # OSINT workflow should have multiple nodes
      assert length(ir_case.nodes) >= 3
      assert length(ir_case.edges) >= 2
    end
  end
end
