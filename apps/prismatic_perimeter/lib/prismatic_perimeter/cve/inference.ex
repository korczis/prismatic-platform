defmodule PrismaticPerimeter.CVE.Inference do
  @moduledoc """
  MVP-04: Passive CVE Inference (No Exploitation)

  Passive CVE inference without exploitation:
  - Technology fingerprinting from banners/headers
  - Version detection
  - CVE database correlation
  - EPSS score integration
  - KEV catalog correlation
  """

  use GenServer
  require Logger

  @type domain :: String.t()
  @type inference_opts :: keyword()
  @type inference_result :: %{
          domain: domain(),
          timestamp: DateTime.t(),
          detected_technologies: [technology()],
          potential_cves: [cve_match()],
          risk_summary: risk_summary(),
          evidence_id: String.t() | nil
        }

  @type technology :: %{
          name: String.t(),
          version: String.t() | nil,
          confidence: float(),
          source: atom()
        }

  @type cve_match :: %{
          cve_id: String.t(),
          severity: atom(),
          cvss: float(),
          epss: float(),
          in_kev: boolean(),
          technology: String.t(),
          confidence: float()
        }

  @type risk_summary :: %{
          total_cves: integer(),
          critical: integer(),
          high: integer(),
          medium: integer(),
          low: integer()
        }

  defstruct [:workspace_id, :started_at]

  @tech_signatures %{
    "nginx" => ~r/nginx\/(\d+\.\d+(?:\.\d+)?)/i,
    "apache" => ~r/Apache\/(\d+\.\d+(?:\.\d+)?)/i,
    "php" => ~r/PHP\/(\d+\.\d+(?:\.\d+)?)/i,
    "wordpress" => ~r/WordPress\/(\d+\.\d+(?:\.\d+)?)/i,
    "openssl" => ~r/OpenSSL\/(\d+\.\d+\.\d+)/i
  }

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticPerimeter.CVE.Inference.start_link(arg_1)
    result

    iex> PrismaticPerimeter.CVE.Inference.start_link(arg_2)
    result

    iex> PrismaticPerimeter.CVE.Inference.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec infer(domain(), inference_opts()) :: {:ok, inference_result()} | {:error, term()}
  @doc """
  Executes infer.

    iex> PrismaticPerimeter.CVE.Inference.infer(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.CVE.Inference.infer(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.CVE.Inference.infer(arg_3, arg_3)
    result
  """
  def infer(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:infer, domain, opts}, :timer.minutes(3))
  end

  @spec detect_technologies(domain()) :: {:ok, [technology()]} | {:error, term()}
  @doc """
  Executes detect technologies.

    iex> PrismaticPerimeter.CVE.Inference.detect_technologies(arg_1)
    result

    iex> PrismaticPerimeter.CVE.Inference.detect_technologies(arg_2)
    result

    iex> PrismaticPerimeter.CVE.Inference.detect_technologies(arg_3)
    result
  """
  def detect_technologies(domain) do
    GenServer.call(__MODULE__, {:detect_technologies, domain}, :timer.seconds(30))
  end

  @spec lookup_cves(String.t(), String.t()) :: {:ok, [cve_match()]} | {:error, term()}
  @doc """
  Executes lookup cves.

    iex> PrismaticPerimeter.CVE.Inference.lookup_cves(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.CVE.Inference.lookup_cves(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.CVE.Inference.lookup_cves(arg_3, arg_3)
    result
  """
  def lookup_cves(technology, version) do
    GenServer.call(__MODULE__, {:lookup_cves, technology, version}, :timer.seconds(10))
  end

  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  # GenServer Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticPerimeter.CVE.Inference.init([])
    result

    iex> PrismaticPerimeter.CVE.Inference.init([])
    result

    iex> PrismaticPerimeter.CVE.Inference.init([])
    result
  """
  def init(opts) do
    state = %__MODULE__{
      workspace_id: Keyword.get(opts, :workspace_id),
      started_at: DateTime.utc_now()
    }

    Logger.info("[CVEInference] Started with #{map_size(@tech_signatures)} tech signatures")
    {:ok, state}
  end

  @impl true
  def handle_call({:infer, domain, _opts}, _from, state) do
    result = perform_inference(domain)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:detect_technologies, domain}, _from, state) do
    technologies = detect_techs(domain)
    {:reply, {:ok, technologies}, state}
  end

  @impl true
  def handle_call({:lookup_cves, technology, version}, _from, state) do
    cves = lookup_cves_for_tech(technology, version)
    {:reply, {:ok, cves}, state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticPerimeter.CVE.Inference.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticPerimeter.CVE.Inference.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticPerimeter.CVE.Inference.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:status, _from, state) do
    status = %{
      workspace_id: state.workspace_id,
      tech_signatures_count: map_size(@tech_signatures),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, status, state}
  end

  # Private Functions

  defp perform_inference(domain) do
    Logger.info("[CVEInference] Inferring CVEs for #{domain}")

    technologies = detect_techs(domain)

    potential_cves =
      technologies
      |> Enum.flat_map(fn tech ->
        lookup_cves_for_tech(tech.name, tech.version || "unknown")
      end)

    risk_summary = calculate_risk_summary(potential_cves)

    result = %{
      domain: domain,
      timestamp: DateTime.utc_now(),
      detected_technologies: technologies,
      potential_cves: potential_cves,
      risk_summary: risk_summary,
      evidence_id: nil
    }

    {:ok, result}
  end

  defp detect_techs(_domain) do
    # Simulated technology detection - in production would analyze HTTP headers
    [
      %{name: "nginx", version: "1.24.0", confidence: 0.95, source: :http_header},
      %{name: "php", version: "8.2.0", confidence: 0.85, source: :http_header}
    ]
  end

  defp lookup_cves_for_tech(technology, _version) do
    # Simulated CVE lookup - in production would query NVD/MITRE
    case technology do
      "nginx" ->
        [
          %{
            cve_id: "CVE-2023-44487",
            severity: :high,
            cvss: 7.5,
            epss: 0.42,
            in_kev: true,
            technology: "nginx",
            confidence: 0.75
          }
        ]

      _ ->
        []
    end
  end

  defp calculate_risk_summary(cves) do
    %{
      total_cves: length(cves),
      critical: Enum.count(cves, &(&1.severity == :critical)),
      high: Enum.count(cves, &(&1.severity == :high)),
      medium: Enum.count(cves, &(&1.severity == :medium)),
      low: Enum.count(cves, &(&1.severity == :low))
    }
  end
end
