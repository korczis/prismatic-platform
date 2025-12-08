defmodule PrismaticCer.Demo do
  @moduledoc """
  Demo data and guided walkthrough for CER Platform staging environment.

  Provides:
  - Demo company data loading
  - Guided demo flows for customer presentations
  - Sample screening and vetting results
  - Demo reset functionality

  ## Usage

      # Load demo data
      PrismaticCer.Demo.load_demo_data()

      # Get demo companies
      {:ok, companies} = PrismaticCer.Demo.get_demo_companies()

      # Run guided demo
      PrismaticCer.Demo.run_guided_demo()

      # Reset demo environment
      PrismaticCer.Demo.reset()
  """

  require Logger

  @demo_data_path "priv/demo/demo_companies.json"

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

  # Private functions

  defp read_demo_file do
    app_dir = Application.app_dir(:prismatic_cer)
    file_path = Path.join(app_dir, @demo_data_path)

    case File.read(file_path) do
      {:ok, content} ->
        {:ok, content}

      {:error, :enoent} ->
        # Try relative path for development
        case File.read(@demo_data_path) do
          {:ok, content} -> {:ok, content}
          error -> error
        end

      error ->
        error
    end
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
    try do
      case :ets.lookup(:cer_cache, {:demo_company, "05207321"}) do
        [_] -> true
        [] -> false
      end
    rescue
      _ -> false
    end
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
