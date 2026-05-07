defmodule PrismaticPerimeterWeb.Test.PropertyGenerators do
  @moduledoc """
  Common property-based test generators for PrismaticPerimeterWeb.

  Provides type-safe generators for domain-specific data types.
  """

  use ExUnitProperties

  @doc "Generates valid domain strings like 'example.com'"
  def domain_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 3, max_length: 20), fn name ->
      StreamData.bind(StreamData.member_of(["com", "org", "net", "io", "cz", "eu"]), fn tld ->
        StreamData.constant("#{String.downcase(name)}.#{tld}")
      end)
    end)
  end

  @doc "Generates valid workspace ID strings"
  def workspace_id_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 5, max_length: 20), fn id ->
      StreamData.constant("workspace-#{id}")
    end)
  end

  @doc "Generates valid tenant ID strings"
  def tenant_id_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 5, max_length: 20), fn id ->
      StreamData.constant("tenant-#{id}")
    end)
  end

  @doc "Generates valid resource ID strings"
  def resource_id_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 8, max_length: 16), fn id ->
      StreamData.constant("resource-#{id}")
    end)
  end

  @doc "Generates valid IP address strings"
  def ip_address_generator do
    StreamData.bind(StreamData.integer(1..255), fn a ->
      StreamData.bind(StreamData.integer(0..255), fn b ->
        StreamData.bind(StreamData.integer(0..255), fn c ->
          StreamData.bind(StreamData.integer(0..255), fn d ->
            StreamData.constant("#{a}.#{b}.#{c}.#{d}")
          end)
        end)
      end)
    end)
  end

  @doc "Generates valid semver version strings"
  def version_generator do
    StreamData.bind(StreamData.integer(1..20), fn major ->
      StreamData.bind(StreamData.integer(0..15), fn minor ->
        StreamData.bind(StreamData.integer(0..30), fn patch ->
          StreamData.constant("#{major}.#{minor}.#{patch}")
        end)
      end)
    end)
  end

  @doc "Generates common technology names"
  def technology_generator do
    StreamData.member_of([
      "nginx", "apache", "wordpress", "drupal", "php", "nodejs",
      "openssl", "jquery", "react", "angular", "vue", "express"
    ])
  end

  @doc "Generates severity levels"
  def severity_generator do
    StreamData.member_of([:critical, :high, :medium, :low, :minimal])
  end

  @doc "Generates risk levels"
  def risk_level_generator do
    StreamData.member_of([:critical, :high, :medium, :low, :minimal])
  end

  @doc "Generates compliance frameworks"
  def framework_generator do
    StreamData.member_of([:nis2, :zkb, :zkb_264_2025, :iso27001, :gdpr])
  end

  @doc "Generates schedule types"
  def schedule_generator do
    StreamData.member_of([:daily, :weekly, :monthly])
  end

  @doc "Generates scan types"
  def scan_type_generator do
    StreamData.member_of([:incremental, :full])
  end

  @doc "Generates alert thresholds"
  def alert_threshold_generator do
    StreamData.member_of([:critical, :high, :medium, :low])
  end

  @doc "Generates a simple finding map"
  def finding_generator do
    StreamData.fixed_map(%{
      id: StreamData.string(:alphanumeric, min_length: 8, max_length: 16),
      severity: severity_generator(),
      description: StreamData.string(:alphanumeric, min_length: 10, max_length: 100),
      asset: domain_generator()
    })
  end

  @doc "Generates assessment maps"
  def assessment_generator do
    StreamData.fixed_map(%{
      domain: domain_generator(),
      risk_score: StreamData.float(min: 0.0, max: 1.0),
      findings: StreamData.list_of(finding_generator(), min_length: 0, max_length: 5)
    })
  end

  @doc "Generates evidence maps"
  def evidence_generator do
    StreamData.fixed_map(%{
      id: StreamData.string(:alphanumeric, min_length: 8, max_length: 16),
      type: StreamData.member_of([:finding, :scan, :assessment, :alert]),
      timestamp: StreamData.constant(DateTime.utc_now()),
      data: StreamData.constant(%{})
    })
  end

  @doc "Generates valid keyword options for most operations"
  def safe_opts_generator do
    StreamData.one_of([
      StreamData.constant([]),
      StreamData.fixed_map(%{timeout: StreamData.integer(1000..30_000)}) |> StreamData.map(&Map.to_list/1),
      StreamData.fixed_map(%{depth: StreamData.member_of([:shallow, :standard, :deep])}) |> StreamData.map(&Map.to_list/1)
    ])
  end
end
