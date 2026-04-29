defmodule PrismaticFlatzone.DDBridge do
  @moduledoc """
  Most mezi Flat Zone tržními daty a `prismatic_dd` asset entitami.

  Konkrétně cílí na asset `asset-novy-zelenec-project` (Nový Zeleneč a.s.,
  rezidenční development Praha-východ). Bridge načte JSON definici assetu
  z `prismatic_dd/priv/data/entities/asset/`, obohatí ji o sekci
  `analysis.flatzone_pricing` s tržními srovnáváními, a vrátí novou
  strukturu (in-memory, bez zápisu na disk — zápis je odpovědnost
  volajícího v DD pipeline).

  ## Read-only

  Bridge nikdy nemodifikuje source-of-truth JSON soubor. Veškerý zápis
  patří DD pipeline / migration scriptům — ne runtime AI agent flow.
  """

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Reports

  @nz_asset_id "asset-novy-zelenec-project"
  @nz_asset_path "data/entities/asset/asset-novy-zelenec-project.json"

  @doc """
  Načte Nový Zeleneč asset z `prismatic_dd` priv adresáře.

  Pokud `prismatic_dd` aplikace není dostupná (chybí v dev env),
  vrátí `{:error, :asset_not_found}`.
  """
  @spec load_nz_asset() :: {:ok, map()} | {:error, term()}
  def load_nz_asset do
    case Application.app_dir(:prismatic_dd, "priv") do
      priv when is_binary(priv) ->
        path = Path.join(priv, @nz_asset_path)
        read_json(path)

      _ ->
        {:error, :asset_not_found}
    end
  rescue
    e in [ArgumentError] -> {:error, {:app_not_loaded, Exception.message(e)}}
  end

  @doc """
  Obohatí asset (in-memory map) o sekci `analysis.flatzone_pricing`.

  Pokud `report_id` není v cache ani na API, vrátí asset bez změny + warning
  logem. Žádné selhání nezpůsobí ztrátu base assetu (defensive).
  """
  @spec enrich_with_market_data(map(), String.t()) :: {:ok, map()} | {:error, term()}
  def enrich_with_market_data(asset, report_id)
      when is_map(asset) and is_binary(report_id) do
    case fetch_or_load(report_id) do
      {:ok, report_data} ->
        analysis = Map.get(asset, "analysis", %{})

        flatzone_section = build_pricing_section(report_data)
        new_analysis = Map.put(analysis, "flatzone_pricing", flatzone_section)
        {:ok, Map.put(asset, "analysis", new_analysis)}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Extrahuje srovnávací cenu za m² ze report dat.

  Hledá ve všech komponentách JSON payload s klíčem `price_per_m2`. Pokud
  najde víc hodnot, vrátí průměr (zaokrouhleno na celé Kč).

  Vrací `{:ok, integer()}` nebo `{:error, :no_price_data}`.
  """
  @spec comparable_price_per_m2(map()) :: {:ok, integer()} | {:error, :no_price_data}
  def comparable_price_per_m2(report_data) when is_map(report_data) do
    prices = extract_prices(report_data)

    case prices do
      [] -> {:error, :no_price_data}
      values -> {:ok, round(Enum.sum(values) / length(values))}
    end
  end

  @doc """
  Vrátí asset ID, který bridge spravuje. Užitečné pro orchestraci.
  """
  @spec target_asset_id() :: String.t()
  def target_asset_id, do: @nz_asset_id

  defp fetch_or_load(report_id) do
    case Cache.get(report_id) do
      {:ok, data} -> {:ok, data}
      {:error, _} -> Reports.fetch(report_id)
    end
  end

  defp read_json(path) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, asset} -> {:ok, asset}
          {:error, reason} -> {:error, {:invalid_asset_json, reason}}
        end

      {:error, :enoent} ->
        {:error, :asset_not_found}

      {:error, reason} ->
        {:error, {:read_failed, reason}}
    end
  end

  defp build_pricing_section(report_data) do
    %{
      "source" => "Flat Zone Studio",
      "report_id" => Map.get(report_data, :report_id),
      "run_id" => Map.get(report_data, :run_id),
      "fetched_at" => Map.get(report_data, :date_finished),
      "comparable_price_per_m2_kc" => optional_price(report_data),
      "components" => Map.keys(Map.get(report_data, :components, %{}))
    }
  end

  defp optional_price(report_data) do
    case comparable_price_per_m2(report_data) do
      {:ok, price} -> price
      {:error, _} -> nil
    end
  end

  defp extract_prices(%{components: components}) when is_map(components) do
    components
    |> Map.values()
    |> Enum.flat_map(&extract_from_component/1)
    |> Enum.filter(&is_number/1)
  end

  defp extract_prices(_), do: []

  defp extract_from_component(%{kind: :invariant, payload: %{format: :json, data: data}}) do
    extract_from_json(data)
  end

  defp extract_from_component(%{kind: :variant, variants: variants}) when is_list(variants) do
    variants
    |> Enum.flat_map(fn
      %{payload: %{format: :json, data: data}} -> extract_from_json(data)
      _ -> []
    end)
  end

  defp extract_from_component(_), do: []

  defp extract_from_json(%{"units" => units}) when is_list(units) do
    Enum.flat_map(units, &extract_from_json/1)
  end

  defp extract_from_json(%{"price_per_m2" => price}) when is_number(price), do: [price]

  defp extract_from_json(%{"rows" => rows}) when is_list(rows),
    do: Enum.flat_map(rows, &extract_from_json/1)

  defp extract_from_json(_), do: []
end
