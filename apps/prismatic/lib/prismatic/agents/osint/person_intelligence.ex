defmodule Prismatic.Agents.Osint.PersonIntelligence do
  @moduledoc """
  Person/name intelligence OSINT agent.

  Gathers intelligence about a person's name including:
  - Name parsing and validation
  - Potential social media profile URLs
  - Search engine query suggestions
  - Name origin and gender estimation

  ## Data Sources

  - Local name analysis
  - Social media URL generation
  - Search query templates

  ## Examples

      {:ok, result} = PersonIntelligence.execute("Jan Novák", %{})
  """

  require Logger

  @type name :: String.t()
  @type params :: map()
  @type result :: {:ok, map()} | {:error, term()}

  # Common Czech first names for gender detection
  @male_names ~w(jan petr pavel martin josef tomáš jaroslav miroslav jiří františek václav karel zdeněk jakub david lukáš adam michal ondřej filip matěj daniel vojtěch patrik dominik marek radek roman vladimír milan stanislav ivan lubomír oldřich jaromír aleš bohumil dušan ladislav)
  @female_names ~w(marie jana anna eva hana věra ludmila zdenka jaroslava helena petra martina veronika kateřina lucie tereza alena lenka michaela markéta barbora simona kristýna nikola monika andrea denisa klára eliška adéla gabriela natálie karolína sandra dagmar ivana renata jitka blanka)

  # Social media platforms
  @social_platforms [
    %{
      name: "LinkedIn",
      url_template: "https://www.linkedin.com/search/results/all/?keywords={name}",
      type: :search
    },
    %{
      name: "Facebook",
      url_template: "https://www.facebook.com/search/people/?q={name}",
      type: :search
    },
    %{
      name: "Twitter/X",
      url_template: "https://twitter.com/search?q={name}&f=user",
      type: :search
    },
    %{name: "Instagram", url_template: "https://www.instagram.com/{username}/", type: :profile},
    %{
      name: "GitHub",
      url_template: "https://github.com/search?q={name}&type=users",
      type: :search
    },
    %{name: "Seznam.cz Firmy", url_template: "https://www.firmy.cz/?q={name}", type: :search}
  ]

  @doc """
  Check if person intelligence is configured.

  Always returns true as analysis is local.
  """
  @spec configured?() :: boolean()
  def configured?, do: true

  @doc """
  Execute person name intelligence gathering.

  ## Parameters

    - `name` - Person's name (full name preferred)
    - `params` - Additional parameters:
      - `:country` - Country hint for name analysis

  ## Returns

    - `{:ok, result}` - Person intelligence data
    - `{:error, reason}` - Error on failure
  """
  @spec execute(name(), params()) :: result()
  def execute(name, params) when is_binary(name) do
    Logger.info("Executing person intelligence for: #{name}")

    # Validate name
    unless valid_name?(name) do
      return_invalid_name(name)
    else
      # Parse and analyze name
      parsed_name = parse_name(name)
      gender = detect_gender(parsed_name.first_name)
      name_origin = detect_name_origin(parsed_name)
      social_profiles = generate_social_profile_searches(name, parsed_name)
      search_suggestions = generate_search_suggestions(name, params)

      build_response(name, parsed_name, gender, name_origin, social_profiles, search_suggestions)
    end
  rescue
    error ->
      Logger.error("Person intelligence failed: #{inspect(error)}")
      {:error, {:person_intelligence_failed, error}}
  end

  def execute(_name, _params) do
    {:error, :invalid_name}
  end

  # Private functions

  @spec valid_name?(String.t()) :: boolean()
  defp valid_name?(name) do
    # At least 2 characters, contains letters
    String.length(String.trim(name) > 0) >= 2 and
      Regex.match?(~r/\p{L}/u, name)
  end

  @spec return_invalid_name(String.t()) :: result()
  defp return_invalid_name(name) do
    {:ok,
     %{
       agent_id: "person_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.1,
       data: %{
         name: name,
         valid: false,
         error: "Invalid or too short name"
       },
       source: "person_intelligence",
       metadata: %{
         real_data: true,
         error: "invalid_name",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec parse_name(String.t()) :: map()
  defp parse_name(name) do
    parts =
      name
      |> String.trim()
      |> String.split(~r/\s+/)
      |> Enum.filter(&(String.length(&1) > 0))

    case parts do
      [single] ->
        %{
          full_name: name,
          first_name: single,
          last_name: nil,
          middle_names: [],
          parts_count: 1
        }

      [first, last] ->
        %{
          full_name: name,
          first_name: first,
          last_name: last,
          middle_names: [],
          parts_count: 2
        }

      [first | rest] ->
        {middle, [last]} = Enum.split(rest, -1)

        %{
          full_name: name,
          first_name: first,
          last_name: last,
          middle_names: middle,
          parts_count: length(parts)
        }

      [] ->
        %{
          full_name: name,
          first_name: nil,
          last_name: nil,
          middle_names: [],
          parts_count: 0
        }
    end
  end

  @spec detect_gender(String.t() | nil) :: map()
  defp detect_gender(nil), do: %{gender: "unknown", confidence: 0.0}

  defp detect_gender(first_name) do
    normalized =
      first_name |> String.downcase() |> String.normalize(:nfd) |> String.replace(~r/[^a-z]/, "")

    cond do
      normalized in @male_names ->
        %{gender: "male", confidence: 0.85}

      normalized in @female_names ->
        %{gender: "female", confidence: 0.85}

      # Czech naming patterns
      String.ends_with?(normalized, "a") or String.ends_with?(normalized, "ie") ->
        %{gender: "likely_female", confidence: 0.6}

      String.ends_with?(normalized, "ek") or String.ends_with?(normalized, "oslav") ->
        %{gender: "likely_male", confidence: 0.6}

      true ->
        %{gender: "unknown", confidence: 0.0}
    end
  end

  @spec detect_name_origin(map()) :: map()
  defp detect_name_origin(parsed_name) do
    last_name = parsed_name.last_name || ""
    normalized_last = String.downcase(last_name)

    cond do
      # Czech/Slovak patterns
      String.ends_with?(normalized_last, "ová") or String.ends_with?(normalized_last, "ová") ->
        %{origin: "Czech/Slovak", pattern: "feminine_suffix", confidence: 0.9}

      String.ends_with?(normalized_last, "ský") or String.ends_with?(normalized_last, "cký") ->
        %{origin: "Czech/Slovak/Polish", pattern: "adjective_surname", confidence: 0.85}

      String.ends_with?(normalized_last, "ek") or String.ends_with?(normalized_last, "ík") ->
        %{origin: "Czech", pattern: "diminutive", confidence: 0.7}

      # German patterns
      String.ends_with?(normalized_last, "mann") or String.ends_with?(normalized_last, "berg") or
          String.ends_with?(normalized_last, "stein") ->
        %{origin: "German", pattern: "compound", confidence: 0.8}

      # Polish patterns
      String.ends_with?(normalized_last, "ski") or String.ends_with?(normalized_last, "wicz") ->
        %{origin: "Polish", pattern: "patronymic", confidence: 0.8}

      # Russian patterns
      String.ends_with?(normalized_last, "ov") or String.ends_with?(normalized_last, "ev") or
          String.ends_with?(normalized_last, "in") ->
        %{origin: "Russian/Slavic", pattern: "patronymic", confidence: 0.75}

      # Common Slavic
      String.ends_with?(normalized_last, "ič") or String.ends_with?(normalized_last, "ić") ->
        %{origin: "South Slavic", pattern: "patronymic", confidence: 0.8}

      true ->
        %{origin: "unknown", pattern: nil, confidence: 0.0}
    end
  end

  @spec generate_social_profile_searches(String.t(), map()) :: list()
  defp generate_social_profile_searches(full_name, parsed_name) do
    encoded_name = URI.encode(full_name)

    # Generate potential usernames
    usernames = generate_usernames(parsed_name)

    @social_platforms
    |> Enum.map(fn platform ->
      url =
        case platform.type do
          :search ->
            String.replace(platform.url_template, "{name}", encoded_name)

          :profile ->
            # For profile URLs, use first generated username
            username = List.first(usernames) || encoded_name
            String.replace(platform.url_template, "{username}", username)
        end

      %{
        platform: platform.name,
        url: url,
        type: platform.type,
        verified: false
      }
    end)
  end

  @spec generate_usernames(map()) :: list()
  defp generate_usernames(%{first_name: first, last_name: last})
       when is_binary(first) and is_binary(last) do
    first_normalized = normalize_for_username(first)
    last_normalized = normalize_for_username(last)

    [
      "#{first_normalized}#{last_normalized}",
      "#{first_normalized}.#{last_normalized}",
      "#{first_normalized}_#{last_normalized}",
      "#{first_normalized}",
      "#{last_normalized}#{first_normalized}",
      "#{String.first(first_normalized)}#{last_normalized}"
    ]
    |> Enum.uniq()
  end

  defp generate_usernames(%{first_name: first}) when is_binary(first) do
    [normalize_for_username(first)]
  end

  defp generate_usernames(_), do: []

  @spec normalize_for_username(String.t()) :: String.t()
  defp normalize_for_username(name) do
    name
    |> String.downcase()
    |> String.normalize(:nfd)
    |> String.replace(~r/[^a-z0-9]/, "")
  end

  @spec generate_search_suggestions(String.t(), map()) :: list()
  defp generate_search_suggestions(name, params) do
    country = Map.get(params, :country, "Czech Republic")
    encoded_name = URI.encode("\"#{name}\"")

    [
      %{
        query: "\"#{name}\"",
        purpose: "Exact name match",
        url: "https://www.google.com/search?q=#{encoded_name}"
      },
      %{
        query: "\"#{name}\" #{country}",
        purpose: "Name with country context",
        url: "https://www.google.com/search?q=#{URI.encode("\"#{name}\" #{country}")}"
      },
      %{
        query: "\"#{name}\" site:linkedin.com",
        purpose: "LinkedIn profiles",
        url: "https://www.google.com/search?q=#{URI.encode("\"#{name}\" site:linkedin.com")}"
      },
      %{
        query: "\"#{name}\" email",
        purpose: "Find associated emails",
        url: "https://www.google.com/search?q=#{URI.encode("\"#{name}\" email")}"
      },
      %{
        query: "\"#{name}\" filetype:pdf",
        purpose: "PDF documents mentioning name",
        url: "https://www.google.com/search?q=#{URI.encode("\"#{name}\" filetype:pdf")}"
      }
    ]
  end

  @spec build_response(String.t(), map(), map(), map(), list(), list()) :: result()
  defp build_response(name, parsed_name, gender, name_origin, social_profiles, search_suggestions) do
    confidence = calculate_confidence(parsed_name, gender, name_origin)

    {:ok,
     %{
       agent_id: "person_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: confidence,
       data: %{
         name: name,
         valid: true,
         parsed_name: %{
           full_name: parsed_name.full_name,
           first_name: parsed_name.first_name,
           last_name: parsed_name.last_name,
           middle_names: parsed_name.middle_names
         },
         gender_analysis: gender,
         name_origin: name_origin,
         potential_usernames: generate_usernames(parsed_name),
         social_profile_searches: social_profiles,
         search_suggestions: search_suggestions,
         note: "Social profile URLs are search queries - manual verification required"
       },
       source: "person_intelligence",
       metadata: %{
         real_data: true,
         analysis_type: "local_analysis",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec calculate_confidence(map(), map(), map()) :: float()
  defp calculate_confidence(parsed_name, gender, name_origin) do
    scores = [
      if(parsed_name.parts_count >= 2, do: 0.3, else: 0.1),
      if(gender.confidence > 0.5, do: 0.2, else: 0),
      if(name_origin.confidence > 0.5, do: 0.2, else: 0),
      # Base score for valid name
      0.2
    ]

    Enum.sum(scores) |> Float.round(2)
  end
end
