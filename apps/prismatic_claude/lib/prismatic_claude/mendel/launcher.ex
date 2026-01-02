defmodule PrismaticClaude.Mendel.Launcher do
  @moduledoc """
  A/B launcher v2: supports both dry-run (safe) and real execution modes.
  - `:dry` mode: no network calls, uses Adapter.dry_run/2 (default)
  - `:real` mode: actual provider calls via Adapter.run/2
  - Respects backpressure max_concurrent_runs.
  - Emits telemetry: mendel.plan.created / mendel.run.finished / mendel.eval.completed.
  - Persists artifacts via Storage module when STORAGE_KEYS provided.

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
        },
        "STORAGE_KEYS" => %{
          "plan" => "plan.yaml",
          "results" => "results.json"
        }
      }

      Launcher.launch(plan, mode: :dry)   # Safe testing (default)
      Launcher.launch(plan, mode: :real)  # Real provider calls
  """
  require Logger
  alias PrismaticClaude.Runtime.Adapter
  alias PrismaticClaude.Storage

  @type plan :: map()

  @spec launch(plan(), keyword()) :: :ok | {:error, term()}
  @doc """
  Executes launch.

    iex> PrismaticClaude.Mendel.Launcher.launch(arg_1, arg_1)
    result

    iex> PrismaticClaude.Mendel.Launcher.launch(arg_2, arg_2)
    result

    iex> PrismaticClaude.Mendel.Launcher.launch(arg_3, arg_3)
    result
  """
  def launch(plan, opts \\ [])
  def launch(%{"PLAN" => plan} = full, opts), do: do_launch(full, plan, opts)
  def launch(%{PLAN: plan} = full, opts), do: do_launch(full, plan, opts)
  def launch(_other, _opts), do: {:error, :missing_plan}

  defp do_launch(full, plan, opts) do
    with :ok <- validate_plan(plan) do
      run_id = plan_run_id(full)
      mode = Keyword.get(opts, :mode, :dry)

      # Persist plan if STORAGE_KEYS provided
      maybe_persist_plan(full, run_id)

      :telemetry.execute([:mendel, :plan, :created], %{}, %{
        run_id: run_id,
        plan: plan,
        mode: mode
      })

      sample_size = plan["sample_size"] || Map.get(plan, :sample_size, 10)

      max_conc =
        get_in(plan, ["backpressure", "max_concurrent_runs"]) ||
          get_in(plan, [:backpressure, :max_concurrent_runs]) || 2

      # Prepare A/B jobs (A has sample_size, B has sample_size)
      jobs =
        for label <- [:A, :B],
            i <- 1..sample_size do
          %{cohort: label, idx: i}
        end

      # Execute jobs based on mode
      timeout = if mode == :real, do: 60_000, else: 30_000

      results =
        Task.Supervisor.async_stream(
          PrismaticClaude.TaskSup,
          jobs,
          fn j ->
            agent = fake_agent_for(label_to_model(j.cohort))
            vars = %{"RUN_IDX" => j.idx}

            {_plan, _req, result} =
              case mode do
                :real -> Adapter.run(agent, %{vars: vars})
                :dry -> Adapter.dry_run(agent, %{vars: vars})
              end

            :telemetry.execute(
              [:mendel, :run, :finished],
              %{ok: true},
              %{run_id: run_id, cohort: j.cohort, mode: mode}
            )

            %{cohort: j.cohort, idx: j.idx, result: result, mode: mode}
          end,
          max_concurrency: max_conc,
          timeout: timeout
        )
        |> Enum.map(fn
          {:ok, res} -> res
          other -> other
        end)

      # Persist results if STORAGE_KEYS provided
      maybe_persist_results(full, run_id, results)

      # Stub evaluation – in production calculate metrics from Replay/EvalSpec
      eval = %{primary_metric: "trust_recovery", delta: 0.0, winner: "TBD", mode: mode}
      maybe_persist_eval(full, run_id, eval)

      :telemetry.execute([:mendel, :eval, :completed], %{}, %{run_id: run_id, eval: eval})

      Logger.info("Mendel A/B finished run_id=#{run_id} mode=#{mode} samples=#{length(jobs)}")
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

  # ===== Storage Persistence Functions =====

  defp maybe_persist_plan(full, run_id) do
    case get_storage_keys(full) do
      nil ->
        :ok

      storage_keys ->
        plan_key = storage_keys["plan"] || Map.get(storage_keys, :plan) || "plan.yaml"
        scope = "mendel/#{run_id}"

        plan_yaml =
          try do
            Ymlr.document!(full)
          rescue
            _ -> Jason.encode!(full, pretty: true)
          end

        case Storage.write(scope, plan_key, plan_yaml) do
          :ok -> Logger.debug("Persisted plan: #{scope}/#{plan_key}")
          {:error, reason} -> Logger.warning("Plan persist failed: #{inspect(reason)}")
        end
    end
  end

  defp maybe_persist_results(full, run_id, results) do
    case get_storage_keys(full) do
      nil ->
        :ok

      storage_keys ->
        results_key = storage_keys["results"] || Map.get(storage_keys, :results) || "results.json"
        scope = "mendel/#{run_id}"

        results_json = Jason.encode!(results, pretty: true)

        case Storage.write(scope, results_key, results_json) do
          :ok -> Logger.debug("Persisted results: #{scope}/#{results_key}")
          {:error, reason} -> Logger.warning("Results persist failed: #{inspect(reason)}")
        end
    end
  end

  defp maybe_persist_eval(full, run_id, eval) do
    case get_storage_keys(full) do
      nil ->
        :ok

      storage_keys ->
        eval_key = storage_keys["eval_spec"] || Map.get(storage_keys, :eval_spec) || "eval_spec.json"
        scope = "mendel/#{run_id}"

        eval_json = Jason.encode!(eval, pretty: true)

        case Storage.write(scope, eval_key, eval_json) do
          :ok -> Logger.debug("Persisted eval: #{scope}/#{eval_key}")
          {:error, reason} -> Logger.warning("Eval persist failed: #{inspect(reason)}")
        end
    end
  end

  defp get_storage_keys(full) do
    get_in(full, ["STORAGE_KEYS"]) || get_in(full, [:STORAGE_KEYS])
  end
end
