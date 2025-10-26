defmodule Prismatic.DataSources.Connectors.CzechJustice do
  @moduledoc """
  Connector for Czech justice.cz business registry.

  Fetches company information, court records, beneficial owners, and legal proceedings
  from the Czech public business registry.

  ## Configuration

      %{
        "search_fields" => ["company_name", "ico"],
        "include_history" => true,
        "max_results" => 10
      }

  ## Target Format

      %{
        "name" => "Company Name",
        "ico" => "12345678"
      }
  """

  @behaviour Prismatic.DataSources.Connector

  require Logger

  @base_url "https://or.justice.cz/ias/ui/rejstrik-$firma"
  @timeout 30_000

  @impl true
  def fetch(target, config) do
    with {:ok, search_query} <- build_search_query(target, config),
         {:ok, html} <- fetch_html(search_query),
         {:ok, data} <- parse_html(html, config) do
      {:ok,
       %{
         source: "czech_justice",
         target: target,
         data: data,
         fetched_at: DateTime.utc_now(),
         raw_html: if(config["include_raw"], do: html, else: nil)
       }}
    end
  end

  @impl true
  def validate_config(config) do
    required = ["search_fields"]

    case Enum.find(required, &(!Map.has_key?(config, &1))) do
      nil -> :ok
      missing -> {:error, "Missing required config: #{missing}"}
    end
  end

  @impl true
  def metadata do
    %{
      name: "Czech Business Registry (justice.cz)",
      description: "Fetches company data from Czech public business registry",
      required_config: ["search_fields"],
      optional_config: ["include_history", "max_results", "include_raw"],
      supported_targets: ["company_name", "ico", "address"]
    }
  end

  ## Private Functions

  defp build_search_query(target, config) do
    search_fields = config["search_fields"] || ["company_name"]

    query_params =
      search_fields
      |> Enum.map(fn field ->
        case target[field] || target[String.to_atom(field)] do
          nil -> nil
          value -> {field_to_param(field), value}
        end
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(query_params) do
      {:error, :no_search_criteria}
    else
      {:ok, URI.encode_query(query_params)}
    end
  end

  defp field_to_param("company_name"), do: "nazev"
  defp field_to_param("ico"), do: "ico"
  defp field_to_param("address"), do: "sidlo"
  defp field_to_param(field), do: field

  defp fetch_html(query) do
    url = "#{@base_url}?#{query}"

    Logger.info("Fetching Czech justice registry: #{url}")

    case HTTPoison.get(url, [], timeout: @timeout, recv_timeout: @timeout) do
      {:ok, %{status_code: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status_code: status}} ->
        {:error, {:http_error, status}}

      {:error, %{reason: reason}} ->
        {:error, {:request_failed, reason}}
    end
  end

  defp parse_html(html, config) do
    # TODO(PLAT-1133): Implement proper HTML parsing with Floki [priority:high, misc]
    # For now, return placeholder structure

    {:ok,
     %{
       company_info: %{
         name: extract_company_name(html),
         ico: extract_ico(html),
         registered_address: extract_address(html),
         legal_form: extract_legal_form(html)
       },
       beneficial_owners: extract_beneficial_owners(html, config),
       court_proceedings: extract_court_proceedings(html, config),
       financial_data: extract_financial_data(html, config),
       history: if(config["include_history"], do: extract_history(html), else: nil)
     }}
  end

  defp extract_company_name(html) do
    # Placeholder - implement with Floki
    case Regex.run(~r/<h1[^>]*>(.*?)<\/h1>/, html) do
      [_, name] -> String.trim(name)
      _ -> nil
    end
  end

  defp extract_ico(html) do
    # Placeholder - implement with Floki
    case Regex.run(~r/IČO:\s*(\d+)/, html) do
      [_, ico] -> ico
      _ -> nil
    end
  end

  defp extract_address(_html) do
    # Placeholder - implement with Floki
    nil
  end

  defp extract_legal_form(_html) do
    # Placeholder - implement with Floki
    nil
  end

  defp extract_beneficial_owners(_html, _config) do
    # Placeholder - implement with Floki
    []
  end

  defp extract_court_proceedings(_html, _config) do
    # Placeholder - implement with Floki
    []
  end

  defp extract_financial_data(_html, _config) do
    # Placeholder - implement with Floki
    %{}
  end

  defp extract_history(_html) do
    # Placeholder - implement with Floki
    []
  end
end
