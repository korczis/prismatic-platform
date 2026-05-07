defmodule IR.Examples.MCPIntegrationExample do
  @moduledoc """
  Example IR Case demonstrating MCP server integration.

  This example shows how to use MCP nodes to call external tools from the
  Prismatic MCP ecosystem, including compilation checks, testing, and quality metrics.

  ## MCP Nodes

  MCP nodes are special nodes with kind `:mcp_call` that invoke external tools
  via the Model Context Protocol. They must include specific tags:

  - `mcp:[server-name]` - Which MCP server to use
  - `tool:[tool-name]` - Which tool to invoke
  - `server:[url]` - Optional explicit server URL

  ## Example Workflow

  1. Fetch project metadata
  2. Run compilation check via MCP
  3. Run tests via MCP
  4. Analyze quality metrics
  5. Generate summary report

  ## Usage

      {:ok, ir_case} = IR.Examples.MCPIntegrationExample.build()
      {:ok, program} = PVM.Compiler.compile(ir_case)
      {:ok, runtime} = PVM.Executor.execute_with_mcp(program)
  """

  alias IR.{Case, Edge, Node}

  @doc """
  Builds an IR Case demonstrating MCP integration.

  Returns a case that:
  - Checks compilation status
  - Runs test suite
  - Analyzes code quality
  - Generates a summary report
  """
  @spec build() :: {:ok, Case.t()} | {:error, String.t()}
  def build do
    nodes = [
      # Node 1: Fetch project metadata (input node)
      %Node{
        id: "n1_fetch_metadata",
        kind: :input,
        name: "Fetch project metadata",
        op: "fetch_metadata",
        params: %{source: "filesystem", path: "."},
        inputs: [],
        outputs: [
          %{artifact: "project_path", type: :text},
          %{artifact: "project_name", type: :text}
        ],
        constraints: %{required: true, max_retries: 0, timeout_ms: 5_000},
        tags: ["source:filesystem"]
      },

      # Node 2: Check compilation status via MCP
      %Node{
        id: "n2_check_compilation",
        kind: :mcp_call,
        name: "Check compilation status",
        op: "compilation_status",
        params: %{env: "dev", warnings_as_errors: true},
        inputs: [
          %{from: "n1_fetch_metadata", artifact: "project_path"}
        ],
        outputs: [
          %{artifact: "compilation_result", type: :json},
          %{artifact: "warning_count", type: :score}
        ],
        constraints: %{required: true, max_retries: 2, timeout_ms: 60_000},
        tags: [
          "mcp:prismatic-mcp",
          "tool:compilation_status",
          "category:diagnostics"
        ]
      },

      # Node 3: Run test suite via MCP
      %Node{
        id: "n3_run_tests",
        kind: :mcp_call,
        name: "Run test suite",
        op: "run_tests",
        params: %{env: "test", coverage: true},
        inputs: [
          %{from: "n1_fetch_metadata", artifact: "project_path"}
        ],
        outputs: [
          %{artifact: "test_results", type: :json},
          %{artifact: "coverage_percent", type: :score}
        ],
        constraints: %{required: true, max_retries: 1, timeout_ms: 120_000},
        tags: [
          "mcp:prismatic-mcp",
          "tool:tests_run",
          "category:testing"
        ]
      },

      # Node 4: Analyze code quality via MCP
      %Node{
        id: "n4_analyze_quality",
        kind: :mcp_call,
        name: "Analyze code quality",
        op: "credo_scan",
        params: %{strict: true, format: "json"},
        inputs: [
          %{from: "n1_fetch_metadata", artifact: "project_path"}
        ],
        outputs: [
          %{artifact: "quality_report", type: :json},
          %{artifact: "quality_score", type: :score}
        ],
        constraints: %{required: false, max_retries: 1, timeout_ms: 90_000},
        tags: [
          "mcp:prismatic-mcp",
          "tool:credo_scan",
          "category:quality"
        ]
      },

      # Node 5: Generate summary report (aggregation)
      %Node{
        id: "n5_generate_report",
        kind: :aggregate,
        name: "Generate quality summary",
        op: "aggregate_quality_metrics",
        params: %{format: "markdown"},
        inputs: [
          %{from: "n2_check_compilation", artifact: "compilation_result"},
          %{from: "n3_run_tests", artifact: "test_results"},
          %{from: "n4_analyze_quality", artifact: "quality_report"}
        ],
        outputs: [
          %{artifact: "summary_report", type: :text},
          %{artifact: "overall_score", type: :score}
        ],
        constraints: %{required: true, max_retries: 0, timeout_ms: 10_000},
        tags: ["aggregation", "reporting"]
      },

      # Node 6: Persist report (side effect)
      %Node{
        id: "n6_save_report",
        kind: :side_effect,
        name: "Save quality report",
        op: "write_file",
        params: %{destination: "quality_report.md"},
        inputs: [
          %{from: "n5_generate_report", artifact: "summary_report"}
        ],
        outputs: [
          %{artifact: "report_path", type: :text}
        ],
        constraints: %{required: false, max_retries: 2, timeout_ms: 5_000},
        tags: ["side_effect:write", "persistence"]
      }
    ]

    edges = [
      # Fetch metadata → Check compilation
      %Edge{
        from: "n1_fetch_metadata",
        to: "n2_check_compilation",
        artifacts: ["project_path"],
        kind: :data
      },

      # Fetch metadata → Run tests (parallel with compilation)
      %Edge{
        from: "n1_fetch_metadata",
        to: "n3_run_tests",
        artifacts: ["project_path"],
        kind: :data
      },

      # Fetch metadata → Analyze quality (parallel with tests and compilation)
      %Edge{
        from: "n1_fetch_metadata",
        to: "n4_analyze_quality",
        artifacts: ["project_path"],
        kind: :data
      },

      # Check compilation → Generate report
      %Edge{
        from: "n2_check_compilation",
        to: "n5_generate_report",
        artifacts: ["compilation_result"],
        kind: :data
      },

      # Run tests → Generate report
      %Edge{
        from: "n3_run_tests",
        to: "n5_generate_report",
        artifacts: ["test_results"],
        kind: :data
      },

      # Analyze quality → Generate report
      %Edge{
        from: "n4_analyze_quality",
        to: "n5_generate_report",
        artifacts: ["quality_report"],
        kind: :data
      },

      # Generate report → Save report
      %Edge{
        from: "n5_generate_report",
        to: "n6_save_report",
        artifacts: ["summary_report"],
        kind: :data
      }
    ]

    outputs = [
      %{from: "n5_generate_report", artifact: "summary_report"},
      %{from: "n5_generate_report", artifact: "overall_score"},
      %{from: "n6_save_report", artifact: "report_path"}
    ]

    metadata = %{
      author: :human,
      source: "MCP Integration Example",
      tags: ["mcp", "quality", "diagnostics", "example"]
    }

    case_struct = %Case{
      case_id: "mcp-integration-example-2025-11-14",
      version: "1.0.0",
      pilot_scenario: "mcp_quality_checks_v1",
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata,
      nodes: nodes,
      edges: edges,
      outputs: outputs
    }

    {:ok, case_struct}
  end

  @doc """
  Returns a minimal MCP example with just compilation check.
  """
  @spec build_minimal() :: {:ok, Case.t()} | {:error, String.t()}
  def build_minimal do
    nodes = [
      %Node{
        id: "n1_check_compilation",
        kind: :mcp_call,
        name: "Check compilation",
        op: "compilation_status",
        params: %{},
        inputs: [],
        outputs: [
          %{artifact: "status", type: :json}
        ],
        constraints: %{required: true, max_retries: 1, timeout_ms: 30_000},
        tags: [
          "mcp:prismatic-mcp",
          "tool:compilation_status"
        ]
      }
    ]

    outputs = [
      %{from: "n1_check_compilation", artifact: "status"}
    ]

    metadata = %{
      author: :human,
      source: "MCP Minimal Example",
      tags: ["mcp", "minimal", "example"]
    }

    case_struct = %Case{
      case_id: "mcp-minimal-example-2025-11-14",
      version: "1.0.0",
      pilot_scenario: "mcp_compilation_check_v1",
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata,
      nodes: nodes,
      edges: [],
      outputs: outputs
    }

    {:ok, case_struct}
  end
end
