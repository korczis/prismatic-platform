defmodule PrismaticDark do
  @moduledoc """
  PrismaticDark Reference - Educational surveillance simulation system.

  **EDUCATIONAL PURPOSE ONLY**

  This module provides the main API for the PrismaticDark educational system,
  designed to teach about surveillance techniques and their implications using
  100% synthetic data with strict ethical safeguards.

  ## Core Principles

  1. **Synthetic Data Only** - All data is artificially generated
  2. **Educational Purpose** - Learning about surveillance to defend against it
  3. **Ethical Safeguards** - Multiple layers of protection against misuse
  4. **Transparency** - All operations logged and auditable
  5. **Harm Prevention** - Technical controls prevent real-world application

  ## Quick Start

      # Validate ethical constraints
      PrismaticDark.validate_ethics()

      # Generate synthetic dataset
      PrismaticDark.generate_synthetic_data(size: :medium)

      # Run educational simulation
      PrismaticDark.simulate_surveillance_scenario(:osint_investigation)

      # Access educational dashboard
      PrismaticDark.start_educational_interface()

  ## Safety Features

  - All data watermarked as `[SYNTHETIC-EDUCATIONAL-DATA]`
  - Network isolation prevents external connections
  - Audit logging tracks all operations
  - Automatic ethical constraint validation
  - Educational context provided for all techniques

  ## Educational Scenarios

  - **OSINT Investigation**: Open source intelligence gathering simulation
  - **Entity Resolution**: Person/organization identification and linking
  - **Communication Analysis**: Pattern detection in synthetic communications
  - **Financial Tracking**: Transaction flow analysis with fake data
  - **Social Network Analysis**: Relationship mapping and influence detection
  - **Geospatial Analysis**: Location correlation and movement patterns

  Each scenario includes:
  - Technical explanation of methods used
  - Ethical considerations and implications
  - Privacy protection countermeasures
  - Real-world context and applications
  """

  @system_purpose "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"
  @synthetic_marker "[SYNTHETIC-EDUCATIONAL-DATA]"

  alias PrismaticDark.{Ethics, Sandbox, Synthetic}

  @typedoc "Educational simulation scenarios"
  @type scenario ::
          :osint_investigation
          | :entity_resolution
          | :communication_analysis
          | :financial_tracking
          | :social_network_analysis
          | :geospatial_analysis

  @typedoc "Synthetic data generation sizes"
  @type data_size :: :small | :medium | :large | :custom

  @doc """
  Validates all ethical constraints and system integrity.

  This function performs comprehensive validation of:
  - Ethical constraint compliance
  - Sandbox isolation status
  - Synthetic data integrity
  - Audit logging functionality

  ## Examples

      iex> PrismaticDark.validate_ethics()
      {:ok, %{constraints: :valid, sandbox: :active, data: :synthetic, audit: :enabled}}

      # If constraints are violated
      iex> PrismaticDark.validate_ethics()
      {:error, :ethical_violation, "Real data detected in system"}
  """
  @spec validate_ethics() :: {:ok, map()} | {:error, :ethical_violation, String.t()}
  def validate_ethics do
    with :ok <- Ethics.validate_all_constraints(),
         :ok <- Sandbox.verify_isolation(),
         :ok <- Synthetic.verify_data_integrity() do
      {:ok,
       %{
         constraints: :valid,
         sandbox: :active,
         data: :synthetic,
         audit: :enabled,
         purpose: @system_purpose
       }}
    else
      {:error, reason} ->
        {:error, :ethical_violation, reason}
    end
  end

  @doc """
  Generates synthetic dataset for educational purposes.

  Creates realistic but obviously fake data including:
  - Synthetic person profiles with relationships
  - Fake communication records
  - Artificial financial transactions
  - Simulated digital footprints

  All data is watermarked with `#{@synthetic_marker}` and includes
  educational context about data types and privacy implications.

  ## Options

  - `:size` - Amount of data to generate (`:small`, `:medium`, `:large`, `:custom`)
  - `:scenario` - Focus on specific surveillance scenario
  - `:complexity` - Relationship complexity (`:simple`, `:realistic`, `:complex`)
  - `:educational_markers` - Include extra educational annotations (default: `true`)

  ## Examples

      # Generate medium-sized dataset
      PrismaticDark.generate_synthetic_data(size: :medium)

      # Generate data for specific scenario
      PrismaticDark.generate_synthetic_data(
        size: :large,
        scenario: :social_network_analysis,
        complexity: :complex
      )
  """
  @spec generate_synthetic_data(keyword()) :: {:ok, map()} | {:error, String.t()}
  def generate_synthetic_data(opts \\ []) do
    size = Keyword.get(opts, :size, :medium)
    scenario = Keyword.get(opts, :scenario, :general)
    complexity = Keyword.get(opts, :complexity, :realistic)
    educational_markers = Keyword.get(opts, :educational_markers, true)

    # Validate ethical constraints before generation
    case validate_ethics() do
      {:ok, _} ->
        Synthetic.generate_dataset(%{
          size: size,
          scenario: scenario,
          complexity: complexity,
          educational_markers: educational_markers,
          watermark: @synthetic_marker
        })

      {:error, :ethical_violation, reason} ->
        {:error, "Cannot generate data: #{reason}"}
    end
  end

  @doc """
  Runs an educational surveillance simulation scenario.

  Each scenario demonstrates specific surveillance techniques while
  providing educational context about:
  - How the techniques work
  - Their real-world applications
  - Privacy implications
  - Countermeasures and defenses

  ## Scenarios

  - `:osint_investigation` - Open source intelligence gathering
  - `:entity_resolution` - Identifying and linking entities across data sources
  - `:communication_analysis` - Pattern detection in communications
  - `:financial_tracking` - Following money flows and transactions
  - `:social_network_analysis` - Mapping relationships and influence
  - `:geospatial_analysis` - Location tracking and movement patterns

  ## Examples

      # Run OSINT investigation simulation
      PrismaticDark.simulate_surveillance_scenario(:osint_investigation)

      # Run with custom parameters
      PrismaticDark.simulate_surveillance_scenario(
        :entity_resolution,
        targets: 5,
        data_sources: [:social_media, :financial, :communication],
        educational_mode: true
      )
  """
  @spec simulate_surveillance_scenario(scenario(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def simulate_surveillance_scenario(scenario, opts \\ [])

  def simulate_surveillance_scenario(scenario, opts) when scenario in [:osint_investigation, :entity_resolution, :communication_analysis, :financial_tracking, :social_network_analysis, :geospatial_analysis] do
    # Validate ethical constraints
    case validate_ethics() do
      {:ok, _} ->
        educational_mode = Keyword.get(opts, :educational_mode, true)

        result = case scenario do
          :osint_investigation ->
            Ingest.simulate_osint_investigation(opts)

          :entity_resolution ->
            Model.simulate_entity_resolution(opts)

          :communication_analysis ->
            Model.simulate_communication_analysis(opts)

          :financial_tracking ->
            Model.simulate_financial_tracking(opts)

          :social_network_analysis ->
            Model.simulate_social_network_analysis(opts)

          :geospatial_analysis ->
            Model.simulate_geospatial_analysis(opts)
        end

        case result do
          {:ok, simulation_result} ->
            # Add educational context
            educational_result = if educational_mode do
              Map.put(simulation_result, :educational_context,
                get_educational_context(scenario))
            else
              simulation_result
            end

            # Log for audit
            Ethics.log_simulation(scenario, opts, educational_result)

            {:ok, educational_result}

          {:error, reason} ->
            {:error, "Simulation failed: #{reason}"}
        end

      {:error, :ethical_violation, reason} ->
        {:error, "Cannot run simulation: #{reason}"}
    end
  end

  def simulate_surveillance_scenario(invalid_scenario, _opts) do
    {:error, "Unknown scenario: #{inspect(invalid_scenario)}"}
  end

  @doc """
  Starts the educational web interface.

  Launches interactive dashboards for learning about surveillance
  techniques and their implications. Includes:
  - Live simulation monitoring
  - Educational explanations
  - Interactive tutorials
  - Privacy awareness training
  - Countermeasure demonstrations

  ## Examples

      # Start with default configuration
      PrismaticDark.start_educational_interface()

      # Start with specific scenario focus
      PrismaticDark.start_educational_interface(
        scenario: :social_network_analysis,
        learning_level: :intermediate
      )
  """
  @spec start_educational_interface(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def start_educational_interface(opts \\ []) do
    case validate_ethics() do
      {:ok, _} ->
        scenario = Keyword.get(opts, :scenario, :general)
        learning_level = Keyword.get(opts, :learning_level, :beginner)

        case PrismaticDark.Web.start_educational_dashboard(scenario, learning_level) do
          {:ok, url} ->
            {:ok, "Educational interface started at: #{url}"}

          {:error, reason} ->
            {:error, "Failed to start interface: #{reason}"}
        end

      {:error, :ethical_violation, reason} ->
        {:error, "Cannot start interface: #{reason}"}
    end
  end

  @doc """
  Gets system status and ethical compliance report.

  Returns comprehensive information about:
  - Ethical constraint status
  - Sandbox isolation state
  - Active simulations
  - Audit logging status
  - Educational context

  ## Examples

      iex> PrismaticDark.status()
      {:ok, %{
        ethical_constraints: :valid,
        sandbox_isolation: :active,
        data_integrity: :synthetic_only,
        active_simulations: 2,
        audit_logging: :enabled,
        purpose: "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"
      }}
  """
  @spec status() :: {:ok, map()}
  def status do
    ethical_status = case validate_ethics() do
      {:ok, status} -> status
      {:error, :ethical_violation, reason} -> %{error: reason}
    end

    sandbox_status = Sandbox.get_isolation_status()
    simulation_status = Model.get_active_simulations()
    audit_status = Ethics.get_audit_status()

    {:ok, %{
      ethical_constraints: Map.get(ethical_status, :constraints, :unknown),
      sandbox_isolation: Map.get(sandbox_status, :status, :unknown),
      data_integrity: Map.get(ethical_status, :data, :unknown),
      active_simulations: length(simulation_status),
      audit_logging: Map.get(audit_status, :status, :unknown),
      purpose: @system_purpose,
      synthetic_marker: @synthetic_marker,
      timestamp: DateTime.utc_now()
    }}
  end

  # Private helper functions

  defp get_educational_context(scenario) do
    %{
      scenario: scenario,
      description: get_scenario_description(scenario),
      techniques: get_scenario_techniques(scenario),
      privacy_implications: get_privacy_implications(scenario),
      countermeasures: get_countermeasures(scenario),
      real_world_context: get_real_world_context(scenario),
      learning_objectives: get_learning_objectives(scenario)
    }
  end

  defp get_scenario_description(:osint_investigation) do
    "Open Source Intelligence (OSINT) gathering using publicly available information"
  end

  defp get_scenario_description(:entity_resolution) do
    "Identifying and linking entities (people, organizations) across multiple data sources"
  end

  defp get_scenario_description(:communication_analysis) do
    "Analyzing communication patterns to detect relationships and activities"
  end

  defp get_scenario_description(:financial_tracking) do
    "Tracking financial transactions and identifying suspicious patterns"
  end

  defp get_scenario_description(:social_network_analysis) do
    "Mapping social relationships and identifying influential actors"
  end

  defp get_scenario_description(:geospatial_analysis) do
    "Analyzing location data and movement patterns"
  end

  defp get_scenario_techniques(scenario) do
    case scenario do
      :osint_investigation ->
        ["Web scraping", "Social media analysis", "Public record searches", "Cross-referencing"]

      :entity_resolution ->
        ["Name matching", "Address correlation", "Phone number linking", "Email association"]

      :communication_analysis ->
        ["Frequency analysis", "Timing patterns", "Content analysis", "Network topology"]

      :financial_tracking ->
        ["Transaction pattern analysis", "Anomaly detection", "Flow tracing", "Account clustering"]

      :social_network_analysis ->
        ["Graph analysis", "Centrality measures", "Community detection", "Influence mapping"]

      :geospatial_analysis ->
        ["GPS tracking", "Cell tower triangulation", "Location correlation", "Movement prediction"]
    end
  end

  defp get_privacy_implications(scenario) do
    case scenario do
      :osint_investigation ->
        ["Public information aggregation creates detailed profiles", "Privacy boundaries unclear"]

      :entity_resolution ->
        ["Cross-platform tracking enables comprehensive surveillance", "Anonymity easily compromised"]

      :communication_analysis ->
        ["Communication metadata reveals relationships", "Content analysis invades privacy"]

      :financial_tracking ->
        ["Financial privacy compromised", "Economic behavior monitoring", "Predictive profiling"]

      :social_network_analysis ->
        ["Social relationships exposed", "Political affiliations revealed", "Influence manipulation possible"]

      :geospatial_analysis ->
        ["Location privacy eliminated", "Movement patterns tracked", "Behavioral prediction enabled"]
    end
  end

  defp get_countermeasures(scenario) do
    case scenario do
      :osint_investigation ->
        ["Privacy settings", "Information minimization", "Regular auditing", "Disinformation injection"]

      :entity_resolution ->
        ["Data fragmentation", "Identity compartmentalization", "False identities", "Regular purging"]

      :communication_analysis ->
        ["Encrypted communications", "Traffic obfuscation", "Communication patterns variation"]

      :financial_tracking ->
        ["Cryptocurrency", "Cash transactions", "Financial privacy services", "Transaction mixing"]

      :social_network_analysis ->
        ["Social graph obfuscation", "Limited social media presence", "False connections"]

      :geospatial_analysis ->
        ["Location services disabled", "GPS spoofing", "Movement randomization", "Faraday bags"]
    end
  end

  defp get_real_world_context(scenario) do
    case scenario do
      :osint_investigation ->
        "Used by journalists, law enforcement, and threat intelligence analysts"

      :entity_resolution ->
        "Core capability of surveillance systems and marketing platforms"

      :communication_analysis ->
        "Employed by signals intelligence agencies and security services"

      :financial_tracking ->
        "Used for anti-money laundering and counter-terrorism financing"

      :social_network_analysis ->
        "Applied in social media manipulation and influence operations"

      :geospatial_analysis ->
        "Enables location-based services and surveillance systems"
    end
  end

  defp get_learning_objectives(scenario) do
    case scenario do
      :osint_investigation ->
        ["Understand information aggregation risks", "Learn privacy protection strategies"]

      :entity_resolution ->
        ["Recognize cross-platform tracking", "Develop identity protection habits"]

      :communication_analysis ->
        ["Appreciate communication privacy importance", "Learn secure communication practices"]

      :financial_tracking ->
        ["Understand financial surveillance", "Learn financial privacy techniques"]

      :social_network_analysis ->
        ["Recognize social manipulation techniques", "Develop social privacy awareness"]

      :geospatial_analysis ->
        ["Understand location tracking risks", "Learn location privacy protection"]
    end
  end
end