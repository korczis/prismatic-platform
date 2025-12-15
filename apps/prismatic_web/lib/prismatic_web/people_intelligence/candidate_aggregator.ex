defmodule PrismaticWeb.PeopleIntelligence.CandidateAggregator do
  @moduledoc """
  Multi-source people data aggregator for comprehensive candidate profiles.

  Integrates data from multiple enrichment providers:
  - Hunter.io - Email finder and verification
  - Clearbit - Person and company enrichment
  - FullContact - Social profile aggregation
  - LinkedIn (via scraping) - Professional details
  - GitHub - Technical profile for engineers
  - Internal sources - Visitor intelligence data

  ARCHER SUPREME Implementation #176-177
  """

  require Logger

  @enrichment_providers [
    :hunter_io,
    :clearbit,
    :fullcontact,
    :internal_data
  ]

  @doc """
  Aggregate candidate data from all available sources.

  Returns a unified profile with confidence scores for each data point.
  """
  @spec aggregate_candidate(map()) :: {:ok, map()} | {:error, term()}
  def aggregate_candidate(identifier) do
    # Start concurrent enrichment tasks
    tasks = start_enrichment_tasks(identifier)

    # Collect results with timeout
    results = collect_enrichment_results(tasks)

    # Merge and deduplicate data
    merged = merge_candidate_data(results)

    # Calculate confidence scores
    with_confidence = add_confidence_scores(merged, results)

    # Add metadata
    final = add_aggregation_metadata(with_confidence, results)

    {:ok, final}
  rescue
    e ->
      Logger.error("Candidate aggregation failed: #{inspect(e)}")
      {:error, :aggregation_failed}
  end

  @doc """
  Enrich existing candidate profile with additional sources.
  """
  @spec enrich_profile(map(), list(atom())) :: {:ok, map()} | {:error, term()}
  def enrich_profile(profile, sources \\ @enrichment_providers) do
    enrichments = Enum.map(sources, fn source ->
      Task.async(fn ->
        {source, enrich_from_source(profile, source)}
      end)
    end)

    results = Task.await_many(enrichments, 5000)

    merged = Enum.reduce(results, profile, fn {source, data}, acc ->
      merge_source_data(acc, data, source)
    end)

    {:ok, merged}
  end

  @doc """
  Find email addresses for a candidate.
  """
  @spec find_emails(map()) :: {:ok, list(map())} | {:error, term()}
  def find_emails(candidate) do
    sources = [
      &find_hunter_emails/1,
      &find_clearbit_emails/1,
      &find_pattern_based_emails/1
    ]

    emails = sources
    |> Enum.flat_map(fn finder ->
      case finder.(candidate) do
        {:ok, emails} -> emails
        _ -> []
      end
    end)
    |> Enum.uniq_by(& &1.email)
    |> verify_emails()

    {:ok, emails}
  end

  @doc """
  Get social profiles for a candidate.
  """
  @spec get_social_profiles(map()) :: {:ok, map()} | {:error, term()}
  def get_social_profiles(candidate) do
    profiles = %{}

    # LinkedIn
    profiles = case find_linkedin_profile(candidate) do
      {:ok, url} -> Map.put(profiles, :linkedin, url)
      _ -> profiles
    end

    # Twitter/X
    profiles = case find_twitter_profile(candidate) do
      {:ok, handle} -> Map.put(profiles, :twitter, handle)
      _ -> profiles
    end

    # GitHub (for technical roles)
    profiles = if technical_role?(candidate) do
      case find_github_profile(candidate) do
        {:ok, username} -> Map.put(profiles, :github, username)
        _ -> profiles
      end
    else
      profiles
    end

    {:ok, profiles}
  end

  # Private functions - Enrichment

  defp start_enrichment_tasks(identifier) do
    @enrichment_providers
    |> Enum.map(fn provider ->
      Task.async(fn ->
        {provider, fetch_from_provider(provider, identifier)}
      end)
    end)
  end

  defp fetch_from_provider(:hunter_io, identifier) do
    case hunter_api_call(identifier) do
      {:ok, data} -> parse_hunter_response(data)
      error -> %{error: error}
    end
  end

  defp fetch_from_provider(:clearbit, identifier) do
    case clearbit_api_call(identifier) do
      {:ok, data} -> parse_clearbit_response(data)
      error -> %{error: error}
    end
  end

  defp fetch_from_provider(:fullcontact, identifier) do
    case fullcontact_api_call(identifier) do
      {:ok, data} -> parse_fullcontact_response(data)
      error -> %{error: error}
    end
  end

  defp fetch_from_provider(:internal_data, identifier) do
    # Get data from visitor intelligence system
    case get_internal_profile(identifier) do
      {:ok, data} -> data
      _ -> %{}
    end
  end

  defp collect_enrichment_results(tasks) do
    Task.await_many(tasks, 5000)
    |> Enum.map(fn {provider, result} ->
      {provider, result || %{}}
    end)
    |> Map.new()
  end

  # Data merging

  defp merge_candidate_data(results) do
    %{
      # Personal information
      name: merge_field(results, :name),
      email: merge_field(results, :email),
      phone: merge_field(results, :phone),
      location: merge_field(results, :location),

      # Professional information
      title: merge_field(results, :title),
      company: merge_field(results, :company),
      department: merge_field(results, :department),
      seniority: merge_field(results, :seniority),
      years_experience: merge_field(results, :years_experience),

      # Company information
      company_data: merge_company_data(results),

      # Social profiles
      social_profiles: merge_social_profiles(results),

      # Skills and interests
      skills: merge_list_field(results, :skills),
      interests: merge_list_field(results, :interests),

      # Behavioral data
      behavior: merge_behavioral_data(results),

      # Contact information
      emails: merge_emails(results),
      phones: merge_phones(results)
    }
  end

  defp merge_field(results, field) do
    results
    |> Enum.map(fn {_provider, data} -> Map.get(data, field) end)
    |> Enum.reject(&is_nil/1)
    |> List.first()
  end

  defp merge_list_field(results, field) do
    results
    |> Enum.flat_map(fn {_provider, data} ->
      Map.get(data, field, [])
    end)
    |> Enum.uniq()
  end

  defp merge_company_data(results) do
    company_data = Enum.reduce(results, %{}, fn {_provider, data}, acc ->
      company = Map.get(data, :company_data, %{})
      Map.merge(acc, company)
    end)

    # Ensure consistent structure
    %{
      name: company_data[:name],
      domain: company_data[:domain],
      industry: company_data[:industry],
      employee_count: company_data[:employee_count],
      revenue: company_data[:revenue],
      funding_stage: company_data[:funding_stage],
      technologies: company_data[:technologies] || [],
      description: company_data[:description]
    }
  end

  defp merge_social_profiles(results) do
    Enum.reduce(results, %{}, fn {_provider, data}, acc ->
      profiles = Map.get(data, :social_profiles, %{})
      Map.merge(acc, profiles)
    end)
  end

  defp merge_behavioral_data(results) do
    internal = Map.get(results, :internal_data, %{})
    Map.get(internal, :behavior, %{})
  end

  defp merge_emails(results) do
    results
    |> Enum.flat_map(fn {_provider, data} ->
      case Map.get(data, :emails) do
        emails when is_list(emails) -> emails
        email when is_binary(email) -> [%{email: email, verified: false}]
        _ -> []
      end
    end)
    |> Enum.uniq_by(& &1[:email])
  end

  defp merge_phones(results) do
    results
    |> Enum.flat_map(fn {_provider, data} ->
      case Map.get(data, :phones) do
        phones when is_list(phones) -> phones
        phone when is_binary(phone) -> [phone]
        _ -> []
      end
    end)
    |> Enum.uniq()
  end

  # Confidence scoring

  defp add_confidence_scores(merged, results) do
    confidence = %{
      name: calculate_field_confidence(results, :name),
      email: calculate_field_confidence(results, :email),
      title: calculate_field_confidence(results, :title),
      company: calculate_field_confidence(results, :company),
      overall: calculate_overall_confidence(results)
    }

    Map.put(merged, :confidence_scores, confidence)
  end

  defp calculate_field_confidence(results, field) do
    sources_with_field = Enum.count(results, fn {_provider, data} ->
      Map.has_key?(data, field) && !is_nil(data[field])
    end)

    # More sources = higher confidence
    min(sources_with_field / length(Map.keys(results)), 1.0)
  end

  defp calculate_overall_confidence(results) do
    valid_results = Enum.count(results, fn {_provider, data} ->
      !Map.has_key?(data, :error)
    end)

    valid_results / length(Map.keys(results))
  end

  # Metadata

  defp add_aggregation_metadata(profile, results) do
    successful_sources = results
    |> Enum.reject(fn {_provider, data} -> Map.has_key?(data, :error) end)
    |> Enum.map(fn {provider, _} -> provider end)

    Map.merge(profile, %{
      _metadata: %{
        aggregated_at: DateTime.utc_now(),
        sources_used: successful_sources,
        source_count: length(successful_sources),
        aggregation_version: "1.0.0"
      }
    })
  end

  # Email finding

  defp find_hunter_emails(candidate) do
    domain = get_in(candidate, [:company, :domain])
    name = candidate[:name]

    if domain && name do
      case hunter_find_email(name, domain) do
        {:ok, email_data} ->
          {:ok, [%{
            email: email_data.email,
            confidence: email_data.confidence,
            source: "hunter.io",
            verified: email_data.verified
          }]}
        _ ->
          {:ok, []}
      end
    else
      {:ok, []}
    end
  end

  defp find_clearbit_emails(_candidate) do
    # Implement Clearbit email finding
    {:ok, []}
  end

  defp find_pattern_based_emails(candidate) do
    domain = get_in(candidate, [:company, :domain])
    first_name = extract_first_name(candidate[:name])
    last_name = extract_last_name(candidate[:name])

    if domain && first_name && last_name do
      patterns = [
        "#{first_name}.#{last_name}@#{domain}",
        "#{first_name}#{last_name}@#{domain}",
        "#{String.first(first_name)}#{last_name}@#{domain}",
        "#{first_name}@#{domain}"
      ]

      emails = Enum.map(patterns, fn pattern ->
        %{
          email: String.downcase(pattern),
          confidence: 0.3,
          source: "pattern",
          verified: false
        }
      end)

      {:ok, emails}
    else
      {:ok, []}
    end
  end

  defp verify_emails(emails) do
    # Implement email verification
    # For now, return as-is
    emails
  end

  # Social profile finding

  defp find_linkedin_profile(_candidate) do
    # This would typically use a service or search API
    # Placeholder implementation
    {:error, :not_implemented}
  end

  defp find_twitter_profile(_candidate) do
    # Placeholder implementation
    {:error, :not_implemented}
  end

  defp find_github_profile(_candidate) do
    # Placeholder implementation
    {:error, :not_implemented}
  end

  # Helper functions

  defp enrich_from_source(profile, source) do
    case source do
      :hunter_io -> enrich_from_hunter(profile)
      :clearbit -> enrich_from_clearbit(profile)
      :fullcontact -> enrich_from_fullcontact(profile)
      _ -> %{}
    end
  end

  defp merge_source_data(profile, new_data, source) do
    # Intelligently merge new data into profile
    # Prefer newer/more complete data
    Map.merge(profile, new_data, fn _key, old, new ->
      choose_better_value(old, new, source)
    end)
  end

  defp choose_better_value(nil, new, _source), do: new
  defp choose_better_value(old, nil, _source), do: old
  defp choose_better_value(old, new, source) do
    # Prefer data from higher quality sources
    source_priority = %{
      clearbit: 1,
      hunter_io: 2,
      fullcontact: 3,
      internal_data: 4
    }

    if Map.get(source_priority, source, 99) < 3 do
      new
    else
      old
    end
  end

  defp technical_role?(candidate) do
    title = String.downcase(candidate[:title] || "")
    title =~ ~r/engineer|developer|programmer|architect|devops|data|scientist/
  end

  defp get_internal_profile(_identifier) do
    # Get profile from visitor intelligence system
    {:ok, %{}}
  end

  defp extract_first_name(nil), do: nil
  defp extract_first_name(name) do
    name
    |> String.split(" ")
    |> List.first()
  end

  defp extract_last_name(nil), do: nil
  defp extract_last_name(name) do
    name
    |> String.split(" ")
    |> List.last()
  end

  # API call stubs (would be replaced with actual implementations)

  defp hunter_api_call(_identifier) do
    {:error, :not_configured}
  end

  defp clearbit_api_call(_identifier) do
    {:error, :not_configured}
  end

  defp fullcontact_api_call(_identifier) do
    {:error, :not_configured}
  end

  defp hunter_find_email(_name, _domain) do
    {:error, :not_configured}
  end

  defp parse_hunter_response(data) do
    %{
      email: data["email"],
      name: data["name"],
      title: data["position"],
      company: data["company"],
      confidence: data["confidence"]
    }
  end

  defp parse_clearbit_response(data) do
    %{
      name: data["name"]["fullName"],
      email: data["email"],
      title: data["employment"]["title"],
      company: data["employment"]["name"],
      location: data["geo"]["city"],
      social_profiles: %{
        linkedin: data["linkedin"]["handle"],
        twitter: data["twitter"]["handle"],
        github: data["github"]["handle"]
      }
    }
  end

  defp parse_fullcontact_response(data) do
    %{
      name: data["fullName"],
      emails: data["emails"],
      phones: data["phones"],
      social_profiles: extract_social_profiles(data["profiles"])
    }
  end

  defp extract_social_profiles(nil), do: %{}
  defp extract_social_profiles(profiles) do
    Enum.reduce(profiles, %{}, fn profile, acc ->
      network = String.to_atom(String.downcase(profile["network"]))
      Map.put(acc, network, profile["url"])
    end)
  end

  defp enrich_from_hunter(profile) do
    # Implement Hunter.io enrichment
    profile
  end

  defp enrich_from_clearbit(profile) do
    # Implement Clearbit enrichment
    profile
  end

  defp enrich_from_fullcontact(profile) do
    # Implement FullContact enrichment
    profile
  end
end