defmodule Prismatic.Perimeter.SecurityRatingService do
  @moduledoc """
  Domain service for Security Rating calculations.

  CANONICAL Phase 3 implementation:
  - Calculates ratings ONLY from persisted discovery data
  - DETERMINISTIC: Same discovery always produces same rating
  - NO randomness, NO DateTime.utc_now() in calculations
  - calculated_at is metadata only, NOT input to calculation
  """

  alias Prismatic.Perimeter.DiscoveryRepository
  alias Prismatic.Perimeter.SecurityRating
  alias Prismatic.Repo
  require Logger

  @doc """
  Calculate and persist security rating for a domain.

  Returns:
  - {:ok, rating} - Rating calculated and persisted
  - {:error, :no_discovery} - No completed discovery exists for domain
  - {:error, :invalid_domain} - Domain format invalid
  - {:error, reason} - Database or other error
  """
  @spec calculate_and_persist_rating(String.t()) ::
          {:ok, map()}
          | {:error, :no_discovery | :invalid_domain | atom()}
  def calculate_and_persist_rating(domain) when is_binary(domain) do
    Logger.info("[SecurityRatingService] Calculating rating for #{domain}")

    with :ok <- validate_domain(domain),
         {:ok, discovery} <- get_latest_discovery(domain),
         {:ok, rating_data} <- calculate_rating(discovery),
         {:ok, persisted} <- persist_rating(rating_data) do
      {:ok, persisted}
    else
      {:error, :not_found} ->
        Logger.warning("[SecurityRatingService] No discovery found for #{domain}")
        {:error, :no_discovery}

      {:error, reason} = error ->
        Logger.error("[SecurityRatingService] Failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get existing rating for a domain.
  """
  @spec get_rating(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_rating(domain) do
    import Ecto.Query

    query =
      from r in SecurityRating,
        where: r.domain == ^domain,
        order_by: [desc: r.calculated_at],
        limit: 1

    case Repo.one(query) do
      nil -> {:error, :not_found}
      rating -> {:ok, format_rating(rating)}
    end
  end

  # Private functions

  defp validate_domain(domain) do
    if String.match?(
         domain,
         ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?(\.[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?)*$/
       ) do
      :ok
    else
      {:error, :invalid_domain}
    end
  end

  defp get_latest_discovery(domain) do
    # Get the most recent completed discovery for the domain
    DiscoveryRepository.list_completed_discoveries(domain, limit: 1)
    |> case do
      {:ok, [discovery | _]} -> {:ok, discovery}
      {:ok, []} -> {:error, :not_found}
      error -> error
    end
  end

  defp calculate_rating(discovery) do
    Logger.debug(
      "[SecurityRatingService] Calculating rating from discovery #{discovery.discovery_id}"
    )

    # DETERMINISTIC calculation based on discovery assets
    # This is a simplified scoring algorithm - real implementation would be more sophisticated

    # Start at 50/100
    base_score = 50

    # Analyze assets from discovery
    asset_score = calculate_asset_score(discovery.assets)

    # Analyze DNS configuration
    dns_score = calculate_dns_score(discovery.dns_analysis)

    # Analyze TLS/SSL configuration
    tls_score = calculate_tls_score(discovery.tls_analysis)

    # Analyze HTTP headers
    http_score = calculate_http_score(discovery.http_analysis)

    # Combine scores (weighted average)
    total_score =
      base_score +
        asset_score * 0.2 +
        dns_score * 0.2 +
        tls_score * 0.3 +
        http_score * 0.3

    # Clamp to 0-100 range
    final_score = min(100, max(0, round(total_score)))

    # Calculate grade from score
    grade = score_to_grade(final_score)

    # Build factors JSON
    factors = %{
      asset_health: asset_score,
      dns_configuration: dns_score,
      tls_security: tls_score,
      http_headers: http_score,
      discovery_assets: length(discovery.assets || [])
    }

    {:ok,
     %{
       domain: discovery.domain,
       discovery_id: discovery.discovery_id,
       score: final_score,
       grade: Atom.to_string(grade),
       factors: factors,
       calculated_at: DateTime.utc_now()
     }}
  end

  defp calculate_asset_score(nil), do: 0
  defp calculate_asset_score([]), do: 0

  defp calculate_asset_score(assets) when is_list(assets) do
    # Score based on number and quality of discovered assets
    asset_count = length(assets)

    # More assets discovered = better visibility = higher score
    cond do
      asset_count >= 10 -> 25
      asset_count >= 5 -> 20
      asset_count >= 3 -> 15
      asset_count >= 1 -> 10
      true -> 0
    end
  end

  defp calculate_dns_score(nil), do: 0

  defp calculate_dns_score(dns_analysis) when is_map(dns_analysis) do
    score = 0

    # Check for SPF records
    score =
      if Map.get(dns_analysis, :txt_records) do
        if Enum.any?(dns_analysis.txt_records, &String.contains?(&1, "v=spf1")) do
          score + 10
        else
          score
        end
      else
        score
      end

    # Check for MX records
    score =
      if Map.get(dns_analysis, :mx_records) && length(dns_analysis.mx_records) > 0 do
        score + 5
      else
        score
      end

    # Check for A records
    score =
      if Map.get(dns_analysis, :a_records) && length(dns_analysis.a_records) > 0 do
        score + 5
      else
        score
      end

    score
  end

  defp calculate_tls_score(nil), do: 0

  defp calculate_tls_score(tls_analysis) when is_map(tls_analysis) do
    score = 0

    # Check TLS version
    score =
      case Map.get(tls_analysis, :protocol_version) do
        "TLSv1.3" -> score + 15
        "TLSv1.2" -> score + 10
        _ -> score
      end

    # Check cipher suite strength
    score =
      if Map.get(tls_analysis, :cipher_suite) do
        if String.contains?(tls_analysis.cipher_suite, "AES") do
          score + 10
        else
          score + 5
        end
      else
        score
      end

    score
  end

  defp calculate_http_score(nil), do: 0

  defp calculate_http_score(http_analysis) when is_map(http_analysis) do
    score = 0
    headers = Map.get(http_analysis, :headers, %{})

    # Check for security headers
    score = if Map.get(headers, "strict-transport-security"), do: score + 10, else: score
    score = if Map.get(headers, "x-frame-options"), do: score + 5, else: score
    score = if Map.get(headers, "x-content-type-options"), do: score + 5, else: score
    score = if Map.get(headers, "content-security-policy"), do: score + 5, else: score

    score
  end

  defp score_to_grade(score) when score >= 85, do: :A
  defp score_to_grade(score) when score >= 75, do: :B
  defp score_to_grade(score) when score >= 60, do: :C
  defp score_to_grade(score) when score >= 45, do: :D
  defp score_to_grade(_score), do: :F

  defp persist_rating(rating_data) do
    changeset = SecurityRating.changeset(%SecurityRating{}, rating_data)

    case Repo.insert(changeset) do
      {:ok, rating} ->
        Logger.info(
          "[SecurityRatingService] Persisted rating for #{rating.domain}: Grade #{rating.grade}, Score #{rating.score}"
        )

        {:ok, format_rating(rating)}

      {:error, changeset} = error ->
        Logger.error("[SecurityRatingService] Failed to persist: #{inspect(changeset.errors)}")
        error
    end
  end

  defp format_rating(rating) do
    %{
      domain: rating.domain,
      discovery_id: rating.discovery_id,
      score: rating.score,
      grade: rating.grade,
      factors: rating.factors,
      calculated_at: rating.calculated_at
    }
  end
end
