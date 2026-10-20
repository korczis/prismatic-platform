# TACH:COVERAGE_OK - the facade's other functions drive a pooled Playwright browser
# against live registries; search_legal_proceedings/1 is covered offline.
defmodule PrismaticBrowser do
  @moduledoc """
  Browser automation for Czech OSINT sources using Playwright.

  Provides high-level API for automated data extraction from:
  - Justice.cz (Commercial Register)
  - InfoSoud (Legal proceedings): not implemented, see `search_legal_proceedings/1`
  - ČÚZK (Property cadastre)
  - RŽP (Trade Register)

  ## Examples

      # Search for company in Commercial Register
      {:ok, company_data} = PrismaticBrowser.search_company("Finsider.cz, s.r.o.")

      # Search property cadastre
      {:ok, properties} = PrismaticBrowser.search_properties(
        ico: "06853919"
      )

  ## Configuration

      config :prismatic_browser,
        pool_size: 3,
        headless: true,
        timeout: 30_000,
        screenshot_dir: "evidence/screenshots"
  """

  alias PrismaticBrowser.BrowserPool
  alias PrismaticBrowser.Sources.{CUZK, InfoSoudCz, JusticeCz, RZP}

  @doc """
  Search for company in Commercial Register (Justice.cz OR).

  Returns complete ownership structure, statutory bodies, and registration details.

  ## Options

  - `:screenshot` - Capture screenshot evidence (default: true)
  - `:full_extract` - Get úplný výpis PDF (default: true)
  """
  @spec search_company(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec search_company(term(), term()) :: term()
  def search_company(company_name, opts \\ []) do
    BrowserPool.execute(fn session ->
      JusticeCz.search_company(session, company_name, opts)
    end)
  end

  @doc """
  Search for person in Commercial Register (Justice.cz OR).

  Returns all companies where person is jednatel or společník.

  ## Options

  - `:dob` - Date of birth (format: "YYYY-MM-DD" or "DD.MM.YYYY")
  - `:address` - Person's address for disambiguation
  - `:screenshot` - Capture screenshot evidence (default: true)
  """
  @spec search_person(String.t(), String.t(), keyword()) ::
          {:ok, list(map())} | {:error, term()}
  @spec search_person(term(), term(), term()) :: term()
  def search_person(first_name, last_name, opts \\ []) do
    BrowserPool.execute(fn session ->
      JusticeCz.search_person(session, first_name, last_name, opts)
    end)
  end

  @doc """
  Legal proceedings of a person or company (InfoSoud): **not implemented**.

  Returns `{:error, :not_implemented}` without taking a browser session. It
  used to answer `{:ok, {:ok, []}}` through the pool from a stub that opened no
  page, which read as "no court proceedings" (GitLab #2124). InfoSoud looks a
  proceeding up by court plus case number only; see
  `PrismaticBrowser.Sources.InfoSoudCz`.

      iex> PrismaticBrowser.search_legal_proceedings(ico: "06853919")
      {:error, :not_implemented}
  """
  @spec search_legal_proceedings(keyword()) :: {:error, :not_implemented}
  def search_legal_proceedings(opts) when is_list(opts) do
    InfoSoudCz.search_proceedings(nil, opts)
  end

  @doc """
  Search property cadastre (ČÚZK).

  Returns all properties owned by person or company.

  ## Options

  - `:ico` - Company IČO
  - `:person_name` - Person full name
  - `:dob` - Person date of birth
  - `:include_history` - Include historical ownership (default: false)
  """
  @spec search_properties(keyword()) ::
          {:ok, list(map())} | {:error, term()}
  @spec search_properties(term()) :: term()
  def search_properties(opts) do
    BrowserPool.execute(fn session ->
      CUZK.search_properties(session, opts)
    end)
  end

  @doc """
  Search Trade Register (RŽP).

  Returns trade licenses and živnostenské oprávnění.

  ## Options

  - `:ico` - Company IČO
  - `:include_inactive` - Include terminated licenses (default: false)
  """
  @spec search_trade_register(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec search_trade_register(term(), term()) :: term()
  def search_trade_register(ico, opts \\ []) do
    BrowserPool.execute(fn session ->
      RZP.search_by_ico(session, ico, opts)
    end)
  end

  @doc """
  Download financial statements from Sbírka listin (Justice.cz).

  Returns PDF files and extracted financial data.

  ## Options

  - `:years` - Number of years to download (default: 3)
  - `:extract_dir` - Directory for downloaded PDFs
  """
  @spec download_financial_statements(String.t(), keyword()) ::
          {:ok, list(map())} | {:error, term()}
  @spec download_financial_statements(term(), term()) :: term()
  def download_financial_statements(ico, opts \\ []) do
    BrowserPool.execute(fn session ->
      JusticeCz.download_financial_statements(session, ico, opts)
    end)
  end

  @doc """
  Get browser pool statistics.

  Returns current pool size, active sessions, and performance metrics.
  """
  @spec pool_stats() :: map()
  def pool_stats do
    BrowserPool.stats()
  end

  @doc """
  Warm up the browser pool.

  Pre-initializes all browser instances for faster first requests.
  """
  @spec warmup() :: :ok
  def warmup do
    BrowserPool.warmup()
  end
end
