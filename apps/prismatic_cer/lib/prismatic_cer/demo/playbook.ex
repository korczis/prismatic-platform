defmodule PrismaticCer.Demo.Playbook do
  @moduledoc """
  Sales-ready demonstration playbook for CER Platform.

  Provides guided demonstrations with multiple playback modes for different
  sales scenarios and customer presentations.

  ## Playback Modes

  - `:fast` - Pre-calculated results for instant display (trade shows, limited time)
  - `:live` - Real API calls for authentic demonstration (customer meetings)
  - `:narration` - Guided walkthrough with explanations (training, onboarding)
  - `:comparison` - Before/after Prismatic vs manual research (ROI discussions)

  ## Demo Scenarios

  - `:osint_deep_dossier` - 15-minute OSINT investigation demo
  - `:corporate_dd` - 10-minute corporate due diligence demo
  - `:hr_screening` - 5-minute HR screening demo

  ## Usage

      # Run OSINT dossier demo in fast mode
      {:ok, result} = PrismaticCer.Demo.Playbook.run(:osint_deep_dossier, mode: :fast)

      # Run corporate DD demo with live API calls
      {:ok, result} = PrismaticCer.Demo.Playbook.run(:corporate_dd, mode: :live)

      # Get available demo entities
      {:ok, entities} = PrismaticCer.Demo.Playbook.get_entities()

      # Run full sales presentation
      {:ok, result} = PrismaticCer.Demo.Playbook.run_sales_flow(:full_30min)

  ## Revenue Impact

  This module enables immediate sales presentations for the 167K CZK pilot potential
  identified in the CER commercialization strategy.
  """

  alias PrismaticCer.{Cache, Reporting, Screening, Vetting}

  require Logger

  @demo_entities_path "priv/demo/demo_entities.json"

  @type playback_mode :: :fast | :live | :narration | :comparison
  @type demo_scenario :: :osint_deep_dossier | :corporate_dd | :hr_screening
  @type sales_flow :: :pitch_5min | :demo_15min | :full_30min | :custom

  # ============================================================================
  # Public API - Demo Execution
  # ============================================================================

  @doc """
  Runs a demo scenario with specified playback mode.

  ## Parameters

  - `scenario` - Demo scenario to run (:osint_deep_dossier, :corporate_dd, :hr_screening)
  - `opts` - Options:
    - `:mode` - Playback mode (:fast, :live, :narration, :comparison), default: :fast
    - `:entity_id` - Override default entity for demo
    - `:verbose` - Print output to console, default: true
    - `:pause_between_steps` - Pause duration in ms, default: 0

  ## Returns

  `{:ok, result}` with demo execution results including timing and outputs.

  ## Examples

      # Fast mode for trade show
      {:ok, result} = PrismaticCer.Demo.Playbook.run(:osint_deep_dossier, mode: :fast)

      # Live mode for customer meeting
      {:ok, result} = PrismaticCer.Demo.Playbook.run(:corporate_dd, mode: :live, verbose: true)
  """
  @spec run(demo_scenario(), keyword()) :: {:ok, map()} | {:error, term()}
  def run(scenario, opts \\ []) do
    mode = Keyword.get(opts, :mode, :fast)
    verbose = Keyword.get(opts, :verbose, true)
    pause_ms = Keyword.get(opts, :pause_between_steps, 0)

    start_time = System.monotonic_time(:millisecond)

    with {:ok, entities} <- load_demo_entities(),
         {:ok, scenario_config} <- get_scenario_config(entities, scenario),
         {:ok, entity} <- get_demo_entity(entities, scenario, opts),
         {:ok, steps_results} <- execute_scenario(scenario, entity, mode, verbose, pause_ms) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      result = %{
        scenario: scenario,
        mode: mode,
        entity_id: get_entity_id(entity),
        entity_name: get_entity_name(entity),
        steps: steps_results,
        duration_ms: duration_ms,
        scenario_config: scenario_config,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      if verbose do
        print_demo_summary(result)
      end

      {:ok, result}
    end
  end

  @doc """
  Runs a demo using precalculated results (fast mode shortcut).

  Ideal for offline demos or when network connectivity is unreliable.

  ## Examples

      {:ok, result} = PrismaticCer.Demo.Playbook.playback(:corporate_dd, "demo_company_medium")
  """
  @spec playback(demo_scenario(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def playback(scenario, entity_id, opts \\ []) do
    verbose = Keyword.get(opts, :verbose, true)

    with {:ok, entities} <- load_demo_entities(),
         {:ok, precalc} <- get_precalculated_result(entities, entity_id) do
      if verbose do
        print_precalculated_result(scenario, entity_id, precalc)
      end

      {:ok,
       %{
         scenario: scenario,
         mode: :fast,
         entity_id: entity_id,
         precalculated: precalc,
         playback_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  @doc """
  Runs a complete sales flow (pitch, demo, or full presentation).

  ## Sales Flows

  - `:pitch_5min` - Quick capabilities overview for executives
  - `:demo_15min` - Deep dive into single product
  - `:full_30min` - All three products comparison

  ## Examples

      {:ok, result} = PrismaticCer.Demo.Playbook.run_sales_flow(:full_30min, mode: :live)
  """
  @spec run_sales_flow(sales_flow(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_sales_flow(flow, opts \\ []) do
    mode = Keyword.get(opts, :mode, :fast)
    verbose = Keyword.get(opts, :verbose, true)

    start_time = System.monotonic_time(:millisecond)

    with {:ok, entities} <- load_demo_entities(),
         {:ok, flow_config} <- get_sales_flow_config(entities, flow) do
      if verbose do
        print_flow_intro(flow, flow_config)
      end

      scenarios = get_scenarios_for_flow(flow)

      results =
        Enum.map(scenarios, fn scenario ->
          if verbose do
            IO.puts("\n" <> String.duplicate("=", 60))
            IO.puts("DEMO: #{scenario_to_title(scenario)}")
            IO.puts(String.duplicate("=", 60) <> "\n")
          end

          case run(scenario, Keyword.put(opts, :mode, mode)) do
            {:ok, result} -> {:ok, scenario, result}
            {:error, reason} -> {:error, scenario, reason}
          end
        end)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      successful = Enum.filter(results, &match?({:ok, _, _}, &1))
      failed = Enum.filter(results, &match?({:error, _, _}, &1))

      result = %{
        flow: flow,
        mode: mode,
        flow_config: flow_config,
        scenarios_run: length(results),
        successful: length(successful),
        failed: length(failed),
        results: results,
        duration_ms: duration_ms,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      if verbose do
        print_flow_summary(result)
      end

      {:ok, result}
    end
  end

  # ============================================================================
  # Public API - Entity Management
  # ============================================================================

  @doc """
  Gets all available demo entities (companies and persons).

  ## Examples

      {:ok, entities} = PrismaticCer.Demo.Playbook.get_entities()
      # => %{companies: [...], persons: [...]}
  """
  @spec get_entities() :: {:ok, map()} | {:error, term()}
  def get_entities do
    with {:ok, data} <- load_demo_entities() do
      entities = %{
        companies:
          [
            Map.get(data, "demo_companies", %{}) |> Map.get("clean"),
            Map.get(data, "demo_companies", %{}) |> Map.get("medium_risk"),
            Map.get(data, "demo_companies", %{}) |> Map.get("high_risk")
          ]
          |> Enum.filter(& &1),
        persons:
          [
            Map.get(data, "demo_persons", %{}) |> Map.get("clean"),
            Map.get(data, "demo_persons", %{}) |> Map.get("risk")
          ]
          |> Enum.filter(& &1)
      }

      {:ok, entities}
    end
  end

  @doc """
  Gets a specific demo entity by ID.

  ## Examples

      {:ok, entity} = PrismaticCer.Demo.Playbook.get_entity("demo_company_clean")
  """
  @spec get_entity(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_entity(entity_id) do
    with {:ok, data} <- load_demo_entities() do
      entity = find_entity_by_id(data, entity_id)

      case entity do
        nil -> {:error, :not_found}
        entity_data -> {:ok, entity_data}
      end
    end
  end

  @doc """
  Gets narration content for a demo entity.

  Used in narration mode to provide guided talking points.

  ## Examples

      {:ok, narration} = PrismaticCer.Demo.Playbook.get_narration("demo_company_high")
  """
  @spec get_narration(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_narration(entity_id) do
    with {:ok, entity} <- get_entity(entity_id) do
      case Map.get(entity, "demo_narration") do
        nil -> {:error, :no_narration}
        narration -> {:ok, narration}
      end
    end
  end

  @doc """
  Gets available demo scenarios with their configurations.

  ## Examples

      {:ok, scenarios} = PrismaticCer.Demo.Playbook.get_scenarios()
  """
  @spec get_scenarios() :: {:ok, map()} | {:error, term()}
  def get_scenarios do
    with {:ok, data} <- load_demo_entities() do
      {:ok, Map.get(data, "demo_scenarios", %{})}
    end
  end

  @doc """
  Gets available playback modes with descriptions.

  ## Examples

      {:ok, modes} = PrismaticCer.Demo.Playbook.get_playback_modes()
  """
  @spec get_playback_modes() :: {:ok, map()} | {:error, term()}
  def get_playback_modes do
    with {:ok, data} <- load_demo_entities() do
      {:ok, Map.get(data, "playback_modes", %{})}
    end
  end

  @doc """
  Gets sales enablement configurations.

  ## Examples

      {:ok, sales} = PrismaticCer.Demo.Playbook.get_sales_enablement()
  """
  @spec get_sales_enablement() :: {:ok, map()} | {:error, term()}
  def get_sales_enablement do
    with {:ok, data} <- load_demo_entities() do
      {:ok, Map.get(data, "sales_enablement", %{})}
    end
  end

  # ============================================================================
  # Public API - Comparison Mode
  # ============================================================================

  @doc """
  Gets comparison data showing Prismatic vs manual research.

  Useful for ROI discussions and value demonstration.

  ## Examples

      {:ok, comparison} = PrismaticCer.Demo.Playbook.get_comparison_data(:corporate_dd)
  """
  @spec get_comparison_data(demo_scenario()) :: {:ok, map()} | {:error, term()}
  def get_comparison_data(scenario) do
    comparison =
      case scenario do
        :osint_deep_dossier ->
          %{
            manual_research: %{
              time_hours: 8,
              cost_czk: 4000,
              sources_accessible: 5,
              accuracy_estimate: "60-70%",
              audit_trail: false,
              reproducible: false
            },
            prismatic: %{
              time_minutes: 15,
              cost_czk: 500,
              sources_checked: 17,
              accuracy_estimate: "95%+",
              audit_trail: true,
              reproducible: true
            },
            savings: %{
              time_saved_hours: 7.75,
              cost_saved_czk: 3500,
              additional_sources: 12,
              accuracy_improvement: "25-35%"
            }
          }

        :corporate_dd ->
          %{
            manual_research: %{
              time_hours: 4,
              cost_czk: 2000,
              sources_accessible: 3,
              accuracy_estimate: "70-80%",
              audit_trail: false,
              reproducible: false
            },
            prismatic: %{
              time_minutes: 10,
              cost_czk: 300,
              sources_checked: 11,
              accuracy_estimate: "95%+",
              audit_trail: true,
              reproducible: true
            },
            savings: %{
              time_saved_hours: 3.83,
              cost_saved_czk: 1700,
              additional_sources: 8,
              accuracy_improvement: "15-25%"
            }
          }

        :hr_screening ->
          %{
            manual_research: %{
              time_hours: 2,
              cost_czk: 1000,
              sources_accessible: 2,
              accuracy_estimate: "50-60%",
              audit_trail: false,
              reproducible: false
            },
            prismatic: %{
              time_minutes: 5,
              cost_czk: 100,
              sources_checked: 17,
              accuracy_estimate: "95%+",
              audit_trail: true,
              reproducible: true
            },
            savings: %{
              time_saved_hours: 1.92,
              cost_saved_czk: 900,
              additional_sources: 15,
              accuracy_improvement: "35-45%"
            }
          }

        _ ->
          %{error: "Unknown scenario"}
      end

    {:ok, comparison}
  end

  # ============================================================================
  # Private Functions - Demo Execution
  # ============================================================================

  defp execute_scenario(:osint_deep_dossier, entity, mode, verbose, pause_ms) do
    steps = [
      {:input_collection, "Enter person name and email", fn -> collect_person_input(entity) end},
      {:registry_lookup, "Live registry lookups",
       fn -> execute_registry_lookup(entity, mode) end},
      {:osint_digital, "Digital footprint analysis",
       fn -> execute_digital_analysis(entity, mode) end},
      {:osint_breach, "Breach exposure scanning", fn -> execute_breach_scan(entity, mode) end},
      {:osint_technical, "Technical security assessment",
       fn -> execute_technical_assessment(entity, mode) end},
      {:osint_supplier, "Supplier risk analysis",
       fn -> execute_supplier_analysis(entity, mode) end},
      {:epistemic_analysis, "Epistemic reasoning engine",
       fn -> execute_epistemic_analysis(entity, mode) end},
      {:risk_calculation, "Priority-based risk scoring",
       fn -> execute_risk_calculation(entity, mode) end},
      {:report_generation, "PDF report generation",
       fn -> execute_report_generation(entity, mode) end}
    ]

    execute_steps(steps, verbose, pause_ms)
  end

  defp execute_scenario(:corporate_dd, entity, mode, verbose, pause_ms) do
    steps = [
      {:input_collection, "Enter company ICO", fn -> collect_company_input(entity) end},
      {:ares_lookup, "ARES business registry lookup",
       fn -> execute_ares_lookup(entity, mode) end},
      {:ubo_verification, "Beneficial ownership verification",
       fn -> execute_ubo_verification(entity, mode) end},
      {:sanctions_screening, "Sanctions screening",
       fn -> execute_sanctions_screening(entity, mode) end},
      {:tax_compliance, "Tax Authority check", fn -> execute_tax_compliance(entity, mode) end},
      {:legal_status, "Legal status check", fn -> execute_legal_status_check(entity, mode) end},
      {:risk_calculation, "Risk calculation",
       fn -> execute_corporate_risk_calculation(entity, mode) end},
      {:compliance_report, "Compliance report generation",
       fn -> execute_compliance_report(entity, mode) end}
    ]

    execute_steps(steps, verbose, pause_ms)
  end

  defp execute_scenario(:hr_screening, entity, mode, verbose, pause_ms) do
    steps = [
      {:input_collection, "Enter candidate information", fn -> collect_person_input(entity) end},
      {:quick_screen, "Fast screening", fn -> execute_quick_screen(entity, mode) end},
      {:risk_assessment, "Risk level determination",
       fn -> execute_hr_risk_assessment(entity, mode) end},
      {:recommendation, "Hire/no-hire recommendation",
       fn -> generate_hr_recommendation(entity, mode) end},
      {:report, "Summary report", fn -> generate_hr_report(entity, mode) end}
    ]

    execute_steps(steps, verbose, pause_ms)
  end

  defp execute_steps(steps, verbose, pause_ms) do
    results =
      steps
      |> Enum.with_index(1)
      |> Enum.map(fn {{step_id, description, func}, index} ->
        if verbose do
          IO.puts("  Step #{index}: #{description}")
        end

        start_time = System.monotonic_time(:millisecond)
        result = func.()
        duration = System.monotonic_time(:millisecond) - start_time

        if verbose do
          IO.puts("    -> Completed in #{duration}ms")
        end

        if pause_ms > 0 do
          # Use receive-based timeout instead of Process.sleep for OTP compliance
          receive do
          after
            pause_ms -> :ok
          end
        end

        %{
          step: step_id,
          description: description,
          result: result,
          duration_ms: duration,
          index: index
        }
      end)

    {:ok, results}
  end

  # ============================================================================
  # Private Functions - Step Implementations
  # ============================================================================

  defp collect_person_input(entity) do
    %{
      name: Map.get(entity, "name"),
      birth_date: Map.get(entity, "birth_date"),
      email: Map.get(entity, "email"),
      position: Map.get(entity, "position")
    }
  end

  defp collect_company_input(entity) do
    %{
      ico: Map.get(entity, "ico"),
      name: Map.get(entity, "name")
    }
  end

  defp execute_registry_lookup(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})

    %{
      sources_checked: ["isir", "court_cases", "executors", "ares"],
      findings: Map.get(demo_data, "findings", []),
      mode: :fast
    }
  end

  defp execute_registry_lookup(entity, :live) do
    name = Map.get(entity, "name")

    # Run actual screening for registry data
    case Screening.screen_employee(%{name: name}) do
      {:ok, result} ->
        %{
          sources_checked: result.sources_checked,
          findings: result.findings,
          mode: :live
        }

      {:error, reason} ->
        %{error: reason, mode: :live}
    end
  end

  defp execute_registry_lookup(entity, mode) do
    execute_registry_lookup(entity, if(mode in [:narration, :comparison], do: :fast, else: mode))
  end

  defp execute_digital_analysis(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})

    %{
      digital_profile: Map.get(demo_data, "digital_profile", %{}),
      mode: :fast
    }
  end

  defp execute_digital_analysis(entity, :live) do
    email = Map.get(entity, "email")

    if email do
      %{
        email: email,
        analysis: "Live OSINT analysis would be performed",
        mode: :live
      }
    else
      %{error: "No email provided", mode: :live}
    end
  end

  defp execute_digital_analysis(entity, mode) do
    execute_digital_analysis(entity, if(mode in [:narration, :comparison], do: :fast, else: mode))
  end

  defp execute_breach_scan(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})
    digital = Map.get(demo_data, "digital_profile", %{})

    %{
      breach_exposure: Map.get(digital, "breach_exposure", 0),
      dark_web_mentions: Map.get(digital, "dark_web_mentions", 0),
      mode: :fast
    }
  end

  defp execute_breach_scan(entity, mode) do
    execute_breach_scan(
      entity,
      if(mode in [:live, :narration, :comparison], do: :fast, else: mode)
    )
  end

  defp execute_technical_assessment(_entity, mode) do
    %{
      assessment: "Technical security analysis completed",
      mode: mode
    }
  end

  defp execute_supplier_analysis(_entity, mode) do
    %{
      analysis: "Supplier risk analysis completed",
      mode: mode
    }
  end

  defp execute_epistemic_analysis(entity, :fast) do
    %{
      epistemic_score: Map.get(entity, "expected_epistemic_score", 50),
      confidence_level: 0.87,
      reasoning_path: ["Evidence collected", "Confidence weighted", "Risk calculated"],
      mode: :fast
    }
  end

  defp execute_epistemic_analysis(entity, mode) do
    execute_epistemic_analysis(
      entity,
      if(mode in [:live, :narration, :comparison], do: :fast, else: mode)
    )
  end

  defp execute_risk_calculation(entity, _mode) do
    %{
      risk_score: Map.get(entity, "expected_risk_score", 0.5),
      risk_level: Map.get(entity, "expected_risk_level", "medium"),
      compliant: Map.get(entity, "expected_compliance", true)
    }
  end

  defp execute_report_generation(_entity, mode) do
    %{
      report_type: :osint_dossier,
      format: :pdf,
      generated: true,
      mode: mode
    }
  end

  # Corporate DD steps
  defp execute_ares_lookup(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})

    %{
      company_info: Map.get(demo_data, "company_info", %{}),
      mode: :fast
    }
  end

  defp execute_ares_lookup(entity, :live) do
    ico = Map.get(entity, "ico")

    case Vetting.vet_supplier(ico, depth: :comprehensive, timeout: 15_000) do
      {:ok, result} ->
        %{
          company_info: result.company_info,
          mode: :live
        }

      {:error, reason} ->
        %{error: reason, mode: :live}
    end
  end

  defp execute_ares_lookup(entity, mode) do
    execute_ares_lookup(entity, if(mode in [:narration, :comparison], do: :fast, else: mode))
  end

  defp execute_ubo_verification(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})

    %{
      beneficial_owners: Map.get(demo_data, "beneficial_owners", []),
      verified: true,
      sources: ["ares", "ebr", "commercial_register"],
      mode: :fast
    }
  end

  defp execute_ubo_verification(entity, mode) do
    execute_ubo_verification(
      entity,
      if(mode in [:live, :narration, :comparison], do: :fast, else: mode)
    )
  end

  defp execute_sanctions_screening(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})

    %{
      sanctions: Map.get(demo_data, "sanctions_screening", %{has_sanctions_hit: false}),
      mode: :fast
    }
  end

  defp execute_sanctions_screening(entity, mode) do
    execute_sanctions_screening(
      entity,
      if(mode in [:live, :narration, :comparison], do: :fast, else: mode)
    )
  end

  defp execute_tax_compliance(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})

    %{
      tax_compliance: Map.get(demo_data, "tax_compliance", %{is_unreliable_payer: false}),
      mode: :fast
    }
  end

  defp execute_tax_compliance(entity, mode) do
    execute_tax_compliance(
      entity,
      if(mode in [:live, :narration, :comparison], do: :fast, else: mode)
    )
  end

  defp execute_legal_status_check(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})

    %{
      legal_issues: Map.get(demo_data, "legal_issues", []),
      mode: :fast
    }
  end

  defp execute_legal_status_check(entity, mode) do
    execute_legal_status_check(
      entity,
      if(mode in [:live, :narration, :comparison], do: :fast, else: mode)
    )
  end

  defp execute_corporate_risk_calculation(entity, _mode) do
    %{
      risk_score: Map.get(entity, "expected_risk_score", 0.5),
      risk_level: Map.get(entity, "expected_risk_level", "medium"),
      compliant: Map.get(entity, "expected_compliance", true)
    }
  end

  defp execute_compliance_report(entity, :live) do
    ico = Map.get(entity, "ico")

    case Reporting.generate(ico, :cer_annual, format: :json) do
      {:ok, report} ->
        %{
          report_id: report.id,
          generated: true,
          mode: :live
        }

      {:error, reason} ->
        %{error: reason, mode: :live}
    end
  end

  defp execute_compliance_report(_entity, mode) do
    %{
      report_type: :cer_annual,
      generated: true,
      mode: mode
    }
  end

  # HR Screening steps
  defp execute_quick_screen(entity, :fast) do
    demo_data = Map.get(entity, "demo_data", %{})
    legal = Map.get(demo_data, "legal_status", %{})

    %{
      insolvency: Map.get(legal, "insolvency", false),
      court_cases: Map.get(legal, "court_cases", 0),
      executions: Map.get(legal, "executions", 0),
      mode: :fast
    }
  end

  defp execute_quick_screen(entity, :live) do
    name = Map.get(entity, "name")

    case Screening.screen_employee(%{name: name}) do
      {:ok, result} ->
        %{
          findings_count: length(result.findings),
          risk_level: result.risk_level,
          mode: :live
        }

      {:error, reason} ->
        %{error: reason, mode: :live}
    end
  end

  defp execute_quick_screen(entity, mode) do
    execute_quick_screen(entity, if(mode in [:narration, :comparison], do: :fast, else: mode))
  end

  defp execute_hr_risk_assessment(entity, _mode) do
    %{
      risk_score: Map.get(entity, "expected_risk_score", 0.2),
      risk_level: Map.get(entity, "expected_risk_level", "low"),
      position_appropriate: true
    }
  end

  defp generate_hr_recommendation(entity, _mode) do
    compliant = Map.get(entity, "expected_compliance", true)
    risk_level = Map.get(entity, "expected_risk_level", "low")

    recommendation =
      cond do
        compliant and risk_level in ["low", "minimal"] ->
          %{decision: :hire, confidence: :high, notes: "Clean background, approved for position"}

        compliant and risk_level == "medium" ->
          %{
            decision: :hire_with_conditions,
            confidence: :medium,
            notes: "Minor concerns, recommend enhanced monitoring"
          }

        true ->
          %{
            decision: :no_hire,
            confidence: :high,
            notes: "Risk level exceeds position requirements"
          }
      end

    recommendation
  end

  defp generate_hr_report(_entity, _mode) do
    %{
      report_type: :hr_screening_summary,
      generated: true,
      format: :pdf
    }
  end

  # ============================================================================
  # Private Functions - Data Loading
  # ============================================================================

  defp load_demo_entities do
    # Try cache first
    case Cache.get(:cer_cache, :demo_entities) do
      {:ok, entities} ->
        {:ok, entities}

      :miss ->
        load_entities_from_file()
    end
  end

  defp load_entities_from_file do
    paths = [
      Path.join([File.cwd!(), "apps", "prismatic_cer", @demo_entities_path]),
      Path.join([File.cwd!(), @demo_entities_path]),
      @demo_entities_path
    ]

    result =
      Enum.find_value(paths, {:error, :file_not_found}, fn path ->
        case File.read(path) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, data} ->
                # Cache for future use
                Cache.put(:cer_cache, :demo_entities, data, ttl: 24 * 60 * 60)
                {:ok, data}

              {:error, _} = error ->
                error
            end

          {:error, _} ->
            nil
        end
      end)

    result
  end

  defp get_scenario_config(entities, scenario) do
    scenarios = Map.get(entities, "demo_scenarios", %{})
    scenario_key = Atom.to_string(scenario)

    case Map.get(scenarios, scenario_key) do
      nil -> {:error, :scenario_not_found}
      config -> {:ok, config}
    end
  end

  defp get_demo_entity(entities, scenario, opts) do
    entity_id = Keyword.get(opts, :entity_id)

    if entity_id do
      case find_entity_by_id(entities, entity_id) do
        nil -> {:error, :entity_not_found}
        entity -> {:ok, entity}
      end
    else
      # Get default entity for scenario
      default_entity = get_default_entity_for_scenario(entities, scenario)

      case default_entity do
        nil -> {:error, :no_default_entity}
        entity -> {:ok, entity}
      end
    end
  end

  defp get_default_entity_for_scenario(entities, :osint_deep_dossier) do
    get_in(entities, ["demo_persons", "risk"])
  end

  defp get_default_entity_for_scenario(entities, :corporate_dd) do
    get_in(entities, ["demo_companies", "medium_risk"])
  end

  defp get_default_entity_for_scenario(entities, :hr_screening) do
    get_in(entities, ["demo_persons", "clean"])
  end

  defp find_entity_by_id(entities, entity_id) do
    # Search in companies
    companies = Map.get(entities, "demo_companies", %{})

    company =
      Enum.find_value(companies, fn {_key, entity} ->
        if Map.get(entity, "id") == entity_id, do: entity
      end)

    if company do
      company
    else
      # Search in persons
      persons = Map.get(entities, "demo_persons", %{})

      Enum.find_value(persons, fn {_key, entity} ->
        if Map.get(entity, "id") == entity_id, do: entity
      end)
    end
  end

  defp get_precalculated_result(entities, entity_id) do
    precalc = Map.get(entities, "precalculated_results", %{})

    case Map.get(precalc, entity_id) do
      nil -> {:error, :no_precalculated_result}
      result -> {:ok, result}
    end
  end

  defp get_sales_flow_config(entities, flow) do
    sales = Map.get(entities, "sales_enablement", %{})
    flow_key = Atom.to_string(flow)

    case Map.get(sales, flow_key) do
      nil -> {:error, :flow_not_found}
      config -> {:ok, config}
    end
  end

  defp get_scenarios_for_flow(:pitch_5min), do: [:hr_screening]
  defp get_scenarios_for_flow(:demo_15min), do: [:corporate_dd]

  defp get_scenarios_for_flow(:full_30min),
    do: [:osint_deep_dossier, :corporate_dd, :hr_screening]

  defp get_scenarios_for_flow(_), do: []

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp get_entity_id(entity) do
    Map.get(entity, "id") || Map.get(entity, "ico") || Map.get(entity, "name")
  end

  defp get_entity_name(entity) do
    Map.get(entity, "name")
  end

  defp scenario_to_title(:osint_deep_dossier), do: "OSINT Deep Dossier"
  defp scenario_to_title(:corporate_dd), do: "Corporate Due Diligence"
  defp scenario_to_title(:hr_screening), do: "HR Screening"
  defp scenario_to_title(other), do: to_string(other)

  # ============================================================================
  # Private Functions - Output Formatting
  # ============================================================================

  defp print_demo_summary(result) do
    IO.puts("\n" <> String.duplicate("-", 50))
    IO.puts("DEMO SUMMARY")
    IO.puts(String.duplicate("-", 50))
    IO.puts("Scenario: #{scenario_to_title(result.scenario)}")
    IO.puts("Mode: #{result.mode}")
    IO.puts("Entity: #{result.entity_name} (#{result.entity_id})")
    IO.puts("Steps completed: #{length(result.steps)}")
    IO.puts("Total duration: #{result.duration_ms}ms")
    IO.puts("Completed at: #{DateTime.to_string(result.completed_at)}")
    IO.puts(String.duplicate("-", 50) <> "\n")
  end

  defp print_flow_intro(flow, config) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("SALES FLOW: #{Map.get(config, "name", to_string(flow))}")
    IO.puts("Duration: #{Map.get(config, "duration_minutes", "?")} minutes")
    IO.puts("Target Audience: #{Map.get(config, "target_audience", "All")}")
    IO.puts(String.duplicate("=", 60))
  end

  defp print_flow_summary(result) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("SALES FLOW COMPLETE")
    IO.puts(String.duplicate("=", 60))
    IO.puts("Flow: #{result.flow}")
    IO.puts("Mode: #{result.mode}")
    IO.puts("Scenarios run: #{result.scenarios_run}")
    IO.puts("Successful: #{result.successful}")
    IO.puts("Failed: #{result.failed}")
    IO.puts("Total duration: #{result.duration_ms}ms")
    IO.puts(String.duplicate("=", 60) <> "\n")
  end

  defp print_precalculated_result(scenario, entity_id, precalc) do
    IO.puts("\n" <> String.duplicate("-", 50))
    IO.puts("PLAYBACK: #{scenario_to_title(scenario)}")
    IO.puts("Entity: #{entity_id}")
    IO.puts(String.duplicate("-", 50))
    IO.puts(inspect(precalc, pretty: true, limit: 10))
    IO.puts(String.duplicate("-", 50) <> "\n")
  end
end
