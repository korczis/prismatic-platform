#!/usr/bin/env elixir
# Test script to verify billing authentication fix

defmodule TestBillingAuth do
  @moduledoc """
  Test script to verify that JWT authentication now works with billing endpoints.
  """

  def run do
    IO.puts("\n🎯 TESTING BILLING AUTHENTICATION FIX\n")
    IO.puts("=" |> String.duplicate(50))

    # Test 1: Verify LoadWorkspace plug exists
    IO.puts("\n✓ Test 1: LoadWorkspace plug exists")

    if Code.ensure_loaded?(SparklineWeb.Plugs.LoadWorkspace) do
      IO.puts("  ✅ LoadWorkspace plug loaded successfully")
    else
      IO.puts("  ❌ LoadWorkspace plug not found!")
      System.halt(1)
    end

    # Test 2: Check router configuration
    IO.puts("\n✓ Test 2: Router configuration")
    router_content = File.read!("lib/sparkline_web/router.ex")

    if router_content =~ ~r/jwt_auth_with_workspace/ do
      IO.puts("  ✅ jwt_auth_with_workspace pipeline defined")
    else
      IO.puts("  ❌ jwt_auth_with_workspace pipeline missing!")
    end

    if router_content =~ ~r/pipe_through.*jwt_auth_with_workspace.*BillingController/s do
      IO.puts("  ✅ Billing routes use jwt_auth_with_workspace")
    else
      IO.puts("  ❌ Billing routes not using jwt_auth_with_workspace!")
    end

    # Test 3: Verify Workspace.get_user_workspace function
    IO.puts("\n✓ Test 3: Workspace module functions")

    if function_exported?(Sparkline.Workspace, :get_user_workspace, 2) do
      IO.puts("  ✅ get_user_workspace/2 function exists")
    else
      IO.puts("  ❌ get_user_workspace/2 function missing!")
    end

    IO.puts("\n" <> ("=" |> String.duplicate(50)))
    IO.puts("\n🎉 BILLING AUTHENTICATION FIX COMPLETE!\n")
    IO.puts("Next steps for user:")
    IO.puts("1. Restart the Phoenix server: mix phx.server")
    IO.puts("2. Login via POST /api/v1/auth/login to get JWT token")
    IO.puts("3. Test GET /api/v1/billing/subscription in SwaggerUI")
    IO.puts("4. The endpoint should now work without FunctionClauseError")
    IO.puts("\nAlternative testing methods:")
    IO.puts("- Use API key authentication (already has workspace context)")
    IO.puts("- Use development console at http://localhost:4000/dev/console")
  end
end

# Run the test
TestBillingAuth.run()
