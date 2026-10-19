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

  ARES provides both SOAP and REST APIs. This connector uses the v3 REST API:
  - By IČO: `GET https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/{ico}`
    (one base record)
  - By name: `POST .../ekonomicke-subjekty/vyhledat` with a JSON body
    (`/vyhledat` accepts no GET query)
  - Documentation: https://ares.gov.cz/

  ## What the base record carries (GitLab #2104)

  Checked against the captured records in `test/fixtures/ares/`: `pravniForma` is a
  three-digit code string, named from `Prismatic.Registries.AresClient.legal_form_names/0`
  (`nil` for other codes), and economic activities are the CZ-NACE codes in `czNace`,
  without names. The connector used to read `pravniForma` as a `{kod, nazev}` map, which
  raises on every v3 record, and activities from `cinnosti`, which the record does not have.

  ## Rate Limiting

  ARES API has no documented rate limits, but we implement conservative limits:
  - Max 10 requests per second
  - Exponential backoff on errors
  """

  @behaviour Prismatic.DataSources.Connector

  require Logger

  alias Prismatic.Registries.AresClient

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
    with {:ok, {method, url, body}} <- request_spec(search_params) do
      Logger.info("ARES #{method} #{url}")

      method
      |> request(url, body)
      |> answer(search_params)
    end
  end

  @doc false
  # The ARES v3 request for the search parameters (GitLab #2104): one base record by IČO with
  # `GET /ekonomicke-subjekty/{ico}`, a name search with `POST /ekonomicke-subjekty/vyhledat`
  # (the endpoint takes no GET). Public for offline tests.
  @spec request_spec(map()) :: {:ok, {:get | :post, String.t(), map() | nil}} | {:error, term()}
  def request_spec(%{ico: ico}) when is_binary(ico) do
    if String.match?(ico, ~r/^\d{8}$/),
      do: {:ok, {:get, "#{@base_url}/#{ico}", nil}},
      else: {:error, {:invalid_ico, ico}}
  end

  def request_spec(%{obchodniJmeno: name}) when is_binary(name) do
    {:ok,
     {:post, "#{@base_url}/vyhledat", %{"obchodniJmeno" => name, "start" => 0, "pocet" => 10}}}
  end

  def request_spec(other), do: {:error, {:invalid_search_params, other}}

  @doc false
  # Checks the shape of an ARES answer before it is parsed (GitLab #2104). A base record is
  # wrapped in the search envelope `parse_company_data/2` reads; a body that is neither a
  # record nor a search answer is an error, never "no results". Public for offline tests.
  @spec answer({:ok, term()} | {:error, term()}, map()) :: {:ok, map()} | {:error, term()}
  def answer({:ok, %{"ico" => _} = record}, %{ico: _}),
    do: {:ok, %{"ekonomickeSubjekty" => [record]}}

  def answer({:ok, %{"pocetCelkem" => _} = found}, %{obchodniJmeno: _}), do: {:ok, found}

  def answer({:ok, %{"ekonomickeSubjekty" => list} = found}, %{obchodniJmeno: _})
      when is_list(list),
      do: {:ok, found}

  def answer({:ok, other}, _search), do: {:error, {:unexpected_response, other}}
  def answer({:error, reason}, _search), do: {:error, reason}

  defp request(method, url, json) do
    options = [
      method: method,
      url: url,
      headers: [
        {"accept", "application/json"},
        {"user-agent", "PrismaticOSINT/1.0"}
      ],
      pool_timeout: @timeout,
      receive_timeout: @timeout
    ]

    options = if json, do: Keyword.put(options, :json, json), else: options

    case Req.request(options) do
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

  @doc false
  # Maps an ARES v3 search answer (or one record wrapped in it) to the connector's data.
  # Public so the mapping can be checked against captured records offline (GitLab #2104).
  @spec parse_company_data(map(), map()) :: {:ok, map()} | {:error, :no_results_found}
  def parse_company_data(api_response, config) do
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

  defp extract_legal_form(%{"pravniForma" => code}) when is_binary(code) and code != "" do
    %{code: code, text: Map.get(AresClient.legal_form_names(), code)}
  end

  defp extract_legal_form(_subject), do: nil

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

  # CZ-NACE codes without names or a primary flag; a record without `czNace` gives nil, not
  # `[]`. No lib module reads `economic_activities` of this connector's answer (2026-10-20);
  # the two that read a field of that name, `Prismatic.OSINT.RealIntelligenceSources` (`|| []`)
  # and the OSINT orchestration adapter (a nil clause), read `AresClient` data.
  defp extract_economic_activities(subject, config) do
    if config["include_economic_activities"] do
      case subject["czNace"] do
        codes when is_list(codes) ->
          codes
          |> Enum.filter(&is_binary/1)
          |> Enum.take(config["max_results"] || 10)
          |> Enum.map(&%{code: &1, text: nil, primary: nil})

        _missing ->
          nil
      end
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
