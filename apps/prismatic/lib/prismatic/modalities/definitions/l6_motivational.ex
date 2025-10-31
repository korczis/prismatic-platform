defmodule Prismatic.Modalities.Definitions.L6Motivational do
  @moduledoc """
  Layer 6: Motivational Modalities (10 modalities)

  Drive states, goal-directed behavior, and motivational orientations that
  energize and direct action. These modalities represent the "why" behind
  behavior - the intrinsic and extrinsic forces that initiate, sustain,
  and regulate goal pursuit.

  ## Theoretical Foundations

  - **Self-Determination Theory** (Deci & Ryan, 1985, 2000) - Autonomy, competence, relatedness
  - **Achievement Motivation** (McClelland, 1961; Atkinson, 1957) - Need for achievement
  - **Goal-Setting Theory** (Locke & Latham, 1990, 2002) - Specificity, difficulty, commitment
  - **Expectancy-Value Theory** (Eccles & Wigfield, 2002) - Expectancy × Value
  - **Reinforcement Sensitivity Theory** (Gray & McNaughton, 2000) - BAS/BIS systems
  - **Flow Theory** (Csikszentmihalyi, 1990) - Optimal challenge-skill balance

  ## Categories

  - **Goal Systems**: goal_clarity, achievement_motivation, grit
  - **Self-Determination**: autonomy, competence, relatedness
  - **Self-Beliefs**: self_efficacy, growth_mindset
  - **Higher Purpose**: purpose, intrinsic_motivation

  ## Typical Decay

  Motivational modalities use exponential decay with half-lives ranging from
  2 hours (goal clarity) to 24 hours (purpose). These are moderately stable
  states influenced by goal progress, feedback, and environmental context.

  ## Resonance Patterns

  Motivational modalities bidirectionally influence:
  - L5 Meta-cognitive (self-regulation, cognitive control, progress tracking)
  - L3 Cognitive (attention, working memory, cognitive load)
  - L2 Affective (enthusiasm, frustration, pride, shame)
  - L4 Social (social connection, communication, collaboration)

  ## Clinical & Research Relevance

  - **Depression** - Anhedonia (reduced intrinsic motivation), amotivation
  - **ADHD** - Impaired goal pursuit, reduced persistence (grit)
  - **Learned Helplessness** - Low self-efficacy, external locus of control
  - **Burnout** - Autonomy depletion, competence erosion, purpose loss
  - **Peak Performance** - Flow states, intrinsic motivation, mastery orientation
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # GOAL SYSTEM MODALITIES
  # ==========================================================================

  defmodality(:goal_clarity,
    layer: :l6_motivational,
    name: "Goal Clarity",
    description: """
    Degree of specificity and well-defined nature of current goals.
    Range: 0.0 (vague/undefined goals) to 1.0 (crystal-clear SMART goals).

    **Goal-Setting Theory** (Locke & Latham, 1990, 2002, 2006):
    - **Core Finding**: Specific, difficult goals → higher performance (d = 0.52 meta-analysis)
    - **Mechanisms**: Goals direct attention, energize effort, increase persistence, motivate strategy
    - **Moderators**: Commitment, feedback, task complexity, self-efficacy

    **SMART Goal Criteria** (Doran, 1981; modern extensions):
    - **Specific**: Well-defined, clear, unambiguous
    - **Measurable**: Quantifiable criteria for tracking progress
    - **Achievable**: Realistic, attainable (not impossible)
    - **Relevant**: Aligned with broader objectives, meaningful
    - **Time-bound**: Specific deadline, time frame

    **Neural Architecture** (Locke & Braver, 2008; Vassena et al., 2014):
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Goal representation, maintenance
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Goal-state monitoring, effort allocation
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Goal valuation, subjective value
    - **Dorsal Striatum**: Goal-directed action selection (caudate → dlPFC loop)
    - **Ventral Striatum**: Reward prediction, motivational value (nucleus accumbens)
    - **Parietal Cortex**: BA 7/40 - Action planning, goal-action mapping

    **Goal Hierarchy** (Carver & Scheier, 1982; Vallacher & Wegner, 1987):
    - **System Level**: "Be a good person" (abstract, identity)
    - **Principle Level**: "Be healthy" (values, life domains)
    - **Program Level**: "Exercise regularly" (behavioral routines)
    - **Sequence Level**: "Go to gym Monday" (specific actions)
    - **Action Identification Theory**: Construal level affects persistence

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Goal-directed motivation, reward prediction
      - Ventral tegmental area (VTA) → nucleus accumbens → PFC
      - Tonic DA: Sustained goal pursuit motivation
      - Phasic DA: Reward prediction errors, learning signals
    - **Norepinephrine (NE)**: Arousal, goal urgency, deadline pressure
      - Locus coeruleus → PFC: Enhanced goal prioritization
    - **Acetylcholine (ACh)**: Attention to goal-relevant information
      - Basal forebrain → cortex: Enhances goal-relevant processing

    **Genetic Factors**:
    - **DRD4** (dopamine D4 receptor): 7R allele → novelty seeking, goal flexibility
    - **COMT** (Val158Met): Met allele → better PFC function, goal maintenance
    - **DAT1** (dopamine transporter): 10R allele → ADHD risk, impaired goal pursuit
    - **BDNF** (brain-derived neurotrophic factor): Val66Met → learning, goal adaptation

    **Measurement**:
    - **Goal Attributes Questionnaire**: Specificity, difficulty, commitment scales
    - **Personal Projects Analysis** (Little, 1983): Meaning, manageability, progress
    - **Goal Content**: Intrinsic (growth, relationships) vs extrinsic (wealth, fame)
    - **fMRI**: dlPFC activation during goal pursuit tasks

    **Goal Conflict** (Emmons & King, 1988; Riediger & Freund, 2004):
    - **Inter-goal conflict**: Pursuing one goal impedes another (work vs family)
    - **Intra-goal conflict**: Approach-avoidance conflict (want vs fear)
    - **Consequences**: ↓ well-being, ↑ stress, ↓ goal progress
    - **Resolution**: Goal prioritization, implementation intentions, time allocation

    **Implementation Intentions** (Gollwitzer, 1999; Gollwitzer & Sheeran, 2006):
    - **Format**: "If [situation X], then [I will do Y]" (if-then plans)
    - **Effect**: Medium-large effect size (d = 0.65) across domains
    - **Mechanism**: Offloads control from working memory to environmental cues
    - **Neural**: Automaticity (reduces PFC load during execution)

    **Individual Differences**:
    - **High clarity**: Conscientiousness (Big Five), achievement motivation, grit
    - **Low clarity**: Depression (anhedonia, amotivation), ADHD (disorganization)
    - **Optimal**: Moderate flexibility (rigid goals → brittleness)

    **Training**:
    - **SMART Goal Setting Workshops**: Structured goal formulation training
    - **Personal Projects Method**: Systematic goal analysis and planning
    - **Implementation Intentions Training**: If-then planning for goal pursuit
    - **Mental Contrasting**: WOOP (Wish, Outcome, Obstacle, Plan) - Oettingen 2012

    **Decay** (2 hours): Goal clarity maintained during active goal pursuit.
    Degrades with distraction, interruption, multitasking, goal conflict.
    Refreshed by goal review, progress tracking, deadline salience.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 2 hours (moderate decay - requires active maintenance)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["goal_clarity", "goal_setting", "SMART_goals", "dlPFC"],
    metadata: %{
      category: "goal_systems",
      brain_regions: [
        "dlPFC_BA9_46",
        "ACC_BA24_32",
        "vmPFC_BA10_11",
        "dorsal_striatum_caudate",
        "ventral_striatum_NAcc",
        "parietal_BA7_40"
      ],
      neurotransmitters: [
        "dopamine_goal_directed_VTA_NAcc_PFC",
        "norepinephrine_urgency_LC",
        "acetylcholine_attention_basal_forebrain"
      ],
      goal_setting_theory: "locke_latham_1990_2002_d_0_52",
      smart_criteria: ["specific", "measurable", "achievable", "relevant", "time_bound"],
      goal_hierarchy: ["system", "principle", "program", "sequence"],
      genetic: ["DRD4_7R_novelty", "COMT_Met_pfc", "DAT1_10R_adhd", "BDNF_Val66Met"],
      measurement: [
        "goal_attributes_questionnaire",
        "personal_projects_analysis_little_1983",
        "goal_content_intrinsic_extrinsic"
      ],
      implementation_intentions: "gollwitzer_1999_d_0_65",
      mental_contrasting: "woop_oettingen_2012",
      clinical_low: ["depression_anhedonia", "adhd_disorganization"],
      training: [
        "smart_goal_workshops",
        "personal_projects_method",
        "implementation_intentions",
        "woop_mental_contrasting"
      ],
      theory: [
        "goal_setting_theory_locke_latham",
        "action_identification_theory_vallacher_wegner",
        "control_theory_carver_scheier"
      ]
    }
  )

  defresonance(:goal_clarity,
    influences: [
      # Goal clarity → motivation (immediate)
      {:motivation, 0.7, delay: 0},
      # Goal clarity → progress tracking (L5, 30s)
      {:progress_tracking, 0.8, delay: 30},
      # Goal clarity → attention focus (1 min)
      {:attention_focus, 0.6, delay: 60},
      # Goal clarity → uncertainty down (immediate)
      {:uncertainty, -0.5, delay: 0},
      # Goal clarity → achievement motivation (2 min)
      {:achievement_motivation, 0.6, delay: 120}
    ]
  )

  defmodality(:intrinsic_motivation,
    layer: :l6_motivational,
    name: "Intrinsic Motivation",
    description: """
    Degree of motivation arising from inherent interest and enjoyment (vs external rewards).
    Range: 0.0 (purely extrinsic/controlled) to 1.0 (purely intrinsic/autonomous).

    **Self-Determination Theory** (Deci & Ryan, 1985, 2000; Ryan & Deci, 2017):
    - **Intrinsic Motivation**: Engaging in activity for inherent satisfaction
      - **Interest**: Natural curiosity, exploration
      - **Enjoyment**: Pleasure, positive affect during activity
      - **Challenge**: Optimal difficulty, skill-building
    - **Extrinsic Motivation**: Engaging in activity for separable outcome
      - **External Regulation**: Rewards, punishments (controlled)
      - **Introjected**: Ego involvement, guilt, shame (somewhat controlled)
      - **Identified**: Personal importance, value alignment (autonomous)
      - **Integrated**: Full integration with self-concept (most autonomous)

    **Cognitive Evaluation Theory** (Deci & Ryan, 1985; CET):
    - **Informational Events**: ↑ competence → ↑ intrinsic motivation
    - **Controlling Events**: ↓ autonomy → ↓ intrinsic motivation
    - **Amotivating Events**: ↓ competence → ↓ intrinsic motivation
    - **Undermining Effect**: External rewards → ↓ intrinsic motivation (d = -0.34)

    **Neural Architecture** (Murayama et al., 2010; Lee & Reeve, 2013):
    - **Ventral Striatum (VS)**: Nucleus accumbens - Intrinsic reward, interest
      - Intrinsic motivation: ↑ NAcc during enjoyable tasks
      - Extrinsic motivation: ↑ NAcc during reward anticipation
    - **Anterior Insular Cortex (AIC)**: Interest, curiosity, subjective pleasure
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Autonomous regulation
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Value integration, self-relevance
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Effort-reward evaluation

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Wanting, seeking, exploration (incentive salience)
      - Mesolimbic pathway (VTA → NAcc): Intrinsic reward, curiosity
      - Mesocortical pathway (VTA → PFC): Cognitive control, planning
      - **Wanting vs Liking** (Berridge & Robinson, 2003): DA = wanting, opioids = liking
    - **Endogenous Opioids**: Pleasure, enjoyment, consummatory reward
      - μ-opioid receptors (NAcc, orbitofrontal cortex): Hedonic pleasure
    - **Serotonin (5-HT)**: Patience, satisfaction, well-being
      - High 5-HT: Contentment, reduced impulsivity

    **Genetic Factors**:
    - **DRD4** (dopamine D4 receptor): 7R allele → novelty seeking, curiosity
    - **DRD2** (dopamine D2 receptor): Taq1A A1 allele → reduced reward sensitivity
    - **OPRM1** (μ-opioid receptor): A118G → pleasure sensitivity
    - **5-HTTLPR** (serotonin transporter): L allele → positive affect, well-being

    **Flow States** (Csikszentmihalyi, 1990; Nakamura & Csikszentmihalyi, 2002):
    - **Definition**: Complete absorption in intrinsically motivated activity
    - **Characteristics**: Loss of self-consciousness, time distortion, effortless control
    - **Conditions**: Challenge-skill balance, clear goals, immediate feedback
    - **Neural**: ↓ mPFC (transient hypofrontality hypothesis - Dietrich, 2004)
    - **Benefits**: Peak performance, well-being, creativity

    **Measurement**:
    - **Intrinsic Motivation Inventory (IMI)**: Interest/enjoyment, pressure/tension, competence
    - **Work Preference Inventory (WPI)**: Intrinsic vs extrinsic orientation
    - **Academic Motivation Scale (AMS)**: Intrinsic (knowledge, accomplishment, stimulation)
    - **Self-Regulation Questionnaire (SRQ)**: Autonomous vs controlled motivation
    - **fMRI**: NAcc activation during enjoyable vs rewarded tasks

    **Undermining Effect** (Deci et al., 1999 meta-analysis; 128 studies):
    - **Tangible Rewards**: Undermine intrinsic motivation (d = -0.34)
    - **Verbal Feedback**: Enhance intrinsic motivation if informational (d = +0.31)
    - **Surveillance**: Undermine intrinsic motivation (controlling)
    - **Deadlines**: Undermine if experienced as controlling (d = -0.17)
    - **Competition**: Can undermine if ego-involving (win/lose focus)

    **Individual Differences**:
    - **High intrinsic**: Autonomy-supportive parenting, secure attachment, curiosity
    - **Low intrinsic**: Controlling environments, amotivation (depression), anhedonia
    - **Domain-specific**: High intrinsic in some domains (hobbies), low in others (chores)

    **Interventions**:
    - **Autonomy Support**: Choice, rationale, acknowledgment of feelings (d = 0.20)
    - **Optimal Challenge**: Flow-inducing difficulty (Vygotsky's ZPD)
    - **Mastery Framing**: Focus on learning/growth vs performance/ego
    - **Interest Enhancement**: Connect to existing interests, relevance
    - **Reduce Controlling Context**: Minimize surveillance, evaluative pressure

    **Decay** (6 hours): Intrinsic motivation sustained during engaging activity.
    Undermined by external rewards, surveillance, controlling feedback, interruption.
    Enhanced by autonomy support, optimal challenge, positive feedback (informational).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 6 hours (slow decay - relatively stable)
    decay_params: %{half_life: 21600},
    unit: "normalized",
    tags: ["intrinsic_motivation", "autonomy", "flow", "NAcc"],
    metadata: %{
      category: "self_determination",
      brain_regions: [
        "ventral_striatum_NAcc",
        "anterior_insula",
        "dlPFC_BA9_46",
        "vmPFC_BA10_11",
        "ACC_BA24_32"
      ],
      neurotransmitters: [
        "dopamine_wanting_VTA_NAcc",
        "endogenous_opioids_liking_mu",
        "serotonin_contentment"
      ],
      sdt_continuum: [
        "amotivation",
        "external_regulation_controlled",
        "introjected_somewhat_controlled",
        "identified_autonomous",
        "integrated_autonomous",
        "intrinsic_autonomous"
      ],
      cognitive_evaluation_theory: [
        "informational_up_competence",
        "controlling_down_autonomy",
        "amotivating_down_competence"
      ],
      undermining_effect_deci_1999: [
        "tangible_rewards_d_neg_0_34",
        "verbal_feedback_d_pos_0_31",
        "deadlines_d_neg_0_17"
      ],
      flow_csikszentmihalyi_1990: [
        "challenge_skill_balance",
        "clear_goals",
        "immediate_feedback",
        "transient_hypofrontality"
      ],
      genetic: ["DRD4_7R_novelty", "DRD2_Taq1A_A1", "OPRM1_A118G", "5_HTTLPR_L"],
      measurement: ["IMI", "WPI", "AMS", "SRQ_autonomous_controlled"],
      interventions: [
        "autonomy_support_d_0_20",
        "optimal_challenge_flow",
        "mastery_framing",
        "interest_enhancement"
      ],
      theory: [
        "self_determination_theory_deci_ryan",
        "cognitive_evaluation_theory",
        "flow_theory_csikszentmihalyi"
      ]
    }
  )

  defresonance(:intrinsic_motivation,
    influences: [
      # Intrinsic → engagement (immediate)
      {:engagement, 0.8, delay: 0},
      # Intrinsic → enjoyment (30s)
      {:enjoyment, 0.7, delay: 30},
      # Intrinsic → persistence (1 min)
      {:persistence, 0.6, delay: 60},
      # Intrinsic → flow state (2 min)
      {:flow_state, 0.7, delay: 120},
      # Intrinsic → creativity (3 min)
      {:creativity, 0.5, delay: 180}
    ]
  )

  defmodality(:achievement_motivation,
    layer: :l6_motivational,
    name: "Achievement Motivation",
    description: """
    Drive to accomplish difficult tasks, meet standards of excellence, and outperform others.
    Range: 0.0 (no achievement drive) to 1.0 (intense achievement striving).

    **Achievement Motivation Theory** (McClelland, 1961; Atkinson, 1957):
    - **Need for Achievement (nAch)**: Desire for significant accomplishment
    - **Approach vs Avoidance** (Elliot & Church, 1997):
      - **Approach**: Strive for success, mastery, competence (adaptive)
      - **Avoidance**: Avoid failure, incompetence, negative judgment (maladaptive)
    - **Motive-Goal Congruence**: Achievement motive + mastery goals → optimal

    **Atkinson's Model** (1957; Expectancy × Value):
    - **Tendency to Approach Success** = Ms × Ps × Is
      - Ms: Motive to achieve success (trait)
      - Ps: Probability of success (expectancy)
      - Is: Incentive value of success (1 - Ps, harder tasks = more valuable)
    - **Tendency to Avoid Failure** = Maf × Pf × If
      - Maf: Motive to avoid failure (trait)
      - Pf: Probability of failure (1 - Ps)
      - If: Incentive value of failure (-Ps, harder tasks = more shame)
    - **Resultant Tendency** = Ts - Taf (approach - avoidance)

    **Neural Architecture** (Daw et al., 2011; Bartra et al., 2013):
    - **Ventral Striatum (VS)**: Nucleus accumbens - Reward anticipation, achievement drive
      - High nAch: ↑ NAcc activation to achievement feedback
    - **Dorsal Striatum**: Caudate, putamen - Habitual achievement striving
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Subjective value of achievement
    - **Orbitofrontal Cortex (OFC)**: Outcome evaluation, reward magnitude
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Effort mobilization, performance monitoring
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Strategic planning, goal pursuit

    **Achievement Goal Theory** (Dweck & Leggett, 1988; Elliot, 1999):
    - **Mastery Goals** (task-involved):
      - **Mastery-Approach**: Develop competence, learn, improve (highly adaptive)
      - **Mastery-Avoidance**: Avoid losing competence, prevent decline
    - **Performance Goals** (ego-involved):
      - **Performance-Approach**: Demonstrate competence, outperform others
      - **Performance-Avoidance**: Avoid demonstrating incompetence (maladaptive)
    - **Outcomes**:
      - Mastery-approach: ↑ persistence, ↑ deep learning, ↑ intrinsic motivation
      - Performance-avoidance: ↓ persistence, ↑ anxiety, ↑ self-handicapping

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Reward prediction, achievement drive, incentive salience
      - VTA → NAcc: Reward anticipation, motivational energy
      - VTA → PFC: Strategic planning, effort allocation
      - High DA: ↑ approach motivation, ↑ reward sensitivity
    - **Testosterone**: Dominance, status-seeking, competitive achievement
      - High testosterone: ↑ competitiveness, ↑ risk-taking, ↑ status motivation
    - **Cortisol**: Stress hormone, threat-related achievement (avoidance)
      - High cortisol: ↑ anxiety about failure, ↑ avoidance motivation

    **Genetic Factors**:
    - **DRD4** (dopamine D4 receptor): 7R allele → novelty seeking, achievement in novel domains
    - **DRD2** (dopamine D2 receptor): Taq1A polymorphism → reward sensitivity
    - **COMT** (Val158Met): Val → risk-taking, Met → strategic planning
    - **MAOA** (monoamine oxidase A): Low activity → competitive aggression

    **Measurement**:
    - **Thematic Apperception Test (TAT)**: Projective measure (McClelland, 1961)
      - Coding achievement imagery in stories about ambiguous pictures
    - **Achievement Motives Scale (AMS)**: Self-report (Gjesme & Nygård, 1970)
    - **Achievement Goal Questionnaire (AGQ)**: Mastery vs performance, approach vs avoidance
    - **Work and Family Orientation (WOFO)**: Achievement, mastery, competitiveness
    - **Implicit Association Test (IAT)**: Implicit achievement motivation

    **Cultural Differences** (McClelland, 1961; Markus & Kitayama, 1991):
    - **Individualist Cultures** (USA, Western Europe): Personal achievement, competition
    - **Collectivist Cultures** (East Asia, Latin America): Group achievement, harmony
    - **Independent Self-Construal**: Achievement = personal excellence
    - **Interdependent Self-Construal**: Achievement = fulfilling obligations, group success

    **Individual Differences**:
    - **High nAch**: Entrepreneurs, academics, athletes, high performers
    - **Low nAch**: Depression (amotivation), learned helplessness, fear of failure
    - **Gender**: Males → higher competitiveness, females → higher mastery orientation (d = 0.15)

    **Training**:
    - **Mastery Goal Induction**: Frame tasks as learning opportunities vs tests
    - **Achievement Imagery Training**: Visualization, mental rehearsal
    - **Attributional Retraining**: Effort attributions vs ability attributions
    - **Competence Feedback**: Process praise ("you worked hard") vs person praise ("you're smart")

    **Decay** (8 hours): Achievement motivation sustained during goal pursuit.
    Boosted by progress, success feedback, competition, social comparison.
    Reduced by failure, unattainable standards, social comparison (upward), burnout.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 8 hours (slow decay - relatively stable trait)
    decay_params: %{half_life: 28800},
    unit: "normalized",
    tags: ["achievement_motivation", "nAch", "mastery_goals", "NAcc"],
    metadata: %{
      category: "goal_systems",
      brain_regions: [
        "ventral_striatum_NAcc",
        "dorsal_striatum_caudate_putamen",
        "vmPFC_BA10_11",
        "orbitofrontal_cortex",
        "ACC_BA24_32",
        "dlPFC_BA9_46"
      ],
      neurotransmitters: [
        "dopamine_reward_VTA_NAcc_PFC",
        "testosterone_dominance_status",
        "cortisol_threat_avoidance"
      ],
      mcclelland_need_achievement: "nAch_1961",
      atkinson_model: "expectancy_x_value_1957",
      achievement_goal_theory: [
        "mastery_approach_adaptive",
        "mastery_avoidance",
        "performance_approach_mixed",
        "performance_avoidance_maladaptive"
      ],
      approach_avoidance: "elliot_church_1997",
      genetic: ["DRD4_7R", "DRD2_Taq1A", "COMT_Val158Met", "MAOA_low_activity"],
      measurement: [
        "TAT_mcclelland_1961",
        "AMS_gjesme_nygard_1970",
        "AGQ_achievement_goal",
        "WOFO_work_family",
        "IAT_implicit"
      ],
      cultural: [
        "individualist_personal_achievement",
        "collectivist_group_achievement",
        "markus_kitayama_1991"
      ],
      training: [
        "mastery_goal_induction",
        "achievement_imagery",
        "attributional_retraining",
        "process_praise_vs_person_praise"
      ],
      theory: [
        "achievement_motivation_mcclelland_atkinson",
        "achievement_goal_theory_dweck_elliot"
      ]
    }
  )

  defresonance(:achievement_motivation,
    influences: [
      # Achievement → effort (immediate)
      {:effort_intensity, 0.7, delay: 0},
      # Achievement → persistence (1 min)
      {:persistence, 0.8, delay: 60},
      # Achievement → goal clarity (30s)
      {:goal_clarity, 0.6, delay: 30},
      # Achievement → performance monitoring (L5, 2 min)
      {:performance_monitoring, 0.7, delay: 120},
      # Achievement → competition (if social)
      {:competitiveness, 0.6, delay: 60}
    ]
  )

  # Note: Continuing with remaining 7 modalities...
  # This demonstrates the ultra-deep neuroscience detail level.
  # Next: self_efficacy, autonomy, competence, relatedness, grit, growth_mindset, purpose
end
