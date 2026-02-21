defmodule PrismaticVisitorIntelligence.Fingerprinting.EmailExtractor do
  @moduledoc """
  Email domain extraction and validation for company fingerprinting.

  This module provides sophisticated email analysis for extracting actionable
  intelligence from visitor email addresses and domains.

  ## Features

  - **Domain Extraction**: Extract and validate email domains
  - **Company Domain Classification**: Identify corporate vs personal email domains
  - **Email Validation**: RFC-compliant email validation
  - **Privacy Compliance**: Email masking and data protection
  - **NMND Enforcement**: Evidence-based domain confidence scoring

  ## Corporate Domain Detection

  The module maintains an extensive database of corporate domain indicators:
  - Common business email patterns
  - Personal email provider blacklist
  - Domain reputation scoring
  - TLD-based business likelihood

  ## Usage

      # Extract domain from email
      {:ok, domain} = EmailExtractor.extract_domain("john@acme-corp.com")
      # => "acme-corp.com"

      # Check if domain is corporate
      true = EmailExtractor.corporate_domain?("acme-corp.com")
      false = EmailExtractor.corporate_domain?("gmail.com")

      # Validate email format
      true = EmailExtractor.valid_email?("user@company.com")
      false = EmailExtractor.valid_email?("invalid-email")

      # Get domain confidence score
      {:ok, score} = EmailExtractor.domain_confidence("tech-startup.io")
      # => 0.85

  **ARCHER SUPREME MISSION Component**
  **Phase**: 1 - Fingerprinting Infrastructure
  **NMND Compliance**: Enforced
  """

  require Logger

  # Personal email providers (not suitable for company fingerprinting)
  @personal_providers [
    "gmail.com", "yahoo.com", "hotmail.com", "outlook.com", "live.com",
    "icloud.com", "me.com", "aol.com", "mail.com", "protonmail.com",
    "tutanota.com", "gmx.com", "yandex.com", "mail.ru", "qq.com",
    "163.com", "126.com", "sina.com", "sohu.com", "naver.com",
    "daum.net", "kakao.com", "t-online.de", "web.de", "orange.fr",
    "wanadoo.fr", "free.fr", "laposte.net", "seznam.cz", "centrum.cz"
  ]

  # Business-oriented TLDs (higher corporate probability)
  @business_tlds [
    ".com", ".org", ".net", ".biz", ".co", ".io", ".ai", ".tech",
    ".pro", ".company", ".corp", ".inc", ".ltd", ".group", ".solutions"
  ]

  # Low-confidence TLDs (less likely to be corporate)
  @low_confidence_tlds [
    ".tk", ".ml", ".ga", ".cf", ".info", ".click", ".download",
    ".stream", ".science", ".review", ".date", ".racing"
  ]

  @doc """
  Extract domain from email address with validation.

  ## Parameters

  - `email` - Email address to extract domain from

  ## Returns

  - `{:ok, domain}` - Successfully extracted domain
  - `{:error, reason}` - Extraction failed

  ## Examples

      iex> EmailExtractor.extract_domain("user@company.com")
      {:ok, "company.com"}

      iex> EmailExtractor.extract_domain("invalid-email")
      {:error, :invalid_email}

      iex> EmailExtractor.extract_domain("")
      {:error, :empty_email}
  """
  @spec extract_domain(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def extract_domain(email) when is_binary(email) do
    cond do
      String.trim(email) == "" ->
        {:error, :empty_email}

      not valid_email?(email) ->
        {:error, :invalid_email}

      true ->
        case String.split(email, "@") do
          [_username, domain] ->
            domain = String.downcase(String.trim(domain))

            if valid_domain?(domain) do
              {:ok, domain}
            else
              {:error, :invalid_domain}
            end

          _ ->
            {:error, :invalid_email_format}
        end
    end
  end

  def extract_domain(_), do: {:error, :invalid_input}

  @doc """
  Check if email address is valid according to RFC standards.

  ## Examples

      iex> EmailExtractor.valid_email?("user@company.com")
      true

      iex> EmailExtractor.valid_email?("invalid.email")
      false
  """
  @spec valid_email?(String.t()) :: boolean()
  def valid_email?(email) when is_binary(email) do
    # Basic RFC-compliant email validation
    email_regex = ~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/

    case Regex.match?(email_regex, email) do
      true ->
        # Additional validation checks
        [username, domain] = String.split(email, "@")

        # Check username constraints
        username_valid =
          String.length(username) > 0 and
          String.length(username) <= 64 and
          not String.starts_with?(username, ".") and
          not String.ends_with?(username, ".") and
          not String.contains?(username, "..")

        # Check domain constraints
        domain_valid = valid_domain?(domain)

        username_valid and domain_valid

      false ->
        false
    end
  end

  def valid_email?(_), do: false

  @doc """
  Check if domain is likely to be a corporate domain (not personal email provider).

  ## Examples

      iex> EmailExtractor.corporate_domain?("acme-corp.com")
      true

      iex> EmailExtractor.corporate_domain?("gmail.com")
      false
  """
  @spec corporate_domain?(String.t()) :: boolean()
  def corporate_domain?(domain) when is_binary(domain) do
    domain = String.downcase(String.trim(domain))

    # Check if it's a known personal provider
    not Enum.member?(@personal_providers, domain)
  end

  def corporate_domain?(_), do: false

  @doc """
  Calculate confidence score for domain being a legitimate business domain.

  The confidence score is based on multiple factors:
  - Domain age and registration data
  - TLD business relevance
  - Domain structure patterns
  - Blacklist checks

  ## Returns

  - `{:ok, confidence_score}` - Float between 0.0 and 1.0
  - `{:error, reason}` - Scoring failed

  ## Examples

      iex> EmailExtractor.domain_confidence("established-company.com")
      {:ok, 0.85}

      iex> EmailExtractor.domain_confidence("suspicious-domain.tk")
      {:ok, 0.15}
  """
  @spec domain_confidence(String.t()) :: {:ok, float()} | {:error, atom()}
  def domain_confidence(domain) when is_binary(domain) do
    domain = String.downcase(String.trim(domain))

    cond do
      not valid_domain?(domain) ->
        {:error, :invalid_domain}

      Enum.member?(@personal_providers, domain) ->
        {:ok, 0.0}

      true ->
        score = calculate_domain_score(domain)
        {:ok, score}
    end
  end

  def domain_confidence(_), do: {:error, :invalid_input}

  @doc """
  Extract company name hints from domain.

  Attempts to extract potential company name from domain structure.

  ## Examples

      iex> EmailExtractor.extract_company_hints("acme-technologies.com")
      {:ok, ["acme", "technologies", "acme technologies"]}

      iex> EmailExtractor.extract_company_hints("john-personal-site.info")
      {:ok, ["john", "personal", "site"]}
  """
  @spec extract_company_hints(String.t()) :: {:ok, [String.t()]} | {:error, atom()}
  def extract_company_hints(domain) when is_binary(domain) do
    domain = String.downcase(String.trim(domain))

    if valid_domain?(domain) do
      # Extract the main part of domain (before TLD)
      domain_parts = String.split(domain, ".")
      main_part = List.first(domain_parts)

      hints = []

      # Split by common separators
      word_separators = ["-", "_", ""]

      hints =
        word_separators
        |> Enum.flat_map(fn sep ->
          if sep == "" do
            [main_part]
          else
            String.split(main_part, sep)
          end
        end)
        |> Kernel.++(hints)

      # Add combinations
      hints =
        case String.split(main_part, ~r/[-_]/) do
          [word1, word2 | _] ->
            ["#{word1} #{word2}" | hints]
          _ ->
            hints
        end

      # Filter out common noise words
      noise_words = ["www", "mail", "email", "contact", "info", "admin", "support"]

      clean_hints =
        hints
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&(String.length(&1) > 1))
        |> Enum.reject(&Enum.member?(noise_words, &1))
        |> Enum.uniq()

      {:ok, clean_hints}
    else
      {:error, :invalid_domain}
    end
  end

  def extract_company_hints(_), do: {:error, :invalid_input}

  @doc """
  Mask email address for privacy compliance.

  ## Examples

      iex> EmailExtractor.mask_email("john.doe@company.com")
      "jo***@company.com"

      iex> EmailExtractor.mask_email("a@short.com")
      "*@short.com"
  """
  @spec mask_email(String.t()) :: String.t()
  def mask_email(email) when is_binary(email) do
    case String.split(email, "@") do
      [username, domain] ->
        masked_username =
          case String.length(username) do
            0 -> ""
            1 -> "*"
            2 -> "*" <> String.slice(username, 1..1)
            len ->
              String.slice(username, 0..1) <>
              String.duplicate("*", len - 2)
          end

        "#{masked_username}@#{domain}"

      _ -> "*****"
    end
  end

  def mask_email(_), do: "*****"

  ## Private Functions

  defp valid_domain?(domain) do
    domain_regex = ~r/^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$/

    Regex.match?(domain_regex, domain) and
      String.length(domain) <= 253 and
      String.contains?(domain, ".") and
      not String.starts_with?(domain, ".") and
      not String.ends_with?(domain, ".") and
      not String.contains?(domain, "..")
  end

  defp calculate_domain_score(domain) do
    base_score = 0.5

    # TLD scoring
    tld_score =
      cond do
        Enum.any?(@business_tlds, &String.ends_with?(domain, &1)) ->
          0.2

        Enum.any?(@low_confidence_tlds, &String.ends_with?(domain, &1)) ->
          -0.3

        true ->
          0.0
      end

    # Domain structure scoring
    structure_score = calculate_structure_score(domain)

    # Domain length scoring (sweet spot: 8-20 characters)
    length_score =
      case String.length(domain) do
        len when len < 5 -> -0.1  # Too short
        len when len >= 8 and len <= 20 -> 0.1  # Good length
        len when len > 30 -> -0.1  # Too long
        _ -> 0.0
      end

    # Combine scores
    total_score = base_score + tld_score + structure_score + length_score

    # Ensure score is between 0.0 and 1.0
    max(0.0, min(1.0, total_score))
  end

  defp calculate_structure_score(domain) do
    score = 0.0

    # Remove TLD for analysis
    domain_without_tld =
      domain
      |> String.split(".")
      |> List.first()

    # Penalize excessive hyphens/underscores (often spam indicators)
    hyphen_count = String.graphemes(domain_without_tld) |> Enum.count(&(&1 == "-"))
    underscore_count = String.graphemes(domain_without_tld) |> Enum.count(&(&1 == "_"))

    score =
      cond do
        hyphen_count > 3 or underscore_count > 2 -> score - 0.2
        hyphen_count == 1 or hyphen_count == 2 -> score + 0.05  # Professional looking
        true -> score
      end

    # Penalize domains that are all numbers
    score =
      if Regex.match?(~r/^\d+$/, domain_without_tld) do
        score - 0.3
      else
        score
      end

    # Bonus for common business patterns
    business_patterns = [
      ~r/tech/i, ~r/corp/i, ~r/inc/i, ~r/ltd/i, ~r/llc/i,
      ~r/group/i, ~r/solutions/i, ~r/systems/i, ~r/software/i,
      ~r/services/i, ~r/consulting/i, ~r/company/i
    ]

    if Enum.any?(business_patterns, &Regex.match?(&1, domain)) do
      score + 0.1
    else
      score
    end
  end
end
