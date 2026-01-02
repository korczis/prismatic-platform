defmodule Mix.Tasks.Pvm.Estimate do
  @shortdoc "Estimates execution cost for IR cases and PVM programs"

  @moduledoc """
  Estimates execution cost for IR cases and PVM programs.

  PVM 3.0 Cost Estimation Tool

  ## Usage

      # Estimate from IR case file
      mix pvm.estimate cases/email_investigation.json

      # Estimate with budget validation
      mix pvm.estimate cases/osint_pipeline.json --max-cost 1.0 --max-time 60000

      # Show detailed breakdown
      mix pvm.estimate cases/complex_case.json --detailed

      # Output as JSON
      mix pvm.estimate cases/case.json --format json

      # Estimate multiple files
      mix pvm.estimate cases/*.json

  ## Options

      --max-cost USD    Maximum allowed cost in USD (validates budget)
      --max-time MS     Maximum allowed time in milliseconds
      --detailed        Show detailed breakdown by category and instruction
      --format FORMAT   Output format: text (default), json, markdown
      --quiet           Only output warnings/errors

  ## Output

  The estimate includes:
  - Total estimated time (ms)
  - Financial cost estimate (USD)
  - API call count
  - LLM token usage (input/output)
  - Memory usage estimate
  - Network transfer estimate
  - Confidence level

  ## Examples

      # Basic estimate
      $ mix pvm.estimate cases/email_osint.json
      Cost Estimate: cases/email_osint.json
      =====================================
      Time: 5.2s
      Cost: $0.0523 USD
      API Calls: 15
      LLM Tokens: 10,234 in / 2,156 out
      Confidence: 78%

      # Budget validation
      $ mix pvm.estimate cases/big_case.json --max-cost 0.10
      ERROR: Estimated cost $0.52 exceeds budget $0.10

      # Detailed breakdown
      $ mix pvm.estimate cases/case.json --detailed
      ...
      Breakdown by Category:
        io_crawling: $0.0312 (60%)
        extraction_parsing: $0.0156 (30%)
        core: $0.0052 (10%)
  """

  use Mix.Task

  alias PVM.{Compiler, CostModel}
  alias PVM.CostModel.Estimate

  @switches [
    max_cost: :float,
    max_time: :integer,
    detailed: :boolean,
    format: :string,
    quiet: :boolean,
    help: :boolean
  ]

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Pvm.Estimate.run(arg_1)
    result

    iex> Mix.Tasks.Pvm.Estimate.run(arg_2)
    result

    iex> Mix.Tasks.Pvm.Estimate.run(arg_3)
    result
  """
  def run(args) do
    {opts, files, _} = OptionParser.parse(args, switches: @switches)

    if Map.get(opts, :help) || files == [] do
      Mix.shell().info(@moduledoc)
      System.halt(0)
    end

    # Start required applications
    Mix.Task.run("app.start", [])

    format = Map.get(opts, :format, "text")
    quiet = Map.get(opts, :quiet, false)

    results =
      files
      |> Enum.flat_map(&expand_glob/1)
      |> Enum.map(&estimate_file(&1, opts, quiet))

    # Output results
    case format do
      "json" -> output_json(results)
      "markdown" -> output_markdown(results)
      _ -> output_text(results, opts)
    end

    # Check for failures
    failures = Enum.filter(results, fn r -> r.status == :error end)

    if failures != [] do
      System.halt(1)
    end
  end

  defp expand_glob(pattern) do
    case Path.wildcard(pattern) do
      [] -> [pattern]
      files -> files
    end
  end

  defp estimate_file(file_path, opts, quiet) do
    unless quiet do
      Mix.shell().info("Estimating: #{file_path}")
    end

    case load_and_compile(file_path) do
      {:ok, program} ->
        {:ok, estimate} = CostModel.estimate_program(program)

        # Budget validation
        budget_result = validate_budget(estimate, opts)

        %{
          file: file_path,
          status: budget_status(budget_result),
          estimate: estimate,
          program: program,
          budget_result: budget_result
        }

      {:error, reason} ->
        %{
          file: file_path,
          status: :error,
          error: reason,
          estimate: nil,
          program: nil,
          budget_result: nil
        }
    end
  end

  defp load_and_compile(file_path) do
    cond do
      String.ends_with?(file_path, ".json") ->
        load_ir_case_json(file_path)

      String.ends_with?(file_path, ".exs") ->
        load_ir_case_script(file_path)

      true ->
        {:error, "Unknown file type. Expected .json or .exs"}
    end
  end

  defp load_ir_case_json(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, data} <- Jason.decode(content),
         {:ok, ir_case} <- build_ir_case_from_json(data),
         {:ok, program} <- Compiler.compile(ir_case) do
      {:ok, program}
    else
      {:error, %Jason.DecodeError{} = e} ->
        {:error, "JSON parse error: #{Exception.message(e)}"}

      {:error, reason} when is_binary(reason) ->
        {:error, reason}

      {:error, reason} ->
        {:error, inspect(reason)}
    end
  end

  defp load_ir_case_script(file_path) do
    try do
      [{module, _}] = Code.compile_file(file_path)

      if function_exported?(module, :build, 0) do
        case module.build() do
          {:ok, ir_case} -> Compiler.compile(ir_case)
          error -> error
        end
      else
        {:error, "Script must define build/0 function returning {:ok, IR.Case.t()}"}
      end
    rescue
      e -> {:error, "Script error: #{Exception.message(e)}"}
    end
  end

  defp build_ir_case_from_json(data) do
    # Build IR.Case from JSON data
    # This is a simplified version - full implementation would use IR.Case.from_map/1
    try do
      ir_case = %IR.Case{
        case_id: data["case_id"] || "case-#{:rand.uniform(10000)}",
        version: data["version"] || "1.0.0",
        pilot_scenario: String.to_existing_atom(data["pilot_scenario"] || "osint"),
        nodes: build_nodes(data["nodes"] || []),
        edges: build_edges(data["edges"] || []),
        outputs: build_outputs(data["outputs"] || []),
        metadata: data["metadata"] || %{}
      }

      {:ok, ir_case}
    rescue
      e -> {:error, "Failed to build IR.Case: #{Exception.message(e)}"}
    end
  end

  defp build_outputs(outputs_data) do
    Enum.map(outputs_data, fn output ->
      %{
        name: output["name"] || "output",
        artifact: output["artifact"] || output["name"] || "result",
        type: String.to_existing_atom(output["type"] || "any")
      }
    end)
  end

  defp build_nodes(nodes_data) do
    Enum.map(nodes_data, fn node ->
      %IR.Node{
        id: node["id"],
        name: node["name"] || node["id"],
        kind: String.to_existing_atom(node["kind"] || "transform"),
        op: node["op"] || "unknown",
        inputs: build_ports(node["inputs"] || []),
        outputs: build_ports(node["outputs"] || []),
        params: node["params"] || %{},
        guards: [],
        tags: node["tags"] || [],
        constraints: %{
          timeout_ms: node["timeout_ms"] || 30_000,
          max_retries: node["max_retries"] || 2,
          required: node["required"] || true,
          idempotent: node["idempotent"] || false
        }
      }
    end)
  end

  defp build_ports(ports_data) do
    Enum.map(ports_data, fn port ->
      case port do
        %{"artifact" => artifact} ->
          %{artifact: artifact, type: String.to_existing_atom(port["type"] || "any")}

        binary when is_binary(binary) ->
          %{artifact: binary, type: :any}

        _ ->
          %{artifact: "unknown", type: :any}
      end
    end)
  end

  defp build_edges(edges_data) do
    Enum.map(edges_data, fn edge ->
      %IR.Edge{
        from: edge["from"],
        to: edge["to"],
        artifacts: edge["artifacts"] || [edge["artifact"] || "data"],
        kind: String.to_existing_atom(edge["kind"] || "data"),
        conditions: edge["conditions"]
      }
    end)
  end

  defp validate_budget(%Estimate{} = estimate, opts) do
    max_cost = Map.get(opts, :max_cost)
    max_time = Map.get(opts, :max_time)

    cond do
      max_cost && estimate.financial_usd > max_cost ->
        {:error, :cost_exceeded, estimate.financial_usd, max_cost}

      max_time && estimate.time_ms > max_time ->
        {:error, :time_exceeded, estimate.time_ms, max_time}

      true ->
        :ok
    end
  end

  defp budget_status(:ok), do: :ok
  defp budget_status({:error, _, _, _}), do: :budget_exceeded

  defp output_text(results, opts) do
    detailed = Map.get(opts, :detailed, false)

    Enum.each(results, fn result ->
      Mix.shell().info("")
      output_text_result(result, detailed)
    end)

    # Summary
    if length(results) > 1 do
      output_summary(results)
    end
  end

  defp output_text_result(%{status: :error, file: file, error: error}, _detailed) do
    Mix.shell().error("ERROR: #{file}")
    Mix.shell().error("  #{error}")
  end

  defp output_text_result(%{status: :budget_exceeded} = result, detailed) do
    output_text_result(%{result | status: :ok}, detailed)

    case result.budget_result do
      {:error, :cost_exceeded, actual, max} ->
        Mix.shell().error("BUDGET EXCEEDED: Cost $#{Float.round(actual, 4)} > max $#{max}")

      {:error, :time_exceeded, actual, max} ->
        Mix.shell().error("BUDGET EXCEEDED: Time #{actual}ms > max #{max}ms")

      _ ->
        :ok
    end
  end

  defp output_text_result(%{status: :ok, file: file, estimate: estimate, program: program}, detailed) do
    Mix.shell().info("Cost Estimate: #{file}")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("")
    Mix.shell().info("  Time:       #{format_duration(estimate.time_ms)}")
    Mix.shell().info("  Cost:       $#{Float.round(estimate.financial_usd, 4)} USD")
    Mix.shell().info("  API Calls:  #{estimate.api_calls}")
    Mix.shell().info("  LLM Tokens: #{format_number(estimate.llm_tokens.input)} in / #{format_number(estimate.llm_tokens.output)} out")
    Mix.shell().info("  Memory:     #{format_bytes(estimate.memory_bytes)}")
    Mix.shell().info("  Network:    #{format_bytes(estimate.network_bytes)}")
    Mix.shell().info("  Confidence: #{round(estimate.confidence * 100)}%")

    if detailed do
      Mix.shell().info("")
      Mix.shell().info("Program Details:")
      Mix.shell().info("  Instructions: #{length(program.instructions)}")
      Mix.shell().info("  Registers:    #{map_size(program.registers)}")
      Mix.shell().info("  Parallel:     #{length(program.parallel_groups)} groups")

      if estimate.breakdown do
        Mix.shell().info("")
        Mix.shell().info("Cost Breakdown by Category:")

        estimate.breakdown
        |> Enum.sort_by(fn {_, data} -> data.financial_usd end, :desc)
        |> Enum.each(fn {category, data} ->
          pct = if estimate.financial_usd > 0 do
            round(data.financial_usd / estimate.financial_usd * 100)
          else
            0
          end

          Mix.shell().info("  #{category}: $#{Float.round(data.financial_usd, 4)} (#{pct}%)")
        end)
      end
    end
  end

  defp output_summary(results) do
    successful = Enum.filter(results, fn r -> r.status in [:ok, :budget_exceeded] end)

    if successful != [] do
      total_time = Enum.sum(Enum.map(successful, fn r -> r.estimate.time_ms end))
      total_cost = Enum.sum(Enum.map(successful, fn r -> r.estimate.financial_usd end))
      total_api = Enum.sum(Enum.map(successful, fn r -> r.estimate.api_calls end))

      Mix.shell().info("")
      Mix.shell().info(String.duplicate("=", 50))
      Mix.shell().info("TOTAL (#{length(successful)} files)")
      Mix.shell().info(String.duplicate("=", 50))
      Mix.shell().info("  Time:      #{format_duration(total_time)}")
      Mix.shell().info("  Cost:      $#{Float.round(total_cost, 4)} USD")
      Mix.shell().info("  API Calls: #{total_api}")
    end
  end

  defp output_json(results) do
    json_results =
      Enum.map(results, fn result ->
        case result.status do
          :error ->
            %{
              file: result.file,
              status: "error",
              error: result.error
            }

          status ->
            %{
              file: result.file,
              status: to_string(status),
              estimate: %{
                time_ms: result.estimate.time_ms,
                financial_usd: result.estimate.financial_usd,
                api_calls: result.estimate.api_calls,
                llm_tokens: result.estimate.llm_tokens,
                memory_bytes: result.estimate.memory_bytes,
                network_bytes: result.estimate.network_bytes,
                confidence: result.estimate.confidence,
                breakdown: result.estimate.breakdown
              }
            }
        end
      end)

    Mix.shell().info(Jason.encode!(json_results, pretty: true))
  end

  defp output_markdown(results) do
    Mix.shell().info("# PVM Cost Estimates\n")
    Mix.shell().info("| File | Time | Cost (USD) | API Calls | Confidence |")
    Mix.shell().info("|------|------|------------|-----------|------------|")

    Enum.each(results, fn result ->
      case result.status do
        :error ->
          Mix.shell().info("| #{result.file} | ERROR | - | - | - |")

        _ ->
          e = result.estimate
          Mix.shell().info("| #{result.file} | #{format_duration(e.time_ms)} | $#{Float.round(e.financial_usd, 4)} | #{e.api_calls} | #{round(e.confidence * 100)}% |")
      end
    end)
  end

  # Formatting helpers

  defp format_duration(ms) when ms < 1_000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1_000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}min"

  defp format_bytes(bytes) when bytes < 1_024, do: "#{bytes}B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1_024, 1)}KB"
  defp format_bytes(bytes) when bytes < 1_073_741_824, do: "#{Float.round(bytes / 1_048_576, 1)}MB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_073_741_824, 2)}GB"

  defp format_number(n) when n < 1_000, do: "#{n}"
  defp format_number(n) when n < 1_000_000, do: "#{Float.round(n / 1_000, 1)}K"
  defp format_number(n), do: "#{Float.round(n / 1_000_000, 1)}M"
end
