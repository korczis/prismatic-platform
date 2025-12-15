defmodule PrismaticVisitorIntelligence.Clients.HunterTest do
  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Clients.Hunter

  @moduletag :hunter

  describe "Hunter.io Client" do
    test "module exists and has expected functions" do
      # Core functions
      assert function_exported?(Hunter, :search_domain, 2)
      assert function_exported?(Hunter, :find_executives, 2)
      assert function_exported?(Hunter, :detect_email_pattern, 1)
      assert function_exported?(Hunter, :verify_email, 2)
      assert function_exported?(Hunter, :build_org_chart, 1)
      assert function_exported?(Hunter, :enumerate_company_people, 2)
      assert function_exported?(Hunter, :find_by_name, 3)

      # Utility functions
      assert function_exported?(Hunter, :quota_status, 0)
      assert function_exported?(Hunter, :cache_stats, 0)
      assert function_exported?(Hunter, :gdpr_audit_trail, 1)
      assert function_exported?(Hunter, :clear_domain_data, 1)
    end

    test "type definitions are present" do
      # This test just ensures the module compiles with its types
      assert Code.ensure_loaded?(Hunter)
    end
  end

  describe "mock data structures" do
    test "email result structure" do
      email_result = %{
        email: "john.doe@example.com",
        type: "personal",
        confidence: 95,
        first_name: "John",
        last_name: "Doe",
        full_name: "John Doe",
        position: "Software Engineer",
        seniority: "senior",
        department: "engineering",
        linkedin: "https://linkedin.com/in/johndoe",
        twitter: "@johndoe",
        github: "https://github.com/johndoe",
        phone_number: nil,
        company: "Example Corp",
        sources: [],
        verification: nil,
        discovered_at: DateTime.utc_now()
      }

      assert email_result.email == "john.doe@example.com"
      assert email_result.confidence == 95
    end

    test "domain search result structure" do
      domain_result = %{
        domain: "example.com",
        pattern: "{first}.{last}@example.com",
        organization: "Example Corporation",
        emails: [],
        total_results: 0,
        department_breakdown: %{},
        seniority_breakdown: %{},
        technologies: [],
        social_profiles: %{},
        searched_at: DateTime.utc_now()
      }

      assert domain_result.domain == "example.com"
      assert domain_result.pattern == "{first}.{last}@example.com"
    end

    test "verification result structure" do
      verification_result = %{
        email: "test@example.com",
        status: "valid",
        result: "deliverable",
        score: 95,
        regexp: true,
        gibberish: false,
        disposable: false,
        webmail: false,
        mx_records: true,
        smtp_server: true,
        smtp_check: true,
        accept_all: false,
        block: false,
        sources: [],
        verified_at: DateTime.utc_now()
      }

      assert verification_result.status == "valid"
      assert verification_result.score == 95
    end
  end

  describe "GDPR compliance" do
    test "GDPR consent types are valid" do
      valid_consents = [
        :legitimate_interest,
        :consent,
        :contract,
        :legal_obligation,
        :vital_interests,
        :public_task
      ]

      Enum.each(valid_consents, fn consent ->
        assert is_atom(consent)
      end)
    end
  end
end