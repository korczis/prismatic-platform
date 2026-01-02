defmodule PrismaticCompliance do
  @moduledoc """
  Compliance framework mapping for IR/PVM investigation results.

  PrismaticCompliance provides a clean, read-only integration layer that maps
  investigation results from the IR/PVM system to compliance frameworks such as
  NIS2 and ZKB. It enables automated compliance assessment based on OSINT
  investigation outputs.

  ## Architecture

  This module follows a behaviour-based, extensible design:

  - **Read-only integration** - No changes to existing IR/PVM code
  - **Clean separation** - All compliance logic isolated in this app
  - **Extensible frameworks** - Easy to add new compliance frameworks
  - **Behaviour-based** - `IRContext` behaviour for testability
  - **Declarative controls** - Framework controls defined as data

  ## Core Components

  - `Framework` - Compliance framework definitions (NIS2, ZKB, etc.)
  - `Requirement` - Individual compliance requirements within a framework
  - `Control` - Declarative control definitions with evidence mappings
  - `Evidence` - Evidence items extracted from IR/PVM results
  - `Finding` - Assessment results with compliance status

  ## High-Level API

  The module provides three main high-level functions:

  - `evaluate_framework/3` - Complete evaluation of all controls in a framework
  - `list_findings/3` - List all findings for a target/framework combination
  - `get_control_result/4` - Get result for a specific control

  ## Usage

      # Evaluate framework against a target
      {:ok, result} = PrismaticCompliance.evaluate_framework("inv-123", :nis2)

      # List all findings
      {:ok, findings} = PrismaticCompliance.list_findings("inv-123", :nis2)

      # Get specific control result
      {:ok, control_result} = PrismaticCompliance.get_control_result(
        "inv-123",
        :nis2,
        "NIS2-SEC-001-C1"
      )

  ## Supported Frameworks

  - `:nis2` - EU Network and Information Security Directive 2
  - `:zkb` - Czech Business Due Diligence Requirements

  ## Configuration

      config :prismatic_compliance,
        ir_context: PrismaticCompliance.IRContext.Default,
        default_framework: :nis2,
        evidence_confidence_threshold: 0.7

  """

  alias PrismaticCompliance.{
    Assessment,
    Telemetry,
    Errors,
    Schema.Framework,
    Schema.Finding,
    Mapping.EvidenceExtractor,
    Mapping.ControlMatcher,
    Engine.ControlEvaluator
  }

  require Logger

  @type framework_id :: :nis2 | :zkb | atom()
  @type target :: String.t() | binary()
  @type ir_results :: [map()]
  @type assessment_opts :: keyword()
  @type control_id :: String.t()

  @type evaluation_result :: %{
          framework_id: framework_id(),
          target: target(),
          assessment: Assessment.t(),
          summary: map(),
          evaluated_at: DateTime.t()
        }

  @type control_result :: %{
          control_id: control_id(),
          status: Finding.status(),
          score: float(),
          confidence: float(),
          evidence: [map()],
          gaps: [String.t()],
          evaluated_at: DateTime.t()
        }

  # ============================================================================
  # High-Level API
  # ============================================================================

  @doc """
  Evaluates all controls in a framework against a target.

  This is the primary entry point for compliance evaluation. It fetches
  investigation results for the target, extracts evidence, and evaluates
  all controls in the specified framework.

  ## Parameters

  - `target` - Target identifier (investigation ID, case ID, etc.)
  - `framework` - Framework ID (`:nis2`, `:zkb`, etc.)
  - `opts` - Evaluation options

  ## Options

  - `:confidence_threshold` - Minimum evidence confidence (default: 0.7)
  - `:include_partial` - Include partial matches (default: true)
  - `:ir_context` - Custom IRContext module (default: from config)
  - `:timeout` - Evaluation timeout in milliseconds (default: 30_000)

  ## Returns

  - `{:ok, evaluation_result}` - Successful evaluation with full results
  - `{:error, %InvalidTargetError{}}` - Target is invalid
  - `{:error, %UnknownFrameworkError{}}` - Framework not found
  - `{:error, %IRContextError{}}` - Failed to fetch IR results

  ## Telemetry

  Emits `[:compliance, :framework, :evaluated]` event with:
  - Measurements: `duration`, `finding_count`, `evidence_count`
  - Metadata: `framework_id`, `target`, `compliance_score`

  ## Examples

      # Basic evaluation
      {:ok, result} = PrismaticCompliance.evaluate_framework("inv-123", :nis2)
      result.summary.compliance_score
      #=> 0.72

      # With custom options
      {:ok, result} = PrismaticCompliance.evaluate_framework(
        "inv-456",
        :zkb,
        confidence_threshold: 0.85,
        timeout: 60_000
      )

  """
  @spec evaluate_framework(target(), framework_id(), assessment_opts()) ::
          {:ok, evaluation_result()} | {:error, term()}
  def evaluate_framework(target, framework, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    result = Telemetry.span(:evaluate_framework, %{framework_id: framework, target: target}, fn ->
      with :ok <- validate_target(target),
           {:ok, _framework_def} <- load_framework_with_error(framework),
           {:ok, ir_results} <- fetch_ir_results(target, opts),
           {:ok, assessment} <- assess(ir_results, framework, opts) do
        summary = summarize(assessment)
        duration = System.monotonic_time(:millisecond) - start_time

        Telemetry.emit_framework_evaluated(framework, target, duration, %{
          finding_count: length(assessment.findings),
          evidence_count: length(assessment.evidence),
          compliance_score: summary.compliance_score,
          status: :success
        })

        evaluation_result = %{
          framework_id: framework,
          target: target,
          assessment: assessment,
          summary: summary,
          evaluated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, evaluation_result}
      else
        {:error, reason} = error ->
          duration = System.monotonic_time(:millisecond) - start_time

          Telemetry.emit_framework_evaluated(framework, target, duration, %{
            finding_count: 0,
            evidence_count: 0,
            compliance_score: 0.0,
            status: :error
          })

          Logger.warning("Framework evaluation failed for #{inspect(target)}/#{framework}: #{inspect(reason)}")
          error
      end
    end)

    result
  end

  @doc """
  Lists all findings for a target/framework combination.

  Returns all compliance findings without the full assessment structure.
  Useful for querying and filtering specific findings.

  ## Parameters

  - `target` - Target identifier (investigation ID, case ID, etc.)
  - `framework` - Framework ID (`:nis2`, `:zkb`, etc.)
  - `opts` - Query options

  ## Options

  - `:status` - Filter by status (`:compliant`, `:partial`, `:non_compliant`, `:not_assessed`)
  - `:category` - Filter by requirement category
  - `:priority` - Filter by requirement priority
  - `:confidence_threshold` - Minimum evidence confidence (default: 0.7)

  ## Returns

  - `{:ok, [Finding.t()]}` - List of findings matching criteria
  - `{:error, reason}` - Evaluation failed

  ## Telemetry

  Emits `[:compliance, :api, :called]` event with function `:list_findings`.

  ## Examples

      # List all findings
      {:ok, findings} = PrismaticCompliance.list_findings("inv-123", :nis2)

      # Filter by status
      {:ok, non_compliant} = PrismaticCompliance.list_findings(
        "inv-123",
        :nis2,
        status: :non_compliant
      )

      # Filter by category
      {:ok, security_findings} = PrismaticCompliance.list_findings(
        "inv-123",
        :nis2,
        category: "Security Measures"
      )

  """
  @spec list_findings(target(), framework_id(), keyword()) ::
          {:ok, [Finding.t()]} | {:error, term()}
  def list_findings(target, framework, opts \\ []) do
    Telemetry.span(:list_findings, %{framework_id: framework, target: target}, fn ->
      with :ok <- validate_target(target),
           {:ok, evaluation} <- evaluate_framework(target, framework, opts) do
        findings = evaluation.assessment.findings

        # Apply filters
        filtered =
          findings
          |> maybe_filter_by_status(Keyword.get(opts, :status))
          |> maybe_filter_by_category(Keyword.get(opts, :category), evaluation.assessment.framework)
          |> maybe_filter_by_priority(Keyword.get(opts, :priority), evaluation.assessment.framework)

        {:ok, filtered}
      end
    end)
  end

  @doc """
  Gets the result for a specific control.

  Returns detailed evaluation result for a single control within a framework.

  ## Parameters

  - `target` - Target identifier (investigation ID, case ID, etc.)
  - `framework` - Framework ID (`:nis2`, `:zkb`, etc.)
  - `control_id` - Control identifier (e.g., "NIS2-SEC-001-C1")
  - `opts` - Evaluation options

  ## Returns

  - `{:ok, control_result}` - Control evaluation result
  - `{:error, :control_not_found}` - Control ID not found in framework
  - `{:error, reason}` - Evaluation failed

  ## Telemetry

  Emits `[:compliance, :control, :evaluated]` event with:
  - Measurements: `duration`, `evidence_matched`
  - Metadata: `control_id`, `status`, `score`

  ## Examples

      {:ok, result} = PrismaticCompliance.get_control_result(
        "inv-123",
        :nis2,
        "NIS2-RM-001-C1"
      )

      result.status
      #=> :compliant

      result.score
      #=> 0.95

  """
  @spec get_control_result(target(), framework_id(), control_id(), keyword()) ::
          {:ok, control_result()} | {:error, term()}
  def get_control_result(target, framework, control_id, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    Telemetry.span(:get_control_result, %{framework_id: framework, control_id: control_id}, fn ->
      with :ok <- validate_target(target),
           {:ok, framework_def} <- load_framework_with_error(framework),
           {:ok, control} <- find_control(framework_def, control_id),
           {:ok, ir_results} <- fetch_ir_results(target, opts),
           {:ok, evidence} <- EvidenceExtractor.extract(ir_results, opts),
           {:ok, eval_result} <- ControlEvaluator.evaluate_control(control, evidence, opts) do
        duration = System.monotonic_time(:millisecond) - start_time

        Telemetry.emit_control_evaluated(control_id, duration, eval_result.status, %{
          evidence_matched: eval_result.evidence_count,
          score: eval_result.score
        })

        result = %{
          control_id: control_id,
          control_name: eval_result.control_name,
          status: eval_result.status,
          score: eval_result.score,
          confidence: eval_result.confidence,
          evidence: eval_result.evidence,
          evidence_count: eval_result.evidence_count,
          gaps: eval_result.gaps,
          details: eval_result.details,
          evaluated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, result}
      end
    end)
  end

  # ============================================================================
  # Core Assessment API
  # ============================================================================

  @doc """
  Assesses IR/PVM investigation results against a compliance framework.

  Returns an `Assessment` struct containing all findings, evidence mappings,
  and compliance status for each requirement in the framework.

  ## Options

  - `:confidence_threshold` - Minimum confidence for evidence (default: 0.7)
  - `:include_partial` - Include partial matches (default: true)
  - `:validate_evidence` - Validate evidence against schemas (default: true)

  ## Examples

      # Assess against NIS2 framework
      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2)

      # With custom confidence threshold
      {:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2,
        confidence_threshold: 0.85
      )

  """
  @spec assess(ir_results(), framework_id(), assessment_opts()) ::
          {:ok, Assessment.t()} | {:error, term()}
  def assess(ir_results, framework_id, opts \\ []) do
    Telemetry.span(:assess, %{framework_id: framework_id}, fn ->
      with {:ok, framework} <- load_framework(framework_id),
           {:ok, evidence} <- EvidenceExtractor.extract(ir_results, opts),
           {:ok, findings} <- ControlMatcher.match(evidence, framework, opts) do
        assessment = Assessment.new(framework, findings, evidence, opts)
        {:ok, assessment}
      end
    end)
  end

  @doc """
  Lists all available compliance frameworks.

  ## Examples

      PrismaticCompliance.list_frameworks()
      [:nis2, :zkb]

  """
  @spec list_frameworks() :: [framework_id()]
  def list_frameworks do
    Framework.list_all()
  end

  @doc """
  Loads a specific compliance framework by ID.

  ## Examples

      {:ok, framework} = PrismaticCompliance.load_framework(:nis2)
      framework.name
      #=> "NIS2 Directive"

  """
  @spec load_framework(framework_id()) :: {:ok, Framework.t()} | {:error, :not_found}
  @doc """
  Loads framework given framework id.

iex> PrismaticCompliance.load_framework("id_1")
    result

iex> PrismaticCompliance.load_framework("id_2")
    result

iex> PrismaticCompliance.load_framework("id_3")
    result
  """
  def load_framework(framework_id) do
    Framework.load(framework_id)
  end

  @doc """
  Returns summary statistics for an assessment.

  ## Examples

      summary = PrismaticCompliance.summarize(assessment)
      %{
        framework: :nis2,
        total_requirements: 25,
        compliant: 18,
        non_compliant: 4,
        partial: 3,
        compliance_score: 0.72
      }

  """
  @spec summarize(Assessment.t()) :: map()
  @doc """
  Executes summarize.

iex> PrismaticCompliance.summarize(match_1)
    result

iex> PrismaticCompliance.summarize(match_2)
    result

iex> PrismaticCompliance.summarize(match_3)
    result
  """
  def summarize(%Assessment{} = assessment) do
    findings = assessment.findings

    total = length(findings)
    compliant = Enum.count(findings, &(&1.status == :compliant))
    non_compliant = Enum.count(findings, &(&1.status == :non_compliant))
    partial = Enum.count(findings, &(&1.status == :partial))
    not_assessed = Enum.count(findings, &(&1.status == :not_assessed))

    score =
      if total > 0 do
        (compliant + partial * 0.5) / total
      else
        0.0
      end

    %{
      framework: assessment.framework.id,
      framework_name: assessment.framework.name,
      total_requirements: total,
      compliant: compliant,
      non_compliant: non_compliant,
      partial: partial,
      not_assessed: not_assessed,
      compliance_score: Float.round(score, 2),
      assessed_at: assessment.assessed_at
    }
  end

  @doc """
  Validates that IR results have the required structure for compliance mapping.

  ## Examples

      :ok = PrismaticCompliance.validate_ir_results(ir_results)

      {:error, errors} = PrismaticCompliance.validate_ir_results(invalid_results)

  """
  @spec validate_ir_results(ir_results()) :: :ok | {:error, [String.t()]}
  @doc """
  Validates ir results given ir results.

iex> PrismaticCompliance.validate_ir_results(arg_1)
    {:ok, validated}

iex> PrismaticCompliance.validate_ir_results(arg_2)
    {:ok, validated}

iex> PrismaticCompliance.validate_ir_results(arg_3)
    {:ok, validated}
  """
  def validate_ir_results(ir_results) when is_list(ir_results) do
    errors =
      ir_results
      |> Enum.with_index()
      |> Enum.flat_map(fn {result, index} ->
        validate_single_result(result, index)
      end)

    if Enum.empty?(errors) do
      :ok
    else
      {:error, errors}
    end
  end

  def validate_ir_results(_), do: {:error, ["IR results must be a list"]}

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp validate_target(nil) do
    {:error, Errors.invalid_target(nil, "target cannot be nil")}
  end

  defp validate_target("") do
    {:error, Errors.invalid_target("", "target cannot be empty")}
  end

  defp validate_target(target) when is_binary(target) and byte_size(target) > 0 do
    :ok
  end

  defp validate_target(target) do
    {:error, Errors.invalid_target(target, "target must be a non-empty string")}
  end

  defp load_framework_with_error(framework_id) do
    case load_framework(framework_id) do
      {:ok, framework} ->
        {:ok, framework}

      {:error, :not_found} ->
        {:error, Errors.unknown_framework(framework_id, list_frameworks())}
    end
  end

  defp fetch_ir_results(target, opts) do
    ir_context = get_ir_context(opts)

    case ir_context.fetch_investigation_results(target) do
      {:ok, results} ->
        {:ok, results}

      {:error, :not_found} ->
        {:error, Errors.ir_context_error(:fetch, target, :not_found)}

      {:error, :not_available} ->
        {:error, Errors.ir_context_error(:fetch, target, :not_available)}

      {:error, reason} ->
        {:error, Errors.ir_context_error(:fetch, target, reason)}
    end
  end

  defp get_ir_context(opts) do
    Keyword.get(
      opts,
      :ir_context,
      Application.get_env(
        :prismatic_compliance,
        :ir_context,
        PrismaticCompliance.Behaviours.IRContext.Default
      )
    )
  end

  defp find_control(%Framework{requirements: requirements}, control_id) do
    control =
      requirements
      |> Enum.flat_map(& &1.controls)
      |> Enum.find(&(&1.id == control_id))

    case control do
      nil -> {:error, :control_not_found}
      control -> {:ok, control}
    end
  end

  defp maybe_filter_by_status(findings, nil), do: findings

  defp maybe_filter_by_status(findings, status) do
    Enum.filter(findings, &(&1.status == status))
  end

  defp maybe_filter_by_category(findings, nil, _framework), do: findings

  defp maybe_filter_by_category(findings, category, framework) do
    category_map =
      framework.requirements
      |> Enum.map(&{&1.id, &1.category})
      |> Map.new()

    Enum.filter(findings, fn finding ->
      Map.get(category_map, finding.requirement_id) == category
    end)
  end

  defp maybe_filter_by_priority(findings, nil, _framework), do: findings

  defp maybe_filter_by_priority(findings, priority, framework) do
    priority_map =
      framework.requirements
      |> Enum.map(&{&1.id, &1.priority})
      |> Map.new()

    Enum.filter(findings, fn finding ->
      Map.get(priority_map, finding.requirement_id) == priority
    end)
  end

  defp validate_single_result(result, index) when is_map(result) do
    required_fields = [:agent_id, :artifact_type, :data]

    missing =
      required_fields
      |> Enum.reject(&Map.has_key?(result, &1))
      |> Enum.map(&"Result #{index}: missing required field #{&1}")

    missing
  end

  defp validate_single_result(_, index) do
    ["Result #{index}: must be a map"]
  end
end
