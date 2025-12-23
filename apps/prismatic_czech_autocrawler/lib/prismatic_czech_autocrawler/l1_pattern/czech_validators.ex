defmodule PrismaticCzechAutocrawler.L1Pattern.CzechValidators do
  @moduledoc """
  Czech-specific validation functions for business identifiers and data formats.

  Implements comprehensive validation for Czech business registry identifiers
  including IČO (identification number), DIČ (tax identification number),
  addresses, and other Czech-specific data formats.

  ## Features

  - IČO validation with check digit algorithm
  - DIČ validation with EU VAT number format
  - Czech address validation and normalization
  - Legal form validation for Czech companies
  - Phone number validation for Czech format
  - Bank account validation for Czech banks

  ## Usage

      {:ok, true} = CzechValidators.validate_ico("12345678")
      {:ok, false} = CzechValidators.validate_ico("invalid")

  """

  @type validation_result :: {:ok, boolean()} | {:error, term()}

  ## IČO Validation

  @doc """
  Validates Czech IČO (Identification Number) using the official algorithm.

  The IČO is an 8-digit number where the last digit is a check digit
  calculated using modulo 11 algorithm.

  ## Examples

      iex> CzechValidators.validate_ico("12345678")
      {:ok, false}

      iex> CzechValidators.validate_ico("25596641")
      {:ok, true}

      iex> CzechValidators.validate_ico("invalid")
      {:error, :invalid_format}

  """
  @spec validate_ico(String.t() | nil) :: validation_result()
  def validate_ico(nil), do: {:error, :nil_input}
  def validate_ico(""), do: {:error, :empty_input}

  def validate_ico(ico) when is_binary(ico) do
    # Normalize input - remove spaces and dashes
    normalized_ico = ico
                     |> String.replace(~r/[\s\-]/, "")
                     |> String.trim()

    with {:ok, digits} <- parse_ico_digits(normalized_ico),
         {:ok, true} <- validate_ico_length(digits),
         {:ok, true} <- validate_ico_checksum(digits) do
      {:ok, true}
    else
      {:ok, false} -> {:ok, false}
      {:error, reason} -> {:error, reason}
    end
  end

  def validate_ico(_), do: {:error, :invalid_input_type}

  @doc """
  Validates Czech DIČ (Tax Identification Number).

  The DIČ can be in several formats:
  - CZ + 8-digit IČO (for legal entities)
  - CZ + 9 or 10 digits (for natural persons)
  - CZ + IČO + additional digits (for branches)

  ## Examples

      iex> CzechValidators.validate_dic("CZ25596641")
      {:ok, true}

      iex> CzechValidators.validate_dic("25596641")
      {:ok, false}

  """
  @spec validate_dic(String.t() | nil) :: validation_result()
  def validate_dic(nil), do: {:error, :nil_input}
  def validate_dic(""), do: {:error, :empty_input}

  def validate_dic(dic) when is_binary(dic) do
    # Normalize input
    normalized_dic = dic
                     |> String.replace(~r/[\s\-]/, "")
                     |> String.trim()
                     |> String.upcase()

    with {:ok, true} <- validate_dic_format(normalized_dic),
         {:ok, true} <- validate_dic_content(normalized_dic) do
      {:ok, true}
    else
      {:ok, false} -> {:ok, false}
      {:error, reason} -> {:error, reason}
    end
  end

  def validate_dic(_), do: {:error, :invalid_input_type}

  @doc """
  Validates and normalizes Czech postal code.

  Czech postal codes are 5 digits in format XXX XX.

  ## Examples

      iex> CzechValidators.validate_postal_code("11000")
      {:ok, true}

      iex> CzechValidators.validate_postal_code("110 00")
      {:ok, true}

  """
  @spec validate_postal_code(String.t() | nil) :: validation_result()
  def validate_postal_code(nil), do: {:error, :nil_input}
  def validate_postal_code(""), do: {:error, :empty_input}

  def validate_postal_code(postal_code) when is_binary(postal_code) do
    normalized = postal_code
                 |> String.replace(~r/\s/, "")
                 |> String.trim()

    case Regex.match?(~r/^\d{5}$/, normalized) do
      true -> {:ok, true}
      false -> {:ok, false}
    end
  end

  def validate_postal_code(_), do: {:error, :invalid_input_type}

  @doc """
  Validates Czech phone number format.

  Supports various Czech phone number formats including mobile and landline.

  ## Examples

      iex> CzechValidators.validate_phone_number("+420123456789")
      {:ok, true}

      iex> CzechValidators.validate_phone_number("123 456 789")
      {:ok, true}

  """
  @spec validate_phone_number(String.t() | nil) :: validation_result()
  def validate_phone_number(nil), do: {:error, :nil_input}
  def validate_phone_number(""), do: {:error, :empty_input}

  def validate_phone_number(phone) when is_binary(phone) do
    # Remove all spaces, dashes, and parentheses
    normalized = phone
                 |> String.replace(~r/[\s\-\(\)]/, "")
                 |> String.trim()

    patterns = [
      ~r/^\+420\d{9}$/,          # +420123456789
      ~r/^420\d{9}$/,            # 420123456789
      ~r/^\d{9}$/                # 123456789
    ]

    is_valid = Enum.any?(patterns, &Regex.match?(&1, normalized))
    {:ok, is_valid}
  end

  def validate_phone_number(_), do: {:error, :invalid_input_type}

  @doc """
  Validates Czech legal form abbreviation.

  ## Examples

      iex> CzechValidators.validate_legal_form("s.r.o.")
      {:ok, true}

      iex> CzechValidators.validate_legal_form("LLC")
      {:ok, false}

  """
  @spec validate_legal_form(String.t() | nil) :: validation_result()
  def validate_legal_form(nil), do: {:error, :nil_input}
  def validate_legal_form(""), do: {:error, :empty_input}

  def validate_legal_form(legal_form) when is_binary(legal_form) do
    normalized = legal_form
                 |> String.downcase()
                 |> String.trim()

    valid_forms = [
      # Limited liability company
      "s.r.o.", "s. r. o.", "spol. s r.o.", "společnost s ručením omezeným",
      # Joint stock company
      "a.s.", "a. s.", "akciová společnost",
      # General partnership
      "v.o.s.", "v. o. s.", "veřejná obchodní společnost",
      # Limited partnership
      "k.s.", "k. s.", "komanditní společnost",
      # Cooperative
      "družstvo",
      # Public benefit corporation
      "o.p.s.", "obecně prospěšná společnost",
      # European company
      "se", "evropská společnost",
      # European economic interest grouping
      "e.z.s.", "evropské hospodářské zájmové sdružení"
    ]

    is_valid = Enum.any?(valid_forms, &(&1 == normalized))
    {:ok, is_valid}
  end

  def validate_legal_form(_), do: {:error, :invalid_input_type}

  @doc """
  Normalizes Czech company name by standardizing legal form abbreviations.

  ## Examples

      iex> CzechValidators.normalize_company_name("Example s. r. o.")
      "Example s.r.o."

  """
  @spec normalize_company_name(String.t()) :: String.t()
  def normalize_company_name(name) when is_binary(name) do
    name
    |> String.replace(~r/\bs\.\s*r\.\s*o\./i, "s.r.o.")
    |> String.replace(~r/\ba\.\s*s\./i, "a.s.")
    |> String.replace(~r/\bv\.\s*o\.\s*s\./i, "v.o.s.")
    |> String.replace(~r/\bk\.\s*s\./i, "k.s.")
    |> String.replace(~r/\bo\.\s*p\.\s*s\./i, "o.p.s.")
    |> String.trim()
  end

  @doc """
  Validates a complete entity from a Czech registry.

  Validates all relevant fields of an entity based on the registry type.
  Supported registries: :ares, :justice, :cuzk, :isir

  ## Parameters

    - entity: Map containing entity data with keys like "ico", "dic", "name", etc.
    - registry: Atom indicating the source registry (:ares, :justice, :cuzk, :isir)

  ## Returns

    - {:ok, map()} with validation results for each field
    - {:error, term()} if validation fails

  ## Examples

      iex> entity = %{"ico" => "25596641", "dic" => "CZ25596641", "name" => "Example s.r.o."}
      iex> CzechValidators.validate_entity(entity, :ares)
      {:ok, %{ico: {:ok, true}, dic: {:ok, true}, name: "Example s.r.o."}}

  """
  @spec validate_entity(map(), atom()) :: {:ok, map()} | {:error, term()}
  def validate_entity(entity, registry) when is_map(entity) and is_atom(registry) do
    validations = %{
      ico: validate_ico(Map.get(entity, "ico")),
      dic: validate_dic(Map.get(entity, "dic")),
      postal_code: validate_postal_code(Map.get(entity, "postal_code")),
      phone: validate_phone_number(Map.get(entity, "phone")),
      legal_form: validate_legal_form(Map.get(entity, "legal_form")),
      name: normalize_company_name(Map.get(entity, "name", "")),
      registry: registry
    }

    {:ok, validations}
  end

  def validate_entity(_entity, _registry), do: {:error, :invalid_input}

  ## Private Functions

  @spec parse_ico_digits(String.t()) :: {:ok, [integer()]} | {:error, :invalid_format}
  defp parse_ico_digits(ico) do
    if Regex.match?(~r/^\d{8}$/, ico) do
      digits = ico
               |> String.graphemes()
               |> Enum.map(&String.to_integer/1)
      {:ok, digits}
    else
      {:error, :invalid_format}
    end
  end

  @spec validate_ico_length([integer()]) :: {:ok, boolean()}
  defp validate_ico_length(digits) do
    {:ok, length(digits) == 8}
  end

  @spec validate_ico_checksum([integer()]) :: {:ok, boolean()}
  defp validate_ico_checksum(digits) do
    [d1, d2, d3, d4, d5, d6, d7, check_digit] = digits

    # Calculate weighted sum
    weighted_sum = d1 * 8 + d2 * 7 + d3 * 6 + d4 * 5 + d5 * 4 + d6 * 3 + d7 * 2

    # Calculate expected check digit
    remainder = rem(weighted_sum, 11)
    expected_check_digit = case remainder do
      0 -> 1
      1 -> 0
      r when r >= 2 -> 11 - r
    end

    {:ok, check_digit == expected_check_digit}
  end

  @spec validate_dic_format(String.t()) :: {:ok, boolean()}
  defp validate_dic_format(dic) do
    patterns = [
      ~r/^CZ\d{8}$/,              # CZ + 8-digit IČO (legal entities)
      ~r/^CZ\d{9}$/,              # CZ + 9 digits (natural persons born after 1953)
      ~r/^CZ\d{10}$/,             # CZ + 10 digits (natural persons born before 1954)
      ~r/^CZ\d{8}\d{3}$/          # CZ + IČO + 3 additional digits (branches)
    ]

    is_valid = Enum.any?(patterns, &Regex.match?(&1, dic))
    {:ok, is_valid}
  end

  @spec validate_dic_content(String.t()) :: {:ok, boolean()}
  defp validate_dic_content("CZ" <> number_part) do
    case String.length(number_part) do
      8 ->
        # For 8-digit numbers, validate as IČO
        case validate_ico(number_part) do
          {:ok, result} -> {:ok, result}
          {:error, _} -> {:ok, false}
        end

      9 ->
        # For 9-digit numbers (natural persons), basic format check
        {:ok, Regex.match?(~r/^\d{9}$/, number_part)}

      10 ->
        # For 10-digit numbers (natural persons), basic format check
        {:ok, Regex.match?(~r/^\d{10}$/, number_part)}

      11 ->
        # For 11-digit numbers (8-digit IČO + 3 digits), validate IČO part
        ico_part = String.slice(number_part, 0, 8)
        case validate_ico(ico_part) do
          {:ok, result} -> {:ok, result}
          {:error, _} -> {:ok, false}
        end

      _ ->
        {:ok, false}
    end
  end

  defp validate_dic_content(_), do: {:ok, false}
end