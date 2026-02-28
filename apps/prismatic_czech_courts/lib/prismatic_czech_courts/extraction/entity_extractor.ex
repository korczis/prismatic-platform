defmodule PrismaticCzechCourts.Extraction.EntityExtractor do
  @moduledoc """
  Entity extraction from Czech legal documents.

  Extracts:
  - Names (persons with titles like Mgr., JUDr., Ing., etc.)
  - Companies (with s.r.o., a.s., z.s., etc.)
  - IČO (8-digit company identification numbers)
  - Addresses (Czech format with PSČ)
  - Case numbers (court case identifiers)
  - Dates (Czech date format DD.MM.YYYY)

  ## Examples

      iex> EntityExtractor.extract("Mgr. Jan Novák, advokát, IČO: 12345678")
      %{
        names: [%{name: "Jan Novák", title: "Mgr.", role: "advokát"}],
        companies: [],
        icos: ["12345678"],
        addresses: [],
        case_numbers: []
      }
  """

  require Logger

  # Czech academic and professional titles
  @titles ~w(Mgr. JUDr. MUDr. Ing. Bc. PhDr. RNDr. MVDr. PaedDr. ThDr. Doc. Prof. Ph.D. CSc. DrSc.)

  # Company type suffixes
  @company_suffixes ~w(s.r.o. a.s. z.s. o.p.s. k.s. v.o.s. družstvo z.ú. s.p. spol.)

  # Czech legal roles
  @legal_roles ~w(advokát advokátka soudce soudkyně předseda předsedkyně žalobce žalobkyně žalovaný žalovaná zapisovatel zapisovatelka jednatelka jednatel)

  @doc """
  Extracts all entities from text.

  Returns a map with:
  - `:names` - List of person names with titles and roles
  - `:companies` - List of company names with types
  - `:icos` - List of IČO numbers
  - `:addresses` - List of addresses
  - `:case_numbers` - List of court case numbers
  - `:dates` - List of dates found
  """
  @spec extract(binary()) :: map()
  def extract(text) when is_binary(text) do
    %{
      names: extract_names(text),
      companies: extract_companies(text),
      icos: extract_icos(text),
      addresses: extract_addresses(text),
      case_numbers: extract_case_numbers(text),
      dates: extract_dates(text)
    }
  end

  @doc """
  Extracts person names with titles from text.

  Matches patterns like:
  - "Mgr. Jan Novák"
  - "JUDr. Marie Svobodová, Ph.D."
  - "Ing. Petr Černý, advokát"
  """
  @spec extract_names(binary()) :: list(map())
  def extract_names(text) do
    # Pattern for Czech names with titles
    # Title + First name (capitalized) + Last name (capitalized)
    title_pattern = @titles |> Enum.map(&Regex.escape/1) |> Enum.join("|")

    # Match: Title FirstName LastName [, additional_title] [, role]
    regex =
      ~r/(#{title_pattern})\s+([A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+)\s+([A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+)(?:,?\s+(Ph\.D\.|CSc\.|DrSc\.))?(?:,?\s+(#{Enum.join(@legal_roles, "|")}))?/u

    Regex.scan(regex, text)
    |> Enum.map(fn match ->
      [_, title, first_name, last_name | rest] = match

      additional_title = Enum.at(rest, 0)
      role = Enum.at(rest, 1)

      %{
        name: "#{first_name} #{last_name}",
        full_name: build_full_name(title, first_name, last_name, additional_title),
        title: title,
        additional_title: additional_title,
        role: role,
        raw: Enum.at(match, 0)
      }
    end)
    |> Enum.uniq_by(fn m -> m.name end)
  end

  @doc """
  Extracts company names from text.

  Matches patterns like:
  - "ACME s.r.o."
  - "Česká spořitelna, a.s."
  - "Spolek přátel, z.s."
  """
  @spec extract_companies(binary()) :: list(map())
  def extract_companies(text) do
    # Pattern for company names ending with legal suffix
    suffix_pattern = @company_suffixes |> Enum.map(&Regex.escape/1) |> Enum.join("|")

    # Match company name + suffix (company name can have multiple words)
    regex = ~r/([A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][^\n,;]{2,50}?)\s*,?\s*(#{suffix_pattern})/u

    Regex.scan(regex, text)
    |> Enum.map(fn [raw, name, suffix] ->
      %{
        name: String.trim(name),
        full_name: "#{String.trim(name)} #{suffix}",
        type: normalize_company_type(suffix),
        raw: raw
      }
    end)
    |> Enum.uniq_by(fn c -> c.full_name end)
  end

  @doc """
  Extracts IČO (company identification numbers) from text.

  IČO is an 8-digit number, often preceded by "IČO:" or "IČ:".
  """
  @spec extract_icos(binary()) :: list(binary())
  def extract_icos(text) do
    # Pattern: IČO/IČ followed by 8 digits, or standalone 8-digit number in context
    regex = ~r/(?:IČO?:?\s*)?(\d{8})(?!\d)/

    Regex.scan(regex, text)
    |> Enum.map(fn [_, ico] -> ico end)
    |> Enum.filter(&valid_ico?/1)
    |> Enum.uniq()
  end

  @doc """
  Extracts addresses from text.

  Matches Czech address format:
  - Street + number, PSČ City
  - e.g., "Moravské náměstí 754/13, 602 00 Brno"
  """
  @spec extract_addresses(binary()) :: list(map())
  def extract_addresses(text) do
    # Pattern: Street name + number, PSČ (3 digits space 2 digits) + City
    regex =
      ~r/([A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž\s]+?)\s+(\d+(?:\/\d+)?),?\s*(\d{3}\s?\d{2})\s+([A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž\s\-]+)/u

    Regex.scan(regex, text)
    |> Enum.map(fn [raw, street, number, psc, city] ->
      %{
        street: String.trim(street),
        number: number,
        psc: String.replace(psc, " ", ""),
        city: String.trim(city),
        full_address: raw,
        raw: raw
      }
    end)
    |> Enum.uniq_by(fn a -> a.full_address end)
  end

  @doc """
  Extracts court case numbers from text.

  Matches patterns like:
  - "1 A 20/2025"
  - "25 Cdo 1234/2023"
  - "III. ÚS 123/24"
  """
  @spec extract_case_numbers(binary()) :: list(binary())
  def extract_case_numbers(text) do
    # Pattern for case numbers: number + letter code + number/year
    # Common codes: A, C, Cdo, Co, Az, Cm, T, To, Nt, VSPH, ICm, Nc, P, Exe, E
    regex = ~r/(\d+)\s+([A-Z][a-z]*(?:\s+[A-Z][a-z]*)?)\s+(\d+)\/(\d{2,4})(?:-\d+)?/

    Regex.scan(regex, text)
    |> Enum.map(fn [match | _] -> match end)
    |> Enum.uniq()
  end

  @doc """
  Extracts dates in Czech format from text.

  Matches DD.MM.YYYY format.
  """
  @spec extract_dates(binary()) :: list(map())
  def extract_dates(text) do
    regex = ~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/

    Regex.scan(regex, text)
    |> Enum.map(fn [raw, day, month, year] ->
      case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
        {:ok, date} ->
          %{date: date, raw: raw}

        {:error, _} ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq_by(fn d -> d.date end)
  end

  @doc """
  Extracts government/ministry entities from text.

  Matches patterns like:
  - "Ministerstvo zahraničních věcí"
  - "Česká správa sociálního zabezpečení"
  """
  @spec extract_government_entities(binary()) :: list(binary())
  def extract_government_entities(text) do
    patterns = [
      ~r/Ministerstvo\s+[a-záčďéěíňóřšťúůýž\s]+(?:ČR|České republiky)?/u,
      ~r/Česká\s+[a-záčďéěíňóřšťúůýž\s]+(?:správa|úřad|agentura)/u,
      ~r/Úřad\s+[a-záčďéěíňóřšťúůýž\s]+/u,
      ~r/Krajský\s+úřad\s+[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž\s]+/u
    ]

    patterns
    |> Enum.flat_map(fn pattern ->
      Regex.scan(pattern, text)
      |> Enum.map(fn [match] -> String.trim(match) end)
    end)
    |> Enum.uniq()
  end

  # Private functions

  defp build_full_name(title, first_name, last_name, nil) do
    "#{title} #{first_name} #{last_name}"
  end

  defp build_full_name(title, first_name, last_name, additional) do
    "#{title} #{first_name} #{last_name}, #{additional}"
  end

  defp normalize_company_type(suffix) do
    case String.downcase(suffix) do
      "s.r.o." -> "sro"
      "a.s." -> "as"
      "z.s." -> "zs"
      "o.p.s." -> "ops"
      "k.s." -> "ks"
      "v.o.s." -> "vos"
      "z.ú." -> "zu"
      "s.p." -> "sp"
      "spol." -> "sro"
      "družstvo" -> "druzstvo"
      other -> other
    end
  end

  defp valid_ico?(ico) when is_binary(ico) do
    # IČO validation using modulo 11 algorithm
    case Integer.parse(ico) do
      {num, ""} when num > 0 ->
        digits = ico |> String.graphemes() |> Enum.map(&String.to_integer/1)

        if length(digits) == 8 do
          weights = [8, 7, 6, 5, 4, 3, 2, 1]

          sum =
            Enum.zip(digits, weights)
            |> Enum.map(fn {d, w} -> d * w end)
            |> Enum.sum()

          rem(sum, 11) == 0
        else
          false
        end

      _ ->
        false
    end
  end

  defp valid_ico?(_), do: false
end
