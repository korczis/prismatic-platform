defmodule PrismaticFlatzone.Tool do
  @moduledoc """
  AI agent tool surface pro Flat Zone market data.

  Vrací tool schema (Anthropic / OpenAI tool-calling kompatibilní formát)
  a `execute/1` dispatch pro AI agenty (Nexus, Nabla, sales-agent).

  ## Schema

      %{
        name: "flatzone_market_data",
        description: "Read Flat Zone Studio report market data...",
        input_schema: %{
          type: "object",
          properties: %{
            report_id: %{type: "string", description: "Flat Zone Studio report ID"},
            component_ids: %{type: "array", items: %{type: "string"}}
          },
          required: ["report_id"]
        }
      }

  ## Volání

  Cache-first: `execute/1` se nejdřív podívá do `PrismaticFlatzone.Cache`.
  Pokud miss, force-fetch přes `PrismaticFlatzone.Reports.fetch/1`. To
  poskytuje sub-millisekundovou latenci pro hot path a fallback na
  živou API call při miss.

  ## Q3 (open)

  Tato implementace je standalone — neregistruje se automaticky do žádného
  agent registry. Konzument musí explicitně volat `Tool.tool_schema/0`
  a `Tool.execute/1`. Pokud se Q3 vyřeší jako "Nexus self-register",
  přidáme `use PrismaticOsintCore.Tool` macro v separátní iteraci.
  """

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Reports

  @tool_name "flatzone_market_data"

  @doc "Vrátí tool schema pro AI agent runtime (Anthropic/OpenAI tool format)."
  @spec tool_schema() :: map()
  def tool_schema do
    %{
      name: @tool_name,
      description:
        "Read Flat Zone Studio market data report (offered units, sold units, " <>
          "price changes) for Czech residential real-estate. Requires a pre-existing " <>
          "report in studio.flatzone.cz with a known report_id.",
      input_schema: %{
        type: "object",
        properties: %{
          report_id: %{
            type: "string",
            description:
              "Flat Zone Studio report ID (visible in studio.flatzone.cz/reports/{id} URL)"
          },
          component_ids: %{
            type: "array",
            items: %{type: "string"},
            description:
              "Optional list of component IDs to fetch. If omitted, all components are returned."
          }
        },
        required: ["report_id"]
      }
    }
  end

  @doc "Vrátí jméno toolu (kanonický identifikátor)."
  @spec name() :: String.t()
  def name, do: @tool_name

  @doc """
  Provede tool call s argumenty z AI agenta.

  Akceptuje string-keyed nebo atom-keyed mapu (oba formáty jsou běžné napříč
  agent runtimes).
  """
  @spec execute(map()) :: {:ok, map()} | {:error, term()}
  def execute(%{} = args) do
    with {:ok, report_id} <- fetch_arg(args, :report_id, "report_id") do
      component_ids = arg(args, :component_ids, "component_ids", nil)
      do_execute(report_id, component_ids)
    end
  end

  def execute(_), do: {:error, :invalid_args}

  defp do_execute(report_id, component_ids) do
    case Cache.get(report_id) do
      {:ok, data} -> {:ok, summarize(data, component_ids)}
      {:error, _} -> fetch_fresh(report_id, component_ids)
    end
  end

  defp fetch_fresh(report_id, component_ids) do
    opts = if is_list(component_ids), do: [component_ids: component_ids], else: []

    case Reports.fetch(report_id, opts) do
      {:ok, data} -> {:ok, summarize(data, component_ids)}
      {:error, _} = error -> error
    end
  end

  defp summarize(report_data, requested_ids) do
    components = Map.get(report_data, :components, %{})

    filtered =
      case requested_ids do
        nil -> components
        [] -> components
        ids when is_list(ids) -> Map.take(components, ids)
      end

    %{
      report_id: Map.get(report_data, :report_id),
      run_id: Map.get(report_data, :run_id),
      status: Map.get(report_data, :status),
      date_finished: Map.get(report_data, :date_finished),
      components: filtered
    }
  end

  defp fetch_arg(args, atom_key, string_key) do
    case arg(args, atom_key, string_key, nil) do
      nil -> {:error, {:missing_arg, string_key}}
      "" -> {:error, {:missing_arg, string_key}}
      value -> {:ok, value}
    end
  end

  defp arg(args, atom_key, string_key, default) do
    Map.get(args, atom_key) || Map.get(args, string_key) || default
  end
end
