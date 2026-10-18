defmodule PrismaticOsintSources.Adapters.Czech.RejstrikFirem do
  @moduledoc """
  Adapter for rejstrik-firem.kurzy.cz - Czech business registry aggregator.

  Provides cross-validation for company ownership and shareholder data.
  This is an independent commercial source that aggregates data from various
  Czech government registries, providing an additional verification layer.

  ## Features

  - Company lookup by ICO
  - Ownership/shareholder extraction
  - Executive information
  - Financial indicators
  - Cross-validation with official sources

  ## Usage

      # Get company information
      {:ok, company} = RejstrikFirem.get_company("28433203")

      # Get ownership structure
      {:ok, owners} = RejstrikFirem.get_ownership("28433203")
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-rejstrik-firem",
    name: "Czech Rejstřík Firem",
    description:
      "Alternative Czech business registry with company profiles and ownership structures",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Company Name or IČO",
        placeholder: "Company name or 28433203",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "business-registry", "company", "ownership", "rejstrik-firem"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Http.ContentEncoding

  require Logger

  @base_url "https://rejstrik-firem.kurzy.cz"
  @timeout 15_000
  @source_name "rejstrik_firem"

  @type company_info :: %{
          ico: String.t(),
          name: String.t(),
          legal_form: String.t() | nil,
          address: String.t() | nil,
          founded: Date.t() | nil,
          share_capital: integer() | nil,
          status: String.t() | nil
        }

  @type owner :: %{
          name: String.t(),
          ownership_percentage: float() | nil,
          role: String.t() | nil,
          since: Date.t() | nil,
          address: String.t() | nil
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Get company information by ICO.
  """
  @spec get_company(String.t()) :: {:ok, company_info()} | {:error, term()}
  def get_company(ico) when is_binary(ico) do
    Logger.info("Fetching company from rejstrik-firem.kurzy.cz: #{ico}")

    url = build_company_url(ico)

    case fetch_page(url) do
      {:ok, html} ->
        parse_company_info(html, ico)

      {:error, reason} ->
        Logger.warning("Failed to fetch from rejstrik-firem: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get ownership structure for a company by ICO.
  """
  @spec get_ownership(String.t()) :: {:ok, [owner()]} | {:error, term()}
  def get_ownership(ico) when is_binary(ico) do
    Logger.info("Fetching ownership from rejstrik-firem.kurzy.cz: #{ico}")

    case get_company(ico) do
      {:ok, _company} ->
        # The company page contains ownership info
        url = build_company_url(ico)

        case fetch_page(url) do
          {:ok, html} ->
            parse_ownership_info(html)

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get executives/statutory representatives for a company.
  """
  @spec get_executives(String.t()) :: {:ok, [owner()]} | {:error, term()}
  def get_executives(ico) when is_binary(ico) do
    Logger.info("Fetching executives from rejstrik-firem.kurzy.cz: #{ico}")

    url = build_company_url(ico)

    case fetch_page(url) do
      {:ok, html} ->
        parse_executives_info(html)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_company_url(ico) do
    # Format: https://rejstrik-firem.kurzy.cz/28433203/cs-com-sys-sro/
    # The URL includes both ICO and company slug, but ICO alone redirects
    "#{@base_url}/#{ico}/"
  end

  defp fetch_page(url) do
    headers = [
      {"User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"},
      {"Accept", "text/html,application/xhtml+xml"},
      {"Accept-Language", "cs-CZ,cs;q=0.9,en;q=0.8"},
      {"Accept-Encoding", "gzip"},
      {"Cache-Control", "no-cache"}
    ]

    options = [
      headers: headers,
      # Req >= 0.6.1 no longer decompresses unless asked; this request advertises gzip itself.
      compressed: true,
      max_redirects: 3,
      receive_timeout: @timeout
    ]

    with_circuit_breaker(
      fn ->
        case Req.get(url, options) do
          {:ok, %Req.Response{status: 200} = response} ->
            # parse_company_info/2 turns a still-compressed body into a company
            # with every field nil; refuse it here instead (#2095)
            with {:ok, %Req.Response{body: body}} <- ContentEncoding.ensure_decoded(response) do
              {:ok, body}
            end

          {:ok, %Req.Response{status: status}} ->
            {:error, {:http_error, status}}

          {:error, reason} ->
            {:error, reason}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("fetch_page: #{Exception.message(e)}")
      {:error, {:fetch_error, e}}
  end

  defp parse_company_info(html, ico) do
    doc = Floki.parse_document!(html)

    # Extract company name from title or h1
    name = extract_company_name(doc)

    # Extract basic info from the structured data
    info = %{
      ico: ico,
      name: name,
      legal_form: extract_legal_form(doc),
      address: extract_address(doc),
      founded: extract_founded_date(doc),
      share_capital: extract_share_capital(doc),
      status: extract_status(doc)
    }

    {:ok, info}
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("parse_company_info: #{Exception.message(e)}")
      {:error, {:parse_error, e}}
  end

  defp parse_ownership_info(html) do
    doc = Floki.parse_document!(html)

    # Look for ownership section - typically contains "Společníci" or "Akcionáři"
    ownership_section = find_ownership_section(doc)

    if ownership_section do
      owners = extract_owners_from_section(ownership_section)
      {:ok, owners}
    else
      # No ownership section found
      {:ok, []}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("parse_ownership_info: #{Exception.message(e)}")
      {:error, {:parse_error, e}}
  end

  defp parse_executives_info(html) do
    doc = Floki.parse_document!(html)

    # Look for executives section - typically "Statutární orgán" or "Jednatelé"
    executives_section = find_executives_section(doc)

    if executives_section do
      executives = extract_executives_from_section(executives_section)
      {:ok, executives}
    else
      {:ok, []}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.error("parse_executives_info: #{Exception.message(e)}")
      {:error, {:parse_error, e}}
  end

  defp extract_company_name(doc) do
    # Try h1 first
    case Floki.find(doc, "h1") do
      [h1 | _] ->
        Floki.text(h1)
        |> String.trim()
        |> clean_company_name()

      _ ->
        # Fallback to title
        case Floki.find(doc, "title") do
          [title | _] ->
            Floki.text(title)
            |> String.split(" - ")
            |> List.first()
            |> String.trim()

          _ ->
            nil
        end
    end
  end

  defp clean_company_name(name) do
    name
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp extract_legal_form(doc) do
    # Look for patterns like "s.r.o.", "a.s.", etc.
    text = Floki.text(doc)

    cond do
      String.contains?(text, "s.r.o") or String.contains?(text, "s. r. o") ->
        "s.r.o."

      String.contains?(text, "a.s") or String.contains?(text, "a. s") ->
        "a.s."

      String.contains?(text, "v.o.s") ->
        "v.o.s."

      String.contains?(text, "k.s") ->
        "k.s."

      true ->
        nil
    end
  end

  defp extract_address(doc) do
    # Look for address patterns in the content
    # Typically follows "Sídlo:" or similar
    case Floki.find(doc, "td:fl-contains('Sídlo') ~ td") do
      [td | _] ->
        Floki.text(td)
        |> String.trim()

      _ ->
        # Try alternative patterns
        text = Floki.text(doc)

        case Regex.run(~r/Sídlo:\s*([^,\n]+(?:,\s*[^,\n]+){0,3})/, text) do
          [_, address] -> String.trim(address)
          _ -> nil
        end
    end
  end

  defp extract_founded_date(doc) do
    # Look for foundation date
    text = Floki.text(doc)

    case Regex.run(~r/(?:Datum vzniku|Založeno|Vznik):\s*(\d{1,2}\.\s*\d{1,2}\.\s*\d{4})/, text) do
      [_, date_str] ->
        parse_czech_date(date_str)

      _ ->
        nil
    end
  end

  defp extract_share_capital(doc) do
    # Look for share capital
    text = Floki.text(doc)

    case Regex.run(~r/Základní kapitál:\s*([\d\s]+)/, text) do
      [_, capital_str] ->
        capital_str
        |> String.replace(~r/\s/, "")
        |> String.to_integer()

      _ ->
        nil
    end
  end

  defp extract_status(doc) do
    # Look for company status
    text = Floki.text(doc)

    cond do
      String.contains?(text, "v likvidaci") ->
        "v likvidaci"

      String.contains?(text, "vymazáno") ->
        "vymazáno"

      String.contains?(text, "AKTIVNÍ") or String.contains?(text, "aktivní") ->
        "aktivní"

      true ->
        nil
    end
  end

  defp find_ownership_section(doc) do
    # Look for section containing ownership information
    # Try multiple selectors
    selectors = [
      "h2:fl-contains('Společníci')",
      "h3:fl-contains('Společníci')",
      "h2:fl-contains('Akcionáři')",
      "h3:fl-contains('Akcionáři')",
      "td:fl-contains('Společník')"
    ]

    Enum.find_value(selectors, fn selector ->
      case Floki.find(doc, selector) do
        [] ->
          nil

        [element | _] ->
          # Get parent or sibling that contains the full section
          find_section_container(doc, element)
      end
    end)
  end

  defp find_executives_section(doc) do
    # Look for executives/statutory section
    selectors = [
      "h2:fl-contains('Statutární orgán')",
      "h3:fl-contains('Statutární orgán')",
      "h2:fl-contains('Jednatel')",
      "td:fl-contains('Jednatel')"
    ]

    Enum.find_value(selectors, fn selector ->
      case Floki.find(doc, selector) do
        [] ->
          nil

        [element | _] ->
          find_section_container(doc, element)
      end
    end)
  end

  defp find_section_container(_doc, element) do
    # Try to find the containing table or div
    # This is a simplified approach - in practice would need more sophisticated logic
    element
  end

  defp extract_owners_from_section(section) do
    # Extract ownership entries from section
    # This would need to be adapted based on actual HTML structure
    text = Floki.text(section)

    # Simple pattern matching for ownership percentages
    Regex.scan(~r/([^,\n]+?)\s*[–-]\s*(\d+)\s*%/, text)
    |> Enum.map(fn [_, name, percentage] ->
      %{
        name: String.trim(name),
        ownership_percentage: String.to_integer(percentage),
        role: "společník",
        since: nil,
        address: nil
      }
    end)
  end

  defp extract_executives_from_section(section) do
    text = Floki.text(section)

    # Extract executive names
    # Pattern would need adjustment based on actual structure
    Regex.scan(~r/(?:Jednatel|Předseda|Člen).*?:\s*([^\n,]+)/, text)
    |> Enum.map(fn [_, name] ->
      %{
        name: String.trim(name),
        ownership_percentage: nil,
        role: "jednatel",
        since: nil,
        address: nil
      }
    end)
  end

  defp parse_czech_date(date_str) do
    # Parse Czech date format: "DD. MM. YYYY"
    case Regex.run(~r/(\d{1,2})\.\s*(\d{1,2})\.\s*(\d{4})/, date_str) do
      [_, day, month, year] ->
        Date.new(
          String.to_integer(year),
          String.to_integer(month),
          String.to_integer(day)
        )
        |> case do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        nil
    end
  end

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @doc """
  Search for companies by query (ICO or name).
  """
  @impl Source
  @spec search(Ecto.Query.t(), list()) :: term()
  def search(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    case get_company(query) do
      {:ok, company} ->
        result = %{
          id: company.ico,
          title: company.name,
          source: @source_name,
          url: build_company_url(company.ico),
          snippet:
            "Legal form: #{company.legal_form || "N/A"}, Status: #{company.status || "N/A"}",
          metadata: company
        }

        {:ok, [result] |> Enum.take(limit)}

      {:error, _reason} ->
        {:ok, []}
    end
  end

  @doc """
  Get detailed information for a specific company by ICO.
  """
  @impl Source
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  def get_details(source_id, _opts \\ []) do
    case get_company(source_id) do
      {:ok, company} ->
        {:ok,
         %{
           id: company.ico,
           source: @source_name,
           data: company,
           retrieved_at: DateTime.utc_now()
         }}

      error ->
        error
    end
  end

  @doc """
  Check if the rejstrik-firem.kurzy.cz service is available.
  """
  @impl Source
  def health_check do
    headers = [
      {"User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"},
      {"Accept", "text/html"}
    ]

    with_circuit_breaker(
      fn ->
        case Req.get(@base_url, headers: headers, receive_timeout: 5_000, max_redirects: 3) do
          {:ok, %Req.Response{status: status}} when status in [200, 301, 302] ->
            :ok

          {:ok, %Req.Response{status: status}} ->
            {:error, {:http_status, status}}

          {:error, reason} ->
            {:error, reason}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("health_check: #{Exception.message(e)}")
      {:error, {:health_check_error, e}}
  end

  @doc """
  Get rate limit information for this source.
  """
  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 100,
      remaining: 100,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end
end
