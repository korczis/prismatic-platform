defmodule PrismaticOsintSources.Orchestrator do
  @moduledoc """
  Unified OSINT Orchestrator for coordinating multiple intelligence sources.

  The orchestrator provides:
  - Parallel execution across multiple providers
  - Result aggregation and deduplication
  - Rate limit management
  - Error handling and retry logic
  - Telemetry and logging

  ## Usage

      # Run single provider
      {:ok, findings} = Orchestrator.run(:shodan, "192.168.1.1", opts)

      # Run multiple providers in parallel
      {:ok, all_findings} = Orchestrator.run_all("example.com", [:shodan, :censys, :securitytrails])

      # Run best providers for subject type
      {:ok, findings} = Orchestrator.auto_run("test@example.com")

  ## Configuration

      config :prismatic_osint_sources, :orchestrator,
        timeout: 60_000,
        max_concurrent: 5,
        retry_attempts: 3,
        retry_delay: 1_000

  ## Provider Registry

  Supported providers: shodan, censys, virustotal, hibp, hunter,
  securitytrails, greynoise, urlscan, dehashed, intelligencex
  """

  alias PrismaticOsintSources.Adapters.Global.{
    Shodan,
    Censys,
    VirusTotal,
    HIBP,
    Hunter,
    SecurityTrails,
    GreyNoise,
    URLScan,
    Dehashed,
    IntelligenceX
  }

  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @type provider ::
          :shodan
          | :censys
          | :virustotal
          | :hibp
          | :hunter
          | :securitytrails
          | :greynoise
          | :urlscan
          | :dehashed
          | :intelligencex

  @type subject :: String.t() | map()
  @type opts :: keyword()
  @type result :: {:ok, [Finding.t()]} | {:error, term()}

  @providers %{
    shodan: Shodan,
    censys: Censys,
    virustotal: VirusTotal,
    hibp: HIBP,
    hunter: Hunter,
    securitytrails: SecurityTrails,
    greynoise: GreyNoise,
    urlscan: URLScan,
    dehashed: Dehashed,
    intelligencex: IntelligenceX
  }

  @default_timeout 60_000
  @default_max_concurrent 5
  @default_retry_attempts 3
  @default_retry_delay 1_000

  # Subject type to recommended providers mapping
  @subject_providers %{
    ip: [:shodan, :censys, :greynoise, :virustotal, :securitytrails],
    domain: [:securitytrails, :censys, :virustotal, :shodan, :urlscan],
    email: [:hibp, :hunter, :dehashed, :intelligencex],
    url: [:virustotal, :urlscan],
    hash: [:virustotal, :intelligencex],
    phone: [:dehashed, :intelligencex],
    password: [:hibp],
    bitcoin: [:intelligencex]
  }

  @doc """
  Run a single provider against a subject.
  """
  @spec run(provider(), subject(), opts()) :: result()
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Orchestrator.run("id_1", arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Orchestrator.run("id_2", arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Orchestrator.run("id_3", arg_3, arg_3)
    result
  """
  def run(provider, subject, opts \\ []) do
    start_time = System.monotonic_time()

    result =
      with {:ok, module} <- get_provider_module(provider),
           {:ok, state} <- initialize_provider(module, opts),
           {:ok, findings} <- execute_with_retry(module, subject, state, opts) do
        {:ok, findings}
      end

    emit_orchestrator_telemetry(:run, provider, result, start_time)
    result
  end

  @doc """
  Run multiple providers in parallel against a subject.
  """
  @spec run_all(subject(), [provider()], opts()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Runs all given subject and given providers.

    iex> PrismaticOsintSources.Orchestrator.run_all(arg_1, "id_1", arg_1)
    result

    iex> PrismaticOsintSources.Orchestrator.run_all(arg_2, "id_2", arg_2)
    result

    iex> PrismaticOsintSources.Orchestrator.run_all(arg_3, "id_3", arg_3)
    result
  """
  def run_all(subject, providers, opts \\ []) do
    start_time = System.monotonic_time()
    max_concurrent = Keyword.get(opts, :max_concurrent, @default_max_concurrent)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    results =
      providers
      |> Enum.chunk_every(max_concurrent)
      |> Enum.flat_map(fn chunk ->
        chunk
        |> Enum.map(fn provider ->
          Task.async(fn -> {provider, run(provider, subject, opts)} end)
        end)
        |> Task.await_many(timeout)
      end)

    {successes, failures} = partition_results(results)

    if Enum.empty?(failures) do
      all_findings = Enum.flat_map(successes, fn {_provider, findings} -> findings end)
      deduplicated = deduplicate_findings(all_findings)

      emit_orchestrator_telemetry(:run_all, :multiple, {:ok, deduplicated}, start_time)
      {:ok, deduplicated}
    else
      # Return partial results with errors logged
      log_failures(failures)
      all_findings = Enum.flat_map(successes, fn {_provider, findings} -> findings end)
      deduplicated = deduplicate_findings(all_findings)

      emit_orchestrator_telemetry(:run_all, :multiple, {:ok, deduplicated}, start_time)
      {:ok, deduplicated}
    end
  end

  @doc """
  Automatically select and run best providers based on subject type.
  """
  @spec auto_run(subject(), opts()) :: result()
  @doc """
  Executes auto run.

    iex> PrismaticOsintSources.Orchestrator.auto_run(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Orchestrator.auto_run(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Orchestrator.auto_run(arg_3, arg_3)
    result
  """
  def auto_run(subject, opts \\ []) do
    subject_type = detect_subject_type(subject)
    providers = Map.get(@subject_providers, subject_type, [:shodan, :censys])

    Logger.debug(
      "Auto-detected subject type: #{subject_type}, using providers: #{inspect(providers)}"
    )

    run_all(subject, providers, opts)
  end

  @doc """
  Get list of all available providers.
  """
  @spec list_providers() :: [provider()]
  def list_providers do
    Map.keys(@providers)
  end

  @doc """
  Get provider module by name.
  """
  @spec get_provider_module(provider()) :: {:ok, module()} | {:error, :unknown_provider}
  @doc """
  Gets provider module given provider.

    iex> PrismaticOsintSources.Orchestrator.get_provider_module("id_1")
    {:ok, result}

    iex> PrismaticOsintSources.Orchestrator.get_provider_module("id_2")
    {:ok, result}

    iex> PrismaticOsintSources.Orchestrator.get_provider_module("id_3")
    {:ok, result}
  """
  def get_provider_module(provider) do
    case Map.fetch(@providers, provider) do
      {:ok, module} -> {:ok, module}
      :error -> {:error, :unknown_provider}
    end
  end

  @doc """
  Check if a provider is available and configured.
  """
  @spec provider_available?(provider()) :: boolean()
  def provider_available?(provider) do
    case get_provider_module(provider) do
      {:ok, module} ->
        case module.init([]) do
          {:ok, _} -> true
          {:error, _} -> false
        end

      {:error, _} ->
        false
    end
  end

  @doc """
  Get recommended providers for a subject type.
  """
  @spec recommended_providers(subject()) :: [provider()]
  @doc """
  Executes recommended providers.

    iex> PrismaticOsintSources.Orchestrator.recommended_providers(arg_1)
    result

    iex> PrismaticOsintSources.Orchestrator.recommended_providers(arg_2)
    result

    iex> PrismaticOsintSources.Orchestrator.recommended_providers(arg_3)
    result
  """
  def recommended_providers(subject) do
    subject_type = detect_subject_type(subject)
    Map.get(@subject_providers, subject_type, [:shodan, :censys])
  end

  # Private Functions

  @spec initialize_provider(module(), opts()) :: {:ok, map()} | {:error, term()}
  defp initialize_provider(module, opts) do
    provider_opts = extract_provider_opts(opts, module.name())
    module.init(provider_opts)
  end

  @spec execute_with_retry(module(), subject(), map(), opts()) :: result()
  defp execute_with_retry(module, subject, state, opts) do
    max_attempts = Keyword.get(opts, :retry_attempts, @default_retry_attempts)
    retry_delay = Keyword.get(opts, :retry_delay, @default_retry_delay)

    do_execute_with_retry(module, subject, state, 1, max_attempts, retry_delay)
  end

  @spec do_execute_with_retry(module(), subject(), map(), integer(), integer(), integer()) ::
          result()
  defp do_execute_with_retry(module, subject, state, attempt, max_attempts, retry_delay) do
    case module.run(subject, state) do
      {:ok, findings} ->
        {:ok, findings}

      {:error, :rate_limited} when attempt < max_attempts ->
        Logger.warning(
          "Provider #{module.name()} rate limited, retrying in #{retry_delay}ms (attempt #{attempt}/#{max_attempts})"
        )

        # Use receive/after pattern for non-blocking delay instead of blocking timer.sleep
        receive do
        after
          retry_delay * attempt -> :ok
        end

        do_execute_with_retry(module, subject, state, attempt + 1, max_attempts, retry_delay)

      {:error, :timeout} when attempt < max_attempts ->
        Logger.warning(
          "Provider #{module.name()} timed out, retrying (attempt #{attempt}/#{max_attempts})"
        )

        do_execute_with_retry(module, subject, state, attempt + 1, max_attempts, retry_delay)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec detect_subject_type(subject()) :: atom()
  defp detect_subject_type(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> :ip
      valid_url?(subject) -> :url
      valid_email?(subject) -> :email
      valid_hash?(subject) -> :hash
      valid_bitcoin?(subject) -> :bitcoin
      valid_phone?(subject) -> :phone
      valid_domain?(subject) -> :domain
      true -> :query
    end
  end

  defp detect_subject_type(%{ip: _}), do: :ip
  defp detect_subject_type(%{domain: _}), do: :domain
  defp detect_subject_type(%{email: _}), do: :email
  defp detect_subject_type(%{url: _}), do: :url
  defp detect_subject_type(%{hash: _}), do: :hash
  defp detect_subject_type(%{password: _}), do: :password
  defp detect_subject_type(%{phone: _}), do: :phone
  defp detect_subject_type(%{bitcoin: _}), do: :bitcoin
  defp detect_subject_type(_), do: :query

  @spec partition_results([{provider(), result()}]) ::
          {[{provider(), [Finding.t()]}], [{provider(), term()}]}
  defp partition_results(results) do
    Enum.reduce(results, {[], []}, fn
      {provider, {:ok, findings}}, {successes, failures} ->
        {[{provider, findings} | successes], failures}

      {provider, {:error, reason}}, {successes, failures} ->
        {successes, [{provider, reason} | failures]}
    end)
  end

  @spec deduplicate_findings([Finding.t()]) :: [Finding.t()]
  defp deduplicate_findings(findings) do
    findings
    |> Enum.uniq_by(fn finding ->
      # Deduplicate by title + source_ref + key metadata
      {finding.title, finding.source_ref, Map.get(finding.metadata, :provider)}
    end)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  @spec log_failures([{provider(), term()}]) :: :ok
  defp log_failures(failures) do
    for {provider, reason} <- failures do
      Logger.warning("Provider #{provider} failed: #{inspect(reason)}")
    end

    :ok
  end

  @spec extract_provider_opts(opts(), atom()) :: keyword()
  defp extract_provider_opts(opts, provider_name) do
    # Extract provider-specific opts from global opts
    provider_config =
      Application.get_env(:prismatic_osint_sources, provider_name, [])

    Keyword.merge(provider_config, Keyword.get(opts, provider_name, []))
  end

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(string) do
    String.starts_with?(string, "http://") or String.starts_with?(string, "https://")
  end

  @spec valid_hash?(String.t()) :: boolean()
  defp valid_hash?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{32}$/) or
      String.match?(string, ~r/^[a-fA-F0-9]{40}$/) or
      String.match?(string, ~r/^[a-fA-F0-9]{64}$/)
  end

  @spec valid_bitcoin?(String.t()) :: boolean()
  defp valid_bitcoin?(string) do
    String.match?(string, ~r/^(bc1|[13])[a-zA-HJ-NP-Z0-9]{25,39}$/)
  end

  @spec valid_phone?(String.t()) :: boolean()
  defp valid_phone?(string) do
    String.match?(string, ~r/^\+?[0-9\s\-\(\)]{7,}$/)
  end

  @spec emit_orchestrator_telemetry(atom(), atom() | provider(), result(), integer()) :: :ok
  defp emit_orchestrator_telemetry(operation, provider, result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :orchestrator, operation],
      %{duration: duration},
      Map.merge(metadata, %{provider: provider, result: status})
    )

    :ok
  end
end
