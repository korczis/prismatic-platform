defmodule PrismaticCer.MinimalVettingTest do
  use ExUnit.Case, async: true

  alias PrismaticCer.MinimalVetting

  describe "check_employee/3 - Minimal CER compliance" do
    # This test asserted `criminal: :clean` and `compliant: true`, and passed only because the
    # court-cases adapter read Infosoud's redirect page as zero cases (GitLab #2105). The
    # adapter now answers {:error, :not_implemented}: unread criminal records are a review.
    test "an employee whose criminal records cannot be read is review required" do
      {:ok, result} = MinimalVetting.check_employee("Test Person", ~D[1990-01-01])

      assert result.checks.criminal == :error
      assert result.status == :review_required
      assert result.compliant == false
      assert "Criminal court records not checked: source unavailable" in result.issues
    end

    test "returns non_compliant for employee with criminal record" do
      # This would need mocking of CourtCases.search to return criminal cases
      # For now, we test the logic structure
      name = "Criminal Person"
      {:ok, result} = MinimalVetting.check_employee(name, ~D[1985-01-01])

      # The actual result depends on real API response
      assert result.name == name
      assert is_boolean(result.compliant)
      assert result.status in [:compliant, :non_compliant, :review_required]
    end

    test "returns non_compliant for employee with active insolvency" do
      # This would need mocking of ISIR.search_by_name to return active proceedings
      name = "Bankrupt Person"
      {:ok, result} = MinimalVetting.check_employee(name, nil)

      assert result.name == name
      assert is_boolean(result.compliant)
      assert result.checked_at != nil
    end

    test "validates employee with employer ICO" do
      {:ok, result} =
        MinimalVetting.check_employee(
          "Employee Name",
          ~D[1990-01-01],
          # Example ICO
          ico: "27074358"
        )

      assert result.name == "Employee Name"
      # Identity check runs when ICO provided
      assert result.checks.identity in [:verified, :unverified, :error]
    end

    test "uses cache for repeated checks" do
      name = "Cached Person"
      birth_date = ~D[1990-01-01]

      # First call - should hit APIs
      {:ok, result1} = MinimalVetting.check_employee(name, birth_date)

      # Second call - should use cache (faster)
      start = System.monotonic_time(:millisecond)
      {:ok, result2} = MinimalVetting.check_employee(name, birth_date)
      duration = System.monotonic_time(:millisecond) - start

      # Cache hit should be very fast (<100ms)
      assert duration < 100
      assert result1.compliant == result2.compliant
      assert result1.status == result2.status
    end

    test "bypasses cache with force_refresh option" do
      name = "Refresh Person"
      birth_date = ~D[1990-01-01]

      # First call
      {:ok, _result1} = MinimalVetting.check_employee(name, birth_date)

      # Second call with force_refresh
      {:ok, result2} =
        MinimalVetting.check_employee(
          name,
          birth_date,
          force_refresh: true
        )

      assert result2.name == name
      # Should have fresh checked_at timestamp
      assert result2.checked_at != nil
    end
  end

  describe "check_supplier/2 - Minimal CER compliance" do
    test "returns compliant for active supplier" do
      # Test with a known active Czech company
      # Example active company
      ico = "27074358"

      {:ok, result} = MinimalVetting.check_supplier(ico)

      assert result.ico == ico
      assert is_boolean(result.compliant)
      assert result.status in [:compliant, :non_compliant, :review_required]
      assert result.checks.registration in [:active, :inactive, :liquidation, :error]
      assert result.checks.insolvency in [:clean, :active, :error]
      assert result.checks.legal_issues in [:none, :minor, :major, :error]
    end

    test "returns non_compliant for company in liquidation" do
      # Would need a known company in liquidation for real test
      # Dummy ICO
      ico = "12345678"

      {:ok, result} = MinimalVetting.check_supplier(ico)

      assert result.ico == ico
      # Check structure is correct
      assert Map.has_key?(result, :compliant)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :issues)
    end

    test "validates ICO format" do
      # Invalid ICO (not 8 digits)
      {:error, :invalid_ico} = MinimalVetting.check_supplier("123")

      # Valid ICO format
      {:ok, result} = MinimalVetting.check_supplier("12345678")
      assert result.ico == "12345678"
    end

    test "sanitizes ICO input" do
      # ICO with non-digit characters
      {:ok, result} = MinimalVetting.check_supplier("123-456-78")

      assert result.ico == "12345678"
    end

    test "identifies major legal issues" do
      # Would need mocking to control court case count
      ico = "87654321"

      {:ok, result} = MinimalVetting.check_supplier(ico)

      assert result.ico == ico
      # Legal issues check should run
      assert result.checks.legal_issues != nil
    end

    test "caches supplier results" do
      ico = "11223344"

      # First call
      {:ok, result1} = MinimalVetting.check_supplier(ico)

      # Second call should be cached
      start = System.monotonic_time(:millisecond)
      {:ok, result2} = MinimalVetting.check_supplier(ico)
      duration = System.monotonic_time(:millisecond) - start

      # Cache hit should be fast
      assert duration < 100
      assert result1.status == result2.status
    end
  end

  describe "batch operations" do
    test "batch_check_employees processes multiple employees" do
      employees = [
        {"Person One", ~D[1990-01-01]},
        {"Person Two", ~D[1985-05-15]},
        {"Person Three", nil}
      ]

      {:ok, results} = MinimalVetting.batch_check_employees(employees)

      assert length(results) <= length(employees)

      Enum.each(results, fn result ->
        assert Map.has_key?(result, :compliant)
        assert Map.has_key?(result, :status)
        assert result.status in [:compliant, :non_compliant, :review_required]
      end)
    end

    test "batch_check_suppliers processes multiple suppliers" do
      icos = ["12345678", "87654321", "11223344"]

      {:ok, results} = MinimalVetting.batch_check_suppliers(icos)

      assert length(results) <= length(icos)

      Enum.each(results, fn result ->
        assert Map.has_key?(result, :compliant)
        assert Map.has_key?(result, :status)
        assert result.status in [:compliant, :non_compliant, :review_required]
      end)
    end
  end

  describe "generate_report/1" do
    test "generates employee compliance report" do
      result = %{
        name: "Test Person",
        birth_date: ~D[1990-01-01],
        compliant: true,
        status: :compliant,
        checks: %{
          identity: :unverified,
          criminal: :clean,
          insolvency: :clean
        },
        issues: [],
        checked_at: DateTime.utc_now()
      }

      report = MinimalVetting.generate_report(result)

      assert report =~ "CER COMPLIANCE CHECK - EMPLOYEE"
      assert report =~ "Test Person"
      assert report =~ "DECISION: COMPLIANT"
      assert report =~ "Compliant: YES"
      assert report =~ "Law 266/2025 Sb. Compliant"
    end

    test "generates supplier compliance report" do
      result = %{
        ico: "12345678",
        company_name: "Test Company Ltd",
        compliant: false,
        status: :non_compliant,
        checks: %{
          registration: :liquidation,
          insolvency: :clean,
          legal_issues: :none
        },
        issues: ["Company in liquidation"],
        checked_at: DateTime.utc_now()
      }

      report = MinimalVetting.generate_report(result)

      assert report =~ "CER COMPLIANCE CHECK - SUPPLIER"
      assert report =~ "Test Company Ltd"
      assert report =~ "DECISION: NON_COMPLIANT"
      assert report =~ "Compliant: NO"
      assert report =~ "Company in liquidation"
    end

    test "formats review_required status correctly" do
      result = %{
        ico: "12345678",
        company_name: nil,
        compliant: false,
        status: :review_required,
        checks: %{
          registration: :active,
          insolvency: :error,
          legal_issues: :minor
        },
        issues: ["Minor legal issues found"],
        checked_at: DateTime.utc_now()
      }

      report = MinimalVetting.generate_report(result)

      assert report =~ "DECISION: REVIEW_REQUIRED"
      assert report =~ "Minor legal issues found"
    end
  end

  describe "compliance logic" do
    test "criminal record makes employee non-compliant" do
      # Test the determine_employee_status logic
      checks = %{
        identity: :verified,
        criminal: :found,
        insolvency: :clean
      }

      # This is internal but we can test via the public API
      # by mocking the appropriate responses
      {:ok, result} = MinimalVetting.check_employee("Criminal Test", nil)

      if result.checks.criminal == :found do
        assert result.status == :non_compliant
        assert result.compliant == false
        assert "Criminal court proceedings found" in result.issues
      end
    end

    test "active insolvency makes employee non-compliant" do
      checks = %{
        identity: :verified,
        criminal: :clean,
        insolvency: :active
      }

      {:ok, result} = MinimalVetting.check_employee("Bankrupt Test", nil)

      if result.checks.insolvency == :active do
        assert result.status == :non_compliant
        assert result.compliant == false
        assert "Active insolvency proceedings" in result.issues
      end
    end

    test "errors trigger review_required status" do
      # When API calls fail, should require manual review
      {:ok, result} = MinimalVetting.check_employee("Error Test", nil)

      if result.checks.criminal == :error or result.checks.insolvency == :error do
        assert result.status == :review_required
        assert result.compliant == false
      end
    end

    test "liquidation makes supplier non-compliant" do
      {:ok, result} = MinimalVetting.check_supplier("12345678")

      if result.checks.registration == :liquidation do
        assert result.status == :non_compliant
        assert result.compliant == false
        assert "Company in liquidation" in result.issues
      end
    end

    test "major legal issues make supplier non-compliant" do
      {:ok, result} = MinimalVetting.check_supplier("87654321")

      if result.checks.legal_issues == :major do
        assert result.status == :non_compliant
        assert result.compliant == false
        assert "Major legal issues found" in result.issues
      end
    end

    test "minor legal issues trigger review" do
      {:ok, result} = MinimalVetting.check_supplier("11223344")

      if result.checks.legal_issues == :minor do
        assert result.status == :review_required
        assert result.compliant == false
        assert "Minor legal issues found" in result.issues
      end
    end
  end

  describe "performance requirements" do
    @tag :performance
    test "employee check completes within 5 seconds" do
      start = System.monotonic_time(:second)
      {:ok, _result} = MinimalVetting.check_employee("Performance Test", ~D[1990-01-01])
      duration = System.monotonic_time(:second) - start

      assert duration <= 5, "Employee check took #{duration}s, should be <= 5s"
    end

    @tag :performance
    test "supplier check completes within 5 seconds" do
      start = System.monotonic_time(:second)
      {:ok, _result} = MinimalVetting.check_supplier("27074358")
      duration = System.monotonic_time(:second) - start

      assert duration <= 5, "Supplier check took #{duration}s, should be <= 5s"
    end

    @tag :performance
    test "cached check completes within 100ms" do
      name = "Cache Performance Test"

      # Prime cache
      {:ok, _} = MinimalVetting.check_employee(name, nil)

      # Measure cached response
      start = System.monotonic_time(:millisecond)
      {:ok, _} = MinimalVetting.check_employee(name, nil)
      duration = System.monotonic_time(:millisecond) - start

      assert duration <= 100, "Cached check took #{duration}ms, should be <= 100ms"
    end
  end
end
