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
  @spec fetch(term(), term()) :: {:ok, map()} | {:error, term()}
  def fetch(target, config) do
    with {:ok, search_query} <- build_search_query(target, config),
         {:ok, html} <- fetch_html(search_query),
         {:ok, data} <- parse_html(html, config) do
      {:ok,
       %{
         source: "czech_justice",
         target: target,
         data: data,
         fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
         raw_html: if(config["include_raw"], do: html, else: nil)
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  @spec validate_config(term()) :: :ok | {:error, term()}
  def validate_config(config) do
    required = ["search_fields"]

    case Enum.find(required, &(!Map.has_key?(config, &1))) do
      nil -> :ok
      missing -> {:error, "Missing required config: #{missing}"}
    end
  end

  @impl true
  @spec metadata() :: term()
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
        # Try string key first, then convert to existing atom if field is in whitelist
        case target[field] || safe_get_atom_field(target, field) do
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

  # Whitelist of known search field keys that are safe to convert to atoms
  @known_search_fields ~w(company_name ico address)a

  defp safe_get_atom_field(target, field) when is_binary(field) do
    try do
      field_atom = String.to_existing_atom(field)
      if field_atom in @known_search_fields, do: target[field_atom], else: nil
    rescue
      ArgumentError -> nil
    end
  end

  defp safe_get_atom_field(_target, _field), do: nil

  defp field_to_param("company_name"), do: "nazev"
  defp field_to_param("ico"), do: "ico"
  defp field_to_param("address"), do: "sidlo"
  defp field_to_param(field), do: field

  defp fetch_html(query) do
    url = "#{@base_url}?#{query}"

    Logger.info("Fetching Czech justice registry: #{url}")

    case Req.get(url, pool_timeout: @timeout, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, exception} ->
        {:error, {:request_failed, exception}}
    end
  end

  defp parse_html(html, config) do
    # PLAT-1133: Proper HTML parsing with Floki (completed)
    case Floki.parse_document(html) do
      {:ok, document} ->
        {:ok,
         %{
           company_info: %{
             name: extract_company_name_floki(document),
             ico: extract_ico_floki(document),
             registered_address: extract_address_floki(document),
             legal_form: extract_legal_form_floki(document)
           },
           beneficial_owners: extract_beneficial_owners_floki(document, config),
           court_proceedings: extract_court_proceedings_floki(document, config),
           financial_data: extract_financial_data_floki(document, config),
           history: if(config["include_history"], do: extract_history_floki(document), else: nil)
         }}

      {:error, reason} ->
        Logger.error("Floki HTML parsing failed: #{inspect(reason)}, falling back to regex")

        # Fallback to regex-based extraction if Floki parsing fails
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

  ## Floki-based extraction functions (PLAT-1133 implementation)

  defp extract_company_name_floki(document) do
    # Extract company name from <h1> or .company-name class
    document
    |> Floki.find("h1.company-name, h1, .company-header h1")
    |> Floki.text()
    |> String.trim()
    |> case do
      "" -> extract_company_name_fallback(document)
      name -> name
    end
  end

  defp extract_company_name_fallback(document) do
    # Fallback: look for any h1 with text
    case Floki.find(document, "h1") |> Floki.text() |> String.trim() do
      "" -> nil
      name -> name
    end
  end

  defp extract_ico_floki(document) do
    # Extract IČO (company registration number)
    # Typically in format: "IČO: 12345678" or in a specific class/id

    document
    |> Floki.find(".ico, #ico, [data-field='ico']")
    |> Floki.text()
    |> extract_ico_from_text()
    |> case do
      nil -> extract_ico_from_full_text(document)
      ico -> ico
    end
  end

  defp extract_ico_from_text(text) do
    case Regex.run(~r/IČO[\s:]*(\d{8})/, text) do
      [_, ico] -> ico
      _ -> nil
    end
  end

  defp extract_ico_from_full_text(document) do
    # Fallback: search entire document text
    full_text = Floki.text(document)

    case Regex.run(~r/IČO[\s:]*(\d{8})/, full_text) do
      [_, ico] -> ico
      _ -> nil
    end
  end

  defp extract_address_floki(document) do
    # Extract registered address
    # Common patterns: .address, .registered-address, [data-field='address']

    address_text =
      document
      |> Floki.find(".address, .registered-address, .sidlo, [data-field='address']")
      |> Floki.text()
      |> String.trim()

    if address_text != "" do
      parse_address(address_text)
    else
      extract_address_from_labels(document)
    end
  end

  defp parse_address(text) do
    # Parse structured address from text
    %{
      full: text,
      street: extract_street(text),
      city: extract_city(text),
      postal_code: extract_postal_code(text)
    }
  end

  defp extract_street(text) do
    # Extract street from address text (before postal code)
    case Regex.run(~r/^([^,]+),/, text) do
      [_, street] -> String.trim(street)
      _ -> nil
    end
  end

  defp extract_city(text) do
    # Extract city (typically after postal code)
    case Regex.run(~r/(\d{3}\s?\d{2})\s+([^,]+)/, text) do
      [_, _postal, city] -> String.trim(city)
      _ -> nil
    end
  end

  defp extract_postal_code(text) do
    # Extract Czech postal code (format: 123 45 or 12345)
    case Regex.run(~r/(\d{3}\s?\d{2})/, text) do
      [_, postal] -> postal
      _ -> nil
    end
  end

  defp extract_address_from_labels(document) do
    # Fallback: find "Sídlo:" label and extract following text
    case Floki.find(document, "dt:fl-contains('Sídlo'), label:fl-contains('Sídlo')") do
      [] ->
        nil

      _labels ->
        # Get next sibling dd or div
        full_text = Floki.text(document)

        case Regex.run(~r/Sídlo[\s:]*([^\n]+)/, full_text) do
          [_, address] -> parse_address(String.trim(address))
          _ -> nil
        end
    end
  end

  defp extract_legal_form_floki(document) do
    # Extract legal form (s.r.o., a.s., v.o.s., etc.)

    document
    |> Floki.find(".legal-form, .pravni-forma, [data-field='legal_form']")
    |> Floki.text()
    |> String.trim()
    |> case do
      "" -> extract_legal_form_from_name(document)
      form -> form
    end
  end

  defp extract_legal_form_from_name(document) do
    # Extract from company name (e.g., "Company s.r.o.")
    name = extract_company_name_floki(document)

    if name do
      cond do
        String.contains?(name, "s.r.o.") -> "s.r.o."
        String.contains?(name, "a.s.") -> "a.s."
        String.contains?(name, "v.o.s.") -> "v.o.s."
        String.contains?(name, "k.s.") -> "k.s."
        true -> nil
      end
    else
      nil
    end
  end

  defp extract_beneficial_owners_floki(document, config) do
    # Extract beneficial owners (skuteční vlastníci)
    max_results = config["max_results"] || 100

    document
    |> Floki.find(".beneficial-owner, .skutecny-vlastnik, [data-section='beneficial-owners'] tr")
    |> Enum.take(max_results)
    |> Enum.map(&parse_beneficial_owner/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_beneficial_owner(element) do
    name = Floki.find(element, ".name, .jmeno, td:first-child") |> Floki.text() |> String.trim()

    if name != "" do
      %{
        name: name,
        share: extract_share(element),
        birth_year: extract_birth_year(element)
      }
    else
      nil
    end
  end

  defp extract_share(element) do
    share_text = Floki.find(element, ".share, .podil, td.share") |> Floki.text()

    case Regex.run(~r/(\d+(?:\.\d+)?)\s*%/, share_text) do
      [_, percentage] -> String.to_float(percentage)
      _ -> nil
    end
  rescue
    _ -> nil
  end

  defp extract_birth_year(element) do
    date_text = Floki.find(element, ".birth-date, .datum-narozeni, td.date") |> Floki.text()

    case Regex.run(~r/(\d{4})/, date_text) do
      [_, year] -> String.to_integer(year)
      _ -> nil
    end
  rescue
    _ -> nil
  end

  defp extract_court_proceedings_floki(document, config) do
    # Extract court proceedings (soudní řízení)
    max_results = config["max_results"] || 100

    document
    |> Floki.find(".court-proceeding, .soudni-rizeni, [data-section='court-proceedings'] tr")
    |> Enum.take(max_results)
    |> Enum.map(&parse_court_proceeding/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_court_proceeding(element) do
    case_number =
      Floki.find(element, ".case-number, .spisova-znacka") |> Floki.text() |> String.trim()

    if case_number != "" do
      %{
        case_number: case_number,
        court: Floki.find(element, ".court, .soud") |> Floki.text() |> String.trim(),
        type: Floki.find(element, ".type, .typ") |> Floki.text() |> String.trim(),
        status: Floki.find(element, ".status, .stav") |> Floki.text() |> String.trim()
      }
    else
      nil
    end
  end

  defp extract_financial_data_floki(document, _config) do
    # Extract financial data if available

    revenue = extract_financial_field(document, ["revenue", "trzby", "vynosy"])
    profit = extract_financial_field(document, ["profit", "zisk"])
    assets = extract_financial_field(document, ["assets", "aktiva"])

    %{
      revenue: revenue,
      profit: profit,
      assets: assets,
      currency: "CZK"
    }
  end

  defp extract_financial_field(document, field_names) do
    field_names
    |> Enum.find_value(fn field ->
      selector = ".#{field}, [data-field='#{field}']"
      text = Floki.find(document, selector) |> Floki.text() |> String.trim()

      case parse_financial_amount(text) do
        nil -> nil
        amount -> amount
      end
    end)
  end

  defp parse_financial_amount(text) do
    # Parse amount from text (e.g., "1 234 567 Kč", "1,234,567")
    cleaned = String.replace(text, ~r/[^\d]/, "")

    case Integer.parse(cleaned) do
      {amount, _} when amount > 0 -> amount
      _ -> nil
    end
  rescue
    _ -> nil
  end

  defp extract_history_floki(document) do
    # Extract historical changes

    document
    |> Floki.find(".history-item, .zmena, [data-section='history'] tr")
    |> Enum.map(&parse_history_item/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_history_item(element) do
    date_text = Floki.find(element, ".date, .datum") |> Floki.text() |> String.trim()

    if date_text != "" do
      %{
        date: parse_date(date_text),
        change_type:
          Floki.find(element, ".change-type, .typ-zmeny") |> Floki.text() |> String.trim(),
        description: Floki.find(element, ".description, .popis") |> Floki.text() |> String.trim()
      }
    else
      nil
    end
  end

  defp parse_date(text) do
    # Parse Czech date format (DD.MM.YYYY)
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, text) do
      [_, day, month, year] ->
        {:ok, date} =
          Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day))

        date

      _ ->
        nil
    end
  rescue
    _ -> nil
  end
end
