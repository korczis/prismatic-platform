defmodule PrismaticPerimeter.Test.Risk.FixtureSources do
  @moduledoc """
  Fixture implementation of `PrismaticPerimeter.Risk.UnifiedScorer.Sources`.

  Returns canned attack surfaces, threat intelligence and compliance
  assessments keyed by domain, so a test-owned `UnifiedScorer` instance can be
  exercised end to end without the network, the attack-surface monitor or the
  compliance assessor:

      start_supervised({UnifiedScorer, name: name, sources: FixtureSources})
      UnifiedScorer.assess(FixtureSources.domain(:clean), server: name)

  Profiles:

  - `:clean` - every input is present and measured, with nothing wrong:
    services, vulnerabilities, IOCs and cloud resources are empty lists,
    DNSSEC is on and every compliance requirement is compliant
  - `:all_critical` - enough critical findings in every factor to saturate it
  - `:mixed` - one or two findings of moderate severity per factor
  - `:compliance_error` - a clean surface whose compliance source fails
  - `:production_shaped` - a surface in the shape `AttackSurface.Monitor`
    produces: services without `:protocol`, DNSSEC off with a
    `:dnssec_not_enabled` risk indicator, and zone transfer enabled

  The framework id `:unsupported` is assessed as `Compliance.Assessor` assesses
  a framework it does not support: `status: :not_assessed`, no requirements.
  Asking for exactly `[:malformed]` returns an assessment without `:frameworks`.

  `script/2` builds a domain whose profile changes on every assessment, for
  trend tests.
  """

  @behaviour PrismaticPerimeter.Risk.UnifiedScorer.Sources

  @type profile :: :clean | :all_critical | :mixed | :compliance_error | :production_shaped

  @domains %{
    "clean.fixture.test" => :clean,
    "all-critical.fixture.test" => :all_critical,
    "mixed.fixture.test" => :mixed,
    "compliance-error.fixture.test" => :compliance_error,
    "production-shaped.fixture.test" => :production_shaped
  }

  @doc "Returns the fixture domain that serves `profile`."
  @spec domain(profile()) :: String.t()
  def domain(profile) do
    {domain, ^profile} = Enum.find(@domains, fn {_domain, p} -> p == profile end)
    domain
  end

  @doc """
  Child spec for a scripted domain: the n-th assessment of `domain` uses the
  n-th profile of `profiles`, and the last profile repeats once the list runs
  out. Start it with `start_supervised!/1` and use a domain unique to the test.
  """
  @spec script(String.t(), [profile(), ...]) :: Supervisor.child_spec()
  def script(domain, [first | _] = profiles) when is_binary(domain) do
    %{
      id: {__MODULE__, domain},
      start: {Agent, :start_link, [fn -> %{queue: profiles, current: first} end, [name: script_name(domain)]]}
    }
  end

  @impl true
  def attack_surface(domain) do
    with {:ok, profile} <- advance_profile(domain) do
      {:ok, surface(profile, domain)}
    end
  end

  @impl true
  def threat_intel(domain) do
    with {:ok, profile} <- current_profile(domain) do
      {:ok, threat_intel_for(profile)}
    end
  end

  @impl true
  def compliance(domain, frameworks) do
    case current_profile(domain) do
      {:ok, :compliance_error} -> {:error, :assessor_unavailable}
      {:ok, _profile} when frameworks == [:malformed] -> {:ok, %{domain: domain, findings: []}}
      {:ok, profile} -> {:ok, compliance_for(profile, domain, frameworks)}
      {:error, _} = error -> error
    end
  end

  # ============================================================================
  # Profile lookup
  # ============================================================================

  defp script_name(domain), do: {:global, {__MODULE__, domain}}

  # The scorer reads the attack surface first, so that call moves a scripted
  # domain to its next profile; the threat-intel and compliance reads of the
  # same assessment then see the same profile.
  defp advance_profile(domain) do
    case Map.fetch(@domains, domain) do
      {:ok, profile} ->
        {:ok, profile}

      :error ->
        with_script(domain, fn agent ->
          Agent.get_and_update(agent, fn
            %{queue: [next]} = state -> {next, %{state | current: next}}
            %{queue: [next | rest]} -> {next, %{queue: rest, current: next}}
          end)
        end)
    end
  end

  defp current_profile(domain) do
    case Map.fetch(@domains, domain) do
      {:ok, profile} -> {:ok, profile}
      :error -> with_script(domain, fn agent -> Agent.get(agent, & &1.current) end)
    end
  end

  defp with_script(domain, fun) do
    case :global.whereis_name({__MODULE__, domain}) do
      pid when is_pid(pid) -> {:ok, fun.(pid)}
      :undefined -> {:error, {:unknown_fixture_domain, domain}}
    end
  end

  # ============================================================================
  # Attack surfaces
  # ============================================================================

  defp surface(:all_critical, domain) do
    base_surface(domain,
      services: Enum.map([23, 135, 139, 23, 135], &service(&1, "tcp")),
      vulnerabilities: Enum.map(1..5, &vulnerability(&1, :critical, true)),
      dns: %{dnssec_enabled: false, zone_transfer_vulnerable: true},
      risk_indicators: Enum.map(1..5, &dns_indicator(&1, :critical)),
      cloud_resources: Enum.map(1..8, &cloud_resource/1)
    )
  end

  defp surface(:mixed, domain) do
    base_surface(domain,
      services: [service(22, "tcp"), service(443, "tcp")],
      vulnerabilities: [vulnerability(1, :high, true), vulnerability(2, :medium, false)],
      dns: %{dnssec_enabled: false, zone_transfer_vulnerable: false},
      cloud_resources: [cloud_resource(1)]
    )
  end

  defp surface(:production_shaped, domain) do
    base_surface(domain,
      services: [
        %{host: "203.0.113.10", port: 23, service: "telnet", version: nil},
        %{host: "203.0.113.10", port: 22, service: "ssh", version: "OpenSSH_9.6"},
        %{host: "203.0.113.10", port: 443, service: "https", version: nil}
      ],
      dns: %{dnssec_enabled: false, zone_transfer_vulnerable: true},
      risk_indicators: [
        %{type: :dnssec_not_enabled, severity: :medium, description: "DNSSEC not enabled"},
        %{type: :missing_spf, severity: :medium, description: "No SPF record"},
        %{type: :missing_dmarc, severity: :medium, description: "No DMARC record"}
      ]
    )
  end

  # :clean and :compliance_error share the clean surface.
  defp surface(_profile, domain), do: base_surface(domain, [])

  defp base_surface(domain, overrides) do
    %{
      domain: domain,
      assets: %{
        domains: [domain],
        subdomains: [],
        ips: [],
        hosts: [],
        certificates: [],
        cloud_resources: Keyword.get(overrides, :cloud_resources, [])
      },
      dns: Keyword.get(overrides, :dns, %{dnssec_enabled: true, zone_transfer_vulnerable: false}),
      services: Keyword.get(overrides, :services, []),
      vulnerabilities: Keyword.get(overrides, :vulnerabilities, []),
      risk_indicators: Keyword.get(overrides, :risk_indicators, [])
    }
  end

  defp service(port, protocol), do: %{port: port, protocol: protocol}

  defp vulnerability(n, severity, patch_available) do
    %{
      cve: "CVE-2026-#{1000 + n}",
      severity: severity,
      description: "Fixture vulnerability #{n}",
      cvss: 9.8,
      patch_available: patch_available
    }
  end

  defp dns_indicator(n, severity) do
    %{
      type: :fixture_dns_issue,
      severity: severity,
      description: "Fixture DNS issue #{n}",
      recommendation: "Fix fixture DNS issue #{n}"
    }
  end

  defp cloud_resource(n) do
    %{provider: :aws, service: "s3-bucket-#{n}", public: true, misconfigurations: []}
  end

  # ============================================================================
  # Threat intelligence
  # ============================================================================

  defp threat_intel_for(:all_critical), do: threat_intel_with(Enum.map(1..5, &ioc(&1, :critical)))
  defp threat_intel_for(:mixed), do: threat_intel_with([ioc(1, :medium)])
  defp threat_intel_for(_profile), do: threat_intel_with([])

  defp threat_intel_with(iocs) do
    %{iocs: iocs, threat_actors: [], dark_web_mentions: [], reputation: %{}}
  end

  defp ioc(n, severity) do
    %{
      type: :domain,
      value: "ioc-#{n}.fixture.test",
      severity: severity,
      confidence: 0.9,
      sources: [:fixture_feed]
    }
  end

  # ============================================================================
  # Compliance assessments (the shape Compliance.Assessor.assess/2 returns)
  # ============================================================================

  defp compliance_for(profile, domain, frameworks) do
    framework_assessments =
      frameworks
      |> Enum.with_index()
      |> Enum.map(fn {framework_id, index} ->
        # Only the first framework carries the profile's gaps, so the gap count
        # does not depend on how many frameworks the caller asks for.
        statuses = if index == 0, do: requirement_statuses(profile), else: []
        framework_assessment(framework_id, statuses)
      end)

    findings =
      Enum.flat_map(framework_assessments, fn fa ->
        fa.requirements
        |> Enum.reject(&(&1.status == :compliant))
        |> Enum.map(&finding(fa.framework_id, &1))
      end)

    %{
      domain: domain,
      assessed_at: ~U[2026-01-01 00:00:00Z],
      frameworks: framework_assessments,
      overall_score: if(findings == [], do: 1.0, else: 0.4),
      overall_status: if(findings == [], do: :compliant, else: :non_compliant),
      findings: findings,
      recommendations: [],
      evidence_count: 0
    }
  end

  defp requirement_statuses(:all_critical), do: List.duplicate({:non_compliant, :critical}, 5)
  defp requirement_statuses(:mixed), do: [{:compliant, :medium}, {:partial, :high}]
  defp requirement_statuses(_profile), do: [{:compliant, :medium}, {:compliant, :high}]

  defp framework_assessment(:unsupported, _statuses) do
    %{
      framework_id: :unsupported,
      framework_name: "Unknown Framework",
      score: 0.0,
      status: :not_assessed,
      requirements: [],
      critical_gaps: ["Framework not supported"]
    }
  end

  defp framework_assessment(framework_id, []) do
    framework_assessment(framework_id, [{:compliant, :medium}])
  end

  defp framework_assessment(framework_id, statuses) do
    requirements =
      statuses
      |> Enum.with_index(1)
      |> Enum.map(fn {{status, priority}, n} ->
        requirement(framework_id, n, status, priority)
      end)

    compliant? = Enum.all?(requirements, &(&1.status == :compliant))

    %{
      framework_id: framework_id,
      framework_name: "Fixture #{framework_id}",
      score: if(compliant?, do: 1.0, else: 0.4),
      status: if(compliant?, do: :compliant, else: :non_compliant),
      requirements: requirements,
      critical_gaps: []
    }
  end

  defp requirement(framework_id, n, status, priority) do
    passed = if status == :compliant, do: 4, else: 1

    %{
      id: "#{framework_id}-req-#{n}",
      name: "Fixture requirement #{n}",
      status: status,
      priority: priority,
      score: passed / 4,
      controls_passed: passed,
      controls_total: 4,
      evidence: []
    }
  end

  defp finding(framework_id, requirement) do
    %{
      id: "finding-#{requirement.id}",
      framework: framework_id,
      requirement_id: requirement.id,
      severity: requirement.priority,
      title: requirement.name,
      description: "#{requirement.name} is #{requirement.status}",
      remediation: "Remediate #{requirement.name}"
    }
  end
end
