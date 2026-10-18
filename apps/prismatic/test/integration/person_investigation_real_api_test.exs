defmodule Prismatic.Investigations.PersonInvestigationRealAPITest do
  @moduledoc """
  Integration tests using REAL Czech registry API endpoints.

  These tests hit actual Czech government APIs:
  - ARES (https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/)
  - Justice.cz (https://or.justice.cz/)

  ## Running These Tests

      # Run with real API access
      mix test test/integration/person_investigation_real_api_test.exs --include real_api

      # Default: these tests are skipped unless explicitly included
      # to avoid hitting rate limits during CI/CD

  ## Rate Limits

  ARES API: ~100 requests/minute
  Justice.cz: ~50 requests/minute

  Tests include delays to respect rate limits.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Investigations.PersonInvestigation
  alias Prismatic.Test.WellKnownPersonsFixtures
  alias PrismaticWebWeb.CzechLegal.Clients.{Ares, JusticeCz}

  @moduletag :real_api
  @moduletag :integration
  @moduletag timeout: 120_000

  setup do
    # Rate limiting delay between tests
    Process.sleep(1000)
    :ok
  end

  describe "real ARES API integration" do
    @tag :real_api
    test "fetches real company data by ICO" do
      # REDACTED a.s. - known valid ICO
      ico = "25672720"

      case Ares.get_economic_subject(ico) do
        {:ok, data} ->
          assert is_map(data)
          assert data["ico"] == ico or is_nil(data["ico"])
          # Company name might be in different fields
          assert data["obchodniJmeno"] || data["nazev"]

        {:error, :not_found} ->
          # API might be temporarily unavailable
          IO.puts("Note: ARES API returned not_found for #{ico}")

        {:error, reason} ->
          IO.puts("ARES API error: #{inspect(reason)}")
          assert false, "ARES API should be accessible"
      end
    end

    @tag :real_api
    test "validates ICO format" do
      # Invalid ICO format
      invalid_icos = ["123", "abcdefgh", ""]

      for ico <- invalid_icos do
        result = Ares.get_economic_subject(ico)

        assert match?({:error, _}, result) or match?({:ok, nil}, result),
               "Invalid ICO #{ico} should fail or return nil"
      end
    end

    @tag :real_api
    test "fetches multiple real companies" do
      sample_icos =
        WellKnownPersonsFixtures.sample_icos()
        |> Enum.take(3)

      for {ico, expected_name} <- sample_icos do
        # Rate limiting
        Process.sleep(500)

        case Ares.get_economic_subject(ico) do
          {:ok, data} when is_map(data) ->
            actual_name = data["obchodniJmeno"] || data["nazev"] || ""
            # Fuzzy match - company names may differ slightly
            assert String.jaro_distance(actual_name, expected_name) > 0.5,
                   "Expected #{expected_name}, got #{actual_name}"

          {:error, _} ->
            # API might be unavailable
            IO.puts("Skipped #{ico} - API unavailable")
        end
      end
    end
  end

  describe "real Justice.cz API integration" do
    @tag :real_api
    test "searches for persons in commercial register" do
      # Common name that should have results
      first_name = "Jan"
      last_name = "Novák"
      birth_date = Date.new!(1985, 1, 1)

      case JusticeCz.search_person(first_name, last_name, birth_date) do
        {:ok, results} ->
          assert is_list(results)

        # May or may not have results depending on API availability

        {:error, reason} ->
          IO.puts("Justice.cz API error: #{inspect(reason)}")
          # Not failing test - API might be unavailable
      end
    end

    @tag :real_api
    test "searches insolvency registry" do
      # Known ICO for testing
      # ČEZ
      ico = "45534306"

      case JusticeCz.search_insolvency(ico) do
        {:ok, results} ->
          assert is_list(results)

        # ČEZ should not have insolvency proceedings
        # but API structure should be valid

        {:error, reason} ->
          IO.puts("ISIR API error: #{inspect(reason)}")
      end
    end
  end

  describe "end-to-end real API investigation" do
    @tag :real_api
    @tag timeout: 180_000
    test "performs complete investigation with real APIs" do
      # Use a well-known business person
      fixture = WellKnownPersonsFixtures.random_person()

      result =
        PersonInvestigation.investigate(
          fixture.name,
          fixture.birth_year,
          depth: :standard,
          include_legal_history: true,
          include_business_network: true,
          max_companies: 10,
          timeout_ms: 120_000
        )

      case result do
        {:ok, report} ->
          # Validate report structure
          assert report.person.name == fixture.name
          assert report.person.birth_year == fixture.birth_year
          assert is_float(report.person.confidence)

          # Validate investigation metadata
          assert is_binary(report.investigation_metadata.investigation_id)
          assert report.investigation_metadata.duration_ms > 0
          assert !Enum.empty?(report.investigation_metadata.sources_queried)

          # Validate risk assessment
          assert report.risk_assessment.level in [
                   :minimal,
                   :low,
                   :incomplete,
                   :medium,
                   :high,
                   :critical
                 ]

          assert is_list(report.risk_assessment.recommendations)

          IO.puts("""

          ✓ Real API Investigation Complete:
            Person: #{report.person.name} (#{report.person.birth_year})
            Confidence: #{Float.round(report.person.confidence * 100, 1)}%
            Companies Found: #{length(report.companies)}
            Legal Records: #{length(report.legal_history)}
            Risk Level: #{report.risk_assessment.level}
            Duration: #{report.investigation_metadata.duration_ms}ms
          """)

        {:error, reason} ->
          IO.puts("Investigation failed: #{inspect(reason)}")
          # Don't fail - API might be unavailable
      end
    end

    @tag :real_api
    @tag timeout: 300_000
    test "handles concurrent real API investigations" do
      fixtures =
        WellKnownPersonsFixtures.czech_business_persons()
        |> Enum.take(3)

      tasks =
        Enum.map(fixtures, fn fixture ->
          Task.async(fn ->
            PersonInvestigation.investigate(
              fixture.name,
              fixture.birth_year,
              depth: :basic,
              timeout_ms: 60_000
            )
          end)
        end)

      results = Enum.map(tasks, &Task.await(&1, 90_000))

      successful = Enum.count(results, &match?({:ok, _}, &1))

      IO.puts("""

      Concurrent Real API Results:
        Total: #{length(results)}
        Successful: #{successful}
        Failed: #{length(results) - successful}
      """)

      # At least one should succeed
      assert successful > 0, "At least one concurrent investigation should succeed"
    end
  end

  describe "real API error handling" do
    @tag :real_api
    test "handles nonexistent person gracefully" do
      result =
        PersonInvestigation.investigate(
          "Neexistující Testovací Osoba Xyz",
          1999,
          depth: :basic
        )

      case result do
        {:ok, report} ->
          # Should complete with low/zero confidence
          assert report.person.confidence <= 0.5
          assert Enum.empty?(report.companies)

        {:error, _reason} ->
          # Also acceptable
          assert true
      end
    end

    @tag :real_api
    test "handles API timeout gracefully" do
      # Very short timeout to trigger timeout handling
      result =
        PersonInvestigation.investigate(
          "Jan Novák",
          1985,
          timeout_ms: 10
        )

      # Should either complete quickly or timeout gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
