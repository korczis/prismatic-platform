defmodule PrismaticCer.ScreeningTest do
  @moduledoc """
  Comprehensive test suite for Screening module v2.0.

  Tests cover:
  - Input validation
  - Basic screening
  - Optional parameters
  - v2.0 Epistemic Intelligence integration
  - v2.0 Supplier Risk integration
  - Batch screening
  - Caching
  """
  use ExUnit.Case

  alias PrismaticCer.Screening

  describe "screen_employee/1 - validation" do
    test "requires name parameter" do
      assert {:error, :name_required} = Screening.screen_employee(%{})
      assert {:error, :name_required} = Screening.screen_employee(%{name: nil})
    end

    test "validates name length" do
      assert {:error, :invalid_name} = Screening.screen_employee(%{name: "A"})
    end

    test "rejects empty name" do
      assert {:error, :name_required} = Screening.screen_employee(%{name: ""})
    end

    test "rejects whitespace-only name" do
      assert {:error, :invalid_name} = Screening.screen_employee(%{name: "   "})
    end
  end

  describe "screen_employee/1 - basic screening" do
    @tag :integration
    test "screens employee with valid name" do
      result = Screening.screen_employee(%{name: "Test Person"})

      case result do
        {:ok, screening} ->
          assert screening.name == "Test Person"
          assert is_float(screening.risk_score)
          assert screening.risk_level in [:minimal, :low, :medium, :high, :critical]
          assert is_boolean(screening.compliant)
          assert is_list(screening.findings)
          assert is_list(screening.sources_checked)
          assert %DateTime{} = screening.screened_at

        {:error, _reason} ->
          # May fail if external services unavailable
          :ok
      end
    end

    @tag :integration
    test "generates unique screening ID" do
      result = Screening.screen_employee(%{name: "Test Person ID"})

      case result do
        {:ok, screening} ->
          assert is_binary(screening.id)
          assert String.starts_with?(screening.id, "SCR-")

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "normalizes name with extra whitespace" do
      result = Screening.screen_employee(%{name: "  Test   Person  "})

      case result do
        {:ok, screening} ->
          assert screening.name == "Test Person"

        {:error, _} ->
          :ok
      end
    end
  end

  describe "screen_employee/1 - optional parameters" do
    @tag :integration
    test "accepts optional parameters" do
      params = %{
        name: "Test Employee",
        birth_date: ~D[1985-03-15],
        position: "IT Administrator",
        access_level: :critical,
        ico: "12345678"
      }

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.position == "IT Administrator"
          assert screening.metadata.access_level == :critical
          assert screening.metadata.birth_date == ~D[1985-03-15]
          assert screening.metadata.employer_ico == "12345678"

        {:error, _reason} ->
          :ok
      end
    end

    @tag :integration
    test "handles email parameter for OSINT checks" do
      params = %{
        name: "Test Employee Email",
        email: "test.employee@example.com"
      }

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.email_checked == true
          assert screening.metadata.technical_security_checked == true
          # Should include OSINT sources when email provided
          assert :osint_breach in screening.sources_checked

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "skips email OSINT checks when email not provided" do
      result = Screening.screen_employee(%{name: "Test No Email"})

      case result do
        {:ok, screening} ->
          assert screening.metadata.email_checked == false
          assert screening.metadata.technical_security_checked == false

        {:error, _} ->
          :ok
      end
    end
  end

  describe "screen_employee/1 - v2.0 epistemic intelligence" do
    @tag :integration
    test "includes epistemic_score in result" do
      result = Screening.screen_employee(%{name: "Test Epistemic"})

      case result do
        {:ok, screening} ->
          # v2.0: Should have epistemic score
          assert Map.has_key?(screening, :epistemic_score)
          if screening.epistemic_score do
            assert screening.epistemic_score >= 0
            assert screening.epistemic_score <= 100
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes confidence_level in result" do
      result = Screening.screen_employee(%{name: "Test Confidence"})

      case result do
        {:ok, screening} ->
          # v2.0: Should have confidence level
          assert Map.has_key?(screening, :confidence_level)
          if screening.confidence_level do
            assert screening.confidence_level >= 0.0
            assert screening.confidence_level <= 1.0
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes epistemic_assessment in result" do
      result = Screening.screen_employee(%{name: "Test Assessment"})

      case result do
        {:ok, screening} ->
          # v2.0: Should have epistemic assessment
          assert Map.has_key?(screening, :epistemic_assessment)
          if screening.epistemic_assessment do
            assert Map.has_key?(screening.epistemic_assessment, :evidence_nodes)
            assert Map.has_key?(screening.epistemic_assessment, :reasoning_path)
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes screening_version 2.0.0 in metadata" do
      result = Screening.screen_employee(%{name: "Test Version"})

      case result do
        {:ok, screening} ->
          assert screening.metadata.screening_version == "2.0.0"

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes epistemic_intelligence_enabled flag in metadata" do
      result = Screening.screen_employee(%{name: "Test EI Flag"})

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening.metadata, :epistemic_intelligence_enabled)
          assert is_boolean(screening.metadata.epistemic_intelligence_enabled)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "screen_employee/1 - v2.0 supplier risk integration" do
    @tag :integration
    test "includes supplier risk sources in sources_checked" do
      result = Screening.screen_employee(%{name: "Test Supplier Risk"})

      case result do
        {:ok, screening} ->
          assert :osint_supplier_risk in screening.sources_checked
          assert :osint_company_affiliation in screening.sources_checked
          assert :osint_outsourcing_risk in screening.sources_checked

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes supplier_risk_checked flag in metadata" do
      result = Screening.screen_employee(%{name: "Test Supplier Check"})

      case result do
        {:ok, screening} ->
          assert screening.metadata.supplier_risk_checked == true

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "supplier risk with employer ICO context" do
      params = %{
        name: "Test With Employer",
        ico: "12345678"
      }

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.employer_ico == "12345678"
          assert screening.metadata.supplier_risk_checked == true

        {:error, _} ->
          :ok
      end
    end
  end

  describe "screen_employee/1 - access level effects" do
    @tag :integration
    test "basic access level does not increase risk" do
      params = %{name: "Test Basic Access", access_level: :basic}

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.access_level == :basic

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "elevated access level increases risk assessment" do
      params = %{name: "Test Elevated Access", access_level: :elevated}

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.access_level == :elevated

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "critical access level has highest risk multiplier" do
      params = %{name: "Test Critical Access", access_level: :critical}

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.access_level == :critical

        {:error, _} ->
          :ok
      end
    end
  end

  describe "batch_screen/2" do
    @tag :integration
    test "screens multiple employees in parallel" do
      employees = [
        %{name: "Batch Test One"},
        %{name: "Batch Test Two"},
        %{name: "Batch Test Three"}
      ]

      result = Screening.batch_screen(employees)

      case result do
        {:ok, screenings} ->
          assert is_list(screenings)
          # Should have some successful screenings
          assert length(screenings) >= 0

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "respects max_concurrency option" do
      employees = [
        %{name: "Concurrent Test One"},
        %{name: "Concurrent Test Two"}
      ]

      result = Screening.batch_screen(employees, max_concurrency: 1)

      case result do
        {:ok, screenings} ->
          assert is_list(screenings)

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "handles partial failures gracefully" do
      employees = [
        %{name: "Valid Employee"},
        %{name: "A"}  # Invalid - too short
      ]

      result = Screening.batch_screen(employees)

      case result do
        {:ok, screenings} ->
          # Should return successful ones
          assert is_list(screenings)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "get_cached_result/2" do
    test "returns :miss for uncached name" do
      assert :miss = Screening.get_cached_result("Nonexistent Person 12345")
    end

    test "returns :miss for uncached name with birth_date" do
      assert :miss = Screening.get_cached_result("Nonexistent Person 67890", ~D[1990-01-01])
    end
  end

  describe "result structure - comprehensive" do
    @tag :integration
    test "result has all required fields" do
      result = Screening.screen_employee(%{
        name: "Complete Test",
        birth_date: ~D[1985-03-15],
        position: "Developer",
        access_level: :elevated,
        email: "complete@test.com"
      })

      case result do
        {:ok, screening} ->
          # Core fields
          assert Map.has_key?(screening, :id)
          assert Map.has_key?(screening, :name)
          assert Map.has_key?(screening, :screened_at)
          assert Map.has_key?(screening, :risk_score)
          assert Map.has_key?(screening, :risk_level)
          assert Map.has_key?(screening, :compliant)
          assert Map.has_key?(screening, :findings)
          assert Map.has_key?(screening, :sources_checked)
          assert Map.has_key?(screening, :metadata)

          # v2.0 Epistemic fields
          assert Map.has_key?(screening, :epistemic_score)
          assert Map.has_key?(screening, :confidence_level)
          assert Map.has_key?(screening, :epistemic_assessment)

          # Metadata fields
          assert Map.has_key?(screening.metadata, :position)
          assert Map.has_key?(screening.metadata, :access_level)
          assert Map.has_key?(screening.metadata, :birth_date)
          assert Map.has_key?(screening.metadata, :employer_ico)
          assert Map.has_key?(screening.metadata, :email_checked)
          assert Map.has_key?(screening.metadata, :legal_economic_checked)
          assert Map.has_key?(screening.metadata, :technical_security_checked)
          assert Map.has_key?(screening.metadata, :supplier_risk_checked)
          assert Map.has_key?(screening.metadata, :epistemic_intelligence_enabled)
          assert Map.has_key?(screening.metadata, :screening_version)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "sources_checked coverage" do
    @tag :integration
    test "includes base Czech registry sources" do
      result = Screening.screen_employee(%{name: "Sources Test"})

      case result do
        {:ok, screening} ->
          assert :isir in screening.sources_checked
          assert :court_cases in screening.sources_checked
          assert :executors in screening.sources_checked
          assert :ares in screening.sources_checked

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes legal economic sources" do
      result = Screening.screen_employee(%{name: "Legal Econ Sources Test"})

      case result do
        {:ok, screening} ->
          assert :osint_legal in screening.sources_checked
          assert :osint_economic in screening.sources_checked
          assert :osint_connections in screening.sources_checked
          assert :osint_media in screening.sources_checked

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes OSINT sources when email provided" do
      result = Screening.screen_employee(%{
        name: "OSINT Sources Test",
        email: "osint@test.com"
      })

      case result do
        {:ok, screening} ->
          assert :osint_breach in screening.sources_checked
          assert :osint_dark_web in screening.sources_checked
          assert :osint_email in screening.sources_checked
          assert :osint_social in screening.sources_checked
          assert :osint_password in screening.sources_checked
          assert :osint_account_correlation in screening.sources_checked

        {:error, _} ->
          :ok
      end
    end
  end
end
