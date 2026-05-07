defmodule RouteTestingSupreme.TestNamingTest do
  @moduledoc """
  🧪 ARCHER SUPREME - Test Naming Unit Test

  Unit tests for the TestNaming module to ensure proper naming conventions.
  """

  use ExUnit.Case, async: true
  alias RouteTestingSupreme.TestNaming

  @moduletag :unit
  @moduletag :test_naming

  describe "test file naming" do
    test "context_test_file generates correct names" do
      assert TestNaming.context_test_file("UserContext") == "usercontext_test.exs"
      assert TestNaming.context_test_file("PrismaticWeb.AdminContext") == "admincontext_test.exs"
    end

    test "api_integration_test_file generates correct names" do
      assert TestNaming.api_integration_test_file("UserController") == "user_api_integration_test.exs"
      assert TestNaming.api_integration_test_file("OsintController") == "osint_api_integration_test.exs"
    end

    test "liveview_test_file generates correct names" do
      assert TestNaming.liveview_test_file("DashboardLive") == "dashboard_ui_test.exs"
      assert TestNaming.liveview_test_file("OsintLive") == "osint_ui_test.exs"
    end

    test "performance_test_file generates correct names" do
      assert TestNaming.performance_test_file("ApiController") == "apicontroller_performance_test.exs"
      assert TestNaming.performance_test_file("Dashboard") == "dashboard_performance_test.exs"
    end

    test "security_test_file generates correct names" do
      assert TestNaming.security_test_file("AuthController") == "authcontroller_security_test.exs"
      assert TestNaming.security_test_file("UserApi") == "userapi_security_test.exs"
    end
  end

  describe "test module naming" do
    test "test_module_name generates correct module names" do
      assert TestNaming.test_module_name("UserContext", :unit) == "UserContextTest"
      assert TestNaming.test_module_name("UserController", :integration) == "UserControllerIntegrationTest"
      assert TestNaming.test_module_name("DashboardLive", :ui) == "DashboardLiveUITest"
      assert TestNaming.test_module_name("UserJourney", :e2e) == "UserJourneyE2ETest"
      assert TestNaming.test_module_name("ApiController", :performance) == "ApiControllerPerformanceTest"
      assert TestNaming.test_module_name("AuthFlow", :security) == "AuthFlowSecurityTest"
    end

    test "test_module_name with subcategories" do
      assert TestNaming.test_module_name("UserController", :integration, :api) == "UserControllerApiIntegrationTest"
      assert TestNaming.test_module_name("Dashboard", :ui, :components) == "DashboardComponentsUITest"
      assert TestNaming.test_module_name("AuthFlow", :security, :auth) == "AuthFlowAuthSecurityTest"
    end
  end

  describe "test function naming" do
    test "test_function_name generates correct function names" do
      assert TestNaming.test_function_name(:unit, "create_user", "with valid params", "returns success") ==
        "test \"create_user with valid params returns success\""

      assert TestNaming.test_function_name(:integration, "user_registration", "happy path", "completes successfully") ==
        "test \"integration: user_registration happy path completes successfully\""

      assert TestNaming.test_function_name(:ui, "dashboard_load", "with data", "displays correctly") ==
        "test \"ui: dashboard_load with data displays correctly\""

      assert TestNaming.test_function_name(:e2e, "complete_investigation", "end-to-end flow", "succeeds") ==
        "test \"e2e: complete_investigation end-to-end flow succeeds\""

      assert TestNaming.test_function_name(:performance, "api_call", "high load", "responds within SLA") ==
        "test \"perf: api_call under high load responds within SLA\""

      assert TestNaming.test_function_name(:security, "SQL injection", "malicious input", "blocked") ==
        "test \"sec: SQL injection malicious input is blocked\""
    end
  end

  describe "naming convention validation" do
    test "follows_convention? validates unit test conventions" do
      assert TestNaming.follows_convention?("test/unit/contexts/user_context_test.exs", :unit) == true
      assert TestNaming.follows_convention?("test/unit/schemas/user_test.exs", :unit) == true
      assert TestNaming.follows_convention?("test/unit/utilities/helper_test.exs", :unit) == true

      # Should fail for wrong category
      assert TestNaming.follows_convention?("test/integration/api/user_test.exs", :unit) == false
      # Should fail for missing _test suffix
      assert TestNaming.follows_convention?("test/unit/contexts/user_context.exs", :unit) == false
    end

    test "follows_convention? validates integration test conventions" do
      assert TestNaming.follows_convention?("test/integration/api/user_integration_test.exs", :integration) == true
      assert TestNaming.follows_convention?("test/integration/workflows/signup_integration_test.exs", :integration) == true

      # Should fail without integration in name
      assert TestNaming.follows_convention?("test/integration/api/user_test.exs", :integration) == false
    end

    test "follows_convention? validates ui test conventions" do
      assert TestNaming.follows_convention?("test/ui/pages/dashboard_ui_test.exs", :ui) == true
      assert TestNaming.follows_convention?("test/ui/components/button_ui_test.exs", :ui) == true

      # Should fail without ui in name
      assert TestNaming.follows_convention?("test/ui/pages/dashboard_test.exs", :ui) == false
    end

    test "follows_convention? validates e2e test conventions" do
      assert TestNaming.follows_convention?("test/e2e/user_journeys/signup_e2e_test.exs", :e2e) == true
      assert TestNaming.follows_convention?("test/e2e/critical_paths/payment_e2e_test.exs", :e2e) == true

      # Should fail without e2e in name
      assert TestNaming.follows_convention?("test/e2e/user_journeys/signup_test.exs", :e2e) == false
    end

    test "follows_convention? validates performance test conventions" do
      assert TestNaming.follows_convention?("test/performance/load/api_performance_test.exs", :performance) == true
      assert TestNaming.follows_convention?("test/performance/stress/db_performance_test.exs", :performance) == true

      # Should fail without performance in name
      assert TestNaming.follows_convention?("test/performance/load/api_test.exs", :performance) == false
    end

    test "follows_convention? validates security test conventions" do
      assert TestNaming.follows_convention?("test/security/auth/login_security_test.exs", :security) == true
      assert TestNaming.follows_convention?("test/security/injection/sql_security_test.exs", :security) == true

      # Should fail without security in name
      assert TestNaming.follows_convention?("test/security/auth/login_test.exs", :security) == false
    end
  end

  describe "naming suggestion" do
    test "suggest_correct_name provides correct suggestions" do
      # Unit test suggestions
      assert TestNaming.suggest_correct_name("test/unit/contexts/user_context.exs") ==
        "test/unit/contexts/user_context_test.exs"

      # Integration test suggestions
      assert TestNaming.suggest_correct_name("test/integration/api/user_test.exs") ==
        "test/integration/api/user_integration_test.exs"

      # UI test suggestions
      assert TestNaming.suggest_correct_name("test/ui/pages/dashboard_test.exs") ==
        "test/ui/pages/dashboard_ui_test.exs"

      # E2E test suggestions
      assert TestNaming.suggest_correct_name("test/e2e/user_journeys/signup_test.exs") ==
        "test/e2e/user_journeys/signup_e2e_test.exs"

      # Performance test suggestions
      assert TestNaming.suggest_correct_name("test/performance/load/api_test.exs") ==
        "test/performance/load/api_performance_test.exs"

      # Security test suggestions
      assert TestNaming.suggest_correct_name("test/security/auth/login_test.exs") ==
        "test/security/auth/login_security_test.exs"
    end
  end

  describe "hierarchical structure generation" do
    test "generate_test_file_structure creates complete structure" do
      module_info = %{
        module: "UserContext",
        type: :context
      }

      structure = TestNaming.generate_test_file_structure(module_info)

      assert structure.unit.file_path == "test/unit/contexts/usercontext_test.exs"
      assert structure.unit.module_name == "UserContextTest"
      assert structure.unit.subcategory == :contexts

      assert structure.integration.file_path == "test/integration/cross_domain/usercontext_integration_test.exs"
      assert structure.integration.module_name == "UserContextIntegrationTest"
    end
  end

  describe "project naming consistency" do
    test "validate_project_naming_consistency checks existing files" do
      # This test would normally check real files, but we'll test the logic
      consistency_report = TestNaming.validate_project_naming_consistency()

      assert Map.has_key?(consistency_report, :total_files)
      assert Map.has_key?(consistency_report, :violations)
      assert Map.has_key?(consistency_report, :compliance_rate)
      assert is_number(consistency_report.compliance_rate)
    end
  end
end
