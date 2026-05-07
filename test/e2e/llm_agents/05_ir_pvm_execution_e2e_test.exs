defmodule PrismaticWeb.E2E.LLMAgents.IRPVMExecutionTest do
  @moduledoc """
  E2E tests for IR/PVM Execution.

  Tests Intermediate Representation and Process Virtual Machine including:
  - IR generation from natural language
  - IR validation and optimization
  - PVM bytecode compilation
  - PVM execution with fault tolerance
  - Execution tracing and debugging
  - Performance benchmarking
  - Replay functionality

  **Category**: IR/PVM Execution E2E Tests (13 tests)
  **Mock Services**: LLM for IR generation mocked
  **Fixtures**: ir_programs, pvm_bytecode
  """

  use PrismaticPlatform.E2ECase, async: false

  alias Prismatic.IR
  alias Prismatic.PVM.Engine
  alias PrismaticPlatform.MockServices.LLMMocks

  @moduletag :e2e
  @moduletag :llm_agents
  @moduletag timeout: 60_000

  setup do
    # Configure LLM for IR generation
    LLMMocks.configure_openai(
      scenario: :success,
      response_content: """
      {
        "ir_program": {
          "version": "1.0.0",
          "instructions": [
            {"op": "load", "reg": "r1", "value": "test_data"},
            {"op": "call", "func": "process_data", "args": ["r1"]},
            {"op": "store", "reg": "r2", "source": "result"}
          ]
        }
      }
      """,
      latency_ms: 300
    )

    :ok
  end

  @tag :smoke
  @tag :authenticated
  feature "IR generation from natural language task", %{session: session} do
    session
    |> visit("/ir/generate")
    |> assert_has(css("h1", text: "IR Generator"))
    |> fill_in(css("#task-description"), with: "Fetch user data and analyze risk score")
    |> click(button("Generate IR"))
    |> wait_for(css(".ir-generation-progress"), timeout: 3000)
    |> wait_for(css(".ir-program-display"), timeout: 10_000)
    |> assert_has(css(".instruction", count: 3))
    |> assert_has(css(".ir-valid-indicator.success"))

    # Verify LLM was called for generation
    assert length(LLMMocks.openai_requests()) > 0
  end

  @tag :authenticated
  feature "IR validation checks program correctness", %{session: session} do
    invalid_ir = """
    {
      "instructions": [
        {"op": "invalid_op", "reg": "r1"},
        {"op": "load", "reg": "undefined_reg"}
      ]
    }
    """

    session
    |> visit("/ir/validate")
    |> fill_in(css("#ir-program"), with: invalid_ir)
    |> click(button("Validate"))
    |> wait_for(css(".validation-result"))
    |> assert_has(css(".validation-error", count: 2))
    |> assert_has(css(".error-message", text: "Unknown opcode: invalid_op"))
    |> assert_has(css(".error-message", text: "Undefined register"))
    |> assert_has(css(".validation-status.failed"))
  end

  @tag :authenticated
  feature "IR optimization reduces instruction count", %{session: session} do
    unoptimized_ir = """
    {
      "instructions": [
        {"op": "load", "reg": "r1", "value": "10"},
        {"op": "nop"},
        {"op": "load", "reg": "r2", "value": "20"},
        {"op": "nop"},
        {"op": "add", "dest": "r3", "src1": "r1", "src2": "r2"}
      ]
    }
    """

    session
    |> visit("/ir/optimize")
    |> fill_in(css("#ir-program"), with: unoptimized_ir)
    |> click(button("Optimize"))
    |> wait_for(css(".optimization-result"))
    |> assert_has(css(".original-instruction-count", text: "5"))
    |> assert_has(css(".optimized-instruction-count", text: "3"))
    |> assert_has(css(".optimization.nop-removal", text: "Removed 2 NOP instructions"))
    |> assert_has(css(".optimization-ratio", text: "40%"))
  end

  @tag :authenticated
  feature "PVM bytecode compilation from IR", %{session: session} do
    session
    |> visit("/ir/compile")
    |> fill_in(css("#ir-program"), with: File.read!("test/fixtures/sample_ir.json"))
    |> click(button("Compile to PVM"))
    |> wait_for(css(".compilation-progress"))
    |> wait_for(css(".compilation-complete"), timeout: 5000)
    |> assert_has(css(".bytecode-display"))
    |> assert_has(css(".bytecode-size"))
    |> assert_has(css(".compilation-status.success"))
    |> assert_has(css(".download-bytecode-button"))
  end

  @tag :authenticated
  feature "PVM execution with step-through debugging", %{session: session} do
    session
    |> visit("/pvm/execute")
    |> attach_file(css("#bytecode-file"), "test/fixtures/sample_pvm.bytecode")
    |> click(button("Load Bytecode"))
    |> wait_for(css(".bytecode-loaded"))
    |> click(button("Debug Mode"))
    |> assert_has(css(".debug-controls"))
    |> click(button("Step"))
    |> wait_for(css(".current-instruction.highlighted"))
    |> assert_has(css(".register-state"))
    |> assert_has(css(".stack-state"))
    |> click(button("Step"))
    |> assert_has(css(".instruction-pointer.updated"))
  end

  @tag :authenticated
  feature "PVM fault tolerance handles errors gracefully", %{session: session} do
    # Load bytecode with intentional error
    session
    |> visit("/pvm/execute")
    |> attach_file(css("#bytecode-file"), "test/fixtures/error_pvm.bytecode")
    |> click(button("Execute"))
    |> wait_for(css(".execution-error"), timeout: 10_000)
    |> assert_has(css(".error-type", text: "DivisionByZero"))
    |> assert_has(css(".error-location", text: "Instruction 15"))
    |> assert_has(css(".stack-trace"))
    |> assert_has(css(".recovery-options"))
    |> assert_has(css(".execution-status.failed-gracefully"))
  end

  @tag :authenticated
  feature "execution tracing logs all operations", %{session: session} do
    session
    |> visit("/pvm/execute")
    |> attach_file(css("#bytecode-file"), "test/fixtures/sample_pvm.bytecode")
    |> check(css("#enable-tracing"))
    |> click(button("Execute"))
    |> wait_for(css(".execution-complete"), timeout: 10_000)
    |> click(link("Execution Trace"))
    |> assert_has(css(".trace-log"))
    |> assert_has(css(".trace-entry", count: 50))  # Assuming 50 instructions
    |> assert_has(css(".trace-entry .timestamp"))
    |> assert_has(css(".trace-entry .instruction"))
    |> assert_has(css(".trace-entry .register-snapshot"))
  end

  @tag :authenticated
  feature "performance benchmarking shows execution metrics", %{session: session} do
    session
    |> visit("/pvm/benchmark")
    |> attach_file(css("#bytecode-file"), "test/fixtures/benchmark_pvm.bytecode")
    |> fill_in(css("#iterations"), with: "1000")
    |> click(button("Run Benchmark"))
    |> wait_for(css(".benchmark-progress"))
    |> wait_for(css(".benchmark-complete"), timeout: 30_000)
    |> assert_has(css(".metric.avg-execution-time"))
    |> assert_has(css(".metric.min-execution-time"))
    |> assert_has(css(".metric.max-execution-time"))
    |> assert_has(css(".metric.throughput"))
    |> assert_has(css(".chart.execution-time-distribution"))
  end

  @tag :authenticated
  feature "replay functionality restores execution state", %{session: session} do
    session
    |> visit("/pvm/execute")
    |> attach_file(css("#bytecode-file"), "test/fixtures/sample_pvm.bytecode")
    |> check(css("#enable-replay"))
    |> click(button("Execute"))
    |> wait_for(css(".execution-complete"), timeout: 10_000)

    # Access replay
    session
    |> click(link("Replay"))
    |> assert_has(css(".replay-controls"))
    |> assert_has(css(".replay-timeline"))
    |> click(button("Replay from Start"))
    |> wait_for(css(".replay-active"))
    # Step through replay
    |> click(button("Step Forward"))
    |> assert_has(css(".replay-instruction.highlighted"))
    |> assert_has(css(".replay-register-state"))
  end

  @tag :authenticated
  feature "IR program visualization shows control flow", %{session: session} do
    session
    |> visit("/ir/visualize")
    |> attach_file(css("#ir-file"), "test/fixtures/complex_ir.json")
    |> click(button("Visualize"))
    |> wait_for(css(".control-flow-graph"))
    |> assert_has(css(".node.instruction", count: 20))
    |> assert_has(css(".edge.control-flow"))
    |> assert_has(css(".edge.data-flow"))
    |> assert_has(css(".basic-block"))
    |> click(css(".node.instruction:first-child"))
    |> assert_has(css(".instruction-details"))
  end

  @tag :authenticated
  feature "PVM memory management shows allocation", %{session: session} do
    session
    |> visit("/pvm/execute")
    |> attach_file(css("#bytecode-file"), "test/fixtures/memory_intensive_pvm.bytecode")
    |> click(button("Execute"))
    |> wait_for(css(".execution-running"))
    |> click(link("Memory View"))
    |> assert_has(css(".memory-dashboard"))
    |> assert_has(css(".heap-usage"))
    |> assert_has(css(".stack-usage"))
    |> assert_has(css(".register-usage"))
    |> assert_has(css(".memory-chart.real-time"))
  end

  @tag :authenticated
  feature "IR to source code decompilation", %{session: session} do
    session
    |> visit("/ir/decompile")
    |> attach_file(css("#ir-file"), "test/fixtures/sample_ir.json")
    |> select_dropdown("#target-language", "elixir")
    |> click(button("Decompile"))
    |> wait_for(css(".decompiled-code"))
    |> assert_has(css(".code-block.language-elixir"))
    |> assert_has(css(".decompilation-confidence", text: "85%"))
    |> assert_has(css(".download-source-button"))
  end

  @tag :authenticated
  feature "PVM execution with custom runtime environment", %{session: session} do
    session
    |> visit("/pvm/execute")
    |> attach_file(css("#bytecode-file"), "test/fixtures/sample_pvm.bytecode")
    |> click(button("Configure Environment"))
    |> fill_in(css("#env-var-name"), with: "API_KEY")
    |> fill_in(css("#env-var-value"), with: "***REMOVED***")
    |> click(button("Add"))
    |> fill_in(css("#max-memory"), with: "1024")  # MB
    |> fill_in(css("#timeout"), with: "60000")    # ms
    |> click(button("Execute"))
    |> wait_for(css(".execution-complete"), timeout: 10_000)
    |> assert_has(css(".execution-status.success"))
    |> assert_has(css(".env-vars-used", text: "1"))
  end
end
