defmodule PrismaticFlatzone do
  @moduledoc """
  Veřejná fasáda integrace Flat Zone Studio (`api.flatzone.cz/graphql`).

  ## Účel

  Read-only most z Prismatic Platform do Flat Zone Studio reportů. Slouží AI
  prodejním agentům klienta Nový Zeleneč a.s. (rezidenční development
  Praha-východ) ke čtení tržních srovnávacích dat (nabízené jednotky, prodané
  jednotky, vývoj cen).

  ## Workflow

  1. Uživatel připraví report v UI Studia (`https://studio.flatzone.cz/reports/{id}`).
  2. `RefreshWorker` (Oban) periodicky volá `Reports.fetch/1` pro každý ID.
  3. `Reports.fetch/1` zavolá GraphQL `report(id).lastRun` → získá `dataUrl`
     pro každou požadovanou komponentu → stáhne raw payload → uloží do `Cache`.
  4. AI agent skrz `Tool.execute/1` (případně `DDBridge.enrich/2`) získá
     parsovaná data se sub-millisekundovou latencí z ETS.

  ## Konfigurace (runtime.exs)

      config :prismatic_flatzone,
        api_token: System.get_env("FLATZONE_API_TOKEN"),
        base_url: System.get_env("FLATZONE_BASE_URL", "https://api.flatzone.cz"),
        report_ids: System.get_env("FLATZONE_REPORT_IDS", "") |> String.split(",", trim: true),
        cache_ttl_ms: 300_000,
        refresh_interval_ms: 300_000,
        http_client: PrismaticFlatzone.Client.HttpDefault

  Tokeny se NIKDY nehardkódují v kódu (SEAL pillar). V testech je `http_client`
  přepsaný na `PrismaticFlatzone.Client.HttpMock`.

  ## Status

  Flat Zone API je dle dodavatele (FLAT ZONE s.r.o., Vít Soural) interní
  produkt bez SLA — schema se může měnit. Klient (`Client`) musí parsovat
  defenzivně (`Map.get` s fallback hodnotami, žádný `String.to_atom/1`).
  """

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Reports

  @doc """
  Vrátí parsovaná data reportu z cache. Pokud entry chybí nebo expirovala,
  vrací `{:error, :not_cached}` — caller buď spustí `fetch/1`, nebo počká na
  další běh `RefreshWorker`.
  """
  @spec get_cached(String.t()) :: {:ok, map()} | {:error, :not_cached | :expired}
  def get_cached(report_id) when is_binary(report_id) do
    Cache.get(report_id)
  end

  @doc """
  Force-fetch report z Flat Zone API, parsuje, uloží do cache, vrátí výsledek.
  Bypassuje cache TTL — vhodné pro on-demand AI agent dotazy s nízkou frekvencí.
  """
  @spec fetch(String.t()) :: {:ok, map()} | {:error, term()}
  def fetch(report_id) when is_binary(report_id) do
    Reports.fetch(report_id)
  end

  @doc """
  Health check — vrátí `:ok` pokud GraphQL endpoint odpoví na neautentikovaný
  introspection ping; jinak `{:error, reason}`. Nepoužívá API token.
  """
  @spec health() :: :ok | {:error, term()}
  def health do
    Reports.health()
  end
end
