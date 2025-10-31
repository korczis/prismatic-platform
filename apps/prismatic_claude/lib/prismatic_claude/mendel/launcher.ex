defmodule PrismaticClaude.Mendel.Launcher do
  @moduledoc """
  A/B launcher (MVP): loads Mendel PLAN, validates basic contract, runs via Runtime.Adapter.dry_run.
  - Does not hit network; only plan + payload with fake results (Adapter v1).
  - Respects backpressure max_concurrent_runs.
  - Emits telemetry: mendel.plan.created / mendel.run.finished / mendel.eval.completed (stub).

  ## Example

      plan = %{
        "PLAN" => %{
          "mode" => "a_b_test",
          "cohorts" => %{
            "A" => %{"ref" => "agent-a"},
            "B" => %{"ref" => "agent-b"}
          },
          "sample_size" => 10,
          "backpressure" => %{"max_concurrent_runs" => 2}
        }
      }

      Launcher.launch(plan)
  """
  require Logger
  alias PrismaticClaude.Runtime.Adapter

  @type plan :: map()

  @spec launch(plan(), keyword()) :: :ok | {:error, term()}
  def launch(plan, opts \\ [])
  def launch(%{"PLAN" => plan} = full, opts), do: do_launch(full, plan, opts)
  def launch(%{PLAN: plan} = full, opts), do: do_launch(full, plan, opts)
  def launch(_other, _opts), do: {:error, :missing_plan}

  defp do_launch(full, plan, _opts) do
    with :ok <- validate_plan(plan) do
      run_id = plan_run_id(full)
      :telemetry.execute([:mendel, :plan, :created], %{}, %{run_id: run_id, plan: plan})

      sample_size = plan["sample_size"] || plan[:sample_size] || 10

      max_conc =
        get_in(plan, ["backpressure", "max_concurrent_runs"]) ||
          get_in(plan, [:backpressure, :max_concurrent_runs]) || 2

      # Prepare A/B jobs (A has sample_size, B has sample_size)
      jobs =
        for label <- [:A, :B],
            i <- 1..sample_size do
          %{cohort: label, idx: i}
        end

      # V1: simulation via dry_run; in production we'd select agent/flow from cohort.ref
      _results =
        Task.Supervisor.async_stream(
          PrismaticClaude.TaskSup,
          jobs,
          fn j ->
            # Synthetic agent for demonstration – in production select from canon by TARGET_AGENT
            agent = fake_agent_for(label_to_model(j.cohort))
            {_plan, _req, fake} = Adapter.dry_run(agent, %{vars: %{"RUN_IDX" => j.idx}})

            :telemetry.execute(
              [:mendel, :run, :finished],
              %{ok: true},
              %{run_id: run_id, cohort: j.cohort}
            )

            %{cohort: j.cohort, idx: j.idx, fake: fake}
          end,
          max_concurrency: max_conc,
          timeout: 30_000
        )
        |> Enum.map(fn {:ok, res} -> res; other -> other end)

      # Stub evaluation – in production calculate metrics from Replay/EvalSpec
      eval = %{primary_metric: "trust_recovery", delta: 0.0, winner: "TBD"}
      :telemetry.execute([:mendel, :eval, :completed], %{}, %{run_id: run_id, eval: eval})

      Logger.info("Mendel A/B finished run_id=#{run_id} samples=#{length(jobs)}")
      :ok
    end
  end

  defp validate_plan(plan) when is_map(plan) do
    has_mode? = Map.get(plan, "mode") || Map.get(plan, :mode)
    has_cohorts? = Map.has_key?(plan, "cohorts") || Map.has_key?(plan, :cohorts)
    if has_mode? && has_cohorts?, do: :ok, else: {:error, :invalid_plan_minimum}
  end

  defp plan_run_id(full) do
    case get_in(full, ["STORAGE_KEYS", "replay", "suggest_run_id"]) ||
           get_in(full, [:STORAGE_KEYS, :replay, :suggest_run_id]) do
      nil -> "mendel_" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)
      id -> id
    end
  end

  defp label_to_model(:A), do: "llama3.1"
  # Intentionally same; in production different flow_ref/prompts
  defp label_to_model(:B), do: "llama3.1"

  # Minimal synthetic AgentSpec (without dependency on canon structs)
  defp fake_agent_for(model) do
    %PrismaticClaude.Canon.AgentSpec{
      uid: "u-" <> model,
      slug: "mendel-fake-#{model}",
      name: "Mendel Fake #{model}",
      description: "Synthetic for dry-run",
      provider_hint: "ollama",
      model_hint: model,
      traits: %PrismaticClaude.Canon.Traits{list: ["terse"], meta: %{}},
      modality_profile: %PrismaticClaude.Canon.ModalityProfile{values: %{}, meta: %{}},
      tools: [],
      policy: %PrismaticClaude.Canon.PolicySpec{
        max_tokens: 64,
        temperature: 0.2,
        top_p: 1.0,
        stop: []
      },
      eval: %PrismaticClaude.Canon.EvalSpec{},
      prompt: %PrismaticClaude.Canon.Prompt{
        system: "Be terse and consistent.",
        user: "Run <RUN_IDX> in cohort.",
        vars: %{"RUN_IDX" => %{"type" => "integer"}}
      },
      source_ref: nil
    }
  end
end
