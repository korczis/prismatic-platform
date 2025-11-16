defmodule Prismatic.Registries.JusticeClient do
  @moduledoc """
  Client for accessing Czech Justice.cz registry systems.

  Provides access to:
  - Commercial Register (Obchodní rejstřík)
  - Insolvency Register (Insolvenční rejstřík)
  - Court decisions and proceedings
  - Criminal records (public portions)
  - Association and foundation registers
  """

  require Logger

  @base_url "https://or.justice.cz"
  @insolvency_url "https://isir.justice.cz"
  @court_decisions_url "https://infosoud.justice.cz"

  @doc """
  Search commercial register by company name.

  ## Examples

      iex> JusticeClient.search_commercial_register("Padeliky Brno")
      {:ok, [%{ico: "12345678", name: "Padeliky Brno s.r.o.", court: "Krajský soud v Brně"}]}
  """
  def search_commercial_register(query) when is_binary(query) do
    Logger.info("Searching commercial register for: #{query}")

    params = %{
      "nazev" => query,
      "typHledani" => "obsahuje"
    }

    case make_commercial_request("/ias/ui/rejstrik", params) do
      {:ok, html} ->
        parse_commercial_results(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed commercial register information by IČO.
  """
  def get_commercial_details(ico) when is_binary(ico) do
    Logger.info("Fetching commercial register details for IČO: #{ico}")

    params = %{"ico" => ico}

    case make_commercial_request("/ias/ui/rejstrik-detail", params) do
      {:ok, html} ->
        parse_commercial_details(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search insolvency register by debtor name or IČO.

  ## Examples

      iex> JusticeClient.search_insolvency("Martin Pavlik")
      {:ok, [%{case_number: "INS 12345/23", debtor: "Martin Pavlik", status: "active"}]}
  """
  def search_insolvency(query) when is_binary(query) do
    Logger.info("Searching insolvency register for: #{query}")

    params = %{
      "nazev" => query,
      "druhRizeni" => ""
    }

    case make_insolvency_request("/public/search.do", params) do
      {:ok, html} ->
        parse_insolvency_results(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed insolvency case information.
  """
  def get_insolvency_details(case_id) when is_binary(case_id) do
    Logger.info("Fetching insolvency details for case: #{case_id}")

    case make_insolvency_request("/public/detail.do", %{"id" => case_id}) do
      {:ok, html} ->
        parse_insolvency_details(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Search court decisions by person or company name.
  """
  def search_court_decisions(query) when is_binary(query) do
    Logger.info("Searching court decisions for: #{query}")

    params = %{
      "druhRizeni" => "",
      "nazev" => query,
      "typHledani" => "obsahuje"
    }

    case make_court_request("/InfoSoud/public/search.do", params) do
      {:ok, html} ->
        parse_court_decisions(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get criminal records extract (public portion only).
  """
  def get_criminal_records(person_data) when is_map(person_data) do
    Logger.info("Requesting criminal records extract")

    # Note: This would typically require official authorization
    # Only public portions of criminal records are accessible
    {:error, :requires_authorization}
  end

  # Private functions for Commercial Register

  defp make_commercial_request(endpoint, params) do
    start_time = System.monotonic_time(:millisecond)
    url = @base_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"},
        {"Accept-Language", "cs,en;q=0.9"},
        {"Accept-Encoding", "gzip, deflate"}
      ],
      receive_timeout: 45_000,
      retry: :transient,
      max_retries: 2
    ]

    result =
      case Req.get(options) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status}} ->
          Logger.error("Commercial register error: status=#{status}")
          {:error, {:api_error, status}}

        {:error, reason} ->
          Logger.error("Commercial register request failed: #{inspect(reason)}")
          {:error, {:request_failed, reason}}
      end

    # Emit telemetry event
    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :justice, :request],
      %{count: 1, duration_ms: duration_ms},
      %{
        source: :commercial_register,
        endpoint: endpoint,
        query_type: :commercial,
        status: extract_status(result),
        success: match?({:ok, _}, result)
      }
    )

    result
  end

  defp parse_commercial_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_commercial_entries(document)
        {:ok, results}

      {:error, reason} ->
        Logger.error("Failed to parse commercial register HTML: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_commercial_entries(document) do
    document
    |> Floki.find("table.result-table tr")
    # Skip header row
    |> Enum.drop(1)
    |> Enum.map(&parse_commercial_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_commercial_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [name_cell, ico_cell, court_cell, status_cell | _] ->
        %{
          name: extract_text(name_cell),
          ico: extract_text(ico_cell),
          court: extract_text(court_cell),
          status: extract_text(status_cell),
          detail_url: extract_detail_url(name_cell)
        }

      _ ->
        nil
    end
  end

  defp parse_commercial_details(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          basic_info: extract_basic_company_info(document),
          statutory_representatives: extract_statutory_representatives(document),
          authorized_persons: extract_authorized_persons(document),
          business_activities: extract_business_activities(document),
          share_capital: extract_share_capital(document),
          court_entries: extract_court_entries(document)
        }

        {:ok, details}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  # Private functions for Insolvency Register

  defp make_insolvency_request(endpoint, params) do
    start_time = System.monotonic_time(:millisecond)
    url = @insolvency_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"},
        {"Accept-Language", "cs,en;q=0.9"}
      ],
      receive_timeout: 30_000,
      retry: :transient,
      max_retries: 2
    ]

    result =
      case Req.get(options) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status}} ->
          Logger.error("Insolvency register error: status=#{status}")
          {:error, {:api_error, status}}

        {:error, reason} ->
          Logger.error("Insolvency register request failed: #{inspect(reason)}")
          {:error, {:request_failed, reason}}
      end

    # Emit telemetry event
    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :justice, :request],
      %{count: 1, duration_ms: duration_ms},
      %{
        source: :isir,
        endpoint: endpoint,
        query_type: :insolvency,
        status: extract_status(result),
        success: match?({:ok, _}, result)
      }
    )

    result
  end

  defp parse_insolvency_results(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_insolvency_entries(document)
        {:ok, results}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_insolvency_entries(document) do
    document
    |> Floki.find("table.result tr")
    # Skip header
    |> Enum.drop(1)
    |> Enum.map(&parse_insolvency_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_insolvency_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [case_cell, debtor_cell, status_cell, court_cell | _] ->
        %{
          case_number: extract_text(case_cell),
          debtor: extract_text(debtor_cell),
          status: extract_text(status_cell),
          court: extract_text(court_cell),
          detail_url: extract_insolvency_detail_url(case_cell)
        }

      _ ->
        nil
    end
  end

  defp parse_insolvency_details(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          case_info: extract_case_info(document),
          debtor_info: extract_debtor_info(document),
          creditors: extract_creditors(document),
          proceedings_history: extract_proceedings_history(document),
          assets: extract_assets(document),
          administrator: extract_administrator(document)
        }

        {:ok, details}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  # Private functions for Court Decisions

  defp make_court_request(endpoint, params) do
    start_time = System.monotonic_time(:millisecond)
    url = @court_decisions_url <> endpoint

    options = [
      url: url,
      params: params,
      headers: [
        {"Accept", "text/html,application/xhtml+xml"},
        {"User-Agent", "Mozilla/5.0 (compatible; PrismaticWeb/1.0; OSINT Research)"}
      ],
      receive_timeout: 30_000
    ]

    result =
      case Req.get(options) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status}} ->
          {:error, {:api_error, status}}

        {:error, reason} ->
          {:error, {:request_failed, reason}}
      end

    # Emit telemetry event
    duration_ms = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic, :osint, :justice, :request],
      %{count: 1, duration_ms: duration_ms},
      %{
        source: :court_decisions,
        endpoint: endpoint,
        query_type: :court,
        status: extract_status(result),
        success: match?({:ok, _}, result)
      }
    )

    result
  end

  defp parse_court_decisions(html) do
    case Floki.parse_document(html) do
      {:ok, document} ->
        results = extract_court_decision_entries(document)
        {:ok, results}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp extract_court_decision_entries(document) do
    document
    |> Floki.find("div.result-item")
    |> Enum.map(&parse_court_decision_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_court_decision_entry(item) do
    %{
      case_number: extract_case_number(item),
      date: extract_decision_date(item),
      court: extract_court_name(item),
      type: extract_decision_type(item),
      parties: extract_parties(item),
      summary: extract_decision_summary(item)
    }
  end

  # Utility parsing functions

  # Extract HTTP status code from result tuple for telemetry
  defp extract_status({:ok, _}), do: 200
  defp extract_status({:error, {:api_error, status}}), do: status
  defp extract_status({:error, {:request_failed, _}}), do: 0
  defp extract_status(_), do: nil

  defp extract_text(element) do
    element
    |> Floki.text()
    |> String.trim()
  end

  defp extract_detail_url(element) do
    element
    |> Floki.find("a")
    |> Floki.attribute("href")
    |> List.first()
  end

  defp extract_insolvency_detail_url(element) do
    element
    |> Floki.find("a")
    |> Floki.attribute("href")
    |> List.first()
    |> case do
      nil -> nil
      url -> @insolvency_url <> url
    end
  end

  defp extract_basic_company_info(document) do
    %{
      name: extract_company_name(document),
      ico: extract_company_ico(document),
      address: extract_company_address(document),
      legal_form: extract_legal_form(document),
      registration_date: extract_registration_date(document)
    }
  end

  defp extract_company_name(document) do
    document
    |> Floki.find("h1")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_company_ico(document) do
    document
    |> Floki.find(".ico")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_company_address(document) do
    document
    |> Floki.find(".address")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_legal_form(document) do
    document
    |> Floki.find(".legal-form")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_registration_date(document) do
    document
    |> Floki.find(".registration-date")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_statutory_representatives(document) do
    document
    |> Floki.find(".statutory-representatives tr")
    |> Enum.drop(1)
    |> Enum.map(fn row ->
      cells = Floki.find(row, "td")

      case cells do
        [name_cell, function_cell, from_cell | _] ->
          %{
            name: extract_text(name_cell),
            function: extract_text(function_cell),
            from_date: extract_text(from_cell)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_authorized_persons(document) do
    document
    |> Floki.find(".authorized-persons tr")
    |> Enum.drop(1)
    |> Enum.map(fn row ->
      cells = Floki.find(row, "td")

      case cells do
        [name_cell, scope_cell | _] ->
          %{
            name: extract_text(name_cell),
            scope: extract_text(scope_cell)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_business_activities(document) do
    document
    |> Floki.find(".business-activities li")
    |> Enum.map(&extract_text/1)
  end

  defp extract_share_capital(document) do
    document
    |> Floki.find(".share-capital")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_court_entries(document) do
    document
    |> Floki.find(".court-entries tr")
    |> Enum.drop(1)
    |> Enum.map(fn row ->
      cells = Floki.find(row, "td")

      case cells do
        [date_cell, type_cell, description_cell | _] ->
          %{
            date: extract_text(date_cell),
            type: extract_text(type_cell),
            description: extract_text(description_cell)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  # Insolvency parsing functions

  defp extract_case_info(document) do
    %{
      case_number: extract_case_number_detail(document),
      court: extract_court_detail(document),
      date_filed: extract_date_filed(document),
      status: extract_case_status(document)
    }
  end

  defp extract_debtor_info(document) do
    %{
      name: extract_debtor_name(document),
      ico: extract_debtor_ico(document),
      address: extract_debtor_address(document),
      type: extract_debtor_type(document)
    }
  end

  defp extract_creditors(document) do
    document
    |> Floki.find(".creditors tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_creditor_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_creditor_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [name_cell, amount_cell, type_cell | _] ->
        %{
          name: extract_text(name_cell),
          amount: extract_text(amount_cell),
          type: extract_text(type_cell)
        }

      _ ->
        nil
    end
  end

  defp extract_proceedings_history(document) do
    document
    |> Floki.find(".proceedings-history tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_proceedings_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_proceedings_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [date_cell, event_cell, description_cell | _] ->
        %{
          date: extract_text(date_cell),
          event: extract_text(event_cell),
          description: extract_text(description_cell)
        }

      _ ->
        nil
    end
  end

  defp extract_assets(document) do
    document
    |> Floki.find(".assets tr")
    |> Enum.drop(1)
    |> Enum.map(&parse_asset_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_asset_entry(row) do
    cells = Floki.find(row, "td")

    case cells do
      [description_cell, value_cell, status_cell | _] ->
        %{
          description: extract_text(description_cell),
          value: extract_text(value_cell),
          status: extract_text(status_cell)
        }

      _ ->
        nil
    end
  end

  defp extract_administrator(document) do
    %{
      name: extract_administrator_name(document),
      address: extract_administrator_address(document),
      phone: extract_administrator_phone(document),
      email: extract_administrator_email(document)
    }
  end

  # Court decisions parsing functions

  defp extract_case_number(item) do
    item
    |> Floki.find(".case-number")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_decision_date(item) do
    item
    |> Floki.find(".decision-date")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_court_name(item) do
    item
    |> Floki.find(".court-name")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_decision_type(item) do
    item
    |> Floki.find(".decision-type")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_parties(item) do
    item
    |> Floki.find(".parties")
    |> Floki.text()
    |> String.trim()
  end

  defp extract_decision_summary(item) do
    item
    |> Floki.find(".summary")
    |> Floki.text()
    |> String.trim()
  end

  # Placeholder functions for detailed extraction
  # These would need to be implemented based on actual HTML structure
  #
  # TODO(PLAT-2103): Implement justice.cz HTML parsing functions
  # Priority: medium
  # Effort: 24h (8h HTML analysis + 16h implementation)
  # Context: Requires reverse-engineering actual justice.cz HTML structure
  # Impact: Returns nil - partial data extraction, missing detail fields
  # Blocked: Waiting for API access or HTML structure documentation
  # Alternative: Use manual browser inspection to map CSS selectors

  # TODO(PLAT-2103): Extract case number from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  # Alternative: Use Floki.find(document, ".case-number") pattern when structure known
  defp extract_case_number_detail(_document), do: nil

  # TODO(PLAT-2103): Extract court name from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_court_detail(_document), do: nil

  # TODO(PLAT-2103): Extract filing date from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_date_filed(_document), do: nil

  # TODO(PLAT-2103): Extract case status from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_case_status(_document), do: nil

  # TODO(PLAT-2103): Extract debtor name from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_debtor_name(_document), do: nil

  # TODO(PLAT-2103): Extract debtor IČO from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_debtor_ico(_document), do: nil

  # TODO(PLAT-2103): Extract debtor address from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_debtor_address(_document), do: nil

  # TODO(PLAT-2103): Extract debtor type (person/company) from detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_debtor_type(_document), do: nil

  # TODO(PLAT-2103): Extract administrator name from insolvency detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_administrator_name(_document), do: nil

  # TODO(PLAT-2103): Extract administrator address from detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_administrator_address(_document), do: nil

  # TODO(PLAT-2103): Extract administrator phone from detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_administrator_phone(_document), do: nil

  # TODO(PLAT-2103): Extract administrator email from detail page
  # Context: HTML structure unknown - needs CSS selector mapping
  defp extract_administrator_email(_document), do: nil
end
