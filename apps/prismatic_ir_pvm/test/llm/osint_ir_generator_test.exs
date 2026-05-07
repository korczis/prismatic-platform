defmodule LLM.OsintIRGeneratorTest do
  use ExUnit.Case, async: true

  alias IR.{Case, Edge, Node}
  alias LLM.OsintIRGenerator

  @moduletag :osint
  @moduletag :ir_generator

  describe "generate_investigation_ir/1 - email investigation" do
    test "generates complete IR case for email investigation" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation, :whois],
        optional_sources: [:social],
        max_depth: 2,
        enable_correlation: true
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      assert %Case{} = ir_case
      assert ir_case.case_id =~ "osint_email_"
      assert ir_case.pilot_scenario =~ "test@example.com"
      assert !Enum.empty?(ir_case.nodes)
      assert !Enum.empty?(ir_case.edges)
    end

    test "includes all required fetch nodes" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation, :whois],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      fetch_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_fetch))
      assert length(fetch_nodes) == 3

      node_ids = Enum.map(fetch_nodes, & &1.id)
      assert "fetch_breach" in node_ids
      assert "fetch_reputation" in node_ids
      assert "fetch_whois" in node_ids
    end

    test "includes analysis and report nodes" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      analysis_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_analyze))
      report_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_report))

      assert length(analysis_nodes) == 1
      assert length(report_nodes) == 1
      assert hd(analysis_nodes).id == "analyze_risk"
      assert hd(report_nodes).id == "generate_report"
    end

    test "includes correlation node when enabled" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation],
        enable_correlation: true
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      correlation_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_correlate))
      assert length(correlation_nodes) == 1
      assert hd(correlation_nodes).id == "correlate_findings"
    end

    test "excludes correlation node when disabled" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      correlation_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_correlate))
      assert Enum.empty?(correlation_nodes)
    end
  end

  describe "generate_investigation_ir/1 - domain investigation" do
    test "generates IR case for domain investigation" do
      params = %{
        investigation_type: :domain,
        entity: "example.com",
        required_sources: [:whois, :dns, :ssl],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      assert ir_case.case_id =~ "osint_domain_"
      assert ir_case.pilot_scenario =~ "example.com"

      fetch_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_fetch))
      assert length(fetch_nodes) == 3
    end

    test "uses correct fetch parameters for domain sources" do
      params = %{
        investigation_type: :domain,
        entity: "example.com",
        required_sources: [:whois, :dns],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      whois_node = Enum.find(ir_case.nodes, &(&1.id == "fetch_whois"))
      dns_node = Enum.find(ir_case.nodes, &(&1.id == "fetch_dns"))

      assert whois_node.params.domain == "example.com"
      assert dns_node.params.domain == "example.com"
    end
  end

  describe "generate_investigation_ir/1 - IP investigation" do
    test "generates IR case for IP investigation" do
      params = %{
        investigation_type: :ip,
        entity: "192.168.1.1",
        required_sources: [:geolocation, :asn, :threat_intel],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      assert ir_case.case_id =~ "osint_ip_"
      fetch_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_fetch))
      assert length(fetch_nodes) == 3
    end

    test "uses correct fetch parameters for IP sources" do
      params = %{
        investigation_type: :ip,
        entity: "192.168.1.1",
        required_sources: [:geolocation, :asn],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      geo_node = Enum.find(ir_case.nodes, &(&1.id == "fetch_geolocation"))
      asn_node = Enum.find(ir_case.nodes, &(&1.id == "fetch_asn"))

      assert geo_node.params.ip == "192.168.1.1"
      assert asn_node.params.ip == "192.168.1.1"
    end
  end

  describe "edge generation" do
    test "creates edges from fetch nodes to analysis node" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      fetch_to_analysis_edges =
        Enum.filter(ir_case.edges, fn edge ->
          edge.to == "analyze_risk" and edge.kind == :data
        end)

      assert length(fetch_to_analysis_edges) == 2
    end

    test "creates edge from analysis to report" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      analysis_to_report_edge =
        Enum.find(ir_case.edges, fn edge ->
          edge.from == "analyze_risk" and edge.to == "generate_report"
        end)

      assert analysis_to_report_edge
      assert "risk_assessment" in analysis_to_report_edge.artifacts
    end

    test "creates correlation edges when enabled" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation],
        enable_correlation: true
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      correlate_edges =
        Enum.filter(ir_case.edges, &(&1.to == "correlate_findings"))

      assert length(correlate_edges) == 2

      correlate_to_report_edge =
        Enum.find(ir_case.edges, fn edge ->
          edge.from == "correlate_findings" and edge.to == "generate_report"
        end)

      assert correlate_to_report_edge
    end
  end

  describe "output generation" do
    test "defines final report as output" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      assert length(ir_case.outputs) == 1
      output = hd(ir_case.outputs)
      assert output.from == "generate_report"
      assert output.artifact == "final_report"
    end
  end

  describe "metadata generation" do
    test "includes investigation metadata in IR case" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation],
        optional_sources: [:social],
        enable_correlation: true
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      assert ir_case.metadata.investigation_type == :email
      assert ir_case.metadata.entity == "test@example.com"
      assert ir_case.metadata.required_sources == [:breach, :reputation]
      assert ir_case.metadata.optional_sources == [:social]
      assert ir_case.metadata.enable_correlation == true
      assert ir_case.metadata.generated_by == "OsintIRGenerator"
      assert Map.has_key?(ir_case.metadata, :generated_at)
    end
  end

  describe "validate_osint_ir/1" do
    test "validates correct OSINT IR case" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach],
        enable_correlation: false
      }

      {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      assert :ok = OsintIRGenerator.validate_osint_ir(ir_case)
    end

    test "validates IR with correlation enabled" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation],
        enable_correlation: true
      }

      {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      assert :ok = OsintIRGenerator.validate_osint_ir(ir_case)
    end

    test "rejects IR without fetch nodes" do
      # Manually construct invalid IR (no fetch nodes)
      invalid_ir = %Case{
        case_id: "invalid",
        version: 1,
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "generate_report",
            kind: :osint_report,
            name: "Report",
            description: "test",
            op: "osint.report",
            params: %{},
            inputs: [],
            outputs: [],
            constraints: %{},
            guards: [],
            tags: []
          }
        ],
        edges: [],
        outputs: [],
        created_at: DateTime.utc_now(),
        metadata: %{}
      }

      assert {:error, errors} = OsintIRGenerator.validate_osint_ir(invalid_ir)
      assert "Investigation must have at least one osint_fetch node" in errors
    end

    test "rejects IR without report node" do
      # Manually construct invalid IR (no report node)
      invalid_ir = %Case{
        case_id: "invalid",
        version: 1,
        pilot_scenario: "test",
        nodes: [
          %Node{
            id: "fetch_breach",
            kind: :osint_fetch,
            name: "Fetch",
            description: "test",
            op: "osint.fetch",
            params: %{},
            inputs: [],
            outputs: [],
            constraints: %{},
            guards: [],
            tags: []
          }
        ],
        edges: [],
        outputs: [],
        created_at: DateTime.utc_now(),
        metadata: %{}
      }

      assert {:error, errors} = OsintIRGenerator.validate_osint_ir(invalid_ir)
      assert "Investigation must have exactly one osint_report node" in errors
    end
  end

  describe "node constraints" do
    test "sets required constraint for required sources" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach],
        optional_sources: [:social],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      breach_node = Enum.find(ir_case.nodes, &(&1.id == "fetch_breach"))
      social_node = Enum.find(ir_case.nodes, &(&1.id == "fetch_social"))

      assert breach_node.constraints.required == true
      assert social_node.constraints.required == false
    end

    test "sets appropriate timeout constraints" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach],
        enable_correlation: false
      }

      assert {:ok, ir_case} = OsintIRGenerator.generate_investigation_ir(params)

      Enum.each(ir_case.nodes, fn node ->
        assert Map.has_key?(node.constraints, :timeout_ms)
        assert node.constraints.timeout_ms > 0
      end)
    end
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "generates IR case quickly (<100ms)" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation, :whois],
        optional_sources: [:social],
        enable_correlation: true
      }

      {time_microseconds, {:ok, _ir_case}} =
        :timer.tc(fn -> OsintIRGenerator.generate_investigation_ir(params) end)

      time_ms = div(time_microseconds, 1000)
      assert time_ms < 100, "IR generation took #{time_ms}ms, expected <100ms"
    end

    @tag :benchmark
    test "handles large source lists efficiently" do
      params = %{
        investigation_type: :email,
        entity: "test@example.com",
        required_sources: [:breach, :reputation, :whois, :dns, :ssl, :social],
        optional_sources: [:threat_intel],
        enable_correlation: true
      }

      {time_microseconds, {:ok, ir_case}} =
        :timer.tc(fn -> OsintIRGenerator.generate_investigation_ir(params) end)

      time_ms = div(time_microseconds, 1000)
      assert time_ms < 200, "IR generation with large sources took #{time_ms}ms, expected <200ms"

      # Verify all nodes created
      fetch_nodes = Enum.filter(ir_case.nodes, &(&1.kind == :osint_fetch))
      assert length(fetch_nodes) == 7
    end
  end
end
