#!/usr/bin/env elixir

# Pipeline Generator Tool
# Creates pipeline specifications from command workflows
#
# Usage:
#   elixir .aiad/tools/generate-pipeline.exs <pipeline-name>
#   elixir .aiad/tools/generate-pipeline.exs strategic-mission
#
# Options:
#   --dry-run        Show what would be created without writing files
#   --force          Overwrite existing pipeline files
#   --from-commands  Generate from command sequence
#   --interactive    Interactive pipeline builder

defmodule PipelineGenerator do
  @moduledoc """
  Generates pipeline specifications for multi-step workflows.

  Pipelines define:
  - Sequential or parallel execution steps
  - Dependencies between steps
  - Conditional execution logic
  - Error handling and rollback
  - Quality gate enforcement

  Generates:
  - Properly formatted .pipe.md file
  - Machine-readable pipeline-spec YAML block
  - Execution graph with dependencies
  - Comprehensive workflow documentation
  """

  @aiad_pipelines_dir ".aiad/pipelines"
  @aiad_commands_dir ".aiad/commands"

  def main(args) do
    {opts, args, _} = OptionParser.parse(args,
      switches: [
        dry_run: :boolean,
        force: :boolean,
        from_commands: :string,
        interactive: :boolean
      ],
      aliases: [d: :dry_run, f: :force, i: :interactive]
    )

    cond do
      opts[:interactive] ->
        interactive_builder(opts)

      opts[:from_commands] ->
        generate_from_commands(opts[:from_commands], opts)

      length(args) == 0 ->
        print_usage()
        System.halt(1)

      true ->
        pipeline_name = List.first(args)
        generate_pipeline(pipeline_name, opts)
    end
  end

  defp generate_pipeline(pipeline_name, opts) do
    IO.puts("\n🔄 Generating pipeline: #{pipeline_name}")

    # Infer pipeline type and create appropriate structure
    pipeline_info = infer_pipeline_structure(pipeline_name)

    generate_pipeline_file(pipeline_info, opts)
  end

  defp infer_pipeline_structure(pipeline_name) do
    # Infer pipeline structure based on name patterns
    %{
      id: pipeline_name,
      name: format_pipeline_name(pipeline_name),
      description: infer_description(pipeline_name),
      category: infer_category(pipeline_name),
      steps: infer_steps(pipeline_name),
      dependencies: [],
      agent: infer_primary_agent(pipeline_name),
      estimated_duration: "10-30 minutes",
      priority: "normal"
    }
  end

  defp generate_from_commands(command_list, opts) do
    IO.puts("\n🔄 Generating pipeline from command sequence")

    commands = String.split(command_list, ",") |> Enum.map(&String.trim/1)

    IO.puts("📋 Commands in sequence:")
    Enum.each(commands, fn cmd -> IO.puts("   1. #{cmd}") end)

    pipeline_name = Enum.join(commands, "-")

    pipeline_info = %{
      id: pipeline_name,
      name: "Multi-Step Workflow: #{Enum.join(commands, " → ")}",
      description: "Sequential execution of: #{Enum.join(commands, ", ")}",
      category: "workflow",
      steps: Enum.with_index(commands, 1) |> Enum.map(fn {cmd, idx} ->
        %{
          id: "step_#{idx}",
          action: "Execute command: #{cmd}",
          command: cmd,
          condition: if(idx == 1, do: nil, else: "step_#{idx - 1}.success")
        }
      end),
      dependencies: commands,
      agent: "workflow-coordinator",
      estimated_duration: "#{length(commands) * 5}-#{length(commands) * 10} minutes",
      priority: "normal"
    }

    generate_pipeline_file(pipeline_info, opts)
  end

  defp interactive_builder(opts) do
    IO.puts("\n🎯 Interactive Pipeline Builder\n")

    pipeline_name = prompt("Pipeline name (e.g., 'strategic-mission')")
    description = prompt("Description")
    category = prompt("Category (workflow/strategic/development/intelligence/operations)")
    agent = prompt("Primary agent (e.g., 'supreme-commander')")

    IO.puts("\n📋 Steps (enter empty line to finish):")
    steps = collect_steps([])

    pipeline_info = %{
      id: pipeline_name,
      name: format_pipeline_name(pipeline_name),
      description: description,
      category: category,
      steps: steps,
      dependencies: extract_dependencies(steps),
      agent: agent,
      estimated_duration: prompt("Estimated duration (e.g., '10-30 minutes')"),
      priority: prompt("Priority (critical/high/normal/low)")
    }

    IO.puts("\n📄 Pipeline Summary:")
    IO.puts("   Name: #{pipeline_info.name}")
    IO.puts("   Steps: #{length(steps)}")
    IO.puts("   Dependencies: #{length(pipeline_info.dependencies)}")

    if prompt_confirm("\nGenerate this pipeline?") do
      generate_pipeline_file(pipeline_info, opts)
    else
      IO.puts("❌ Cancelled")
    end
  end

  defp collect_steps(steps) do
    step_num = length(steps) + 1
    step_action = prompt("Step #{step_num} action (empty to finish)", allow_empty: true)

    if step_action == "" do
      steps
    else
      step_condition = prompt("  Condition (empty for none)", allow_empty: true)

      step = %{
        id: "step_#{step_num}",
        action: step_action,
        condition: if(step_condition == "", do: nil, else: step_condition)
      }

      collect_steps(steps ++ [step])
    end
  end

  defp extract_dependencies(steps) do
    steps
    |> Enum.flat_map(fn step ->
      case step[:condition] do
        nil -> []
        condition -> Regex.scan(~r/([a-z_]+)\./, condition) |> Enum.map(fn [_, dep] -> dep end)
      end
    end)
    |> Enum.uniq()
  end

  defp format_pipeline_name(pipeline_id) do
    pipeline_id
    |> String.split("-")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
    |> Kernel.<>(" Pipeline")
  end

  defp infer_description(pipeline_name) do
    cond do
      String.contains?(pipeline_name, "strategic") ->
        "Multi-phase strategic mission execution with quality gates and rollback safety"

      String.contains?(pipeline_name, "development") ->
        "Complete development workflow from code generation to deployment"

      String.contains?(pipeline_name, "investigation") ->
        "Comprehensive OSINT investigation with epistemic analysis"

      String.contains?(pipeline_name, "deployment") ->
        "Zero-downtime deployment with health checks and rollback"

      String.contains?(pipeline_name, "testing") ->
        "Comprehensive testing suite with coverage and quality gates"

      true ->
        "Multi-step workflow with automated execution and validation"
    end
  end

  defp infer_category(pipeline_name) do
    cond do
      String.contains?(pipeline_name, "strategic") -> "strategic"
      String.contains?(pipeline_name, "development") -> "development"
      String.contains?(pipeline_name, "investigation") -> "intelligence"
      String.contains?(pipeline_name, "deployment") -> "operations"
      String.contains?(pipeline_name, "testing") -> "quality"
      true -> "workflow"
    end
  end

  defp infer_steps(pipeline_name) do
    case infer_category(pipeline_name) do
      "strategic" ->
        [
          %{id: "plan", action: "Generate strategic mission plan", condition: nil},
          %{id: "validate", action: "Validate plan against quality gates", condition: "plan.success"},
          %{id: "execute", action: "Execute mission phases", condition: "validate.success"},
          %{id: "verify", action: "Verify mission objectives achieved", condition: "execute.success"},
          %{id: "report", action: "Generate mission report", condition: "verify.success"}
        ]

      "development" ->
        [
          %{id: "code", action: "Generate code implementation", condition: nil},
          %{id: "test", action: "Run test suite", condition: "code.success"},
          %{id: "review", action: "Code review and quality checks", condition: "test.success"},
          %{id: "integrate", action: "Integration testing", condition: "review.success"}
        ]

      "intelligence" ->
        [
          %{id: "collect", action: "OSINT data collection", condition: nil},
          %{id: "analyze", action: "Epistemic analysis", condition: "collect.success"},
          %{id: "correlate", action: "Cross-reference and correlation", condition: "analyze.success"},
          %{id: "report", action: "Generate intelligence report", condition: "correlate.success"}
        ]

      "operations" ->
        [
          %{id: "prepare", action: "Prepare deployment artifacts", condition: nil},
          %{id: "validate", action: "Validate deployment readiness", condition: "prepare.success"},
          %{id: "deploy", action: "Execute deployment", condition: "validate.success"},
          %{id: "verify", action: "Health checks and verification", condition: "deploy.success"}
        ]

      _ ->
        [
          %{id: "step_1", action: "Execute primary workflow step", condition: nil},
          %{id: "step_2", action: "Validation and quality gates", condition: "step_1.success"},
          %{id: "step_3", action: "Finalization and reporting", condition: "step_2.success"}
        ]
    end
  end

  defp infer_primary_agent(pipeline_name) do
    cond do
      String.contains?(pipeline_name, "strategic") -> "supreme-commander"
      String.contains?(pipeline_name, "development") -> "code-specialist"
      String.contains?(pipeline_name, "investigation") -> "investigation-coordinator"
      String.contains?(pipeline_name, "deployment") -> "deployment-specialist"
      String.contains?(pipeline_name, "testing") -> "test-specialist"
      true -> "workflow-coordinator"
    end
  end

  defp generate_pipeline_file(pipeline_info, opts) do
    output_path = Path.join(@aiad_pipelines_dir, "#{pipeline_info.id}.pipe.md")

    if File.exists?(output_path) and not opts[:force] do
      IO.puts("⚠️  File already exists: #{output_path}")
      IO.puts("   Use --force to overwrite")
      return {:error, :exists}
    end

    content = generate_pipeline_markdown(pipeline_info)

    if opts[:dry_run] do
      IO.puts("\n📄 Would create: #{output_path}")
      IO.puts("   Size: #{byte_size(content)} bytes")
      IO.puts("   Steps: #{length(pipeline_info.steps)}")
      {:ok, :dry_run}
    else
      case File.write(output_path, content) do
        :ok ->
          IO.puts("✅ Created: #{output_path}")
          {:ok, output_path}

        {:error, reason} ->
          IO.puts("❌ Failed to write #{output_path}: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  defp generate_pipeline_markdown(info) do
    """
    # #{info.name}

    **Category**: #{info.category}
    **Primary Agent**: #{info.agent}
    **Estimated Duration**: #{info.estimated_duration}
    **Priority**: #{info.priority}

    ## Description

    #{info.description}

    ## Pipeline Specification

    ```pipeline-spec yaml
    pipeline-spec:
      name: #{info.name}
      id: #{info.id}
      version: 1.0.0
      category: #{info.category}
      agent: #{info.agent}
      estimated_duration: #{info.estimated_duration}
      priority: #{info.priority}

      steps:
    #{Enum.map_join(info.steps, "\n", fn step ->
      """
          - id: #{step.id}
            action: "#{step.action}"
      #{if step[:command], do: "      command: #{step.command}", else: ""}
      #{if step.condition, do: "      condition: #{step.condition}", else: ""}
      """
    end)}

      dependencies:
    #{if length(info.dependencies) > 0 do
      Enum.map_join(info.dependencies, "\n", fn dep -> "    - #{dep}" end)
    else
      "    []"
    end}

      error_handling:
        strategy: rollback_on_failure
        retry_policy: exponential_backoff
        max_retries: 3

      quality_gates:
        - zero_warnings
        - all_tests_pass
        - security_scan_clean

      metadata:
        generated_by: aiad-pipeline-generator
        generated_at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    ```

    ## Execution Flow

    #{generate_execution_flow_diagram(info.steps)}

    ## Steps Detail

    #{Enum.map_join(info.steps, "\n\n", fn step ->
      """
      ### Step #{String.replace(step.id, "_", " ") |> String.capitalize()}

      **Action**: #{step.action}
      #{if step.condition, do: "**Condition**: `#{step.condition}`", else: "**Condition**: Always execute"}
      #{if step[:command], do: "**Command**: `#{step.command}`", else: ""}

      **Success Criteria**:
      - Step completes without errors
      - Quality gates pass
      - Output validates successfully
      """
    end)}

    ## Error Handling

    **Strategy**: Rollback on failure
    - Each step validates before proceeding
    - Failed steps trigger automatic rollback
    - Maximum 3 retry attempts with exponential backoff
    - Comprehensive error reporting

    ## Quality Gates

    - Zero compilation warnings
    - All tests pass
    - Security scan clean
    - Performance benchmarks met
    - Documentation updated

    ## Integration

    This pipeline integrates with:
    - AIAD ecosystem via manifest.toml
    - Primary agent: #{info.agent}
    - Command execution system
    - Quality gate enforcement
    - Telemetry and monitoring

    ## Usage

    Execute this pipeline via:
    ```bash
    # Through command system
    /execute-pipeline #{info.id}

    # Direct execution (future)
    ./.aiad/bin/aiad run-pipeline #{info.id}
    ```

    ---

    **Generated by**: AIAD Pipeline Generator
    **Last Updated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    """
  end

  defp generate_execution_flow_diagram(steps) do
    """
    ```mermaid
    graph TD
    #{Enum.map_join(steps, "\n", fn step ->
      if step.condition do
        deps = extract_step_dependencies(step.condition)
        Enum.map_join(deps, "\n", fn dep -> "    #{dep} -->|success| #{step.id}[#{step.action}]" end)
      else
        "    start([Start]) --> #{step.id}[#{step.action}]"
      end
    end)}
    #{List.last(steps).id} --> finish([Complete])
    ```
    """
  end

  defp extract_step_dependencies(condition) do
    Regex.scan(~r/([a-z_0-9]+)\.success/, condition)
    |> Enum.map(fn [_, dep] -> dep end)
    |> Enum.uniq()
  end

  defp prompt(message, opts \\ []) do
    IO.write("#{message}: ")
    input = IO.gets("") |> String.trim()

    if input == "" and not opts[:allow_empty] do
      IO.puts("  (required)")
      prompt(message, opts)
    else
      input
    end
  end

  defp prompt_confirm(message) do
    IO.write("#{message} [y/N]: ")
    response = IO.gets("") |> String.trim() |> String.downcase()
    response == "y" or response == "yes"
  end

  defp print_usage do
    IO.puts("""

    🔧 AIAD Pipeline Generator Tool

    Create pipeline specifications for multi-step workflows

    Usage:
      elixir .aiad/tools/generate-pipeline.exs <pipeline-name> [options]
      elixir .aiad/tools/generate-pipeline.exs --interactive
      elixir .aiad/tools/generate-pipeline.exs --from-commands "cmd1,cmd2,cmd3"

    Options:
      --dry-run, -d            Show what would be created without writing files
      --force, -f              Overwrite existing pipeline files
      --interactive, -i        Interactive pipeline builder
      --from-commands <list>   Generate from comma-separated command sequence

    Examples:
      # Generate strategic mission pipeline
      elixir .aiad/tools/generate-pipeline.exs strategic-mission

      # Interactive builder
      elixir .aiad/tools/generate-pipeline.exs --interactive

      # From command sequence
      elixir .aiad/tools/generate-pipeline.exs --from-commands "code,test,review,deploy"

      # Dry run
      elixir .aiad/tools/generate-pipeline.exs development-workflow --dry-run

    Output:
      Creates .pipe.md files in .aiad/pipelines/ directory

    """)
  end
end

# Run the generator
PipelineGenerator.main(System.argv())
