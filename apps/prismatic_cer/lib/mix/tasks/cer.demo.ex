defmodule Mix.Tasks.Cer.Demo do
  @shortdoc "Load and manage CER demo data"

  @moduledoc """
  Mix task for managing CER demo environment.

  ## Usage

      # Load demo data
      mix cer.demo load

      # Show demo status
      mix cer.demo status

      # List demo companies
      mix cer.demo companies

      # List demo employees
      mix cer.demo employees

      # Run guided demo
      mix cer.demo run

      # Reset demo environment
      mix cer.demo reset

  ## Demo Companies

  The demo includes Czech companies showcasing different risk levels:
  - Low risk (clean companies)
  - Medium risk (with court cases)
  - High risk (insolvency)
  - Critical infrastructure (energy, transport, finance)

  ## Demo Employees

  Sample employees for screening demonstrations:
  - Clean profiles (IT Admin, Finance Director)
  - Enhanced screening (Security Officer)
  - Medium risk (External Contractor)
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic_cer)

    case args do
      ["load"] -> load_demo_data()
      ["status"] -> show_status()
      ["companies"] -> list_companies()
      ["employees"] -> list_employees()
      ["run"] -> run_guided_demo()
      ["run", "--verbose"] -> run_guided_demo(verbose: true)
      ["reset"] -> reset_demo()
      _ -> print_help()
    end
  end

  defp load_demo_data do
    Mix.shell().info("\nLoading CER demo data...")

    case PrismaticCer.Demo.load_demo_data() do
      {:ok, summary} ->
        Mix.shell().info("""

        Demo Data Loaded Successfully
        =============================
        Companies: #{summary.companies_loaded}
        Employees: #{summary.employees_loaded}
        Reports Available: #{summary.reports_available}
        Loaded At: #{format_datetime(summary.loaded_at)}
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to load demo data: #{inspect(reason)}")
    end
  end

  defp show_status do
    status = PrismaticCer.Demo.status()

    Mix.shell().info("""

    CER Demo Environment Status
    ===========================
    Demo Mode: #{if status.demo_mode, do: "ENABLED", else: "DISABLED"}
    Environment: #{status.environment}
    Demo Data Loaded: #{if status.demo_data_loaded, do: "YES", else: "NO"}
    Timestamp: #{format_datetime(status.timestamp)}

    Cache Tables:
    #{format_cache_tables(status.cache_tables)}
    """)
  end

  defp list_companies do
    case PrismaticCer.Demo.get_demo_companies() do
      {:ok, companies} ->
        Mix.shell().info("""

        Demo Companies (#{length(companies)})
        =====================
        """)

        for company <- companies do
          risk_indicator = case company["expected_risk_level"] do
            "low" -> "[OK]"
            "medium" -> "[!]"
            "high" -> "[!!]"
            "critical" -> "[!!!]"
            _ -> "[?]"
          end

          Mix.shell().info("""
          #{risk_indicator} #{company["name"]}
             ICO: #{company["ico"]}
             Scenario: #{company["demo_scenario"]}
             Expected Risk: #{company["expected_risk_level"] || "N/A"}
             Notes: #{company["notes"]}
          """)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load companies: #{inspect(reason)}")
    end
  end

  defp list_employees do
    case PrismaticCer.Demo.get_demo_employees() do
      {:ok, employees} ->
        Mix.shell().info("""

        Demo Employees (#{length(employees)})
        =====================
        """)

        for employee <- employees do
          risk_indicator = case employee["expected_risk_level"] do
            "minimal" -> "[OK]"
            "low" -> "[OK]"
            "medium" -> "[!]"
            "high" -> "[!!]"
            _ -> "[?]"
          end

          Mix.shell().info("""
          #{risk_indicator} #{employee["name"]}
             Position: #{employee["position"]}
             Access Level: #{employee["access_level"]}
             Birth Date: #{employee["birth_date"]}
             Scenario: #{employee["demo_scenario"]}
             Expected Risk: #{employee["expected_risk_level"]}
          """)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load employees: #{inspect(reason)}")
    end
  end

  defp run_guided_demo(opts \\ []) do
    Mix.shell().info("\nStarting CER Guided Demo...\n")

    case PrismaticCer.Demo.run_guided_demo(opts) do
      {:ok, result} ->
        Mix.shell().info("""

        Demo Complete
        =============
        Steps Completed: #{length(result.steps)}
        Completed At: #{format_datetime(result.completed_at)}
        """)

      {:error, reason} ->
        Mix.shell().error("Demo failed: #{inspect(reason)}")
    end
  end

  defp reset_demo do
    Mix.shell().info("\nResetting CER demo environment...")

    PrismaticCer.Demo.reset()

    Mix.shell().info("""

    Demo Environment Reset
    ======================
    All cached demo data has been cleared.
    Run 'mix cer.demo load' to reload demo data.
    """)
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_datetime(_), do: "N/A"

  defp format_cache_tables(tables) when is_map(tables) do
    tables
    |> Enum.map(fn {name, info} ->
      status = if info.exists, do: "OK (#{info.size} entries)", else: "NOT FOUND"
      "  #{name}: #{status}"
    end)
    |> Enum.join("\n")
  end

  defp format_cache_tables(_), do: "  No cache data available"
end
