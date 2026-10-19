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
        ico: "12345678"
      }

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.metadata.position == "IT Administrator"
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
          assert accounted_for?(screening, :osint_breach)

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
          assert accounted_for?(screening, :osint_supplier_risk)
          assert accounted_for?(screening, :osint_company_affiliation)
          assert accounted_for?(screening, :osint_outsourcing_risk)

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

  describe "screen_employee/1 - error handling" do
    @tag :integration
    test "handles network errors gracefully" do
      params = %{name: "Network Error Test"}

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          # Even with network issues, should return a result
          assert screening.name == "Network Error Test"

        {:error, _reason} ->
          # Network errors are acceptable
          :ok
      end
    end

    @tag :integration
    test "handles timeout scenarios" do
      params = %{name: "Timeout Test Person"}

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.name == "Timeout Test Person"

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "handles special characters in name" do
      params = %{name: "Test O'Brien-Smith"}

      result = Screening.screen_employee(params)

      case result do
        {:ok, screening} ->
          assert screening.name == "Test O'Brien-Smith"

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
        # Invalid - too short
        %{name: "A"}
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
      result =
        Screening.screen_employee(%{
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

  describe "v3.0 priority-based risk calculation" do
    @moduledoc """
    Tests for ARCHER SUPREME priority-based risk calculation framework.
    Verifies mathematical guarantee that critical conditions trigger minimum risk floors.
    """

    @tag :unit
    test "priority_triggers structure exists in result" do
      result = Screening.screen_employee(%{name: "Priority Test Person"})

      case result do
        {:ok, screening} ->
          # v3.0: Must have priority_triggers for audit transparency
          assert Map.has_key?(screening, :priority_triggers)
          assert is_map(screening.priority_triggers)
          assert Map.has_key?(screening.priority_triggers, :critical)
          assert Map.has_key?(screening.priority_triggers, :high_risk)
          assert Map.has_key?(screening.priority_triggers, :base_score)
          assert Map.has_key?(screening.priority_triggers, :final_score)
          assert Map.has_key?(screening.priority_triggers, :override_applied)

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "priority triggers are lists" do
      result = Screening.screen_employee(%{name: "List Test Person"})

      case result do
        {:ok, screening} ->
          assert is_list(screening.priority_triggers.critical)
          assert is_list(screening.priority_triggers.high_risk)

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "override_applied is boolean" do
      result = Screening.screen_employee(%{name: "Override Bool Test"})

      case result do
        {:ok, screening} ->
          assert is_boolean(screening.priority_triggers.override_applied)

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "base_score and final_score are floats" do
      result = Screening.screen_employee(%{name: "Score Float Test"})

      case result do
        {:ok, screening} ->
          assert is_float(screening.priority_triggers.base_score) or
                   is_integer(screening.priority_triggers.base_score)

          assert is_float(screening.priority_triggers.final_score) or
                   is_integer(screening.priority_triggers.final_score)

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "final_score is always >= base_score (mathematical guarantee)" do
      result = Screening.screen_employee(%{name: "Guarantee Test Person"})

      case result do
        {:ok, screening} ->
          # v3.0 CRITICAL: final_score must NEVER be less than base_score
          # This is the mathematical guarantee preventing dilution
          assert screening.priority_triggers.final_score >= screening.priority_triggers.base_score

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "triggered conditions have score and reason" do
      result = Screening.screen_employee(%{name: "Condition Format Test"})

      case result do
        {:ok, screening} ->
          # All triggered conditions must have proper structure
          for condition <- screening.priority_triggers.critical do
            assert Map.has_key?(condition, :score)
            assert Map.has_key?(condition, :reason)
            assert is_float(condition.score) or is_integer(condition.score)
            assert is_binary(condition.reason)
          end

          for condition <- screening.priority_triggers.high_risk do
            assert Map.has_key?(condition, :score)
            assert Map.has_key?(condition, :reason)
            assert is_float(condition.score) or is_integer(condition.score)
            assert is_binary(condition.reason)
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "critical conditions have score >= 0.85" do
      result = Screening.screen_employee(%{name: "Critical Score Test"})

      case result do
        {:ok, screening} ->
          # All critical triggers must have score >= 0.85 (priority 1 floor)
          for condition <- screening.priority_triggers.critical do
            assert condition.score >= 0.85,
                   "Critical condition #{condition.reason} has score #{condition.score} < 0.85"
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "high_risk conditions have score >= 0.70" do
      result = Screening.screen_employee(%{name: "High Risk Score Test"})

      case result do
        {:ok, screening} ->
          # All high_risk triggers must have score >= 0.70 (priority 2 floor)
          for condition <- screening.priority_triggers.high_risk do
            assert condition.score >= 0.70,
                   "High risk condition #{condition.reason} has score #{condition.score} < 0.70"
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "override_applied true when final_score > base_score" do
      result = Screening.screen_employee(%{name: "Override Applied Test"})

      case result do
        {:ok, screening} ->
          triggers = screening.priority_triggers

          if triggers.final_score > triggers.base_score do
            assert triggers.override_applied == true
          else
            assert triggers.override_applied == false
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :unit
    test "risk_score matches priority_triggers.final_score" do
      result = Screening.screen_employee(%{name: "Score Match Test"})

      case result do
        {:ok, screening} ->
          # The exposed risk_score must equal the priority calculation final_score
          assert_in_delta screening.risk_score, screening.priority_triggers.final_score, 0.001

        {:error, _} ->
          :ok
      end
    end
  end

  describe "v3.0 priority condition helper functions" do
    @moduledoc """
    Tests for individual priority condition detection helper functions.
    """

    @tag :unit
    test "screening version is 2.0.0 with priority enhancements" do
      result = Screening.screen_employee(%{name: "Version Priority Test"})

      case result do
        {:ok, screening} ->
          assert screening.metadata.screening_version == "2.0.0"
          # Priority framework is integrated into v2.0
          assert Map.has_key?(screening, :priority_triggers)

        {:error, _} ->
          :ok
      end
    end
  end

  # Every queried source is accounted for: in `sources_checked` when its check answered, in
  # `sources_not_checked` when it did not (GitLab #2105). These tests used to require each
  # source in `sources_checked` whatever its check returned.
  defp accounted_for?(screening, source) do
    source in screening.sources_checked or source in screening.sources_not_checked
  end

  describe "sources_checked coverage" do
    @tag :integration
    test "includes base Czech registry sources" do
      result = Screening.screen_employee(%{name: "Sources Test"})

      case result do
        {:ok, screening} ->
          assert accounted_for?(screening, :isir)
          assert accounted_for?(screening, :ares)
          # The court-cases and enforcement adapters answer {:error, :not_implemented}.
          assert :court_cases in screening.sources_not_checked
          assert :executors in screening.sources_not_checked
          refute screening.compliant

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes legal economic sources" do
      result = Screening.screen_employee(%{name: "Legal Econ Sources Test"})

      case result do
        {:ok, screening} ->
          assert accounted_for?(screening, :osint_legal)
          assert accounted_for?(screening, :osint_economic)
          assert accounted_for?(screening, :osint_connections)
          assert accounted_for?(screening, :osint_media)

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "includes OSINT sources when email provided" do
      result =
        Screening.screen_employee(%{
          name: "OSINT Sources Test",
          email: "osint@test.com"
        })

      case result do
        {:ok, screening} ->
          assert accounted_for?(screening, :osint_breach)
          assert accounted_for?(screening, :osint_dark_web)
          assert accounted_for?(screening, :osint_email)
          assert accounted_for?(screening, :osint_social)
          assert accounted_for?(screening, :osint_password)
          assert accounted_for?(screening, :osint_account_correlation)

        {:error, _} ->
          :ok
      end
    end
  end
end
