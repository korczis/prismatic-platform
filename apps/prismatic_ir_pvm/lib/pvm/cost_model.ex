defmodule PVM.CostModel do
  @moduledoc """
  Predicts execution cost for PVM programs and instructions.

  PVM 3.0 Core Component - Phase 1

  ## Cost Dimensions

  The cost model tracks multiple dimensions:
  - **Time (ms)** - Estimated execution duration
  - **LLM tokens** - Input/output token consumption
  - **API calls** - External API call count
  - **Memory (bytes)** - Memory consumption
  - **Network (bytes)** - Network transfer
  - **Financial ($USD)** - Monetary cost estimate

  ## Usage

      # Estimate single instruction
      estimate = PVM.CostModel.estimate_instruction(instruction)

      # Estimate full program
      {:ok, estimate} = PVM.CostModel.estimate_program(program)

      # Get cost breakdown by category
      breakdown = PVM.CostModel.breakdown_by_category(program)

  ## Cost Database

  Base costs are stored in an internal database and calibrated
  over time based on actual execution history.

  ## Example

      iex> instruction = %PVM.Instruction{op: :http_fetch, ...}
      iex> PVM.CostModel.estimate_instruction(instruction)
      %PVM.CostModel.Estimate{
        time_ms: 500,
        llm_tokens: %{input: 0, output: 0},
        api_calls: 1,
        memory_bytes: 102400,
        network_bytes: 51200,
        financial_usd: 0.0001
      }
  """

  alias PVM.{Instruction, Program}

  # ============================================================================
  # Types
  # ============================================================================

  @type token_estimate :: %{
          input: non_neg_integer(),
          output: non_neg_integer()
        }

  @type t :: %__MODULE__.Estimate{
          time_ms: non_neg_integer(),
          llm_tokens: token_estimate(),
          api_calls: non_neg_integer(),
          memory_bytes: non_neg_integer(),
          network_bytes: non_neg_integer(),
          financial_usd: float(),
          confidence: float(),
          breakdown: map() | nil
        }

  defmodule Estimate do
    @moduledoc """
    Cost estimate structure for PVM execution.
    """

    @enforce_keys [:time_ms]
    defstruct [
      :time_ms,
      llm_tokens: %{input: 0, output: 0},
      api_calls: 0,
      memory_bytes: 0,
      network_bytes: 0,
      financial_usd: 0.0,
      confidence: 0.8,
      breakdown: nil
    ]

    @type t :: %__MODULE__{
            time_ms: non_neg_integer(),
            llm_tokens: %{input: non_neg_integer(), output: non_neg_integer()},
            api_calls: non_neg_integer(),
            memory_bytes: non_neg_integer(),
            network_bytes: non_neg_integer(),
            financial_usd: float(),
            confidence: float(),
            breakdown: map() | nil
          }
  end

  # ============================================================================
  # Instruction Cost Database
  # ============================================================================

  # Base costs per instruction type
  # Format: {time_ms, api_calls, memory_bytes, network_bytes, llm_input, llm_output}
  @instruction_costs %{
    # Core Instructions
    read_data: {100, 1, 10_240, 5_120, 0, 0},
    transform: {50, 0, 5_120, 0, 0, 0},
    aggregate: {30, 0, 10_240, 0, 0, 0},
    write_data: {100, 1, 5_120, 5_120, 0, 0},
    write_output: {50, 0, 5_120, 0, 0, 0},
    branch: {5, 0, 512, 0, 0, 0},
    call_tool: {500, 1, 20_480, 10_240, 1_000, 500},
    parallel_begin: {1, 0, 256, 0, 0, 0},
    parallel_end: {10, 0, 256, 0, 0, 0},
    log: {1, 0, 1_024, 0, 0, 0},
    assert: {1, 0, 256, 0, 0, 0},

    # Category A - IO/Crawling
    http_fetch: {500, 1, 102_400, 51_200, 0, 0},
    browser_script: {2_000, 1, 524_288, 102_400, 0, 0},
    pagination: {1_000, 3, 204_800, 153_600, 0, 0},
    rate_limit: {100, 0, 1_024, 0, 0, 0},
    proxy_rotate: {50, 0, 512, 0, 0, 0},
    session_manage: {20, 0, 10_240, 0, 0, 0},
    download_file: {2_000, 1, 1_048_576, 1_048_576, 0, 0},
    upload_data: {1_000, 1, 524_288, 524_288, 0, 0},
    websocket_connect: {200, 1, 10_240, 1_024, 0, 0},
    api_auth: {300, 1, 5_120, 2_048, 0, 0},
    retry_logic: {10, 0, 512, 0, 0, 0},
    timeout_handle: {5, 0, 256, 0, 0, 0},

    # Category B - Extraction/Parsing
    parse_html: {100, 0, 204_800, 0, 0, 0},
    extract_pattern: {50, 0, 51_200, 0, 0, 0},
    normalize_entity: {30, 0, 10_240, 0, 0, 0},
    json_transform: {20, 0, 51_200, 0, 0, 0},
    csv_parse: {100, 0, 102_400, 0, 0, 0},
    xml_extract: {150, 0, 204_800, 0, 0, 0},
    pdf_extract: {1_000, 0, 1_048_576, 0, 0, 0},
    image_ocr: {2_000, 1, 2_097_152, 102_400, 500, 200},
    validate_format: {10, 0, 1_024, 0, 0, 0},
    schema_validate: {50, 0, 10_240, 0, 0, 0},

    # Category B2 - Additional Crawling/IO
    web_scrape: {800, 1, 204_800, 102_400, 0, 0},
    crawl_page: {600, 1, 153_600, 76_800, 0, 0},
    fetch_document: {500, 1, 102_400, 51_200, 0, 0},

    # Category D - LLM/AI Operations
    llm_inference: {2_000, 1, 51_200, 20_480, 2_000, 1_000},
    llm_extract: {1_500, 1, 40_960, 10_240, 1_500, 500},
    llm_classify: {1_000, 1, 20_480, 5_120, 1_000, 200},
    llm_summarize: {1_800, 1, 30_720, 15_360, 2_500, 800},
    llm_generate: {2_500, 1, 51_200, 25_600, 1_000, 2_000},
    llm_analyze: {2_200, 1, 40_960, 20_480, 2_000, 1_200},

    # Category C - Session Context
    session_start: {10, 0, 10_240, 0, 0, 0},
    session_end: {20, 0, 5_120, 0, 0, 0},
    file_create: {50, 0, 51_200, 0, 0, 0},
    file_modify: {100, 0, 102_400, 0, 0, 0},
    file_delete: {20, 0, 1_024, 0, 0, 0},
    ticket_create: {100, 1, 10_240, 2_048, 0, 0},
    ticket_complete: {50, 1, 5_120, 1_024, 0, 0},
    ticket_update: {50, 1, 5_120, 1_024, 0, 0},
    quality_check: {5_000, 0, 52_428_800, 0, 0, 0},
    test_run: {30_000, 0, 104_857_600, 0, 0, 0},
    benchmark: {10_000, 0, 52_428_800, 0, 0, 0},
    git_commit: {500, 0, 10_240, 0, 0, 0},
    git_push: {2_000, 1, 10_240, 102_400, 0, 0},
    record_decision: {20, 0, 5_120, 0, 0, 0},
    squad_deploy: {1_000, 0, 52_428_800, 0, 0, 0},
    squad_aggregate: {500, 0, 10_485_760, 0, 0, 0}
  }

  # Financial cost multipliers (USD)
  @cost_multipliers %{
    api_call: 0.0001,
    llm_input_token: 0.00001,
    llm_output_token: 0.00003,
    network_gb: 0.09,
    compute_hour: 0.05
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Estimates cost for a single PVM instruction.

  ## Examples

      iex> instruction = %PVM.Instruction{op: :http_fetch, args: %{url: "..."}}
      iex> PVM.CostModel.estimate_instruction(instruction)
      %PVM.CostModel.Estimate{time_ms: 500, api_calls: 1, ...}
  """
  @spec estimate_instruction(Instruction.t()) :: Estimate.t()
  def estimate_instruction(%Instruction{op: op} = instruction) do
    base_cost = Map.get(@instruction_costs, op, default_cost())

    {time_ms, api_calls, memory_bytes, network_bytes, llm_input, llm_output} = base_cost

    # Apply instruction-specific adjustments
    adjusted = apply_instruction_adjustments(instruction, %{
      time_ms: time_ms,
      api_calls: api_calls,
      memory_bytes: memory_bytes,
      network_bytes: network_bytes,
      llm_input: llm_input,
      llm_output: llm_output
    })

    # Calculate financial cost
    financial_usd = calculate_financial_cost(adjusted)

    %Estimate{
      time_ms: adjusted.time_ms,
      llm_tokens: %{input: adjusted.llm_input, output: adjusted.llm_output},
      api_calls: adjusted.api_calls,
      memory_bytes: adjusted.memory_bytes,
      network_bytes: adjusted.network_bytes,
      financial_usd: financial_usd,
      confidence: estimate_confidence(op)
    }
  end

  @doc """
  Estimates total cost for a PVM program.

  ## Examples

      iex> {:ok, estimate} = PVM.CostModel.estimate_program(program)
      iex> estimate.time_ms
      5000
      iex> estimate.financial_usd
      0.05
  """
  @spec estimate_program(Program.t()) :: {:ok, Estimate.t()} | {:error, term()}
  def estimate_program(%Program{instructions: instructions} = program) do
    # Estimate each instruction
    instruction_estimates =
      instructions
      |> Enum.map(&estimate_instruction/1)

    # Calculate totals
    total = aggregate_estimates(instruction_estimates)

    # Apply parallelism discount
    parallel_adjusted = apply_parallelism_discount(total, program)

    # Add breakdown by category
    breakdown = calculate_breakdown(instructions, instruction_estimates)

    final_estimate = %Estimate{
      parallel_adjusted
      | breakdown: breakdown,
        confidence: calculate_program_confidence(instruction_estimates)
    }

    {:ok, final_estimate}
  end

  @doc """
  Returns cost breakdown by instruction category.

  ## Examples

      iex> breakdown = PVM.CostModel.breakdown_by_category(program)
      %{
        core: %{time_ms: 100, ...},
        io_crawling: %{time_ms: 2000, ...},
        extraction_parsing: %{time_ms: 500, ...},
        session_context: %{time_ms: 100, ...}
      }
  """
  @spec breakdown_by_category(Program.t()) :: map()
  def breakdown_by_category(%Program{instructions: instructions}) do
    instructions
    |> Enum.group_by(&Instruction.category/1)
    |> Enum.map(fn {category, cat_instructions} ->
      estimates = Enum.map(cat_instructions, &estimate_instruction/1)
      {category, aggregate_estimates(estimates)}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Estimates cost for executing a branch/path in the IR.

  Takes confidence into account - lower confidence paths
  have uncertainty multiplier applied.

  ## Examples

      iex> PVM.CostModel.estimate_with_confidence(estimate, 0.5)
      %Estimate{...}  # uncertainty range applied
  """
  @spec estimate_with_confidence(Estimate.t(), float()) :: Estimate.t()
  def estimate_with_confidence(%Estimate{} = estimate, confidence) when confidence >= 0 and confidence <= 1 do
    # Lower confidence = wider uncertainty range
    uncertainty_multiplier = 1.0 + (1.0 - confidence) * 0.5

    %Estimate{
      estimate
      | time_ms: round(estimate.time_ms * uncertainty_multiplier),
        financial_usd: estimate.financial_usd * uncertainty_multiplier,
        confidence: confidence
    }
  end

  @doc """
  Compares estimated cost vs actual cost and returns accuracy metrics.

  ## Examples

      iex> PVM.CostModel.compare_estimate(estimated, actual)
      %{
        time_accuracy: 0.92,
        cost_accuracy: 0.88,
        within_budget: true
      }
  """
  @spec compare_estimate(Estimate.t(), Estimate.t()) :: map()
  def compare_estimate(%Estimate{} = estimated, %Estimate{} = actual) do
    time_accuracy = calculate_accuracy(estimated.time_ms, actual.time_ms)
    cost_accuracy = calculate_accuracy(estimated.financial_usd, actual.financial_usd)

    %{
      time_accuracy: time_accuracy,
      cost_accuracy: cost_accuracy,
      time_deviation_ms: actual.time_ms - estimated.time_ms,
      cost_deviation_usd: actual.financial_usd - estimated.financial_usd,
      within_budget: actual.financial_usd <= estimated.financial_usd * 1.1
    }
  end

  @doc """
  Returns a human-readable summary of the cost estimate.
  """
  @spec summary(Estimate.t()) :: String.t()
  @doc """
  Executes summary.

    iex> Estimate.summary(match_1)
    result

    iex> Estimate.summary(match_2)
    result

    iex> Estimate.summary(match_3)
    result
  """
  def summary(%Estimate{} = estimate) do
    """
    Cost Estimate Summary
    =====================
    Time: #{format_duration(estimate.time_ms)}
    LLM Tokens: #{estimate.llm_tokens.input} in / #{estimate.llm_tokens.output} out
    API Calls: #{estimate.api_calls}
    Memory: #{format_bytes(estimate.memory_bytes)}
    Network: #{format_bytes(estimate.network_bytes)}
    Financial: $#{Float.round(estimate.financial_usd, 4)} USD
    Confidence: #{round(estimate.confidence * 100)}%
    """
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp default_cost do
    # Default for unknown instructions
    {100, 0, 10_240, 0, 0, 0}
  end

  defp apply_instruction_adjustments(%Instruction{op: op, args: args}, base) do
    case op do
      :http_fetch ->
        # Adjust based on expected response size
        size_hint = Map.get(args || %{}, :expected_size, :medium)
        size_multiplier = size_multiplier(size_hint)

        %{base | network_bytes: round(base.network_bytes * size_multiplier)}

      :call_tool ->
        # MCP tools may have varying costs
        tool_type = Map.get(args || %{}, :tool_type, :standard)
        tool_multiplier = tool_cost_multiplier(tool_type)

        %{
          base
          | time_ms: round(base.time_ms * tool_multiplier),
            llm_input: round(base.llm_input * tool_multiplier),
            llm_output: round(base.llm_output * tool_multiplier)
        }

      :pagination ->
        # Pagination multiplies based on expected pages
        pages = Map.get(args || %{}, :max_pages, 5)

        %{
          base
          | time_ms: base.time_ms * pages,
            api_calls: base.api_calls * pages,
            network_bytes: base.network_bytes * pages
        }

      :browser_script ->
        # Browser automation is highly variable
        complexity = Map.get(args || %{}, :complexity, :medium)
        complexity_multiplier = complexity_multiplier(complexity)

        %{
          base
          | time_ms: round(base.time_ms * complexity_multiplier),
            memory_bytes: round(base.memory_bytes * complexity_multiplier)
        }

      _ ->
        base
    end
  end

  defp size_multiplier(:small), do: 0.5
  defp size_multiplier(:medium), do: 1.0
  defp size_multiplier(:large), do: 3.0
  defp size_multiplier(:xlarge), do: 10.0
  defp size_multiplier(_), do: 1.0

  defp tool_cost_multiplier(:light), do: 0.5
  defp tool_cost_multiplier(:standard), do: 1.0
  defp tool_cost_multiplier(:heavy), do: 2.0
  defp tool_cost_multiplier(:llm), do: 5.0
  defp tool_cost_multiplier(_), do: 1.0

  defp complexity_multiplier(:simple), do: 0.5
  defp complexity_multiplier(:medium), do: 1.0
  defp complexity_multiplier(:complex), do: 2.5
  defp complexity_multiplier(:extreme), do: 5.0
  defp complexity_multiplier(_), do: 1.0

  defp calculate_financial_cost(adjusted) do
    api_cost = adjusted.api_calls * @cost_multipliers.api_call
    llm_cost = adjusted.llm_input * @cost_multipliers.llm_input_token +
               adjusted.llm_output * @cost_multipliers.llm_output_token
    network_cost = adjusted.network_bytes / 1_073_741_824 * @cost_multipliers.network_gb
    compute_cost = adjusted.time_ms / 3_600_000 * @cost_multipliers.compute_hour

    api_cost + llm_cost + network_cost + compute_cost
  end

  defp estimate_confidence(op) do
    # Confidence based on how predictable the operation is
    case op do
      op when op in [:transform, :aggregate, :branch, :log, :assert] -> 0.95
      op when op in [:read_data, :write_data, :write_output] -> 0.85
      op when op in [:parse_html, :extract_pattern, :json_transform] -> 0.85
      op when op in [:http_fetch, :api_auth] -> 0.70
      op when op in [:browser_script, :pagination] -> 0.50
      op when op in [:call_tool, :image_ocr] -> 0.60
      _ -> 0.75
    end
  end

  defp aggregate_estimates(estimates) do
    Enum.reduce(estimates, %Estimate{time_ms: 0}, fn est, acc ->
      %Estimate{
        time_ms: acc.time_ms + est.time_ms,
        llm_tokens: %{
          input: acc.llm_tokens.input + est.llm_tokens.input,
          output: acc.llm_tokens.output + est.llm_tokens.output
        },
        api_calls: acc.api_calls + est.api_calls,
        memory_bytes: max(acc.memory_bytes, est.memory_bytes),
        network_bytes: acc.network_bytes + est.network_bytes,
        financial_usd: acc.financial_usd + est.financial_usd,
        confidence: acc.confidence
      }
    end)
  end

  defp apply_parallelism_discount(%Estimate{} = estimate, %Program{parallel_groups: groups}) do
    if groups != [] do
      # Parallel execution reduces time (but not other costs)
      # Assume ~60% efficiency for parallel groups
      parallel_factor = 0.6 + 0.4 / max(length(groups), 1)

      %Estimate{estimate | time_ms: round(estimate.time_ms * parallel_factor)}
    else
      estimate
    end
  end

  defp calculate_breakdown(instructions, estimates) do
    instructions
    |> Enum.zip(estimates)
    |> Enum.group_by(fn {inst, _est} -> Instruction.category(inst) end)
    |> Enum.map(fn {category, pairs} ->
      cat_estimates = Enum.map(pairs, fn {_inst, est} -> est end)
      {category, estimate_to_map(aggregate_estimates(cat_estimates))}
    end)
    |> Enum.into(%{})
  end

  defp estimate_to_map(%Estimate{} = est) do
    %{
      time_ms: est.time_ms,
      api_calls: est.api_calls,
      memory_bytes: est.memory_bytes,
      network_bytes: est.network_bytes,
      financial_usd: est.financial_usd
    }
  end

  defp calculate_program_confidence(estimates) do
    if estimates != [] do
      avg_confidence = Enum.sum(Enum.map(estimates, & &1.confidence)) / length(estimates)
      # Program confidence is average * penalty for more instructions
      penalty = 1.0 - min(length(estimates) * 0.005, 0.3)
      Float.round(avg_confidence * penalty, 2)
    else
      1.0
    end
  end

  defp calculate_accuracy(estimated, actual) when actual > 0 do
    error_ratio = abs(estimated - actual) / actual
    max(0.0, 1.0 - error_ratio)
  end

  defp calculate_accuracy(_estimated, _actual), do: 1.0

  defp format_duration(ms) when ms < 1_000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1_000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}min"

  defp format_bytes(bytes) when bytes < 1_024, do: "#{bytes}B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1_024, 1)}KB"
  defp format_bytes(bytes) when bytes < 1_073_741_824, do: "#{Float.round(bytes / 1_048_576, 1)}MB"
  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_073_741_824, 2)}GB"
end
