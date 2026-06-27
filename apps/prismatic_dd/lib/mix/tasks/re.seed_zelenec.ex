defmodule Mix.Tasks.Re.SeedZelenec do
  @shortdoc "Seed the Nový Zeleneč BP v3 + live Sreality observations"

  @moduledoc """
  Load the Nový Zeleneč residential RE due-diligence golden dataset.

  Runs, in order:

    1. `PrismaticDd.RE.Ingest.load_zelenec_business_plan/0` — persists the
       project anchor, location, business plan, three scenario versions
       (base/bear/bull), and the full BP v3 assumption set.
    2. `PrismaticDd.RE.Ingest.ingest_sreality_observations/1` with
       `radius_km: 15, segment: "byty"` — fetches live Sreality apartment
       listings near the project and persists the priced ones plus the
       Sreality source profile.

  Prints a summary of both phases. Requires the application (and repo) to be
  started — this task starts the app via `Mix.Task.run("app.start", [])`.

  ## Usage

      mix re.seed_zelenec

  ## Fail-closed

  If the BP load or the Sreality ingest returns `{:error, _}`, the task prints
  the error and exits non-zero. Observations without a price are skipped, never
  fabricated.
  """

  use Mix.Task

  alias PrismaticDd.RE.Ingest

  @sreality_opts [radius_km: 15, segment: "byty"]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(_args) do
    Mix.Task.run("app.start", [])

    Mix.shell().info("\n🌱 Seeding Nový Zeleneč RE golden dataset...\n")

    with {:ok, bp} <- load_business_plan(),
         {:ok, obs} <- ingest_observations() do
      print_bp_summary(bp)
      print_obs_summary(obs)
      Mix.shell().info("\n✅ Done.\n")
      :ok
    else
      {:error, reason} ->
        Mix.shell().error("\n❌ Seed failed: #{inspect_reason(reason)}\n")
        System.halt(1)
    end
  end

  @spec load_business_plan() :: {:ok, Ingest.bp_summary()} | {:error, term()}
  defp load_business_plan do
    Mix.shell().info("→ Loading BP v3 (project, location, 3 versions, assumptions)...")
    Ingest.load_zelenec_business_plan()
  end

  @spec ingest_observations() :: {:ok, Ingest.obs_summary()} | {:error, term()}
  defp ingest_observations do
    Mix.shell().info("→ Ingesting Sreality observations (radius_km=15, segment=byty)...")
    Ingest.ingest_sreality_observations(@sreality_opts)
  end

  @spec print_bp_summary(Ingest.bp_summary()) :: :ok
  defp print_bp_summary(bp) do
    Mix.shell().info("""

    📦 Business plan:
      project_id:        #{bp.project_id}
      business_plan_id:  #{bp.business_plan_id}
      location_id:       #{bp.location_id}
      versions:          #{bp.versions}
      assumptions:       #{bp.assumptions}\
    """)
  end

  @spec print_obs_summary(Ingest.obs_summary()) :: :ok
  defp print_obs_summary(obs) do
    Mix.shell().info("""

    📈 Sreality observations (#{obs.segment}, r=#{obs.radius_km}km):
      fetched:           #{obs.fetched}
      inserted:          #{obs.inserted}
      skipped_no_price:  #{obs.skipped_no_price}
      source_profile_id: #{obs.source_profile_id}\
    """)
  end

  @spec inspect_reason(term()) :: String.t()
  defp inspect_reason(%Ecto.Changeset{} = cs), do: inspect(cs.errors)
  defp inspect_reason(reason), do: inspect(reason)
end
