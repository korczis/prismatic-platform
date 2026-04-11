defmodule Prismatic.Demo.SimulationEngine do
  @moduledoc """
  Deterministic simulation engine for public demo mode.

  Produces realistic-looking results from pre-built JSON scenarios
  without making any external calls or accessing real data.

  ## Properties

  - **Deterministic**: Same input produces same output (seeded by input hash)
  - **Replayable**: All scenarios can be replayed identically
  - **Traceable**: Every output includes a decision trace
  - **Synthetic**: No real data, no real external calls

  ## Scenarios

  Scenarios are loaded from `priv/demo/scenarios/*.json` at startup.
  Each scenario defines multiple variants selected deterministically
  based on input hash.

  ## Examples

      {:ok, result} = Prismatic.Demo.SimulationEngine.simulate(:osint_email, %{email: "test@example.com"})
      result._trace.simulated
      # => true
  """

  use GenServer

  require Logger

  @scenarios_dir "priv/demo/scenarios"

  # Client API

  @doc """
  Start the simulation engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a simulated operation.

  Returns `{:ok, result}` with a decision trace attached at `result._trace`.

  ## Examples

      {:ok, result} = SimulationEngine.simulate(:osint_email, %{email: "user@example.com"})
  """
  @spec simulate(atom(), map()) :: {:ok, map()} | {:error, term()}
  def simulate(operation, input) do
    GenServer.call(__MODULE__, {:simulate, operation, input}, 15_000)
  end

  @doc """
  List all available scenarios.
  """
  @spec list_scenarios() :: [atom()]
  def list_scenarios do
    GenServer.call(__MODULE__, :list_scenarios, 15_000)
  end

  @doc """
  Get scenario details.
  """
  @spec get_scenario(atom()) :: {:ok, map()} | {:error, :not_found}
  def get_scenario(operation) do
    GenServer.call(__MODULE__, {:get_scenario, operation}, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    scenarios = load_scenarios()

    Logger.info("SimulationEngine started",
      scenarios_loaded: map_size(scenarios)
    )

    {:ok,
     %{
       scenarios: scenarios,
       execution_count: 0,
       started_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @impl true
  def handle_call({:simulate, operation, input}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    result = execute_scenario(operation, input, state.scenarios)

    duration = System.monotonic_time(:microsecond) - start_time

    trace = %{
      operation: operation,
      input_hash: :erlang.phash2(input),
      simulated: true,
      duration_us: duration,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      execution_id: state.execution_count + 1,
      decision_path: Map.get(result, :decision_path, []),
      confidence: Map.get(result, :confidence, 0.0),
      data_source: :synthetic
    }

    enriched_result = Map.put(result, :_trace, trace)

    :telemetry.execute(
      [:prismatic, :demo, :simulation],
      %{duration: duration, confidence: trace.confidence},
      %{operation: operation, simulated: true}
    )

    new_state = %{state | execution_count: state.execution_count + 1}

    {:reply, {:ok, enriched_result}, new_state}
  end

  @impl true
  def handle_call(:list_scenarios, _from, state) do
    {:reply, Map.keys(state.scenarios), state}
  end

  @impl true
  def handle_call({:get_scenario, operation}, _from, state) do
    case Map.get(state.scenarios, operation) do
      nil -> {:reply, {:error, :not_found}, state}
      scenario -> {:reply, {:ok, scenario}, state}
    end
  end

  # Private functions

  defp load_scenarios do
    scenarios_path = Application.app_dir(:prismatic, @scenarios_dir)

    file_scenarios =
      if File.dir?(scenarios_path) do
        scenarios_path
        |> File.ls!()
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.reduce(%{}, fn file, acc ->
          path = Path.join(scenarios_path, file)

          case File.read(path) do
            {:ok, content} ->
              case Jason.decode(content) do
                {:ok, scenario} ->
                  key =
                    file
                    |> String.replace(".json", "")
                    |> String.to_existing_atom()

                  Map.put(acc, key, scenario)

                {:error, reason} ->
                  Logger.warning("Failed to parse scenario #{file}: #{inspect(reason)}")
                  acc
              end

            {:error, reason} ->
              Logger.warning("Failed to read scenario #{file}: #{inspect(reason)}")
              acc
          end
        end)
      else
        %{}
      end

    # Always merge with built-in scenarios (file scenarios override built-ins)
    Map.merge(builtin_scenarios(), file_scenarios)
  end

  defp execute_scenario(operation, input, scenarios) do
    case Map.get(scenarios, operation) do
      nil ->
        # Fall back to built-in scenario
        execute_builtin(operation, input)

      scenario ->
        variants = Map.get(scenario, "variants", [])

        if Enum.empty?(variants) do
          execute_builtin(operation, input)
        else
          # Deterministic selection based on input hash
          seed = :erlang.phash2(input)
          variant = rem(seed, length(variants))
          selected = Enum.at(variants, variant)

          %{
            result: Map.get(selected, "result", %{}),
            decision_path: Map.get(selected, "decision_path", []),
            confidence: Map.get(selected, "confidence", 0.0),
            entities: Map.get(selected, "entities", []),
            risk_score: Map.get(selected, "risk_score", 0),
            message: Map.get(selected, "message", "Simulation complete")
          }
        end
    end
  end

  defp execute_builtin(:osint_email, input) do
    email = Map.get(input, :email, Map.get(input, "email", "demo@example.com"))

    %{
      result: %{
        email: email,
        breach_count: rem(:erlang.phash2(email), 5) + 1,
        social_profiles: ["linkedin", "github"],
        domain_info: %{
          registrar: "Demo Registrar",
          created: "2020-01-15"
        },
        risk_assessment: "medium"
      },
      decision_path: [
        "input_validation:email_format_check",
        "breach_database:synthetic_lookup",
        "social_discovery:pattern_matching",
        "domain_analysis:dns_simulation",
        "risk_scoring:weighted_average"
      ],
      confidence: 0.85,
      risk_score: 45,
      message: "Simulated OSINT investigation for #{email}"
    }
  end

  defp execute_builtin(:dd_company, input) do
    company = Map.get(input, :company, Map.get(input, "company", "Demo Technologies s.r.o."))

    %{
      result: %{
        company: company,
        ico: "12345678",
        status: "active",
        founded: "2018-06-15",
        directors: [
          %{name: "Jan Demo", role: "CEO", since: "2018-06-15"}
        ],
        financials: %{
          revenue_czk: 15_000_000,
          employees: 25,
          profit_margin: 0.12
        },
        risk_flags: [],
        compliance_status: "clean"
      },
      decision_path: [
        "entity_resolution:ico_lookup",
        "registry_check:ares_simulation",
        "registry_check:justice_simulation",
        "financial_analysis:ratio_calculation",
        "risk_assessment:flag_detection",
        "compliance_check:sanctions_clear",
        "confidence_aggregation:bayesian_merge"
      ],
      confidence: 0.91,
      risk_score: 23,
      message: "Simulated DD investigation for #{company}"
    }
  end

  defp execute_builtin(:agent_decision, _input) do
    %{
      result: %{
        decision: "recommend_further_investigation",
        agents_involved: [
          %{name: "risk-assessor", vote: "investigate", confidence: 0.78},
          %{name: "compliance-checker", vote: "investigate", confidence: 0.85},
          %{name: "financial-analyst", vote: "clear", confidence: 0.62}
        ],
        consensus: "majority_investigate",
        reasoning:
          "2/3 agents recommend investigation. Financial signals mixed but compliance flags present."
      },
      decision_path: [
        "agent_dispatch:3_agents_activated",
        "parallel_execution:risk+compliance+financial",
        "vote_aggregation:weighted_majority",
        "confidence_merge:bayesian_combination",
        "decision_output:recommend_investigation"
      ],
      confidence: 0.76,
      risk_score: 55,
      message: "Multi-agent decision simulation"
    }
  end

  defp execute_builtin(_operation, _input) do
    %{
      result: %{status: "no_scenario_available"},
      decision_path: ["fallback:no_matching_scenario"],
      confidence: 0.0,
      risk_score: 0,
      message: "No simulation scenario available for this operation"
    }
  end

  defp builtin_scenarios do
    %{
      osint_email: %{
        "operation" => "osint_email",
        "description" => "Simulated email OSINT investigation"
      },
      dd_company: %{
        "operation" => "dd_company",
        "description" => "Simulated due diligence company investigation"
      },
      agent_decision: %{
        "operation" => "agent_decision",
        "description" => "Simulated multi-agent decision process"
      }
    }
  end
end
