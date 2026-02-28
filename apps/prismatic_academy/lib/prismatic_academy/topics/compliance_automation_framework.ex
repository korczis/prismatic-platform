defmodule PrismaticAcademy.Topics.ComplianceAutomationFramework do
  @moduledoc """
  Compliance Automation Framework - Systematic Regulatory and Policy Automation

  This topic teaches learners how to design and implement automated compliance
  frameworks that continuously validate regulatory adherence, generate audit
  trails, and maintain policy enforcement across complex technical systems.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Template-based compliance workflow execution via playbook pattern
  - **Glossary**: Compliance terminology, regulatory concepts, audit frameworks
  - **Related Topics**: DevOps security, data analysis, formal methods

  ## Interactive Components

  - Compliance dashboard with real-time status
  - Policy as code editor and validator
  - Audit trail visualization
  - Regulatory mapping interface
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "compliance-automation-framework",
    title: "Compliance Automation Framework",
    description:
      "Master systematic approaches to compliance automation and regulatory adherence. Learn to implement policy as code, automate audit processes, and maintain continuous compliance across complex technical environments.",
    category: :compliance,
    difficulty: :intermediate,
    estimated_duration: 65,
    lab_type: "playbook",
    interconnections: %{
      labs: [
        "policy-as-code-workshop",
        "compliance-validation-lab",
        "audit-automation-exercise",
        "regulatory-mapping-lab",
        "evidence-collection-automation",
        "compliance-reporting-generator"
      ],
      glossary: [
        "regulatory-compliance",
        "policy-as-code",
        "audit-automation",
        "evidence-collection",
        "compliance-framework",
        "regulatory-mapping",
        "control-assessment",
        "compliance-monitoring"
      ],
      related_topics: [
        "devops-security-pipeline",
        "advanced-data-analysis",
        "formal-methods-software-security"
      ],
      prerequisites: [
        "basic-regulatory-concepts"
      ]
    },
    content_sections: [
      "regulatory_framework_mapping",
      "automated_compliance_checking",
      "policy_as_code_implementation",
      "audit_trail_management",
      "risk_assessment_automation",
      "continuous_monitoring"
    ],
    learning_objectives: [
      "Map regulatory requirements to technical implementations systematically",
      "Implement automated compliance checking and validation systems",
      "Design and deploy policy as code frameworks effectively",
      "Create comprehensive audit trail management systems",
      "Automate risk assessment and compliance scoring processes",
      "Establish continuous compliance monitoring and alerting"
    ],
    evidence_types: [
      "regulatory_mapping_accuracy",
      "automation_effectiveness",
      "policy_implementation_quality",
      "audit_trail_completeness",
      "risk_assessment_accuracy",
      "monitoring_coverage"
    ],
    success_criteria: %{
      "regulatory_mapping_completeness" => 90.0,
      "automation_coverage" => 85.0,
      "policy_implementation_quality" => 88.0,
      "audit_trail_integrity" => 95.0,
      "risk_assessment_accuracy" => 85.0,
      "monitoring_effectiveness" => 88.0
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      "regulatory_framework_mapping" => %{
        "title" => "Systematic Regulatory Framework Analysis and Mapping",
        "content" => """
        ## The COMPLY Framework: Categorize, Organize, Monitor, Policy, Leverage, Yield

        Regulatory framework mapping provides the foundation for compliance automation
        by systematically analyzing regulatory requirements and translating them into
        implementable technical controls and validation procedures.

        ### Categorize: Regulatory Requirement Analysis

        **Regulatory Landscape Assessment:**
        - Industry-specific regulation identification (GDPR, HIPAA, SOX, PCI-DSS)
        - Jurisdiction and applicability analysis
        - Regulatory hierarchy and precedence rules
        - Cross-regulation interaction and conflicts

        **Requirement Classification:**
        - Technical vs. administrative controls
        - Preventive vs. detective vs. corrective controls
        - Mandatory vs. advisory requirements
        - Risk-based vs. prescriptive regulations

        ### Organize: Control Framework Development

        **Control Taxonomy Creation:**
        - NIST Cybersecurity Framework alignment
        - ISO 27001/27002 control mapping
        - CIS Controls integration
        - Industry framework harmonization

        **Control Hierarchy Design:**
        - Policy level (strategic governance)
        - Standard level (specific requirements)
        - Procedure level (implementation steps)
        - Guideline level (best practices)

        ### Monitor: Gap Analysis and Assessment

        **Current State Assessment:**
        - Existing control inventory and analysis
        - Implementation maturity evaluation
        - Effectiveness assessment methodologies
        - Coverage gap identification

        **Future State Design:**
        - Target compliance posture definition
        - Control enhancement requirements
        - Implementation roadmap development
        - Resource and timeline planning

        ### Regulatory Change Management

        **Change Monitoring Systems:**
        - Regulatory update tracking and analysis
        - Impact assessment methodologies
        - Change implementation planning
        - Stakeholder communication protocols

        **Version Control and History:**
        - Regulatory requirement versioning
        - Change log maintenance
        - Historical compliance state tracking
        - Rollback and recovery procedures
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Regulatory landscape assessment",
          "Requirement classification",
          "Control framework development",
          "Gap analysis methodologies",
          "Change management systems",
          "Version control practices"
        ]
      },
      "automated_compliance_checking" => %{
        "title" => "Continuous Automated Compliance Validation",
        "content" => """
        ## Policy: Systematic Compliance Validation Systems

        Automated compliance checking transforms manual audit processes into
        continuous monitoring systems that provide real-time compliance status
        and proactive violation detection.

        ### Compliance Check Design Patterns

        **Rule-Based Validation:**
        - Boolean logic rule construction
        - Threshold-based compliance checks
        - Pattern matching for configuration validation
        - Regular expression-based content analysis

        **Policy Engine Architecture:**
        - Rule engine design and implementation
        - Decision table construction and maintenance
        - Workflow engine integration
        - Exception handling and escalation

        ### Configuration Compliance

        **Infrastructure Configuration Validation:**
        - Security configuration baseline comparison
        - Network security rule validation
        - Access control policy enforcement
        - Encryption and key management verification

        **Application Configuration Monitoring:**
        - Application security setting validation
        - Database configuration compliance
        - API security configuration checks
        - Third-party integration compliance

        ### Data Compliance Automation

        **Data Privacy and Protection:**
        - Personal data identification and classification
        - Data retention policy enforcement
        - Data access and usage monitoring
        - Cross-border data transfer compliance

        **Data Quality and Integrity:**
        - Data validation rule enforcement
        - Data lineage tracking and verification
        - Data backup and recovery compliance
        - Data archival policy implementation

        ### Process Compliance Validation

        **Workflow Compliance Checking:**
        - Approval workflow validation
        - Segregation of duties enforcement
        - Change management process compliance
        - Document review and approval tracking

        **Temporal Compliance Monitoring:**
        - Time-based policy enforcement
        - Deadline and milestone tracking
        - Periodic review and recertification
        - Expiration and renewal management
        """,
        "duration_minutes" => 13,
        "key_concepts" => [
          "Rule-based validation patterns",
          "Policy engine architecture",
          "Configuration compliance",
          "Data privacy automation",
          "Process compliance validation",
          "Temporal monitoring"
        ]
      },
      "policy_as_code_implementation" => %{
        "title" => "Policy as Code Design and Implementation",
        "content" => """
        ## Leverage: Executable Policy Implementation

        Policy as Code transforms compliance requirements into executable,
        version-controlled, and testable policy definitions that can be
        automatically applied and validated across technical systems.

        ### Policy Definition Languages

        **Declarative Policy Languages:**
        - Open Policy Agent (OPA) Rego language
        - HashiCorp Sentinel policy language
        - AWS Config Rules and CloudFormation Guard
        - Kubernetes OPA Gatekeeper policies

        **Policy Structure Design:**
        - Policy module organization and hierarchy
        - Reusable policy library development
        - Policy parameterization and configuration
        - Policy testing and validation frameworks

        ### Version Control and Lifecycle Management

        **Policy Development Workflow:**
        - Policy authoring and review processes
        - Version control integration (Git-based)
        - Automated testing and validation
        - Deployment and rollback procedures

        **Policy Change Management:**
        - Impact analysis for policy changes
        - Staged deployment strategies
        - A/B testing for policy effectiveness
        - Rollback and emergency procedures

        ### Policy Enforcement Architecture

        **Enforcement Points Integration:**
        - API gateway policy enforcement
        - Infrastructure provisioning controls
        - Runtime application policy enforcement
        - Data access and manipulation controls

        **Decision Point Design:**
        - Centralized vs. distributed policy decisions
        - Policy decision caching and performance
        - Real-time vs. batch policy evaluation
        - Policy conflict resolution mechanisms

        ### Policy Testing and Validation

        **Unit Testing for Policies:**
        - Test case development methodologies
        - Policy behavior validation
        - Edge case and boundary testing
        - Performance and scalability testing

        **Integration Testing:**
        - End-to-end policy workflow testing
        - System integration validation
        - User experience and usability testing
        - Compliance effectiveness verification
        """,
        "duration_minutes" => 11,
        "key_concepts" => [
          "Policy definition languages",
          "Version control integration",
          "Enforcement architecture",
          "Decision point design",
          "Policy testing frameworks",
          "Integration validation"
        ]
      },
      "audit_trail_management" => %{
        "title" => "Comprehensive Audit Trail Generation and Management",
        "content" => """
        ## Yield: Evidential Audit Trail Systems

        Audit trail management creates immutable, comprehensive records of all
        compliance-relevant activities, enabling forensic analysis, regulatory
        reporting, and continuous improvement of compliance processes.

        ### Audit Event Design

        **Event Classification and Taxonomy:**
        - Administrative actions and changes
        - Data access and modification events
        - System configuration changes
        - Policy enforcement actions and decisions

        **Event Data Structure:**
        - Standardized event schema design
        - Contextual information capture
        - Actor identification and authentication
        - Temporal precision and time synchronization

        ### Immutable Audit Storage

        **Tamper-Evident Storage Systems:**
        - Blockchain and distributed ledger integration
        - Cryptographic hashing and digital signatures
        - Write-once storage implementation
        - Chain of custody maintenance

        **Storage Architecture Design:**
        - High-availability and disaster recovery
        - Scalable storage and retrieval systems
        - Data compression and archival strategies
        - Cross-region replication and backup

        ### Audit Analysis and Reporting

        **Pattern Analysis and Anomaly Detection:**
        - Statistical baseline establishment
        - Anomalous behavior identification
        - Correlation analysis across events
        - Machine learning-based analysis

        **Regulatory Reporting Automation:**
        - Report template design and management
        - Automated data aggregation and analysis
        - Report generation and distribution
        - Regulatory submission automation

        ### Forensic Investigation Support

        **Event Correlation and Timeline Reconstruction:**
        - Cross-system event correlation
        - Timeline visualization and analysis
        - Causal relationship identification
        - Evidence package generation

        **Legal and Compliance Requirements:**
        - Legal hold and preservation procedures
        - Data export and format requirements
        - Privacy and redaction capabilities
        - Chain of custody documentation
        """,
        "duration_minutes" => 10,
        "key_concepts" => [
          "Event classification systems",
          "Immutable storage design",
          "Audit analysis automation",
          "Regulatory reporting",
          "Forensic investigation",
          "Legal compliance support"
        ]
      },
      "risk_assessment_automation" => %{
        "title" => "Automated Risk Assessment and Scoring",
        "content" => """
        ## Quantitative Risk Assessment Automation

        Risk assessment automation transforms subjective risk evaluations into
        systematic, data-driven processes that provide consistent, auditable,
        and actionable risk intelligence for compliance decision-making.

        ### Risk Taxonomy and Classification

        **Risk Category Framework:**
        - Operational risk identification and classification
        - Compliance and regulatory risk categories
        - Financial and business impact risks
        - Technology and cyber security risks

        **Risk Scoring Methodologies:**
        - Qualitative vs. quantitative scoring approaches
        - Risk matrix design and calibration
        - Multi-criteria decision analysis (MCDA)
        - Monte Carlo simulation for complex risks

        ### Automated Data Collection

        **Risk Indicator Development:**
        - Key Risk Indicators (KRI) identification
        - Leading vs. lagging indicator design
        - Real-time data collection mechanisms
        - Third-party data integration

        **Risk Data Sources:**
        - Internal system metrics and logs
        - External threat intelligence feeds
        - Regulatory compliance databases
        - Industry benchmark and peer data

        ### Risk Calculation Engines

        **Risk Model Implementation:**
        - Statistical risk modeling techniques
        - Machine learning risk prediction
        - Scenario analysis and stress testing
        - Dynamic risk model adjustment

        **Risk Aggregation and Correlation:**
        - Individual risk component aggregation
        - Cross-risk correlation analysis
        - Portfolio-level risk calculation
        - Risk concentration identification

        ### Risk Monitoring and Alerting

        **Threshold-Based Monitoring:**
        - Risk tolerance threshold definition
        - Dynamic threshold adjustment
        - Multi-level alerting systems
        - Escalation and notification procedures

        **Predictive Risk Analytics:**
        - Trend analysis and forecasting
        - Early warning system development
        - Risk scenario simulation
        - Impact prediction and modeling
        """,
        "duration_minutes" => 9,
        "key_concepts" => [
          "Risk taxonomy development",
          "Automated data collection",
          "Risk calculation engines",
          "Risk aggregation methods",
          "Monitoring and alerting",
          "Predictive analytics"
        ]
      },
      "continuous_monitoring" => %{
        "title" => "Continuous Compliance Monitoring and Improvement",
        "content" => """
        ## Real-Time Compliance Posture Management

        Continuous monitoring transforms compliance from periodic assessment
        activities into real-time organizational capabilities that adapt to
        changing regulatory landscapes and business requirements.

        ### Monitoring Architecture Design

        **Distributed Monitoring Infrastructure:**
        - Agent-based monitoring deployment
        - Centralized monitoring and aggregation
        - Edge computing for real-time analysis
        - Cloud-native monitoring solutions

        **Monitoring Data Pipeline:**
        - Stream processing architecture
        - Event-driven monitoring workflows
        - Data normalization and enrichment
        - Real-time analytics and correlation

        ### Compliance Dashboard Development

        **Executive Dashboard Design:**
        - High-level compliance posture visualization
        - Key Performance Indicators (KPI) display
        - Trend analysis and forecasting
        - Risk heat map and priority identification

        **Operational Dashboard Features:**
        - Real-time compliance status monitoring
        - Violation alerts and notifications
        - Remediation workflow tracking
        - Performance metrics and SLA monitoring

        ### Adaptive Monitoring Systems

        **Dynamic Monitoring Adjustment:**
        - Risk-based monitoring intensity
        - Seasonal and cyclical adjustments
        - Regulatory change adaptation
        - Performance optimization tuning

        **Machine Learning Integration:**
        - Anomaly detection and pattern recognition
        - Predictive compliance analytics
        - Automated threshold optimization
        - Intelligent alert prioritization

        ### Continuous Improvement Processes

        **Monitoring Effectiveness Assessment:**
        - False positive and negative analysis
        - Coverage gap identification
        - Response time optimization
        - Cost-benefit analysis

        **Feedback Loop Implementation:**
        - Stakeholder feedback collection
        - Monitoring system refinement
        - Process improvement integration
        - Knowledge management and sharing
        """,
        "duration_minutes" => 10,
        "key_concepts" => [
          "Distributed monitoring infrastructure",
          "Compliance dashboard design",
          "Adaptive monitoring systems",
          "Machine learning integration",
          "Effectiveness assessment",
          "Continuous improvement"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        "id" => "regulatory_mapping_workshop",
        "title" => "Comprehensive Regulatory Framework Mapping",
        "description" =>
          "Map complex regulatory requirements to technical implementation controls",
        "type" => "mapping_exercise",
        "estimated_duration" => 25,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Apply COMPLY framework systematically",
          "Map regulatory requirements to technical controls",
          "Design control frameworks and hierarchies",
          "Conduct comprehensive gap analysis"
        ],
        "setup" => %{
          "regulatory_frameworks" => ["GDPR", "HIPAA", "SOX", "PCI-DSS"],
          "mapping_tools" => ["requirement_analyzer", "control_mapper", "gap_analyzer"],
          "reference_materials" => [
            "regulation_texts",
            "industry_guidelines",
            "control_libraries"
          ],
          "output_templates" => ["mapping_matrix", "gap_analysis", "implementation_plan"]
        },
        "tasks" => [
          "Analyze regulatory requirements and categorize by type",
          "Map requirements to existing control frameworks",
          "Identify implementation gaps and priorities",
          "Design technical control implementation approach",
          "Create comprehensive mapping documentation"
        ],
        "success_criteria" => %{
          "mapping_completeness" => 90.0,
          "categorization_accuracy" => 88.0,
          "gap_analysis_thoroughness" => 85.0,
          "implementation_plan_quality" => 85.0
        }
      },
      %{
        "id" => "policy_as_code_development",
        "title" => "Policy as Code Implementation Project",
        "description" =>
          "Design and implement executable compliance policies using modern frameworks",
        "type" => "development_project",
        "estimated_duration" => 30,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Implement policy as code using OPA/Rego",
          "Design testable and maintainable policies",
          "Integrate policies with enforcement systems",
          "Establish policy lifecycle management"
        ],
        "setup" => %{
          "policy_languages" => ["rego", "sentinel", "cedar"],
          "enforcement_platforms" => ["kubernetes", "terraform", "api_gateway"],
          "testing_frameworks" => ["opa_test", "policy_simulator", "compliance_validator"],
          "version_control" => ["git", "policy_registry", "deployment_pipeline"]
        },
        "tasks" => [
          "Define policy requirements and specifications",
          "Implement policies using declarative languages",
          "Create comprehensive policy test suites",
          "Integrate policies with enforcement platforms",
          "Establish policy deployment and management workflows"
        ],
        "success_criteria" => %{
          "policy_implementation_quality" => 88.0,
          "test_coverage" => 90.0,
          "integration_success" => 85.0,
          "lifecycle_management_completeness" => 85.0
        }
      },
      %{
        "id" => "automated_compliance_monitoring",
        "title" => "Continuous Compliance Monitoring System",
        "description" => "Build real-time compliance monitoring and alerting infrastructure",
        "type" => "monitoring_system",
        "estimated_duration" => 35,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Design distributed monitoring architecture",
          "Implement real-time compliance validation",
          "Create comprehensive alerting systems",
          "Build compliance dashboards and reporting"
        ],
        "setup" => %{
          "monitoring_platforms" => ["prometheus", "grafana", "elk_stack", "splunk"],
          "data_sources" => ["application_logs", "system_metrics", "configuration_changes"],
          "alerting_systems" => ["pagerduty", "slack", "email", "webhook"],
          "dashboard_tools" => ["grafana", "kibana", "tableau", "custom_web_app"]
        },
        "tasks" => [
          "Design monitoring architecture and data flow",
          "Implement compliance rule engines and validators",
          "Configure real-time alerting and notification systems",
          "Create executive and operational dashboards",
          "Test monitoring effectiveness and performance"
        ],
        "success_criteria" => %{
          "monitoring_coverage" => 90.0,
          "alert_accuracy" => 85.0,
          "dashboard_usability" => 88.0,
          "system_performance" => 85.0
        }
      },
      %{
        "id" => "audit_automation_capstone",
        "title" => "Comprehensive Audit Automation Implementation",
        "description" => "Create end-to-end automated audit trail and reporting system",
        "type" => "capstone_project",
        "estimated_duration" => 25,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Implement immutable audit trail systems",
          "Automate regulatory report generation",
          "Design forensic investigation support",
          "Create audit analytics and insights"
        ],
        "setup" => %{
          "audit_platforms" => ["blockchain", "immutable_database", "log_management"],
          "reporting_tools" => ["jasper_reports", "crystal_reports", "custom_generators"],
          "analytics_engines" => ["elasticsearch", "splunk", "custom_ml_models"],
          "compliance_requirements" => ["regulatory_templates", "audit_standards"]
        },
        "tasks" => [
          "Design and implement audit event capture system",
          "Create immutable storage and retrieval infrastructure",
          "Develop automated report generation capabilities",
          "Build audit analytics and investigation tools",
          "Validate system against compliance requirements"
        ],
        "success_criteria" => %{
          "audit_trail_integrity" => 95.0,
          "report_automation_completeness" => 88.0,
          "analytics_capability" => 85.0,
          "compliance_validation_success" => 90.0
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      "compliance_dashboard" => %{
        "type" => "live_view_component",
        "component" => "ComplianceDashboard",
        "description" => "Real-time compliance posture monitoring and management",
        "features" => [
          "Real-time compliance status visualization",
          "Risk scoring and trend analysis",
          "Violation alerts and remediation tracking",
          "Regulatory change impact assessment"
        ],
        "integration" => %{
          "pubsub_topic" => "compliance_automation:monitoring",
          "update_frequency" => "real_time",
          "data_sources" => ["multiple_compliance_systems"]
        }
      },
      "policy_editor" => %{
        "type" => "alpine_js_component",
        "component" => "PolicyAsCodeEditor",
        "description" => "Interactive policy authoring and validation environment",
        "features" => [
          "Syntax-highlighted policy editing",
          "Real-time policy validation and testing",
          "Policy template library integration",
          "Version control and deployment integration"
        ],
        "integration" => %{
          "monaco_editor" => true,
          "policy_validator" => "integrated",
          "template_library" => "built_in"
        }
      },
      "regulatory_mapper" => %{
        "type" => "alpine_js_component",
        "component" => "RegulatoryRequirementMapper",
        "description" => "Interactive regulatory requirement mapping and analysis",
        "features" => [
          "Requirement visualization and categorization",
          "Control mapping and gap analysis",
          "Impact assessment and prioritization",
          "Implementation roadmap generation"
        ],
        "integration" => %{
          "d3_js" => true,
          "data_visualization" => "interactive",
          "export_capabilities" => ["pdf", "excel", "json"]
        }
      },
      "audit_analyzer" => %{
        "type" => "hybrid_component",
        "component" => "AuditTrailAnalyzer",
        "description" => "Comprehensive audit trail analysis and investigation platform",
        "features" => [
          "Timeline reconstruction and visualization",
          "Pattern analysis and anomaly detection",
          "Forensic investigation support",
          "Compliance evidence generation"
        ],
        "integration" => %{
          "backend_api" => "/api/v1/academy/audit_analysis",
          "ml_analytics" => "integrated",
          "forensic_tools" => "built_in"
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        "id" => "comply_framework_mastery",
        "title" => "COMPLY Framework Mastery Assessment",
        "description" => "Comprehensive evaluation of compliance automation framework skills",
        "type" => "practical_examination",
        "duration_minutes" => 50,
        "weight" => 30.0,
        "sections" => [
          %{
            "title" => "Regulatory Mapping and Analysis",
            "tasks" => 5,
            "points" => 35,
            "format" => "mapping_exercise"
          },
          %{
            "title" => "Policy as Code Implementation",
            "tasks" => 4,
            "points" => 35,
            "format" => "coding_implementation"
          },
          %{
            "title" => "Monitoring and Reporting Design",
            "tasks" => 3,
            "points" => 30,
            "format" => "system_design"
          }
        ],
        "passing_score" => 80.0
      },
      %{
        "id" => "automation_implementation_competency",
        "title" => "Compliance Automation Implementation Competency",
        "description" => "Technical implementation skills for compliance automation systems",
        "type" => "technical_implementation",
        "duration_minutes" => 45,
        "weight" => 25.0,
        "implementation_areas" => [
          "policy_engine_configuration",
          "monitoring_system_setup",
          "audit_trail_implementation",
          "reporting_automation"
        ],
        "evaluation_criteria" => %{
          "technical_accuracy" => 30,
          "system_integration_quality" => 25,
          "automation_effectiveness" => 25,
          "maintainability_and_scalability" => 20
        },
        "passing_score" => 75.0
      },
      %{
        "id" => "compliance_strategy_portfolio",
        "title" => "Compliance Strategy and Implementation Portfolio",
        "description" => "Portfolio demonstrating strategic compliance automation planning",
        "type" => "portfolio_assessment",
        "duration_minutes" => 40,
        "weight" => 25.0,
        "portfolio_components" => [
          "Regulatory analysis and mapping documentation",
          "Compliance automation architecture design",
          "Risk assessment and mitigation strategies",
          "Implementation roadmap and business case"
        ],
        "rubric" => %{
          "strategic_thinking_quality" => 25,
          "technical_design_soundness" => 30,
          "risk_assessment_thoroughness" => 25,
          "business_value_articulation" => 20
        },
        "passing_score" => 75.0
      },
      %{
        "id" => "integrated_compliance_capstone",
        "title" => "Integrated Compliance Automation Capstone",
        "description" => "End-to-end compliance automation system design and implementation",
        "type" => "capstone_project",
        "duration_minutes" => 60,
        "weight" => 20.0,
        "project_scope" => "complete_compliance_automation_system",
        "deliverables" => [
          "Regulatory requirement analysis and mapping",
          "Policy as code implementation and testing",
          "Monitoring and alerting system deployment",
          "Audit automation and reporting capabilities"
        ],
        "evaluation_criteria" => %{
          "system_completeness_and_integration" => 30,
          "technical_implementation_quality" => 25,
          "compliance_effectiveness_validation" => 25,
          "documentation_and_knowledge_transfer" => 20
        },
        "passing_score" => 80.0
      }
    ]
  end
end
