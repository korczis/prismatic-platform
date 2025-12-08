defmodule PrismaticCer.Test.Fixtures do
  @moduledoc """
  Centralized well-known test fixtures for CER testing.

  ARCHER SUPREME MYCELIAL PATTERN - One source of truth for all test data.
  All tests MUST use these fixtures for consistency and maintainability.

  ## Usage

      use PrismaticCer.Test.Fixtures

      test "something with ICO" do
        result = vet_supplier(@well_known_ico)
        assert result.ico == @well_known_ico
      end
  """

  @doc """
  Well-known Czech company ICOs for testing.

  All ICOs are real, valid Czech company identifiers verified in public registries.
  """

  # Primary test ICO - Futuretics s.r.o. (exists in prod)
  @well_known_ico "05207321"
  @well_known_company_name "Futuretics s.r.o."

  # Secondary test ICO - Another real company for multi-company tests
  @secondary_ico "28536495"
  @secondary_company_name "Test Company s.r.o."

  # ICO with known insolvency (for negative testing)
  @insolvent_ico "12345678"  # Synthetic ICO for insolvency tests
  @insolvent_company_name "Insolvent Test s.r.o."

  # ICO with complex ownership structure
  @complex_ownership_ico "27074358"
  @complex_ownership_company_name "Complex Ownership s.r.o."

  # ICO for minimal risk testing
  @minimal_risk_ico "05207321"  # Same as well_known (low/minimal risk)
  @minimal_risk_company_name "Futuretics s.r.o."

  # ICO for high risk testing
  @high_risk_ico "99999999"  # Synthetic high-risk ICO
  @high_risk_company_name "High Risk Company s.r.o."

  # ICO for sanctions testing
  @sanctioned_ico "88888888"  # Synthetic sanctioned entity
  @sanctioned_company_name "Sanctioned Entity s.r.o."

  # Non-existent ICO (for 404 testing)
  @nonexistent_ico "00000001"

  @doc """
  Test person data for employee screening tests.
  """
  @test_person_name "Jan Novak"
  @test_person_birth_date {1985, 3, 15}
  @test_person_email "jan.novak@example.cz"

  @doc """
  Batch of ICOs for concurrent/stress testing.
  """
  @batch_icos [
    "05207321",  # Futuretics
    "28536495",  # Secondary
    "27074358",  # Complex
    "12345678",  # Insolvent (synthetic)
    "11111111",  # Batch test 1 (synthetic)
    "22222222",  # Batch test 2 (synthetic)
    "33333333",  # Batch test 3 (synthetic)
    "44444444",  # Batch test 4 (synthetic)
    "55555555",  # Batch test 5 (synthetic)
    "66666666"   # Batch test 6 (synthetic)
  ]

  @doc """
  Report periods for compliance testing.
  """
  @current_year_period {{2025, 1, 1}, {2025, 12, 31}}
  @previous_year_period {{2024, 1, 1}, {2024, 12, 31}}
  @quarterly_period {{2025, 1, 1}, {2025, 3, 31}}

  defmacro __using__(_opts) do
    # Escape Date structs and tuples containing dates for proper AST injection
    test_person_birth_date = Macro.escape(@test_person_birth_date)
    current_year_period = Macro.escape(@current_year_period)
    previous_year_period = Macro.escape(@previous_year_period)
    quarterly_period = Macro.escape(@quarterly_period)

    quote do
      # Well-known ICOs
      @well_known_ico unquote(@well_known_ico)
      @well_known_company_name unquote(@well_known_company_name)

      @secondary_ico unquote(@secondary_ico)
      @secondary_company_name unquote(@secondary_company_name)

      @insolvent_ico unquote(@insolvent_ico)
      @insolvent_company_name unquote(@insolvent_company_name)

      @complex_ownership_ico unquote(@complex_ownership_ico)
      @complex_ownership_company_name unquote(@complex_ownership_company_name)

      @minimal_risk_ico unquote(@minimal_risk_ico)
      @minimal_risk_company_name unquote(@minimal_risk_company_name)

      @high_risk_ico unquote(@high_risk_ico)
      @high_risk_company_name unquote(@high_risk_company_name)

      @sanctioned_ico unquote(@sanctioned_ico)
      @sanctioned_company_name unquote(@sanctioned_company_name)

      @nonexistent_ico unquote(@nonexistent_ico)

      # Test person data
      @test_person_name unquote(@test_person_name)
      @test_person_birth_date unquote(test_person_birth_date)
      @test_person_email unquote(@test_person_email)

      # Batch ICOs
      @batch_icos unquote(@batch_icos)

      # Periods - using pre-escaped values
      @current_year_period unquote(current_year_period)
      @previous_year_period unquote(previous_year_period)
      @quarterly_period unquote(quarterly_period)

      # Helper functions
      defp random_ico, do: Enum.random(unquote(@batch_icos))

      defp valid_test_ico, do: unquote(@well_known_ico)

      defp invalid_test_ico, do: unquote(@nonexistent_ico)
    end
  end
end
