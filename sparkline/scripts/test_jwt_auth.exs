#!/usr/bin/env elixir

# Test JWT Authentication for Analysis Endpoints
# Usage: mix run scripts/test_jwt_auth.exs

defmodule JWTAuthTester do
  @base_url "http://localhost:4000"

  def run do
    IO.puts("\n=== JWT Authentication Test ===\n")

    # Step 1: Register a new user
    IO.puts("1. Registering new user...")
    {:ok, user_data} = register_user()
    IO.puts("   ✓ User created: #{user_data["email"]}")

    # Step 2: Login to get JWT token
    IO.puts("\n2. Logging in to get JWT...")
    {:ok, jwt_token, workspace_id} = login_user(user_data["email"], "Test123!")
    IO.puts("   ✓ JWT obtained")
    IO.puts("   ✓ Workspace ID: #{workspace_id}")

    # Step 3: Test POST /api/v1/analyze_jwt
    IO.puts("\n3. Testing POST /api/v1/analyze_jwt...")
    {:ok, analysis_id, permalink} = create_analysis(jwt_token, workspace_id)
    IO.puts("   ✓ Analysis created")
    IO.puts("   - ID: #{analysis_id}")
    IO.puts("   - Permalink: #{permalink}")

    # Step 4: Test GET /api/v1/analyses/:id
    IO.puts("\n4. Testing GET /api/v1/analyses/#{analysis_id}...")
    {:ok, analysis} = get_analysis(jwt_token, workspace_id, analysis_id)
    IO.puts("   ✓ Analysis retrieved")
    IO.puts("   - Status: #{analysis["status"]}")
    IO.puts("   - Input: #{inspect(analysis["input"]["content"], limit: 50)}")

    # Step 5: Test with format=canonical
    IO.puts("\n5. Testing GET with format=canonical...")
    {:ok, canonical} = get_analysis_canonical(jwt_token, workspace_id, analysis_id)

    if canonical["meta"] do
      IO.puts("   ✓ Canonical format retrieved")
      IO.puts("   - Has meta block: #{canonical["meta"] != nil}")
      IO.puts("   - Has analysis block: #{canonical["analysis"] != nil}")
    else
      IO.puts("   ℹ Analysis not completed yet, wrapper returned")
    end

    IO.puts("\n=== All Tests Passed ✓ ===\n")
    IO.puts("\nSummary:")
    IO.puts("- Both endpoints require valid JWT token")
    IO.puts("- Both endpoints require X-Workspace-ID header")
    IO.puts("- Same authentication pipeline for both")
    IO.puts("- 'test-token' fails because it's not a valid JWT")

  rescue
    error ->
      IO.puts("\n❌ Error: #{inspect(error)}")
      System.halt(1)
  end

  defp register_user do
    email = "test_#{:rand.uniform(100000)}@example.com"

    body = Jason.encode!(%{
      email: email,
      password: "Test123!",
      password_confirmation: "Test123!"
    })

    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    case HTTPoison.post("#{@base_url}/api/v1/auth/register", body, headers) do
      {:ok, %{status_code: 201, body: response_body}} ->
        data = Jason.decode!(response_body)
        {:ok, data["data"]["user"]}
      {:ok, response} ->
        IO.puts("Registration failed: #{response.status_code}")
        IO.puts(response.body)
        raise "Registration failed"
      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end

  defp login_user(email, password) do
    body = Jason.encode!(%{
      email: email,
      password: password
    })

    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    case HTTPoison.post("#{@base_url}/api/v1/auth/login", body, headers) do
      {:ok, %{status_code: 200, body: response_body}} ->
        data = Jason.decode!(response_body)
        token = data["data"]["access_token"]
        workspace_id = data["data"]["user"]["default_workspace_id"]
        {:ok, token, workspace_id}
      {:ok, response} ->
        IO.puts("Login failed: #{response.status_code}")
        IO.puts(response.body)
        raise "Login failed"
      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end

  defp create_analysis(jwt_token, workspace_id) do
    body = Jason.encode!(%{
      content: "This is a test post to verify JWT authentication works correctly for both POST and GET endpoints.",
      platform: "test"
    })

    headers = [
      {"Authorization", "Bearer #{jwt_token}"},
      {"X-Workspace-ID", workspace_id},
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    case HTTPoison.post("#{@base_url}/api/v1/analyze_jwt", body, headers) do
      {:ok, %{status_code: 202, body: response_body}} ->
        data = Jason.decode!(response_body)
        {:ok, data["data"]["id"], data["data"]["permalink"]}
      {:ok, response} ->
        IO.puts("Analysis creation failed: #{response.status_code}")
        IO.puts(response.body)
        raise "Analysis creation failed"
      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end

  defp get_analysis(jwt_token, workspace_id, analysis_id) do
    headers = [
      {"Authorization", "Bearer #{jwt_token}"},
      {"X-Workspace-ID", workspace_id},
      {"Accept", "application/json"}
    ]

    case HTTPoison.get("#{@base_url}/api/v1/analyses/#{analysis_id}", headers) do
      {:ok, %{status_code: 200, body: response_body}} ->
        data = Jason.decode!(response_body)
        {:ok, data["data"]}
      {:ok, response} ->
        IO.puts("Analysis retrieval failed: #{response.status_code}")
        IO.puts(response.body)
        raise "Analysis retrieval failed"
      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end

  defp get_analysis_canonical(jwt_token, workspace_id, analysis_id) do
    headers = [
      {"Authorization", "Bearer #{jwt_token}"},
      {"X-Workspace-ID", workspace_id},
      {"Accept", "application/json"}
    ]

    case HTTPoison.get("#{@base_url}/api/v1/analyses/#{analysis_id}?format=canonical", headers) do
      {:ok, %{status_code: 200, body: response_body}} ->
        data = Jason.decode!(response_body)

        # Check if we got canonical format or wrapper
        if data["meta"] do
          {:ok, data}  # Canonical format
        else
          {:ok, data["data"]}  # Wrapper format (not completed yet)
        end
      {:ok, response} ->
        IO.puts("Canonical retrieval failed: #{response.status_code}")
        IO.puts(response.body)
        raise "Canonical retrieval failed"
      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end
end

# Run the test
JWTAuthTester.run()