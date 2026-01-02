defmodule IR.Examples.E2EOSINT do
  @moduledoc """
  Concrete IR instance for E2E OSINT investigation workflow.

  This module provides a complete example of an IR Case for the pilot scenario:
  Email/IČO investigation with OSINT collection, IR analysis, and report synthesis.

  ## Workflow Steps

  1. **n1_fetch_case** (input) - Retrieve case from database
  2. **n2_email_intelligence** (transform) - Email breaches, reputation, WHOIS
  3. **n3_osint_engines** (transform) - Multi-engine OSINT search
  4. **n4_czech_business** (transform) - Czech business registry lookup
  5. **n5_risk_analysis** (transform) - Risk assessment and scoring
  6. **n6_identity_analysis** (transform) - Identity verification
  7. **n7_synthesize_report** (aggregate) - Combine all IRResults
  8. **n8_save_report** (side_effect) - Save to database
  9. **n9_export_markdown** (side_effect) - Generate markdown

  ## Usage

      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      :ok = IR.Validator.validate(ir_case)
  """

  alias IR.{Case, Node, Edge}

  @doc """
  Builds a complete IR Case for the E2E OSINT pilot scenario.
  """
  @spec build(keyword()) :: {:ok, Case.t()} | {:error, String.t()}
  @doc """
  Executes build.

    iex> IR.Examples.E2EOSINT.build(arg_1)
    result

    iex> IR.Examples.E2EOSINT.build(arg_2)
    result

    iex> IR.Examples.E2EOSINT.build(arg_3)
    result
  """
  def build(overrides \\ []) do
    case_id = Keyword.get(overrides, :case_id, "ir-case-2025-11-14-0001")
    case_identifier = Keyword.get(overrides, :case_identifier, "jan.hladik@example.com")

    ir_case = %Case{
      case_id: case_id,
      version: "1.0.0",
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      pilot_scenario: "e2e_osint_investigation_v1",
      metadata: %{
        author: :llm,
        source: "epistemic-run",
        tags: ["osint", "email-investigation", "pilot"]
      },
      nodes: build_nodes(case_identifier),
      edges: build_edges(),
      outputs: build_outputs()
    }

    case IR.Validator.validate(ir_case) do
      :ok -> {:ok, ir_case}
      {:error, errors} -> {:error, "IR validation failed: #{inspect(errors)}"}
    end
  end

  # === Nodes ===

  defp build_nodes(case_identifier) do
    [
      build_n1_fetch_case(case_identifier),
      build_n2_email_intelligence(),
      build_n3_osint_engines(),
      build_n4_czech_business(),
      build_n5_risk_analysis(),
      build_n6_identity_analysis(),
      build_n7_synthesize_report(),
      build_n8_save_report(),
      build_n9_export_markdown()
    ]
  end

  # n1: Fetch case data (INPUT)
  defp build_n1_fetch_case(case_identifier) do
    %Node{
      id: "n1_fetch_case",
      kind: :input,
      name: "Fetch investigation case data",
      description: "Retrieve case information from database",
      op: "fetch_case_data",
      params: %{case_identifier: case_identifier},
      inputs: [],
      outputs: [
        %{artifact: "case_identifier", type: :text, schema: nil},
        %{artifact: "identifier_type", type: :text, schema: nil}
      ],
      constraints: %{
        required: true,
        max_retries: 2,
        timeout_ms: 5_000,
        idempotent: true
      },
      guards: nil,
      tags: ["db:read", "storage:ecto"]
    }
  end

  # n2: Email intelligence (TRANSFORM - OSINT)
  defp build_n2_email_intelligence do
    %Node{
      id: "n2_email_intelligence",
      kind: :transform,
      name: "Email intelligence (breaches, reputation, WHOIS)",
      description: "Fetch email breaches, reputation score, and WHOIS data",
      op: "osint_email_intelligence",
      params: %{
        check_breaches: true,
        check_reputation: true,
        check_whois: true
      },
      inputs: [
        %{from: "n1_fetch_case", artifact: "case_identifier"}
      ],
      outputs: [
        %{artifact: "email_breaches", type: :json, schema: nil},
        %{artifact: "email_reputation", type: :json, schema: nil},
        %{artifact: "whois_data", type: :json, schema: nil}
      ],
      constraints: %{
        required: true,
        max_retries: 2,
        timeout_ms: 30_000,
        idempotent: true
      },
      guards: nil,
      tags: [
        "agent:email-intelligence-specialist",
        "mcp:haveibeenpwned",
        "capability:breach_detection"
      ]
    }
  end

  # n3: Multi-engine OSINT (TRANSFORM - OSINT)
  defp build_n3_osint_engines do
    %Node{
      id: "n3_osint_engines",
      kind: :transform,
      name: "Multi-engine OSINT search",
      description: "Search across Google, Bing, DuckDuckGo, and extract social profiles",
      op: "osint_engines_search",
      params: %{
        engines: ["google", "bing", "duckduckgo"],
        include_social: true
      },
      inputs: [
        %{from: "n1_fetch_case", artifact: "case_identifier"}
      ],
      outputs: [
        %{artifact: "search_results", type: :json, schema: nil},
        %{artifact: "social_profiles", type: :json, schema: nil}
      ],
      constraints: %{
        required: true,
        max_retries: 2,
        timeout_ms: 30_000,
        idempotent: true
      },
      guards: nil,
      tags: [
        "agent:osint-engines-specialist",
        "mcp:multi-engine-search",
        "capability:web_search"
      ]
    }
  end

  # n4: Czech business registry (TRANSFORM - OSINT)
  defp build_n4_czech_business do
    %Node{
      id: "n4_czech_business",
      kind: :transform,
      name: "Czech business registry lookup",
      description: "Query ARES registry for IČO and extract company data",
      op: "osint_czech_business",
      params: %{
        registry: "ares",
        include_court_cases: true
      },
      inputs: [
        %{from: "n1_fetch_case", artifact: "case_identifier"}
      ],
      outputs: [
        %{artifact: "business_data", type: :json, schema: nil},
        %{artifact: "court_cases", type: :json, schema: nil}
      ],
      constraints: %{
        required: false,
        max_retries: 2,
        timeout_ms: 30_000,
        idempotent: true
      },
      guards: [
        %{
          condition: "identifier_type == 'ico'",
          on_fail: "skip_node"
        }
      ],
      tags: [
        "agent:czech-business-intelligence-specialist",
        "mcp:ares_api",
        "capability:registry_lookup"
      ]
    }
  end

  # n5: Risk analysis (TRANSFORM - IR)
  defp build_n5_risk_analysis do
    %Node{
      id: "n5_risk_analysis",
      kind: :transform,
      name: "Risk assessment and scoring",
      description: "Analyze risk level based on OSINT data and calculate risk score",
      op: "analyze_risk",
      params: %{include_mitigation: true},
      inputs: [
        %{from: "n2_email_intelligence", artifact: "email_breaches"},
        %{from: "n2_email_intelligence", artifact: "email_reputation"},
        %{from: "n3_osint_engines", artifact: "search_results"},
        %{from: "n4_czech_business", artifact: "business_data"}
      ],
      outputs: [
        %{artifact: "risk_assessment", type: :json, schema: nil},
        %{artifact: "risk_score", type: :score, schema: nil}
      ],
      constraints: %{
        required: true,
        max_retries: 1,
        timeout_ms: 20_000,
        idempotent: true
      },
      guards: nil,
      tags: [
        "agent:risk-intelligence-commander",
        "capability:risk_analysis"
      ]
    }
  end

  # n6: Identity verification (TRANSFORM - IR)
  defp build_n6_identity_analysis do
    %Node{
      id: "n6_identity_analysis",
      kind: :transform,
      name: "Identity verification and correlation",
      description: "Verify identity across sources and calculate confidence score",
      op: "analyze_identity",
      params: %{confidence_threshold: 0.8},
      inputs: [
        %{from: "n2_email_intelligence", artifact: "whois_data"},
        %{from: "n3_osint_engines", artifact: "social_profiles"},
        %{from: "n4_czech_business", artifact: "business_data"}
      ],
      outputs: [
        %{artifact: "identity_verification", type: :json, schema: nil},
        %{artifact: "identity_confidence", type: :score, schema: nil}
      ],
      constraints: %{
        required: true,
        max_retries: 1,
        timeout_ms: 20_000,
        idempotent: true
      },
      guards: nil,
      tags: [
        "agent:identity-intelligence-commander",
        "capability:identity_verification"
      ]
    }
  end

  # n7: Report synthesis (AGGREGATE)
  defp build_n7_synthesize_report do
    %Node{
      id: "n7_synthesize_report",
      kind: :aggregate,
      name: "Synthesize epistemic report",
      description: "Combine all OSINT and IR results into coherent report",
      op: "synthesize_report",
      params: %{
        format: "epistemic_report",
        include_evidence: true
      },
      inputs: [
        %{from: "n2_email_intelligence", artifact: "email_breaches"},
        %{from: "n2_email_intelligence", artifact: "email_reputation"},
        %{from: "n3_osint_engines", artifact: "social_profiles"},
        %{from: "n4_czech_business", artifact: "business_data"},
        %{from: "n5_risk_analysis", artifact: "risk_assessment"},
        %{from: "n6_identity_analysis", artifact: "identity_verification"}
      ],
      outputs: [
        %{artifact: "epistemic_report", type: :json, schema: nil}
      ],
      constraints: %{
        required: true,
        max_retries: 1,
        timeout_ms: 10_000,
        idempotent: true
      },
      guards: nil,
      tags: ["report:synthesis"]
    }
  end

  # n8: Save report (SIDE EFFECT)
  defp build_n8_save_report do
    %Node{
      id: "n8_save_report",
      kind: :side_effect,
      name: "Save report to database",
      description: "Persist epistemic report to PostgreSQL",
      op: "save_report",
      params: %{table: "epistemic_reports"},
      inputs: [
        %{from: "n7_synthesize_report", artifact: "epistemic_report"}
      ],
      outputs: [
        %{artifact: "report_id", type: :id, schema: nil}
      ],
      constraints: %{
        required: true,
        max_retries: 2,
        timeout_ms: 5_000,
        idempotent: true
      },
      guards: nil,
      tags: ["db:write", "storage:ecto"]
    }
  end

  # n9: Export markdown (SIDE EFFECT)
  defp build_n9_export_markdown do
    %Node{
      id: "n9_export_markdown",
      kind: :side_effect,
      name: "Generate markdown export",
      description: "Create markdown file for report download",
      op: "export_markdown",
      params: %{output_dir: "/tmp/reports"},
      inputs: [
        %{from: "n7_synthesize_report", artifact: "epistemic_report"},
        %{from: "n8_save_report", artifact: "report_id"}
      ],
      outputs: [
        %{artifact: "markdown_path", type: :text, schema: nil}
      ],
      constraints: %{
        required: false,
        max_retries: 1,
        timeout_ms: 3_000,
        idempotent: true
      },
      guards: nil,
      tags: ["export:markdown"]
    }
  end

  # === Edges ===

  defp build_edges do
    [
      # INPUT → OSINT Collection (3 parallel paths)
      %Edge{from: "n1_fetch_case", to: "n2_email_intelligence", artifacts: ["case_identifier"], kind: :data},
      %Edge{from: "n1_fetch_case", to: "n3_osint_engines", artifacts: ["case_identifier"], kind: :data},
      %Edge{from: "n1_fetch_case", to: "n4_czech_business", artifacts: ["case_identifier"], kind: :data},

      # OSINT → Risk Analysis (fan-in)
      %Edge{
        from: "n2_email_intelligence",
        to: "n5_risk_analysis",
        artifacts: ["email_breaches", "email_reputation"],
        kind: :data
      },
      %Edge{from: "n3_osint_engines", to: "n5_risk_analysis", artifacts: ["search_results"], kind: :data},
      %Edge{from: "n4_czech_business", to: "n5_risk_analysis", artifacts: ["business_data"], kind: :data},

      # OSINT → Identity Analysis (fan-in)
      %Edge{from: "n2_email_intelligence", to: "n6_identity_analysis", artifacts: ["whois_data"], kind: :data},
      %Edge{from: "n3_osint_engines", to: "n6_identity_analysis", artifacts: ["social_profiles"], kind: :data},
      %Edge{from: "n4_czech_business", to: "n6_identity_analysis", artifacts: ["business_data"], kind: :data},

      # All → Report Synthesis (complete fan-in)
      %Edge{
        from: "n2_email_intelligence",
        to: "n7_synthesize_report",
        artifacts: ["email_breaches", "email_reputation"],
        kind: :data
      },
      %Edge{from: "n3_osint_engines", to: "n7_synthesize_report", artifacts: ["social_profiles"], kind: :data},
      %Edge{from: "n4_czech_business", to: "n7_synthesize_report", artifacts: ["business_data"], kind: :data},
      %Edge{from: "n5_risk_analysis", to: "n7_synthesize_report", artifacts: ["risk_assessment"], kind: :data},
      %Edge{
        from: "n6_identity_analysis",
        to: "n7_synthesize_report",
        artifacts: ["identity_verification"],
        kind: :data
      },

      # Report → Side Effects (sequential)
      %Edge{from: "n7_synthesize_report", to: "n8_save_report", artifacts: ["epistemic_report"], kind: :data},
      %Edge{from: "n7_synthesize_report", to: "n9_export_markdown", artifacts: ["epistemic_report"], kind: :data},
      %Edge{from: "n8_save_report", to: "n9_export_markdown", artifacts: ["report_id"], kind: :data}
    ]
  end

  # === Outputs ===

  defp build_outputs do
    [
      %{from: "n7_synthesize_report", artifact: "epistemic_report", as: "final_report"},
      %{from: "n8_save_report", artifact: "report_id", as: "report_id"},
      %{from: "n9_export_markdown", artifact: "markdown_path", as: "markdown_export"}
    ]
  end

  @doc """
  Returns a visual representation of the workflow DAG.
  """
  @spec workflow_graph() :: String.t()
  def workflow_graph do
    """
    E2E OSINT Investigation Workflow (9 nodes, 17 edges)

    n1_fetch_case (INPUT)
        │
        ├─────────────┬─────────────┐
        ↓             ↓             ↓
    n2_email      n3_osint     n4_czech
        │             │             │ (conditional)
        │             │             │
        └──────┬──────┴──────┬──────┘
               ↓             ↓
           n5_risk      n6_identity
               │             │
               └──────┬──────┘
                      ↓
              n7_synthesize (AGGREGATE)
                      │
                      ├───────────┐
                      ↓           ↓
                n8_save    n9_export (SIDE EFFECTS)

    Parallelism:
    - n2, n3, n4 execute in parallel (OSINT collection)
    - n5, n6 execute in parallel after OSINT (IR analysis)
    - n8, n9 execute sequentially (side effects with dependency)
    """
  end
end
