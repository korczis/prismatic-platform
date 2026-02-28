defmodule Mix.Tasks.Cer.Demo.Playbook do
  @shortdoc "Run sales-ready CER demonstration playbooks"

  @moduledoc """
  Mix task for running CER demonstration playbooks.

  ## Usage

      # List available demos
      mix cer.demo.playbook list

      # Run OSINT deep dossier demo (15 min)
      mix cer.demo.playbook osint_dossier

      # Run corporate due diligence demo (10 min)
      mix cer.demo.playbook corporate_dd

      # Run HR screening demo (5 min)
      mix cer.demo.playbook hr_screening

      # Run full 30-minute sales presentation
      mix cer.demo.playbook full

      # Run with specific mode
      mix cer.demo.playbook osint_dossier --mode=live
      mix cer.demo.playbook corporate_dd --mode=narration

      # Run with specific entity
      mix cer.demo.playbook corporate_dd --entity=demo_company_high

      # Get comparison data (for ROI discussions)
      mix cer.demo.playbook compare osint_dossier

  ## Playback Modes

      --mode=fast       Pre-calculated results (offline, trade shows)
      --mode=live       Real API calls (customer meetings)
      --mode=narration  Guided walkthrough (training)
      --mode=comparison Before/after comparison (ROI demos)

  ## Demo Scenarios

  - **osint_dossier** - 15-minute comprehensive OSINT investigation
  - **corporate_dd** - 10-minute corporate due diligence
  - **hr_screening** - 5-minute fast HR screening
  - **full** - 30-minute complete product tour

  ## Demo Entities

  ### Companies
  - `demo_company_clean` - Futuretics s.r.o. (low risk)
  - `demo_company_medium` - TechnoSupply Czech s.r.o. (medium risk)
  - `demo_company_high` - ProblematicSupply s.r.o. v likvidaci (critical risk)

  ### Persons
  - `demo_person_clean` - Jan Novak (low risk)
  - `demo_person_risk` - Karel Cerny (high risk)

  ## Examples

      # Quick trade show demo
      mix cer.demo.playbook hr_screening --mode=fast

      # Customer meeting with live data
      mix cer.demo.playbook corporate_dd --mode=live --entity=demo_company_medium

      # Training session with explanations
      mix cer.demo.playbook osint_dossier --mode=narration

      # ROI presentation
      mix cer.demo.playbook compare corporate_dd
  """

  use Mix.Task

  alias PrismaticCer.Demo.Playbook

  @impl Mix.Task
  def run(args) do
    Application.ensure_all_started(:prismatic_cer)

    {opts, args, _} = OptionParser.parse(args, [
      strict: [
        mode: :string,
        entity: :string,
        verbose: :boolean,
        pause: :integer
      ],
      aliases: [
        m: :mode,
        e: :entity,
        v: :verbose,
        p: :pause
      ]
    ])

    mode = parse_mode(Keyword.get(opts, :mode, "fast"))
    entity_id = Keyword.get(opts, :entity)
    verbose = Keyword.get(opts, :verbose, true)
    pause = Keyword.get(opts, :pause, 0)

    case args do
      ["list"] -> list_demos()
      ["entities"] -> list_entities()
      ["modes"] -> list_modes()
      ["scenarios"] -> list_scenarios()
      ["osint_dossier"] -> run_demo(:osint_deep_dossier, mode, entity_id, verbose, pause)
      ["osint"] -> run_demo(:osint_deep_dossier, mode, entity_id, verbose, pause)
      ["corporate_dd"] -> run_demo(:corporate_dd, mode, entity_id, verbose, pause)
      ["corporate"] -> run_demo(:corporate_dd, mode, entity_id, verbose, pause)
      ["dd"] -> run_demo(:corporate_dd, mode, entity_id, verbose, pause)
      ["hr_screening"] -> run_demo(:hr_screening, mode, entity_id, verbose, pause)
      ["hr"] -> run_demo(:hr_screening, mode, entity_id, verbose, pause)
      ["screening"] -> run_demo(:hr_screening, mode, entity_id, verbose, pause)
      ["full"] -> run_full_presentation(mode, verbose)
      ["pitch"] -> run_sales_flow(:pitch_5min, mode, verbose)
      ["demo"] -> run_sales_flow(:demo_15min, mode, verbose)
      ["compare", scenario] -> show_comparison(scenario)
      ["comparison", scenario] -> show_comparison(scenario)
      ["playback", entity_id] -> run_playback(entity_id)
      _ -> print_help()
    end
  end

  defp parse_mode("fast"), do: :fast
  defp parse_mode("live"), do: :live
  defp parse_mode("narration"), do: :narration
  defp parse_mode("comparison"), do: :comparison
  defp parse_mode(_), do: :fast

  defp list_demos do
    Mix.shell().info("""

    CER Demo Playbooks
    ==================

    OSINT Deep Dossier (15 min)
    ---------------------------
    Comprehensive OSINT investigation with full 9-section report.
    Command: mix cer.demo.playbook osint_dossier

    Corporate Due Diligence (10 min)
    --------------------------------
    Supplier vetting with UBO verification and sanctions screening.
    Command: mix cer.demo.playbook corporate_dd

    HR Screening (5 min)
    --------------------
    Fast employee screening for hiring decisions.
    Command: mix cer.demo.playbook hr_screening

    Full Presentation (30 min)
    --------------------------
    All three products in sequence.
    Command: mix cer.demo.playbook full

    Quick Pitch (5 min)
    -------------------
    Executive overview with quick demo.
    Command: mix cer.demo.playbook pitch

    Use --mode=live for real API calls
    Use --mode=narration for guided walkthrough
    Use --entity=ID to specify demo entity
    """)
  end

  defp list_entities do
    case Playbook.get_entities() do
      {:ok, entities} ->
        Mix.shell().info("""

        Demo Entities
        =============

        COMPANIES
        ---------
        """)

        for company <- entities.companies do
          print_entity(company, :company)
        end

        Mix.shell().info("""

        PERSONS
        -------
        """)

        for person <- entities.persons do
          print_entity(person, :person)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load entities: #{inspect(reason)}")
    end
  end

  defp print_entity(nil, _type), do: :ok
  defp print_entity(entity, :company) do
    risk_indicator = case entity["expected_risk_level"] do
      "low" -> "[OK]"
      "medium" -> "[!]"
      "high" -> "[!!]"
      "critical" -> "[!!!]"
      _ -> "[?]"
    end

    Mix.shell().info("""
    #{risk_indicator} #{entity["name"]}
       ID: #{entity["id"]}
       ICO: #{entity["ico"]}
       Risk: #{entity["expected_risk_level"]}
       Scenario: #{entity["demo_scenario"]}
    """)
  end

  defp print_entity(entity, :person) do
    risk_indicator = case entity["expected_risk_level"] do
      "low" -> "[OK]"
      "minimal" -> "[OK]"
      "medium" -> "[!]"
      "high" -> "[!!]"
      _ -> "[?]"
    end

    Mix.shell().info("""
    #{risk_indicator} #{entity["name"]}
       ID: #{entity["id"]}
       Position: #{entity["position"]}
       Risk: #{entity["expected_risk_level"]}
       Scenario: #{entity["demo_scenario"]}
    """)
  end

  defp list_modes do
    case Playbook.get_playback_modes() do
      {:ok, modes} ->
        Mix.shell().info("""

        Playback Modes
        ==============
        """)

        for {mode_key, mode_config} <- modes do
          Mix.shell().info("""
          #{String.upcase(mode_key)} - #{mode_config["name"]}
          #{mode_config["description"]}
          Use case: #{mode_config["use_case"]}

          """)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load modes: #{inspect(reason)}")
    end
  end

  defp list_scenarios do
    case Playbook.get_scenarios() do
      {:ok, scenarios} ->
        Mix.shell().info("""

        Demo Scenarios
        ==============
        """)

        for {scenario_key, scenario_config} <- scenarios do
          Mix.shell().info("""
          #{String.upcase(scenario_key)}
          #{scenario_config["name"]} (#{scenario_config["duration_minutes"]} min)
          #{scenario_config["description"]}

          Steps:
          """)

          for step <- scenario_config["demo_steps"] || [] do
            Mix.shell().info("    #{step["step"]}. #{step["description"]} (#{step["duration_seconds"]}s)")
          end

          Mix.shell().info("")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load scenarios: #{inspect(reason)}")
    end
  end

  defp run_demo(scenario, mode, entity_id, verbose, pause) do
    Mix.shell().info("\nStarting #{scenario_name(scenario)} demo in #{mode} mode...\n")

    opts = [
      mode: mode,
      verbose: verbose,
      pause_between_steps: pause
    ]

    opts = if entity_id, do: Keyword.put(opts, :entity_id, entity_id), else: opts

    case Playbook.run(scenario, opts) do
      {:ok, result} ->
        Mix.shell().info("\nDemo completed successfully!")
        Mix.shell().info("Duration: #{result.duration_ms}ms")

      {:error, reason} ->
        Mix.shell().error("Demo failed: #{inspect(reason)}")
    end
  end

  defp run_full_presentation(mode, verbose) do
    Mix.shell().info("""

    ========================================
    PRISMATIC CER FULL PRESENTATION
    ========================================
    Duration: 30 minutes
    Mode: #{mode}
    Products: OSINT Dossier + Corporate DD + HR Screening
    ========================================

    """)

    case Playbook.run_sales_flow(:full_30min, mode: mode, verbose: verbose) do
      {:ok, result} ->
        Mix.shell().info("\nFull presentation completed!")
        Mix.shell().info("Total duration: #{result.duration_ms}ms")
        Mix.shell().info("Scenarios completed: #{result.successful}/#{result.scenarios_run}")

      {:error, reason} ->
        Mix.shell().error("Presentation failed: #{inspect(reason)}")
    end
  end

  defp run_sales_flow(flow, mode, verbose) do
    case Playbook.run_sales_flow(flow, mode: mode, verbose: verbose) do
      {:ok, result} ->
        Mix.shell().info("\nSales flow completed!")
        Mix.shell().info("Duration: #{result.duration_ms}ms")

      {:error, reason} ->
        Mix.shell().error("Sales flow failed: #{inspect(reason)}")
    end
  end

  defp show_comparison(scenario) do
    scenario_atom = String.to_existing_atom(scenario)

    case Playbook.get_comparison_data(scenario_atom) do
      {:ok, comparison} ->
        Mix.shell().info("""

        ROI Comparison: #{scenario_name(scenario_atom)}
        #{"=" |> String.duplicate(40)}

        MANUAL RESEARCH
        ---------------
        Time: #{comparison.manual_research.time_hours} hours
        Cost: #{comparison.manual_research.cost_czk} CZK
        Sources accessible: #{comparison.manual_research.sources_accessible}
        Accuracy estimate: #{comparison.manual_research.accuracy_estimate}
        Audit trail: #{comparison.manual_research.audit_trail}
        Reproducible: #{comparison.manual_research.reproducible}

        PRISMATIC PLATFORM
        ------------------
        Time: #{comparison.prismatic.time_minutes} minutes
        Cost: #{comparison.prismatic.cost_czk} CZK
        Sources checked: #{comparison.prismatic.sources_checked}
        Accuracy estimate: #{comparison.prismatic.accuracy_estimate}
        Audit trail: #{comparison.prismatic.audit_trail}
        Reproducible: #{comparison.prismatic.reproducible}

        SAVINGS
        -------
        Time saved: #{comparison.savings.time_saved_hours} hours
        Cost saved: #{comparison.savings.cost_saved_czk} CZK
        Additional sources: +#{comparison.savings.additional_sources}
        Accuracy improvement: #{comparison.savings.accuracy_improvement}

        """)

    end
  rescue
    ArgumentError ->
      Mix.shell().error("Unknown scenario: #{scenario}")
      Mix.shell().info("Available: osint_deep_dossier, corporate_dd, hr_screening")
  end

  defp run_playback(entity_id) do
    scenario = guess_scenario_for_entity(entity_id)

    Mix.shell().info("\nRunning playback for #{entity_id}...\n")

    case Playbook.playback(scenario, entity_id, verbose: true) do
      {:ok, _result} ->
        Mix.shell().info("\nPlayback complete!")

      {:error, reason} ->
        Mix.shell().error("Playback failed: #{inspect(reason)}")
    end
  end

  defp guess_scenario_for_entity(entity_id) do
    if String.contains?(entity_id, "company") do
      :corporate_dd
    else
      :osint_deep_dossier
    end
  end

  defp scenario_name(:osint_deep_dossier), do: "OSINT Deep Dossier"
  defp scenario_name(:corporate_dd), do: "Corporate Due Diligence"
  defp scenario_name(:hr_screening), do: "HR Screening"
  defp scenario_name(other), do: to_string(other)

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
