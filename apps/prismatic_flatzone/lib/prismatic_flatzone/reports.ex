defmodule PrismaticFlatzone.Reports do
  @moduledoc """
  High-level report fetch pipeline.

  Volá GraphQL `report(id).lastRun.results` → pro každou komponentu stáhne
  raw payload ze signed `dataUrl` → uloží do `PrismaticFlatzone.Cache`
  jako sjednocenou strukturu:

      %{
        report_id: String.t(),
        run_id: String.t() | nil,
        status: String.t() | nil,
        components: %{component_id => %{format: :json | :csv | :binary, data: term()}}
      }

  ## Health check

  `health/0` posílá anonymní introspection ping (`__schema { queryType { name } }`)
  na GraphQL endpoint — nevyžaduje token, slouží jako reachability indicator.
  """

  alias PrismaticFlatzone.Cache
  alias PrismaticFlatzone.Client
  alias PrismaticFlatzone.Client.HttpBehaviour
  alias PrismaticFlatzone.DataUrlFetcher
  alias PrismaticFlatzone.Telemetry

  @health_query """
  query HealthCheck {
    __schema { queryType { name } }
  }
  """

  @doc """
  Stáhne report, parsuje, cachuje, vrátí jednotnou strukturu.

  Pokud report má `lastRun.status != "SUCCEEDED"`, vrátí
  `{:error, {:run_not_succeeded, status}}`. Operátor musí re-runnout report
  v UI Studia (běh přes `runReport` mutation z naší strany záměrně chybí).
  """
  @spec fetch(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def fetch(report_id, opts \\ []) when is_binary(report_id) do
    metadata = %{report_id: report_id}

    Telemetry.span([:prismatic_flatzone, :reports, :fetch], metadata, fn ->
      do_fetch(report_id, opts)
    end)
  end

  defp do_fetch(report_id, opts) do
    component_ids = opts[:component_ids]

    with {:ok, run} <- Client.fetch_results(report_id, component_ids, opts),
         :ok <- guard_status(run),
         {:ok, components} <- fetch_all_components(run.results, opts) do
      result = %{
        report_id: report_id,
        run_id: run.run_id,
        status: run.status,
        date_started: run.date_started,
        date_finished: run.date_finished,
        components: components
      }

      Cache.put(report_id, result)
      {:ok, result}
    end
  end

  defp guard_status(%{status: "SUCCEEDED"}), do: :ok
  defp guard_status(%{status: status}), do: {:error, {:run_not_succeeded, status}}

  defp fetch_all_components(results, opts) when is_list(results) do
    results
    |> Enum.reduce_while({:ok, %{}}, fn result, {:ok, acc} ->
      case fetch_component(result, opts) do
        {:ok, {cid, component_data}} -> {:cont, {:ok, Map.put(acc, cid, component_data)}}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  defp fetch_component(%{kind: :invariant, component_id: cid, data_url: url}, opts)
       when is_binary(url) do
    case DataUrlFetcher.fetch(url, opts) do
      {:ok, payload} -> {:ok, {cid, %{kind: :invariant, payload: payload}}}
      {:error, _} = error -> error
    end
  end

  defp fetch_component(%{kind: :variant, component_id: cid, variants: variants}, opts) do
    case fetch_variants(variants, opts) do
      {:ok, fetched} -> {:ok, {cid, %{kind: :variant, variants: fetched}}}
      {:error, _} = error -> error
    end
  end

  defp fetch_component(%{kind: :unknown, raw: raw}, _opts) do
    {:error, {:unknown_result_kind, raw}}
  end

  defp fetch_component(other, _opts) do
    {:error, {:malformed_result, other}}
  end

  defp fetch_variants(variants, opts) do
    Enum.reduce_while(variants, {:ok, []}, fn variant, {:ok, acc} ->
      case DataUrlFetcher.fetch(variant.data_url, opts) do
        {:ok, payload} ->
          {:cont, {:ok, [%{currency: variant.currency, fx: variant.fx, payload: payload} | acc]}}

        {:error, _} = error ->
          {:halt, error}
      end
    end)
    |> case do
      {:ok, list} -> {:ok, Enum.reverse(list)}
      other -> other
    end
  end

  @doc """
  Anonymní health check proti GraphQL endpointu. Nevyžaduje token.
  """
  @spec health(keyword()) :: :ok | {:error, term()}
  def health(opts \\ []) do
    case HttpBehaviour.impl().post_graphql(@health_query, %{}, Keyword.put(opts, :token, nil)) do
      {:ok, %{"__schema" => _}} -> :ok
      {:ok, _other} -> {:error, :unexpected_health_response}
      {:error, reason} -> {:error, reason}
    end
  end
end
