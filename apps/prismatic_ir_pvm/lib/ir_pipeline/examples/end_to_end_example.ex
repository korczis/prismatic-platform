defmodule IRPipeline.Examples.EndToEndExample do
  @moduledoc """
  Comprehensive end-to-end examples demonstrating the HIR → MIR → LIR → PVM pipeline.

  ## Examples Included

  1. **Email Security Investigation** - Comprehensive OSINT investigation
  2. **Quick Person Lookup** - Fast, targeted search
  3. **Company Due Diligence** - Multi-hop entity expansion
  4. **Direct HIR Execution** - Building HIR manually
  5. **Pipeline Introspection** - Cost estimation without execution
  6. **Mycelium Coordination** - Multi-agent coordination example
  7. **Stage-by-Stage Execution** - Educational pipeline walkthrough

  ## Extended Instruction Examples

  For detailed examples of the 22 new PVM instructions (IO/Crawling and Extraction/Parsing),
  see `IRPipeline.Examples.ExtendedInstructionsExample`:

  ```elixir
  # Run all extended instruction examples
  IRPipeline.Examples.ExtendedInstructionsExample.run_all()

  # Run specific examples
  IRPipeline.Examples.ExtendedInstructionsExample.web_scraping_pipeline()
  IRPipeline.Examples.ExtendedInstructionsExample.browser_automation_example()
  IRPipeline.Examples.ExtendedInstructionsExample.api_integration_example()
  ```

  ## Usage

  ```elixir
  # Run all examples
  IRPipeline.Examples.EndToEndExample.run_all()

  # Run specific example
  IRPipeline.Examples.EndToEndExample.email_security_investigation()
  ```
  """

  require Logger

  alias HIR.Workflow
  alias IRPipeline

  @doc """
  Runs all examples in sequence.
  """
  def run_all do
    Logger.info("=== Running End-to-End IR Pipeline Examples ===\n")

    examples = [
      {"Email Security Investigation", &email_security_investigation/0},
      {"Quick Person Lookup", &quick_person_lookup/0},
      {"Direct HIR Execution", &direct_hir_execution/0},
      {"Pipeline Introspection", &pipeline_introspection/0},
      {"Mycelium Coordination", &mycelium_coordination_example/0}
    ]

    Enum.each(examples, fn {name, fun} ->
      Logger.info("\n--- Example: #{name} ---")

      case fun.() do
        {:ok, result} ->
          Logger.info("✅ Success: #{inspect(result, limit: 3)}")

        {:error, reason} ->
          Logger.error("❌ Failed: #{inspect(reason)}")
      end

      # Educational delay between examples - receive/after pattern
      # Demonstrates non-blocking timing in production code
      receive do
        :never -> :ok
      after
        1000 -> :ok
      end
    end)

    Logger.info("\n=== All Examples Complete ===")
  end

  # ============================================================================
  # Example 1: Email Security Investigation (Comprehensive Strategy)
  # ============================================================================

  @doc """
  Comprehensive email security investigation using natural language intent.

  This demonstrates:
  - Natural language → HIR conversion
  - Strategy-based MIR compilation (:comprehensive)
  - Full pipeline execution
  - Result interpretation
  """
  def email_security_investigation do
    intent = "Investigate email target@example.com for security risks and connections"

    opts = [
      strategy: :comprehensive,
      inputs: [email: "target@example.com"],
      constraints: %{
        max_cost_usd: 5.0,
        max_time_ms: 300_000,
        required_confidence: 0.8
      }
    ]

    Logger.info("Intent: #{intent}")
    Logger.info("Strategy: comprehensive")
    Logger.info("Constraints: #{inspect(Map.get(opts, :constraints))}")

    case IRPipeline.execute_from_intent(intent, opts) do
      {:ok, results} ->
        Logger.info("Investigation completed successfully!")
        Logger.info("Results: #{inspect(results, limit: 5, printable_limit: 200)}")
        {:ok, results}

      {:error, {stage, reason}} ->
        Logger.error("Failed at stage #{stage}: #{inspect(reason)}")
        {:error, {stage, reason}}
    end
  end

  # ============================================================================
  # Example 2: Quick Person Lookup (Quick Strategy)
  # ============================================================================

  @doc """
  Quick person lookup using fast, shallow investigation strategy.

  This demonstrates:
  - Strategy impact on MIR operations (:quick vs :comprehensive)
  - Cost/time optimization
  - Minimal data collection
  """
  def quick_person_lookup do
    intent = "Find basic information about John Doe"

    opts = [
      strategy: :quick,
      inputs: [person_name: "John Doe"],
      constraints: %{
        max_cost_usd: 0.50,
        max_time_ms: 30_000
      }
    ]

    Logger.info("Intent: #{intent}")
    Logger.info("Strategy: quick (optimized for speed)")

    case IRPipeline.execute_from_intent(intent, opts) do
      {:ok, results} ->
        Logger.info("Quick lookup completed!")
        {:ok, results}

      {:error, reason} ->
        Logger.error("Quick lookup failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Example 3: Direct HIR Execution
  # ============================================================================

  @doc """
  Builds HIR.Workflow manually and executes through pipeline.

  This demonstrates:
  - Direct HIR construction
  - Custom input/output specifications
  - Fine-grained control over workflow
  """
  def direct_hir_execution do
    Logger.info("Building HIR.Workflow manually...")

    hir = %Workflow{
      id: "hir-manual-example",
      version: "1.0.0",
      goal: "Investigate email for breaches and reputation",
      description: "Manually constructed HIR for demonstration",
      strategy: :targeted,
      constraints: %{
        max_cost_usd: 2.0,
        max_time_ms: 60_000
      },
      inputs: [
        %{
          name: "email",
          type: :email_address,
          value: "demo@example.com",
          required: true
        }
      ],
      outputs: [
        %{
          name: "breach_report",
          type: :json,
          description: "Known data breaches"
        },
        %{
          name: "reputation_score",
          type: :score,
          description: "Email reputation (0.0-1.0)"
        }
      ],
      metadata: %{
        author: :human,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        tags: ["manual", "example"],
        priority: :medium
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("HIR created: #{hir.id}")
    Logger.info("Compiling HIR → MIR → LIR → PVM...")

    with {:ok, mir} <- IRPipeline.compile_hir_to_mir(hir),
         {:ok, lir} <- IRPipeline.compile_mir_to_lir(mir),
         {:ok, pvm} <- IRPipeline.compile_lir_to_pvm(lir) do
      Logger.info("Compilation successful!")
      Logger.info("MIR: #{mir.id} (#{length(mir.operations)} operations)")
      Logger.info("LIR: #{lir.id} (#{length(lir.nodes)} nodes)")
      Logger.info("PVM: compiled successfully")

      # Execute (would normally execute here)
      {:ok, %{hir: hir, mir: mir, lir: lir, pvm: pvm}}
    end
  end

  # ============================================================================
  # Example 4: Pipeline Introspection (Cost Estimation)
  # ============================================================================

  @doc """
  Demonstrates pipeline introspection for cost estimation without execution.

  This demonstrates:
  - Compilation without execution
  - Cost/time estimation
  - Budget validation
  """
  def pipeline_introspection do
    intent = "Deep investigation of person connections and business relationships"

    opts = [
      strategy: :comprehensive,
      inputs: [person_name: "Jane Smith"],
      constraints: %{
        max_cost_usd: 10.0,
        max_time_ms: 600_000
      }
    ]

    Logger.info("Estimating cost without execution...")

    case IRPipeline.estimate(intent, opts) do
      {:ok, estimate} ->
        Logger.info("Cost Estimation:")
        Logger.info("  Total Cost: $#{estimate.cost_usd}")
        Logger.info("  Estimated Time: #{estimate.time_ms}ms")
        Logger.info("  Operation Count: #{estimate.operation_count}")
        Logger.info("  Within Budget: #{estimate.within_budget}")
        Logger.info("  Within Time: #{estimate.within_time}")

        if estimate.within_budget and estimate.within_time do
          Logger.info("✅ Investigation is feasible within constraints")
        else
          Logger.warning("⚠️  Investigation exceeds constraints")
        end

        {:ok, estimate}

      {:error, reason} ->
        Logger.error("Estimation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Example 5: Mycelium Coordination
  # ============================================================================

  @doc """
  Demonstrates full pipeline with mycelium multi-agent coordination.

  This demonstrates:
  - AgentSociety coordination
  - MCPBridge communication
  - ResourceOptimizer allocation
  - Signal propagation
  """
  def mycelium_coordination_example do
    intent = "Investigate company ACME Corp for connections and risks"

    opts = [
      strategy: :comprehensive,
      inputs: [company_name: "ACME Corp"],
      constraints: %{
        max_cost_usd: 15.0,
        max_time_ms: 900_000,
        max_depth: 3
      }
    ]

    Logger.info("Executing with mycelium coordination...")
    Logger.info("This will coordinate across AgentSociety, MCPBridge, and ResourceOptimizer")

    case IRPipeline.execute_with_mycelium(intent, opts) do
      {:ok, %{results: results, coordination_id: coord_id}} ->
        Logger.info("✅ Mycelium-coordinated investigation completed!")
        Logger.info("Coordination ID: #{coord_id}")
        Logger.info("Results: #{inspect(results, limit: 3)}")

        # Get resource allocation report
        # Note: Current stub implementation always returns {:ok, resources}
        {:ok, resources} = IRPipeline.MyceliumCoordinator.get_resource_allocation(coord_id)
        Logger.info("Resource Allocation:")
        Logger.info("  #{inspect(resources, limit: 5)}")

        {:ok, %{results: results, coordination_id: coord_id}}

      {:error, reason} ->
        Logger.error("Mycelium-coordinated investigation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Example 6: Stage-by-Stage Execution (Educational)
  # ============================================================================

  @doc """
  Demonstrates each pipeline stage explicitly for educational purposes.
  """
  def stage_by_stage_execution do
    Logger.info("\n=== Stage-by-Stage Pipeline Execution ===\n")

    intent = "Investigate email test@example.com"
    opts = [strategy: :quick, inputs: [email: "test@example.com"]]

    # Stage 1: Intent → HIR
    Logger.info("STAGE 1: Natural Language Intent → HIR")
    {:ok, hir} = IRPipeline.compile_intent_to_hir(intent, opts)
    Logger.info("  HIR ID: #{hir.id}")
    Logger.info("  Goal: #{hir.goal}")
    Logger.info("  Strategy: #{hir.strategy}")
    Logger.info("  Inputs: #{length(hir.inputs)}")
    Logger.info("  Outputs: #{length(hir.outputs)}")

    # Stage 2: HIR → MIR
    Logger.info("\nSTAGE 2: HIR → MIR (Strategy Expansion)")
    {:ok, mir} = IRPipeline.compile_hir_to_mir(hir)
    Logger.info("  MIR ID: #{mir.id}")
    Logger.info("  Phases: #{length(mir.phases)}")
    Logger.info("  Operations: #{length(mir.operations)}")
    Logger.info("  Estimated Cost: $#{mir.cost_estimate.total_cost_usd}")
    Logger.info("  Estimated Time: #{mir.cost_estimate.estimated_time_ms}ms")

    # Stage 3: MIR → LIR
    Logger.info("\nSTAGE 3: MIR → LIR (Phase → DAG Conversion)")
    {:ok, lir} = IRPipeline.compile_mir_to_lir(mir)
    Logger.info("  LIR ID: #{lir.id}")
    Logger.info("  Nodes: #{length(lir.nodes)}")
    Logger.info("  Edges: #{length(lir.edges)}")
    Logger.info("  Outputs: #{length(lir.outputs)}")

    # Stage 4: LIR → PVM
    Logger.info("\nSTAGE 4: LIR → PVM (DAG → Bytecode Compilation)")
    {:ok, pvm} = IRPipeline.compile_lir_to_pvm(lir)
    Logger.info("  PVM compiled successfully")
    Logger.info("  Instructions: #{length(Map.get(pvm, :instructions, []))}")

    # Stage 5: Execute PVM
    Logger.info("\nSTAGE 5: PVM Execution")
    Logger.info("  (Execution would happen here)")

    Logger.info("\n=== Pipeline Complete ===")

    {:ok, %{hir: hir, mir: mir, lir: lir, pvm: pvm}}
  end
end
