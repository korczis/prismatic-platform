defmodule PrismaticWeb.Ops.PsychologicalOps.OperationsRegistry do
  @moduledoc """
  Comprehensive registry for 28 Psychological Operations across 4 domains.

  Authorization: L2 (4 ops), L3 (17 ops), L4 (7 ops)
  Risk: Medium (4 ops), High (17 ops), Critical (7 ops)
  Duration: 45 min - 8 hours
  """

  alias PrismaticWeb.Ops.PsychologicalOps.Operations.BehavioralInfluence
  alias PrismaticWeb.Ops.PsychologicalOps.Operations.CognitiveBiasExploitation
  alias PrismaticWeb.Ops.PsychologicalOps.Operations.MassPsychology
  alias PrismaticWeb.Ops.PsychologicalOps.Operations.SocialEngineeringTactics

  @type operation_id :: atom()
  @type authorization_level :: :L2 | :L3 | :L4
  @type risk_level :: :medium | :high | :critical

  @spec all_operations() :: list()
  def all_operations do
    behavioral_influence_operations() ++
      mass_psychology_operations() ++
      cognitive_bias_operations() ++
      social_engineering_operations()
  end

  def get_operation(id), do: Enum.find(all_operations(), &(&1.id == id))

  defp behavioral_influence_operations,
    do: [
      %{
        id: :nudge_architecture_analysis,
        name: "Nudge Architecture Analysis",
        description: "Analyze choice architecture and nudge design for manipulation",
        category: :behavioral_influence,
        module: BehavioralInfluence,
        function: :analyze_nudge_architecture,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 180,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :choice_architecture_mapping,
        name: "Choice Architecture Mapping",
        description: "Map and analyze choice architecture for hidden influence",
        category: :behavioral_influence,
        module: BehavioralInfluence,
        function: :map_choice_architecture,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 240,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :behavioral_economics_exploitation,
        name: "Behavioral Economics Exploitation",
        description: "Detect exploitation of behavioral economics principles",
        category: :behavioral_influence,
        module: BehavioralInfluence,
        function: :detect_behavioral_economics_exploitation,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 210,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :habit_formation_manipulation,
        name: "Habit Formation Manipulation",
        description: "Analyze intentional habit formation loops",
        category: :behavioral_influence,
        module: BehavioralInfluence,
        function: :analyze_habit_formation,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 300,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :decision_fatigue_exploitation,
        name: "Decision Fatigue Exploitation",
        description: "Assess exploitation of decision fatigue",
        category: :behavioral_influence,
        module: BehavioralInfluence,
        function: :assess_decision_fatigue_exploitation,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 150,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :behavioral_momentum_tracking,
        name: "Behavioral Momentum Tracking",
        description: "Track behavioral momentum exploitation",
        category: :behavioral_influence,
        module: BehavioralInfluence,
        function: :track_behavioral_momentum,
        authorization_level: :L2,
        risk_level: :medium,
        estimated_duration: 120,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :commitment_escalation_detection,
        name: "Commitment Escalation Detection",
        description: "Detect progressive commitment manipulation",
        category: :behavioral_influence,
        module: BehavioralInfluence,
        function: :detect_commitment_escalation,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 180,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      }
    ]

  defp mass_psychology_operations,
    do: [
      %{
        id: :crowd_psychology_analysis,
        name: "Crowd Psychology Analysis",
        description: "Analyze crowd behavior and collective psychology",
        category: :mass_psychology,
        module: MassPsychology,
        function: :analyze_crowd_psychology,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 360,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :social_contagion_modeling,
        name: "Social Contagion Modeling",
        description: "Model social contagion and viral influence propagation",
        category: :mass_psychology,
        module: MassPsychology,
        function: :model_social_contagion,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 420,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :mass_persuasion_campaign_detection,
        name: "Mass Persuasion Campaign Detection",
        description: "Detect coordinated mass persuasion campaigns",
        category: :mass_psychology,
        module: MassPsychology,
        function: :detect_mass_persuasion_campaign,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 480,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :groupthink_vulnerability_assessment,
        name: "Groupthink Vulnerability Assessment",
        description: "Assess vulnerability to groupthink manipulation",
        category: :mass_psychology,
        module: MassPsychology,
        function: :assess_groupthink_vulnerability,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 240,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :collective_behavior_manipulation,
        name: "Collective Behavior Manipulation",
        description: "Detect manipulation of collective behavior",
        category: :mass_psychology,
        module: MassPsychology,
        function: :detect_collective_behavior_manipulation,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 360,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :information_cascade_analysis,
        name: "Information Cascade Analysis",
        description: "Analyze information cascades and herding behavior",
        category: :mass_psychology,
        module: MassPsychology,
        function: :analyze_information_cascade,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 300,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :panic_propagation_modeling,
        name: "Panic Propagation Modeling",
        description: "Model panic propagation and collective fear",
        category: :mass_psychology,
        module: MassPsychology,
        function: :model_panic_propagation,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 390,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      }
    ]

  defp cognitive_bias_operations,
    do: [
      %{
        id: :confirmation_bias_exploitation,
        name: "Confirmation Bias Exploitation",
        description: "Detect confirmation bias exploitation",
        category: :cognitive_bias,
        module: CognitiveBiasExploitation,
        function: :detect_confirmation_bias_exploitation,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 180,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :availability_heuristic_manipulation,
        name: "Availability Heuristic Manipulation",
        description: "Detect availability heuristic manipulation",
        category: :cognitive_bias,
        module: CognitiveBiasExploitation,
        function: :detect_availability_heuristic_manipulation,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 150,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :anchoring_effect_weaponization,
        name: "Anchoring Effect Weaponization",
        description: "Analyze anchoring effect weaponization",
        category: :cognitive_bias,
        module: CognitiveBiasExploitation,
        function: :analyze_anchoring_weaponization,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 120,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :framing_effect_manipulation,
        name: "Framing Effect Manipulation",
        description: "Detect strategic framing manipulation",
        category: :cognitive_bias,
        module: CognitiveBiasExploitation,
        function: :detect_framing_manipulation,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 165,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :sunk_cost_fallacy_exploitation,
        name: "Sunk Cost Fallacy Exploitation",
        description: "Detect sunk cost fallacy exploitation",
        category: :cognitive_bias,
        module: CognitiveBiasExploitation,
        function: :detect_sunk_cost_exploitation,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 135,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :bandwagon_effect_amplification,
        name: "Bandwagon Effect Amplification",
        description: "Analyze bandwagon effect amplification",
        category: :cognitive_bias,
        module: CognitiveBiasExploitation,
        function: :analyze_bandwagon_amplification,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 150,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :authority_bias_weaponization,
        name: "Authority Bias Weaponization",
        description: "Detect authority bias weaponization",
        category: :cognitive_bias,
        module: CognitiveBiasExploitation,
        function: :detect_authority_bias_weaponization,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 165,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      }
    ]

  defp social_engineering_operations,
    do: [
      %{
        id: :pretexting_pattern_recognition,
        name: "Pretexting Pattern Recognition",
        description: "Recognize pretexting patterns in social engineering",
        category: :social_engineering,
        module: SocialEngineeringTactics,
        function: :recognize_pretexting_patterns,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 180,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :trust_exploitation_modeling,
        name: "Trust Exploitation Modeling",
        description: "Model trust exploitation patterns",
        category: :social_engineering,
        module: SocialEngineeringTactics,
        function: :model_trust_exploitation,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 240,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :reciprocity_manipulation_detection,
        name: "Reciprocity Manipulation Detection",
        description: "Detect reciprocity principle manipulation",
        category: :social_engineering,
        module: SocialEngineeringTactics,
        function: :detect_reciprocity_manipulation,
        authorization_level: :L2,
        risk_level: :medium,
        estimated_duration: 90,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :social_proof_fabrication_analysis,
        name: "Social Proof Fabrication Analysis",
        description: "Analyze social proof fabrication",
        category: :social_engineering,
        module: SocialEngineeringTactics,
        function: :analyze_social_proof_fabrication,
        authorization_level: :L3,
        risk_level: :high,
        estimated_duration: 210,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :scarcity_tactics_identification,
        name: "Scarcity Tactics Identification",
        description: "Identify artificial scarcity tactics",
        category: :social_engineering,
        module: SocialEngineeringTactics,
        function: :identify_scarcity_tactics,
        authorization_level: :L2,
        risk_level: :medium,
        estimated_duration: 105,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :urgency_manipulation_detection,
        name: "Urgency Manipulation Detection",
        description: "Detect artificial urgency creation",
        category: :social_engineering,
        module: SocialEngineeringTactics,
        function: :detect_urgency_manipulation,
        authorization_level: :L2,
        risk_level: :medium,
        estimated_duration: 90,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      },
      %{
        id: :multi_stage_influence_campaign,
        name: "Multi-Stage Influence Campaign Analysis",
        description: "Analyze complex multi-stage influence campaigns",
        category: :social_engineering,
        module: SocialEngineeringTactics,
        function: :analyze_multi_stage_campaign,
        authorization_level: :L4,
        risk_level: :critical,
        estimated_duration: 420,
        requires_audit: true,
        defensive_only: true,
        parameters: []
      }
    ]
end
