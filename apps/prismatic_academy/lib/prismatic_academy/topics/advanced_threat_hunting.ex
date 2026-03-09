defmodule PrismaticAcademy.Topics.AdvancedThreatHunting do
  @moduledoc """
  Advanced Threat Hunting - Proactive Security through Intelligence-Led Defense

  Master proactive threat hunting techniques using OSINT, behavioral analysis,
  and advanced correlation methods to identify sophisticated threats before they
  cause damage to your organization.

  This advanced topic integrates multiple intelligence disciplines to create
  a comprehensive threat hunting methodology that goes beyond signature-based
  detection to identify novel attacks and persistent threats.

  ## Advanced Learning Objectives

  - **Hypothesis-Driven Hunting**: Develop and test threat hypotheses using structured methodologies
  - **Behavioral Analytics**: Master user and entity behavioral analysis for anomaly detection
  - **Threat Intelligence Integration**: Combine OSINT with internal telemetry for enhanced detection
  - **Advanced Correlation**: Use temporal, spatial, and behavioral correlation across data sources
  - **Threat Actor Profiling**: Build comprehensive threat actor profiles and TTPs
  - **Hunt Platform Mastery**: Expert-level use of SIEM, EDR, and custom hunting tools
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "advanced-threat-hunting",
    title: "Advanced Threat Hunting",
    description:
      "Master proactive threat hunting through intelligence-led defense, behavioral analytics, and advanced correlation techniques. Learn to identify sophisticated threats using hypothesis-driven methodologies.",
    category: :security,
    difficulty: :advanced,
    estimated_duration: 90,
    lab_type: "blackboard",
    interconnections: %{
      labs: [
        "threat-hypothesis-workshop",
        "behavioral-analytics-lab",
        "threat-intel-fusion-center",
        "advanced-correlation-engine",
        "threat-actor-profiling-lab",
        "hunt-automation-framework"
      ],
      glossary: [
        "threat-hunting",
        "behavioral-analytics",
        "threat-intelligence",
        "iocs-indicators",
        "ttps-tactics",
        "hypothesis-driven-hunting",
        "anomaly-detection",
        "threat-actor-profiling"
      ],
      related_topics: [
        "social-media-osint",
        "security-assessment-partial-data",
        "api-security-analysis"
      ],
      prerequisites: [
        "basic-security-monitoring",
        "intro-threat-intelligence",
        "osint-signal-synthesis"
      ],
      dd_cases: [
        "apt-threat-assessment",
        "insider-threat-investigation",
        "nation-state-attribution-case",
        "advanced-persistent-threat-hunting"
      ],
      dd_investigation_types: [
        :threat_assessment,
        :security_audit,
        :incident_investigation,
        :attribution_analysis
      ]
    },
    content_sections: [
      "hunting_methodology",
      "hypothesis_development",
      "behavioral_analytics",
      "threat_intel_integration",
      "advanced_correlation",
      "threat_actor_profiling",
      "automation_frameworks",
      "case_studies"
    ],
    learning_objectives: [
      "Develop structured hypothesis-driven hunting methodologies",
      "Master behavioral analytics for user and entity anomaly detection",
      "Integrate threat intelligence with internal telemetry effectively",
      "Apply advanced correlation techniques across multiple data sources",
      "Build comprehensive threat actor profiles and TTPs mapping",
      "Design and implement automated hunting workflows",
      "Conduct attribution analysis using OSINT and technical indicators",
      "Present hunting findings with actionable intelligence for defenders"
    ],
    evidence_types: [
      "hunting_hypothesis",
      "behavioral_baseline",
      "threat_intel_correlation",
      "anomaly_analysis",
      "actor_attribution",
      "automation_workflow"
    ],
    success_criteria: %{
      hypotheses_developed: 3,
      behavioral_baselines_established: true,
      threat_intel_sources_integrated: 5,
      correlation_rules_created: 4,
      threat_actors_profiled: 2,
      automation_workflows_built: 1
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      hunting_methodology: %{
        title: "Intelligence-Led Threat Hunting Methodology",
        content: """
        ## The HUNTER Framework for Systematic Threat Detection

        ### **H**ypothesis Development
        - Structured threat hypothesis creation using intelligence indicators
        - MITRE ATT&CK framework integration for TTPs mapping
        - Threat landscape analysis and emerging threat assessment

        ### **U**nified Data Collection
        - Multi-source telemetry aggregation (endpoints, network, cloud)
        - Threat intelligence feeds integration and normalization
        - External intelligence correlation with internal observations

        ### **N**ormalization and Enrichment
        - Data standardization across diverse security tools and platforms
        - Contextual enrichment using threat intelligence and organizational data
        - Temporal alignment and event correlation preparation

        ### **T**emporal Analysis
        - Timeline construction and temporal pattern identification
        - Persistence mechanism detection across time windows
        - Campaign activity correlation using time-based clustering

        ### **E**vidence Synthesis
        - Multi-source evidence correlation and validation
        - Confidence assessment using structured analytical techniques
        - False positive elimination through systematic verification

        ### **R**eporting and Action
        - Actionable intelligence production for security operations
        - Threat briefing creation with technical and strategic insights
        - Mitigation recommendation development and implementation

        ## Hunting Maturity Levels

        | Level | Focus | Techniques | Tools |
        |-------|-------|------------|-------|
        | **Level 1** | Reactive IOC hunting | Signature matching, hash lookups | SIEM rules, IOC databases |
        | **Level 2** | Proactive indicator hunting | Pattern recognition, anomaly detection | Advanced SIEM, basic analytics |
        | **Level 3** | Behavioral analysis | UBA, UEBA, machine learning | Specialized analytics platforms |
        | **Level 4** | Intelligence-driven hunting | Hypothesis testing, threat modeling | Custom tools, threat intel platforms |
        | **Level 5** | Predictive threat hunting | AI/ML prediction, campaign forecasting | Advanced ML platforms, custom AI |

        ## Hypothesis Development Framework

        **Threat-Informed Hypothesis Structure**:
        ```
        Given [threat landscape observation],
        If [adversary capability] + [attack opportunity] + [target value],
        Then [expected evidence] should appear in [data sources]
        Within [timeframe] showing [behavioral patterns]
        ```

        **Example Hypothesis**:
        ```
        Given increasing APT activity targeting healthcare organizations,
        If nation-state actors + vulnerable VPN infrastructure + COVID research value,
        Then lateral movement artifacts should appear in network logs
        Within 7-14 days showing credential harvesting and data exfiltration patterns
        ```
        """,
        interactive_components: [
          "hunter_framework_wizard",
          "hypothesis_builder_tool"
        ]
      },
      behavioral_analytics: %{
        title: "Advanced Behavioral Analytics",
        content: """
        ## User and Entity Behavior Analytics (UEBA)

        ### Baseline Establishment Methodology

        **Normal Behavior Profiling**:
        - Statistical modeling of user access patterns and timing
        - Entity relationship mapping and communication patterns
        - Resource utilization baselines and variation thresholds
        - Geographic and logical access pattern establishment

        **Temporal Behavior Analysis**:
        - Daily, weekly, and seasonal activity pattern recognition
        - Shift pattern analysis for workforce behavior understanding
        - Anomalous timing detection for after-hours activity
        - Time-zone correlation for geographic movement detection

        **Peer Group Analysis**:
        - Role-based behavior clustering and comparative analysis
        - Departmental access pattern analysis and deviation detection
        - Privilege escalation detection through peer comparison
        - Social network analysis within organizational context

        ### Anomaly Detection Techniques

        **Statistical Anomaly Detection**:
        - Standard deviation analysis for quantitative behavior metrics
        - Interquartile range analysis for activity volume assessment
        - Z-score calculation for outlier identification
        - Time-series analysis for trend deviation detection

        **Machine Learning Approaches**:
        - Unsupervised clustering for behavior group identification
        - Isolation forests for multidimensional anomaly detection
        - Autoencoder networks for complex behavior pattern analysis
        - Ensemble methods for robust anomaly scoring

        **Threat-Specific Behavioral Indicators**:

        ### Insider Threat Indicators
        - **Data Access Anomalies**: Unusual file access patterns, bulk downloads
        - **Time-Based Anomalies**: After-hours access, weekend activity spikes
        - **Geographic Anomalies**: Multiple simultaneous locations, impossible travel
        - **Privilege Anomalies**: Unusual administrative activity, permission escalations

        ### Compromised Account Indicators
        - **Authentication Anomalies**: Multiple failed logins, unusual success patterns
        - **Session Anomalies**: Abnormal session duration, concurrent sessions
        - **Application Usage Anomalies**: New application access, unusual workflows
        - **Network Behavior Anomalies**: New destination connections, protocol deviations

        ### Advanced Persistent Threat Indicators
        - **Reconnaissance Patterns**: Systematic network scanning, service enumeration
        - **Lateral Movement Patterns**: Progressive privilege escalation, credential reuse
        - **Persistence Patterns**: Scheduled task creation, service installation
        - **Exfiltration Patterns**: Large data transfers, encrypted communications

        ## Behavioral Correlation Matrix

        | Behavior Type | Normal Range | Suspicious Threshold | Critical Threshold |
        |---------------|--------------|---------------------|-------------------|
        | Login Frequency | Mean ± 2σ | Mean ± 3σ | Mean ± 4σ |
        | Data Access Volume | Baseline ± 25% | Baseline + 50% | Baseline + 100% |
        | Geographic Variance | Home + Office | +1 New Location | +2+ New Locations |
        | After-Hours Activity | <5% total time | 10-20% total time | >20% total time |
        | Failed Authentication | <1% attempts | 2-5% attempts | >5% attempts |

        ### Behavioral Analytics Implementation

        **Data Requirements**:
        - Authentication logs (successful and failed attempts)
        - File access logs with timestamps and user context
        - Network connection logs with source and destination details
        - Application usage logs with session and transaction data
        - Privilege escalation events and administrative actions

        **Analysis Workflows**:
        1. **Baseline Establishment** (30-90 days historical data)
        2. **Pattern Recognition** (statistical and ML model training)
        3. **Real-time Scoring** (continuous anomaly assessment)
        4. **Alert Prioritization** (risk scoring and context enrichment)
        5. **Investigation Workflow** (automated evidence collection)
        """,
        interactive_components: [
          "behavior_profiling_dashboard",
          "anomaly_detection_simulator",
          "baseline_establishment_tool"
        ]
      },
      threat_intel_integration: %{
        title: "Threat Intelligence Integration and Fusion",
        content: """
        ## Multi-Source Intelligence Fusion Architecture

        ### Intelligence Source Categories

        **Strategic Intelligence**:
        - Nation-state activity reports and campaign analysis
        - Industry threat landscape assessments and trend analysis
        - Geopolitical context and regulatory environment impact
        - Long-term threat evolution and capability development

        **Tactical Intelligence**:
        - Campaign-specific TTPs and operational details
        - Malware family analysis and capability assessments
        - Infrastructure analysis and command-and-control patterns
        - Attack timeline reconstruction and attribution indicators

        **Technical Intelligence**:
        - Indicators of Compromise (IOCs) with confidence ratings
        - YARA rules and behavioral detection signatures
        - Network signatures and protocol-specific indicators
        - Endpoint artifacts and forensic evidence patterns

        **Operational Intelligence**:
        - Real-time threat activity feeds and alerts
        - Incident response lessons learned and mitigation effectiveness
        - Security control effectiveness and gap analysis
        - Threat hunting outcomes and detection validation

        ### Intelligence Processing Pipeline

        **Collection and Normalization**:
        ```python
        # Intelligence normalization framework
        intelligence_sources = {
            'commercial_feeds': ['CrowdStrike', 'FireEye', 'Recorded Future'],
            'open_source': ['MISP', 'OTX', 'VirusTotal'],
            'government': ['CISA', 'NCSC', 'industry_isacs'],
            'internal': ['incident_reports', 'hunting_findings', 'detection_telemetry']
        }

        def normalize_intelligence(raw_intelligence, source_type):
            return {
                'timestamp': normalize_timestamp(raw_intelligence.timestamp),
                'confidence': map_confidence_scale(raw_intelligence.confidence),
                'tlp_marking': standardize_tlp(raw_intelligence.sharing),
                'iocs': extract_and_validate_iocs(raw_intelligence.indicators),
                'ttps': map_to_mitre_attack(raw_intelligence.techniques),
                'context': enrich_with_organizational_context(raw_intelligence)
            }
        ```

        **Correlation and Enrichment**:
        - Temporal correlation across multiple intelligence sources
        - Geographic correlation using infrastructure analysis
        - Technical correlation through shared IOCs and TTPs
        - Contextual correlation using organizational threat model

        **Confidence Assessment Framework**:

        | Confidence Level | Criteria | Hunting Application |
        |-----------------|----------|-------------------|
        | **High (8-10)** | Multiple independent sources, recent validation | Active hunting, immediate detection rules |
        | **Medium (5-7)** | Limited sources, partial validation | Monitoring enhancement, manual investigation |
        | **Low (2-4)** | Single source, unvalidated | Background monitoring, research correlation |
        | **Unconfirmed (1)** | Rumor or speculation | Research only, no operational use |

        ### Advanced Correlation Techniques

        **Diamond Model Integration**:
        ```
        Adversary ←→ Capability
           ↑           ↓
        Victim ←→ Infrastructure
        ```
        - Map threat intelligence to Diamond Model components
        - Identify intelligence gaps through systematic analysis
        - Predict adversary behavior using capability-infrastructure correlation
        - Prioritize hunting activities using victim-adversary overlap analysis

        **Kill Chain Mapping**:
        - Map intelligence indicators to Cyber Kill Chain phases
        - Identify detection opportunities at each phase
        - Prioritize hunting based on organizational defensive capabilities
        - Develop phase-specific hunting hypotheses and techniques

        **MITRE ATT&CK Integration**:
        - Map TTPs to MITRE ATT&CK framework techniques
        - Identify technique coverage gaps in detection capabilities
        - Prioritize hunting based on adversary technique preferences
        - Develop technique-specific detection and hunting methodologies

        ## Intelligence-Driven Hunting Workflow

        ### Phase 1: Intelligence Preparation
        ```yaml
        intelligence_preparation:
          threat_landscape_analysis:
            - industry_specific_threats
            - geographic_threat_context
            - organizational_risk_factors
          intelligence_gap_analysis:
            - missing_technical_indicators
            - insufficient_tactical_context
            - limited_strategic_understanding
          hunting_priority_matrix:
            - threat_likelihood_assessment
            - organizational_impact_analysis
            - detection_capability_gaps
        ```

        ### Phase 2: Hypothesis Development
        - Transform threat intelligence into testable hunting hypotheses
        - Map hypotheses to available data sources and detection capabilities
        - Prioritize hypotheses based on threat likelihood and organizational impact
        - Develop success criteria and evidence collection requirements

        ### Phase 3: Data Correlation
        - Correlate external threat intelligence with internal telemetry
        - Identify temporal patterns and infrastructure overlap
        - Map adversary TTPs to observable endpoint and network behaviors
        - Enrich findings with contextual organizational and geographic data

        ### Phase 4: Evidence Synthesis
        - Synthesize multi-source evidence using structured analytical techniques
        - Apply confidence assessment frameworks to hunting findings
        - Document intelligence gaps and collection requirements
        - Produce actionable intelligence for security operations teams
        """,
        interactive_components: [
          "intelligence_fusion_center",
          "correlation_engine_interface",
          "confidence_assessment_calculator"
        ]
      },
      threat_actor_profiling: %{
        title: "Advanced Threat Actor Profiling and Attribution",
        content: """
        ## Comprehensive Threat Actor Analysis Framework

        ### Multi-Dimensional Profiling Methodology

        **Technical Profiling**:
        - Malware preferences and development capabilities assessment
        - Infrastructure patterns and operational security analysis
        - Tool usage patterns and custom capability development
        - Code reuse analysis and development practice indicators

        **Behavioral Profiling**:
        - Target selection patterns and victimology analysis
        - Operational timing and campaign duration patterns
        - Communication patterns and public messaging analysis
        - Operational security practices and mistake patterns

        **Strategic Profiling**:
        - Motivation analysis and strategic objective assessment
        - Resource capability estimation and funding source indicators
        - Geopolitical context and state relationship analysis
        - Long-term strategic goal alignment and capability development

        **Tactical Profiling**:
        - Attack vector preferences and exploitation technique patterns
        - Persistence mechanism preferences and stealth technique usage
        - Data exfiltration methods and communication protocol preferences
        - Response to defense measures and adaptation capability assessment

        ### Attribution Confidence Framework

        **Technical Attribution Indicators**:
        | Indicator Type | Confidence Weight | Examples |
        |----------------|------------------|----------|
        | **Unique Malware Family** | High (7-9) | Custom backdoors, unique cryptographic implementations |
        | **Infrastructure Overlap** | Medium-High (6-8) | Shared C2 infrastructure, similar domain registration patterns |
        | **Code Reuse** | Medium (5-7) | Shared code libraries, identical function implementations |
        | **TTP Patterns** | Medium (4-6) | Consistent attack sequences, preferred exploitation methods |
        | **Timing Correlations** | Low-Medium (3-5) | Operational schedules, campaign timing patterns |

        **Behavioral Attribution Indicators**:
        - Language analysis in communications and malware strings
        - Cultural references and symbolic usage patterns
        - Time-zone analysis and operational schedule correlation
        - Target selection patterns and geopolitical alignment

        **OSINT Attribution Techniques**:
        - Social media analysis and developer profile correlation
        - Forum activity analysis and technical interest patterns
        - Public research and publication correlation
        - Academic and professional background analysis

        ### Advanced Attribution Methodologies

        **Clustering and Link Analysis**:
        ```python
        # Threat actor clustering framework
        class ThreatActorCluster:
            def __init__(self):
                self.technical_features = []
                self.behavioral_features = []
                self.temporal_features = []
                self.infrastructure_features = []

            def calculate_similarity(self, other_cluster):
                technical_similarity = cosine_similarity(
                    self.technical_features, other_cluster.technical_features)
                behavioral_similarity = jaccard_similarity(
                    self.behavioral_features, other_cluster.behavioral_features)
                temporal_correlation = temporal_overlap_analysis(
                    self.temporal_features, other_cluster.temporal_features)

                return weighted_similarity_score([
                    (technical_similarity, 0.4),
                    (behavioral_similarity, 0.3),
                    (temporal_correlation, 0.3)
                ])
        ```

        **Multi-Source Intelligence Fusion**:
        - Technical forensics evidence synthesis
        - Human intelligence and insider information correlation
        - Signals intelligence and communication pattern analysis
        - Open source intelligence and public information correlation

        **Confidence Assessment and Uncertainty Management**:
        - Bayesian probability updating with new evidence
        - Alternative hypothesis consideration and testing
        - Confidence interval calculation for attribution claims
        - Intelligence gap identification and collection prioritization

        ### Threat Actor Taxonomy and Classification

        **State-Sponsored Groups**:
        - Resource capability assessment and organizational structure analysis
        - Strategic objective alignment with state interests
        - Long-term campaign planning and multi-year operation coordination
        - Advanced capability development and zero-day exploitation patterns

        **Criminal Organizations**:
        - Financial motivation indicators and monetization strategy analysis
        - Market specialization and service offering analysis
        - Organizational structure and hierarchy indicators
        - Risk tolerance assessment and law enforcement avoidance patterns

        **Hacktivist Groups**:
        - Ideological motivation analysis and messaging consistency
        - Public communication patterns and social media presence
        - Target selection based on ideological alignment
        - Operation coordination and member recruitment patterns

        **Insider Threats**:
        - Access pattern analysis and privilege abuse indicators
        - Motivation analysis and behavioral change detection
        - Social network analysis and external influence assessment
        - Capability assessment and technical sophistication analysis

        ## Attribution Case Study Framework

        ### Case Study Template:
        ```yaml
        threat_actor_profile:
          basic_information:
            - primary_designation
            - alternative_names
            - first_observed_activity
            - attributed_country

          technical_capabilities:
            - malware_families
            - exploitation_techniques
            - infrastructure_management
            - operational_security

          behavioral_patterns:
            - target_selection
            - attack_timing
            - communication_methods
            - response_to_exposure

          attribution_confidence:
            - technical_evidence_strength
            - behavioral_correlation_strength
            - intelligence_source_reliability
            - overall_confidence_assessment
        ```

        ### Evidence Documentation Requirements:
        - Source reliability assessment and information validation
        - Chain of custody maintenance for digital evidence
        - Analytical methodology documentation and peer review
        - Confidence assessment rationale and alternative hypothesis consideration
        """,
        interactive_components: [
          "actor_profiling_workspace",
          "attribution_confidence_calculator",
          "clustering_analysis_tool"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "hypothesis-driven-hunt",
        title: "Intelligence-Led Hypothesis Development",
        description:
          "Develop and test threat hunting hypotheses using structured methodologies and threat intelligence",
        type: "hypothesis_testing",
        estimated_duration: 30,
        success_criteria: %{
          hypotheses_developed: 3,
          intelligence_sources_integrated: 4,
          testing_methodology_documented: true,
          evidence_correlation_completed: true
        }
      },
      %{
        id: "behavioral-baseline-analysis",
        title: "User Behavior Analytics Implementation",
        description:
          "Establish behavioral baselines and detect anomalies using statistical and machine learning techniques",
        type: "analytics_implementation",
        estimated_duration: 25,
        success_criteria: %{
          baselines_established: 5,
          anomaly_detection_rules: 3,
          false_positive_rate: 0.05,
          detection_coverage_assessment: true
        }
      },
      %{
        id: "threat-actor-attribution",
        title: "Advanced Attribution Analysis",
        description:
          "Profile threat actors using multi-source intelligence and technical forensics evidence",
        type: "attribution_analysis",
        estimated_duration: 35,
        success_criteria: %{
          actor_profiles_created: 2,
          attribution_confidence_assessed: true,
          alternative_hypotheses_considered: 3,
          evidence_synthesis_completed: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      hunter_framework_wizard: %{
        type: "alpine_component",
        component: "HunterFrameworkWizard",
        props: %{
          framework_steps: [
            "hypothesis",
            "unified_data",
            "normalization",
            "temporal_analysis",
            "evidence_synthesis",
            "reporting"
          ],
          interactive_guidance: true,
          progress_tracking: true
        }
      },
      behavior_profiling_dashboard: %{
        type: "liveview_component",
        component: "BehaviorProfilingDashboard",
        props: %{
          data_sources: ["authentication", "file_access", "network", "application"],
          analytics_methods: ["statistical", "ml_clustering", "anomaly_detection"],
          real_time_updates: true
        }
      },
      intelligence_fusion_center: %{
        type: "liveview_component",
        component: "IntelligenceFusionCenter",
        props: %{
          intelligence_feeds: ["commercial", "open_source", "government", "internal"],
          correlation_engines: ["temporal", "technical", "behavioral"],
          confidence_framework: "structured_analytical_techniques"
        }
      },
      actor_profiling_workspace: %{
        type: "alpine_component",
        component: "ThreatActorProfiler",
        props: %{
          profiling_dimensions: ["technical", "behavioral", "strategic", "tactical"],
          attribution_methods: ["clustering", "link_analysis", "confidence_assessment"],
          osint_integration: true
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "comprehensive_threat_hunting_assessment",
        title: "Advanced Threat Hunting Practicum",
        type: "practical_scenario",
        scenario: %{
          context: "Advanced persistent threat campaign detection",
          time_limit: 180,
          intelligence_available: true,
          multiple_data_sources: true
        },
        evaluation: %{
          hypothesis_quality: 0.25,
          analytical_methodology: 0.25,
          intelligence_integration: 0.25,
          evidence_synthesis: 0.25
        }
      },
      %{
        id: "threat_actor_attribution_analysis",
        title: "Multi-Source Attribution Analysis",
        type: "attribution_exercise",
        datasets: [
          "technical_forensics_evidence",
          "behavioral_intelligence",
          "osint_research_findings",
          "temporal_correlation_data"
        ],
        evaluation: %{
          attribution_confidence: 0.3,
          evidence_quality: 0.3,
          analytical_rigor: 0.2,
          alternative_hypothesis_consideration: 0.2
        }
      }
    ]
  end
end
