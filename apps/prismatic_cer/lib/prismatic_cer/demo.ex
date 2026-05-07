# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Demo walkthrough — stdout output is intentional.
defmodule PrismaticCer.Demo do
  @moduledoc """
  Demo data and guided walkthrough for CER Platform staging environment.

  Provides:
  - Demo company data loading
  - Guided demo flows for customer presentations
  - Sample screening and vetting results
  - Demo reset functionality
  - Sales-ready playback modes (via Demo.Playbook)

  ## Quick Start

      # Load demo data
      PrismaticCer.Demo.load_demo_data()

      # Get demo companies
      {:ok, companies} = PrismaticCer.Demo.get_demo_companies()

      # Run guided demo
      PrismaticCer.Demo.run_guided_demo()

      # Reset demo environment
      PrismaticCer.Demo.reset()

  ## Sales-Ready Demos (via Demo.Playbook)

      # Run OSINT dossier demo
      {:ok, result} = PrismaticCer.Demo.Playbook.run(:osint_deep_dossier, mode: :fast)

      # Run corporate DD demo
      {:ok, result} = PrismaticCer.Demo.Playbook.run(:corporate_dd, mode: :live)

      # Run HR screening demo
      {:ok, result} = PrismaticCer.Demo.Playbook.run(:hr_screening, mode: :narration)

      # Get demo entities
      {:ok, entities} = PrismaticCer.Demo.Playbook.get_entities()

  ## Mix Tasks

      mix cer.demo load          # Load demo data
      mix cer.demo status        # Show demo status
      mix cer.demo.playbook list # List available demos
      mix cer.demo.playbook hr   # Run HR screening demo
      mix cer.demo.playbook dd   # Run corporate DD demo
      mix cer.demo.playbook osint # Run OSINT dossier demo
      mix cer.demo.playbook full # Run full 30-minute presentation

  See `PrismaticCer.Demo.Playbook` for comprehensive sales demonstration capabilities.
  """

  require Logger

  @demo_data_path "priv/demo/demo_companies.json"
  @demo_entities_path "priv/demo/demo_entities.json"

  @doc """
  Loads demo data from priv/demo/demo_companies.json into the cache.

  Returns {:ok, summary} with counts of loaded entities.
  """
  @spec load_demo_data() :: {:ok, map()} | {:error, term()}
  def load_demo_data do
    with {:ok, json_content} <- read_demo_file(),
         {:ok, data} <- Jason.decode(json_content),
         :ok <- load_companies(data["companies"] || []),
         :ok <- load_employees(data["demo_employees"] || []) do
      summary = %{
        companies_loaded: length(data["companies"] || []),
        employees_loaded: length(data["demo_employees"] || []),
        reports_available: length(data["report_samples"] || []),
        loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Logger.info("[CER Demo] Demo data loaded: #{inspect(summary)}")
      {:ok, summary}
    else
      {:error, reason} = error ->
        Logger.error("[CER Demo] Failed to load demo data: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Returns the list of demo companies with their expected scenarios.
  """
  @spec get_demo_companies() :: {:ok, [map()]} | {:error, term()}
  def get_demo_companies do
    case read_demo_file() do
      {:ok, json_content} ->
        case Jason.decode(json_content) do
          {:ok, data} -> {:ok, data["companies"] || []}
          error -> error
        end

      error ->
        error
    end
  end

  @doc """
  Returns the list of demo employees with their expected scenarios.
  """
  @spec get_demo_employees() :: {:ok, [map()]} | {:error, term()}
  def get_demo_employees do
    case read_demo_file() do
      {:ok, json_content} ->
        case Jason.decode(json_content) do
          {:ok, data} -> {:ok, data["demo_employees"] || []}
          error -> error
        end

      error ->
        error
    end
  end

  @doc """
  Runs a guided demo flow for customer presentations.

  Returns a step-by-step demo script with live results.
  """
  @spec run_guided_demo(keyword()) :: {:ok, map()} | {:error, term()}
  def run_guided_demo(opts \\ []) do
    verbose = Keyword.get(opts, :verbose, true)

    demo_steps = [
      {:intro, "CER Platform Demo - Critical Entity Resilience Compliance"},
      {:step, 1, "Supplier Vetting", &demo_supplier_vetting/1},
      {:step, 2, "Employee Screening", &demo_employee_screening/1},
      {:step, 3, "Risk Assessment", &demo_risk_assessment/1},
      {:step, 4, "Compliance Reporting", &demo_compliance_report/1},
      {:step, 5, "Continuous Monitoring", &demo_monitoring/1},
      {:summary, "Demo Complete"}
    ]

    results =
      Enum.map(demo_steps, fn
        {:intro, title} ->
          if verbose, do: IO.puts("\n=== #{title} ===\n")
          {:intro, title}

        {:step, num, name, func} ->
          if verbose, do: IO.puts("\n--- Step #{num}: #{name} ---\n")
          result = func.(opts)
          if verbose, do: IO.puts("Result: #{inspect(result, pretty: true, limit: 5)}")
          {:step, num, name, result}

        {:summary, title} ->
          if verbose, do: IO.puts("\n=== #{title} ===\n")
          {:summary, title}
      end)

    {:ok, %{steps: results, completed_at: DateTime.utc_now()}}
  end

  @doc """
  Resets the demo environment by clearing cached demo data.
  """
  @spec reset() :: :ok
  def reset do
    # Clear demo data from ETS caches
    tables = [:cer_cache, :cer_screening, :cer_vetting, :cer_risk]

    Enum.each(tables, fn table ->
      try do
        :ets.delete_all_objects(table)
        Logger.info("[CER Demo] Cleared table: #{table}")
      rescue
        ArgumentError -> :ok
      end
    end)

    Logger.info("[CER Demo] Demo environment reset complete")
    :ok
  end

  @doc """
  Returns demo environment status.
  """
  @spec status() :: map()
  def status do
    %{
      demo_mode: demo_mode_enabled?(),
      environment: System.get_env("CER_ENVIRONMENT", "unknown"),
      demo_data_loaded: demo_data_loaded?(),
      cache_tables: get_cache_status(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Checks if demo mode is enabled.
  """
  @spec demo_mode_enabled?() :: boolean()
  def demo_mode_enabled? do
    System.get_env("CER_DEMO_MODE", "false") == "true" ||
      Application.get_env(:prismatic_cer, :demo_mode, false)
  end

  @doc """
  Gets demo entities from the enhanced demo_entities.json file.

  Returns companies and persons organized by risk level.
  """
  @spec get_demo_entities() :: {:ok, map()} | {:error, term()}
  def get_demo_entities do
    case read_demo_entities_file() do
      {:ok, json_content} ->
        case Jason.decode(json_content) do
          {:ok, data} ->
            entities = %{
              companies: extract_demo_companies(data),
              persons: extract_demo_persons(data),
              scenarios: Map.get(data, "demo_scenarios", %{}),
              playback_modes: Map.get(data, "playback_modes", %{}),
              sales_enablement: Map.get(data, "sales_enablement", %{})
            }
            {:ok, entities}

          error ->
            error
        end

      error ->
        error
    end
  end

  @doc """
  Gets a specific demo entity by ID.

  ## Examples

      {:ok, entity} = PrismaticCer.Demo.get_demo_entity("demo_company_clean")
      {:ok, entity} = PrismaticCer.Demo.get_demo_entity("demo_person_risk")
  """
  @spec get_demo_entity(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_demo_entity(entity_id) do
    case get_demo_entities() do
      {:ok, entities} ->
        entity =
          Enum.find(entities.companies ++ entities.persons, fn e ->
            Map.get(e, "id") == entity_id
          end)

        case entity do
          nil -> {:error, :not_found}
          found -> {:ok, found}
        end

      error ->
        error
    end
  end

  @doc """
  Loads all demo data (both legacy and enhanced entities).
  """
  @spec setup() :: {:ok, map()} | {:error, term()}
  def setup do
    with {:ok, legacy} <- load_demo_data(),
         {:ok, entities} <- get_demo_entities() do
      # Cache enhanced entities
      PrismaticCer.Cache.put(:cer_cache, :demo_entities, entities, ttl: :infinity)

      {:ok, %{
        legacy_data: legacy,
        enhanced_entities: %{
          companies: length(entities.companies),
          persons: length(entities.persons),
          scenarios: map_size(entities.scenarios)
        },
        loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }}
    else
      {:error, reason} = error ->
        Logger.warning("Demo setup failed: #{inspect(reason)}")
        error

      error ->
        Logger.warning("Demo setup unexpected error: #{inspect(error)}")
        {:error, {:setup_failed, error}}
    end
  end

  # Private functions

  defp read_demo_file do
    read_file_with_fallbacks(@demo_data_path)
  end

  defp read_demo_entities_file do
    read_file_with_fallbacks(@demo_entities_path)
  end

  defp read_file_with_fallbacks(relative_path) do
    # Try multiple paths for both compiled and development environments
    paths = [
      # Compiled app path
      Path.join(Application.app_dir(:prismatic_cer), relative_path),
      # Development paths
      Path.join([File.cwd!(), "apps", "prismatic_cer", relative_path]),
      Path.join(File.cwd!(), relative_path),
      relative_path
    ]

    Enum.find_value(paths, {:error, :enoent}, fn path ->
      case File.read(path) do
        {:ok, content} -> {:ok, content}
        {:error, _} -> nil
      end
    end)
  end

  defp extract_demo_companies(data) do
    companies = Map.get(data, "demo_companies", %{})

    [
      Map.get(companies, "clean"),
      Map.get(companies, "medium_risk"),
      Map.get(companies, "high_risk")
    ]
    |> Enum.filter(& &1)
  end

  defp extract_demo_persons(data) do
    persons = Map.get(data, "demo_persons", %{})

    [
      Map.get(persons, "clean"),
      Map.get(persons, "risk")
    ]
    |> Enum.filter(& &1)
  end

  defp load_companies(companies) do
    Enum.each(companies, fn company ->
      # Pre-cache company data for demo scenarios
      cache_key = {:demo_company, company["ico"]}
      PrismaticCer.Cache.put(:cer_cache, cache_key, company, ttl: :infinity)
    end)

    :ok
  end

  defp load_employees(employees) do
    Enum.each(employees, fn employee ->
      # Pre-cache employee data for demo scenarios
      cache_key = {:demo_employee, employee["name"]}
      PrismaticCer.Cache.put(:cer_cache, cache_key, employee, ttl: :infinity)
    end)

    :ok
  end

  defp demo_data_loaded? do
    case :ets.lookup(:cer_cache, {:demo_company, "05207321"}) do
      [_] -> true
      [] -> false
    end
  rescue
    _ -> false
  end

  defp get_cache_status do
    tables = [:cer_cache, :cer_screening, :cer_vetting, :cer_risk]

    Enum.map(tables, fn table ->
      try do
        info = :ets.info(table)

        {table,
         %{
           exists: info != :undefined,
           size: if(info, do: Keyword.get(info, :size, 0), else: 0)
         }}
      rescue
        _ -> {table, %{exists: false, size: 0}}
      end
    end)
    |> Map.new()
  end

  # Demo step implementations

  defp demo_supplier_vetting(_opts) do
    # Demo with a known low-risk company
    ico = "05207321"

    case PrismaticCer.vet_supplier(ico) do
      {:ok, result} ->
        %{
          ico: ico,
          company_name: result.company_name,
          risk_level: result.risk_level,
          compliant: result.compliant,
          risk_score: result.risk_score
        }

      {:error, reason} ->
        %{error: reason, ico: ico}
    end
  end

  defp demo_employee_screening(_opts) do
    # Demo with a clean employee profile
    params = %{
      name: "Jan Novak",
      birth_date: ~D[1985-03-15],
      position: "IT Administrator",
      access_level: :critical
    }

    case PrismaticCer.screen_employee(params) do
      {:ok, result} ->
        %{
          name: result.name,
          risk_level: result.risk_level,
          compliant: result.compliant,
          sources_checked: length(result.sources_checked)
        }

      {:error, reason} ->
        %{error: reason, name: params.name}
    end
  end

  defp demo_risk_assessment(_opts) do
    # Demo risk assessment for a supplier
    ico = "28536495"

    case PrismaticCer.assess_risk(ico, :supplier) do
      {:ok, assessment} ->
        %{
          entity_id: ico,
          entity_type: :supplier,
          score: assessment.score,
          level: assessment.level,
          compliant: assessment.compliant
        }

      {:error, reason} ->
        %{error: reason, entity_id: ico}
    end
  end

  defp demo_compliance_report(_opts) do
    # Generate a sample compliance report
    ico = "25788001"

    case PrismaticCer.generate_report(ico, :cer_annual, format: :json) do
      {:ok, report} ->
        %{
          report_id: report.id,
          type: report.type,
          generated_at: report.generated_at,
          status: Map.get(report, :status, :completed)
        }

      {:error, reason} ->
        %{error: reason, ico: ico}
    end
  end

  defp demo_monitoring(_opts) do
    # Demo monitoring setup (but don't actually start for staging)
    %{
      feature: "Continuous Monitoring",
      description: "Real-time monitoring of ISIR, court cases, and registry changes",
      demo_note: "Monitoring demo - actual monitoring disabled in staging",
      capabilities: [
        "ISIR insolvency detection",
        "Court case filing alerts",
        "Commercial register changes",
        "Media monitoring",
        "Webhook notifications"
      ]
    }
  end
end
