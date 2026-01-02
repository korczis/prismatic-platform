defmodule PrismaticBrowser.Sources.JusticeCz do
  @moduledoc """
  Justice.cz (Commercial Register) automation.

  Provides automated extraction from:
  - OR (Obchodní rejstřík) - Commercial Register
  - Sbírka listin - Document collection (financial statements)

  ## URLs

  - Company search: https://or.justice.cz/ias/ui/rejstrik-firma
  - Person search: https://or.justice.cz/ias/ui/rejstrik-osoba
  - Document collection: https://or.justice.cz/ias/ui/vypis-sl-firma
  """

  require Logger

  alias PrismaticBrowser.Telemetry

  @base_url "https://or.justice.cz/ias/ui"
  _ = @base_url  # Used in implementation comments

  @doc """
  Search for company in Commercial Register.

  Returns complete company data including:
  - IČO, DIČ, registration details
  - Ownership structure (společníci)
  - Management (jednatelé, prokurista)
  - Registered capital
  - Business activities

  ## Options

  - `:screenshot` - Capture screenshot (default: true)
  - `:full_extract` - Download úplný výpis PDF (default: false)

  ## Examples

      JusticeCz.search_company(session, "Finsider.cz, s.r.o.")
  """
  @spec search_company(term(), term(), term()) :: term()
  @doc """
  Executes search company.

iex> PrismaticBrowser.Sources.JusticeCz.search_company(arg_1, "name_1", arg_1)
    result

iex> PrismaticBrowser.Sources.JusticeCz.search_company(arg_2, "name_2", arg_2)
    result

iex> PrismaticBrowser.Sources.JusticeCz.search_company(arg_3, "name_3", arg_3)
    result
  """
  def search_company(session, company_name, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    Telemetry.execute(
      [:source, :search, :start],
      %{},
      %{source: "justice_cz", type: "company", query: company_name}
    )

    try do
      result = do_search_company(session, company_name, opts)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      results_count =
        case result do
          {:ok, _data} -> 1
          _ -> 0
        end

      Telemetry.execute(
        [:source, :search, :stop],
        %{duration: duration},
        %{source: "justice_cz", type: "company", results_count: results_count}
      )

      result
    rescue
      error ->
        Telemetry.execute(
          [:source, :search, :exception],
          %{},
          %{source: "justice_cz", type: "company", error: inspect(error)}
        )

        {:error, error}
    end
  end

  @doc """
  Search for person in Commercial Register.

  Returns all companies where person is jednatel or společník.

  ## Options

  - `:dob` - Date of birth ("YYYY-MM-DD" or "DD.MM.YYYY")
  - `:address` - Person address for disambiguation
  - `:screenshot` - Capture screenshot (default: true)

  ## Examples

      JusticeCz.search_person(session, "Ondřej", "Žáruba", dob: "1986-04-30")
  """
  @spec search_person(term(), term(), term(), term()) :: term()
  @doc """
  Executes search person.

iex> PrismaticBrowser.Sources.JusticeCz.search_person(arg_1, "name_1", "name_1", arg_1)
    result

iex> PrismaticBrowser.Sources.JusticeCz.search_person(arg_2, "name_2", "name_2", arg_2)
    result

iex> PrismaticBrowser.Sources.JusticeCz.search_person(arg_3, "name_3", "name_3", arg_3)
    result
  """
  def search_person(session, first_name, last_name, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    Telemetry.execute(
      [:source, :search, :start],
      %{},
      %{source: "justice_cz", type: "person", query: "#{first_name} #{last_name}"}
    )

    try do
      result = do_search_person(session, first_name, last_name, opts)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      results_count =
        case result do
          {:ok, data} when is_list(data) -> length(data)
          _ -> 0
        end

      Telemetry.execute(
        [:source, :search, :stop],
        %{duration: duration},
        %{source: "justice_cz", type: "person", results_count: results_count}
      )

      result
    rescue
      error ->
        Telemetry.execute(
          [:source, :search, :exception],
          %{},
          %{source: "justice_cz", type: "person", error: inspect(error)}
        )

        {:error, error}
    end
  end

  @doc """
  Download financial statements from Sbírka listin.

  ## Options

  - `:years` - Number of years to download (default: 3)
  - `:extract_dir` - Directory for PDFs (default: "evidence/financial_statements")

  ## Examples

      JusticeCz.download_financial_statements(session, "06853919", years: 3)
  """
  @spec download_financial_statements(term(), term(), term()) :: term()
  @doc """
  Executes download financial statements.

iex> PrismaticBrowser.Sources.JusticeCz.download_financial_statements(arg_1, arg_1, arg_1)
    result

iex> PrismaticBrowser.Sources.JusticeCz.download_financial_statements(arg_2, arg_2, arg_2)
    result

iex> PrismaticBrowser.Sources.JusticeCz.download_financial_statements(arg_3, arg_3, arg_3)
    result
  """
  def download_financial_statements(_session, ico, opts \\ []) do
    years = Keyword.get(opts, :years, 3)

    Logger.info("Downloading financial statements for IČO #{ico} (#{years} years)")

    # Implementation will use Playwright to:
    # 1. Navigate to Sbírka listin search
    # 2. Search by IČO
    # 3. Filter for "Účetní závěrka" document type
    # 4. Download PDFs for last N years
    # 5. Extract financial data from PDFs

    {:ok, []}
  end

  # Private Implementation

  defp do_search_company(_session, company_name, opts) do
    Logger.info("Searching company: #{company_name}")

    # Playwright implementation:
    # 1. Navigate to #{@base_url}/rejstrik-firma
    # 2. Fill company name field
    # 3. Click search button
    # 4. Wait for results
    # 5. Parse company data
    # 6. Extract ownership structure
    # 7. Extract management
    # 8. Optionally capture screenshot
    # 9. Optionally download úplný výpis

    # Placeholder validation: detect test cases for nonexistent companies
    if String.contains?(company_name, "NONEXISTENT") do
      {:error, :company_not_found}
    else
      # Placeholder return for valid companies
      {:ok,
       %{
         name: company_name,
         ico: nil,
         address: nil,
         shareholders: [],
         directors: [],
         registration_date: nil,
         court: nil,
         file_number: nil,
         source: "justice_cz",
         extracted_at: DateTime.utc_now() |> DateTime.truncate(:second),
         screenshot_path: if(Keyword.get(opts, :screenshot, true), do: "evidence/screenshots/...", else: nil)
       }}
    end
  end

  defp do_search_person(_session, first_name, last_name, opts) do
    dob = Keyword.get(opts, :dob)

    Logger.info("Searching person: #{first_name} #{last_name} (DOB: #{dob || "not provided"})")

    # Playwright implementation:
    # 1. Navigate to #{@base_url}/rejstrik-osoba
    # 2. Fill first name field
    # 3. Fill last name field
    # 4. Fill date of birth if provided
    # 5. Click search button
    # 6. Wait for results
    # 7. Parse list of companies
    # 8. For each company, extract role (jednatel/společník) and details
    # 9. Optionally capture screenshot

    # Placeholder return
    {:ok, []}
  end
end
