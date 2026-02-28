#!/usr/bin/env elixir

# Modality Generation Script
# Generates all 150 modality modules based on IDEA-0013 specification

defmodule ModalityGenerator do
  @moduledoc """
  Generates modality modules from specification.
  """

  @categories %{
    verbal_communication: [
      {"VocabularyComplexity", "Vocabulary Complexity", "Word sophistication and technical language use", [:analytical_rigor, :verbal_fluency, :education_level]},
      {"SentenceStructure", "Sentence Structure", "Grammar complexity and syntactic patterns", [:systematic_thinking, :verbal_fluency, :attention_to_detail]},
      {"SpeakingPace", "Speaking Pace", "Word delivery speed and temporal rhythm", [:energy_level, :anxiety, :enthusiasm]},
      {"VerbalFluency", "Verbal Fluency", "Smooth speech production without hesitation", [:confidence, :verbal_ability, :preparation]},
      {"ArticulationPrecision", "Articulation Precision", "Clear pronunciation and enunciation", [:attention_to_detail, :conscientiousness, :communication_skills]},
      {"VolumeControl", "Volume Control", "Voice loudness modulation and appropriateness", [:social_awareness, :assertiveness, :emotional_regulation]},
      {"ToneVariation", "Tone Variation", "Pitch changes for emphasis and emotion", [:emotional_expression, :empathy, :communication_skills]},
      {"InterruptionPattern", "Interruption Pattern", "Turn-taking behavior in conversations", [:assertiveness, :patience, :social_awareness]},
      {"MetaphorUsage", "Metaphor Usage", "Figurative language and analogical thinking", [:creativity, :verbal_fluency, :abstract_thinking]},
      {"HumorIntegration", "Humor Integration", "Comedy timing, wit, and playful language", [:creativity, :social_intelligence, :emotional_intelligence]},
      {"FormalityCalibration", "Formality Calibration", "Register adjustment for social context", [:social_awareness, :adaptability, :conscientiousness]},
      {"QuestionFormulation", "Question Formulation", "Inquiry style and information seeking", [:curiosity, :analytical_thinking, :communication_skills]},
      {"ArgumentStructure", "Argument Structure", "Logical reasoning presentation patterns", [:analytical_rigor, :systematic_thinking, :verbal_fluency]},
      {"NarrativeConstruction", "Narrative Construction", "Story-telling organization and flow", [:creativity, :communication_skills, :sequential_thinking]},
      {"LinguisticMirroring", "Linguistic Mirroring", "Speech pattern adaptation to others", [:empathy, :social_intelligence, :adaptability]},
      {"CodeSwitching", "Code Switching", "Language register changes within conversation", [:adaptability, :social_awareness, :verbal_fluency]},
      {"FillerWordUsage", "Filler Word Usage", "Hesitation marker frequency in speech", [:anxiety, :verbal_fluency, :confidence]},
      {"RepetitionPatterns", "Repetition Patterns", "Key point emphasis through restatement", [:thoroughness, :teaching_ability, :patience]},
      {"QualificationLanguage", "Qualification Language", "Hedge words and certainty modulation", [:epistemic_humility, :precision, :caution]},
      {"DiscourseMarkers", "Discourse Markers", "Conversation structuring word usage", [:verbal_fluency, :organizational_skills, :communication_skills]}
    ],
    nonverbal_communication: [
      {"SmileFrequency", "Smile Frequency", "Positive facial expression occurrence rate", [:positivity, :warmth, :social_engagement]},
      {"EyeContactDuration", "Eye Contact Duration", "Gaze maintenance and connection intensity", [:confidence, :social_engagement, :assertiveness]},
      {"EyebrowMovement", "Eyebrow Movement", "Expressive eyebrow gestures and emphasis", [:emotional_expression, :communication_emphasis, :engagement]},
      {"FacialMuscleTension", "Facial Muscle Tension", "Stress and emotion physical manifestation", [:stress_level, :emotional_regulation, :anxiety]},
      {"MicroExpressionLeakage", "Micro Expression Leakage", "Brief authentic emotion glimpses", [:emotional_authenticity, :self_awareness, :emotional_control]},
      {"FacialSymmetry", "Facial Symmetry", "Expression balance and genuineness indicators", [:emotional_authenticity, :stress_level, :composure]},
      {"PostureOpenness", "Posture Openness", "Body position accessibility and welcoming", [:openness, :confidence, :social_comfort]},
      {"GestureFrequency", "Gesture Frequency", "Hand and arm movement communication rate", [:expressiveness, :energy_level, :communication_style]},
      {"PersonalSpaceManagement", "Personal Space Management", "Proximity preferences and boundaries", [:boundary_awareness, :social_comfort, :cultural_sensitivity]},
      {"TouchBehavior", "Touch Behavior", "Physical contact comfort and appropriateness", [:warmth, :social_comfort, :boundary_awareness]},
      {"FidgetingPatterns", "Fidgeting Patterns", "Nervous movement and self-soothing behaviors", [:anxiety, :energy_level, :self_regulation]},
      {"MirroringBehavior", "Mirroring Behavior", "Unconscious mimicry of others postures", [:empathy, :social_attunement, :rapport_building]},
      {"EnergyLevelDisplay", "Energy Level Display", "Physical vitality and engagement manifestation", [:energy_level, :enthusiasm, :engagement]},
      {"DefensivePosturing", "Defensive Posturing", "Closed body language under stress", [:anxiety, :defensiveness, :stress_response]},
      {"DominanceSignaling", "Dominance Signaling", "Power and authority physical expression", [:assertiveness, :confidence, :leadership]},
      {"SubmissionIndicators", "Submission Indicators", "Deference and yielding body language", [:agreeableness, :conflict_avoidance, :humility]}
    ],
    cognitive_expression: [
      {"DetailOrientation", "Detail Orientation", "Granular vs high-level information focus", [:attention_to_detail, :thoroughness, :analytical_rigor]},
      {"ProcessingSpeedDisplay", "Processing Speed Display", "Response timing and deliberation patterns", [:processing_speed, :confidence, :analytical_depth]},
      {"QuestionAskingStyle", "Question Asking Style", "Information seeking approach and depth", [:curiosity, :analytical_thinking, :thoroughness]},
      {"ProblemDecomposition", "Problem Decomposition", "Complex issue breaking-down methodology", [:analytical_rigor, :systematic_thinking, :problem_solving]},
      {"PatternRecognitionExpression", "Pattern Recognition Expression", "Abstract connection identification", [:pattern_recognition, :abstract_thinking, :insight]},
      {"MemoryReferencePatterns", "Memory Reference Patterns", "Past experience integration frequency", [:memory_utilization, :learning_integration, :experience_valuation]},
      {"AnalogicalReasoningDisplay", "Analogical Reasoning Display", "Comparison and metaphor usage", [:abstract_thinking, :creativity, :communication_skills]},
      {"HypothesisGeneration", "Hypothesis Generation", "Speculative thinking and possibility exploration", [:creativity, :curiosity, :analytical_thinking]},
      {"DecisionSpeed", "Decision Speed", "Choice-making timeline and deliberation", [:decisiveness, :confidence, :risk_tolerance]},
      {"RiskAssessmentVerbalization", "Risk Assessment Verbalization", "Uncertainty acknowledgment patterns", [:risk_awareness, :caution, :analytical_thinking]},
      {"ConfidenceExpression", "Confidence Expression", "Certainty level communication style", [:confidence, :self_efficacy, :epistemic_humility]},
      {"AlternativeConsideration", "Alternative Consideration", "Multiple option exploration behavior", [:open_mindedness, :analytical_thinking, :thoroughness]},
      {"CommitmentLevelDisplay", "Commitment Level Display", "Decision finality and flexibility", [:decisiveness, :flexibility, :commitment]},
      {"InformationSeekingBehavior", "Information Seeking Behavior", "Additional data gathering patterns", [:curiosity, :thoroughness, :uncertainty_tolerance]},
      {"IntuitionIntegration", "Intuition Integration", "Gut feeling acknowledgment and use", [:intuition, :self_trust, :holistic_thinking]},
      {"LogicalChainPresentation", "Logical Chain Presentation", "Reasoning step-by-step exposition", [:analytical_rigor, :communication_skills, :systematic_thinking]}
    ],
    emotional_expression: [
      {"JoyExpressionIntensity", "Joy Expression Intensity", "Happiness manifestation magnitude", [:positivity, :emotional_expression, :openness]},
      {"SadnessDisplayPatterns", "Sadness Display Patterns", "Melancholy and loss expression styles", [:emotional_depth, :vulnerability, :authenticity]},
      {"AngerExpressionStyle", "Anger Expression Style", "Frustration and hostility manifestation", [:assertiveness, :emotional_control, :temperament]},
      {"FearResponseVisibility", "Fear Response Visibility", "Anxiety and threat reaction display", [:anxiety, :emotional_regulation, :self_awareness]},
      {"SurpriseReactionPatterns", "Surprise Reaction Patterns", "Unexpected event response styles", [:adaptability, :emotional_reactivity, :openness]},
      {"DisgustExpression", "Disgust Expression", "Aversion and rejection manifestation", [:sensitivity, :moral_judgment, :emotional_expression]},
      {"EmotionalRecoverySpeed", "Emotional Recovery Speed", "Return to baseline after activation", [:resilience, :emotional_regulation, :adaptability]},
      {"AffectLabeling", "Affect Labeling", "Emotion identification and articulation", [:emotional_intelligence, :self_awareness, :verbal_ability]},
      {"EmotionalContagionSusceptibility", "Emotional Contagion Susceptibility", "Others emotions adoption tendency", [:empathy, :sensitivity, :social_attunement]},
      {"MoodPersistence", "Mood Persistence", "Emotional state duration and stability", [:emotional_stability, :resilience, :temperament]},
      {"EmotionalGranularity", "Emotional Granularity", "Feeling differentiation precision", [:emotional_intelligence, :self_awareness, :introspection]},
      {"EmotionalAuthenticity", "Emotional Authenticity", "Genuine vs strategic emotion display", [:authenticity, :integrity, :social_awareness]},
      {"EmotionalLeakage", "Emotional Leakage", "Unintended feeling spillover manifestation", [:emotional_control, :self_awareness, :stress_level]},
      {"EmpathicResponseStyle", "Empathic Response Style", "Others emotion recognition and reaction", [:empathy, :compassion, :social_intelligence]}
    ],
    social_interaction: [
      {"SocialInitiationStyle", "Social Initiation Style", "Relationship and interaction starting approach", [:extraversion, :confidence, :social_skills]},
      {"ConversationMaintenance", "Conversation Maintenance", "Dialogue continuation and engagement", [:social_skills, :interest, :communication_ability]},
      {"SocialCalibration", "Social Calibration", "Appropriateness sensing and adjustment", [:social_intelligence, :adaptability, :awareness]},
      {"ConflictEngagementStyle", "Conflict Engagement Style", "Disagreement approach and handling", [:assertiveness, :conflict_tolerance, :diplomacy]},
      {"SupportOfferingBehavior", "Support Offering Behavior", "Help and assistance provision patterns", [:compassion, :helpfulness, :social_awareness]},
      {"BoundarySettingStyle", "Boundary Setting Style", "Limit establishment and enforcement", [:assertiveness, :self_respect, :clarity]},
      {"TrustBuildingApproach", "Trust Building Approach", "Relationship security development", [:reliability, :authenticity, :patience]},
      {"IntimacyRegulation", "Intimacy Regulation", "Closeness comfort and management", [:attachment_style, :vulnerability, :boundary_awareness]},
      {"LeadershipStyle", "Leadership Style", "Group guidance and direction approach", [:leadership, :confidence, :vision]},
      {"FollowershipPatterns", "Followership Patterns", "Deference and support behavior", [:agreeableness, :humility, :collaboration]},
      {"GroupContributionStyle", "Group Contribution Style", "Team participation and value addition", [:collaboration, :initiative, :team_orientation]},
      {"ConsensusBuilding", "Consensus Building", "Agreement facilitation and harmony promotion", [:diplomacy, :patience, :social_skills]},
      {"DissentExpression", "Dissent Expression", "Disagreement communication and advocacy", [:assertiveness, :courage, :independence]},
      {"SocialRoleAdaptability", "Social Role Adaptability", "Context-appropriate behavior shifting", [:adaptability, :social_intelligence, :flexibility]},
      {"GroupLoyaltyDisplay", "Group Loyalty Display", "Commitment and allegiance manifestation", [:loyalty, :commitment, :group_orientation]},
      {"SocialInfluenceTactics", "Social Influence Tactics", "Persuasion and motivation approaches", [:influence, :communication_skills, :strategic_thinking]}
    ],
    task_achievement: [
      {"TaskOrganizationStyle", "Task Organization Style", "Work structuring and planning approach", [:organization, :systematic_thinking, :planning]},
      {"EffortAllocationPatterns", "Effort Allocation Patterns", "Energy and resource distribution", [:strategic_thinking, :prioritization, :efficiency]},
      {"DeadlineResponseStyle", "Deadline Response Style", "Time pressure reaction and management", [:stress_tolerance, :time_management, :conscientiousness]},
      {"QualityStandardsDisplay", "Quality Standards Display", "Excellence criteria and expectations", [:perfectionism, :conscientiousness, :standards]},
      {"PerfectionismExpression", "Perfectionism Expression", "Flawlessness pursuit and satisfaction threshold", [:perfectionism, :self_criticism, :standards]},
      {"ProgressMonitoringStyle", "Progress Monitoring Style", "Advancement tracking and evaluation", [:conscientiousness, :attention_to_detail, :goal_orientation]},
      {"CollaborationApproach", "Collaboration Approach", "Teamwork style and cooperation patterns", [:collaboration, :openness, :communication]},
      {"IndependenceAssertion", "Independence Assertion", "Autonomous work preference display", [:independence, :self_reliance, :initiative]},
      {"SuccessCelebrationStyle", "Success Celebration Style", "Achievement acknowledgment patterns", [:positivity, :self_appreciation, :social_sharing]},
      {"FailureResponsePatterns", "Failure Response Patterns", "Setback handling and recovery approach", [:resilience, :growth_mindset, :self_compassion]},
      {"CreditAttributionStyle", "Credit Attribution Style", "Success and responsibility assignment", [:humility, :fairness, :self_awareness]},
      {"CompetitionEngagement", "Competition Engagement", "Comparative performance participation", [:competitiveness, :ambition, :drive]},
      {"MasteryPursuitDisplay", "Mastery Pursuit Display", "Skill development focus and dedication", [:growth_orientation, :persistence, :curiosity]},
      {"RecognitionSeeking", "Recognition Seeking", "Acknowledgment and validation pursuit", [:need_for_recognition, :self_esteem, :social_motivation]},
      {"StatusAwarenessExpression", "Status Awareness Expression", "Hierarchy consciousness and navigation", [:status_awareness, :ambition, :social_intelligence]},
      {"LegacyConcernDisplay", "Legacy Concern Display", "Long-term impact consideration patterns", [:future_orientation, :meaning_seeking, :generativity]}
    ],
    learning_knowledge: [
      {"InformationAbsorptionRate", "Information Absorption Rate", "Learning speed and efficiency display", [:learning_speed, :attention, :cognitive_capacity]},
      {"KnowledgeIntegrationPatterns", "Knowledge Integration Patterns", "New information synthesis approach", [:integration_ability, :connections, :depth]},
      {"CuriosityExpressionStyle", "Curiosity Expression Style", "Interest and exploration manifestation", [:curiosity, :openness, :enthusiasm]},
      {"TeachingApproach", "Teaching Approach", "Knowledge transmission and sharing style", [:communication, :patience, :generosity]},
      {"ExpertiseDemonstration", "Expertise Demonstration", "Knowledge and skill display patterns", [:confidence, :competence, :communication]},
      {"IntellectualHumilityDisplay", "Intellectual Humility Display", "Knowledge limitation acknowledgment", [:humility, :self_awareness, :openness]},
      {"LearningSourcePreferences", "Learning Source Preferences", "Information channel selection patterns", [:learning_style, :preferences, :adaptability]},
      {"KnowledgeValidationStyle", "Knowledge Validation Style", "Truth verification and fact-checking approach", [:skepticism, :rigor, :thoroughness]},
      {"ConceptTransferAbility", "Concept Transfer Ability", "Cross-domain knowledge application", [:abstraction, :flexibility, :insight]},
      {"CreativeSynthesis", "Creative Synthesis", "Novel combination and innovation generation", [:creativity, :integration, :originality]},
      {"KnowledgeSharingGenerosity", "Knowledge Sharing Generosity", "Information provision willingness", [:generosity, :helpfulness, :collaboration]},
      {"IntellectualPropertyRespect", "Intellectual Property Respect", "Attribution and credit patterns", [:ethics, :fairness, :integrity]},
      {"LearningErrorTolerance", "Learning Error Tolerance", "Mistake acceptance during acquisition", [:growth_mindset, :resilience, :self_compassion]},
      {"KnowledgeConfidenceExpression", "Knowledge Confidence Expression", "Certainty communication about facts", [:confidence, :precision, :epistemic_humility]},
      {"SpecializedKnowledgeIntegration", "Specialized Knowledge Integration", "Expert domain incorporation", [:depth, :focus, :expertise]},
      {"WisdomExpression", "Wisdom Expression", "Deep insight and understanding manifestation", [:wisdom, :experience, :perspective]}
    ],
    stress_coping: [
      {"StressRecognitionSpeed", "Stress Recognition Speed", "Pressure awareness and identification", [:self_awareness, :sensitivity, :introspection]},
      {"StressExpressionStyle", "Stress Expression Style", "Tension manifestation and communication", [:emotional_expression, :openness, :vulnerability]},
      {"CopingStrategySelection", "Coping Strategy Selection", "Pressure management approach choice", [:adaptability, :self_awareness, :resourcefulness]},
      {"SupportSeekingBehavior", "Support Seeking Behavior", "Help request patterns under stress", [:social_support, :vulnerability, :trust]},
      {"StressRecoveryPatterns", "Stress Recovery Patterns", "Restoration and recuperation approach", [:resilience, :self_care, :adaptability]},
      {"ResilienceDisplay", "Resilience Display", "Bouncing back demonstration and narrative", [:resilience, :optimism, :strength]},
      {"ProblemFocusedCoping", "Problem Focused Coping", "Direct issue resolution approach", [:problem_solving, :action_orientation, :pragmatism]},
      {"EmotionFocusedCoping", "Emotion Focused Coping", "Feeling regulation and management", [:emotional_intelligence, :self_regulation, :awareness]},
      {"MeaningMakingResponse", "Meaning Making Response", "Significance finding in adversity", [:meaning_seeking, :resilience, :perspective]},
      {"HumorAsCoping", "Humor As Coping", "Comedy and levity in stress management", [:humor, :resilience, :perspective]},
      {"SocialCopingStyle", "Social Coping Style", "Relationship-based stress management", [:social_support, :connection, :openness]},
      {"SelfCarePrioritization", "Self Care Prioritization", "Well-being maintenance behavior", [:self_awareness, :self_compassion, :balance]},
      {"AvoidanceBehaviorPatterns", "Avoidance Behavior Patterns", "Stress-inducing situation evasion tendency", [:anxiety, :avoidance, :self_protection]},
      {"GrowthMindsetExpression", "Growth Mindset Expression", "Challenge reframing and opportunity focus", [:growth_mindset, :optimism, :resilience]}
    ],
    adaptation_change: [
      {"ChangeAdaptationSpeed", "Change Adaptation Speed", "Modification adjustment timeline", [:adaptability, :flexibility, :openness]},
      {"FlexibilityExpression", "Flexibility Expression", "Behavioral adaptation demonstration", [:flexibility, :openness, :resilience]},
      {"InnovationOpenness", "Innovation Openness", "New idea reception and trial willingness", [:openness, :curiosity, :risk_tolerance]},
      {"TraditionBalance", "Tradition Balance", "Stability and change integration approach", [:stability, :tradition, :openness]},
      {"ExperimentationStyle", "Experimentation Style", "New behavior trial and exploration", [:curiosity, :risk_tolerance, :playfulness]},
      {"FeedbackIntegration", "Feedback Integration", "Correction incorporation and adjustment", [:openness, :growth_mindset, :humility]},
      {"GrowthDocumentation", "Growth Documentation", "Development tracking and narration", [:self_awareness, :reflection, :meaning]},
      {"SelfReflectionPatterns", "Self Reflection Patterns", "Introspection and analysis approach", [:introspection, :self_awareness, :depth]},
      {"IdentityEvolution", "Identity Evolution", "Self-concept change and adaptation", [:flexibility, :growth, :self_awareness]},
      {"HabitFormationStyle", "Habit Formation Style", "Routine establishment and maintenance", [:consistency, :discipline, :structure]},
      {"HabitBreakingApproach", "Habit Breaking Approach", "Pattern disruption and change method", [:flexibility, :willpower, :self_awareness]},
      {"LearningFromExperience", "Learning From Experience", "Past event integration and application", [:reflection, :wisdom, :growth]}
    ],
    creative_expressive: [
      {"ArtisticExpressionStyle", "Artistic Expression Style", "Creative outlet preference and approach", [:creativity, :aesthetics, :expression]},
      {"OriginalIdeaGeneration", "Original Idea Generation", "Innovation and novelty creation", [:creativity, :originality, :divergent_thinking]},
      {"AestheticAppreciation", "Aesthetic Appreciation", "Beauty recognition and evaluation", [:aesthetics, :sensitivity, :appreciation]},
      {"CreativeRiskTaking", "Creative Risk Taking", "Experimental and unconventional choices", [:risk_tolerance, :creativity, :courage]},
      {"InspirationSources", "Inspiration Sources", "Creative motivation recognition and use", [:openness, :awareness, :receptivity]},
      {"CreativeProcessDisplay", "Creative Process Display", "Artistic workflow and methodology", [:process_orientation, :reflection, :sharing]},
      {"ProblemReframingAbility", "Problem Reframing Ability", "Alternative perspective generation", [:creativity, :flexibility, :insight]},
      {"SynthesisCreativity", "Synthesis Creativity", "Combination and recombination skill", [:integration, :creativity, :connections]},
      {"CreativeConfidence", "Creative Confidence", "Artistic ability belief and expression", [:self_efficacy, :confidence, :expression]},
      {"CreativePersistence", "Creative Persistence", "Artistic effort continuation despite obstacles", [:persistence, :dedication, :resilience]}
    ]
  }

  def run do
    IO.puts("🧠 Generating PrismaticModalities Modules")
    IO.puts(String.duplicate("=", 50))

    base_path = Path.join([File.cwd!(), "lib", "prismatic_modalities"])

    total_count = @categories
    |> Enum.reduce(0, fn {category, modalities}, acc ->
      category_path = Path.join(base_path, to_string(category))
      File.mkdir_p!(category_path)

      Enum.each(modalities, fn {module_name, name, description, traits} ->
        generate_module(category, category_path, module_name, name, description, traits)
      end)

      acc + length(modalities)
    end)

    IO.puts("\n✅ Generated #{total_count} modality modules")
    IO.puts("Categories: #{map_size(@categories)}")
  end

  defp generate_module(category, category_path, module_name, name, description, traits) do
    category_pascal = category
    |> to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join("")

    trait_list = traits
    |> Enum.map(&":#{&1}")
    |> Enum.join(", ")

    content = """
    defmodule PrismaticModalities.#{category_pascal}.#{module_name} do
      @moduledoc \"\"\"
      #{name} Modality

      #{description}

      Category: #{category}
      Driving Traits: #{Enum.join(traits, ", ")}
      \"\"\"

      use PrismaticModalities.ModalityBehaviour

      @impl true
      def name, do: "#{name}"

      @impl true
      def category, do: :#{category}

      @impl true
      def description do
        "#{description}"
      end

      @impl true
      def driving_traits do
        [#{trait_list}]
      end

      @impl true
      def translate_traits(trait_profile, context) do
        base_level = calculate_weighted_traits(trait_profile)
        apply_context_modifier(base_level, context)
      end
    end
    """

    file_name = Macro.underscore(module_name) <> ".ex"
    file_path = Path.join(category_path, file_name)

    File.write!(file_path, content)
    IO.puts("  ✅ #{category}/#{module_name}")
  end
end

ModalityGenerator.run()
