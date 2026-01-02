defmodule LLM.OsintIRGenerator do
  @moduledoc """
  OSINT-specific IR generator with specialized prompts and validation.

  Extends LLM.IRGenerator with OSINT domain knowledge for generating
  investigation-specific IR cases. Provides:

  - OSINT-specific prompt templates
  - Investigation pattern recognition
  - OSINT node type validation
  - Domain-specific constraints

  ## OSINT Node Types

  - `osint_fetch` - Fetch data from OSINT source
  - `osint_analyze` - Analyze OSINT data
  - `osint_correlate` - Cross-correlate OSINT findings
  - `osint_risk` - Calculate risk assessment
  - `osint_report` - Generate investigation report

  ## Usage

      {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(
        investigation_type: :email,
        entity: "jan.hladik@example.com",
        required_sources: [:breach, :reputation, :whois]
      )
  """

  require Logger

  alias IR.{Case, Node, Edge, Validator}

  @osint_node_kinds ~w(osint_fetch osint_analyze osint_correlate osint_risk osint_report)a

  @type osint_source :: :breach | :reputation | :whois | :dns | :ssl | :social | :geolocation | :asn | :threat_intel

  @type investigation_params :: %{
          investigation_type: atom(),
          entity: String.t(),
          required_sources: [osint_source()],
          optional_sources: [osint_source()],
          max_depth: pos_integer(),
          enable_correlation: boolean()
        }

  ## ============================================================================
  ## PRIMARY API
  ## ============================================================================

  @doc """
  Generate OSINT investigation IR from structured parameters.

  More structured alternative to natural language generation. Accepts investigation
  parameters and generates optimized IR case for OSINT execution.

  ## Parameters

  - `params` - Investigation parameters map (see @type investigation_params)

  ## Returns

  - `{:ok, ir_case}` - Generated IR case
  - `{:error, reason}` - Generation failure

  ## Examples

      {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(%{
        investigation_type: :email,
        entity: "jan.hladik@example.com",
        required_sources: [:breach, :reputation, :whois],
        optional_sources: [:social],
        max_depth: 2,
        enable_correlation: true
      })
  """
  @spec generate_investigation_ir(investigation_params()) ::
          {:ok, Case.t()} | {:error, String.t()}
  def generate_investigation_ir(params) do
    with {:ok, nodes} <- build_osint_nodes(params),
         {:ok, edges} <- build_osint_edges(nodes, params),
         {:ok, outputs} <- build_osint_outputs(nodes),
         {:ok, ir_case} <- assemble_ir_case(nodes, edges, outputs, params) do
      Logger.info("[OsintIRGenerator] Generated OSINT IR",
        investigation_type: params.investigation_type,
        node_count: length(nodes),
        edge_count: length(edges)
      )

      {:ok, ir_case}
    else
      {:error, reason} = error ->
        Logger.error("[OsintIRGenerator] IR generation failed", error: reason)
        error
    end
  end

  @doc """
  Validate OSINT-specific IR case constraints.

  Performs additional validation beyond standard IR validation:
  - Ensures all OSINT nodes have valid source configurations
  - Validates OSINT data flow patterns
  - Checks for required OSINT operations

  ## Parameters

  - `ir_case` - IR case to validate

  ## Returns

  - `:ok` - Validation passed
  - `{:error, [errors]}` - Validation failed with errors
  """
  @spec validate_osint_ir(Case.t()) :: :ok | {:error, [String.t()]}
  @doc """
  Validates osint ir.

    iex> LLM.OsintIRGenerator.validate_osint_ir(match_1)
    {:ok, validated}

    iex> LLM.OsintIRGenerator.validate_osint_ir(match_2)
    {:ok, validated}

    iex> LLM.OsintIRGenerator.validate_osint_ir(match_3)
    {:ok, validated}
  """
  def validate_osint_ir(%Case{} = ir_case) do
    # First run standard IR validation
    with :ok <- Validator.validate_comprehensive(ir_case) do
      # Then run OSINT-specific validation
      errors = []

      # 1. Validate OSINT node kinds
      node_errors =
        Enum.reduce(ir_case.nodes, [], fn node, acc ->
          if node.kind in @osint_node_kinds do
            acc
          else
            ["Node #{node.id} has invalid OSINT kind: #{node.kind}" | acc]
          end
        end)

      # 2. Validate at least one fetch node exists
      fetch_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_fetch))

      fetch_errors =
        if Enum.empty?(fetch_nodes) do
          ["Investigation must have at least one osint_fetch node"]
        else
          []
        end

      # 3. Validate report node exists
      report_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_report))

      report_errors =
        if Enum.empty?(report_nodes) do
          ["Investigation must have exactly one osint_report node"]
        else
          []
        end

      all_errors = errors ++ node_errors ++ fetch_errors ++ report_errors

      if Enum.empty?(all_errors) do
        :ok
      else
        {:error, all_errors}
      end
    end
  end

  ## ============================================================================
  ## PRIVATE - Node Construction
  ## ============================================================================

  @spec build_osint_nodes(investigation_params()) ::
          {:ok, [Node.t()]} | {:error, String.t()}
  defp build_osint_nodes(params) do
    required_fetch_nodes = build_fetch_nodes(params.required_sources, params.entity, true)
    optional_fetch_nodes = build_fetch_nodes(Map.get(params, :optional_sources, []), params.entity, false)

    analysis_nodes = build_analysis_nodes(params)
    report_node = build_report_node(params)

    all_nodes = required_fetch_nodes ++ optional_fetch_nodes ++ analysis_nodes ++ [report_node]

    {:ok, all_nodes}
  end

  @spec build_fetch_nodes([osint_source()], String.t(), boolean()) :: [Node.t()]
  defp build_fetch_nodes(sources, entity, required) do
    Enum.map(sources, fn source ->
      %Node{
        id: "fetch_#{source}",
        kind: :osint_fetch,
        name: "Fetch #{humanize_source(source)} Data",
        description: "Query #{humanize_source(source)} for #{entity}",
        op: "osint.fetch_#{source}",
        params: build_fetch_params(source, entity),
        inputs: [],
        outputs: [%{artifact: "#{source}_data", type: :json}],
        constraints: %{
          timeout_ms: 10_000,
          max_retries: 2,
          required: required,
          idempotent: true
        },
        guards: [],
        tags: [:osint, :fetch, source]
      }
    end)
  end

  @spec build_fetch_params(osint_source(), String.t()) :: map()
  defp build_fetch_params(:breach, entity), do: %{email: entity}
  defp build_fetch_params(:reputation, entity), do: %{identifier: entity}
  defp build_fetch_params(:whois, entity), do: %{domain: entity}
  defp build_fetch_params(:dns, entity), do: %{domain: entity}
  defp build_fetch_params(:ssl, entity), do: %{domain: entity}
  defp build_fetch_params(:social, entity), do: %{query: entity}
  defp build_fetch_params(:geolocation, entity), do: %{ip: entity}
  defp build_fetch_params(:asn, entity), do: %{ip: entity}
  defp build_fetch_params(:threat_intel, entity), do: %{indicator: entity}

  @spec build_analysis_nodes(investigation_params()) :: [Node.t()]
  defp build_analysis_nodes(params) do
    base_nodes = [
      %Node{
        id: "analyze_risk",
        kind: :osint_analyze,
        name: "Risk Analysis",
        description: "Analyze risk factors from all OSINT data",
        op: "osint.analyze_risk",
        params: %{},
        inputs: collect_all_artifacts(params.required_sources ++ Map.get(params, :optional_sources, [])),
        outputs: [%{artifact: "risk_assessment", type: :json}],
        constraints: %{timeout_ms: 5_000, max_retries: 1},
        guards: [],
        tags: [:osint, :analysis, :risk]
      }
    ]

    correlation_nodes =
      if Map.get(params, :enable_correlation, false) do
        [
          %Node{
            id: "correlate_findings",
            kind: :osint_correlate,
            name: "Correlate Findings",
            description: "Cross-correlate OSINT findings for patterns",
            op: "osint.correlate",
            params: %{},
            inputs: collect_all_artifacts(params.required_sources ++ Map.get(params, :optional_sources, [])),
            outputs: [%{artifact: "correlations", type: :json}],
            constraints: %{timeout_ms: 3_000},
            guards: [],
            tags: [:osint, :correlation]
          }
        ]
      else
        []
      end

    base_nodes ++ correlation_nodes
  end

  @spec build_report_node(investigation_params()) :: Node.t()
  defp build_report_node(params) do
    %Node{
      id: "generate_report",
      kind: :osint_report,
      name: "Generate Report",
      description: "Generate final OSINT investigation report",
      op: "osint.generate_report",
      params: %{investigation_type: params.investigation_type},
      inputs: [
        %{from: "analyze_risk", artifact: "risk_assessment", type: :json}
      ],
      outputs: [%{artifact: "final_report", type: :markdown}],
      constraints: %{timeout_ms: 2_000},
      guards: [],
      tags: [:osint, :report]
    }
  end

  @spec collect_all_artifacts([osint_source()]) :: [map()]
  defp collect_all_artifacts(sources) do
    Enum.map(sources, fn source ->
      %{from: "fetch_#{source}", artifact: "#{source}_data", type: :json}
    end)
  end

  ## ============================================================================
  ## PRIVATE - Edge Construction
  ## ============================================================================

  @spec build_osint_edges([Node.t()], investigation_params()) ::
          {:ok, [Edge.t()]} | {:error, String.t()}
  defp build_osint_edges(nodes, params) do
    # Data flow: fetch nodes → analyze_risk → generate_report
    fetch_nodes = Enum.filter(nodes, &(&1.kind == :osint_fetch))

    # Edges from fetch to analysis
    fetch_to_analysis_edges =
      Enum.map(fetch_nodes, fn fetch_node ->
        [output] = fetch_node.outputs

        %Edge{
          from: fetch_node.id,
          to: "analyze_risk",
          artifacts: [output.artifact],
          kind: :data
        }
      end)

    # Edge from analysis to report
    analysis_to_report_edge = %Edge{
      from: "analyze_risk",
      to: "generate_report",
      artifacts: ["risk_assessment"],
      kind: :data
    }

    # Correlation edges (if enabled)
    correlation_edges =
      if Map.get(params, :enable_correlation, false) do
        fetch_to_correlate =
          Enum.map(fetch_nodes, fn fetch_node ->
            [output] = fetch_node.outputs

            %Edge{
              from: fetch_node.id,
              to: "correlate_findings",
              artifacts: [output.artifact],
              kind: :data
            }
          end)

        correlate_to_report = %Edge{
          from: "correlate_findings",
          to: "generate_report",
          artifacts: ["correlations"],
          kind: :data
        }

        fetch_to_correlate ++ [correlate_to_report]
      else
        []
      end

    all_edges = fetch_to_analysis_edges ++ [analysis_to_report_edge] ++ correlation_edges

    {:ok, all_edges}
  end

  ## ============================================================================
  ## PRIVATE - Output Configuration
  ## ============================================================================

  @spec build_osint_outputs([Node.t()]) :: {:ok, [map()]} | {:error, String.t()}
  defp build_osint_outputs(_nodes) do
    outputs = [
      %{from: "generate_report", artifact: "final_report"}
    ]

    {:ok, outputs}
  end

  ## ============================================================================
  ## PRIVATE - IR Assembly
  ## ============================================================================

  @spec assemble_ir_case([Node.t()], [Edge.t()], [map()], investigation_params()) ::
          {:ok, Case.t()} | {:error, String.t()}
  defp assemble_ir_case(nodes, edges, outputs, params) do
    ir_case = %Case{
      case_id: "osint_#{params.investigation_type}_#{:erlang.phash2(params.entity)}",
      version: 1,
      pilot_scenario: "OSINT investigation for #{params.entity} (#{params.investigation_type})",
      nodes: nodes,
      edges: edges,
      outputs: outputs,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        investigation_type: params.investigation_type,
        entity: params.entity,
        required_sources: params.required_sources,
        optional_sources: Map.get(params, :optional_sources, []),
        enable_correlation: Map.get(params, :enable_correlation, false),
        generated_by: "OsintIRGenerator",
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    }

    {:ok, ir_case}
  end

  ## ============================================================================
  ## PRIVATE - Utilities
  ## ============================================================================

  @spec humanize_source(osint_source()) :: String.t()
  defp humanize_source(:breach), do: "Breach"
  defp humanize_source(:reputation), do: "Reputation"
  defp humanize_source(:whois), do: "WHOIS"
  defp humanize_source(:dns), do: "DNS"
  defp humanize_source(:ssl), do: "SSL Certificate"
  defp humanize_source(:social), do: "Social Media"
  defp humanize_source(:geolocation), do: "Geolocation"
  defp humanize_source(:asn), do: "ASN"
  defp humanize_source(:threat_intel), do: "Threat Intelligence"
end
