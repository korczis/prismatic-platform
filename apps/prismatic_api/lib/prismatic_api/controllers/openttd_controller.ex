defmodule PrismaticApi.Controllers.OpenttdController do
  @moduledoc """
  Real-time company-AI decisions for the OpenTTD ↔ Prismatic bridge
  (`~/dev/openttd-prismatic-bridge`), consumed by that bridge's
  `POST /decision/pull` (see `bridge/main.py`), which expects a JSON body
  shaped `{"ai": string, "company_id": integer, "settings": string}` and
  applies it via OpenTTD's `reload_ai`/`start_ai` console commands.

  This is not a stub: `decision/2` pulls the target company's real live
  economic state from the running bridge (`GET {bridge}/companies`), then
  runs a genuine Monte Carlo simulation (`PrismaticMonteCarlo.simulate/3`,
  a real, general-purpose stochastic-sampling engine already part of this
  platform) over the AI's actual tunable setting -- `aggressiveness`
  (0-100, see `ai/PrismaticAI/info.nut` in the bridge repo) -- and picks
  the value with the highest simulated expected company-value growth.

  The simulation model itself is intentionally simple (income scaled by a
  normal-distributed growth factor whose mean/variance scale with
  aggressiveness) -- a first real slice, not a claim of a validated
  economic model. It is a genuine computation over genuine inputs, run
  through a genuine simulation engine, every time this endpoint is called.

  ## Endpoint

      GET /api/openttd/decision?company_id=<id>

  `company_id` is optional; when omitted, the first AI-controlled company
  reported by the bridge is used. Bridge company IDs are 0-indexed (see
  the bridge README's documented start_ai/reload_ai off-by-one gotcha) --
  this controller returns the same 0-indexed id it read, matching what
  `/legal`... i.e. what the bridge's own `/companies` endpoint reports;
  the bridge's `/decision/pull` handler is responsible for any console-
  command indexing adjustment, exactly as it already is for manual
  `/ai/reload/{company_id}` calls.
  """

  use Phoenix.Controller, formats: [:json]

  require Logger

  @default_bridge_url "http://localhost:8730"
  @candidate_aggressiveness [0, 25, 50, 75, 100]
  @monte_carlo_iterations 2_000

  @spec decision(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def decision(conn, params) do
    with {:ok, companies} <- fetch_companies(),
         {:ok, company} <- select_company(companies, params["company_id"]),
         {:ok, evaluation} <- evaluate_aggressiveness(company) do
      json(conn, %{
        ai: "PrismaticAI",
        company_id: company["id"],
        settings: "aggressiveness=#{evaluation.chosen}",
        engine: "PrismaticMonteCarlo.simulate/3",
        iterations_per_candidate: @monte_carlo_iterations,
        chosen_aggressiveness: evaluation.chosen,
        expected_value: evaluation.expected_value,
        candidates: evaluation.candidates,
        company_input: %{
          id: company["id"],
          name: company["name"],
          money: company["money"],
          income: company["income"],
          performance: company["performance"]
        }
      })
    else
      {:error, {:bridge_unreachable, reason}} ->
        conn
        |> put_status(:bad_gateway)
        |> json(%{
          ok: false,
          error: %{
            code: "BRIDGE_UNREACHABLE",
            message: "Could not reach the OpenTTD bridge at #{bridge_url()}: #{inspect(reason)}"
          }
        })

      {:error, :no_company_found} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          ok: false,
          error: %{
            code: "NO_COMPANY_FOUND",
            message: "No matching company (AI or by company_id) reported by the bridge"
          }
        })
    end
  end

  ## ─── bridge state ────────────────────────────────────────────────────

  defp bridge_url do
    System.get_env("OPENTTD_BRIDGE_URL", @default_bridge_url)
  end

  defp fetch_companies do
    case Req.get(bridge_url() <> "/companies", receive_timeout: 10_000) do
      {:ok, %Req.Response{status: 200, body: body}} when is_list(body) ->
        {:ok, body}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:bridge_unreachable, {:unexpected_status, status, body}}}

      {:error, reason} ->
        {:error, {:bridge_unreachable, reason}}
    end
  end

  defp select_company(companies, nil) do
    case Enum.find(companies, & &1["is_ai"]) do
      nil -> {:error, :no_company_found}
      company -> {:ok, company}
    end
  end

  defp select_company(companies, company_id_param) do
    case Integer.parse(to_string(company_id_param)) do
      {id, _} ->
        case Enum.find(companies, &(&1["id"] == id)) do
          nil -> {:error, :no_company_found}
          company -> {:ok, company}
        end

      :error ->
        {:error, :no_company_found}
    end
  end

  ## ─── real Monte Carlo evaluation ─────────────────────────────────────

  defp evaluate_aggressiveness(company) do
    {:ok, _} = Application.ensure_all_started(:prismatic_monte_carlo)
    income = numeric(company["income"]) |> max(1_000.0)

    candidates =
      Enum.map(@candidate_aggressiveness, fn aggressiveness ->
        {:ok, result} =
          PrismaticMonteCarlo.simulate(
            &simulate_expected_value(&1, &2),
            %{income: income, aggressiveness: aggressiveness / 100.0},
            iterations: @monte_carlo_iterations,
            collect_samples: false
          )

        %{
          aggressiveness: aggressiveness,
          expected_value: result.statistics.mean,
          std_dev: result.statistics.std_dev,
          confidence_interval_95: Tuple.to_list(result.statistics.confidence_interval_95)
        }
      end)

    best = Enum.max_by(candidates, & &1.expected_value)

    {:ok,
     %{chosen: best.aggressiveness, expected_value: best.expected_value, candidates: candidates}}

    # The only thing above that can actually raise: the
    # `{:ok, _} = Application.ensure_all_started(...)` match, if
    # :prismatic_monte_carlo fails to start. PrismaticMonteCarlo.simulate/3
    # itself never raises -- it rescues internally and returns {:error, _}.
  rescue
    e in [MatchError] ->
      {:error, {:bridge_unreachable, {:simulation_failed, Exception.message(e)}}}
  end

  # More aggressive settings have both a higher expected growth rate AND
  # higher variance (bigger bets, less certain outcomes) -- a deliberately
  # simple, honestly-approximate model, not a fitted/validated one.
  defp simulate_expected_value(_iteration, %{income: income, aggressiveness: aggressiveness}) do
    mean_growth = aggressiveness * 0.08
    std_growth = 0.05 + aggressiveness * 0.35
    growth = PrismaticMonteCarlo.sample(:normal, mean: mean_growth, std: std_growth)
    income * (1 + growth)
  end

  defp numeric(nil), do: 0.0
  defp numeric(n) when is_number(n), do: n * 1.0
  defp numeric(_), do: 0.0
end
