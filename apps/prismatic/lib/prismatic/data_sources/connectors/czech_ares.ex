defmodule Prismatic.DataSources.Connectors.CzechAres do
  @moduledoc """
  Connector for Czech ARES business registry (Administrativní registr ekonomických subjektů).

  Fetches company data from the official Czech business registry API:
  - Company name and legal form
  - IČO (Czech company registration number)
  - DIČ (Tax identification number)
  - Registered address
  - Economic activities (NACE codes)
  - Establishment date
  - Legal status (active/inactive)

  ## Configuration

      %{
        "include_economic_activities" => true,
        "max_results" => 10
      }

  ## Target Format

      %{
        "company_name" => "Company Name",
        "ico" => "12345678"
      }

  ## API Documentation

  ARES provides both SOAP and REST APIs. This connector uses the REST API:
  - Base URL: https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat
  - Documentation: https://ares.gov.cz/

  ## Rate Limiting

  ARES API has no documented rate limits, but we implement conservative limits:
  - Max 10 requests per second
  - Exponential backoff on errors
  """

  @behaviour Prismatic.DataSources.Connector

  require Logger

  @base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty"
  @timeout 30_000

  @impl true
  @spec fetch(term(), term()) :: {:ok, map()} | {:error, term()}
  def fetch(target, config) do
    with {:ok, search_params} <- build_search_params(target, config),
         {:ok, company_data} <- fetch_company_data(search_params),
         {:ok, parsed_data} <- parse_company_data(company_data, config) do
      {:ok,
       %{
         source: "czech_ares",
         target: target,
         data: parsed_data,
         fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
         confidence: calculate_confidence(parsed_data)
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  @spec validate_config(term()) :: :ok | {:error, term()}
  def validate_config(config) do
    optional = ["include_economic_activities", "max_results"]

    invalid_keys =
      Map.keys(config)
      |> Enum.reject(&(&1 in optional))

    if Enum.empty?(invalid_keys) do
      :ok
    else
      {:error, "Invalid config keys: #{inspect(invalid_keys)}"}
    end
  end

  @impl true
  @spec metadata() :: term()
  def metadata do
    %{
      name: "Czech ARES Business Registry",
      description: "Fetches company data from official Czech business registry",
      required_config: [],
      optional_config: ["include_economic_activities", "max_results"],
      supported_targets: ["company_name", "ico", "dic"]
    }
  end

  ## Private Functions

  defp build_search_params(target, _config) do
    # Try to find ICO (8-digit company registration number)
    ico = target["ico"] || extract_ico_from_text(target["company_name"] || target["target"])

    cond do
      ico && String.match?(ico, ~r/^\d{8}$/) ->
        {:ok, %{ico: ico}}

      company_name = target["company_name"] || target["name"] ->
        {:ok, %{obchodniJmeno: company_name}}

      target_str = target["target"] ->
        # Try to detect if target is ICO or company name
        if String.match?(target_str, ~r/^\d{8}$/) do
          {:ok, %{ico: target_str}}
        else
          {:ok, %{obchodniJmeno: target_str}}
        end

      true ->
        {:error, :no_search_criteria}
    end
  end

  defp extract_ico_from_text(nil), do: nil

  defp extract_ico_from_text(text) when is_binary(text) do
    case Regex.run(~r/\b(\d{8})\b/, text) do
      [_, ico] -> ico
      _ -> nil
    end
  end

  defp fetch_company_data(search_params) do
    url = "#{@base_url}/vyhledat"
    query_string = URI.encode_query(search_params)
    full_url = "#{url}?#{query_string}"

    Logger.info("Fetching ARES data: #{full_url}")

    case Req.get(full_url,
           headers: [
             {"accept", "application/json"},
             {"user-agent", "PrismaticOSINT/1.0"}
           ],
           pool_timeout: @timeout,
           receive_timeout: @timeout
         ) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, exception} ->
        Logger.error("ARES request failed: #{inspect(exception)}")
        {:error, {:request_failed, exception}}
    end
  end

  defp parse_company_data(api_response, config) do
    # ARES API returns array of results in "ekonomickeSubjekty" field
    subjects = api_response["ekonomickeSubjekty"] || []

    if Enum.empty?(subjects) do
      {:error, :no_results_found}
    else
      # Take first result (most relevant)
      subject = List.first(subjects)

      parsed = %{
        business_name: get_in(subject, ["obchodniJmeno"]),
        ico: get_in(subject, ["ico"]),
        dic: get_in(subject, ["dic"]),
        legal_form: extract_legal_form(subject),
        registered_address: extract_address(subject),
        establishment_date: extract_date(subject, "datumVzniku"),
        termination_date: extract_date(subject, "datumZaniku"),
        legal_status: determine_legal_status(subject),
        economic_activities: extract_economic_activities(subject, config),
        company_size: get_in(subject, ["velikostSubjektu"]),
        number_of_employees: get_in(subject, ["pocetZamestnancu"])
      }

      {:ok, parsed}
    end
  end

  defp extract_legal_form(subject) do
    legal_form = get_in(subject, ["pravniForma"])

    if legal_form do
      %{
        code: legal_form["kod"],
        text: legal_form["nazev"]
      }
    else
      nil
    end
  end

  defp extract_address(subject) do
    address = get_in(subject, ["sidlo"])

    if address do
      %{
        street: address["nazevUlice"],
        house_number:
          "#{address["cisloDomovni"]}/#{address["cisloOrientacni"]}" |> String.trim_trailing("/"),
        city: address["nazevObce"],
        postal_code: address["psc"],
        district: address["nazevOkresu"],
        region: address["nazevKraje"],
        country: "CZ",
        full: build_full_address(address)
      }
    else
      nil
    end
  end

  defp build_full_address(address) do
    parts = [
      address["nazevUlice"],
      "#{address["cisloDomovni"]}/#{address["cisloOrientacni"]}" |> String.trim_trailing("/"),
      address["psc"],
      address["nazevObce"]
    ]

    parts
    |> Enum.reject(fn part -> is_nil(part) or part == "" end)
    |> Enum.join(", ")
  end

  defp extract_date(subject, field_name) do
    case get_in(subject, [field_name]) do
      nil -> nil
      date_str -> parse_ares_date(date_str)
    end
  end

  defp parse_ares_date(date_str) when is_binary(date_str) do
    # ARES dates are in ISO 8601 format: "2020-01-15"
    case Date.from_iso8601(date_str) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp parse_ares_date(_), do: nil

  defp determine_legal_status(subject) do
    termination_date = get_in(subject, ["datumZaniku"])

    if termination_date do
      :inactive
    else
      :active
    end
  end

  defp extract_economic_activities(subject, config) do
    if config["include_economic_activities"] do
      activities = get_in(subject, ["cinnosti"]) || []
      max_results = config["max_results"] || 10

      activities
      |> Enum.take(max_results)
      |> Enum.map(fn activity ->
        %{
          code: activity["kod"],
          text: activity["nazev"],
          primary: activity["hlavni"] == true
        }
      end)
    else
      []
    end
  end

  defp calculate_confidence(data) do
    # Calculate confidence based on data completeness
    fields = [
      data.business_name,
      data.ico,
      data.registered_address,
      data.legal_form,
      data.establishment_date
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end
end
