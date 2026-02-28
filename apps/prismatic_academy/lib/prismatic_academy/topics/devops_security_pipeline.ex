defmodule PrismaticAcademy.Topics.DevOpsSecurityPipeline do
  @moduledoc """
  DevOps Security Pipeline Integration - Security-First Development Operations

  This topic teaches learners how to integrate security controls throughout the DevOps
  pipeline, from code commit to production deployment. Emphasizes automated security
  validation, threat modeling, and incident response within CI/CD workflows.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Multi-agent security coordination via blackboard pattern
  - **Glossary**: DevOps terminology, security concepts, pipeline automation
  - **Related Topics**: AI/ML security, compliance automation, formal methods

  ## Interactive Components

  - Real-time security pipeline dashboard
  - Threat model visualization
  - Security control orchestration
  - Vulnerability correlation matrix
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "devops-security-pipeline",
    title: "DevOps Security Pipeline Integration",
    description:
      "Master security integration throughout the DevOps lifecycle. Learn to automate security controls, coordinate multi-agent security validation, and maintain security posture across development and operations.",
    category: :security,
    difficulty: :advanced,
    estimated_duration: 75,
    lab_type: "blackboard",
    interconnections: %{
      labs: [
        "security-pipeline-orchestration",
        "multi-agent-vulnerability-scanning",
        "compliance-automation-lab",
        "incident-response-coordination",
        "container-security-analysis",
        "infrastructure-security-validation"
      ],
      glossary: [
        "ci-cd-pipeline",
        "security-automation",
        "vulnerability-scanning",
        "container-security",
        "infrastructure-as-code",
        "compliance-automation",
        "incident-response",
        "threat-modeling"
      ],
      related_topics: [
        "ai-ml-security-defense",
        "compliance-automation-framework",
        "formal-methods-software-security"
      ],
      prerequisites: [
        "basic-devops-fundamentals",
        "security-principles"
      ]
    },
    content_sections: [
      "ci_cd_security_integration",
      "container_security_scanning",
      "infrastructure_security",
      "secret_management",
      "compliance_automation",
      "incident_response_integration"
    ],
    learning_objectives: [
      "Design secure CI/CD pipelines with automated controls",
      "Implement container security scanning and validation",
      "Secure infrastructure as code with policy automation",
      "Master secret management and credential rotation",
      "Automate compliance validation and reporting",
      "Coordinate incident response within DevOps workflows"
    ],
    evidence_types: [
      "pipeline_security_configuration",
      "vulnerability_assessment",
      "compliance_validation",
      "incident_coordination",
      "security_automation",
      "threat_model_analysis"
    ],
    success_criteria: %{
      "security_control_coverage" => 90.0,
      "vulnerability_detection_rate" => 95.0,
      "compliance_automation_score" => 85.0,
      "incident_response_time" => 300.0,
      "secret_management_security" => 95.0,
      "pipeline_security_score" => 88.0
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      "ci_cd_security_integration" => %{
        "title" => "CI/CD Security Integration Framework",
        "content" => """
        ## The SECURE Framework: Scan, Evaluate, Configure, Understand, Remediate, Evolve

        Security integration in CI/CD pipelines requires systematic approach to embed
        security controls at every stage of the development lifecycle. The SECURE
        framework provides structured methodology for comprehensive security automation.

        ### Scan: Automated Security Scanning Pipeline

        **Static Code Analysis:**
        - SAST tools integration (SonarQube, CodeQL, Semgrep)
        - Security rule customization and tuning
        - False positive management strategies
        - Progressive scan depth by branch importance

        **Dynamic Security Testing:**
        - DAST integration for running applications
        - API security testing automation
        - Penetration testing orchestration
        - Load testing with security validation

        **Dependency Vulnerability Scanning:**
        - Software Composition Analysis (SCA)
        - License compliance verification
        - Vulnerability database synchronization
        - Automated dependency update workflows

        ### Evaluate: Risk Assessment and Prioritization

        **Vulnerability Scoring Systems:**
        - CVSS scoring integration
        - Business impact weighting
        - Exploitability assessment
        - Environmental score adjustment

        **Risk Correlation Analysis:**
        - Cross-scan vulnerability correlation
        - Attack vector chain analysis
        - Business context integration
        - Threat intelligence enrichment

        ### Configure: Security Policy as Code

        **Policy Definition:**
        - Security policy templates
        - Environment-specific configurations
        - Compliance requirement mapping
        - Exception handling procedures

        **Automated Enforcement:**
        - Policy violation detection
        - Automatic remediation triggers
        - Manual override workflows
        - Audit trail maintenance
        """,
        "duration_minutes" => 15,
        "key_concepts" => [
          "SAST/DAST integration",
          "Dependency vulnerability scanning",
          "Risk assessment automation",
          "Security policy as code",
          "Vulnerability correlation",
          "Compliance automation"
        ]
      },
      "container_security_scanning" => %{
        "title" => "Container Security and Registry Validation",
        "content" => """
        ## Container-Native Security Controls

        Container security requires specialized tooling and methodologies that account
        for image layers, runtime behavior, and orchestration platform integration.
        Security validation must occur at build time, registry storage, and runtime.

        ### Image Security Scanning

        **Layer-by-Layer Analysis:**
        - Base image vulnerability assessment
        - Package vulnerability scanning per layer
        - Configuration drift detection
        - Malware signature scanning

        **Registry Security Controls:**
        - Image signing and verification
        - Registry access control policies
        - Vulnerability database integration
        - Automated quarantine procedures

        ### Runtime Security Monitoring

        **Behavioral Analysis:**
        - Process execution monitoring
        - Network traffic analysis
        - File system change detection
        - Privilege escalation alerts

        **Kubernetes Security Integration:**
        - Pod Security Standards enforcement
        - Network policy validation
        - RBAC configuration analysis
        - Admission controller integration

        ### Container Build Security

        **Secure Dockerfile Practices:**
        - Multi-stage build optimization
        - Minimal base image selection
        - Non-root user enforcement
        - Secret management in builds

        **Build Environment Security:**
        - Build node isolation
        - Credential management
        - Build artifact signing
        - Supply chain verification
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Container image scanning",
          "Registry security controls",
          "Runtime behavior monitoring",
          "Kubernetes security",
          "Secure build practices",
          "Supply chain security"
        ]
      },
      "infrastructure_security" => %{
        "title" => "Infrastructure as Code Security",
        "content" => """
        ## Security-First Infrastructure Automation

        Infrastructure as Code (IaC) enables consistent, repeatable infrastructure
        deployment while providing opportunities for automated security validation
        and compliance enforcement throughout the infrastructure lifecycle.

        ### IaC Security Scanning

        **Template Security Analysis:**
        - Terraform/CloudFormation security rules
        - Misconfiguration detection
        - Resource exposure analysis
        - Compliance policy validation

        **Security Best Practices:**
        - Least privilege principle enforcement
        - Network segmentation validation
        - Encryption in transit and at rest
        - Logging and monitoring configuration

        ### Cloud Security Posture Management

        **Resource Configuration Monitoring:**
        - Security group rule analysis
        - IAM permission auditing
        - Storage bucket exposure detection
        - Database security configuration

        **Compliance Frameworks:**
        - CIS Benchmark compliance
        - SOC 2 control validation
        - GDPR privacy requirement checks
        - Industry-specific standards

        ### Infrastructure Drift Detection

        **Configuration Monitoring:**
        - Runtime vs. desired state comparison
        - Unauthorized change detection
        - Rollback automation procedures
        - Change approval workflows

        **Automated Remediation:**
        - Policy violation correction
        - Security patch deployment
        - Configuration drift resolution
        - Incident escalation procedures
        """,
        "duration_minutes" => 13,
        "key_concepts" => [
          "IaC security scanning",
          "Cloud security posture",
          "Compliance automation",
          "Configuration drift detection",
          "Automated remediation",
          "Security policy enforcement"
        ]
      },
      "secret_management" => %{
        "title" => "Advanced Secret Management and Rotation",
        "content" => """
        ## Zero-Trust Secret Management

        Secret management in DevOps requires sophisticated approaches that ensure
        credentials never appear in code, logs, or artifacts while maintaining
        operational efficiency and security throughout the application lifecycle.

        ### Secret Lifecycle Management

        **Secret Generation and Storage:**
        - Automated secret generation
        - Hardware Security Module (HSM) integration
        - Secret versioning and history
        - Multi-region secret replication

        **Access Control and Authorization:**
        - Role-based access control (RBAC)
        - Just-in-time access provisioning
        - Attribute-based access control (ABAC)
        - Audit logging for all secret access

        ### Rotation and Renewal Automation

        **Automated Rotation Strategies:**
        - Time-based rotation schedules
        - Usage-based rotation triggers
        - Security event-driven rotation
        - Cross-service coordination

        **Zero-Downtime Rotation:**
        - Multi-version secret support
        - Graceful secret transition
        - Rollback procedures
        - Health check integration

        ### Integration Patterns

        **Application Integration:**
        - SDK and library integration
        - Environment variable injection
        - Volume mount strategies
        - Init container patterns

        **CI/CD Pipeline Integration:**
        - Build-time secret injection
        - Test environment isolation
        - Production deployment coordination
        - Secret scanning in code repositories
        """,
        "duration_minutes" => 10,
        "key_concepts" => [
          "Secret lifecycle management",
          "Automated rotation",
          "Zero-trust architecture",
          "HSM integration",
          "Access control patterns",
          "CI/CD secret integration"
        ]
      },
      "compliance_automation" => %{
        "title" => "Automated Compliance and Governance",
        "content" => """
        ## Continuous Compliance Validation

        Automated compliance ensures consistent adherence to regulatory requirements
        and organizational policies through systematic validation, reporting, and
        remediation workflows integrated into the DevOps pipeline.

        ### Compliance Framework Integration

        **Regulatory Standards:**
        - SOX compliance for financial controls
        - HIPAA requirements for healthcare data
        - PCI DSS for payment processing
        - GDPR for privacy protection

        **Industry Frameworks:**
        - NIST Cybersecurity Framework
        - ISO 27001/27002 controls
        - CIS Controls implementation
        - OWASP security standards

        ### Policy as Code Implementation

        **Policy Definition Languages:**
        - Open Policy Agent (OPA) Rego policies
        - HashiCorp Sentinel policy language
        - Cloud-native policy engines
        - Custom policy validation

        **Automated Validation:**
        - Pre-deployment compliance checks
        - Runtime compliance monitoring
        - Configuration drift detection
        - Violation alerting and escalation

        ### Audit and Reporting Automation

        **Evidence Collection:**
        - Automated artifact collection
        - Configuration snapshot capture
        - Log aggregation and analysis
        - Control effectiveness metrics

        **Report Generation:**
        - Compliance dashboard automation
        - Regulatory report formatting
        - Executive summary generation
        - Trend analysis and insights
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Regulatory compliance automation",
          "Policy as code",
          "Continuous validation",
          "Evidence collection",
          "Automated reporting",
          "Control effectiveness"
        ]
      },
      "incident_response_integration" => %{
        "title" => "DevOps-Integrated Incident Response",
        "content" => """
        ## Security Incident Response in DevOps Context

        Incident response integration within DevOps workflows enables rapid detection,
        containment, and recovery from security incidents while maintaining operational
        continuity and learning from security events.

        ### Detection and Alerting Integration

        **Multi-Source Alert Correlation:**
        - SIEM integration with pipeline events
        - Application performance monitoring
        - Infrastructure monitoring correlation
        - Threat intelligence feed integration

        **Automated Triage:**
        - Alert severity classification
        - False positive filtering
        - Escalation pathway automation
        - Context enrichment

        ### Automated Response Procedures

        **Containment Automation:**
        - Automated service isolation
        - Traffic redirection procedures
        - Account lockout automation
        - System quarantine protocols

        **Recovery Workflows:**
        - Automated rollback procedures
        - Clean environment provisioning
        - Data recovery validation
        - Service restoration testing

        ### Post-Incident Learning

        **Automated Analysis:**
        - Timeline reconstruction
        - Root cause analysis assistance
        - Impact assessment calculation
        - Lessons learned extraction

        **Process Improvement:**
        - Detection rule refinement
        - Response procedure updates
        - Training material generation
        - Preventive control enhancement
        """,
        "duration_minutes" => 8,
        "key_concepts" => [
          "Alert correlation",
          "Automated triage",
          "Containment procedures",
          "Recovery automation",
          "Post-incident analysis",
          "Continuous improvement"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        "id" => "secure_pipeline_design",
        "title" => "Secure CI/CD Pipeline Architecture",
        "description" =>
          "Design and implement comprehensive security controls in a CI/CD pipeline",
        "type" => "architecture_design",
        "estimated_duration" => 25,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Apply SECURE framework systematically",
          "Integrate multiple security scanning tools",
          "Design policy enforcement mechanisms",
          "Implement automated remediation"
        ],
        "setup" => %{
          "environment" => "multi_agent_blackboard",
          "tools" => ["gitlab-ci", "jenkins", "github-actions"],
          "security_tools" => ["sonarqube", "snyk", "trivy", "opa"],
          "infrastructure" => "kubernetes_cluster"
        },
        "tasks" => [
          "Design secure pipeline architecture",
          "Configure security scanning integration",
          "Implement policy as code validation",
          "Create automated remediation workflows",
          "Test security control effectiveness"
        ],
        "success_criteria" => %{
          "security_coverage" => 90.0,
          "false_positive_rate" => 10.0,
          "remediation_automation" => 85.0,
          "compliance_validation" => 95.0
        }
      },
      %{
        "id" => "container_security_orchestration",
        "title" => "Multi-Agent Container Security Coordination",
        "description" =>
          "Coordinate multiple security agents for comprehensive container validation",
        "type" => "multi_agent_coordination",
        "estimated_duration" => 30,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Orchestrate multiple security scanning agents",
          "Correlate vulnerability findings",
          "Implement automated quarantine procedures",
          "Coordinate incident response actions"
        ],
        "setup" => %{
          "blackboard_environment" => "container_security_lab",
          "agents" => [
            "vulnerability_scanner_agent",
            "malware_detection_agent",
            "policy_enforcement_agent",
            "incident_response_agent"
          ],
          "container_registry" => "harbor_with_security_scanning",
          "kubernetes_cluster" => "security_hardened"
        },
        "tasks" => [
          "Configure multi-agent security coordination",
          "Implement vulnerability correlation logic",
          "Create automated quarantine workflows",
          "Test incident response coordination",
          "Validate security policy enforcement"
        ],
        "success_criteria" => %{
          "agent_coordination_efficiency" => 85.0,
          "vulnerability_correlation_accuracy" => 90.0,
          "quarantine_response_time" => 30.0,
          "incident_coordination_score" => 88.0
        }
      },
      %{
        "id" => "iac_security_validation",
        "title" => "Infrastructure as Code Security Automation",
        "description" => "Implement comprehensive security validation for IaC templates",
        "type" => "policy_automation",
        "estimated_duration" => 20,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Create security policies for IaC templates",
          "Implement automated validation workflows",
          "Design compliance checking mechanisms",
          "Configure drift detection systems"
        ],
        "setup" => %{
          "iac_tools" => ["terraform", "cloudformation", "pulumi"],
          "policy_engines" => ["opa", "sentinel", "checkov"],
          "cloud_platforms" => ["aws", "azure", "gcp"],
          "compliance_frameworks" => ["cis", "nist", "sox"]
        },
        "tasks" => [
          "Define security policies for cloud resources",
          "Implement pre-deployment validation",
          "Configure runtime compliance monitoring",
          "Create automated remediation procedures",
          "Test drift detection and alerting"
        ],
        "success_criteria" => %{
          "policy_coverage" => 95.0,
          "validation_accuracy" => 92.0,
          "drift_detection_sensitivity" => 88.0,
          "remediation_success_rate" => 85.0
        }
      },
      %{
        "id" => "incident_response_automation",
        "title" => "Automated Security Incident Response",
        "description" =>
          "Build automated incident response workflows integrated with DevOps pipelines",
        "type" => "workflow_automation",
        "estimated_duration" => 35,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Design incident detection workflows",
          "Implement automated containment procedures",
          "Create recovery automation",
          "Build post-incident analysis systems"
        ],
        "setup" => %{
          "siem_platform" => "splunk_enterprise_security",
          "orchestration" => "phantom_soar",
          "monitoring" => ["prometheus", "grafana", "elk_stack"],
          "communication" => ["slack", "pagerduty", "teams"]
        },
        "tasks" => [
          "Configure multi-source alert correlation",
          "Implement automated triage workflows",
          "Create containment automation procedures",
          "Build recovery and rollback systems",
          "Test end-to-end incident response"
        ],
        "success_criteria" => %{
          "detection_accuracy" => 90.0,
          "false_positive_rate" => 15.0,
          "containment_response_time" => 60.0,
          "recovery_success_rate" => 95.0,
          "automation_coverage" => 80.0
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      "security_pipeline_dashboard" => %{
        "type" => "live_view_component",
        "component" => "SecurityPipelineDashboard",
        "description" => "Real-time security pipeline status and metrics",
        "features" => [
          "Pipeline security stage visualization",
          "Vulnerability trend analysis",
          "Policy violation alerts",
          "Compliance status indicators"
        ],
        "integration" => %{
          "pubsub_topic" => "devops_security:pipeline_metrics",
          "update_frequency" => "real_time",
          "alerting" => "integrated"
        }
      },
      "threat_model_visualizer" => %{
        "type" => "alpine_js_component",
        "component" => "ThreatModelVisualizer",
        "description" => "Interactive threat model creation and analysis",
        "features" => [
          "Attack vector pathway mapping",
          "Risk scoring visualization",
          "Mitigation control placement",
          "Threat landscape overview"
        ],
        "integration" => %{
          "d3_js" => true,
          "data_persistence" => "session_storage",
          "export_formats" => ["svg", "png", "json"]
        }
      },
      "multi_agent_coordinator" => %{
        "type" => "blackboard_component",
        "component" => "MultiAgentSecurityCoordinator",
        "description" => "Coordinate multiple security agents via blackboard pattern",
        "features" => [
          "Agent task distribution",
          "Result correlation matrix",
          "Conflict resolution workflows",
          "Performance monitoring"
        ],
        "integration" => %{
          "blackboard_pattern" => true,
          "agent_communication" => "pubsub",
          "load_balancing" => "intelligent"
        }
      },
      "compliance_automation_console" => %{
        "type" => "hybrid_component",
        "component" => "ComplianceAutomationConsole",
        "description" => "Policy as code management and validation interface",
        "features" => [
          "Policy editor with syntax highlighting",
          "Validation result visualization",
          "Compliance report generation",
          "Exception management workflow"
        ],
        "integration" => %{
          "backend_api" => "/api/v1/academy/compliance_validation",
          "policy_languages" => ["rego", "sentinel", "yaml"],
          "version_control" => "git_integration"
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        "id" => "secure_framework_implementation",
        "title" => "SECURE Framework Implementation Assessment",
        "description" => "Practical evaluation of security pipeline integration skills",
        "type" => "hands_on_lab",
        "duration_minutes" => 60,
        "weight" => 30.0,
        "sections" => [
          %{
            "title" => "Pipeline Security Design",
            "tasks" => 6,
            "points" => 40,
            "format" => "architecture_implementation"
          },
          %{
            "title" => "Policy Automation Configuration",
            "tasks" => 4,
            "points" => 30,
            "format" => "configuration_validation"
          },
          %{
            "title" => "Incident Response Integration",
            "tasks" => 3,
            "points" => 30,
            "format" => "workflow_demonstration"
          }
        ],
        "passing_score" => 80.0
      },
      %{
        "id" => "multi_agent_coordination_mastery",
        "title" => "Multi-Agent Security Coordination Mastery",
        "description" => "Assessment of blackboard-based security coordination",
        "type" => "simulation_based",
        "duration_minutes" => 45,
        "weight" => 25.0,
        "scenario" => "container_security_incident",
        "evaluation_criteria" => %{
          "agent_coordination_efficiency" => 25,
          "task_distribution_optimization" => 20,
          "conflict_resolution_effectiveness" => 25,
          "overall_security_outcome" => 30
        },
        "passing_score" => 75.0
      },
      %{
        "id" => "compliance_automation_competency",
        "title" => "Compliance Automation Competency Evaluation",
        "description" => "Policy as code and automated compliance validation",
        "type" => "project_based",
        "duration_minutes" => 50,
        "weight" => 25.0,
        "deliverables" => [
          "Security policy templates for major cloud platforms",
          "Automated validation workflow implementation",
          "Compliance reporting dashboard",
          "Exception handling procedure documentation"
        ],
        "rubric" => %{
          "policy_comprehensiveness" => 25,
          "automation_effectiveness" => 30,
          "reporting_quality" => 20,
          "exception_handling" => 25
        },
        "passing_score" => 80.0
      },
      %{
        "id" => "integrated_security_capstone",
        "title" => "Integrated DevOps Security Capstone",
        "description" => "Comprehensive security integration demonstration",
        "type" => "capstone_project",
        "duration_minutes" => 90,
        "weight" => 20.0,
        "scope" => "end_to_end_secure_pipeline",
        "requirements" => [
          "Complete CI/CD security integration",
          "Multi-layer security validation",
          "Incident response automation",
          "Compliance reporting system"
        ],
        "evaluation_criteria" => %{
          "technical_implementation" => 35,
          "security_control_effectiveness" => 30,
          "automation_sophistication" => 20,
          "documentation_quality" => 15
        },
        "passing_score" => 85.0
      }
    ]
  end
end
