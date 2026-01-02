defmodule HIR.Compiler do
  @moduledoc """
  HIR to MIR Compiler - Strategy Expansion and Planning.

  The HIR Compiler transforms high-level user intent into mid-level execution plans.
  This is where strategy-specific knowledge is applied to generate concrete execution phases.

  ## Compilation Process

  ```
  HIR.Workflow (Intent + Strategy)
       ↓
  Strategy Expansion (apply strategy rules)
       ↓
  Phase Planning (organize into phases)
       ↓
  Operation Generation (create concrete operations)
       ↓
  Type Inference (infer operation types)
       ↓
  MIR.Plan (Execution Plan)
  ```

  ## Strategy Rules

  Each strategy has different compilation rules:

  **:comprehensive** - Deep investigation with all sources
  - Data Collection Phase: All available sources in parallel
  - Analysis Phase: Cross-reference and correlate
  - Expansion Phase: Follow all entity relationships
  - Synthesis Phase: Build complete graph

  **:quick** - Fast, shallow investigation
  - Data Collection Phase: Primary sources only, parallel
  - Analysis Phase: Basic risk assessment
  - Synthesis Phase: Summary report

  **:cost_optimized** - Minimize API costs
  - Data Collection Phase: Free sources first, premium on-demand
  - Analysis Phase: Cache-first, compute second
  - Synthesis Phase: Minimal storage

  **:stealth** - Minimize footprint
  - Data Collection Phase: Passive sources only, sequential
  - Analysis Phase: Local processing only
  - Synthesis Phase: Ephemeral storage

  ## Examples

  ```elixir
  # Comprehensive email investigation
  hir = %HIR.Workflow{
    goal: "Investigate email security",
    strategy: :comprehensive,
    inputs: [%{name: "email", type: :email_address, value: "target@example.com"}],
    outputs: [%{name: "risk_report", type: :risk_report}]
  }

  {:ok, mir} = HIR.Compiler.compile_to_mir(hir)

  # mir.phases = [
  #   %{id: "p1", name: "Data Collection", parallel: true},
  #   %{id: "p2", name: "Analysis", parallel: false},
  #   %{id: "p3", name: "Expansion", parallel: true},
  #   %{id: "p4", name: "Synthesis", parallel: false}
  # ]
  ```
  """

  alias HIR.Workflow
  alias MIR.Plan

  require Logger

  @doc """
  Compiles HIR Workflow to MIR Plan.

  Returns `{:ok, mir_plan}` or `{:error, reason}`.
  """
  @spec compile_to_mir(Workflow.t()) :: {:ok, Plan.t()} | {:error, String.t()}
  @doc """
  Executes compile to mir.

    iex> HIR.Compiler.compile_to_mir(match_1)
    result

    iex> HIR.Compiler.compile_to_mir(match_2)
    result

    iex> HIR.Compiler.compile_to_mir(match_3)
    result
  """
  def compile_to_mir(%Workflow{} = workflow) do
    Logger.info("Compiling HIR to MIR: #{workflow.id} (strategy: #{workflow.strategy})")

    with {:ok, phases} <- generate_phases(workflow),
         {:ok, operations} <- generate_operations(workflow, phases),
         {:ok, type_constraints} <- infer_type_constraints(operations),
         {:ok, cost_estimate} <- estimate_cost(operations, workflow.constraints) do
      mir_plan = %Plan{
        id: "mir-#{workflow.id}",
        version: workflow.version,
        hir_id: workflow.id,
        strategy: workflow.strategy,
        phases: phases,
        operations: operations,
        type_constraints: type_constraints,
        cost_estimate: cost_estimate,
        metadata: %{
          compiled_at: PrismaticStorage.Core.DeterministicIds.compiled_at(workflow),
          compiler_version: "1.0.0",
          hir_goal: workflow.goal
        }
      }

      Logger.info("MIR compilation successful: #{mir_plan.id} (#{length(operations)} operations)")
      {:ok, mir_plan}
    else
      {:error, reason} ->
        Logger.error("MIR compilation failed: #{reason}")
        {:error, reason}
    end
  end

  # Phase Generation - Strategy-specific

  defp generate_phases(%Workflow{strategy: :comprehensive} = _workflow) do
    phases = [
      %{
        id: "p1_collection",
        name: "Data Collection",
        description: "Gather data from all available sources",
        parallel: true,
        required: true
      },
      %{
        id: "p2_analysis",
        name: "Analysis",
        description: "Cross-reference and correlate collected data",
        parallel: false,
        required: true
      },
      %{
        id: "p3_expansion",
        name: "Entity Expansion",
        description: "Follow entity relationships and expand graph",
        parallel: true,
        required: false
      },
      %{
        id: "p4_synthesis",
        name: "Synthesis",
        description: "Build final reports and knowledge graph",
        parallel: false,
        required: true
      }
    ]

    {:ok, phases}
  end

  defp generate_phases(%Workflow{strategy: :quick}) do
    phases = [
      %{
        id: "p1_collection",
        name: "Quick Data Collection",
        description: "Gather data from primary sources only",
        parallel: true,
        required: true
      },
      %{
        id: "p2_analysis",
        name: "Quick Analysis",
        description: "Basic risk assessment",
        parallel: false,
        required: true
      },
      %{
        id: "p3_synthesis",
        name: "Summary",
        description: "Generate summary report",
        parallel: false,
        required: true
      }
    ]

    {:ok, phases}
  end

  defp generate_phases(%Workflow{strategy: :cost_optimized}) do
    phases = [
      %{
        id: "p1_free_sources",
        name: "Free Source Collection",
        description: "Gather data from free sources first",
        parallel: true,
        required: true
      },
      %{
        id: "p2_analysis",
        name: "Gap Analysis",
        description: "Identify what premium sources are needed",
        parallel: false,
        required: true
      },
      %{
        id: "p3_premium_sources",
        name: "Premium Source Collection",
        description: "Gather data from premium sources (if needed)",
        parallel: true,
        required: false
      },
      %{
        id: "p4_synthesis",
        name: "Synthesis",
        description: "Build final report with cost tracking",
        parallel: false,
        required: true
      }
    ]

    {:ok, phases}
  end

  defp generate_phases(%Workflow{strategy: :stealth}) do
    phases = [
      %{
        id: "p1_passive_collection",
        name: "Passive Data Collection",
        description: "Gather data from passive sources only (no active probing)",
        parallel: false,
        required: true
      },
      %{
        id: "p2_local_analysis",
        name: "Local Analysis",
        description: "Process data locally without external calls",
        parallel: false,
        required: true
      },
      %{
        id: "p3_ephemeral_synthesis",
        name: "Ephemeral Synthesis",
        description: "Generate report without persistent storage",
        parallel: false,
        required: true
      }
    ]

    {:ok, phases}
  end

  defp generate_phases(%Workflow{strategy: strategy}) do
    # Default strategy for time_optimized, quality_optimized, targeted, custom
    phases = [
      %{
        id: "p1_collection",
        name: "Data Collection",
        description: "Gather data from sources (strategy: #{strategy})",
        parallel: true,
        required: true
      },
      %{
        id: "p2_analysis",
        name: "Analysis",
        description: "Analyze collected data",
        parallel: false,
        required: true
      },
      %{
        id: "p3_synthesis",
        name: "Synthesis",
        description: "Build final outputs",
        parallel: false,
        required: true
      }
    ]

    {:ok, phases}
  end

  # Operation Generation - Input-type specific

  defp generate_operations(%Workflow{inputs: inputs} = workflow, phases) do
    # Generate operations based on input types and strategy
    operations =
      Enum.flat_map(inputs, fn input ->
        generate_operations_for_input(input, workflow, phases)
      end)

    # Add synthesis operations for outputs
    synthesis_ops = generate_synthesis_operations(workflow, phases, operations)

    all_operations = operations ++ synthesis_ops

    {:ok, all_operations}
  end

  defp generate_operations_for_input(
         %{type: :email_address, name: input_name} = _input,
         %Workflow{strategy: strategy},
         phases
       ) do
    collection_phase = Enum.find(phases, &String.contains?(&1.id, "collection"))

    base_ops = [
      %{
        id: "op_#{input_name}_breaches",
        phase: collection_phase.id,
        op: :check_email_breaches,
        inputs: [input_name],
        outputs: ["#{input_name}_breaches"],
        type: :osint_check,
        cost_estimate: 0.0,
        time_estimate_ms: 2000
      },
      %{
        id: "op_#{input_name}_reputation",
        phase: collection_phase.id,
        op: :check_email_reputation,
        inputs: [input_name],
        outputs: ["#{input_name}_reputation"],
        type: :osint_check,
        cost_estimate: 0.0,
        time_estimate_ms: 1500
      }
    ]

    # Add more operations for comprehensive strategy
    case strategy do
      :comprehensive ->
        base_ops ++
          [
            %{
              id: "op_#{input_name}_whois",
              phase: collection_phase.id,
              op: :whois_domain,
              inputs: [input_name],
              outputs: ["#{input_name}_whois"],
              type: :osint_check,
              cost_estimate: 0.0,
              time_estimate_ms: 1000
            },
            %{
              id: "op_#{input_name}_social",
              phase: collection_phase.id,
              op: :find_social_profiles,
              inputs: [input_name],
              outputs: ["#{input_name}_social_profiles"],
              type: :osint_check,
              cost_estimate: 0.0,
              time_estimate_ms: 3000
            }
          ]

      _ ->
        base_ops
    end
  end

  defp generate_operations_for_input(
         %{type: :person_name, name: input_name},
         %Workflow{strategy: strategy},
         phases
       ) do
    collection_phase = Enum.find(phases, &String.contains?(&1.id, "collection"))

    base_ops = [
      %{
        id: "op_#{input_name}_search",
        phase: collection_phase.id,
        op: :search_person,
        inputs: [input_name],
        outputs: ["#{input_name}_search_results"],
        type: :osint_check,
        cost_estimate: 0.0,
        time_estimate_ms: 2000
      }
    ]

    case strategy do
      :comprehensive ->
        base_ops ++
          [
            %{
              id: "op_#{input_name}_social",
              phase: collection_phase.id,
              op: :find_social_profiles,
              inputs: [input_name],
              outputs: ["#{input_name}_social_profiles"],
              type: :osint_check,
              cost_estimate: 0.0,
              time_estimate_ms: 3000
            },
            %{
              id: "op_#{input_name}_records",
              phase: collection_phase.id,
              op: :search_public_records,
              inputs: [input_name],
              outputs: ["#{input_name}_public_records"],
              type: :osint_check,
              cost_estimate: 0.50,
              time_estimate_ms: 5000
            }
          ]

      _ ->
        base_ops
    end
  end

  defp generate_operations_for_input(%{type: _type, name: input_name}, _workflow, phases) do
    # Generic operation for other input types
    collection_phase = Enum.find(phases, &String.contains?(&1.id, "collection"))

    [
      %{
        id: "op_#{input_name}_process",
        phase: collection_phase.id,
        op: :process_input,
        inputs: [input_name],
        outputs: ["#{input_name}_processed"],
        type: :transform,
        cost_estimate: 0.0,
        time_estimate_ms: 500
      }
    ]
  end

  defp generate_synthesis_operations(workflow, phases, collection_ops) do
    synthesis_phase = Enum.find(phases, &String.contains?(&1.id, "synthesis"))
    analysis_phase = Enum.find(phases, &String.contains?(&1.id, "analysis"))

    # Collect all outputs from collection operations
    collection_outputs = Enum.flat_map(collection_ops, & &1.outputs)

    analysis_ops =
      if analysis_phase do
        [
          %{
            id: "op_analyze_risk",
            phase: analysis_phase.id,
            op: :analyze_risk,
            inputs: collection_outputs,
            outputs: ["risk_analysis"],
            type: :analysis,
            cost_estimate: 0.0,
            time_estimate_ms: 1000
          }
        ]
      else
        []
      end

    synthesis_ops =
      Enum.map(workflow.outputs, fn output ->
        %{
          id: "op_synthesize_#{output.name}",
          phase: synthesis_phase.id,
          op: :synthesize_output,
          inputs: if(analysis_phase, do: ["risk_analysis"], else: collection_outputs),
          outputs: [output.name],
          type: :synthesis,
          output_type: output.type,
          cost_estimate: 0.0,
          time_estimate_ms: 500
        }
      end)

    analysis_ops ++ synthesis_ops
  end

  # Type Inference

  defp infer_type_constraints(operations) do
    constraints =
      Enum.reduce(operations, %{}, fn op, acc ->
        # Infer output types from operation types
        output_type =
          case op.type do
            :osint_check -> :json
            :analysis -> :json
            :synthesis -> Map.get(op, :output_type, :json)
            _ -> :json
          end

        Enum.reduce(op.outputs, acc, fn output, acc2 ->
          Map.put(acc2, output, {:type, output_type})
        end)
      end)

    {:ok, constraints}
  end

  # Cost Estimation

  defp estimate_cost(operations, constraints) do
    total_cost = Enum.reduce(operations, 0.0, fn op, acc -> acc + op.cost_estimate end)

    total_time = Enum.reduce(operations, 0, fn op, acc -> max(acc, op.time_estimate_ms) end)

    estimate = %{
      total_cost_usd: total_cost,
      estimated_time_ms: total_time,
      operation_count: length(operations),
      within_budget:
        if Map.get(constraints, :max_cost_usd) do
          total_cost <= constraints.max_cost_usd
        else
          true
        end,
      within_time:
        if Map.get(constraints, :max_time_ms) do
          total_time <= constraints.max_time_ms
        else
          true
        end
    }

    {:ok, estimate}
  end
end
