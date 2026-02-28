defmodule RouteTestingSupreme.TestNamingTest do
  @moduledoc """
  🧪 ARCHER SUPREME - Test Naming Unit Test

  Unit tests for the TestNaming module to ensure proper naming conventions.
  """

  use PrismaticWeb.ConnCase, async: true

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

      assert TestNaming.follows_convention?("test/integration/workflows/signup_integration_test.exs", :integration) ==
               true

      # Should fail without integration in name
      assert TestNaming.follows_convention?("test/integration/api/user_test.exs", :integration) == false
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
    end
  end
end
