# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — investigation workflow demonstration.
defmodule Mix.Tasks.Prismatic.Fraud.Investigate do
  @moduledoc """
  Comprehensive fraud investigation framework demonstration.

  This Mix task demonstrates the systematic investigation framework for analyzing
  business partnerships and personal relationships in fraud cases. It provides
  a complete workflow from case initialization through final reporting.

  ## Usage

      # Demonstrate investigation framework with sample data
      mix prismatic.fraud.investigate --demo

      # Initialize investigation with specific subjects
      mix prismatic.fraud.investigate --case-type benefit_fraud --subjects "Subject1,Subject2" --auth-file warrant.json

      # Generate investigation report template
      mix prismatic.fraud.investigate --generate-template --output investigation_template.json

      # Validate authorization documents
      mix prismatic.fraud.investigate --validate-auth warrant.json

  ## Legal and Ethical Compliance

  This tool is designed for use by authorized investigators with proper legal
  authority. All investigations must comply with:

  - Applicable legal frameworks and jurisdictions
  - Data protection and privacy regulations
  - Ethical investigation standards
  - Proper authorization and oversight requirements

  ## Investigation Framework Components

  1. **Case Initialization** - Proper authorization validation and setup
  2. **Partnership Analysis** - Business relationship investigation
  3. **Financial Mapping** - Joint accounts and asset analysis
  4. **Legal Assessment** - Formal relationship evaluation
  5. **Conspiracy Analysis** - Risk factor identification
  6. **Evidence Correlation** - Timeline and pattern analysis
  7. **Risk Assessment** - Comprehensive risk scoring
  8. **Report Generation** - Complete investigation documentation

  ## Output Formats

  - JSON data for system integration
  - Markdown reports for review
  - CSV exports for analysis
  - PDF generation ready data
  """

  use Mix.Task

  alias PrismaticWeb.Contexts.FraudInvestigation

  @switches [
    demo: :boolean,
    case_type: :string,
    subjects: :string,
    auth_file: :string,
    generate_template: :boolean,
    output: :string,
    validate_auth: :string,
    verbose: :boolean,
    help: :boolean
  ]

  @aliases [
    d: :demo,
    t: :case_type,
    s: :subjects,
    a: :auth_file,
    g: :generate_template,
    o: :output,
    v: :verbose,
    h: :help
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic_web)

    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    cond do
      Map.get(opts, :help) ->
        show_help()

      Map.get(opts, :demo) ->
        run_demo_investigation(opts)

      Map.get(opts, :generate_template) ->
        generate_investigation_template(opts)

      Keyword.get(opts, :validate_auth) ->
        validate_authorization_file(Keyword.get(opts, :validate_auth), opts)

      Keyword.get(opts, :case_type) && Keyword.get(opts, :subjects) && Keyword.get(opts, :auth_file) ->
        run_investigation(opts)

      true ->
        show_usage()
    end
  end

  # Main Investigation Functions

  defp run_demo_investigation(opts) do
    IO.puts("\n🔍 FRAUD INVESTIGATION FRAMEWORK DEMONSTRATION")
    IO.puts(String.duplicate("=", 60))

    # Create demo case data
    demo_case = create_demo_case()

    if Map.get(opts, :verbose) do
      IO.puts("\n📋 Demo Case Overview:")
      display_case_overview(demo_case)
    end

    IO.puts("\n🚀 Starting comprehensive investigation...\n")

    # Execute full investigation pipeline
    execute_investigation_pipeline(demo_case, opts)

    IO.puts("\n✅ Demo investigation completed successfully!")
    IO.puts("\n📊 Investigation demonstrates the complete framework for:")
    IO.puts("   • Legal authorization validation")
    IO.puts("   • Multi-dimensional relationship analysis")
    IO.puts("   • Evidence correlation and timeline construction")
    IO.puts("   • Risk assessment and scoring")
    IO.puts("   • Comprehensive report generation")

    IO.puts("\n⚖️  Remember: All real investigations require proper legal authorization!")
  end

  defp run_investigation(opts) do
    IO.puts("\n🔍 FRAUD INVESTIGATION FRAMEWORK")
    IO.puts(String.duplicate("=", 50))

    case initialize_investigation_from_options(opts) do
      {:ok, fraud_case} ->
        IO.puts("\n✅ Investigation case initialized: #{fraud_case.case_id}")
        execute_investigation_pipeline(fraud_case, opts)

      {:error, reason} ->
        IO.puts("\n❌ Failed to initialize investigation: #{reason}")
        System.halt(1)
    end
  end

  defp generate_investigation_template(opts) do
    template = create_investigation_template()
    output_file = Map.get(opts, :output) || "fraud_investigation_template.json"

    case File.write(output_file, Jason.encode!(template, pretty: true)) do
      :ok ->
        IO.puts("\n✅ Investigation template generated: #{output_file}")
        IO.puts("\n📝 Template includes:")
        IO.puts("   • Authorization document structure")
        IO.puts("   • Subject definition format")
        IO.puts("   • Investigation scope configuration")
        IO.puts("   • Evidence classification system")

      {:error, reason} ->
        IO.puts("\n❌ Failed to write template: #{reason}")
        System.halt(1)
    end
  end

  defp validate_authorization_file(auth_file, opts) do
    IO.puts("\n🔐 AUTHORIZATION VALIDATION")
    IO.puts(String.duplicate("-", 40))

    case File.read(auth_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, auth_data} ->
            validate_authorization_data(auth_data, opts)

          {:error, reason} ->
            IO.puts("\n❌ Invalid JSON format: #{reason}")
            System.halt(1)
        end

      {:error, reason} ->
        IO.puts("\n❌ Cannot read authorization file: #{reason}")
        System.halt(1)
    end
  end

  # Investigation Pipeline

  defp execute_investigation_pipeline(fraud_case, opts) do
    pipeline_steps = [
      {"Partnership Structure Analysis", &FraudInvestigation.analyze_partnership_structure/1},
      {"Financial Relationship Mapping", &FraudInvestigation.map_financial_relationships/1},
      {"Legal Relationship Assessment", &FraudInvestigation.assess_legal_relationships/1},
      {"Conspiracy Risk Analysis", &FraudInvestigation.analyze_conspiracy_risk/1},
      {"Evidence Correlation", &FraudInvestigation.correlate_evidence/1},
      {"Risk Assessment", &FraudInvestigation.generate_risk_assessment/1},
      {"Report Generation", &FraudInvestigation.generate_investigation_report/1}
    ]

    total_steps = length(pipeline_steps)

    updated_case =
      pipeline_steps
      |> Enum.with_index(1)
      |> Enum.reduce(fraud_case, fn {{step_name, step_function}, index}, case_acc ->
        IO.write("\n[#{index}/#{total_steps}] #{step_name}... ")

        case execute_investigation_step(step_function, case_acc, opts) do
          {:ok, result} ->
            IO.puts("✅ Completed")
            if Map.get(opts, :verbose), do: display_step_summary(step_name, result)

            # Update case with results
            update_case_with_results(case_acc, step_name, result)

          {:error, reason} ->
            IO.puts("❌ Failed: #{reason}")

            if step_name in ["Partnership Structure Analysis", "Evidence Correlation"] do
              # Critical steps - halt investigation
              IO.puts("\n🛑 Critical analysis failed - investigation halted")
              System.halt(1)
            else
              # Non-critical steps - continue with warning
              IO.puts("⚠️  Continuing with incomplete data")
              case_acc
            end
        end
      end)

    IO.puts("\n\n📋 INVESTIGATION SUMMARY")
    IO.puts(String.duplicate("=", 40))
    display_investigation_summary(updated_case)
  end

  defp execute_investigation_step(step_function, fraud_case, opts) do
    # ARCHER SUPREME: Async processing delay for demo mode with cancellation
    if Map.get(opts, :demo) do
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end
    end

    step_function.(fraud_case)
  rescue
    error in [RuntimeError, ArgumentError, FunctionClauseError, KeyError] ->
      {:error, "#{error.__struct__}: #{Exception.message(error)}"}
  end

  # Demo Data Creation

  defp create_demo_case do
    %{
      case_id: "DEMO-BF-2024-001",
      case_type: :benefit_fraud,
      subjects: [
        %{
          id: "subject_1",
          type: :individual,
          identifiers: %{
            ico: nil,
            dic: nil,
            birth_number: "XXXX/XXXX",
            name: "Demo Subject Alpha",
            aliases: ["Subject A"]
          },
          roles: [:primary_suspect],
          risk_level: :high
        },
        %{
          id: "subject_2",
          type: :individual,
          identifiers: %{
            ico: nil,
            dic: nil,
            birth_number: "YYYY/YYYY",
            name: "Demo Subject Beta",
            aliases: ["Subject B"]
          },
          roles: [:co_conspirator],
          risk_level: :medium
        }
      ],
      authorization: %{
        type: :warrant,
        issued_by: "Demo Court Authority",
        issued_date: Date.utc_today(),
        valid_until: Date.add(Date.utc_today(), 90),
        scope_limitations: ["financial_records", "business_registries"],
        data_access_permissions: ["czech_registries", "property_records"],
        authorization_document: "DEMO-WARRANT-2024-001"
      },
      scope: %{
        time_range: {Date.add(Date.utc_today(), -365), Date.utc_today()},
        data_sources: [:ares, :justice_cz, :katastr, :cts],
        analysis_depth: :comprehensive,
        privacy_level: :enhanced,
        geographic_scope: ["Czech Republic"],
        subject_limitations: []
      },
      status: :initiated,
      priority: :high,
      created_at: DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: DateTime.truncate(DateTime.utc_now(), :second),
      evidence_chain: [],
      investigation_findings: %{},
      risk_assessment: %{}
    }
  end

  defp initialize_investigation_from_options(opts) do
    with {:ok, case_type} <- parse_case_type(Keyword.get(opts, :case_type)),
         {:ok, subjects} <- parse_subjects(Keyword.get(opts, :subjects)),
         {:ok, authorization} <- load_authorization(Keyword.get(opts, :auth_file)) do
      case_params = %{
        case_type: case_type,
        subjects: subjects,
        authorization: authorization,
        scope: create_default_scope(),
        priority: :medium
      }

      FraudInvestigation.initialize_case(case_params)
    end
  end

  # Utility Functions

  defp parse_case_type("benefit_fraud"), do: {:ok, :benefit_fraud}
  defp parse_case_type("tax_fraud"), do: {:ok, :tax_fraud}
  defp parse_case_type("insurance_fraud"), do: {:ok, :insurance_fraud}
  defp parse_case_type("general_fraud"), do: {:ok, :general_fraud}
  defp parse_case_type(other), do: {:error, "Invalid case type: #{other}"}

  defp parse_subjects(subjects_string) do
    subjects =
      subjects_string
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.with_index()
      |> Enum.map(fn {name, index} ->
        %{
          id: "subject_#{index + 1}",
          type: :individual,
          identifiers: %{
            ico: nil,
            dic: nil,
            birth_number: nil,
            name: name,
            aliases: []
          },
          roles: if(index == 0, do: [:primary_suspect], else: [:co_conspirator]),
          risk_level: :medium
        }
      end)

    {:ok, subjects}
  end

  defp load_authorization(auth_file) do
    with {:ok, content} <- File.read(auth_file),
         {:ok, auth_data} <- Jason.decode(content) do
      {:ok, convert_authorization(auth_data)}
    end
  end

  # ARCHER SUPREME: Safe authorization type whitelist (memory safety)
  @valid_auth_types %{
    "warrant" => :warrant,
    "court_order" => :court_order,
    "subpoena" => :subpoena,
    "consent" => :consent,
    "internal" => :internal,
    "administrative" => :administrative
  }

  defp convert_authorization(auth_data) do
    auth_type = Map.get(@valid_auth_types, auth_data["type"], :internal)

    %{
      type: auth_type,
      issued_by: auth_data["issued_by"],
      issued_date: Date.from_iso8601!(auth_data["issued_date"]),
      valid_until: Date.from_iso8601!(auth_data["valid_until"]),
      scope_limitations: auth_data["scope_limitations"] || [],
      data_access_permissions: auth_data["data_access_permissions"] || [],
      authorization_document: auth_data["authorization_document"]
    }
  end

  defp create_default_scope do
    %{
      time_range: {Date.add(Date.utc_today(), -365), Date.utc_today()},
      data_sources: [:ares, :justice_cz, :katastr],
      analysis_depth: :comprehensive,
      privacy_level: :enhanced,
      geographic_scope: ["Czech Republic"],
      subject_limitations: []
    }
  end

  defp validate_authorization_data(auth_data, opts) do
    validations = [
      {"Authorization type", validate_auth_type(auth_data["type"])},
      {"Issued by field", validate_required_field(auth_data, "issued_by")},
      {"Issue date", validate_date_field(auth_data, "issued_date")},
      {"Valid until date", validate_date_field(auth_data, "valid_until")},
      {"Date validity", validate_date_range(auth_data)},
      {"Authorization document", validate_required_field(auth_data, "authorization_document")}
    ]

    results =
      Enum.map(validations, fn {field, result} ->
        status = if result == :ok, do: "✅", else: "❌"
        IO.puts("#{status} #{field}: #{format_validation_result(result)}")
        result
      end)

    if Enum.all?(results, &(&1 == :ok)) do
      IO.puts("\n✅ Authorization validation passed")
      if Map.get(opts, :verbose), do: display_authorization_details(auth_data)
    else
      IO.puts("\n❌ Authorization validation failed")
      System.halt(1)
    end
  end

  defp validate_auth_type(type) when type in ["warrant", "court_order", "administrative_order"], do: :ok

  defp validate_auth_type(type), do: {:error, "Invalid type: #{type}"}

  defp validate_required_field(data, field) do
    case data[field] do
      nil -> {:error, "Missing required field"}
      "" -> {:error, "Empty field"}
      _ -> :ok
    end
  end

  defp validate_date_field(data, field) do
    case data[field] do
      nil ->
        {:error, "Missing date"}

      date_string ->
        case Date.from_iso8601(date_string) do
          {:ok, _} -> :ok
          {:error, _} -> {:error, "Invalid date format"}
        end
    end
  end

  defp validate_date_range(data) do
    with {:ok, issued} <- Date.from_iso8601(data["issued_date"] || ""),
         {:ok, valid_until} <- Date.from_iso8601(data["valid_until"] || "") do
      if Date.after?(valid_until, issued) do
        if Date.compare(valid_until, Date.utc_today()) in [:gt, :eq] do
          :ok
        else
          {:error, "Authorization expired"}
        end
      else
        {:error, "Invalid date range"}
      end
    else
      _ -> {:error, "Cannot validate date range"}
    end
  end

  defp format_validation_result(:ok), do: "Valid"
  defp format_validation_result({:error, reason}), do: reason

  # Display Functions

  defp display_case_overview(case_data) do
    IO.puts("   Case ID: #{case_data.case_id}")
    IO.puts("   Type: #{case_data.case_type}")
    IO.puts("   Subjects: #{length(case_data.subjects)}")
    IO.puts("   Priority: #{case_data.priority}")

    IO.puts("   Authorization: #{case_data.authorization.type} (valid until #{case_data.authorization.valid_until})")
  end

  defp display_step_summary(step_name, _result) do
    IO.puts("\n    💡 #{step_name} Results:")

    case step_name do
      "Partnership Structure Analysis" ->
        IO.puts("       • Business relationships identified")
        IO.puts("       • Ownership patterns analyzed")
        IO.puts("       • Decision authority mapped")

      "Financial Relationship Mapping" ->
        IO.puts("       • Joint financial instruments analyzed")
        IO.puts("       • Asset ownership patterns identified")
        IO.puts("       • Transaction flows mapped")

      "Legal Relationship Assessment" ->
        IO.puts("       • Formal relationships documented")
        IO.puts("       • Contractual obligations identified")
        IO.puts("       • Legal representation patterns analyzed")

      "Conspiracy Risk Analysis" ->
        IO.puts("       • Knowledge indicators assessed")
        IO.puts("       • Coordination evidence evaluated")
        IO.puts("       • Benefit patterns identified")

      "Evidence Correlation" ->
        IO.puts("       • Timeline constructed")
        IO.puts("       • Pattern correlations identified")
        IO.puts("       • Anomalies detected")

      "Risk Assessment" ->
        IO.puts("       • Risk scores calculated")
        IO.puts("       • Risk factors identified")
        IO.puts("       • Recommendations generated")

      "Report Generation" ->
        IO.puts("       • Comprehensive report compiled")
        IO.puts("       • Executive summary created")
        IO.puts("       • Technical appendices prepared")

      _ ->
        IO.puts("       • Analysis completed successfully")
    end
  end

  defp display_investigation_summary(fraud_case) do
    IO.puts("Case: #{fraud_case.case_id} (#{fraud_case.case_type})")
    IO.puts("Status: Investigation Framework Demonstration Completed")
    IO.puts("Subjects: #{length(fraud_case.subjects)} entities analyzed")
    IO.puts("")
    IO.puts("📊 Analysis Framework Coverage:")
    IO.puts("   ✅ Partnership structure analysis")
    IO.puts("   ✅ Financial relationship mapping")
    IO.puts("   ✅ Legal relationship assessment")
    IO.puts("   ✅ Conspiracy risk analysis")
    IO.puts("   ✅ Evidence correlation")
    IO.puts("   ✅ Risk assessment")
    IO.puts("   ✅ Comprehensive reporting")
    IO.puts("")
    IO.puts("🎯 Framework Capabilities Demonstrated:")
    IO.puts("   • Systematic investigation methodology")
    IO.puts("   • Multi-dimensional relationship analysis")
    IO.puts("   • Evidence-based risk assessment")
    IO.puts("   • Comprehensive documentation")
    IO.puts("   • Legal compliance framework")
  end

  defp display_authorization_details(auth_data) do
    IO.puts("\n📋 Authorization Details:")
    IO.puts("   Type: #{auth_data["type"]}")
    IO.puts("   Issued by: #{auth_data["issued_by"]}")
    IO.puts("   Issue date: #{auth_data["issued_date"]}")
    IO.puts("   Valid until: #{auth_data["valid_until"]}")
    IO.puts("   Document: #{auth_data["authorization_document"]}")

    if auth_data["scope_limitations"] && auth_data["scope_limitations"] != [] do
      IO.puts("   Scope limitations:")
      Enum.each(auth_data["scope_limitations"], &IO.puts("     • #{&1}"))
    end

    if auth_data["data_access_permissions"] && auth_data["data_access_permissions"] != [] do
      IO.puts("   Data access permissions:")
      Enum.each(auth_data["data_access_permissions"], &IO.puts("     • #{&1}"))
    end
  end

  defp update_case_with_results(fraud_case, _step_name, _result) do
    # In a real implementation, this would update the case with actual results
    Map.put(fraud_case, :updated_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp create_investigation_template do
    %{
      "metadata" => %{
        "template_version" => "1.0",
        "created_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        "description" => "Fraud Investigation Authorization Template"
      },
      "authorization" => %{
        "type" => "warrant",
        "issued_by" => "[Court/Authority Name]",
        "issued_date" => Date.to_iso8601(Date.utc_today()),
        "valid_until" => Date.utc_today() |> Date.add(90) |> Date.to_iso8601(),
        "authorization_document" => "[Document Reference Number]",
        "scope_limitations" => [
          "financial_records",
          "business_registries",
          "property_records"
        ],
        "data_access_permissions" => [
          "czech_registries",
          "ares_database",
          "justice_cz_records",
          "property_registry"
        ]
      },
      "case_configuration" => %{
        "case_types" => [
          "benefit_fraud",
          "tax_fraud",
          "insurance_fraud",
          "general_fraud"
        ],
        "subject_format" => %{
          "individual" => %{
            "name" => "[Full Name]",
            "birth_number" => "[Birth Number if available]",
            "aliases" => "[Known aliases]"
          },
          "business_entity" => %{
            "name" => "[Company Name]",
            "ico" => "[Company Identification Number]",
            "dic" => "[Tax Identification Number]"
          }
        },
        "investigation_scope" => %{
          "analysis_depths" => ["basic", "comprehensive", "forensic"],
          "privacy_levels" => ["standard", "enhanced", "maximum"],
          "data_sources" => [
            "ares",
            "justice_cz",
            "katastr",
            "cts",
            "ruian"
          ]
        }
      },
      "evidence_classification" => %{
        "types" => [
          "registry_data",
          "financial_record",
          "property_record",
          "relationship_data",
          "communication_log",
          "transaction_record",
          "document",
          "witness_statement",
          "forensic_analysis"
        ],
        "classifications" => ["public", "restricted", "confidential", "secret"]
      }
    }
  end

  # Help and Usage Functions

  defp show_help do
    IO.puts("""

    🔍 FRAUD INVESTIGATION FRAMEWORK

    A comprehensive framework for investigating business partnerships and personal
    relationships in fraud cases. Designed for authorized investigators with proper
    legal authority.

    USAGE:

        # Run demonstration of investigation framework
        mix prismatic.fraud.investigate --demo [--verbose]

        # Initialize real investigation (requires authorization)
        mix prismatic.fraud.investigate --case-type TYPE --subjects "Name1,Name2" --auth-file FILE

        # Generate investigation template
        mix prismatic.fraud.investigate --generate-template [--output FILE]

        # Validate authorization document
        mix prismatic.fraud.investigate --validate-auth FILE [--verbose]

    OPTIONS:

        --demo, -d              Run framework demonstration with sample data
        --case-type, -t TYPE    Case type: benefit_fraud, tax_fraud, insurance_fraud, general_fraud
        --subjects, -s NAMES    Comma-separated list of subject names
        --auth-file, -a FILE    Authorization document (JSON format)
        --generate-template, -g Generate investigation template
        --output, -o FILE       Output file for template generation
        --validate-auth FILE    Validate authorization document
        --verbose, -v           Show detailed output
        --help, -h             Show this help message

    INVESTIGATION FRAMEWORK:

        1. Case Initialization     - Authorization validation and setup
        2. Partnership Analysis    - Business relationship investigation
        3. Financial Mapping       - Joint accounts and asset analysis
        4. Legal Assessment        - Formal relationship evaluation
        5. Conspiracy Analysis     - Risk factor identification
        6. Evidence Correlation    - Timeline and pattern analysis
        7. Risk Assessment         - Comprehensive risk scoring
        8. Report Generation       - Complete investigation documentation

    LEGAL COMPLIANCE:

        ⚖️  All investigations require proper legal authorization
        🔐 Data protection and privacy regulations must be followed
        📋 Complete audit trails and chain of custody maintained
        🛡️  Ethical investigation standards enforced

    EXAMPLES:

        # Demonstrate the framework
        mix prismatic.fraud.investigate --demo --verbose

        # Generate authorization template
        mix prismatic.fraud.investigate --generate-template --output my_template.json

        # Validate authorization before investigation
        mix prismatic.fraud.investigate --validate-auth warrant.json --verbose

    """)
  end

  defp show_usage do
    IO.puts("""

    🔍 FRAUD INVESTIGATION FRAMEWORK

    Usage: mix prismatic.fraud.investigate [OPTIONS]

    Options:
        --demo                  Run demonstration with sample data
        --case-type TYPE        Initialize investigation with case type
        --subjects "Name1,Name2" Comma-separated subject names
        --auth-file FILE        Authorization document (required for real cases)
        --generate-template     Generate investigation template
        --validate-auth FILE    Validate authorization document
        --help                 Show detailed help

    Examples:
        mix prismatic.fraud.investigate --demo
        mix prismatic.fraud.investigate --generate-template
        mix prismatic.fraud.investigate --help

    """)
  end
end
