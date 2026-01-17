#!/usr/bin/env elixir
# ============================================================================
# ARCHER SUPREME - Final Analysis Output Automation Script (Elixir Version)
# ============================================================================
# Purpose: Automatically fetch final analysis output from Sparkline API
# No manual JWT handling, no Swagger UI, just results
#
# Usage:
#   BASE_URL=https://sparkline.fly.dev \
#   EMAIL=user@example.com \
#   PASSWORD=yourpassword \
#   TEXT="Your content to analyze" \
#   mix run scripts/fetch_analysis_output.exs
#
# Or directly with elixir:
#   BASE_URL=https://sparkline.fly.dev \
#   EMAIL=user@example.com \
#   PASSWORD=yourpassword \
#   TEXT="Your content to analyze" \
#   elixir scripts/fetch_analysis_output.exs
#
# Optional:
#   IMAGE_URL="https://example.com/image.jpg"  # For image analysis
#   PLATFORM="linkedin"                         # Default: twitter
#   INTERPRET="true"                           # For LLM interpretation
#
# Output files created:
#   - out/[env]_[timestamp]_login.json      # Login response
#   - out/[env]_[timestamp]_create.json     # Analysis creation response
#   - out/[env]_[timestamp]_poll_[N].json   # Each polling response
#   - out/[env]_final.json                  # FINAL RESULT (latest)
#   - out/[env]_[timestamp]_final.json      # FINAL RESULT (timestamped)
# ============================================================================

defmodule FetchAnalysisOutput do
  @poll_interval 2_000  # 2 seconds
  @max_attempts 30      # 60 seconds total

  def run do
    IO.puts """
    ============================================================================
    🏹 ARCHER SUPREME - Final Analysis Output Automation
    ============================================================================
    """

    # Get configuration from environment
    config = load_config()

    # Ensure output directory exists
    File.mkdir_p!("out")

    # Execute workflow
    config
    |> login()
    |> create_analysis()
    |> poll_for_completion()
    |> save_final_output()

    IO.puts """
    ============================================================================
    ✅ Mission Accomplished! Send #{config.env_name}_final.json to your team.
    ============================================================================
    """
  rescue
    error ->
      IO.puts "\n❌ Error: #{inspect(error)}"
      System.halt(1)
  end

  defp load_config do
    base_url = System.get_env("BASE_URL") || raise("BASE_URL environment variable required")
    email = System.get_env("EMAIL") || raise("EMAIL environment variable required")
    password = System.get_env("PASSWORD") || raise("PASSWORD environment variable required")
    text = System.get_env("TEXT") || raise("TEXT environment variable required")

    env_name = cond do
      String.contains?(base_url, "sparkline.fly.dev") -> "prod"
      String.contains?(base_url, "viral.expert") -> "staging"
      String.contains?(base_url, "localhost") -> "local"
      true -> "unknown"
    end

    timestamp = DateTime.utc_now() |> Calendar.strftime("%Y%m%d_%H%M%S")

    %{
      base_url: base_url,
      email: email,
      password: password,
      text: text,
      platform: System.get_env("PLATFORM") || "twitter",
      image_url: System.get_env("IMAGE_URL"),
      interpret: System.get_env("INTERPRET") || "false",
      env_name: env_name,
      timestamp: timestamp
    }
  end

  defp login(config) do
    IO.puts "⏳ Logging in..."

    body = Jason.encode!(%{
      email: config.email,
      password: config.password
    })

    headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    case HTTPoison.post("#{config.base_url}/api/v1/auth/login", body, headers) do
      {:ok, %{status_code: 200, body: response_body}} ->
        save_response(response_body, config, "login")

        data = Jason.decode!(response_body)
        jwt_token = get_in(data, ["data", "tokens", "access_token"]) ||
                   get_in(data, ["data", "access_token"]) ||
                   raise("Failed to extract JWT token")

        workspace_id = get_in(data, ["data", "user", "default_workspace_id"]) ||
                      raise("Failed to extract workspace ID")

        IO.puts "✅ Logged in successfully"
        IO.puts "ℹ️  JWT Token: #{String.slice(jwt_token, 0..20)}..."
        IO.puts "ℹ️  Workspace ID: #{workspace_id}\n"

        Map.merge(config, %{
          jwt_token: jwt_token,
          workspace_id: workspace_id
        })

      {:ok, response} ->
        IO.puts "❌ Login failed: #{response.status_code}"
        IO.puts response.body
        raise "Login failed"

      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end

  defp create_analysis(config) do
    IO.puts "⏳ Creating analysis..."

    request_body = %{
      content: config.text,
      platform: config.platform
    }

    request_body = if config.image_url do
      Map.put(request_body, :image_url, config.image_url)
    else
      request_body
    end

    body = Jason.encode!(request_body)

    headers = [
      {"Authorization", "Bearer #{config.jwt_token}"},
      {"X-Workspace-ID", config.workspace_id},
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    url = "#{config.base_url}/api/v1/analyze_jwt?interpret=#{config.interpret}"

    case HTTPoison.post(url, body, headers) do
      {:ok, %{status_code: 202, body: response_body}} ->
        save_response(response_body, config, "create")

        data = Jason.decode!(response_body)
        analysis_id = get_in(data, ["data", "id"]) || raise("Failed to extract analysis ID")
        permalink = get_in(data, ["data", "permalink"]) || ""

        IO.puts "✅ Analysis created"
        IO.puts "ℹ️  Analysis ID: #{analysis_id}"
        IO.puts "ℹ️  Permalink: #{permalink}\n"

        Map.merge(config, %{
          analysis_id: analysis_id,
          permalink: permalink
        })

      {:ok, response} ->
        IO.puts "❌ Analysis creation failed: #{response.status_code}"
        IO.puts response.body
        raise "Analysis creation failed"

      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end

  defp poll_for_completion(config) do
    IO.puts "⏳ Polling for analysis completion..."
    poll_analysis(config, 1)
  end

  defp poll_analysis(config, attempt) when attempt > @max_attempts do
    IO.puts "\n⚠️  Analysis still pending after #{@max_attempts * @poll_interval / 1000} seconds"
    IO.puts "ℹ️  The analysis might still be processing. Try running the script again in a minute."
    System.halt(1)
  end

  defp poll_analysis(config, attempt) do
    headers = [
      {"Authorization", "Bearer #{config.jwt_token}"},
      {"X-Workspace-ID", config.workspace_id},
      {"Accept", "application/json"}
    ]

    url = "#{config.base_url}/api/v1/analyses/#{config.analysis_id}?format=canonical"

    case HTTPoison.get(url, headers) do
      {:ok, %{status_code: 200, body: response_body}} ->
        save_response(response_body, config, "poll_#{attempt}")

        data = Jason.decode!(response_body)

        # Check if we have the canonical format result
        if Map.has_key?(data, "meta") and Map.has_key?(data, "analysis") do
          IO.puts "\n✅ Analysis completed!"
          Map.put(config, :final_result, data)
        else
          # Still processing - check status
          status = get_in(data, ["data", "status"]) || "pending"

          case status do
            s when s in ["failed", "error"] ->
              error_msg = get_in(data, ["data", "error", "message"]) ||
                         get_in(data, ["data", "error"]) ||
                         "Unknown error"
              IO.puts "\n❌ Analysis failed: #{error_msg}"
              System.halt(1)

            _ ->
              IO.write("\r⏳ Attempt #{attempt}/#{@max_attempts} - Status: #{status}    ")
              Process.sleep(@poll_interval)
              poll_analysis(config, attempt + 1)
          end
        end

      {:ok, response} ->
        IO.puts "\n❌ Polling failed: #{response.status_code}"
        IO.puts response.body
        raise "Polling failed"

      {:error, error} ->
        raise "HTTP error: #{inspect(error)}"
    end
  end

  defp save_final_output(config) do
    # Save timestamped version
    filename_timestamped = "out/#{config.env_name}_#{config.timestamp}_final.json"
    File.write!(filename_timestamped, Jason.encode!(config.final_result, pretty: true))

    # Save latest version (overwrite)
    filename_latest = "out/#{config.env_name}_final.json"
    File.write!(filename_latest, Jason.encode!(config.final_result, pretty: true))

    # Extract and display key metrics
    virality_score = get_in(config.final_result, ["analysis", "virality_score", "total"]) || "N/A"
    confidence = get_in(config.final_result, ["analysis", "confidence", "overall"]) || "N/A"

    platforms = case get_in(config.final_result, ["analysis", "platforms"]) do
      nil -> "N/A"
      p -> p |> Map.keys() |> Enum.join(", ")
    end

    IO.puts """

    ============================================================================
    📊 ANALYSIS COMPLETE
    ============================================================================
    Virality Score: #{virality_score}
    Confidence: #{confidence}
    Platforms Analyzed: #{platforms}

    ============================================================================
    📁 OUTPUT FILES CREATED:
    ============================================================================
    ✅ Final Result:    out/#{config.env_name}_final.json
    ✅ Timestamped:     out/#{config.env_name}_#{config.timestamp}_final.json
    📄 Login Response:  out/#{config.env_name}_#{config.timestamp}_login.json
    📄 Create Response: out/#{config.env_name}_#{config.timestamp}_create.json
    📄 Poll Attempts:   out/#{config.env_name}_#{config.timestamp}_poll_*.json
    """

    config
  end

  defp save_response(body, config, suffix) do
    filename = "out/#{config.env_name}_#{config.timestamp}_#{suffix}.json"
    File.write!(filename, body)
  end

  defp get_in(map, path) do
    Enum.reduce(path, map, fn key, acc ->
      case acc do
        %{^key => value} -> value
        _ -> nil
      end
    end)
  end
end

# Check if HTTPoison is available
case Code.ensure_loaded(HTTPoison) do
  {:module, _} ->
    # HTTPoison is loaded, run the script
    FetchAnalysisOutput.run()

  {:error, _} ->
    IO.puts """
    ❌ HTTPoison is required but not loaded.

    Please run this script using Mix from the project root:

      cd ~/dev/prismatic-platform/sparkline
      mix run scripts/fetch_analysis_output.exs

    Or install HTTPoison globally:

      mix archive.install hex httpoison
    """
    System.halt(1)
end