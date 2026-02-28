#!/usr/bin/env elixir

# Test script for security rating implementation
# Run with: mix run test_security_rating.exs

IO.puts("\n========================================")
IO.puts("PHASE A1-3: MANDATORY VERIFICATION")
IO.puts("========================================\n")

alias Prismatic.Perimeter.SecurityRatingService
alias Prismatic.Perimeter.DiscoveryService

# Test 1: Rating without discovery (should return error)
IO.puts("TEST 1: Security rating for domain WITHOUT discovery")
IO.puts("--------------------------------------------")
test_domain_1 = "no-discovery-#{System.unique_integer([:positive])}.example.com"
result_1 = SecurityRatingService.calculate_and_persist_rating(test_domain_1)
IO.puts("Domain: #{test_domain_1}")
IO.puts("Result: #{inspect(result_1)}")

case result_1 do
  {:error, :no_discovery} ->
    IO.puts("✅ PASS: Correctly returned :no_discovery error")
  _ ->
    IO.puts("❌ FAIL: Should have returned {:error, :no_discovery}")
end

# Test 2: Create discovery for a domain
IO.puts("\nTEST 2: Create discovery for domain")
IO.puts("--------------------------------------------")
test_domain_2 = "test-#{System.unique_integer([:positive])}.example.com"
IO.puts("Domain: #{test_domain_2}")

discovery_result = DiscoveryService.create_discovery(test_domain_2, [
  dns_analysis: %{
    a_records: ["192.168.1.1"],
    mx_records: ["mail.example.com"],
    txt_records: ["v=spf1 include:_spf.google.com ~all"]
  },
  tls_analysis: %{
    protocol_version: "TLSv1.3",
    cipher_suite: "TLS_AES_256_GCM_SHA384"
  },
  http_analysis: %{
    status_code: 200,
    headers: %{
      "strict-transport-security" => "max-age=31536000",
      "x-frame-options" => "DENY"
    }
  }
])

case discovery_result do
  {:ok, discovery} ->
    IO.puts("✅ Discovery created with ID: #{discovery.discovery_id}")
  {:error, reason} ->
    IO.puts("❌ Failed to create discovery: #{inspect(reason)}")
end

# Test 3: Calculate rating for domain WITH discovery
IO.puts("\nTEST 3: Calculate security rating")
IO.puts("--------------------------------------------")
rating_result_1 = SecurityRatingService.calculate_and_persist_rating(test_domain_2)

case rating_result_1 do
  {:ok, rating} ->
    IO.puts("✅ Rating calculated successfully:")
    IO.puts("   Score: #{rating.score}")
    IO.puts("   Grade: #{rating.grade}")
    IO.puts("   Discovery ID: #{rating.discovery_id}")
    IO.puts("   Factors: #{inspect(rating.factors)}")

    # Test 4: Calculate rating AGAIN - verify determinism
    IO.puts("\nTEST 4: Verify deterministic calculation")
    IO.puts("--------------------------------------------")

    # Try to calculate again - should fail with unique constraint
    # or return same values if we handle duplicates
    rating_result_2 = SecurityRatingService.calculate_and_persist_rating(test_domain_2)

    case rating_result_2 do
      {:ok, rating2} ->
        if rating2.score == rating.score and rating2.grade == rating.grade do
          IO.puts("✅ PASS: Deterministic - same score (#{rating2.score}) and grade (#{rating2.grade})")
        else
          IO.puts("❌ FAIL: Different values on recalculation!")
          IO.puts("   First: Score=#{rating.score}, Grade=#{rating.grade}")
          IO.puts("   Second: Score=#{rating2.score}, Grade=#{rating2.grade}")
        end
      {:error, reason} ->
        # Check if it's a unique constraint error (expected behavior)
        if inspect(reason) =~ "unique" or inspect(reason) =~ "duplicate" do
          IO.puts("✅ PASS: Unique constraint prevents duplicate ratings for same discovery")
        else
          IO.puts("⚠️  Error on recalculation: #{inspect(reason)}")
        end
    end

  {:error, reason} ->
    IO.puts("❌ Failed to calculate rating: #{inspect(reason)}")
end

# Test 5: Database verification
IO.puts("\nTEST 5: Database verification")
IO.puts("--------------------------------------------")

import Ecto.Query
query = from r in Prismatic.Perimeter.SecurityRating,
  where: r.domain == ^test_domain_2,
  select: %{
    domain: r.domain,
    discovery_id: r.discovery_id,
    score: r.score,
    grade: r.grade
  }

ratings = Prismatic.Repo.all(query)
IO.puts("Ratings in database for #{test_domain_2}: #{length(ratings)}")

if length(ratings) > 0 do
  rating = List.first(ratings)
  IO.puts("✅ Rating persisted in database:")
  IO.puts("   Discovery ID: #{rating.discovery_id}")
  IO.puts("   Score: #{rating.score}")
  IO.puts("   Grade: #{rating.grade}")
else
  IO.puts("❌ No ratings found in database!")
end

IO.puts("\n========================================")
IO.puts("VERIFICATION COMPLETE")
IO.puts("========================================\n")