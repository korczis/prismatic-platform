defmodule LLM.IRGenerator do
  @moduledoc """
  LLM-powered IR generator with validation and refinement loop.

  This module generates IR (Intermediate Representation) from natural language
  workflow descriptions using an LLM. It includes:

  - Prompt generation
  - LLM interaction (mock/real)
  - JSON parsing
  - IR validation
  - Refinement loop with feedback
  - Metrics tracking

  ## Example Usage

      {:ok, ir_case, metrics} = LLM.IRGenerator.generate(
        "Search for email breaches and reputation data",
        max_iterations: 3
      )

      # metrics contains:
      # - iterations: number of refinement iterations
      # - success: whether generation succeeded
      # - validation_errors: errors encountered
      # - generation_time_ms: total time
  """

  alias IR.{Case, Node, Edge, Validator}
  alias LLM.Prompts

  require Logger

  @type generation_result ::
          {:ok, Case.t(), metrics()} | {:error, String.t(), metrics()}

  @type metrics :: %{
          iterations: non_neg_integer(),
          success: boolean(),
          validation_errors: [[String.t()]],
          generation_time_ms: non_neg_integer(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil
        }

  @doc """
  Generates IR from natural language workflow description.

  Options:
  - `:max_iterations` - Maximum refinement attempts (default: 3)
  - `:llm_client` - LLM client module (default: mock)
  - `:include_examples` - Include few-shot examples (default: true)
  """
  @spec generate(String.t(), keyword()) :: generation_result()
  @doc """
  Executes generate.

    iex> LLM.IRGenerator.generate(arg_1, arg_1)
    result

    iex> LLM.IRGenerator.generate(arg_2, arg_2)
    result

    iex> LLM.IRGenerator.generate(arg_3, arg_3)
    result
  """
  def generate(workflow_description, opts \\ []) do
    max_iterations = Keyword.get(opts, :max_iterations, 3)
    llm_client = Keyword.get(opts, :llm_client, LLM.MockClient)

    metrics = initialize_metrics()

    Logger.info("Starting IR generation for: #{String.slice(workflow_description, 0..50)}...")

    result = generation_loop(workflow_description, llm_client, opts, metrics, max_iterations)

    case result do
      {:ok, ir_case, final_metrics} ->
        Logger.info(
          "IR generation succeeded after #{final_metrics.iterations} iterations in #{final_metrics.generation_time_ms}ms"
        )

        {:ok, ir_case, finalize_metrics(final_metrics, true)}

      {:error, reason, final_metrics} ->
        Logger.error(
          "IR generation failed after #{final_metrics.iterations} iterations: #{reason}"
        )

        {:error, reason, finalize_metrics(final_metrics, false)}
    end
  end

  @doc """
  Generates IR with validation feedback loop.
  """
  @spec generate_with_refinement(String.t(), list()) :: term()
  @doc """
  Executes generate with refinement.

    iex> LLM.IRGenerator.generate_with_refinement(arg_1, arg_1)
    result

    iex> LLM.IRGenerator.generate_with_refinement(arg_2, arg_2)
    result

    iex> LLM.IRGenerator.generate_with_refinement(arg_3, arg_3)
    result
  """
  def generate_with_refinement(workflow_description, opts \\ []) do
    generate(workflow_description, Keyword.put(opts, :max_iterations, 5))
  end

  # Main generation loop with refinement
  defp generation_loop(workflow_description, llm_client, opts, metrics, remaining_iterations) do
    if remaining_iterations <= 0 do
      {:error, "Max iterations reached without valid IR", finalize_metrics(metrics, false)}
    else
      iteration = metrics.iterations + 1
      Logger.debug("Generation iteration #{iteration}")

      prompt = build_generation_prompt(workflow_description, opts, metrics, iteration)

      case llm_client.generate(prompt) do
        {:ok, llm_output} ->
          handle_llm_output(
            llm_output,
            workflow_description,
            llm_client,
            opts,
            metrics,
            iteration,
            remaining_iterations
          )

        {:error, llm_error} ->
          {:error, "LLM generation failed: #{llm_error}", finalize_metrics(metrics, false)}
      end
    end
  end

  defp build_generation_prompt(workflow_description, opts, metrics, iteration) do
    validation_errors =
      if iteration > 1 do
        List.last(metrics.validation_errors) || []
      else
        []
      end

    if validation_errors == [] do
      Prompts.generate_ir_prompt(workflow_description, opts)
    else
      Prompts.refinement_prompt(workflow_description, validation_errors)
    end
  end

  defp handle_llm_output(
         llm_output,
         workflow_description,
         llm_client,
         opts,
         metrics,
         iteration,
         remaining_iterations
       ) do
    case parse_ir_from_json(llm_output) do
      {:ok, ir_case} ->
        handle_parsed_ir(
          ir_case,
          workflow_description,
          llm_client,
          opts,
          metrics,
          iteration,
          remaining_iterations
        )

      {:error, parse_error} ->
        handle_parse_error(
          parse_error,
          workflow_description,
          llm_client,
          opts,
          metrics,
          iteration,
          remaining_iterations
        )
    end
  end

  defp handle_parsed_ir(ir_case, workflow_description, llm_client, opts, metrics, iteration, remaining_iterations) do
    case Validator.validate_comprehensive(ir_case) do
      :ok ->
        {:ok, ir_case, %{metrics | iterations: iteration}}

      {:error, errors} ->
        Logger.warning("Validation errors in iteration #{iteration}: #{inspect(errors)}")

        updated_metrics = %{
          metrics
          | iterations: iteration,
            validation_errors: metrics.validation_errors ++ [errors]
        }

        generation_loop(workflow_description, llm_client, opts, updated_metrics, remaining_iterations - 1)
    end
  end

  defp handle_parse_error(parse_error, workflow_description, llm_client, opts, metrics, iteration, remaining_iterations) do
    Logger.error("Failed to parse LLM output: #{parse_error}")

    updated_metrics = %{
      metrics
      | iterations: iteration,
        validation_errors: metrics.validation_errors ++ [["JSON parsing failed: #{parse_error}"]]
    }

    generation_loop(workflow_description, llm_client, opts, updated_metrics, remaining_iterations - 1)
  end

  # Parse JSON string to IR Case
  defp parse_ir_from_json(json_string) do
    case Jason.decode(json_string) do
      {:ok, data} ->
        try do
          ir_case = map_to_ir_case(data)
          {:ok, ir_case}
        rescue
          error -> {:error, "IR parsing error: #{inspect(error)}"}
        end

      {:error, error} ->
        {:error, "JSON decode error: #{inspect(error)}"}
    end
  end

  # Convert map to IR.Case struct
  defp map_to_ir_case(data) do
    %Case{
      case_id: data["case_id"],
      version: data["version"],
      pilot_scenario: data["pilot_scenario"],
      nodes: Enum.map(data["nodes"], &map_to_node/1),
      edges: Enum.map(data["edges"], &map_to_edge/1),
      outputs: Enum.map(data["outputs"], &map_to_output/1),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: data["metadata"] || %{}
    }
  end

  defp map_to_node(node_data) do
    %Node{
      id: node_data["id"],
      kind: String.to_existing_atom(node_data["kind"]),
      name: node_data["name"],
      description: node_data["description"],
      op: node_data["op"],
      params: node_data["params"] || %{},
      inputs: Enum.map(node_data["inputs"] || [], &map_to_artifact_ref/1),
      outputs: Enum.map(node_data["outputs"] || [], &map_to_artifact_def/1),
      constraints: map_to_constraints(node_data["constraints"]),
      guards: Enum.map(node_data["guards"] || [], &map_to_guard/1),
      tags: node_data["tags"] || []
    }
  end

  defp map_to_edge(edge_data) do
    %Edge{
      from: edge_data["from"],
      to: edge_data["to"],
      artifacts: edge_data["artifacts"],
      kind: String.to_existing_atom(edge_data["kind"] || "data"),
      conditions: edge_data["conditions"]
    }
  end

  defp map_to_output(output_data) do
    %{
      from: output_data["from"],
      artifact: output_data["artifact"]
    }
  end

  defp map_to_artifact_ref(artifact_data) do
    %{
      from: artifact_data["from"],
      artifact: artifact_data["artifact"],
      type: String.to_existing_atom(artifact_data["type"])
    }
  end

  defp map_to_artifact_def(artifact_data) do
    %{
      artifact: artifact_data["artifact"],
      type: String.to_existing_atom(artifact_data["type"])
    }
  end

  defp map_to_constraints(constraints_data) do
    %{
      timeout_ms: constraints_data["timeout_ms"],
      max_retries: constraints_data["max_retries"],
      required: constraints_data["required"],
      idempotent: constraints_data["idempotent"]
    }
  end

  defp map_to_guard(guard_data) do
    %{
      condition: guard_data["condition"],
      on_fail: guard_data["on_fail"]
    }
  end

  defp initialize_metrics do
    %{
      iterations: 0,
      success: false,
      validation_errors: [],
      generation_time_ms: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      completed_at: nil
    }
  end

  defp finalize_metrics(metrics, success) do
    completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = DateTime.diff(completed_at, metrics.started_at, :millisecond)

    %{
      metrics
      | success: success,
        completed_at: completed_at,
        generation_time_ms: duration_ms
    }
  end
end
