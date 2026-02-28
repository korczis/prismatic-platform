defmodule PrismaticAcademy.Topics.CognitiveLoadCrisisManagement do
  @moduledoc """
  Cognitive Load Management in Crisis - Psychology-Informed Engineering Decision Making

  This topic teaches learners how to manage cognitive load during high-stress crisis
  situations, make effective decisions under pressure, and coordinate team responses
  while maintaining system reliability and human performance.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Smalltalk interactive scenario simulation with team coordination
  - **Glossary**: Psychology terms, crisis management, cognitive concepts, decision science
  - **Related Topics**: DevOps security, distributed systems, formal methods

  ## Interactive Components

  - Cognitive load monitoring dashboard
  - Crisis decision simulation
  - Team coordination interface
  - Stress response visualization
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "cognitive-load-crisis-management",
    title: "Cognitive Load Management in Crisis",
    description:
      "Master psychological principles for effective crisis management. Learn to manage cognitive load, make sound decisions under pressure, and coordinate team responses while maintaining technical system reliability.",
    category: :engineering,
    difficulty: :intermediate,
    estimated_duration: 50,
    lab_type: "smalltalk",
    interconnections: %{
      labs: [
        "crisis-simulation-lab",
        "decision-making-under-pressure",
        "team-coordination-exercise",
        "cognitive-load-monitoring",
        "stress-response-analysis",
        "recovery-procedures-lab"
      ],
      glossary: [
        "cognitive-load-theory",
        "crisis-decision-making",
        "stress-response",
        "team-coordination",
        "information-filtering",
        "cognitive-bias",
        "decision-fatigue",
        "situational-awareness"
      ],
      related_topics: [
        "devops-security-pipeline",
        "distributed-systems-observability",
        "formal-methods-software-security"
      ],
      prerequisites: [
        "basic-psychology-principles"
      ]
    },
    content_sections: [
      "cognitive_load_theory",
      "crisis_decision_making",
      "information_filtering",
      "team_coordination",
      "stress_response_management",
      "post_crisis_analysis"
    ],
    learning_objectives: [
      "Understand cognitive load theory and its application to crisis situations",
      "Develop effective decision-making strategies under high pressure",
      "Master information filtering and prioritization techniques",
      "Coordinate team responses during crisis situations effectively",
      "Manage personal and team stress responses constructively",
      "Conduct thorough post-crisis analysis for continuous improvement"
    ],
    evidence_types: [
      "cognitive_load_assessment",
      "decision_quality_analysis",
      "information_filtering_effectiveness",
      "team_coordination_performance",
      "stress_management_success",
      "learning_integration"
    ],
    success_criteria: %{
      "cognitive_load_management" => 85.0,
      "decision_quality_under_pressure" => 80.0,
      "information_filtering_accuracy" => 88.0,
      "team_coordination_effectiveness" => 85.0,
      "stress_response_control" => 75.0,
      "post_crisis_learning_depth" => 90.0
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      "cognitive_load_theory" => %{
        "title" => "Cognitive Load Theory in Crisis Engineering",
        "content" => """
        ## The CLARITY Framework: Calm, Listen, Assess, React, Innovate, Track, Yield

        Cognitive load theory provides scientific foundation for understanding how
        human information processing capacity affects performance during crisis
        situations, particularly in engineering and technical domains.

        ### Understanding Cognitive Load Types

        **Intrinsic Cognitive Load:**
        - Task complexity and inherent difficulty
        - Domain knowledge requirements
        - Problem-solving demand assessment
        - Expertise level impact on load perception

        **Extraneous Cognitive Load:**
        - Environmental distractions and noise
        - Poorly designed interfaces and tools
        - Irrelevant information processing
        - Inefficient communication channels

        **Germane Cognitive Load:**
        - Schema construction and learning
        - Pattern recognition development
        - Mental model building
        - Knowledge integration processes

        ### Calm: Cognitive Load Assessment Techniques

        **Load Measurement Methods:**
        - Subjective load rating scales (NASA-TLX)
        - Physiological indicators (heart rate, pupil dilation)
        - Performance degradation markers
        - Secondary task methodology

        **Crisis-Specific Load Factors:**
        - Time pressure amplification effects
        - Uncertainty and ambiguity handling
        - Multiple stakeholder information demands
        - System state complexity under failure

        ### Listen: Information Processing Optimization

        **Working Memory Management:**
        - Chunking strategies for complex information
        - External memory aid utilization
        - Information visualization techniques
        - Cognitive offloading to tools and systems

        **Attention Management:**
        - Selective attention training
        - Attention switching optimization
        - Distraction filtering techniques
        - Focus maintenance strategies
        """,
        "duration_minutes" => 10,
        "key_concepts" => [
          "Three types of cognitive load",
          "Load assessment techniques",
          "Crisis-specific load factors",
          "Working memory management",
          "Attention optimization",
          "Cognitive offloading strategies"
        ]
      },
      "crisis_decision_making" => %{
        "title" => "Decision-Making Under Extreme Pressure",
        "content" => """
        ## High-Stakes Decision Science for Technical Leaders

        Crisis decision-making requires understanding of how pressure, time
        constraints, and uncertainty affect human judgment, and developing
        systematic approaches to maintain decision quality under stress.

        ### Assess: Decision-Making Under Pressure

        **Pressure Effects on Cognition:**
        - Attention narrowing and tunnel vision
        - Risk perception distortions
        - Overconfidence and confirmation bias
        - Decision speed vs. accuracy trade-offs

        **Time-Constrained Decision Models:**
        - Recognition-primed decision making (RPD)
        - OODA loop (Observe, Orient, Decide, Act)
        - Fast-and-frugal heuristics
        - Satisficing vs. optimizing strategies

        ### React: Systematic Decision Frameworks

        **Crisis Decision Tree Construction:**
        - Critical decision point identification
        - Decision criteria prioritization
        - Alternative generation techniques
        - Consequence evaluation methods

        **Risk Assessment Under Uncertainty:**
        - Probability estimation techniques
        - Impact severity classification
        - Risk-benefit analysis frameworks
        - Uncertainty quantification methods

        ### Innovate: Creative Problem-Solving in Crisis

        **Constraint-Based Innovation:**
        - Resource limitation as creative catalyst
        - Time pressure and creative solutions
        - Collaborative brainstorming under stress
        - Rapid prototyping and testing

        **Systems Thinking in Crisis:**
        - Interconnection impact analysis
        - Unintended consequence prevention
        - Feedback loop identification
        - System resilience optimization

        ### Decision Quality Metrics

        **Process Quality Indicators:**
        - Information gathering completeness
        - Alternative consideration breadth
        - Stakeholder consultation adequacy
        - Implementation planning thoroughness

        **Outcome Assessment Methods:**
        - Decision effectiveness evaluation
        - Unintended consequence analysis
        - Learning integration assessment
        - Long-term impact evaluation
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Pressure effects on cognition",
          "Time-constrained decision models",
          "Crisis decision frameworks",
          "Risk assessment under uncertainty",
          "Creative problem-solving",
          "Decision quality metrics"
        ]
      },
      "information_filtering" => %{
        "title" => "Strategic Information Filtering and Prioritization",
        "content" => """
        ## Information Triage for Crisis Response

        Effective crisis management requires rapid identification, filtering, and
        prioritization of relevant information while avoiding information overload
        and maintaining situational awareness.

        ### Track: Information Overload Management

        **Information Stream Analysis:**
        - Source credibility assessment
        - Information relevance scoring
        - Update frequency optimization
        - Redundancy elimination techniques

        **Cognitive Filtering Strategies:**
        - Attention allocation frameworks
        - Information hierarchy construction
        - Priority-based information routing
        - Noise reduction techniques

        ### Yield: Situational Awareness Maintenance

        **Situation Assessment Models:**
        - Level 1: Perception of elements
        - Level 2: Comprehension of situation
        - Level 3: Projection of future states
        - Integration across awareness levels

        **Mental Model Updates:**
        - Belief updating with new information
        - Contradiction handling strategies
        - Model confidence assessment
        - Schema revision techniques

        ### Information Architecture for Crisis

        **Communication Channel Optimization:**
        - Channel capacity and bandwidth management
        - Priority-based message routing
        - Redundant communication pathways
        - Message clarity and conciseness

        **Information Visualization:**
        - Dashboard design for crisis management
        - Alert prioritization and escalation
        - Status visualization techniques
        - Progress tracking and reporting

        ### Technology-Assisted Filtering

        **Automated Information Processing:**
        - Machine learning for relevance filtering
        - Natural language processing for content analysis
        - Anomaly detection for critical alerts
        - Pattern recognition for trend identification

        **Human-AI Collaboration:**
        - AI-assisted decision support
        - Human oversight of automated systems
        - Explainable AI for crisis decisions
        - Trust calibration in AI recommendations
        """,
        "duration_minutes" => 8,
        "key_concepts" => [
          "Information overload management",
          "Cognitive filtering strategies",
          "Situational awareness levels",
          "Mental model updates",
          "Communication optimization",
          "Human-AI collaboration"
        ]
      },
      "team_coordination" => %{
        "title" => "High-Performance Team Coordination in Crisis",
        "content" => """
        ## Distributed Team Performance Under Stress

        Crisis team coordination requires understanding of group dynamics,
        communication patterns, and coordination mechanisms that maintain
        effectiveness despite stress, uncertainty, and time pressure.

        ### Team Cognitive Load Distribution

        **Load Balancing Strategies:**
        - Expertise-based task allocation
        - Workload monitoring and redistribution
        - Cognitive reserve management
        - Skill complementarity optimization

        **Collective Cognitive Resources:**
        - Distributed cognition principles
        - Transactive memory systems
        - Shared mental model construction
        - Group situation awareness

        ### Communication Optimization

        **Crisis Communication Protocols:**
        - Standardized communication procedures
        - Information sharing rhythms and cadences
        - Escalation and de-escalation protocols
        - Silent periods and information processing time

        **Psychological Safety in Crisis:**
        - Error reporting and learning culture
        - Dissent and alternative viewpoint expression
        - Stress acknowledgment and support
        - Blame-free problem-solving focus

        ### Leadership in Crisis Coordination

        **Adaptive Leadership Styles:**
        - Directive leadership for urgent decisions
        - Participative leadership for complex problems
        - Supportive leadership for team welfare
        - Achievement-oriented leadership for performance

        **Decision Authority Distribution:**
        - Centralized vs. distributed decision-making
        - Delegation frameworks under pressure
        - Authority escalation procedures
        - Accountability assignment and tracking

        ### Remote Team Coordination

        **Virtual Crisis Management:**
        - Technology platform optimization
        - Presence awareness and availability
        - Asynchronous coordination strategies
        - Time zone and cultural considerations

        **Trust and Reliability:**
        - Virtual team trust building
        - Reliability signaling mechanisms
        - Performance visibility maintenance
        - Social cohesion preservation
        """,
        "duration_minutes" => 9,
        "key_concepts" => [
          "Cognitive load distribution",
          "Distributed cognition",
          "Crisis communication protocols",
          "Psychological safety",
          "Adaptive leadership",
          "Virtual coordination"
        ]
      },
      "stress_response_management" => %{
        "title" => "Physiological and Psychological Stress Management",
        "content" => """
        ## Stress Response Optimization for Peak Performance

        Understanding and managing stress responses enables sustained high
        performance during extended crisis periods while preventing burnout
        and maintaining decision-making quality.

        ### Stress Response Physiology

        **Acute Stress Response:**
        - Fight-flight-freeze response patterns
        - Cortisol and adrenaline effects
        - Cognitive performance impact
        - Physical performance changes

        **Chronic Stress Management:**
        - Sustained activation consequences
        - Recovery period requirements
        - Cumulative stress load assessment
        - Burnout prevention strategies

        ### Performance Optimization Techniques

        **Breathing and Physiological Control:**
        - Controlled breathing techniques
        - Heart rate variability optimization
        - Progressive muscle relaxation
        - Mindfulness and present-moment awareness

        **Cognitive Reframing:**
        - Stress appraisal modification
        - Challenge vs. threat mindset
        - Growth mindset maintenance
        - Resilience building strategies

        ### Team Stress Management

        **Collective Stress Monitoring:**
        - Team stress level indicators
        - Performance degradation warning signs
        - Peer support system activation
        - Workload adjustment triggers

        **Recovery and Restoration:**
        - Micro-recovery techniques
        - Sleep and rest optimization
        - Nutrition and hydration management
        - Physical activity integration

        ### Resilience Building

        **Individual Resilience Factors:**
        - Emotional regulation skills
        - Problem-solving confidence
        - Social support network strength
        - Meaning and purpose connection

        **Organizational Resilience:**
        - Cultural support for stress management
        - Resource availability for recovery
        - Training and preparation adequacy
        - Learning and adaptation capability
        """,
        "duration_minutes" => 6,
        "key_concepts" => [
          "Stress response physiology",
          "Performance optimization",
          "Physiological control techniques",
          "Cognitive reframing",
          "Team stress monitoring",
          "Resilience building"
        ]
      },
      "post_crisis_analysis" => %{
        "title" => "Post-Crisis Learning and Continuous Improvement",
        "content" => """
        ## After-Action Review and Organizational Learning

        Post-crisis analysis transforms crisis experiences into organizational
        learning and capability improvement through systematic review,
        knowledge capture, and process enhancement.

        ### After-Action Review Process

        **Structured Debriefing:**
        - What was supposed to happen?
        - What actually happened?
        - Why were there differences?
        - What can we learn from this?

        **Multi-Perspective Analysis:**
        - Individual team member experiences
        - Leadership decision-making review
        - Stakeholder impact assessment
        - System performance evaluation

        ### Learning Integration

        **Knowledge Capture:**
        - Decision rationale documentation
        - Effective practice identification
        - Failure mode analysis
        - Innovation and adaptation records

        **Process Improvement:**
        - Procedure and protocol updates
        - Tool and system enhancements
        - Training program modifications
        - Communication process refinement

        ### Organizational Memory

        **Case Study Development:**
        - Crisis scenario documentation
        - Decision point analysis
        - Alternative outcome exploration
        - Teaching case construction

        **Capability Assessment:**
        - Team performance evaluation
        - Skill gap identification
        - Resource adequacy review
        - Preparedness level assessment

        ### Continuous Improvement Cycle

        **Simulation and Training Updates:**
        - Realistic scenario development
        - Stress inoculation training
        - Decision-making skill practice
        - Team coordination exercises

        **Cultural Learning Integration:**
        - Psychological safety reinforcement
        - Open communication encouragement
        - Learning from failure normalization
        - Continuous improvement mindset
        """,
        "duration_minutes" => 5,
        "key_concepts" => [
          "After-action review process",
          "Multi-perspective analysis",
          "Knowledge capture methods",
          "Process improvement",
          "Organizational memory",
          "Continuous improvement"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        "id" => "crisis_simulation_exercise",
        "title" => "Multi-Stage Crisis Management Simulation",
        "description" =>
          "Navigate complex crisis scenario while managing cognitive load and team coordination",
        "type" => "simulation_exercise",
        "estimated_duration" => 35,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Apply CLARITY framework under pressure",
          "Manage personal cognitive load effectively",
          "Coordinate team responses during crisis",
          "Make quality decisions under time pressure"
        ],
        "setup" => %{
          "simulation_environment" => "smalltalk_crisis_lab",
          "scenario" => "distributed_system_failure_cascade",
          "team_size" => "4-6_participants",
          "monitoring_tools" => ["cognitive_load_tracker", "decision_quality_assessor"],
          "communication_channels" => ["voice", "text", "shared_workspace"]
        },
        "tasks" => [
          "Assess initial crisis situation and information sources",
          "Distribute team roles and responsibilities effectively",
          "Make critical decisions under escalating time pressure",
          "Coordinate recovery efforts across multiple systems",
          "Conduct real-time after-action review and adjustment"
        ],
        "success_criteria" => %{
          "cognitive_load_management" => 80.0,
          "decision_quality_maintenance" => 75.0,
          "team_coordination_effectiveness" => 85.0,
          "crisis_resolution_success" => 70.0
        }
      },
      %{
        "id" => "information_filtering_challenge",
        "title" => "High-Volume Information Filtering Challenge",
        "description" =>
          "Filter and prioritize critical information during information overload scenario",
        "type" => "information_processing",
        "estimated_duration" => 25,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Implement effective information filtering strategies",
          "Maintain situational awareness under overload",
          "Prioritize information streams effectively",
          "Prevent information processing bottlenecks"
        ],
        "setup" => %{
          "information_sources" => [
            "system_alerts",
            "team_communications",
            "external_reports",
            "monitoring_dashboards"
          ],
          "filtering_tools" => ["priority_matrix", "relevance_classifier", "alert_aggregator"],
          "overload_simulation" => "exponential_information_increase",
          "performance_metrics" => ["accuracy", "speed", "comprehensiveness"]
        },
        "tasks" => [
          "Establish information filtering criteria and priorities",
          "Process high-volume multi-source information streams",
          "Maintain situation awareness while filtering noise",
          "Communicate critical information to team effectively",
          "Adapt filtering strategies as situation evolves"
        ],
        "success_criteria" => %{
          "filtering_accuracy" => 88.0,
          "processing_speed" => 85.0,
          "situational_awareness_maintenance" => 80.0,
          "communication_effectiveness" => 85.0
        }
      },
      %{
        "id" => "stress_management_laboratory",
        "title" => "Personal and Team Stress Management Laboratory",
        "description" =>
          "Practice stress management techniques under controlled pressure conditions",
        "type" => "stress_management",
        "estimated_duration" => 20,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Apply physiological stress control techniques",
          "Implement cognitive reframing strategies",
          "Support team members under stress",
          "Maintain performance quality under pressure"
        ],
        "setup" => %{
          "stress_induction" => ["time_pressure", "complexity_increase", "uncertainty_injection"],
          "monitoring_equipment" => [
            "heart_rate_monitor",
            "stress_level_tracker",
            "performance_analyzer"
          ],
          "intervention_tools" => [
            "breathing_guides",
            "reframing_prompts",
            "peer_support_protocols"
          ],
          "performance_tasks" => ["decision_making", "problem_solving", "team_communication"]
        },
        "tasks" => [
          "Baseline stress response and performance measurement",
          "Apply stress management techniques during pressure conditions",
          "Monitor and support team member stress levels",
          "Maintain task performance while managing stress responses",
          "Evaluate effectiveness of different stress management approaches"
        ],
        "success_criteria" => %{
          "stress_control_effectiveness" => 75.0,
          "performance_maintenance" => 80.0,
          "team_support_quality" => 85.0,
          "technique_application_consistency" => 80.0
        }
      },
      %{
        "id" => "post_crisis_learning_workshop",
        "title" => "Comprehensive Post-Crisis Learning Workshop",
        "description" => "Conduct thorough after-action review and learning integration",
        "type" => "learning_integration",
        "estimated_duration" => 15,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Conduct systematic after-action review",
          "Extract actionable learning insights",
          "Develop improvement recommendations",
          "Create knowledge transfer artifacts"
        ],
        "setup" => %{
          "crisis_scenario_data" => [
            "decision_logs",
            "performance_metrics",
            "communication_records"
          ],
          "analysis_frameworks" => [
            "root_cause_analysis",
            "decision_quality_assessment",
            "timeline_reconstruction"
          ],
          "documentation_tools" => [
            "case_study_templates",
            "lesson_learned_formats",
            "improvement_plan_structures"
          ],
          "stakeholder_perspectives" => ["individual", "team", "organizational", "system"]
        },
        "tasks" => [
          "Reconstruct crisis timeline and decision points",
          "Analyze decision quality and effectiveness",
          "Identify successful practices and failure modes",
          "Develop specific improvement recommendations",
          "Create case study and knowledge transfer materials"
        ],
        "success_criteria" => %{
          "analysis_thoroughness" => 90.0,
          "learning_insight_quality" => 85.0,
          "improvement_recommendation_actionability" => 88.0,
          "knowledge_transfer_effectiveness" => 85.0
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      "cognitive_load_monitor" => %{
        "type" => "live_view_component",
        "component" => "CognitiveLoadMonitor",
        "description" => "Real-time cognitive load tracking and management dashboard",
        "features" => [
          "Real-time load measurement and visualization",
          "Load threshold alerts and recommendations",
          "Historical load pattern analysis",
          "Intervention suggestion system"
        ],
        "integration" => %{
          "pubsub_topic" => "crisis_management:cognitive_load",
          "sensor_integration" => "biometric_sensors",
          "update_frequency" => "real_time"
        }
      },
      "crisis_decision_simulator" => %{
        "type" => "smalltalk_component",
        "component" => "CrisisDecisionSimulator",
        "description" => "Interactive crisis decision-making simulation environment",
        "features" => [
          "Dynamic scenario generation and evolution",
          "Decision consequence modeling",
          "Team collaboration interfaces",
          "Performance assessment and feedback"
        ],
        "integration" => %{
          "smalltalk_environment" => true,
          "scenario_engine" => "adaptive",
          "team_coordination" => "multi_user"
        }
      },
      "stress_response_visualizer" => %{
        "type" => "alpine_js_component",
        "component" => "StressResponseVisualizer",
        "description" => "Physiological and psychological stress response monitoring",
        "features" => [
          "Real-time stress indicator visualization",
          "Intervention technique guidance",
          "Recovery progress tracking",
          "Team stress level coordination"
        ],
        "integration" => %{
          "chart_js" => true,
          "biometric_data" => "heart_rate_variability",
          "intervention_library" => "built_in"
        }
      },
      "team_coordination_interface" => %{
        "type" => "hybrid_component",
        "component" => "TeamCoordinationInterface",
        "description" => "Collaborative team coordination and communication platform",
        "features" => [
          "Role assignment and task distribution",
          "Real-time communication channels",
          "Shared situation awareness displays",
          "Performance coordination metrics"
        ],
        "integration" => %{
          "backend_api" => "/api/v1/academy/team_coordination",
          "real_time_communication" => "websocket",
          "collaboration_tools" => "integrated"
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        "id" => "clarity_framework_mastery",
        "title" => "CLARITY Framework Mastery Assessment",
        "description" => "Comprehensive evaluation of crisis management framework application",
        "type" => "simulation_based_assessment",
        "duration_minutes" => 50,
        "weight" => 30.0,
        "simulation_scenarios" => [
          "distributed_system_failure",
          "security_incident_response",
          "regulatory_compliance_crisis"
        ],
        "evaluation_criteria" => %{
          "framework_application_consistency" => 25,
          "cognitive_load_management" => 25,
          "decision_quality_under_pressure" => 25,
          "team_coordination_effectiveness" => 25
        },
        "passing_score" => 75.0
      },
      %{
        "id" => "stress_management_competency",
        "title" => "Personal and Team Stress Management Competency",
        "description" => "Assessment of stress management skills and techniques application",
        "type" => "practical_assessment",
        "duration_minutes" => 35,
        "weight" => 25.0,
        "stress_conditions" => [
          "high_time_pressure",
          "information_overload",
          "team_conflict_situation",
          "system_uncertainty"
        ],
        "measurement_methods" => [
          "physiological_monitoring",
          "performance_maintenance",
          "technique_application",
          "recovery_effectiveness"
        ],
        "passing_score" => 70.0
      },
      %{
        "id" => "information_filtering_portfolio",
        "title" => "Information Filtering and Prioritization Portfolio",
        "description" => "Portfolio demonstrating information management skills across scenarios",
        "type" => "portfolio_assessment",
        "duration_minutes" => 40,
        "weight" => 25.0,
        "portfolio_components" => [
          "Information filtering strategy documentation",
          "Situational awareness maintenance records",
          "Communication effectiveness demonstrations",
          "Adaptation and learning evidence"
        ],
        "rubric" => %{
          "filtering_strategy_effectiveness" => 30,
          "situational_awareness_quality" => 25,
          "communication_clarity" => 25,
          "adaptive_learning_demonstration" => 20
        },
        "passing_score" => 75.0
      },
      %{
        "id" => "crisis_leadership_capstone",
        "title" => "Crisis Leadership and Learning Integration Capstone",
        "description" => "Comprehensive crisis leadership and post-crisis learning project",
        "type" => "capstone_project",
        "duration_minutes" => 45,
        "weight" => 20.0,
        "project_scope" => "end_to_end_crisis_management_cycle",
        "deliverables" => [
          "Crisis management plan and execution",
          "Team coordination and leadership demonstration",
          "Comprehensive after-action review",
          "Improvement plan and knowledge transfer"
        ],
        "evaluation_criteria" => %{
          "crisis_management_effectiveness" => 30,
          "leadership_and_coordination" => 25,
          "learning_integration_depth" => 25,
          "knowledge_transfer_quality" => 20
        },
        "passing_score" => 80.0
      }
    ]
  end
end
