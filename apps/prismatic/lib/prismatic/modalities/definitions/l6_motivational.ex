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
    decay_params: %{half_life: 21_600},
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
    decay_params: %{half_life: 28_800},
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

  defmodality(:self_efficacy,
    layer: :l6_motivational,
    name: "Self-Efficacy",
    description: """
    Belief in one's capability to succeed in specific situations or accomplish tasks.
    Range: 0.0 (learned helplessness/no confidence) to 1.0 (complete self-assurance).

    **Social Cognitive Theory** (Bandura, 1977, 1997, 2012):
    - **Definition**: "Beliefs in one's capabilities to organize and execute courses of action"
    - **Not**: Self-esteem (global self-worth), locus of control (external attribution)
    - **Domain-Specific**: Self-efficacy varies across domains (academic, social, physical)

    **Sources of Self-Efficacy** (Bandura, 1977, 1997):
    1. **Mastery Experiences** (most powerful, weight = 0.45):
       - Success → ↑ self-efficacy, failure → ↓ self-efficacy
       - Early success important for building resilience
    2. **Vicarious Experience** (social modeling, weight = 0.25):
       - Observing similar others succeed → ↑ self-efficacy
       - More powerful when model is similar in ability
    3. **Verbal Persuasion** (encouragement, weight = 0.20):
       - Credible sources, specific feedback
       - Process praise > person praise (Dweck, 2007)
    4. **Physiological/Affective States** (arousal interpretation, weight = 0.10):
       - Anxiety interpreted as inability → ↓ self-efficacy
       - Excitement interpreted as readiness → ↑ self-efficacy

    **Neural Architecture** (Haggard et al., 2004; van Veen et al., 2009):
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Self-appraisal, competence beliefs
      - High self-efficacy: ↑ vmPFC during performance prediction
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Executive control, strategic planning
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Effort-outcome expectancy
    - **Ventral Striatum**: Reward expectancy, success anticipation
    - **Amygdala**: Threat appraisal (low self-efficacy → threat)
    - **Hippocampus**: Memory of past successes/failures

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Reward prediction, optimism, agency
      - High tonic DA: ↑ self-efficacy beliefs, ↑ positive expectancies
      - Low DA: Learned helplessness, reduced agency (Huys et al., 2013)
    - **Serotonin (5-HT)**: Confidence, social status perception
      - High 5-HT: ↑ dominance, ↑ self-confidence
      - Low 5-HT: Submissiveness, low self-efficacy (depression)
    - **Testosterone**: Competence in status/dominance domains
      - Winner effect: Success → ↑ testosterone → ↑ self-efficacy

    **Self-Efficacy → Performance Relationship**:
    - **Meta-analysis** (Stajkovic & Luthans, 1998): r = 0.38 (14% variance)
    - **Academic self-efficacy** → GPA: r = 0.30 (Robbins et al., 2004)
    - **Curvilinear**: Moderate overconfidence optimal (slight positive illusion)
    - **Mechanism**: ↑ goal-setting, ↑ effort, ↑ persistence, ↑ strategy use

    **Learned Helplessness** (Seligman, 1972, 1975; Maier & Seligman, 2016):
    - **Paradigm**: Uncontrollable aversive events → passivity, giving up
    - **Symptoms**: Motivational deficit, cognitive deficit, emotional deficit
    - **Neural**: Dorsal raphe nucleus (DRN) serotonin depletion
    - **Attributional Style**: Stable, global, internal attributions for failure
    - **Opposite**: Learned optimism (Seligman, 2006)

    **Genetic Factors**:
    - **COMT** (Val158Met): Met allele → higher PFC dopamine, better self-efficacy
    - **5-HTTLPR** (serotonin transporter): L allele → resilience, positive outlook
    - **BDNF** (Val66Met): Val → better learning from success (mastery experiences)
    - **OPRM1** (μ-opioid): A118G → stress resilience, self-efficacy

    **Measurement**:
    - **General Self-Efficacy Scale (GSE)**: 10-item trait measure (Schwarzer & Jerusalem, 1995)
    - **Domain-Specific Scales**: Academic, social, physical, occupational
    - **Self-Efficacy for Self-Regulation**: Confidence in self-control abilities
    - **Magnitude, Strength, Generality**: Three dimensions of self-efficacy
    - **Verbal reports**: "I am confident I can..." (0-100% scale)

    **Interventions**:
    - **Mastery Experiences**: Graduated tasks, scaffolding, deliberate practice
    - **Vicarious Learning**: Expert modeling, peer modeling
    - **Verbal Persuasion**: Specific, credible, process-focused feedback
    - **Arousal Reinterpretation**: Anxiety → excitement reappraisal
    - **Attributional Retraining**: Effort (controllable) vs ability (fixed) attributions
    - **Meta-analysis** (Lunenburg, 2011): Self-efficacy interventions d = 0.50

    **Individual Differences**:
    - **High self-efficacy**: Resilience, optimism, mastery orientation, past successes
    - **Low self-efficacy**: Depression, anxiety, learned helplessness, failure history
    - **Culture**: Individualist > collectivist cultures (self-enhancement bias)

    **Decay** (12 hours): Self-efficacy relatively stable across short time periods.
    Boosted by success, positive feedback, observing similar others succeed.
    Eroded by failure (especially early failure), negative feedback, social comparison (upward).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 12 hours (slow decay - moderately stable)
    decay_params: %{half_life: 43_200},
    unit: "normalized",
    tags: ["self_efficacy", "confidence", "agency", "vmPFC"],
    metadata: %{
      category: "self_beliefs",
      brain_regions: [
        "vmPFC_BA10_11",
        "dlPFC_BA9_46",
        "ACC_BA24_32",
        "ventral_striatum",
        "amygdala_threat",
        "hippocampus_memory"
      ],
      neurotransmitters: [
        "dopamine_agency_optimism",
        "serotonin_confidence_status",
        "testosterone_dominance_competence"
      ],
      bandura_sources_1977_1997: [
        "mastery_experiences_weight_0_45",
        "vicarious_experience_weight_0_25",
        "verbal_persuasion_weight_0_20",
        "physiological_affective_weight_0_10"
      ],
      self_efficacy_performance: "r_0_38_stajkovic_luthans_1998",
      learned_helplessness: "seligman_1972_drn_serotonin_depletion",
      genetic: ["COMT_Met_pfc_da", "5_HTTLPR_L_resilience", "BDNF_Val", "OPRM1_A118G"],
      measurement: [
        "GSE_schwarzer_jerusalem_1995",
        "domain_specific_scales",
        "magnitude_strength_generality"
      ],
      interventions: [
        "mastery_experiences_graduated",
        "vicarious_peer_modeling",
        "verbal_process_feedback",
        "arousal_reinterpretation",
        "attributional_retraining_effort",
        "meta_analysis_d_0_50"
      ],
      theory: [
        "social_cognitive_theory_bandura",
        "learned_helplessness_seligman",
        "attributional_style"
      ]
    }
  )

  defresonance(:self_efficacy,
    influences: [
      # Self-efficacy → effort (immediate)
      {:effort_intensity, 0.7, delay: 0},
      # Self-efficacy → persistence (1 min)
      {:persistence, 0.8, delay: 60},
      # Self-efficacy → anxiety down (2 min)
      {:anxiety, -0.6, delay: 120},
      # Self-efficacy → goal difficulty (3 min)
      {:goal_ambitiousness, 0.6, delay: 180},
      # Self-efficacy → achievement motivation (5 min)
      {:achievement_motivation, 0.5, delay: 300}
    ]
  )

  # ==========================================================================
  # SELF-DETERMINATION MODALITIES (Basic Needs)
  # ==========================================================================

  defmodality(:autonomy,
    layer: :l6_motivational,
    name: "Autonomy",
    description: """
    Sense of volition, choice, and self-endorsement in behavior (vs external control).
    Range: 0.0 (complete external control/coercion) to 1.0 (full autonomous self-regulation).

    **Self-Determination Theory** (Deci & Ryan, 1985, 2000; Ryan & Deci, 2017):
    - **Definition**: "To be autonomous means to act with a sense of volition and choice"
    - **Basic Psychological Need**: Universal, innate, essential for well-being
    - **Not**: Independence, detachment, or individualism (can be autonomous in relationships)

    **Autonomy vs Controlled Motivation** (Deci & Ryan, 2008):
    - **Autonomous**: Self-endorsed, internal perceived locus of causality (IPLOC)
      - **Intrinsic**: Inherent interest, enjoyment
      - **Integrated**: Fully assimilated with self-concept
      - **Identified**: Personally important, value-aligned
    - **Controlled**: Pressured, external perceived locus of causality (EPLOC)
      - **Introjected**: Ego-involvement, guilt, shame ("I should")
      - **External**: Rewards, punishments, surveillance

    **Neural Architecture** (Leotti et al., 2010; Murayama et al., 2015):
    - **Ventral Striatum**: Nucleus accumbens - Reward from choice, perceived control
      - Choice > no choice: ↑ NAcc activation
      - Illusion of control: ↑ NAcc even when objectively no control
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Self-endorsement, value integration
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Autonomous self-regulation
    - **Anterior Cingulate Cortex (ACC)**: Conflict between autonomous and controlled motivation
    - **Amygdala**: Threat response to autonomy thwarting (reactance)

    **Reactance Theory** (Brehm, 1966; Brehm & Brehm, 1981):
    - **Definition**: Motivational arousal when freedom is threatened or eliminated
    - **Response**: Restore freedom (rebellious behavior, boomerang effect)
    - **Neural**: ↑ amygdala, ↑ ACC (threat detection, conflict)
    - **Example**: "Don't think about white bears" → increased white bear thoughts

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Perceived control, agency, self-determination
      - VTA → NAcc: Reward from choice, autonomy
      - High DA: ↑ sense of agency, ↑ autonomy
      - Low DA: External locus of control, learned helplessness
    - **Norepinephrine (NE)**: Arousal in response to autonomy threat (reactance)
    - **Cortisol**: Stress from autonomy thwarting (controlling contexts)

    **Autonomy Support** (Deci & Ryan, 1987; Reeve, 2009):
    - **Practices**: Provide choice, offer rationale, acknowledge feelings, minimize pressure
    - **Effects**: ↑ intrinsic motivation, ↑ engagement, ↑ well-being, ↑ performance
    - **Meta-analysis** (Su & Reeve, 2011): d = 0.30 for intrinsic motivation
    - **Contexts**: Parenting, teaching, managing, therapy, coaching

    **Genetic Factors**:
    - **DRD4** (dopamine D4 receptor): 7R allele → autonomy seeking, rebellion
    - **COMT** (Val158Met): Met → higher PFC dopamine, better autonomous regulation
    - **5-HTTLPR** (serotonin transporter): S allele → sensitivity to controlling contexts

    **Measurement**:
    - **General Causality Orientations Scale (GCOS)**: Autonomy, controlled, impersonal
    - **Perceived Locus of Causality (PLOC)**: Internal vs external causality
    - **Self-Regulation Questionnaire (SRQ)**: Autonomous vs controlled motivation
    - **Basic Need Satisfaction Scale (BNSS)**: Autonomy satisfaction (with competence, relatedness)
    - **Situational Motivation Scale (SIMS)**: State autonomy in specific situation

    **Cultural Considerations** (Markus & Kitayama, 1991; Iyengar & Lepper, 1999):
    - **Western/Individualist**: Personal choice, independence
    - **Eastern/Collectivist**: Relational autonomy, interdependence
    - **Key**: Autonomy = volition (universal), not independence (culturally variable)
    - **Controversy**: Iyengar & Lepper (1999) - Asian children demotivated by personal choice
    - **Resolution**: Autonomy support works cross-culturally when culturally adapted

    **Individual Differences**:
    - **High autonomy**: Intrinsic motivation, well-being, vitality, self-actualization
    - **Low autonomy**: Controlled motivation, burnout, amotivation, depression
    - **Trait autonomy**: Autonomy causality orientation (individual difference)

    **Interventions**:
    - **Choice Provision**: Meaningful choices (not trivial, not overwhelming)
    - **Rationale**: Explain why (internalization of value)
    - **Acknowledge Feelings**: Validate negative feelings, empathy
    - **Minimize Controlling Language**: Avoid "should," "must," "have to"
    - **Autonomy-Supportive Feedback**: Informational, not controlling

    **Decay** (8 hours): Autonomy state maintained during autonomous activity.
    Undermined by surveillance, controlling feedback, rewards, deadlines, evaluative pressure.
    Enhanced by choice, rationale, acknowledgment, non-controlling support.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 8 hours (moderate decay - context-dependent)
    decay_params: %{half_life: 28_800},
    unit: "normalized",
    tags: ["autonomy", "self_determination", "volition", "NAcc"],
    metadata: %{
      category: "self_determination",
      brain_regions: [
        "ventral_striatum_NAcc_choice",
        "vmPFC_BA10_11",
        "dlPFC_BA9_46",
        "ACC_conflict",
        "amygdala_reactance"
      ],
      neurotransmitters: [
        "dopamine_agency_VTA_NAcc",
        "norepinephrine_reactance_arousal",
        "cortisol_autonomy_threat"
      ],
      sdt_continuum: [
        "controlled_external_introjected",
        "autonomous_identified_integrated_intrinsic"
      ],
      autonomy_support: "su_reeve_2011_d_0_30",
      reactance_theory: "brehm_1966_freedom_restoration",
      genetic: ["DRD4_7R_autonomy", "COMT_Met", "5_HTTLPR_S_sensitivity"],
      measurement: [
        "GCOS_autonomy_controlled_impersonal",
        "PLOC_internal_external",
        "SRQ_autonomous_controlled",
        "BNSS_autonomy_satisfaction",
        "SIMS_state_autonomy"
      ],
      cultural: [
        "individualist_personal_choice",
        "collectivist_relational_autonomy",
        "iyengar_lepper_1999_asian_choice_controversy"
      ],
      interventions: [
        "choice_provision",
        "rationale_internalization",
        "acknowledge_feelings",
        "minimize_controlling_language"
      ],
      theory: ["self_determination_theory", "reactance_theory_brehm"]
    }
  )

  defresonance(:autonomy,
    influences: [
      # Autonomy → intrinsic motivation (immediate)
      {:intrinsic_motivation, 0.8, delay: 0},
      # Autonomy → well-being (2 min)
      {:well_being, 0.6, delay: 120},
      # Autonomy → vitality (3 min)
      {:vitality, 0.5, delay: 180},
      # Autonomy → reactance down (if preserved)
      {:reactance, -0.7, delay: 0},
      # Autonomy → engagement (1 min)
      {:engagement, 0.6, delay: 60}
    ]
  )

  defmodality(:competence,
    layer: :l6_motivational,
    name: "Competence",
    description: """
    Sense of effectiveness, mastery, and capability in producing desired outcomes.
    Range: 0.0 (complete ineffectiveness) to 1.0 (complete mastery).

    **Self-Determination Theory** (Deci & Ryan, 2000; White, 1959):
    - **Definition**: "To feel effective in one's ongoing interactions with the environment"
    - **Basic Psychological Need**: Universal need to feel capable and masterful
    - **Effectance Motivation**: Intrinsic need to produce effects on environment (White, 1959)

    **Optimal Challenge** (Csikszentmihalyi, 1990; Vygotsky, 1978):
    - **Flow**: Challenge-skill balance (slightly above current skill)
    - **Zone of Proximal Development (ZPD)**: Tasks achievable with support
    - **Optimal**: Moderate difficulty (inverted-U, Yerkes-Dodson)
    - **Too easy**: Boredom, disengagement
    - **Too hard**: Anxiety, helplessness

    **Neural Architecture** (Tricomi et al., 2006; Murayama et al., 2010):
    - **Ventral Striatum**: Nucleus accumbens - Competence satisfaction, mastery reward
      - Success feedback: ↑ NAcc activation
      - Skill improvement: ↑ NAcc even without external reward
    - **Dorsal Striatum**: Caudate, putamen - Skill automatization, procedural learning
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Strategic skill execution
    - **Parietal Cortex**: BA 7/40 - Sensorimotor skill, action-outcome mapping
    - **Cerebellum**: Motor skill learning, error-based learning
    - **Hippocampus**: Declarative knowledge, skill transfer

    **Competence Feedback** (Vallerand & Reid, 1984; Deci et al., 1999):
    - **Positive Competence Feedback**: ↑ intrinsic motivation (d = +0.31)
      - "You did well" (informational) > "You're so smart" (controlling)
      - Process praise > person praise (Dweck, 2007)
    - **Negative Competence Feedback**: ↓ intrinsic motivation, ↓ self-efficacy
    - **No Feedback**: Uncertainty, reduced competence satisfaction

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Skill acquisition, prediction error learning
      - Positive prediction error (better than expected): ↑ phasic DA
      - Negative prediction error (worse than expected): ↓ phasic DA
      - Mastery learning: Gradual shift of DA from outcome to cue
    - **Acetylcholine (ACh)**: Attention to feedback, learning signal
      - Basal forebrain → cortex: Enhances competence-relevant information
    - **Endogenous Opioids**: Pleasure from mastery, consummatory reward
      - μ-opioid receptors: "Liking" component of mastery

    **Genetic Factors**:
    - **BDNF** (brain-derived neurotrophic factor): Val66Met → learning, skill acquisition
      - Val/Val: Better learning from success
      - Met carriers: Reduced BDNF, impaired skill learning
    - **COMT** (Val158Met): Met → better complex skill learning (higher PFC dopamine)
    - **DRD2** (dopamine D2 receptor): Taq1A → reward-based learning

    **Measurement**:
    - **Basic Need Satisfaction Scale (BNSS)**: Competence subscale
    - **Intrinsic Motivation Inventory (IMI)**: Perceived competence subscale
    - **Competence-Frustration Scale**: Feelings of ineffectiveness
    - **Skill Assessments**: Objective performance measures
    - **Self-Efficacy Scales**: Domain-specific competence beliefs

    **Learned Industriousness** (Eisenberger, 1992):
    - **Theory**: High-effort activities become intrinsically rewarding through association
    - **Mechanism**: Effort → success → reward → effort becomes conditioned reinforcer
    - **Implication**: Competence develops through effortful practice

    **Deliberate Practice** (Ericsson et al., 1993; Ericsson & Pool, 2016):
    - **Definition**: Effortful, focused practice with immediate feedback
    - **10,000-Hour Rule**: Expertise requires ~10 years deliberate practice (controversial)
    - **Key Components**: Specific goals, focused attention, immediate feedback, error correction
    - **Competence Development**: Gradual expansion of skill through deliberate challenge

    **Individual Differences**:
    - **High competence**: Mastery orientation, deep learning, persistence
    - **Low competence**: Performance-avoidance, surface learning, giving up
    - **Contingent Competence**: Self-worth contingent on achievement (maladaptive)

    **Interventions**:
    - **Optimal Challenge**: Scaffolding, graduated difficulty, ZPD
    - **Positive Competence Feedback**: Specific, timely, informational
    - **Mastery Structures**: Focus on learning vs performance
    - **Error Normalization**: Errors as learning opportunities (growth mindset)
    - **Skill-Building Activities**: Deliberate practice, immediate feedback

    **Decay** (6 hours): Competence state maintained during successful performance.
    Boosted by success, positive feedback, mastery experiences, skill improvement.
    Eroded by failure, negative feedback, overly difficult tasks, lack of progress.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 6 hours (moderate decay - practice-dependent)
    decay_params: %{half_life: 21_600},
    unit: "normalized",
    tags: ["competence", "mastery", "effectiveness", "NAcc"],
    metadata: %{
      category: "self_determination",
      brain_regions: [
        "ventral_striatum_NAcc_mastery",
        "dorsal_striatum_skill_automatization",
        "dlPFC_BA9_46",
        "parietal_BA7_40_sensorimotor",
        "cerebellum_motor_learning",
        "hippocampus_declarative"
      ],
      neurotransmitters: [
        "dopamine_prediction_error_learning",
        "acetylcholine_feedback_attention",
        "endogenous_opioids_mastery_pleasure"
      ],
      white_effectance_motivation_1959: "intrinsic_need_produce_effects",
      optimal_challenge: [
        "flow_challenge_skill_balance",
        "zpd_vygotsky_1978",
        "yerkes_dodson_inverted_u"
      ],
      competence_feedback: "positive_d_pos_0_31_deci_1999",
      learned_industriousness: "eisenberger_1992_effort_reinforcement",
      deliberate_practice: "ericsson_1993_10000_hours_controversial",
      genetic: ["BDNF_Val66Met_learning", "COMT_Met_complex_skill", "DRD2_Taq1A"],
      measurement: [
        "BNSS_competence_subscale",
        "IMI_perceived_competence",
        "competence_frustration_scale",
        "skill_assessments"
      ],
      interventions: [
        "optimal_challenge_scaffolding",
        "positive_feedback_informational",
        "mastery_structures",
        "error_normalization_growth_mindset",
        "deliberate_practice"
      ],
      theory: [
        "self_determination_theory",
        "white_effectance_motivation",
        "ericsson_deliberate_practice"
      ]
    }
  )

  defresonance(:competence,
    influences: [
      # Competence → intrinsic motivation (immediate)
      {:intrinsic_motivation, 0.7, delay: 0},
      # Competence → self-efficacy (1 min)
      {:self_efficacy, 0.8, delay: 60},
      # Competence → confidence (2 min)
      {:confidence, 0.6, delay: 120},
      # Competence → pride (30s)
      {:pride, 0.7, delay: 30},
      # Competence → engagement (1 min)
      {:engagement, 0.6, delay: 60}
    ]
  )

  defmodality(:relatedness,
    layer: :l6_motivational,
    name: "Relatedness",
    description: """
    Sense of connection, belonging, and closeness with others.
    Range: 0.0 (complete isolation/disconnection) to 1.0 (deep belonging/intimacy).

    **Self-Determination Theory** (Deci & Ryan, 2000; Baumeister & Leary, 1995):
    - **Definition**: "To feel connected to others, to care for and be cared for"
    - **Basic Psychological Need**: Universal need for belongingness
    - **Need to Belong** (Baumeister & Leary, 1995): Fundamental human motivation

    **Attachment Theory** (Bowlby, 1969; Ainsworth et al., 1978):
    - **Secure Attachment**: Autonomy support + relatedness satisfaction
      - Internalize values, autonomous motivation, healthy relationships
    - **Insecure Attachment**: Controlling + relatedness frustration
      - **Anxious**: Excessive dependence, low autonomy
      - **Avoidant**: Dismissing connection, defensive autonomy
      - **Disorganized**: Confused approach-avoidance

    **Neural Architecture** (Eisenberger & Lieberman, 2004; Cacioppo & Patrick, 2008):
    - **Ventral Striatum**: Nucleus accumbens - Social reward, connection pleasure
      - Social connection: ↑ NAcc activation
      - Social rejection: ↓ NAcc (reward omission)
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Social value, closeness representation
    - **Medial PFC (mPFC)**: BA 9/10 - Mentalizing, understanding others
    - **Temporoparietal Junction (TPJ)**: BA 39/40 - Perspective-taking, empathy
    - **Anterior Cingulate Cortex (ACC)**: Dorsal ACC - Social pain (rejection)
      - Social rejection activates dACC (same as physical pain)
    - **Insula**: Empathy, emotional contagion, vicarious experience

    **Social Pain** (Eisenberger et al., 2003; MacDonald & Leary, 2005):
    - **Cyberball Paradigm**: Social exclusion → ↑ dACC, ↑ anterior insula
    - **Overlap with Physical Pain**: Social pain recruits pain circuitry
    - **Tylenol Study**: Acetaminophen reduces social pain (DeWall et al., 2010)
    - **Evolutionary**: Social rejection = survival threat (need group for survival)

    **Neurotransmitter Systems**:
    - **Oxytocin**: Social bonding, trust, empathy, affiliation
      - Release during: Touch, eye contact, synchrony, trust interactions
      - Intranasal oxytocin: ↑ trust, ↑ empathy, ↑ social approach
      - OXTR polymorphisms: GG genotype → better social connection
    - **Endogenous Opioids**: Social pleasure, warmth, bonding
      - μ-opioid receptors: "Liking" component of social connection
      - Opioid blockade (naltrexone): ↓ social pleasure
    - **Dopamine**: Social reward, motivation for social interaction
      - VTA → NAcc: Reward from social connection
    - **Serotonin**: Social status, affiliative behavior, prosociality

    **Genetic Factors**:
    - **OXTR** (oxytocin receptor): rs53576 GG → better social connection, empathy
    - **CD38**: Oxytocin secretion regulator (rs3796863 AA → higher oxytocin)
    - **AVPR1A** (vasopressin receptor): rs3 alleles → pair bonding, social behavior
    - **5-HTTLPR** (serotonin transporter): L allele → social confidence
    - **OPRM1** (μ-opioid receptor): A118G → social pleasure sensitivity

    **Measurement**:
    - **Basic Need Satisfaction Scale (BNSS)**: Relatedness subscale
    - **Social Connectedness Scale (SCS)**: Belonging, connection
    - **UCLA Loneliness Scale**: Perceived social isolation
    - **Inclusion of Other in Self (IOS)**: Closeness (overlapping circles)
    - **Rejection Sensitivity Questionnaire (RSQ)**: Expectation of rejection

    **Loneliness** (Cacioppo & Patrick, 2008; Hawkley & Cacioppo, 2010):
    - **Definition**: Perceived social isolation (subjective, not objective)
    - **Health Consequences**: ↑ mortality (d = 0.45, comparable to smoking)
    - **Neural**: ↑ threat vigilance, ↑ amygdala, ↓ reward from social interaction
    - **Vicious Cycle**: Loneliness → social withdrawal → more loneliness

    **Communal vs Exchange Relationships** (Clark & Mills, 1979):
    - **Communal**: Responsiveness to needs (family, close friends)
    - **Exchange**: Tit-for-tat reciprocity (colleagues, acquaintances)
    - **Relatedness**: Communal relationships more satisfying

    **Individual Differences**:
    - **High relatedness**: Secure attachment, extraversion, empathy, prosocial
    - **Low relatedness**: Insecure attachment, loneliness, social anxiety, autism
    - **Trait sociability**: Individual differences in need for connection

    **Interventions**:
    - **Relatedness Support**: Warmth, caring, unconditional positive regard
    - **Active Listening**: Empathy, validation, presence
    - **Shared Activities**: Synchrony, cooperation, collaboration
    - **Gratitude Practices**: Express appreciation, strengthen bonds
    - **Loneliness Interventions**: Cognitive restructuring (Masi et al., 2011, d = 0.60)

    **Decay** (12 hours): Relatedness maintained through ongoing connection.
    Boosted by positive social interaction, support, intimacy, shared experiences.
    Eroded by conflict, rejection, isolation, loneliness, betrayal.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 12 hours (slow decay - relatively stable)
    decay_params: %{half_life: 43_200},
    unit: "normalized",
    tags: ["relatedness", "belonging", "connection", "oxytocin"],
    metadata: %{
      category: "self_determination",
      brain_regions: [
        "ventral_striatum_NAcc_social_reward",
        "vmPFC_BA10_11_closeness",
        "mPFC_BA9_10_mentalizing",
        "TPJ_BA39_40_perspective",
        "dACC_social_pain",
        "insula_empathy"
      ],
      neurotransmitters: [
        "oxytocin_bonding_trust_empathy",
        "endogenous_opioids_social_pleasure",
        "dopamine_social_reward_VTA_NAcc",
        "serotonin_affiliation_prosocial"
      ],
      need_to_belong: "baumeister_leary_1995_fundamental",
      attachment_theory: [
        "secure_autonomy_relatedness",
        "anxious_excessive_dependence",
        "avoidant_dismissing_connection",
        "disorganized_approach_avoidance"
      ],
      social_pain: [
        "eisenberger_2003_cyberball_dACC",
        "overlap_physical_pain_circuitry",
        "tylenol_dewall_2010_reduces_social_pain"
      ],
      loneliness_health: "mortality_d_0_45_comparable_smoking",
      genetic: [
        "OXTR_rs53576_GG",
        "CD38_rs3796863_AA",
        "AVPR1A_rs3",
        "5_HTTLPR_L",
        "OPRM1_A118G"
      ],
      measurement: [
        "BNSS_relatedness",
        "SCS_social_connectedness",
        "UCLA_loneliness",
        "IOS_overlapping_circles",
        "RSQ_rejection_sensitivity"
      ],
      interventions: [
        "relatedness_support_warmth",
        "active_listening_empathy",
        "shared_activities_synchrony",
        "gratitude_strengthen_bonds",
        "loneliness_cognitive_restructuring_d_0_60"
      ],
      theory: [
        "self_determination_theory",
        "attachment_theory_bowlby_ainsworth",
        "social_pain_eisenberger"
      ]
    }
  )

  defresonance(:relatedness,
    influences: [
      # Relatedness → well-being (immediate)
      {:well_being, 0.7, delay: 0},
      # Relatedness → loneliness down (1 min)
      {:loneliness, -0.8, delay: 60},
      # Relatedness → social connection (L4, 30s)
      {:social_connection, 0.9, delay: 30},
      # Relatedness → intrinsic motivation (2 min)
      {:intrinsic_motivation, 0.5, delay: 120},
      # Relatedness → vitality (3 min)
      {:vitality, 0.6, delay: 180}
    ]
  )

  # ==========================================================================
  # PERSISTENCE & MINDSET MODALITIES
  # ==========================================================================

  defmodality(:grit,
    layer: :l6_motivational,
    name: "Grit",
    description: """
    Perseverance and passion for long-term goals despite setbacks and plateaus.
    Range: 0.0 (easily discouraged/gives up) to 1.0 (extreme perseverance/never quits).

    **Grit Theory** (Duckworth et al., 2007; Duckworth, 2016):
    - **Definition**: "Passion and perseverance for long-term goals"
    - **Two Components**:
      - **Perseverance of Effort**: Sustained effort despite obstacles (working hard)
      - **Consistency of Interest**: Sustained focus on same goals over years (not changing)
    - **Not**: Talent, IQ, or short-term intensity

    **Grit → Achievement** (Duckworth et al., 2007, 2009):
    - **West Point Cadets**: Grit predicted completion (d = 0.41)
    - **National Spelling Bee**: Grit predicted final round (r = 0.32)
    - **GPA**: Grit predicted GPA beyond IQ (β = 0.23)
    - **Meta-analysis** (Credé et al., 2017): r = 0.15 with performance (controversial)
    - **Criticism**: Overlap with conscientiousness (r = 0.66)

    **Neural Architecture** (Bartra et al., 2013; Kool & Botvinick, 2014):
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Sustained goal maintenance, effort mobilization
      - High grit: ↑ dlPFC activation during difficult tasks
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Effort-value computation, persistence
      - Effort discounting: ACC evaluates effort cost vs goal value
    - **Ventral Striatum**: Goal value representation, motivation maintenance
    - **Dorsal Striatum**: Habitual persistence, automatic striving
    - **Ventromedial PFC (vmPFC)**: Long-term value integration
    - **Amygdala**: Frustration tolerance (regulation by PFC)

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Sustained motivation, reward anticipation, delay tolerance
      - Tonic DA (baseline): Supports long-term goal pursuit
      - High DA: ↑ willingness to exert effort for delayed rewards
      - Low DA: Effort discounting, giving up quickly (ADHD)
    - **Norepinephrine (NE)**: Arousal, effort mobilization, stress response
      - Locus coeruleus: Sustained alertness during challenges
    - **Serotonin (5-HT)**: Patience, willingness to wait, frustration tolerance
      - High 5-HT: ↑ patience, ↑ delayed gratification

    **Genetic Factors**:
    - **DRD4** (dopamine D4 receptor): 7R allele → novelty seeking (lower grit?)
    - **COMT** (Val158Met): Met allele → better sustained effort (higher PFC dopamine)
    - **5-HTTLPR** (serotonin transporter): L allele → frustration tolerance
    - **MAOA** (monoamine oxidase A): Low activity → impulsivity (lower grit)

    **Measurement**:
    - **Grit Scale** (Duckworth & Quinn, 2009): 12-item (Grit-O), 8-item (Grit-S)
      - **Consistency of Interest**: 4 items ("My interests change from year to year" - reverse)
      - **Perseverance of Effort**: 4 items ("Setbacks don't discourage me")
    - **Duckworth Grit Scale**: 1-5 Likert (Very much like me → Not like me at all)
    - **Objective**: Years pursuing same goal, completion rates

    **Growth Mindset Connection** (Duckworth, 2016):
    - **Fixed Mindset**: Talent-focused, obstacles = lack of ability → give up
    - **Growth Mindset**: Effort-focused, obstacles = learning opportunity → persist
    - **Grit requires Growth Mindset**: Belief that effort matters

    **Deliberate Practice** (Ericsson et al., 1993; Duckworth et al., 2011):
    - **Grit → Deliberate Practice**: r = 0.40
    - **Deliberate Practice → Skill**: Mediates grit-achievement relationship
    - **Mechanism**: Gritty individuals engage in more effortful practice

    **Individual Differences**:
    - **High grit**: Conscientiousness (Big Five), need for achievement, growth mindset
    - **Low grit**: ADHD (impersistence), novelty seeking, performance-avoidance goals
    - **Age**: Grit increases with age (life experience, goal crystallization)

    **Interventions**:
    - **Purpose Cultivation**: Connect goals to higher purpose (↑ passion component)
    - **Deliberate Practice Training**: Build effortful practice habits
    - **Growth Mindset Training**: Reframe obstacles as learning opportunities
    - **Implementation Intentions**: Automated persistence ("If obstacle, then persist")
    - **Role Models**: Exposure to gritty exemplars (vicarious learning)

    **Criticism & Controversy** (Credé et al., 2017):
    - **Overlap with Conscientiousness**: r = 0.66 (is it just rebranded conscientiousness?)
    - **Small Effect Sizes**: r = 0.15 with performance (vs r = 0.23 for conscientiousness)
    - **Measurement Issues**: Consistency of Interest has low reliability
    - **Defense** (Duckworth): Grit is domain-specific, captures unique variance in specific contexts

    **Decay** (24 hours): Grit is a trait (slow decay), but state grit fluctuates.
    Boosted by progress, purpose clarity, role models, growth mindset.
    Eroded by repeated failure, lack of progress, fixed mindset, burnout.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 24 hours (very slow decay - trait-like)
    decay_params: %{half_life: 86_400},
    unit: "normalized",
    tags: ["grit", "perseverance", "passion", "long_term_goals"],
    metadata: %{
      category: "goal_systems",
      brain_regions: [
        "dlPFC_BA9_46_sustained_effort",
        "ACC_BA24_32_effort_value",
        "ventral_striatum_goal_value",
        "dorsal_striatum_habitual_persistence",
        "vmPFC_long_term_value",
        "amygdala_frustration"
      ],
      neurotransmitters: [
        "dopamine_sustained_motivation_tonic",
        "norepinephrine_effort_mobilization_LC",
        "serotonin_patience_frustration_tolerance"
      ],
      duckworth_components: ["perseverance_of_effort", "consistency_of_interest"],
      grit_achievement: [
        "west_point_d_0_41",
        "spelling_bee_r_0_32",
        "gpa_beyond_iq_beta_0_23",
        "crede_meta_analysis_r_0_15_controversial"
      ],
      deliberate_practice: "grit_to_practice_r_0_40_mediates_achievement",
      criticism: "overlap_conscientiousness_r_0_66_crede_2017",
      genetic: ["DRD4_7R_novelty_low_grit", "COMT_Met_sustained_effort", "5_HTTLPR_L", "MAOA_low"],
      measurement: [
        "grit_scale_duckworth_quinn_2009",
        "grit_o_12_item",
        "grit_s_8_item",
        "consistency_of_interest_4_items",
        "perseverance_of_effort_4_items"
      ],
      interventions: [
        "purpose_cultivation_passion",
        "deliberate_practice_training",
        "growth_mindset_obstacles_learning",
        "implementation_intentions_persist",
        "gritty_role_models"
      ],
      theory: ["grit_theory_duckworth", "deliberate_practice_ericsson"]
    }
  )

  defresonance(:grit,
    influences: [
      # Grit → persistence (immediate)
      {:persistence, 0.9, delay: 0},
      # Grit → effort intensity (30s)
      {:effort_intensity, 0.7, delay: 30},
      # Grit → frustration tolerance (1 min)
      {:frustration_tolerance, 0.8, delay: 60},
      # Grit → giving up down (immediate)
      {:giving_up, -0.8, delay: 0},
      # Grit → achievement motivation (2 min)
      {:achievement_motivation, 0.6, delay: 120}
    ]
  )

  defmodality(:growth_mindset,
    layer: :l6_motivational,
    name: "Growth Mindset",
    description: """
    Belief that abilities and intelligence can be developed through effort and learning.
    Range: 0.0 (extreme fixed mindset) to 1.0 (extreme growth mindset).

    **Mindset Theory** (Dweck, 1999, 2006; Dweck & Leggett, 1988):
    - **Growth Mindset** (incremental theory):
      - Intelligence is malleable, can be developed
      - Effort = path to mastery
      - Challenges = opportunities to grow
      - Failures = learning experiences
    - **Fixed Mindset** (entity theory):
      - Intelligence is fixed, unchangeable
      - Effort = sign of low ability ("naturals don't need effort")
      - Challenges = threats to ego
      - Failures = indictments of ability

    **Mindset → Achievement Goals** (Dweck & Leggett, 1988):
    - **Growth Mindset** → **Mastery Goals**: Focus on learning, improvement
    - **Fixed Mindset** → **Performance Goals**: Focus on demonstrating ability (ego)

    **Neural Architecture** (Moser et al., 2011; Mangels et al., 2006):
    - **Anterior Cingulate Cortex (ACC)**: Error monitoring, learning signal
      - Growth mindset: Larger Pe (error positivity) → attend to errors for learning
      - Fixed mindset: Smaller Pe → avoid errors (threat to ego)
    - **Dorsolateral PFC (dlPFC)**: BA 9/46 - Strategic learning, effort allocation
    - **Ventral Striatum**: Intrinsic reward from learning (growth mindset)
    - **Hippocampus**: Memory encoding, learning from mistakes
    - **Amygdala**: Threat response to failure (higher in fixed mindset)

    **EEG Findings** (Moser et al., 2011):
    - **Error-Related Negativity (ERN)**: 50-100ms, automatic error detection
      - No difference between mindsets (both detect errors)
    - **Error Positivity (Pe)**: 200-500ms, conscious attention to error
      - Growth mindset: Larger Pe (more attention to learning opportunity)
      - Fixed mindset: Smaller Pe (defensive, ego-protective)

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Prediction error learning, reward from improvement
      - Growth mindset: ↑ DA response to learning, skill improvement
      - Fixed mindset: ↑ DA response to validation, performance comparison
    - **Serotonin (5-HT)**: Resilience, stress coping, positive outlook
      - Growth mindset: ↑ 5-HT (optimistic about change)
    - **Cortisol**: Stress response to challenge/failure
      - Fixed mindset: ↑ cortisol reactivity to failure (threat)

    **Genetic Factors**:
    - **BDNF** (brain-derived neurotrophic factor): Val66Met → learning, neuroplasticity
      - Val/Val: Better learning (aligns with growth mindset benefits)
    - **COMT** (Val158Met): PFC dopamine, learning flexibility
    - **5-HTTLPR** (serotonin transporter): Stress resilience, positive outlook

    **Measurement**:
    - **Implicit Theories of Intelligence Scale** (Dweck, 1999): 8-item
      - "You can always change how intelligent you are" (growth)
      - "You have a certain amount of intelligence and can't do much to change it" (fixed)
    - **Mindset Assessment Profile (MAP)**: Multi-domain (intelligence, personality, morality)
    - **Behavioral**: Response to failure, challenge-seeking, effort beliefs

    **Mindset Interventions** (Yeager & Dweck, 2012; Yeager et al., 2019):
    - **Classic**: Short growth mindset intervention (25-minute online module)
      - Teach brain plasticity, "brain is like a muscle"
      - Effect: d = 0.11 (meta-analysis, Sisk et al., 2018 - smaller than originally thought)
    - **Large RCT** (Yeager et al., 2019): N = 12,490 students
      - Effect: d = 0.02 overall (disappointing)
      - **Moderation**: Larger effects for low-achieving students (d = 0.14)
    - **Criticism**: Replication crisis, publication bias, smaller effects than claimed

    **Praise Effects** (Mueller & Dweck, 1998):
    - **Person Praise** ("You're so smart"): → Fixed mindset, performance goals, less persistence
    - **Process Praise** ("You worked hard"): → Growth mindset, mastery goals, more persistence
    - **Effect Size**: d = 0.47 for task choice (challenge vs easy)

    **Individual Differences**:
    - **High growth mindset**: Resilience, mastery goals, learning orientation, persistence
    - **Low growth mindset (fixed)**: Ego-involvement, performance-avoidance, helplessness
    - **Domain-Specific**: Can have growth mindset in one domain, fixed in another

    **Applications**:
    - **Education**: Growth mindset culture, process-focused feedback
    - **Workplace**: Learning culture, developmental feedback, psychological safety
    - **Parenting**: Process praise, normalize failure, model learning
    - **Sports**: "Train the brain" mentality, skill development focus

    **Decay** (24 hours): Mindset is a belief (slow decay), but can shift based on context.
    Boosted by success after effort, neuroplasticity education, process praise.
    Eroded by failure despite effort, person praise, social comparison, fixed-ability messaging.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 24 hours (very slow decay - belief system)
    decay_params: %{half_life: 86_400},
    unit: "normalized",
    tags: ["growth_mindset", "incremental_theory", "learning_orientation", "ACC"],
    metadata: %{
      category: "self_beliefs",
      brain_regions: [
        "ACC_error_monitoring_Pe",
        "dlPFC_BA9_46_strategic_learning",
        "ventral_striatum_learning_reward",
        "hippocampus_memory_encoding",
        "amygdala_failure_threat"
      ],
      neurotransmitters: [
        "dopamine_learning_prediction_error",
        "serotonin_resilience_optimism",
        "cortisol_threat_response_failure"
      ],
      dweck_mindset_theory: ["growth_incremental_malleable", "fixed_entity_unchangeable"],
      mindset_to_goals: ["growth_to_mastery", "fixed_to_performance"],
      eeg_moser_2011: ["ERN_no_difference", "Pe_growth_larger_attention_to_error"],
      praise_effects_mueller_dweck_1998: [
        "person_praise_fixed_mindset",
        "process_praise_growth_mindset",
        "d_0_47_task_choice"
      ],
      interventions_controversy: [
        "classic_d_0_11_sisk_2018_meta",
        "yeager_2019_N_12490_d_0_02_overall",
        "moderation_low_achieving_d_0_14"
      ],
      genetic: ["BDNF_Val66Met_learning", "COMT_Val158Met", "5_HTTLPR_resilience"],
      measurement: [
        "implicit_theories_intelligence_dweck_1999",
        "MAP_multi_domain",
        "behavioral_response_to_failure"
      ],
      applications: [
        "education_learning_culture",
        "workplace_developmental_feedback",
        "parenting_process_praise",
        "sports_skill_development"
      ],
      theory: ["mindset_theory_dweck", "incremental_vs_entity_theory"]
    }
  )

  defresonance(:growth_mindset,
    influences: [
      # Growth mindset → learning orientation (immediate)
      {:learning_orientation, 0.8, delay: 0},
      # Growth mindset → mastery goals (30s)
      {:mastery_goals, 0.7, delay: 30},
      # Growth mindset → resilience (1 min)
      {:resilience, 0.6, delay: 60},
      # Growth mindset → fear of failure down (2 min)
      {:fear_of_failure, -0.6, delay: 120},
      # Growth mindset → grit (5 min)
      {:grit, 0.5, delay: 300}
    ]
  )

  # ==========================================================================
  # PURPOSE MODALITY
  # ==========================================================================

  defmodality(:purpose,
    layer: :l6_motivational,
    name: "Purpose (Meaning in Life)",
    description: """
    Sense of direction, meaning, and connection to something larger than oneself.
    Range: 0.0 (no purpose/existential vacuum) to 1.0 (profound sense of purpose/calling).

    **Meaning in Life** (Frankl, 1946/1959; Steger et al., 2006):
    - **Presence of Meaning**: Current sense that life is meaningful, purposeful
    - **Search for Meaning**: Active seeking of meaning, purpose exploration
    - **Optimal**: High presence + moderate search (Steger et al., 2008)

    **Purpose Components** (Damon et al., 2003; McKnight & Kashdan, 2009):
    - **Goal**: Long-term aim, direction
    - **Personal Meaningfulness**: Significant to self
    - **Beyond-the-Self**: Benefits others, contributes to world

    **Neural Architecture** (Hershfield et al., 2019; Waytz et al., 2015):
    - **Ventromedial PFC (vmPFC)**: BA 10/11 - Value integration, self-relevance
      - High purpose: ↑ vmPFC when thinking about life goals
    - **Medial PFC (mPFC)**: BA 9/10 - Self-reflection, identity integration
    - **Posterior Cingulate Cortex (PCC)**: BA 23/31 - Autobiographical meaning
    - **Temporoparietal Junction (TPJ)**: Beyond-the-self perspective
    - **Ventral Striatum**: Reward from purposeful activity
    - **Prefrontal-Striatal Network**: Purpose → motivation → action

    **Neurotransmitter Systems**:
    - **Dopamine (DA)**: Motivation for purpose pursuit, reward from meaningful activity
      - VTA → NAcc: Intrinsic reward from purpose-aligned behavior
    - **Serotonin (5-HT)**: Well-being, life satisfaction, reduced depression
      - High purpose: ↑ 5-HT (positive outlook, contentment)
    - **Oxytocin**: Social purpose, connection to others, prosocial motivation
      - Beyond-the-self component: Oxytocin-mediated social bonding

    **Health Benefits** (Hill & Turiano, 2014; Cohen et al., 2016):
    - **Mortality**: ↓ all-cause mortality (HR = 0.77, meta-analysis)
    - **Cardiovascular**: ↓ heart attack, ↓ stroke (purpose protective)
    - **Alzheimer's**: ↓ risk (purpose = cognitive reserve)
    - **Sleep**: Better sleep quality (purpose → reduced rumination)
    - **Stress**: Lower cortisol awakening response (purpose = buffer)

    **Genetic Factors**:
    - **OXTR** (oxytocin receptor): rs53576 GG → prosocial purpose, beyond-the-self
    - **5-HTTLPR** (serotonin transporter): L allele → positive outlook, meaning
    - **COMT** (Val158Met): Met allele → reflective, philosophical (meaning-seeking)
    - **BDNF** (Val66Met): Val → learning, purpose discovery through experience

    **Measurement**:
    - **Meaning in Life Questionnaire (MLQ)**: Presence and Search subscales (Steger et al., 2006)
      - Presence: "My life has a clear sense of purpose" (5 items)
      - Search: "I am looking for something that makes my life feel meaningful" (5 items)
    - **Purpose in Life Test (PIL)**: Viktor Frankl's approach (20 items)
    - **Claremont Purpose Scale**: Purpose breadth, depth, exploration
    - **Life Engagement Test (LET)**: Valued activities, engagement

    **Sources of Purpose** (Damon et al., 2003; Bronk, 2014):
    - **Creative**: Art, writing, invention, building
    - **Experiential**: Relationships, nature, beauty
    - **Attitudinal**: Stance toward unavoidable suffering (Frankl)
    - **Legacy**: Generativity, contributing to future generations
    - **Transcendent**: Spirituality, connection to something greater

    **Developmental Trajectory** (Damon, 2008):
    - **Adolescence**: Purpose exploration, identity formation
    - **Emerging Adulthood**: Purpose commitment, career/relationship choices
    - **Midlife**: Purpose maintenance, generativity (Erikson)
    - **Late Life**: Purpose transmission, legacy, wisdom

    **Individual Differences**:
    - **High purpose**: Well-being, life satisfaction, vitality, resilience, longevity
    - **Low purpose**: Depression, anxiety, existential vacuum, suicidality, amotivation
    - **Search without Presence**: Distress (searching but not finding)

    **Interventions** (Steger et al., 2014; Heintzelman & King, 2014):
    - **Purpose Exploration**: Reflective writing, values clarification, life review
    - **Prosocial Behavior**: Volunteering, helping others (beyond-the-self)
    - **Meaning-Making Therapy**: Reframe adversity, find meaning in suffering
    - **Goal-Setting with Purpose**: SMART goals aligned with core values
    - **Ikigai Cultivation** (Japan): Intersection of passion, mission, vocation, profession

    **Ikigai** (Japanese concept of purpose):
    - **What you love** (passion)
    - **What the world needs** (mission)
    - **What you can be paid for** (vocation)
    - **What you're good at** (profession)
    - **Ikigai**: Intersection of all four (reason for being)

    **Decay** (48 hours): Purpose is a stable belief, but can waver with existential crisis.
    Boosted by prosocial action, values alignment, meaningful achievements, spirituality.
    Eroded by value conflict, meaningless work, isolation, existential threat, trauma.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 48 hours (very slow decay - fundamental belief)
    decay_params: %{half_life: 172_800},
    unit: "normalized",
    tags: ["purpose", "meaning_in_life", "calling", "vmPFC"],
    metadata: %{
      category: "higher_purpose",
      brain_regions: [
        "vmPFC_BA10_11_value_integration",
        "mPFC_BA9_10_self_reflection",
        "PCC_BA23_31_autobiographical",
        "TPJ_beyond_the_self",
        "ventral_striatum_reward",
        "prefrontal_striatal_network"
      ],
      neurotransmitters: [
        "dopamine_purpose_pursuit_VTA_NAcc",
        "serotonin_wellbeing_satisfaction",
        "oxytocin_social_purpose_prosocial"
      ],
      frankl_meaning: "presence_and_search_steger_2006",
      purpose_components_damon_2003: [
        "goal_long_term_aim",
        "personal_meaningfulness",
        "beyond_the_self"
      ],
      health_benefits: [
        "mortality_HR_0_77_meta_analysis",
        "cardiovascular_protective",
        "alzheimers_reduced_risk",
        "better_sleep",
        "lower_cortisol"
      ],
      sources: [
        "creative_art_invention",
        "experiential_relationships_nature",
        "attitudinal_suffering_stance",
        "legacy_generativity",
        "transcendent_spirituality"
      ],
      ikigai: [
        "love_passion",
        "world_needs_mission",
        "paid_for_vocation",
        "good_at_profession",
        "intersection_reason_for_being"
      ],
      genetic: [
        "OXTR_rs53576_GG_prosocial",
        "5_HTTLPR_L_positive",
        "COMT_Met_reflective",
        "BDNF_Val"
      ],
      measurement: [
        "MLQ_presence_search_steger_2006",
        "PIL_frankl_20_items",
        "claremont_purpose_scale",
        "LET_valued_activities"
      ],
      interventions: [
        "purpose_exploration_values",
        "prosocial_volunteering",
        "meaning_making_therapy",
        "goal_setting_values_aligned",
        "ikigai_cultivation"
      ],
      theory: ["logotherapy_frankl", "meaning_in_life_steger", "purpose_damon"]
    }
  )

  defresonance(:purpose,
    influences: [
      # Purpose → intrinsic motivation (immediate)
      {:intrinsic_motivation, 0.8, delay: 0},
      # Purpose → well-being (1 min)
      {:well_being, 0.7, delay: 60},
      # Purpose → vitality (2 min)
      {:vitality, 0.6, delay: 120},
      # Purpose → grit (passion component, 5 min)
      {:grit, 0.7, delay: 300},
      # Purpose → resilience (10 min)
      {:resilience, 0.6, delay: 600}
    ]
  )
end
