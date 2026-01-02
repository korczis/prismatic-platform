defmodule Mix.Tasks.Test.Adapters.Credentials do
  @shortdoc "Verify OSINT adapter credentials and API access"
  @moduledoc """
  Verify that API credentials are properly configured and have access.

  ## Usage

      mix test.adapters.credentials
      mix test.adapters.credentials --category global
      mix test.adapters.credentials --adapter hibp

  ## Output

  This task will check each adapter's credentials and report:
  - Environment variable status
  - API connectivity
  - Rate limit status
  - Account status (if available)

  ## Example Output

      Adapter: HIBP
        API Key: [SET]
        Connectivity: [OK]
        Rate Limit: 15/100 remaining
        Status: Active

  ## Options

      --category CATEGORY   Check specific category only
      --adapter ADAPTER     Check specific adapter only
      --verbose             Show detailed output
      --json                Output as JSON

  """

  use Mix.Task

  @credential_map %{
    hibp: %{
      env_var: "HIBP_API_KEY",
      description: "Have I Been Pwned",
      category: :global,
      required: false,
      test_endpoint: "https://haveibeenpwned.com/api/v3/breaches"
    },
    shodan: %{
      env_var: "SHODAN_API_KEY",
      description: "Shodan",
      category: :global,
      required: false,
      test_endpoint: "https://api.shodan.io/api-info"
    },
    virustotal: %{
      env_var: "VIRUSTOTAL_API_KEY",
      description: "VirusTotal",
      category: :global,
      required: false,
      test_endpoint: "https://www.virustotal.com/api/v3/ip_addresses/8.8.8.8"
    },
    censys: %{
      env_vars: ["CENSYS_API_ID", "CENSYS_API_SECRET"],
      description: "Censys",
      category: :global,
      required: false
    },
    hunter: %{
      env_var: "HUNTER_API_KEY",
      description: "Hunter.io",
      category: :global,
      required: false
    },
    companies_house: %{
      env_var: "COMPANIES_HOUSE_KEY",
      description: "UK Companies House",
      category: :uk,
      required: false
    },
    clearbit: %{
      env_var: "CLEARBIT_API_KEY",
      description: "Clearbit",
      category: :global,
      required: false
    },
    securitytrails: %{
      env_var: "SECURITYTRAILS_KEY",
      description: "SecurityTrails",
      category: :global,
      required: false
    },
    greynoise: %{
      env_var: "GREYNOISE_API_KEY",
      description: "GreyNoise",
      category: :global,
      required: false
    },
    abuseipdb: %{
      env_var: "ABUSEIPDB_API_KEY",
      description: "AbuseIPDB",
      category: :global,
      required: false
    },
    ipinfo: %{
      env_var: "IPINFO_TOKEN",
      description: "IPinfo",
      category: :global,
      required: false
    },
    fullcontact: %{
      env_var: "FULLCONTACT_API_KEY",
      description: "FullContact",
      category: :global,
      required: false
    },
    numverify: %{
      env_var: "NUMVERIFY_API_KEY",
      description: "Numverify",
      category: :global,
      required: false
    },
    crunchbase: %{
      env_var: "CRUNCHBASE_API_KEY",
      description: "Crunchbase",
      category: :global,
      required: false
    },
    hlidac_statu: %{
      env_var: "HLIDAC_STATU_TOKEN",
      description: "Hlidac Statu",
      category: :czech,
      required: false
    }
  }

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Test.Adapters.Credentials.run(arg_1)
    result

    iex> Mix.Tasks.Test.Adapters.Credentials.run(arg_2)
    result

    iex> Mix.Tasks.Test.Adapters.Credentials.run(arg_3)
    result
  """
  def run(args) do
    {opts, _remaining, _} =
      OptionParser.parse(args,
        switches: [
          category: :string,
          adapter: :string,
          verbose: :boolean,
          json: :boolean
        ]
      )

    # Start HTTP client for connectivity tests
    Application.ensure_all_started(:req)

    Mix.shell().info("""

    ========================================================
    OSINT ADAPTER CREDENTIALS CHECK
    ========================================================

    """)

    credentials_to_check = filter_credentials(opts)

    results =
      credentials_to_check
      |> Enum.map(fn {adapter, config} ->
        check_credential(adapter, config, opts)
      end)

    # Output results
    if opts[:json] do
      output_json(results)
    else
      output_table(results)
    end

    # Summary
    output_summary(results)
  end

  defp filter_credentials(opts) do
    @credential_map
    |> Enum.filter(fn {adapter, config} ->
      category_match =
        case opts[:category] do
          nil -> true
          cat -> to_string(config.category) == cat
        end

      adapter_match =
        case opts[:adapter] do
          nil -> true
          a -> to_string(adapter) == a
        end

      category_match and adapter_match
    end)
  end

  defp check_credential(adapter, config, _opts) do
    env_status = check_env_vars(config)
    connectivity = if env_status == :set, do: check_connectivity(config), else: :skipped

    %{
      adapter: adapter,
      description: config.description,
      category: config.category,
      env_status: env_status,
      connectivity: connectivity
    }
  end

  defp check_env_vars(%{env_var: var}) do
    case System.get_env(var) do
      nil -> :not_set
      "" -> :empty
      _ -> :set
    end
  end

  defp check_env_vars(%{env_vars: vars}) do
    all_set = Enum.all?(vars, fn var -> System.get_env(var) not in [nil, ""] end)
    if all_set, do: :set, else: :not_set
  end

  defp check_connectivity(%{test_endpoint: endpoint} = config) do
    headers =
      case config do
        %{env_var: var} ->
          key = System.get_env(var)
          [{"Authorization", "Bearer #{key}"}]

        _ ->
          []
      end

    case Req.get(endpoint, headers: headers, receive_timeout: 10_000) do
      {:ok, %{status: status}} when status in 200..299 ->
        :ok

      {:ok, %{status: 401}} ->
        :unauthorized

      {:ok, %{status: 403}} ->
        :forbidden

      {:ok, %{status: 429}} ->
        :rate_limited

      {:ok, %{status: status}} ->
        {:error, status}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> :error
  end

  defp check_connectivity(_), do: :skipped

  defp output_table(results) do
    header = "| Adapter              | Category | Env Status | Connectivity |"
    separator = "|----------------------|----------|------------|--------------|"

    Mix.shell().info(header)
    Mix.shell().info(separator)

    Enum.each(results, fn result ->
      adapter = String.pad_trailing(to_string(result.adapter), 20)
      category = String.pad_trailing(to_string(result.category), 8)
      env = format_env_status(result.env_status)
      conn = format_connectivity(result.connectivity)

      Mix.shell().info("| #{adapter} | #{category} | #{env} | #{conn} |")
    end)

    Mix.shell().info("")
  end

  defp format_env_status(:set), do: String.pad_trailing("[SET]", 10)
  defp format_env_status(:not_set), do: String.pad_trailing("[NOT SET]", 10)
  defp format_env_status(:empty), do: String.pad_trailing("[EMPTY]", 10)

  defp format_connectivity(:ok), do: String.pad_trailing("[OK]", 12)
  defp format_connectivity(:skipped), do: String.pad_trailing("[SKIPPED]", 12)
  defp format_connectivity(:unauthorized), do: String.pad_trailing("[UNAUTH]", 12)
  defp format_connectivity(:forbidden), do: String.pad_trailing("[FORBIDDEN]", 12)
  defp format_connectivity(:rate_limited), do: String.pad_trailing("[RATE LIM]", 12)
  defp format_connectivity({:error, _}), do: String.pad_trailing("[ERROR]", 12)
  defp format_connectivity(:error), do: String.pad_trailing("[ERROR]", 12)

  defp output_json(results) do
    json =
      results
      |> Enum.map(fn result ->
        %{
          adapter: result.adapter,
          description: result.description,
          category: result.category,
          env_status: result.env_status,
          connectivity: format_connectivity_json(result.connectivity)
        }
      end)
      |> Jason.encode!(pretty: true)

    Mix.shell().info(json)
  end

  defp format_connectivity_json(:ok), do: "ok"
  defp format_connectivity_json(:skipped), do: "skipped"
  defp format_connectivity_json(:unauthorized), do: "unauthorized"
  defp format_connectivity_json(:forbidden), do: "forbidden"
  defp format_connectivity_json(:rate_limited), do: "rate_limited"
  defp format_connectivity_json({:error, status}), do: "error_#{status}"
  defp format_connectivity_json(:error), do: "error"

  defp output_summary(results) do
    total = length(results)
    configured = Enum.count(results, &(&1.env_status == :set))
    working = Enum.count(results, &(&1.connectivity == :ok))
    skipped = Enum.count(results, &(&1.connectivity == :skipped))

    Mix.shell().info("""

    ========================================================
    SUMMARY
    ========================================================
    Total Adapters Checked: #{total}
    Configured (env set):   #{configured}
    Working (API OK):       #{working}
    Skipped (no endpoint):  #{skipped}
    ========================================================

    """)

    if configured < total do
      Mix.shell().info("""
      To configure missing adapters, set the corresponding
      environment variables. See:
        mix help test.adapters.credentials
      """)
    end
  end
end
