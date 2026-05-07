defmodule PVM.CostModelTest do
  @moduledoc """
  Tests for PVM.CostModel - PVM 3.0 cost estimation.

  Tests cover:
  - Instruction cost estimation
  - Program cost estimation
  - Budget validation
  - Cost breakdown by category
  - Confidence calculations
  """

  use ExUnit.Case, async: true

  alias PVM.CostModel.Estimate
  alias PVM.{CostModel, Instruction, Program}

  describe "estimate_instruction/1" do
    test "estimates read_data instruction" do
      instruction = %Instruction{
        id: "i1",
        op: :read_data,
        node_id: "n1",
        args: %{},
        inputs: [],
        outputs: ["r1"],
        metadata: %{}
      }

      estimate = CostModel.estimate_instruction(instruction)

      assert %Estimate{} = estimate
      assert estimate.time_ms > 0
      assert estimate.api_calls >= 0
      assert estimate.memory_bytes > 0
      assert estimate.network_bytes >= 0
      assert estimate.financial_usd >= 0.0
      assert estimate.confidence > 0.0 and estimate.confidence <= 1.0
    end

    test "estimates transform instruction" do
      instruction = %Instruction{
        id: "i2",
        op: :transform,
        node_id: "n2",
        args: %{operation: "parse_json"},
        inputs: ["r1"],
        outputs: ["r2"],
        metadata: %{}
      }

      estimate = CostModel.estimate_instruction(instruction)

      assert %Estimate{} = estimate
      assert estimate.time_ms > 0
      # Transform typically has no API calls
      assert estimate.api_calls == 0
    end

    test "estimates llm_inference with token costs" do
      instruction = %Instruction{
        id: "i3",
        op: :llm_inference,
        node_id: "n3",
        args: %{model: "claude-3-sonnet"},
        inputs: ["r2"],
        outputs: ["r3"],
        metadata: %{}
      }

      estimate = CostModel.estimate_instruction(instruction)

      assert %Estimate{} = estimate
      assert estimate.llm_tokens.input > 0
      assert estimate.llm_tokens.output > 0
      assert estimate.financial_usd > 0.0
      # LLM calls are expensive
      assert estimate.time_ms >= 1000
    end

    test "estimates http_fetch instruction" do
      instruction = %Instruction{
        id: "i4",
        op: :http_fetch,
        node_id: "n4",
        args: %{url: "https://api.example.com"},
        inputs: [],
        outputs: ["r4"],
        metadata: %{}
      }

      estimate = CostModel.estimate_instruction(instruction)

      assert %Estimate{} = estimate
      assert estimate.api_calls == 1
      assert estimate.network_bytes > 0
    end

    test "handles unknown instruction with fallback" do
      instruction = %Instruction{
        id: "i_unknown",
        op: :unknown_op,
        node_id: "n_unknown",
        args: %{},
        inputs: [],
        outputs: ["r_unknown"],
        metadata: %{}
      }

      estimate = CostModel.estimate_instruction(instruction)

      assert %Estimate{} = estimate
      # Should use fallback defaults
      assert estimate.time_ms > 0
      # Unknown ops use default fallback confidence of 0.75
      assert estimate.confidence == 0.75
    end

    test "estimates database_query instruction" do
      instruction = %Instruction{
        id: "i5",
        op: :database_query,
        node_id: "n5",
        args: %{table: "users"},
        inputs: [],
        outputs: ["r5"],
        metadata: %{}
      }

      estimate = CostModel.estimate_instruction(instruction)

      assert %Estimate{} = estimate
      assert estimate.time_ms > 0
      assert estimate.memory_bytes > 0
    end
  end

  describe "estimate_program/1" do
    setup do
      program = %Program{
        version: "1.0.0",
        source_ir_id: "test-case",
        compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
        instructions: [
          %Instruction{
            id: "i1",
            op: :read_data,
            node_id: "n1",
            args: %{},
            inputs: [],
            outputs: ["r1"],
            metadata: %{}
          },
          %Instruction{
            id: "i2",
            op: :transform,
            node_id: "n2",
            args: %{},
            inputs: ["r1"],
            outputs: ["r2"],
            metadata: %{}
          },
          %Instruction{
            id: "i3",
            op: :http_fetch,
            node_id: "n3",
            args: %{},
            inputs: ["r2"],
            outputs: ["r3"],
            metadata: %{}
          }
        ],
        registers: %{"data" => "r1", "parsed" => "r2", "result" => "r3"},
        parallel_groups: [],
        resource_limits: %{max_execution_time_ms: 60_000, max_retries: 2},
        metadata: %{}
      }

      {:ok, program: program}
    end

    test "estimates total program cost", %{program: program} do
      assert {:ok, estimate} = CostModel.estimate_program(program)

      assert %Estimate{} = estimate
      # Sum of all instruction times
      assert estimate.time_ms > 0
      # Has API calls from http_fetch
      assert estimate.api_calls >= 1
      # Memory and network usage
      assert estimate.memory_bytes > 0
      assert estimate.network_bytes >= 0
      # Financial cost
      assert estimate.financial_usd >= 0.0
    end

    test "includes breakdown by category", %{program: program} do
      assert {:ok, estimate} = CostModel.estimate_program(program)

      assert is_map(estimate.breakdown)
      # Should have at least one category
      assert map_size(estimate.breakdown) > 0
    end

    test "calculates aggregate confidence", %{program: program} do
      assert {:ok, estimate} = CostModel.estimate_program(program)

      # Overall confidence should be reasonable
      assert estimate.confidence > 0.0
      assert estimate.confidence <= 1.0
    end

    test "handles empty program" do
      empty_program = %Program{
        version: "1.0.0",
        source_ir_id: "empty-case",
        compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
        instructions: [],
        registers: %{},
        parallel_groups: [],
        resource_limits: %{},
        metadata: %{}
      }

      assert {:ok, estimate} = CostModel.estimate_program(empty_program)

      assert estimate.time_ms == 0
      assert estimate.api_calls == 0
      assert estimate.financial_usd == 0.0
    end

    test "handles program with parallel groups", %{program: program} do
      parallel_program = %{
        program
        | parallel_groups: [
            %{id: "pg1", instruction_indices: [0, 1]}
          ]
      }

      assert {:ok, estimate} = CostModel.estimate_program(parallel_program)

      # Parallel execution should potentially reduce time
      # (implementation may optimize for parallelism)
      assert estimate.time_ms > 0
    end
  end

  describe "breakdown_by_category/1" do
    test "categorizes instructions correctly" do
      program = %Program{
        version: "1.0.0",
        source_ir_id: "test",
        compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
        instructions: [
          %Instruction{
            id: "i1",
            op: :http_fetch,
            node_id: "n1",
            args: %{},
            inputs: [],
            outputs: ["r1"],
            metadata: %{}
          },
          %Instruction{
            id: "i2",
            op: :llm_inference,
            node_id: "n2",
            args: %{},
            inputs: ["r1"],
            outputs: ["r2"],
            metadata: %{}
          },
          %Instruction{
            id: "i3",
            op: :transform,
            node_id: "n3",
            args: %{},
            inputs: ["r2"],
            outputs: ["r3"],
            metadata: %{}
          }
        ],
        registers: %{},
        parallel_groups: [],
        resource_limits: %{},
        metadata: %{}
      }

      breakdown = CostModel.breakdown_by_category(program)

      assert is_map(breakdown)
      # Should have categorized the instructions
      assert map_size(breakdown) > 0

      # Check that categories have valid estimates
      Enum.each(breakdown, fn {_category, data} ->
        assert is_number(data.time_ms)
        assert is_number(data.financial_usd)
      end)
    end
  end

  describe "instruction categories" do
    test "core category instructions" do
      core_ops = [:transform, :aggregate, :branch, :filter]

      for op <- core_ops do
        instruction = %Instruction{
          id: "test",
          op: op,
          node_id: "n",
          args: %{},
          inputs: [],
          outputs: [],
          metadata: %{}
        }

        estimate = CostModel.estimate_instruction(instruction)
        # Core operations should be fast
        assert estimate.time_ms <= 500
        # Core operations typically don't make API calls
        assert estimate.api_calls == 0
      end
    end

    test "io_crawling category instructions" do
      io_ops = [:http_fetch, :web_scrape, :crawl_page, :fetch_document]

      for op <- io_ops do
        instruction = %Instruction{
          id: "test",
          op: op,
          node_id: "n",
          args: %{},
          inputs: [],
          outputs: [],
          metadata: %{}
        }

        estimate = CostModel.estimate_instruction(instruction)
        # IO operations involve network
        assert estimate.network_bytes > 0 or estimate.api_calls > 0
      end
    end

    test "llm_ai category instructions" do
      llm_ops = [:llm_inference, :llm_extract, :llm_classify, :llm_summarize]

      for op <- llm_ops do
        instruction = %Instruction{
          id: "test",
          op: op,
          node_id: "n",
          args: %{},
          inputs: [],
          outputs: [],
          metadata: %{}
        }

        estimate = CostModel.estimate_instruction(instruction)
        # LLM operations use tokens
        assert estimate.llm_tokens.input > 0 or estimate.llm_tokens.output > 0
        # LLM operations have financial cost
        assert estimate.financial_usd > 0
      end
    end
  end

  describe "Estimate struct" do
    test "creates valid estimate with defaults" do
      estimate = %Estimate{time_ms: 100}

      assert estimate.time_ms == 100
      assert estimate.llm_tokens == %{input: 0, output: 0}
      assert estimate.api_calls == 0
      assert estimate.memory_bytes == 0
      assert estimate.network_bytes == 0
      assert estimate.financial_usd == 0.0
      assert estimate.confidence == 0.8
      assert estimate.breakdown == nil
    end

    test "creates estimate with all fields" do
      estimate = %Estimate{
        time_ms: 5000,
        llm_tokens: %{input: 1000, output: 500},
        api_calls: 5,
        memory_bytes: 1_048_576,
        network_bytes: 512_000,
        financial_usd: 0.15,
        confidence: 0.92,
        breakdown: %{core: %{time_ms: 100}}
      }

      assert estimate.time_ms == 5000
      assert estimate.llm_tokens.input == 1000
      assert estimate.llm_tokens.output == 500
      assert estimate.api_calls == 5
      assert estimate.memory_bytes == 1_048_576
      assert estimate.network_bytes == 512_000
      assert estimate.financial_usd == 0.15
      assert estimate.confidence == 0.92
      assert is_map(estimate.breakdown)
    end
  end

  describe "integration with Compiler" do
    test "compile attaches cost estimate to program" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = PVM.Compiler.compile(ir_case)

      # Compiler should attach cost estimate
      assert program.metadata[:cost_estimate]
      cost = program.metadata.cost_estimate

      assert is_number(cost.estimated_time_ms)
      assert is_number(cost.estimated_cost_usd)
      assert is_number(cost.estimated_api_calls)
      assert is_map(cost.estimated_llm_tokens)
      assert is_number(cost.cost_confidence)
    end

    test "compile_with_estimate returns both program and estimate" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program, estimate} = PVM.Compiler.compile_with_estimate(ir_case)

      assert %Program{} = program
      assert %Estimate{} = estimate
      assert estimate.time_ms > 0
    end

    test "validate_budget returns :ok when within budget" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = PVM.Compiler.compile(ir_case)

      # Set very high budget
      assert :ok = PVM.Compiler.validate_budget(program, max_cost_usd: 1000.0, max_time_ms: 10_000_000)
    end

    test "validate_budget returns error when cost exceeds budget" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = PVM.Compiler.compile(ir_case)

      # Set very low cost budget
      assert {:error, :cost_budget_exceeded} = PVM.Compiler.validate_budget(program, max_cost_usd: 0.0001)
    end

    test "validate_budget returns error when time exceeds budget" do
      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = PVM.Compiler.compile(ir_case)

      # Set very low time budget
      assert {:error, :time_budget_exceeded} = PVM.Compiler.validate_budget(program, max_time_ms: 1)
    end
  end
end
