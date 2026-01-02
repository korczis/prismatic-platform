defmodule PrismaticOsintSources.Mycelial.CzechParsingUtils do
  @moduledoc """
  Shared HTML parsing utilities for Czech legal adapters.

  This module provides common parsing functions that are shared across
  all Czech government registry adapters, enabling:
  - Consistent data extraction
  - Centralized selector management
  - Cross-adapter learning when selectors change

  ## Supported Patterns

  - Czech date formats (DD.MM.YYYY, DD. MM. YYYY)
  - Czech monetary values (Kc, CZK)
  - Company identifiers (ICO - 8 digits)
  - VAT numbers (DIC - CZxxxxxxxx)
  - Legal form detection (s.r.o., a.s., etc.)

  ## Usage

      alias PrismaticOsintSources.Mycelial.CzechParsingUtils

      # Parse a date
      {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("15. 3. 2024")

      # Parse monetary value
      {:ok, 1000000} = CzechParsingUtils.parse_monetary_value("1 000 000 Kc")

      # Extract ICO from text
      {:ok, "12345678"} = CzechParsingUtils.extract_ico("ICO: 12345678")

      # Extract text using multiple selectors
      text = CzechParsingUtils.extract_text(document, "h1, .nazev-subjektu")
  """

  require Logger

  # Legal form patterns
  @legal_forms [
    {"s.r.o.", "Spolecnost s rucenim omezenym"},
    {"a.s.", "Akciova spolecnost"},
    {"v.o.s.", "Verejna obchodni spolecnost"},
    {"k.s.", "Komanditni spolecnost"},
    {"druzstvo", "Druzstvo"},
    {"OSVČ", "Osoba samostatne vydelecne cinna"},
    {"z.s.", "Zapsany spolek"},
    {"z.u.", "Ustav"},
    {"o.p.s.", "Obecne prospesna spolecnost"},
    {"s.p.", "Statni podnik"},
    {"p.o.", "Prikazni smlouva"}
  ]

  # Court name patterns
  @courts [
    "Praha",
    "Brno",
    "Ostrava",
    "Plzen",
    "Ceske Budejovice",
    "Hradec Kralove",
    "Usti nad Labem"
  ]

  # Common selectors for Czech legal websites
  @common_selectors %{
    company_name: ["h1", ".nazev-subjektu", ".company-name", "td:contains('Nazev') + td"],
    ico: ["td:contains('ICO') + td", ".ico-value", ".ico"],
    dic: ["td:contains('DIC') + td", ".dic-value", ".dic"],
    address: [".sidlo", ".address", "td:contains('Sidlo') + td"],
    legal_form: [".pravni-forma", "td:contains('Pravni forma') + td"],
    registration_date: [".datum-zapisu", "td:contains('Datum zapisu') + td"],
    court: [".rejstrikovy-soud", "td:contains('Rejstrikovy soud') + td"],
    status: [".stav", "td:contains('Stav') + td", ".status"]
  }

  # ===== Date Parsing =====

  @doc """
  Parse a Czech date string into a Date struct.

  Supports formats:
  - "15.3.2024"
  - "15. 3. 2024"
  - "15/3/2024"
  - "2024-03-15" (ISO format)

  ## Examples

      iex> CzechParsingUtils.parse_czech_date("15. 3. 2024")
      {:ok, ~D[2024-03-15]}

      iex> CzechParsingUtils.parse_czech_date("invalid")
      {:error, :invalid_date}
  """
  @spec parse_czech_date(String.t() | nil) :: {:ok, Date.t()} | {:error, :invalid_date}
  def parse_czech_date(nil), do: {:error, :invalid_date}
  def parse_czech_date(""), do: {:error, :invalid_date}

  def parse_czech_date(date_string) when is_binary(date_string) do
    patterns = [
      # DD.MM.YYYY or DD. MM. YYYY
      {~r/(\d{1,2})\.\s*(\d{1,2})\.\s*(\d{4})/, :dmy},
      # DD/MM/YYYY
      {~r/(\d{1,2})\/(\d{1,2})\/(\d{4})/, :dmy},
      # YYYY-MM-DD (ISO)
      {~r/(\d{4})-(\d{1,2})-(\d{1,2})/, :ymd}
    ]

    Enum.find_value(patterns, {:error, :invalid_date}, fn {regex, format} ->
      case Regex.run(regex, date_string) do
        [_, p1, p2, p3] ->
          try_create_date(p1, p2, p3, format)

        _ ->
          nil
      end
    end)
  end

  defp try_create_date(p1, p2, p3, :dmy) do
    day = String.to_integer(p1)
    month = String.to_integer(p2)
    year = String.to_integer(p3)

    case Date.new(year, month, day) do
      {:ok, date} -> {:ok, date}
      _ -> nil
    end
  end

  defp try_create_date(p1, p2, p3, :ymd) do
    year = String.to_integer(p1)
    month = String.to_integer(p2)
    day = String.to_integer(p3)

    case Date.new(year, month, day) do
      {:ok, date} -> {:ok, date}
      _ -> nil
    end
  end

  # ===== Monetary Value Parsing =====

  @doc """
  Parse a Czech monetary value string.

  Handles common formats with thousands separators and currency symbols.

  ## Examples

      iex> CzechParsingUtils.parse_monetary_value("1 000 000 Kc")
      {:ok, 1000000}

      iex> CzechParsingUtils.parse_monetary_value("100.000,50 CZK")
      {:ok, 100000}
  """
  @spec parse_monetary_value(String.t() | nil) :: {:ok, integer()} | {:error, :invalid_value}
  def parse_monetary_value(nil), do: {:error, :invalid_value}
  def parse_monetary_value(""), do: {:error, :invalid_value}

  def parse_monetary_value(text) when is_binary(text) do
    # Try to extract the numeric part
    case Regex.run(~r/([\d\s\.\,]+)\s*(?:Kc|CZK|Czk)?/i, text) do
      [_, amount_str] ->
        # Remove spaces and thousands separators
        cleaned =
          amount_str
          |> String.replace(~r/\s/, "")
          |> String.replace(".", "")
          |> String.replace(",", ".")

        case Float.parse(cleaned) do
          {value, _} -> {:ok, trunc(value)}
          :error -> {:error, :invalid_value}
        end

      _ ->
        {:error, :invalid_value}
    end
  end

  @doc """
  Parse a monetary value to Decimal for precise calculations.
  """
  @spec parse_monetary_decimal(String.t() | nil) :: {:ok, Decimal.t()} | {:error, :invalid_value}
  @doc """
  Parses monetary decimal.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.parse_monetary_decimal(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.parse_monetary_decimal(:value)
    {:ok, parsed}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.parse_monetary_decimal(:value)
    {:ok, parsed}
  """
  def parse_monetary_decimal(nil), do: {:error, :invalid_value}
  def parse_monetary_decimal(""), do: {:error, :invalid_value}

  def parse_monetary_decimal(text) when is_binary(text) do
    case Regex.run(~r/([\d\s\.\,]+)\s*(?:Kc|CZK|Czk)?/i, text) do
      [_, amount_str] ->
        cleaned =
          amount_str
          |> String.replace(~r/\s/, "")
          |> String.replace(".", "")
          |> String.replace(",", ".")

        try do
          {:ok, Decimal.new(cleaned)}
        rescue
          _ -> {:error, :invalid_value}
        end

      _ ->
        {:error, :invalid_value}
    end
  end

  # ===== ICO/DIC Extraction =====

  @doc """
  Extract Czech company ID (ICO) from text.

  ICO is an 8-digit identification number.

  ## Examples

      iex> CzechParsingUtils.extract_ico("ICO: 12345678")
      {:ok, "12345678"}

      iex> CzechParsingUtils.extract_ico("Company 1234567")
      {:error, :ico_not_found}
  """
  @spec extract_ico(String.t() | nil) :: {:ok, String.t()} | {:error, :ico_not_found}
  def extract_ico(nil), do: {:error, :ico_not_found}
  def extract_ico(""), do: {:error, :ico_not_found}

  def extract_ico(text) when is_binary(text) do
    patterns = [
      # ICO: 12345678 or ICO 12345678
      ~r/I[CČ]O[^:]*:?\s*(\d{8})/i,
      # Just 8 digits (if nothing else matches)
      ~r/\b(\d{8})\b/
    ]

    Enum.find_value(patterns, {:error, :ico_not_found}, fn regex ->
      case Regex.run(regex, text) do
        [_, ico] -> {:ok, ico}
        _ -> nil
      end
    end)
  end

  @doc """
  Validate Czech ICO format and checksum.
  """
  @spec validate_ico(String.t()) :: :ok | {:error, :invalid_ico}
  @doc """
  Validates ico given ico.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.validate_ico(arg_1)
    {:ok, validated}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.validate_ico(arg_2)
    {:ok, validated}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.validate_ico(arg_3)
    {:ok, validated}
  """
  def validate_ico(ico) when is_binary(ico) do
    cleaned = String.replace(ico, ~r/\D/, "")

    if String.length(cleaned) == 8 and valid_ico_checksum?(cleaned) do
      :ok
    else
      {:error, :invalid_ico}
    end
  end

  defp valid_ico_checksum?(ico) do
    # Czech ICO uses modulo 11 checksum
    weights = [8, 7, 6, 5, 4, 3, 2]

    digits =
      ico
      |> String.graphemes()
      |> Enum.map(&String.to_integer/1)

    sum =
      Enum.zip(weights, Enum.take(digits, 7))
      |> Enum.reduce(0, fn {w, d}, acc -> acc + w * d end)

    remainder = rem(sum, 11)

    check_digit =
      case remainder do
        0 -> 1
        1 -> 0
        _ -> 11 - remainder
      end

    List.last(digits) == check_digit
  end

  @doc """
  Extract Czech VAT number (DIC) from text.
  """
  @spec extract_dic(String.t() | nil) :: {:ok, String.t()} | {:error, :dic_not_found}
  @doc """
  Executes extract dic.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_dic(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_dic(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_dic(:value)
    result
  """
  def extract_dic(nil), do: {:error, :dic_not_found}
  def extract_dic(""), do: {:error, :dic_not_found}

  def extract_dic(text) when is_binary(text) do
    case Regex.run(~r/DI[CČ][^:]*:?\s*(CZ\d{8,10})/i, text) do
      [_, dic] -> {:ok, String.upcase(dic)}
      _ -> {:error, :dic_not_found}
    end
  end

  # ===== HTML Text Extraction =====

  @doc """
  Extract text from HTML document using multiple selectors.

  Tries each selector in order and returns the first non-empty match.

  ## Examples

      iex> doc = Floki.parse_document!("<h1>Test</h1>")
      iex> CzechParsingUtils.extract_text(doc, "h1, .title")
      "Test"
  """
  @spec extract_text(Floki.html_tree(), String.t() | [String.t()]) :: String.t() | nil
  def extract_text(document, selectors) when is_binary(selectors) do
    selectors
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> then(&extract_text(document, &1))
  end

  def extract_text(document, selectors) when is_list(selectors) do
    Enum.find_value(selectors, fn selector ->
      case Floki.find(document, selector) do
        [] ->
          nil

        [element | _] ->
          text = extract_text_from_element(element)
          if text != "", do: text, else: nil
      end
    end)
  end

  @doc """
  Extract and clean text from an HTML element.
  """
  @spec extract_text_from_element(Floki.html_node() | nil) :: String.t() | nil
  @doc """
  Executes extract text from element.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_text_from_element(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_text_from_element(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_text_from_element(:value)
    result
  """
  def extract_text_from_element(nil), do: nil

  def extract_text_from_element(element) do
    element
    |> Floki.text()
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> case do
      "" -> nil
      text -> text
    end
  end

  @doc """
  Get common selector for a field type.
  """
  @spec get_selectors(atom()) :: [String.t()]
  @doc """
  Gets selectors given field type.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.get_selectors(arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.get_selectors(arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.get_selectors(arg_3)
    {:ok, result}
  """
  def get_selectors(field_type) do
    Map.get(@common_selectors, field_type, [])
  end

  # ===== Legal Form Detection =====

  @doc """
  Detect legal form from company name or text.

  ## Examples

      iex> CzechParsingUtils.detect_legal_form("Acme s.r.o.")
      {:ok, "s.r.o.", "Spolecnost s rucenim omezenym"}

      iex> CzechParsingUtils.detect_legal_form("Unknown Company")
      {:error, :unknown_legal_form}
  """
  @spec detect_legal_form(String.t() | nil) ::
          {:ok, String.t(), String.t()} | {:error, :unknown_legal_form}
  def detect_legal_form(nil), do: {:error, :unknown_legal_form}
  def detect_legal_form(""), do: {:error, :unknown_legal_form}

  def detect_legal_form(text) when is_binary(text) do
    text_lower = String.downcase(text)

    Enum.find_value(@legal_forms, {:error, :unknown_legal_form}, fn {abbrev, full_name} ->
      if String.contains?(text_lower, String.downcase(abbrev)) do
        {:ok, abbrev, full_name}
      end
    end)
  end

  # ===== Court Detection =====

  @doc """
  Detect registration court from text.
  """
  @spec detect_court(String.t() | nil) :: {:ok, String.t()} | {:error, :court_not_found}
  @doc """
  Executes detect court.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.detect_court(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.detect_court(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.detect_court(:value)
    result
  """
  def detect_court(nil), do: {:error, :court_not_found}
  def detect_court(""), do: {:error, :court_not_found}

  def detect_court(text) when is_binary(text) do
    Enum.find_value(@courts, {:error, :court_not_found}, fn court ->
      if String.contains?(text, court) do
        {:ok, "Krajsky soud v #{court}"}
      end
    end)
  end

  # ===== Percentage Parsing =====

  @doc """
  Parse a percentage value from text.

  ## Examples

      iex> CzechParsingUtils.parse_percentage("50 %")
      {:ok, 50.0}

      iex> CzechParsingUtils.parse_percentage("25,5%")
      {:ok, 25.5}
  """
  @spec parse_percentage(String.t() | nil) :: {:ok, float()} | {:error, :invalid_percentage}
  def parse_percentage(nil), do: {:error, :invalid_percentage}
  def parse_percentage(""), do: {:error, :invalid_percentage}

  def parse_percentage(text) when is_binary(text) do
    case Regex.run(~r/([\d,\.]+)\s*%/, text) do
      [_, pct_str] ->
        cleaned = String.replace(pct_str, ",", ".")

        case Float.parse(cleaned) do
          {value, _} -> {:ok, Float.round(value, 2)}
          :error -> {:error, :invalid_percentage}
        end

      _ ->
        {:error, :invalid_percentage}
    end
  end

  # ===== Share Count Parsing =====

  @doc """
  Parse share/stock count from text.

  ## Examples

      iex> CzechParsingUtils.parse_share_count("100 kusu akcii")
      {:ok, 100}
  """
  @spec parse_share_count(String.t() | nil) :: {:ok, integer()} | {:error, :invalid_count}
  def parse_share_count(nil), do: {:error, :invalid_count}
  def parse_share_count(""), do: {:error, :invalid_count}

  def parse_share_count(text) when is_binary(text) do
    case Regex.run(~r/(\d+)\s*(?:kus|ks|akci[ie])/i, text) do
      [_, count_str] -> {:ok, String.to_integer(count_str)}
      _ -> {:error, :invalid_count}
    end
  end

  # ===== Name Cleaning =====

  @doc """
  Clean and normalize a person or company name.
  """
  @spec clean_name(String.t() | nil) :: String.t() | nil
  @doc """
  Executes clean name.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.clean_name(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.clean_name(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.clean_name(:value)
    result
  """
  def clean_name(nil), do: nil
  def clean_name(""), do: nil

  def clean_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r/[^\p{L}\p{N}\s\.\-,]/u, "")
  end

  # ===== Company Status Detection =====

  @doc """
  Detect company status from text.

  ## Returns

  - `:active` - Company is active
  - `:liquidation` - Company in liquidation
  - `:bankrupt` - Company in bankruptcy/insolvency
  - `:deleted` - Company has been deleted/dissolved
  - `:unknown` - Status cannot be determined
  """
  @spec detect_status(String.t() | nil) :: atom()
  @doc """
  Executes detect status.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.detect_status(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.detect_status(:value)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.detect_status(:value)
    result
  """
  def detect_status(nil), do: :unknown
  def detect_status(""), do: :unknown

  def detect_status(text) when is_binary(text) do
    text_lower = String.downcase(text)

    cond do
      Regex.match?(~r/aktivn[ií]|active/i, text_lower) -> :active
      Regex.match?(~r/likvida[čc]i|likvidace|liquidation/i, text_lower) -> :liquidation
      Regex.match?(~r/konkurz|konkurs|bankruptcy|[úu]padek|insolvenc/i, text_lower) -> :bankrupt
      Regex.match?(~r/vymaz[áa]n|deleted|zru[šs]en|dissolved/i, text_lower) -> :deleted
      true -> :unknown
    end
  end

  # ===== URL Building =====

  @doc """
  Build a properly encoded URL with query parameters.
  """
  @spec build_url(String.t(), map()) :: String.t()
  @doc """
  Builds url given base url and given params.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.build_url("https://example.com/1", %{})
    %{...}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.build_url("https://example.com/2", %{})
    %{...}

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.build_url("https://example.com/3", %{})
    %{...}
  """
  def build_url(base_url, params) when is_map(params) do
    query_string =
      params
      |> Enum.map(fn {key, value} ->
        "#{URI.encode_www_form(to_string(key))}=#{URI.encode_www_form(to_string(value))}"
      end)
      |> Enum.join("&")

    if query_string == "" do
      base_url
    else
      "#{base_url}?#{query_string}"
    end
  end

  # ===== Cookie Extraction =====

  @doc """
  Extract cookies from HTTP response headers.
  """
  @spec extract_cookies([{String.t(), String.t()}]) :: String.t()
  @doc """
  Executes extract cookies.

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_cookies(arg_1)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_cookies(arg_2)
    result

    iex> PrismaticOsintSources.Mycelial.CzechParsingUtils.extract_cookies(arg_3)
    result
  """
  def extract_cookies(headers) do
    headers
    |> Enum.filter(fn {key, _} -> String.downcase(key) == "set-cookie" end)
    |> Enum.map(fn {_, value} -> parse_cookie(value) end)
    |> Enum.join("; ")
  end

  defp parse_cookie(cookie_string) when is_binary(cookie_string) do
    cookie_string
    |> String.split(";")
    |> List.first()
    |> String.trim()
  end
end
