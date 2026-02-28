defmodule PrismaticAcademy.Topics.SocialMediaOSINT do
  @moduledoc """
  Social Media Intelligence Gathering - Ethical OSINT Collection

  Master the art of extracting actionable intelligence from social media platforms
  while respecting privacy boundaries and maintaining ethical standards.

  This advanced topic covers multi-platform intelligence correlation, privacy-aware
  investigation techniques, and the legal/ethical framework governing social media OSINT.

  ## Advanced Learning Objectives

  - **Platform-Specific Techniques**: Master unique features of each major platform
  - **Privacy-Aware Collection**: Navigate privacy settings and legal boundaries
  - **Multi-Source Correlation**: Connect intelligence across platforms and timeframes
  - **Digital Footprint Mapping**: Build comprehensive target profiles
  - **Ethics & Legal Compliance**: Understand jurisdictional differences and constraints
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "social-media-osint",
    title: "Social Media Intelligence Gathering",
    description:
      "Extract and correlate intelligence from multiple social media platforms while maintaining ethical standards and privacy awareness. Learn platform-specific techniques and advanced correlation methods.",
    category: :osint,
    difficulty: :intermediate,
    estimated_duration: 50,
    lab_type: "playbook",
    interconnections: %{
      labs: [
        "platform-reconnaissance-lab",
        "content-analysis-toolkit",
        "network-mapping-experiment",
        "timeline-construction-lab",
        "privacy-boundary-assessment"
      ],
      glossary: [
        "social-media-osint",
        "digital-footprint",
        "privacy-boundary",
        "platform-api",
        "content-correlation",
        "network-analysis",
        "temporal-analysis",
        "ethical-osint"
      ],
      related_topics: [
        "osint-signal-synthesis",
        "advanced-threat-hunting",
        "api-security-analysis"
      ],
      prerequisites: [
        "basic-whois-analysis",
        "intro-security-scanning"
      ]
    },
    content_sections: [
      "platform_landscape",
      "ethical_framework",
      "collection_techniques",
      "correlation_methods",
      "privacy_considerations",
      "legal_compliance",
      "advanced_analysis",
      "case_studies"
    ],
    learning_objectives: [
      "Master platform-specific OSINT techniques across major social media platforms",
      "Develop ethical intelligence collection practices with privacy awareness",
      "Learn advanced multi-source correlation and timeline construction methods",
      "Understand legal frameworks and jurisdictional considerations",
      "Practice network analysis and influence pattern recognition",
      "Build comprehensive digital footprint mapping capabilities"
    ],
    evidence_types: [
      "platform_mapping",
      "ethical_compliance",
      "content_analysis",
      "network_correlation",
      "timeline_construction",
      "privacy_assessment"
    ],
    success_criteria: %{
      platforms_analyzed: 4,
      ethical_framework_documented: true,
      correlation_examples: 3,
      privacy_boundaries_identified: true,
      legal_compliance_verified: true,
      network_map_constructed: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      platform_landscape: %{
        title: "Social Media Platform Landscape",
        content: """
        ## Major Platform Categories

        ### Professional Networks
        - **LinkedIn**: Career history, professional connections, skill endorsements
        - **GitHub**: Code repositories, collaboration patterns, technical expertise
        - **ResearchGate**: Academic publications, research collaborations

        ### Social Platforms
        - **Twitter/X**: Real-time thoughts, network interactions, trending topics
        - **Facebook**: Personal connections, life events, interests
        - **Instagram**: Visual content, location data, lifestyle patterns

        ### Specialized Platforms
        - **Reddit**: Community participation, expertise areas, opinion patterns
        - **Discord**: Real-time communication, gaming communities, technical discussions
        - **Telegram**: Private communications, group memberships, channel subscriptions

        ## Platform-Specific Intelligence Opportunities

        | Platform | Primary Intelligence | Collection Methods | Privacy Considerations |
        |----------|---------------------|-------------------|----------------------|
        | LinkedIn | Professional network, career trajectory | Profile analysis, connection mapping | Limited by privacy settings |
        | Twitter/X | Real-time opinions, network influence | Tweet analysis, follower mapping | Public vs protected accounts |
        | GitHub | Technical skills, project collaborations | Repository analysis, contribution patterns | Public repositories only |
        | Instagram | Lifestyle, location patterns | Post analysis, story monitoring | Privacy settings vary |
        | Facebook | Personal connections, interests | Limited public data, group memberships | Heavily restricted |

        ## Intelligence Collection Matrix

        Different platforms provide different types of actionable intelligence:

        ### Identity Verification
        - Cross-platform username consistency
        - Profile photo similarity analysis
        - Contact information correlation

        ### Behavioral Patterns
        - Activity timing and frequency
        - Content themes and interests
        - Interaction styles and preferences

        ### Network Analysis
        - Connection mapping across platforms
        - Influence and authority assessment
        - Community participation patterns
        """,
        interactive_components: [
          "platform_comparison_matrix",
          "intelligence_type_selector"
        ]
      },
      ethical_framework: %{
        title: "Ethical OSINT Framework",
        content: """
        ## The RESPECT Framework for Ethical Social Media OSINT

        ### **R**esponsibility
        - Take responsibility for the intelligence you collect and how it's used
        - Consider downstream impacts of your intelligence gathering
        - Maintain clear documentation of collection methods and sources

        ### **E**thical Boundaries
        - Respect explicit privacy settings and user intentions
        - Avoid techniques that violate platform terms of service
        - Don't engage in social engineering or deceptive practices

        ### **S**ource Protection
        - Protect the identity of sources when required
        - Avoid actions that could compromise source safety
        - Maintain operational security for sensitive investigations

        ### **P**roportionality
        - Ensure collection methods are proportional to the investigation's importance
        - Don't collect more information than necessary for your objectives
        - Consider less invasive alternatives first

        ### **E**vidence Integrity
        - Maintain chain of custody for digital evidence
        - Document collection timestamps and methodologies
        - Preserve original data and metadata when possible

        ### **C**ompliance
        - Follow applicable laws and regulations in your jurisdiction
        - Respect platform terms of service and community guidelines
        - Consider international legal implications for cross-border intelligence

        ### **T**ransparency
        - Be transparent about collection methods when appropriate
        - Maintain audit trails for accountability
        - Document decision rationales for ethical dilemmas

        ## Red Lines - Never Cross These Boundaries

        1. **Identity Theft**: Never impersonate others or create false personas
        2. **Platform Manipulation**: Don't violate terms of service or automation policies
        3. **Privacy Violation**: Respect explicit privacy settings and user consent
        4. **Legal Boundaries**: Never engage in activities that violate local laws
        5. **Harassment**: Don't use OSINT capabilities to stalk or harass individuals

        ## Ethical Decision Tree

        ```
        Is the information publicly available?
          ├─ Yes → Is collection proportional to need?
          │   ├─ Yes → Is collection method ethical?
          │   │   ├─ Yes → Proceed with documentation
          │   │   └─ No → Find alternative method
          │   └─ No → Reduce scope or abandon
          └─ No → Can consent be obtained?
              ├─ Yes → Obtain consent and proceed
              └─ No → Find alternative sources
        ```
        """,
        interactive_components: [
          "ethical_decision_tree",
          "respect_framework_checklist"
        ]
      },
      collection_techniques: %{
        title: "Advanced Collection Techniques",
        content: """
        ## Platform-Specific Collection Methods

        ### LinkedIn Intelligence Gathering

        **Profile Analysis**:
        - Career progression patterns
        - Skill endorsement analysis
        - Connection quality assessment
        - Company affiliation timeline

        **Network Mapping**:
        - 1st degree connection analysis
        - 2nd degree pathway identification
        - Mutual connection discovery
        - Industry cluster identification

        **Content Intelligence**:
        - Post engagement analysis
        - Comment pattern recognition
        - Article sharing behavior
        - Event participation tracking

        ### Twitter/X Intelligence Techniques

        **Tweet Analysis**:
        - Sentiment trajectory over time
        - Topic interest evolution
        - Interaction pattern changes
        - Hashtag usage analysis

        **Network Intelligence**:
        - Follower/following ratio analysis
        - Reply and mention patterns
        - Retweet behavior assessment
        - List membership discovery

        **Temporal Analysis**:
        - Activity timing patterns
        - Time zone identification
        - Event correlation timing
        - Response speed analysis

        ### GitHub Technical Intelligence

        **Repository Analysis**:
        - Programming language proficiency
        - Project complexity assessment
        - Collaboration style analysis
        - Code quality indicators

        **Network Intelligence**:
        - Contributor relationship mapping
        - Organization affiliation patterns
        - Open source community participation
        - Technical influence assessment

        ## Advanced Correlation Techniques

        ### Cross-Platform Identity Verification

        1. **Username Pattern Analysis**
        ```
        Platform A: @john_doe_analyst
        Platform B: @johndoeanalyst
        Platform C: john.doe.analyst
        Correlation Score: 95% (high confidence)
        ```

        2. **Profile Photo Similarity**
        - Image hash comparison
        - Facial recognition correlation
        - Metadata analysis
        - Reverse image searching

        3. **Behavioral Fingerprinting**
        - Writing style analysis
        - Activity timing patterns
        - Interest correlation
        - Network overlap assessment

        ### Multi-Source Timeline Construction

        **Data Points Collection**:
        - Timestamped posts and interactions
        - Location check-ins and tags
        - Event participation records
        - Career milestone announcements

        **Timeline Correlation**:
        - Cross-platform event verification
        - Temporal pattern identification
        - Gap analysis and investigation
        - Credibility assessment

        ### Network Analysis Methods

        **Connection Strength Assessment**:
        - Interaction frequency analysis
        - Response time patterns
        - Content sharing behavior
        - Mutual friend analysis

        **Influence Mapping**:
        - Authority score calculation
        - Network centrality analysis
        - Information flow patterns
        - Opinion leadership identification
        """,
        interactive_components: [
          "platform_technique_selector",
          "correlation_toolkit",
          "timeline_constructor"
        ]
      },
      advanced_analysis: %{
        title: "Advanced Analysis and Pattern Recognition",
        content: """
        ## Behavioral Analysis Techniques

        ### Communication Pattern Analysis

        **Writing Style Fingerprinting**:
        - Vocabulary complexity assessment
        - Sentence structure patterns
        - Punctuation and capitalization habits
        - Emoji and hashtag usage patterns

        **Temporal Behavior Analysis**:
        - Activity clustering by time of day
        - Day-of-week patterns
        - Seasonal activity variations
        - Response time characteristics

        **Content Theme Analysis**:
        - Topic interest evolution
        - Sentiment changes over time
        - Authority areas identification
        - Expertise level assessment

        ### Network Influence Assessment

        **Centrality Metrics**:
        - Degree centrality (connection count)
        - Betweenness centrality (bridge position)
        - Closeness centrality (network reach)
        - Eigenvector centrality (connection quality)

        **Information Flow Analysis**:
        - Content origination vs sharing ratio
        - Information cascade participation
        - Opinion leadership indicators
        - Network influence propagation

        **Community Detection**:
        - Cluster identification algorithms
        - Community overlap analysis
        - Bridge person identification
        - Subgroup influence assessment

        ### Anomaly Detection Methods

        **Behavioral Anomalies**:
        - Sudden activity pattern changes
        - Unusual content themes
        - Network connection anomalies
        - Engagement level fluctuations

        **Content Anomalies**:
        - Language pattern deviations
        - Sentiment inconsistencies
        - Topic interest shifts
        - Technical sophistication changes

        **Network Anomalies**:
        - Rapid follower growth/loss
        - Unusual connection patterns
        - Geographic inconsistencies
        - Platform synchronization issues

        ## Threat Intelligence Applications

        ### Insider Threat Detection

        **Risk Indicators**:
        - Disgruntlement signals in posts
        - External network expansion
        - Authority questioning patterns
        - Job seeking activity

        **Behavioral Changes**:
        - Communication frequency shifts
        - Tone and sentiment evolution
        - Network interaction changes
        - Content sharing modifications

        ### Social Engineering Assessment

        **Target Profiling**:
        - Personal interest identification
        - Relationship mapping
        - Authority figure identification
        - Psychological pressure points

        **Attack Vector Analysis**:
        - Platform preference assessment
        - Trust relationship exploitation
        - Information disclosure patterns
        - Security awareness levels

        ### Disinformation Campaign Detection

        **Coordinated Behavior**:
        - Synchronized posting patterns
        - Content amplification networks
        - Artificial engagement detection
        - Bot network identification

        **Content Analysis**:
        - Narrative consistency tracking
        - Source attribution verification
        - Fact-checking correlation
        - Propaganda technique identification
        """,
        interactive_components: [
          "behavior_analysis_dashboard",
          "network_influence_calculator",
          "anomaly_detection_alerts"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "platform-mapping-exercise",
        title: "Multi-Platform Target Mapping",
        description: "Map a target's digital footprint across multiple social media platforms",
        type: "hands_on",
        estimated_duration: 20,
        success_criteria: %{
          platforms_identified: 4,
          cross_references_found: 3,
          timeline_constructed: true,
          ethical_boundaries_respected: true
        }
      },
      %{
        id: "network-analysis-challenge",
        title: "Social Network Analysis Challenge",
        description:
          "Analyze influence patterns and community structures in a target's social network",
        type: "analytical",
        estimated_duration: 15,
        success_criteria: %{
          network_mapped: true,
          influence_scored: true,
          communities_identified: 2,
          key_relationships_documented: true
        }
      },
      %{
        id: "ethical-dilemma-scenarios",
        title: "Ethical Decision Making Scenarios",
        description: "Navigate complex ethical dilemmas in social media intelligence gathering",
        type: "decision_tree",
        estimated_duration: 10,
        success_criteria: %{
          scenarios_completed: 5,
          ethical_framework_applied: true,
          decisions_justified: true,
          alternative_approaches_considered: true
        }
      },
      %{
        id: "correlation-analysis-lab",
        title: "Cross-Platform Correlation Lab",
        description: "Correlate intelligence across multiple platforms and timeframes",
        type: "synthesis",
        estimated_duration: 25,
        success_criteria: %{
          platforms_correlated: 3,
          timeline_accuracy: 0.9,
          confidence_levels_documented: true,
          verification_methods_applied: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      platform_comparison_matrix: %{
        type: "alpine_component",
        component: "PlatformMatrix",
        props: %{
          platforms: ["linkedin", "twitter", "github", "instagram", "facebook"],
          intelligence_types: ["professional", "social", "technical", "personal"],
          interactive: true
        }
      },
      ethical_decision_tree: %{
        type: "decision_tree_component",
        component: "EthicalDecisionTree",
        props: %{
          framework: "RESPECT",
          scenarios: ["public_data", "privacy_settings", "terms_of_service", "consent_required"],
          guidance_provided: true
        }
      },
      timeline_constructor: %{
        type: "liveview_component",
        component: "TimelineConstructor",
        props: %{
          platforms: "multi",
          correlation_enabled: true,
          verification_required: true,
          export_formats: ["json", "timeline_chart", "report"]
        }
      },
      behavior_analysis_dashboard: %{
        type: "alpine_component",
        component: "BehaviorAnalysisDashboard",
        props: %{
          metrics: ["communication_patterns", "temporal_behavior", "content_themes"],
          real_time_updates: true,
          anomaly_detection: true
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "comprehensive_osint_assessment",
        title: "Comprehensive Social Media OSINT Assessment",
        type: "practical_scenario",
        scenario: %{
          context: "Corporate insider threat investigation",
          time_limit: 120,
          ethical_constraints: true,
          legal_compliance_required: true
        },
        evaluation: %{
          intelligence_quality: 0.3,
          ethical_compliance: 0.3,
          methodology_documentation: 0.2,
          analysis_depth: 0.2
        }
      },
      %{
        id: "ethical_framework_evaluation",
        title: "Ethical Framework Application",
        type: "case_study_analysis",
        cases: [
          "public_figure_investigation",
          "employee_background_check",
          "threat_actor_profiling",
          "competitive_intelligence"
        ],
        evaluation: %{
          ethical_reasoning: 0.4,
          legal_awareness: 0.3,
          practical_application: 0.3
        }
      }
    ]
  end
end
