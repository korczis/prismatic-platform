defmodule PrismaticOsintCore.EntityExtractor do
  @moduledoc """
  Regex-based entity extraction from free-form text.

  Extracts structured entities (emails, domains, IPs, Czech ICOs, phone numbers,
  URLs, and capitalized name sequences) from arbitrary text input, and maps
  extracted entity types to relevant OSINT tool slugs.

  ## Usage

      entities = EntityExtractor.extract("Contact jan@example.cz at Navigara s.r.o. (ICO 21893641)")
      # => %{emails: ["jan@example.cz"], icos: ["21893641"], names: ["Navigara"], ...}

      tools = EntityExtractor.suggest_tools(entities)
      # => ["czech-ares", "global-hunter-io", "universal-email-intelligence", ...]
  """

  @type entities :: %{
          emails: [String.t()],
          domains: [String.t()],
          ips: [String.t()],
          icos: [String.t()],
          phone_numbers: [String.t()],
          urls: [String.t()],
          names: [String.t()]
        }

  @email_regex ~r/[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}/
  @ip_regex ~r/\b(?:(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\.){3}(?:25[0-5]|2[0-4]\d|[01]?\d\d?)\b/
  @ico_regex ~r/\b\d{8}\b/
  @url_regex ~r/https?:\/\/[^\s<>"{}|\\^`\[\]]+/
  @phone_regex ~r/(?:\+\d{1,3}[\s\-]?)?\(?\d{2,4}\)?[\s\-]?\d{3}[\s\-]?\d{3,4}/
  @domain_regex ~r/\b(?:[a-zA-Z0-9](?:[a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?\.)+(?:com|org|net|cz|eu|io|dev|sk|de|at|uk|co|info|biz|gov|edu|mil)\b/
  @name_regex ~r/\b[A-Z][a-z]{2,}(?:\s+[A-Z][a-z]{2,})+\b/

  # Common words that look like names but aren't
  @name_stopwords MapSet.new([
                    "The",
                    "This",
                    "That",
                    "These",
                    "Those",
                    "When",
                    "Where",
                    "Which",
                    "What",
                    "Who",
                    "How",
                    "Czech",
                    "Republic",
                    "European",
                    "Union",
                    "Monday",
                    "Tuesday",
                    "Wednesday",
                    "Thursday",
                    "Friday",
                    "Saturday",
                    "Sunday",
                    "January",
                    "February",
                    "March",
                    "April",
                    "May",
                    "June",
                    "July",
                    "August",
                    "September",
                    "October",
                    "November",
                    "December",
                    "Company",
                    "Register",
                    "Registry",
                    "Business",
                    "Intelligence",
                    "Investigation",
                    "Report",
                    "Analysis",
                    "Search",
                    "Query"
                  ])

  @doc """
  Extract all entity types from free-form text.

  Returns a map with lists of extracted entities by type.
  All results are deduplicated.
  """
  @spec extract(String.t()) :: entities()
  def extract(text) when is_binary(text) do
    %{
      emails: extract_emails(text),
      domains: extract_domains(text),
      ips: extract_ips(text),
      icos: extract_icos(text),
      phone_numbers: extract_phones(text),
      urls: extract_urls(text),
      names: extract_names(text)
    }
  end

  def extract(_), do: empty_entities()

  @doc """
  Suggest OSINT tool slugs based on extracted entities.

  Maps entity types to relevant tool slugs from the ToolRegistry.
  Returns a deduplicated list of tool slugs sorted alphabetically.
  """
  @spec suggest_tools(entities()) :: [String.t()]
  def suggest_tools(entities) when is_map(entities) do
    tools = []

    tools = if entities.emails != [], do: tools ++ email_tools(), else: tools
    tools = if entities.domains != [], do: tools ++ domain_tools(), else: tools
    tools = if entities.ips != [], do: tools ++ ip_tools(), else: tools
    tools = if entities.icos != [], do: tools ++ ico_tools(), else: tools
    tools = if entities.urls != [], do: tools ++ url_tools(), else: tools
    tools = if entities.names != [], do: tools ++ name_tools(), else: tools

    tools
    |> Enum.uniq()
    |> Enum.sort()
  end

  @doc """
  Check if the extracted entities contain any meaningful data.
  """
  @spec has_entities?(entities()) :: boolean()
  def has_entities?(entities) when is_map(entities) do
    Enum.any?(Map.values(entities), fn list -> is_list(list) and list != [] end)
  end

  @doc """
  Summarize extracted entities for display.

  Returns a list of `{type_label, values}` tuples for non-empty entity types.
  """
  @spec summarize(entities()) :: [{String.t(), [String.t()]}]
  def summarize(entities) when is_map(entities) do
    [
      {"Emails", entities.emails},
      {"Domains", entities.domains},
      {"IP Addresses", entities.ips},
      {"Czech ICOs", entities.icos},
      {"Phone Numbers", entities.phone_numbers},
      {"URLs", entities.urls},
      {"Names", entities.names}
    ]
    |> Enum.reject(fn {_label, values} -> values == [] end)
  end

  # Extraction functions

  @spec extract_emails(String.t()) :: [String.t()]
  defp extract_emails(text) do
    @email_regex
    |> Regex.scan(text)
    |> List.flatten()
    |> Enum.map(&String.downcase/1)
    |> Enum.uniq()
  end

  @spec extract_domains(String.t()) :: [String.t()]
  defp extract_domains(text) do
    emails = extract_emails(text)
    email_domains = Enum.map(emails, fn e -> e |> String.split("@") |> List.last() end)

    url_domains =
      @url_regex
      |> Regex.scan(text)
      |> List.flatten()
      |> Enum.map(fn url ->
        url
        |> String.replace(~r{^https?://}, "")
        |> String.split("/")
        |> List.first()
        |> String.split(":")
        |> List.first()
      end)

    explicit_domains =
      @domain_regex
      |> Regex.scan(text)
      |> List.flatten()
      |> Enum.map(&String.downcase/1)

    (email_domains ++ url_domains ++ explicit_domains)
    |> Enum.map(&String.downcase/1)
    |> Enum.uniq()
    |> Enum.reject(&(&1 == ""))
  end

  @spec extract_ips(String.t()) :: [String.t()]
  defp extract_ips(text) do
    @ip_regex
    |> Regex.scan(text)
    |> List.flatten()
    |> Enum.uniq()
  end

  @spec extract_icos(String.t()) :: [String.t()]
  defp extract_icos(text) do
    # Remove emails and URLs first to avoid false positives
    cleaned =
      text
      |> String.replace(@email_regex, " ")
      |> String.replace(@url_regex, " ")
      |> String.replace(@ip_regex, " ")
      |> String.replace(@phone_regex, " ")

    @ico_regex
    |> Regex.scan(cleaned)
    |> List.flatten()
    |> Enum.uniq()
  end

  @spec extract_phones(String.t()) :: [String.t()]
  defp extract_phones(text) do
    # Remove URLs and emails first
    cleaned =
      text
      |> String.replace(@url_regex, " ")
      |> String.replace(@email_regex, " ")

    @phone_regex
    |> Regex.scan(cleaned)
    |> List.flatten()
    |> Enum.map(&String.trim/1)
    |> Enum.uniq()
  end

  @spec extract_urls(String.t()) :: [String.t()]
  defp extract_urls(text) do
    @url_regex
    |> Regex.scan(text)
    |> List.flatten()
    |> Enum.uniq()
  end

  @spec extract_names(String.t()) :: [String.t()]
  defp extract_names(text) do
    # Remove URLs and emails to avoid noise
    cleaned =
      text
      |> String.replace(@url_regex, " ")
      |> String.replace(@email_regex, " ")

    @name_regex
    |> Regex.scan(cleaned)
    |> List.flatten()
    |> Enum.reject(fn name ->
      name
      |> String.split()
      |> Enum.any?(fn word -> MapSet.member?(@name_stopwords, word) end)
    end)
    |> Enum.uniq()
  end

  # Tool mapping functions

  defp email_tools do
    [
      "global-hunter-io",
      "global-hibp",
      "universal-email-intelligence",
      "global-emailrep",
      "global-fullcontact"
    ]
  end

  defp domain_tools do
    [
      "global-whois",
      "global-securitytrails",
      "global-dnsdumpster",
      "global-crt-sh",
      "global-builtwith",
      "global-virustotal"
    ]
  end

  defp ip_tools do
    [
      "global-shodan",
      "global-abuseipdb",
      "global-greynoise",
      "global-ipinfo",
      "global-censys",
      "global-onyphe"
    ]
  end

  defp ico_tools do
    [
      "czech-ares",
      "czech-commercial-register",
      "czech-justice",
      "czech-isir",
      "czech-rejstrik-firem",
      "czech-hlidac-statu"
    ]
  end

  defp url_tools do
    [
      "global-virustotal",
      "global-urlscan"
    ]
  end

  defp name_tools do
    [
      "global-fullcontact",
      "czech-ares"
    ]
  end

  defp empty_entities do
    %{
      emails: [],
      domains: [],
      ips: [],
      icos: [],
      phone_numbers: [],
      urls: [],
      names: []
    }
  end
end
