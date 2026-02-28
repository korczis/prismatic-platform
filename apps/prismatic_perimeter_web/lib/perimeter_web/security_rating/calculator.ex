defmodule PrismaticPerimeterWeb.SecurityRating.Calculator do
  @moduledoc """
  Phase 3: Pure computational security rating calculator.

  Computes security ratings from discovery data without any database dependencies.
  This is the canonical implementation for Phase 3 - pure computation only.
  """

  @type rating :: %{
    grade: :A | :B | :C | :D | :F,
    score: integer(),
    factors: map(),
    calculated_at: DateTime.t()
  }

  @doc """
  Calculate security rating from discovery data.
  Pure function - no side effects, no database access.
  """
  @spec calculate(map()) :: rating()
  def calculate(discovery_data) do
    # Extract analysis components
    dns_score = calculate_dns_score(Map.get(discovery_data, :dns_analysis, %{}))
    tls_score = calculate_tls_score(Map.get(discovery_data, :tls_analysis, %{}))
    http_score = calculate_http_score(Map.get(discovery_data, :http_analysis, %{}))

    # Weighted average (DNS: 30%, TLS: 40%, HTTP: 30%)
    overall_score = round(
      dns_score * 0.30 +
      tls_score * 0.40 +
      http_score * 0.30
    )

    %{
      grade: score_to_grade(overall_score),
      score: overall_score,
      factors: %{
        dns: dns_score,
        tls: tls_score,
        http: http_score,
        details: %{
          dns_records: Map.get(Map.get(discovery_data, :dns_analysis, %{}), :records_found, 0),
          tls_version: Map.get(Map.get(discovery_data, :tls_analysis, %{}), :protocol_version, "unknown"),
          http_headers: map_size(Map.get(Map.get(discovery_data, :http_analysis, %{}), :headers, %{}))
        }
      },
      calculated_at: DateTime.utc_now()
    }
  end

  # DNS Security Score (0-900)
  defp calculate_dns_score(dns_analysis) do
    base_score = 600

    # Add points for security records
    score = base_score
    score = if Map.get(dns_analysis, :has_spf), do: score + 100, else: score
    score = if Map.get(dns_analysis, :has_dmarc), do: score + 100, else: score
    score = if Map.get(dns_analysis, :has_dkim), do: score + 50, else: score
    score = if Map.get(dns_analysis, :has_dnssec), do: score + 50, else: score

    # Deduct for missing records
    score = if Map.get(dns_analysis, :mx_records) == [], do: score - 50, else: score
    score = if Map.get(dns_analysis, :txt_records) == [], do: score - 50, else: score

    # Cap at 900
    min(score, 900)
  end

  # TLS Security Score (0-900)
  defp calculate_tls_score(tls_analysis) do
    base_score = 600

    score = case Map.get(tls_analysis, :protocol_version) do
      "TLSv1.3" -> base_score + 200
      "TLSv1.2" -> base_score + 100
      "TLSv1.1" -> base_score - 100
      "TLSv1.0" -> base_score - 200
      "SSLv3" -> 300  # Critical weakness
      "SSLv2" -> 300  # Critical weakness
      _ -> base_score
    end

    # Certificate validation
    score = if Map.get(tls_analysis, :certificate_valid), do: score + 100, else: score - 100
    score = if Map.get(tls_analysis, :certificate_expired), do: score - 200, else: score

    # Cipher strength
    score = case Map.get(tls_analysis, :cipher_strength) do
      :strong -> score + 50
      :medium -> score
      :weak -> score - 100
      _ -> score
    end

    # Ensure score is in valid range
    max(300, min(score, 900))
  end

  # HTTP Security Score (0-900)
  defp calculate_http_score(http_analysis) do
    base_score = 600
    headers = Map.get(http_analysis, :headers, %{})

    score = base_score

    # Security headers
    score = if headers["strict-transport-security"], do: score + 100, else: score - 50
    score = if headers["x-content-type-options"], do: score + 50, else: score
    score = if headers["x-frame-options"], do: score + 50, else: score
    score = if headers["content-security-policy"], do: score + 100, else: score
    score = if headers["x-xss-protection"], do: score + 50, else: score

    # Deduct for information disclosure
    score = if headers["server"], do: score - 25, else: score
    score = if headers["x-powered-by"], do: score - 25, else: score
    score = if headers["x-aspnet-version"], do: score - 50, else: score

    # Status code impacts
    score = case Map.get(http_analysis, :status_code) do
      code when code in 200..299 -> score
      code when code in 300..399 -> score - 25
      code when code in 400..499 -> score - 100
      code when code in 500..599 -> score - 150
      _ -> score - 50
    end

    # Ensure score is in valid range
    max(300, min(score, 900))
  end

  # Convert numeric score to letter grade
  defp score_to_grade(score) when score >= 850, do: :A
  defp score_to_grade(score) when score >= 750, do: :B
  defp score_to_grade(score) when score >= 600, do: :C
  defp score_to_grade(score) when score >= 450, do: :D
  defp score_to_grade(_score), do: :F
end
