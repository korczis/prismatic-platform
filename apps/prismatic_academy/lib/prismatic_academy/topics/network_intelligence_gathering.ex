defmodule PrismaticAcademy.Topics.NetworkIntelligenceGathering do
  @moduledoc """
  Network Intelligence Gathering - Systematic Network Reconnaissance and Analysis

  This topic teaches learners how to systematically gather intelligence about
  network infrastructure, services, and potential vulnerabilities through
  structured reconnaissance methodologies and correlation analysis.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Playbook-driven network analysis with OSINT tool integration
  - **Glossary**: Networking terminology, OSINT methodologies, intelligence concepts
  - **Related Topics**: OSINT signal synthesis, DevOps security, advanced data analysis

  ## Interactive Components

  - Network topology visualization
  - Service enumeration dashboard
  - Intelligence correlation matrix
  - Report generation interface
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "network-intelligence-gathering",
    title: "Network Intelligence Gathering",
    description:
      "Master systematic network reconnaissance and intelligence gathering techniques. Learn to map network infrastructure, enumerate services, and correlate intelligence findings for comprehensive network assessment.",
    category: :osint,
    difficulty: :intermediate,
    estimated_duration: 55,
    lab_type: "playbook",
    interconnections: %{
      labs: [
        "network-reconnaissance-lab",
        "service-enumeration-workshop",
        "traffic-analysis-sandbox",
        "infrastructure-mapping-lab",
        "osint-correlation-engine",
        "intelligence-reporting-lab"
      ],
      glossary: [
        "network-reconnaissance",
        "service-enumeration",
        "traffic-analysis",
        "infrastructure-mapping",
        "osint-methodology",
        "intelligence-correlation",
        "network-topology",
        "vulnerability-assessment"
      ],
      related_topics: [
        "osint-signal-synthesis",
        "devops-security-pipeline",
        "advanced-data-analysis"
      ],
      prerequisites: [
        "basic-networking-fundamentals"
      ]
    },
    content_sections: [
      "network_reconnaissance_techniques",
      "traffic_analysis_methods",
      "infrastructure_mapping",
      "service_enumeration",
      "correlation_analysis",
      "intelligence_reporting"
    ],
    learning_objectives: [
      "Master systematic network reconnaissance methodologies",
      "Develop advanced traffic analysis and interpretation skills",
      "Create comprehensive infrastructure maps and topology diagrams",
      "Perform thorough service enumeration and fingerprinting",
      "Correlate intelligence findings across multiple sources",
      "Generate actionable intelligence reports from network data"
    ],
    evidence_types: [
      "reconnaissance_methodology",
      "traffic_analysis",
      "infrastructure_mapping",
      "service_fingerprinting",
      "intelligence_correlation",
      "reporting_quality"
    ],
    success_criteria: %{
      "reconnaissance_completeness" => 85.0,
      "traffic_analysis_accuracy" => 88.0,
      "infrastructure_mapping_detail" => 90.0,
      "service_enumeration_coverage" => 85.0,
      "correlation_effectiveness" => 80.0,
      "report_quality_score" => 85.0
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      "network_reconnaissance_techniques" => %{
        "title" => "Systematic Network Reconnaissance Methodology",
        "content" => """
        ## The NETWORK Framework: Navigate, Enumerate, Trace, Witness, Observe, Report, Correlate

        Network reconnaissance forms the foundation of intelligence gathering operations,
        requiring systematic methodology to ensure comprehensive coverage while maintaining
        operational security and legal compliance.

        ### Navigate: Initial Network Discovery

        **Passive Reconnaissance:**
        - WHOIS database interrogation for domain ownership
        - DNS record enumeration (A, AAAA, MX, NS, TXT, SRV)
        - Certificate transparency log analysis
        - Search engine dorking for exposed information

        **Active Reconnaissance:**
        - Network ping sweeps and host discovery
        - Port scanning methodologies (TCP/UDP)
        - Service version detection and fingerprinting
        - Operating system fingerprinting techniques

        ### Enumerate: Service and Resource Discovery

        **Port Scanning Strategies:**
        - TCP connect scans for reliable service detection
        - SYN stealth scanning for covert reconnaissance
        - UDP scanning for connectionless services
        - Timing considerations for evasion

        **Service Fingerprinting:**
        - Banner grabbing for service identification
        - Protocol-specific probes and responses
        - SSL/TLS certificate analysis
        - HTTP header analysis and fingerprinting

        ### Trace: Network Path and Topology Analysis

        **Routing Analysis:**
        - Traceroute path discovery techniques
        - Network topology inference methods
        - Border gateway and routing analysis
        - Network boundary identification

        **Infrastructure Mapping:**
        - Physical and logical network separation
        - Network device identification and classification
        - Network segmentation analysis
        - DMZ and internal network identification
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Passive vs active reconnaissance",
          "DNS enumeration techniques",
          "Port scanning methodologies",
          "Service fingerprinting",
          "Network topology inference",
          "Infrastructure boundary analysis"
        ]
      },
      "traffic_analysis_methods" => %{
        "title" => "Advanced Network Traffic Analysis",
        "content" => """
        ## Traffic Pattern Recognition and Analysis

        Network traffic analysis provides deep insights into network behavior,
        communication patterns, and potential security issues through systematic
        packet inspection and flow analysis.

        ### Packet Capture and Analysis

        **Capture Strategies:**
        - Strategic placement of capture points
        - Full packet capture vs. flow-based analysis
        - Sampling techniques for high-volume networks
        - Legal and ethical considerations for packet capture

        **Protocol Analysis:**
        - Layer 2/3 protocol behavior analysis
        - Application protocol dissection
        - Encrypted traffic metadata analysis
        - Protocol anomaly detection

        ### Flow-Based Traffic Analysis

        **Flow Record Analysis:**
        - NetFlow/sFlow/IPFIX analysis techniques
        - Connection pattern identification
        - Bandwidth utilization patterns
        - Communication frequency analysis

        **Behavioral Analysis:**
        - Normal baseline establishment
        - Anomalous behavior detection
        - Communication pattern clustering
        - Temporal analysis of network activity

        ### Advanced Analysis Techniques

        **Statistical Analysis:**
        - Traffic volume trend analysis
        - Protocol distribution analysis
        - Geolocation-based traffic patterns
        - Time-series analysis of network metrics

        **Machine Learning Applications:**
        - Unsupervised clustering of traffic patterns
        - Anomaly detection using statistical models
        - Classification of network applications
        - Predictive analysis of network behavior
        """,
        "duration_minutes" => 10,
        "key_concepts" => [
          "Packet capture strategies",
          "Protocol analysis techniques",
          "Flow-based analysis",
          "Behavioral pattern recognition",
          "Statistical traffic analysis",
          "ML-based anomaly detection"
        ]
      },
      "infrastructure_mapping" => %{
        "title" => "Comprehensive Infrastructure Mapping",
        "content" => """
        ## Network Infrastructure Discovery and Documentation

        Infrastructure mapping creates comprehensive understanding of network
        architecture, dependencies, and potential attack vectors through
        systematic discovery and documentation methodologies.

        ### Physical Infrastructure Analysis

        **Network Device Discovery:**
        - Router and switch identification
        - Firewall and security appliance detection
        - Load balancer and proxy identification
        - Network storage and backup systems

        **Infrastructure Relationships:**
        - Network device interconnections
        - Redundancy and failover mechanisms
        - Network segmentation boundaries
        - Trust relationship mapping

        ### Logical Infrastructure Mapping

        **Network Segmentation:**
        - VLAN configuration analysis
        - Subnet organization and addressing
        - Network access control boundaries
        - Logical isolation mechanisms

        **Service Dependencies:**
        - Critical service identification
        - Inter-service communication patterns
        - Database and storage dependencies
        - Authentication and authorization flows

        ### Cloud and Hybrid Infrastructure

        **Cloud Resource Discovery:**
        - Public cloud service enumeration
        - Container and orchestration platform detection
        - CDN and edge service identification
        - Third-party service integration analysis

        **Hybrid Architecture Analysis:**
        - On-premises to cloud connections
        - VPN and private connection analysis
        - Hybrid identity and access management
        - Data flow and synchronization patterns
        """,
        "duration_minutes" => 8,
        "key_concepts" => [
          "Physical infrastructure discovery",
          "Network device relationships",
          "Logical segmentation analysis",
          "Service dependency mapping",
          "Cloud resource enumeration",
          "Hybrid architecture patterns"
        ]
      },
      "service_enumeration" => %{
        "title" => "Systematic Service Enumeration and Fingerprinting",
        "content" => """
        ## Comprehensive Service Discovery and Analysis

        Service enumeration provides detailed understanding of network-accessible
        services, their configurations, and potential security implications
        through systematic probing and analysis techniques.

        ### Service Discovery Techniques

        **Port-Based Discovery:**
        - Standard port service assumptions
        - Non-standard port service detection
        - Service version identification
        - Configuration option enumeration

        **Protocol-Specific Enumeration:**
        - HTTP/HTTPS service analysis
        - SSH service configuration analysis
        - DNS service capabilities and zones
        - Mail service configuration and capabilities

        ### Application Fingerprinting

        **Web Application Analysis:**
        - Technology stack identification
        - Framework and CMS detection
        - Directory and file enumeration
        - API endpoint discovery

        **Database Service Analysis:**
        - Database type and version detection
        - Authentication mechanism analysis
        - Database schema enumeration
        - Backup and replication analysis

        ### Vulnerability Assessment Integration

        **Service-Specific Vulnerabilities:**
        - Known vulnerability database correlation
        - Configuration weakness identification
        - Default credential analysis
        - Patch level assessment

        **Risk Prioritization:**
        - Service criticality assessment
        - Exposure level analysis
        - Exploitation difficulty evaluation
        - Business impact estimation
        """,
        "duration_minutes" => 9,
        "key_concepts" => [
          "Port-based service discovery",
          "Protocol-specific enumeration",
          "Application fingerprinting",
          "Database service analysis",
          "Vulnerability correlation",
          "Risk prioritization"
        ]
      },
      "correlation_analysis" => %{
        "title" => "Intelligence Correlation and Synthesis",
        "content" => """
        ## Multi-Source Intelligence Integration

        Correlation analysis combines information from multiple reconnaissance
        sources to create comprehensive intelligence pictures and identify
        patterns that may not be apparent from individual data sources.

        ### Data Source Integration

        **Technical Intelligence Sources:**
        - Network reconnaissance data
        - Service enumeration results
        - Traffic analysis findings
        - Vulnerability assessment data

        **Open Source Intelligence:**
        - Public database information
        - Social media and public communications
        - Technical documentation and forums
        - Breach data and security advisories

        ### Correlation Methodologies

        **Entity Resolution:**
        - IP address and hostname correlation
        - Service and application relationships
        - Identity and access pattern correlation
        - Infrastructure ownership analysis

        **Temporal Analysis:**
        - Timeline construction from multiple sources
        - Activity pattern correlation
        - Change detection and analysis
        - Trend identification and projection

        ### Pattern Recognition

        **Infrastructure Patterns:**
        - Network architecture commonalities
        - Service deployment patterns
        - Security control implementations
        - Operational behavior patterns

        **Behavioral Patterns:**
        - User access patterns
        - Service utilization trends
        - Communication frequency analysis
        - Anomalous behavior identification
        """,
        "duration_minutes" => 8,
        "key_concepts" => [
          "Multi-source integration",
          "Entity resolution techniques",
          "Temporal correlation analysis",
          "Pattern recognition methods",
          "Infrastructure pattern analysis",
          "Behavioral correlation"
        ]
      },
      "intelligence_reporting" => %{
        "title" => "Actionable Intelligence Report Generation",
        "content" => """
        ## Professional Intelligence Communication

        Intelligence reporting transforms technical findings into actionable
        insights that stakeholders can understand and act upon, requiring
        clear communication and appropriate threat contextualization.

        ### Report Structure and Content

        **Executive Summary:**
        - Key findings and risk assessment
        - Business impact analysis
        - Recommended immediate actions
        - Strategic recommendations

        **Technical Analysis:**
        - Detailed methodology description
        - Comprehensive findings documentation
        - Evidence and supporting data
        - Confidence assessment for findings

        ### Risk Assessment and Prioritization

        **Threat Modeling:**
        - Attack vector identification
        - Likelihood assessment
        - Impact evaluation
        - Risk score calculation

        **Remediation Recommendations:**
        - Priority-based action items
        - Implementation timeline suggestions
        - Resource requirement estimates
        - Success measurement criteria

        ### Visual Communication

        **Network Diagrams:**
        - Infrastructure topology visualization
        - Service relationship diagrams
        - Data flow illustrations
        - Attack path visualizations

        **Data Visualization:**
        - Risk heat maps
        - Trend analysis charts
        - Correlation matrices
        - Comparative analysis graphics
        """,
        "duration_minutes" => 8,
        "key_concepts" => [
          "Report structure design",
          "Executive communication",
          "Risk assessment methodology",
          "Remediation prioritization",
          "Network visualization",
          "Data presentation techniques"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        "id" => "comprehensive_network_reconnaissance",
        "title" => "Comprehensive Network Reconnaissance Campaign",
        "description" => "Execute systematic network reconnaissance using NETWORK framework",
        "type" => "reconnaissance_campaign",
        "estimated_duration" => 25,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Apply NETWORK framework systematically",
          "Execute passive and active reconnaissance",
          "Document findings comprehensively",
          "Maintain operational security throughout"
        ],
        "setup" => %{
          "target_environment" => "simulated_corporate_network",
          "tools" => ["nmap", "masscan", "dig", "whois", "nslookup"],
          "osint_tools" => ["shodan", "censys", "builtwith"],
          "documentation" => "structured_recon_templates"
        },
        "tasks" => [
          "Perform comprehensive WHOIS and DNS analysis",
          "Execute systematic port scanning campaign",
          "Conduct service fingerprinting and enumeration",
          "Map network topology and infrastructure relationships",
          "Generate comprehensive reconnaissance report"
        ],
        "success_criteria" => %{
          "reconnaissance_completeness" => 90.0,
          "methodology_adherence" => 85.0,
          "documentation_quality" => 88.0,
          "operational_security" => 95.0
        }
      },
      %{
        "id" => "traffic_analysis_investigation",
        "title" => "Network Traffic Analysis Investigation",
        "description" =>
          "Analyze network traffic patterns to identify infrastructure and behavioral patterns",
        "type" => "traffic_analysis",
        "estimated_duration" => 20,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Analyze packet captures systematically",
          "Identify protocol patterns and anomalies",
          "Correlate traffic with infrastructure findings",
          "Generate behavioral analysis reports"
        ],
        "setup" => %{
          "traffic_samples" => [
            "corporate_network_pcap",
            "dmz_traffic_flows",
            "internal_communications"
          ],
          "analysis_tools" => ["wireshark", "tshark", "tcpdump", "ntopng"],
          "flow_tools" => ["nfcapd", "softflowd", "pmacct"],
          "visualization" => ["grafana", "kibana", "custom_dashboards"]
        },
        "tasks" => [
          "Analyze packet captures for service identification",
          "Identify communication patterns and relationships",
          "Detect protocol anomalies and unusual behavior",
          "Create network communication diagrams",
          "Generate traffic analysis intelligence report"
        ],
        "success_criteria" => %{
          "pattern_identification_accuracy" => 85.0,
          "anomaly_detection_rate" => 80.0,
          "correlation_effectiveness" => 88.0,
          "visualization_clarity" => 85.0
        }
      },
      %{
        "id" => "infrastructure_mapping_project",
        "title" => "Complete Infrastructure Mapping Project",
        "description" =>
          "Create comprehensive infrastructure maps integrating multiple intelligence sources",
        "type" => "mapping_project",
        "estimated_duration" => 30,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Integrate reconnaissance and traffic analysis findings",
          "Create detailed infrastructure diagrams",
          "Document service dependencies and relationships",
          "Assess security implications of infrastructure design"
        ],
        "setup" => %{
          "mapping_tools" => ["draw.io", "visio", "lucidchart", "graphviz"],
          "data_sources" => ["reconnaissance_results", "traffic_analysis", "osint_findings"],
          "documentation" => ["infrastructure_templates", "security_assessment_guides"]
        },
        "tasks" => [
          "Synthesize data from multiple intelligence sources",
          "Create detailed network topology diagrams",
          "Document critical service dependencies",
          "Identify security control gaps and recommendations",
          "Generate comprehensive infrastructure assessment"
        ],
        "success_criteria" => %{
          "data_integration_completeness" => 90.0,
          "diagram_accuracy" => 88.0,
          "dependency_documentation" => 85.0,
          "security_assessment_quality" => 85.0
        }
      },
      %{
        "id" => "intelligence_reporting_capstone",
        "title" => "Professional Intelligence Report Generation",
        "description" => "Create executive-level intelligence reports from technical findings",
        "type" => "reporting_project",
        "estimated_duration" => 15,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Transform technical findings into executive insights",
          "Create risk-prioritized recommendations",
          "Design effective visual communications",
          "Present actionable intelligence clearly"
        ],
        "setup" => %{
          "report_templates" => ["executive_summary", "technical_analysis", "risk_assessment"],
          "visualization_tools" => ["tableau", "power_bi", "matplotlib", "d3.js"],
          "case_studies" => ["corporate_assessment", "compliance_audit", "security_review"]
        },
        "tasks" => [
          "Create executive summary with key findings",
          "Develop risk-based recommendation priorities",
          "Design clear network and risk visualizations",
          "Present findings to simulated stakeholder audience",
          "Incorporate feedback and refine reporting approach"
        ],
        "success_criteria" => %{
          "executive_communication_clarity" => 90.0,
          "risk_prioritization_accuracy" => 85.0,
          "visualization_effectiveness" => 88.0,
          "stakeholder_feedback_score" => 85.0
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      "network_topology_visualizer" => %{
        "type" => "alpine_js_component",
        "component" => "NetworkTopologyVisualizer",
        "description" => "Interactive network topology mapping and visualization",
        "features" => [
          "Drag-and-drop network diagram creation",
          "Real-time topology updates",
          "Service relationship visualization",
          "Security boundary highlighting"
        ],
        "integration" => %{
          "d3_js" => true,
          "data_binding" => "reactive",
          "export_formats" => ["svg", "png", "json"]
        }
      },
      "reconnaissance_dashboard" => %{
        "type" => "live_view_component",
        "component" => "ReconnaissanceDashboard",
        "description" => "Real-time reconnaissance progress and results dashboard",
        "features" => [
          "Live scan progress monitoring",
          "Service discovery visualization",
          "Finding categorization and filtering",
          "Export and reporting integration"
        ],
        "integration" => %{
          "pubsub_topic" => "network_intelligence:reconnaissance",
          "update_frequency" => "real_time",
          "persistence" => "session_scoped"
        }
      },
      "correlation_matrix" => %{
        "type" => "alpine_js_component",
        "component" => "IntelligenceCorrelationMatrix",
        "description" => "Multi-source intelligence correlation and analysis interface",
        "features" => [
          "Cross-source data correlation",
          "Pattern highlighting and analysis",
          "Confidence scoring visualization",
          "Interactive filtering and querying"
        ],
        "integration" => %{
          "chart_js" => true,
          "data_processing" => "client_side",
          "search_integration" => "fuzzy_matching"
        }
      },
      "report_generator" => %{
        "type" => "hybrid_component",
        "component" => "IntelligenceReportGenerator",
        "description" => "Automated intelligence report generation and formatting",
        "features" => [
          "Template-based report generation",
          "Risk scoring and prioritization",
          "Visual element integration",
          "Multi-format export capabilities"
        ],
        "integration" => %{
          "backend_api" => "/api/v1/academy/report_generation",
          "template_engine" => "liquid",
          "export_formats" => ["pdf", "docx", "html", "json"]
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        "id" => "network_framework_mastery",
        "title" => "NETWORK Framework Mastery Assessment",
        "description" => "Comprehensive evaluation of systematic network reconnaissance skills",
        "type" => "practical_examination",
        "duration_minutes" => 45,
        "weight" => 30.0,
        "sections" => [
          %{
            "title" => "Reconnaissance Methodology",
            "tasks" => 6,
            "points" => 40,
            "format" => "hands_on_reconnaissance"
          },
          %{
            "title" => "Traffic Analysis Skills",
            "tasks" => 4,
            "points" => 30,
            "format" => "packet_analysis"
          },
          %{
            "title" => "Infrastructure Mapping",
            "tasks" => 3,
            "points" => 30,
            "format" => "diagram_creation"
          }
        ],
        "passing_score" => 75.0
      },
      %{
        "id" => "intelligence_correlation_competency",
        "title" => "Intelligence Correlation and Analysis Competency",
        "description" => "Assessment of multi-source intelligence integration skills",
        "type" => "analytical_assessment",
        "duration_minutes" => 40,
        "weight" => 25.0,
        "scenarios" => [
          "corporate_infrastructure_analysis",
          "security_incident_investigation",
          "compliance_audit_support"
        ],
        "evaluation_criteria" => %{
          "data_integration_quality" => 25,
          "pattern_recognition_accuracy" => 30,
          "correlation_effectiveness" => 25,
          "insight_generation" => 20
        },
        "passing_score" => 80.0
      },
      %{
        "id" => "professional_reporting_portfolio",
        "title" => "Professional Intelligence Reporting Portfolio",
        "description" => "Portfolio-based assessment of intelligence communication skills",
        "type" => "portfolio_assessment",
        "duration_minutes" => 50,
        "weight" => 25.0,
        "deliverables" => [
          "Executive summary report for corporate leadership",
          "Technical analysis report for security teams",
          "Risk assessment report with prioritized recommendations",
          "Visual intelligence presentation for stakeholders"
        ],
        "rubric" => %{
          "executive_communication" => 25,
          "technical_accuracy" => 25,
          "risk_assessment_quality" => 25,
          "visual_design_effectiveness" => 25
        },
        "passing_score" => 75.0
      },
      %{
        "id" => "integrated_intelligence_capstone",
        "title" => "Integrated Network Intelligence Capstone",
        "description" => "Comprehensive network intelligence gathering and reporting project",
        "type" => "capstone_project",
        "duration_minutes" => 60,
        "weight" => 20.0,
        "scope" => "complete_network_intelligence_assessment",
        "requirements" => [
          "End-to-end reconnaissance campaign execution",
          "Multi-source intelligence correlation and analysis",
          "Professional-grade intelligence report generation",
          "Stakeholder presentation and Q&A session"
        ],
        "evaluation_criteria" => %{
          "methodology_rigor" => 30,
          "technical_execution_quality" => 25,
          "analysis_and_correlation" => 25,
          "communication_effectiveness" => 20
        },
        "passing_score" => 80.0
      }
    ]
  end
end
