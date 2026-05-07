defmodule Prismatic.Modalities.Definitions.L11Existential do
  @moduledoc """
  Layer 11: Existential Modalities (8 modalities)

  Existential cognition - purpose, meaning, values, authenticity, and existential concerns.
  These modalities represent higher-order meaning-making processes involved in understanding
  one's existence, purpose, and place in the world.

  ## Theoretical Foundations

  - **Existential Psychology** (Frankl, 1959; Yalom, 1980)
    - Search for meaning, purpose, authenticity
    - Existential givens: Death, freedom, isolation, meaninglessness
    - Logotherapy: Meaning-centered psychotherapy
  - **Self-Determination Theory (SDT)** (Deci & Ryan, 2000)
    - Autonomy, competence, relatedness needs
    - Intrinsic vs extrinsic motivation
  - **Terror Management Theory (TMT)** (Greenberg et al., 1986)
    - Death awareness → cultural worldview, self-esteem defense
    - Mortality salience paradigm
  - **Meaning in Life (MIL)** (Steger et al., 2006)
    - Presence of meaning: Current sense of meaning
    - Search for meaning: Active pursuit of purpose
    - Comprehension, purpose, significance

  ## Neural Architecture

  - **Default Mode Network (DMN)**: Self-referential processing, meaning-making
    - **Medial PFC (mPFC)**: Self-reflection, personal values
    - **Posterior Cingulate Cortex (PCC)**: Autobiographical memory, self-continuity
    - **Temporal Poles**: Semantic personal knowledge
  - **Ventromedial PFC (vmPFC)**: Value representation, personal significance
    - Damage → impaired values, meaning, moral judgment
  - **Anterior Cingulate Cortex (ACC)**: Existential distress, conflict
    - Subgenual ACC (sgACC): Depression, hopelessness, meaninglessness
  - **Insula**: Interoception, existential anxiety, authentic self-awareness

  ## Categories

  - **Meaning & Purpose**: meaning_in_life, sense_of_purpose, existential_fulfillment
  - **Values & Authenticity**: personal_values, authenticity, moral_identity
  - **Existential Concerns**: death_awareness, existential_anxiety

  ## Typical Decay

  Existential modalities use exponential decay with half-lives ranging from
  60 minutes (existential anxiety) to 180 minutes (meaning in life, values).
  Existential states are relatively stable but degrade with existential threats,
  trauma, loss, and prolonged meaninglessness.

  ## Resonance Patterns

  Existential modalities bidirectionally influence:
  - L6 Motivational (intrinsic motivation, goal pursuit, self-actualization)
  - L5 Meta-cognitive (self-reflection, identity, narrative self)
  - L8 Temporal (future orientation, prospection, legacy)
  - L12 Transcendent (peak experiences, self-transcendence, spirituality)

  ## Clinical & Research Relevance

  - **Existential Vacuum** (Frankl) - Meaninglessness, boredom, apathy
  - **Depression** - Loss of meaning, hopelessness, suicidal ideation
  - **Anxiety Disorders** - Existential anxiety, death anxiety, uncertainty
  - **PTSD** - Shattered worldview, loss of meaning, betrayal of values
  - **Terminal Illness** - Search for meaning, death acceptance, legacy
  - **Midlife Crisis** - Re-evaluation of purpose, values, mortality awareness
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # MEANING & PURPOSE MODALITIES
  # ==========================================================================

  defmodality(:meaning_in_life,
    layer: :l11_existential,
    name: "Meaning in Life (Purpose and Significance)",
    description: """
    Sense that life has meaning, purpose, and significance; coherent life narrative.
    Range: 0.0 (complete meaninglessness) to 1.0 (profound sense of meaning).

    **Meaning in Life (MIL)** (Steger et al., 2006; Frankl, 1959):

    - **Three Pillars of Meaning** (George & Park, 2016):
      - **Comprehension**: Life makes sense, coherent narrative
      - **Purpose**: Long-term goals, direction, "why" of existence
      - **Significance**: Life matters, has value, contributes to something larger
    - **Presence of Meaning**: Current sense of meaning (have it)
    - **Search for Meaning**: Active pursuit of purpose (seeking it)
    - **Dissociation**: Can have high presence, low search (satisfied)

    **Frankl's Logotherapy** (Frankl, 1959):

    - **Will to Meaning**: Primary human motivation (not pleasure/power)
    - **Sources of Meaning**:
      - **Creative**: Work, accomplishment, contribution
      - **Experiential**: Love, beauty, nature, connection
      - **Attitudinal**: How we face unavoidable suffering
    - **Tragic Optimism**: Find meaning despite pain, guilt, death
    - **Existential Vacuum**: Meaninglessness → boredom, apathy, addiction

    **Neural Architecture** (Waytz et al., 2015; Bzdok et al., 2016):

    - **Default Mode Network (DMN)**: Meaning-making, self-referential processing
      - **Medial PFC (mPFC)**: BA 10/32 - Self-reflection, personal meaning
      - **Posterior Cingulate Cortex (PCC)**: Autobiographical memory, self-continuity
      - **Temporal Poles**: Semantic personal knowledge, life story
      - DMN activation during rest, mind-wandering, meaning-making

    - **Ventromedial PFC (vmPFC)**: Personal significance, value
      - Damage → impaired sense of meaning, values, purpose
      - Elliott et al. (2000): vmPFC lesion → "my life has no meaning"

    - **Anterior Cingulate Cortex (ACC)**: Existential distress
      - Subgenual ACC (sgACC): Depression, hopelessness, meaninglessness
      - sgACC hyperactivity → depression (Mayberg et al., 1999)

    - **Hippocampus**: Autobiographical memory, life narrative coherence
      - Construct coherent life story (past → present → future)

    **Neurotransmitter Systems**:

    - **Serotonin**: Mood, meaning, well-being
      - Low 5-HT (depression) → meaninglessness, hopelessness
      - SSRIs → ↑ meaning in life (indirect, via mood)

    - **Dopamine**: Goal pursuit, purpose, motivation
      - Mesolimbic DA → goal-directed behavior (purpose)
      - Low DA (depression) → anhedonia, apathy, no purpose

    - **Oxytocin**: Social connection, relational meaning
      - Experiential meaning via love, connection

    **Measurement**:

    1. **Meaning in Life Questionnaire (MLQ)** (Steger et al., 2006):
       - **Presence**: "I have a good sense of what makes my life meaningful" (5 items)
       - **Search**: "I am looking for something that makes my life feel meaningful" (5 items)
       - 7-point Likert scale

    2. **Purpose in Life Test (PIL)** (Crumbaugh & Maholick, 1964):
       - Frankl-inspired, 20 items
       - "I have discovered clear goals and a satisfying life purpose"

    3. **Life Regard Index (LRI)** (Battista & Almond, 1973):
       - Framework: Coherent life philosophy
       - Fulfillment: Living according to framework

    4. **Narrative Coherence**: Analyze life story for coherence, agency, redemption

    **Individual Differences**:

    - **High meaning**: Religious/spiritual, older adults, parents, helpers (caregivers, teachers)
    - **Low meaning**: Depression, substance abuse, trauma, existential crisis, adolescence
    - **U-shaped curve**: High in youth (idealism), dip in midlife, high in older age (wisdom)

    **Clinical Relevance**:

    - **Depression**: Loss of meaning, hopelessness
      - Core symptom: "Nothing matters"
      - MLQ Presence inversely correlated with depression (r = -0.50)
      - Meaning-centered therapy → ↓ depression

    - **Suicidal Ideation**: Meaninglessness → suicidality
      - Frankl (1959): Meaning protects against suicide (Holocaust survivors)
      - Low MLQ Presence → ↑ suicidal ideation (Kleiman & Beaver, 2013)

    - **PTSD**: Shattered worldview, loss of meaning
      - Trauma → "world is not safe/just/meaningful"
      - Meaning-making predicts PTSD recovery (Park et al., 2012)

    - **Terminal Illness**: Meaning-making at end of life
      - Dignity therapy, life review → ↑ meaning, ↓ distress
      - Meaning in Life → better quality of life (cancer patients)

    - **Substance Abuse**: Meaning as protective factor
      - Existential vacuum → addiction (Frankl)
      - MLQ Presence → ↓ substance use (Brassai et al., 2011)

    **Interventions**:

    - **Logotherapy** (Frankl, 1959): Meaning-centered psychotherapy
      - Socratic dialogue: "What gives your life meaning?"
      - Dereflection: Focus outward (not inward rumination)
      - Paradoxical intention: Accept anxiety, find meaning despite it

    - **Meaning-Centered Psychotherapy (MCP)** (Breitbart et al., 2010):
      - For cancer patients, 8 sessions
      - Sources of meaning: Creative, experiential, attitudinal, legacy
      - ↑ meaning in life, ↓ depression, ↓ anxiety

    - **Life Review**: Autobiographical narrative, coherence
      - Older adults: Integrate life story, find meaning in past
      - Butler (1963): Life review reduces despair, enhances integrity

    - **Volunteering/Altruism**: Contribution → meaning
      - Helping others → ↑ purpose, ↑ well-being (Post, 2005)

    **Decay** (180 min): Meaning in life relatively stable long-term but degrades with existential threats.
    Loss, trauma, isolation → meaninglessness. Restored by connection, contribution, reflection.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 180 minutes (slow decay, long-term stable)
    decay_params: %{half_life: 10_800},
    unit: "normalized",
    tags: ["meaning_in_life", "purpose", "frankl", "MLQ"],
    metadata: %{
      category: "meaning_purpose",
      brain_regions: [
        "DMN_default_mode_network_mPFC_PCC_temporal_poles_meaning_making_self_referential",
        "mPFC_medial_PFC_BA10_32_self_reflection_personal_meaning",
        "PCC_posterior_cingulate_cortex_autobiographical_memory_self_continuity",
        "vmPFC_ventromedial_PFC_personal_significance_value_damage_impaired_meaning_elliott_2000",
        "sgACC_subgenual_ACC_depression_hopelessness_meaninglessness_mayberg_1999",
        "hippocampus_autobiographical_memory_life_narrative_coherence_past_present_future"
      ],
      neurotransmitters: [
        "serotonin_mood_meaning_well_being_low_5HT_depression_meaninglessness_SSRIs",
        "dopamine_goal_pursuit_purpose_motivation_mesolimbic_low_depression_anhedonia_apathy",
        "oxytocin_social_connection_relational_meaning_experiential_love"
      ],
      meaning_in_life: [
        "steger_2006_frankl_1959_comprehension_purpose_significance",
        "presence_current_sense_have_search_active_pursuit_seeking",
        "dissociation_high_presence_low_search_satisfied",
        "george_park_2016_three_pillars_comprehension_coherent_purpose_goals_significance_matters"
      ],
      frankl_logotherapy: [
        "will_to_meaning_primary_motivation_not_pleasure_power",
        "sources_creative_work_accomplishment_experiential_love_beauty_attitudinal_suffering",
        "tragic_optimism_find_meaning_despite_pain_guilt_death",
        "existential_vacuum_meaninglessness_boredom_apathy_addiction"
      ],
      measurement: [
        "MLQ_meaning_life_questionnaire_steger_2006_presence_5_search_5_7_point",
        "PIL_purpose_life_test_crumbaugh_maholick_1964_frankl_20_items",
        "LRI_life_regard_index_battista_almond_1973_framework_fulfillment",
        "narrative_coherence_analyze_life_story_coherence_agency_redemption"
      ],
      clinical: [
        "depression_loss_meaning_hopelessness_nothing_matters_MLQ_r_minus_0_50_meaning_centered_therapy",
        "suicidal_ideation_meaninglessness_suicidality_frankl_holocaust_kleiman_beaver_2013",
        "PTSD_shattered_worldview_loss_meaning_trauma_not_safe_just_park_2012",
        "terminal_illness_meaning_making_end_life_dignity_therapy_life_review_quality_life",
        "substance_abuse_meaning_protective_existential_vacuum_addiction_MLQ_brassai_2011"
      ],
      interventions: [
        "logotherapy_frankl_1959_meaning_centered_socratic_dereflection_paradoxical_intention",
        "MCP_meaning_centered_psychotherapy_breitbart_2010_cancer_8_sessions_creative_experiential_attitudinal_legacy",
        "life_review_autobiographical_narrative_coherence_older_adults_butler_1963_integrity",
        "volunteering_altruism_contribution_meaning_helping_purpose_post_2005"
      ]
    }
  )

  defresonance(:meaning_in_life,
    influences: [
      # Meaning → sense of purpose (immediate)
      {:sense_of_purpose, 0.9, delay: 0},
      # Meaning → existential fulfillment (immediate)
      {:existential_fulfillment, 0.9, delay: 0},
      # Meaning → life satisfaction (30s)
      {:life_satisfaction, 0.8, delay: 30},
      # Meaning → intrinsic motivation (60s)
      {:intrinsic_motivation, 0.7, delay: 60},
      # Meaning → resilience (60s)
      {:resilience, 0.7, delay: 60}
    ]
  )

  defmodality(:sense_of_purpose,
    layer: :l11_existential,
    name: "Sense of Purpose (Directedness and Goals)",
    description: """
    Having clear long-term goals, direction, and reasons for living; intentional life.
    Range: 0.0 (no purpose, aimless) to 1.0 (profound sense of direction and purpose).

    **Purpose Defined** (Damon et al., 2003; McKnight & Kashdan, 2009):

    - **Long-term Aim**: Stable, overarching goal (not transient)
    - **Personal Significance**: Meaningful to self (intrinsically motivating)
    - **Beyond-the-Self**: Contributes to world beyond self (prosocial, generative)
    - **Purpose ≠ Meaning**: Purpose is subset of meaning (goal component)

    **Development of Purpose** (Damon, 2008):

    - **Childhood**: Fantasy purposes ("astronaut", "princess")
    - **Adolescence**: Identity exploration, purpose search (Erikson)
    - **Emerging Adulthood**: Purpose commitment (some never commit)
    - **Adulthood**: Purpose refinement, generativity (Erikson: care for next generation)
    - **Older Age**: Legacy, wisdom transmission

    **Neural Architecture** (Di Domenico et al., 2017):

    - **Ventromedial PFC (vmPFC)**: Goal value, personal significance
      - BA 10/11: Represent value of long-term goals
      - Purpose-driven goals → vmPFC activation

    - **Ventral Striatum**: Intrinsic motivation, goal pursuit
      - Nucleus accumbens: Reward anticipation for purpose-driven goals
      - Purpose → sustained DA release (not hedonic adaptation)

    - **Medial PFC (mPFC)**: Self-reflection, personal goals
      - BA 9/10: Integrate self-concept with life goals

    - **Anterior Cingulate Cortex (ACC)**: Goal conflict, effort
      - Purpose → reduced ACC activation (less conflict, more clarity)

    - **Hippocampus**: Future-oriented cognition, goal planning
      - Prospection: Imagine future goal states

    **Neurotransmitter Systems**:

    - **Dopamine**: Goal pursuit, motivation, purpose
      - Mesolimbic DA pathway: VTA → nucleus accumbens
      - Tonic DA: Sustained motivation (purpose) vs phasic (immediate reward)
      - Low DA (depression) → apathy, no purpose

    - **Serotonin**: Well-being, contentment with purpose
      - Purpose → ↑ 5-HT (via meaningful engagement)

    - **Norepinephrine**: Arousal, goal-directed action
      - LC-NE: Energize pursuit of purpose

    **Purpose and Health** (Hill & Turiano, 2014):

    - **Longevity**: Higher purpose → ↓ mortality (15% reduction)
      - Meta-analysis: 10 studies, 136,000 participants (Cohen et al., 2016)
    - **Cardiovascular Health**: Purpose → ↓ stroke, ↓ heart attack
      - Kim et al. (2013): Purpose → ↓ cardiovascular events
    - **Sleep Quality**: Purpose → better sleep (Turner et al., 2017)
    - **Inflammation**: Purpose → ↓ inflammatory markers (IL-6, CRP)

    **Measurement**:

    1. **Purpose in Life subscale (PIL)** (Ryff, 1989):
       - 7 items: "Some people wander aimlessly through life, but I am not one of them"
       - 6-point Likert scale

    2. **Claremont Purpose Scale** (Bronk et al., 2009):
       - 12 items: "I have discovered a satisfying life purpose"

    3. **Life Engagement Test (LET)** (Scheier et al., 2006):
       - 6 items: "To me, the things I do are all worthwhile"

    4. **Youth Purpose Survey** (Damon, 2008):
       - Open-ended: "What is most important to you in your life?"

    **Individual Differences**:

    - **High purpose**: Older adults (wisdom, legacy), religious/spiritual, parents, caregivers
    - **Low purpose**: Adolescence (exploration), depression, unemployment, retirement (loss of role)
    - **Gender**: Women → relational purposes, Men → achievement purposes (stereotype, not absolute)

    **Clinical Relevance**:

    - **Depression**: Loss of purpose, apathy, anhedonia
      - "Nothing to live for" → suicidal ideation
      - Purpose interventions → ↓ depression (Breitbart et al., 2012)

    - **Substance Abuse**: Lack of purpose → addiction
      - Existential vacuum → fill with substances (Frankl)
      - Purpose-based recovery (12-step: "higher purpose")

    - **PTSD**: Shattered purpose (military vets lose mission)
      - Post-deployment: Purpose vacuum → depression, suicide
      - New purpose (e.g., helping other vets) → recovery

    - **Retirement**: Loss of work purpose → decline
      - Purposeless retirement → ↓ cognitive function, ↑ mortality
      - Volunteer, mentor → maintain purpose

    - **Parkinson's Disease**: Loss of autonomy → loss of purpose
      - Purpose interventions improve quality of life

    **Interventions**:

    - **Purpose-Induced Intervention** (Burrow & Hill, 2011):
      - Reflect on valued goals, purpose exploration
      - ↑ purpose, ↑ well-being

    - **Life Crafting Intervention** (Schippers & Ziegler, 2019):
      - Visualize ideal future, craft goals aligned with purpose
      - 6 sessions → ↑ purpose, ↑ goal progress

    - **Ikigai Therapy** (Japanese: "reason for being"):
      - Find intersection: Love + Good at + World needs + Paid for
      - Discover sustainable purpose

    - **Volunteering**: Contribution-based purpose
      - Helping others → ↑ purpose (Piliavin & Siegl, 2007)

    **Decay** (120 min): Sense of purpose stable long-term but degrades with loss, retirement, illness.
    Purposelessness emerges. Restored by goal-setting, contribution, meaning-making.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 120 minutes (slow decay, relatively stable)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["sense_of_purpose", "goals", "direction", "ikigai"],
    metadata: %{
      category: "meaning_purpose",
      brain_regions: [
        "vmPFC_ventromedial_PFC_BA10_11_goal_value_personal_significance_purpose_driven",
        "ventral_striatum_nucleus_accumbens_intrinsic_motivation_goal_pursuit_reward_anticipation_sustained_DA",
        "mPFC_medial_PFC_BA9_10_self_reflection_personal_goals_integrate_self_concept",
        "ACC_anterior_cingulate_goal_conflict_effort_purpose_reduced_activation_clarity",
        "hippocampus_future_oriented_cognition_goal_planning_prospection_imagine_future"
      ],
      neurotransmitters: [
        "dopamine_goal_pursuit_motivation_purpose_mesolimbic_VTA_accumbens_tonic_sustained_phasic_immediate_low_depression_apathy",
        "serotonin_well_being_contentment_purpose_5HT_meaningful_engagement",
        "norepinephrine_arousal_goal_directed_action_LC_NE_energize_pursuit"
      ],
      purpose_defined: [
        "damon_2003_mcknight_kashdan_2009_long_term_aim_stable_overarching",
        "personal_significance_meaningful_self_intrinsically_motivating",
        "beyond_self_contributes_world_prosocial_generative",
        "purpose_not_meaning_subset_goal_component"
      ],
      development: [
        "childhood_fantasy_purposes_astronaut_princess",
        "adolescence_identity_exploration_purpose_search_erikson",
        "emerging_adulthood_purpose_commitment_some_never_commit",
        "adulthood_purpose_refinement_generativity_erikson_care_next_generation",
        "older_age_legacy_wisdom_transmission"
      ],
      purpose_health: [
        "longevity_higher_purpose_decrease_mortality_15_percent_cohen_2016_meta_10_studies_136000",
        "cardiovascular_health_purpose_decrease_stroke_heart_attack_kim_2013",
        "sleep_quality_purpose_better_sleep_turner_2017",
        "inflammation_purpose_decrease_IL6_CRP_inflammatory_markers"
      ],
      measurement: [
        "PIL_purpose_life_subscale_ryff_1989_7_items_wander_aimlessly_6_point",
        "claremont_purpose_scale_bronk_2009_12_items_satisfying_life_purpose",
        "LET_life_engagement_test_scheier_2006_6_items_worthwhile",
        "youth_purpose_survey_damon_2008_open_ended_most_important"
      ],
      clinical: [
        "depression_loss_purpose_apathy_anhedonia_nothing_live_for_suicidal_breitbart_2012",
        "substance_abuse_lack_purpose_addiction_existential_vacuum_frankl_12_step_higher_purpose",
        "PTSD_shattered_purpose_military_vets_lose_mission_post_deployment_vacuum_helping_vets_recovery",
        "retirement_loss_work_purpose_decline_cognitive_function_mortality_volunteer_mentor",
        "parkinsons_loss_autonomy_loss_purpose_interventions_quality_life"
      ],
      interventions: [
        "purpose_induced_intervention_burrow_hill_2011_reflect_valued_goals_exploration",
        "life_crafting_intervention_schippers_ziegler_2019_visualize_ideal_future_6_sessions",
        "ikigai_therapy_japanese_reason_being_love_good_at_world_needs_paid_for",
        "volunteering_contribution_based_purpose_helping_piliavin_siegl_2007"
      ]
    }
  )

  defresonance(:sense_of_purpose,
    influences: [
      # Purpose → goal pursuit (immediate)
      {:goal_pursuit, 0.9, delay: 0},
      # Purpose → meaning in life (immediate)
      {:meaning_in_life, 0.9, delay: 0},
      # Purpose → intrinsic motivation (immediate)
      {:intrinsic_motivation, 0.8, delay: 0},
      # Purpose → future orientation (30s)
      {:future_orientation, 0.7, delay: 30},
      # Purpose → well-being (60s)
      {:well_being, 0.7, delay: 60}
    ]
  )

  defmodality(:existential_fulfillment,
    layer: :l11_existential,
    name: "Existential Fulfillment (Living Authentically)",
    description: """
    Feeling that life is lived authentically, aligned with values; existential satisfaction.
    Range: 0.0 (existential despair, inauthenticity) to 1.0 (profound fulfillment, authenticity).

    **Existential Fulfillment** (Längle, 2003; Yalom, 1980):

    - **Living Authentically**: True to values, authentic self (not false self)
    - **Self-Actualization**: Becoming one's potential (Maslow, 1943)
    - **Eudaimonia**: Flourishing, well-being via virtue, meaning (Aristotle)
    - **Congruence**: Ideal self ↔ Real self alignment (Rogers, 1961)

    **Existential Givens & Fulfillment** (Yalom, 1980):

    - **Death**: Awareness of mortality → authentic living (limited time)
    - **Freedom**: Responsibility for choices → agency, self-authorship
    - **Isolation**: Fundamental aloneness → authentic relationships
    - **Meaninglessness**: Create own meaning → purpose, values

    **Längle's Existential Fulfillment Scale**:

    1. **Self-Distancing**: Step back, reflect (not overwhelmed by emotions/impulses)
    2. **Self-Transcendence**: Look beyond self (connection, contribution)
    3. **Freedom**: Decide autonomously (not controlled by circumstances)
    4. **Responsibility**: Take ownership of life (not victim mentality)

    **Neural Architecture** (Waytz et al., 2015; Immordino-Yang et al., 2009):

    - **Default Mode Network (DMN)**: Self-reflection, meaning-making
      - Medial PFC (mPFC): Self-referential processing, values
      - Posterior Cingulate Cortex (PCC): Autobiographical self

    - **Ventromedial PFC (vmPFC)**: Personal values, moral judgment
      - Value congruence (living aligned with values)
      - Damage → impaired values, poor decisions (Damasio's patient EVR)

    - **Anterior Insula**: Interoception, authentic self-awareness
      - Body signals → emotional awareness → authentic self
      - Mindfulness → ↑ insula activation → ↑ authenticity

    - **Subgenual ACC (sgACC)**: Existential distress, despair
      - Hyperactivity → depression, meaninglessness (Mayberg et al., 1999)
      - Deep brain stimulation (DBS) sgACC → ↓ depression

    **Neurotransmitter Systems**:

    - **Serotonin**: Well-being, contentment, fulfillment
      - SSRIs → ↑ fulfillment (indirect, via mood)
      - Low 5-HT → existential despair

    - **Dopamine**: Intrinsic motivation, self-actualization
      - Mesolimbic DA → pursue authentic goals (not external rewards)

    - **Oxytocin**: Authentic connection, relational fulfillment
      - Secure attachment → ↑ oxytocin → authentic relationships

    **Measurement**:

    1. **Existential Fulfillment Scale (EFS)** (Längle et al., 2003):
       - 46 items across 4 dimensions (self-distancing, self-transcendence, freedom, responsibility)

    2. **Authenticity Scale** (Wood et al., 2008):
       - 12 items: "I feel alienated from myself" (reverse-scored)

    3. **Self-Actualization** (Jones & Crandall, 1986):
       - 15 items: "I live by my own set of standards"

    4. **Flourishing Scale** (Diener et al., 2010):
       - 8 items: Eudaimonic well-being, meaning, purpose, relationships

    **Individual Differences**:

    - **High fulfillment**: Self-actualized individuals, meaning-makers, authentic leaders
    - **Low fulfillment**: Depression, identity confusion, people-pleasing (false self)
    - **Midlife**: Re-evaluation of fulfillment (midlife crisis or renewal)

    **Clinical Relevance**:

    - **Depression**: Existential despair, inauthenticity
      - Living inauthentically (false self) → depression
      - Existential therapy → ↑ authenticity, ↓ depression

    - **Anxiety**: Fear of authentic living (judgment, rejection)
      - Social anxiety → hide true self → inauthenticity
      - Acceptance and Commitment Therapy (ACT) → values-based living

    - **Identity Disorders**: Lack of coherent authentic self
      - Borderline Personality Disorder: Identity diffusion
      - Dialectical Behavior Therapy (DBT) → build authentic identity

    - **Burnout**: Values-work misalignment → existential exhaustion
      - Doing meaningless work → burnout
      - Job crafting → align work with values → fulfillment

    - **Terminal Illness**: Urgency for authentic living
      - Mortality salience → prioritize authentic relationships, values
      - Dignity therapy → affirm authentic self, legacy

    **Interventions**:

    - **Existential Therapy** (Yalom, 1980):
      - Confront existential givens (death, freedom, isolation, meaninglessness)
      - Choose authentic living despite anxiety

    - **Acceptance and Commitment Therapy (ACT)** (Hayes et al., 1999):
      - Identify values → commit to values-based action
      - Psychological flexibility → authentic living

    - **Mindfulness-Based Interventions**: ↑ self-awareness → authenticity
      - Interoceptive awareness → authentic emotions → authentic self

    - **Values Clarification**: Reflect on core values, align life with values
      - Schwartz Values Inventory → identify top values → goal-setting

    **Decay** (150 min): Existential fulfillment stable long-term but degrades with inauthenticity.
    False self, values betrayal → despair. Restored by authentic living, values alignment.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 150 minutes (slow decay, stable)
    decay_params: %{half_life: 9000},
    unit: "normalized",
    tags: ["existential_fulfillment", "authenticity", "self_actualization", "eudaimonia"],
    metadata: %{
      category: "meaning_purpose",
      brain_regions: [
        "DMN_default_mode_network_mPFC_PCC_self_reflection_meaning_making_autobiographical",
        "vmPFC_ventromedial_PFC_personal_values_moral_judgment_value_congruence_damasio_EVR",
        "anterior_insula_interoception_authentic_self_awareness_body_signals_mindfulness",
        "sgACC_subgenual_ACC_existential_distress_despair_hyperactivity_depression_mayberg_1999_DBS"
      ],
      neurotransmitters: [
        "serotonin_well_being_contentment_fulfillment_SSRIs_low_5HT_despair",
        "dopamine_intrinsic_motivation_self_actualization_mesolimbic_authentic_goals_not_external",
        "oxytocin_authentic_connection_relational_fulfillment_secure_attachment"
      ],
      existential_fulfillment: [
        "langle_2003_yalom_1980_living_authentically_true_values_authentic_self_not_false",
        "self_actualization_becoming_potential_maslow_1943",
        "eudaimonia_flourishing_well_being_virtue_meaning_aristotle",
        "congruence_ideal_self_real_self_alignment_rogers_1961"
      ],
      existential_givens: [
        "yalom_1980_death_mortality_authentic_living_limited_time",
        "freedom_responsibility_choices_agency_self_authorship",
        "isolation_fundamental_aloneness_authentic_relationships",
        "meaninglessness_create_own_meaning_purpose_values"
      ],
      langle_dimensions: [
        "self_distancing_step_back_reflect_not_overwhelmed_emotions_impulses",
        "self_transcendence_look_beyond_self_connection_contribution",
        "freedom_decide_autonomously_not_controlled_circumstances",
        "responsibility_take_ownership_life_not_victim_mentality"
      ],
      measurement: [
        "EFS_existential_fulfillment_scale_langle_2003_46_items_4_dimensions",
        "authenticity_scale_wood_2008_12_items_alienated_reverse_scored",
        "self_actualization_jones_crandall_1986_15_items_own_standards",
        "flourishing_scale_diener_2010_8_items_eudaimonic_well_being"
      ],
      clinical: [
        "depression_existential_despair_inauthenticity_false_self_existential_therapy",
        "anxiety_fear_authentic_living_judgment_rejection_social_anxiety_ACT_values",
        "identity_disorders_lack_coherent_authentic_self_BPD_identity_diffusion_DBT",
        "burnout_values_work_misalignment_existential_exhaustion_meaningless_job_crafting",
        "terminal_illness_urgency_authentic_living_mortality_salience_dignity_therapy_legacy"
      ],
      interventions: [
        "existential_therapy_yalom_1980_confront_existential_givens_choose_authentic_despite_anxiety",
        "ACT_acceptance_commitment_therapy_hayes_1999_identify_values_commit_action_psychological_flexibility",
        "mindfulness_based_interventions_self_awareness_authenticity_interoceptive_awareness",
        "values_clarification_reflect_core_values_align_life_schwartz_values_inventory"
      ]
    }
  )

  defresonance(:existential_fulfillment,
    influences: [
      # Fulfillment → meaning in life (immediate)
      {:meaning_in_life, 0.9, delay: 0},
      # Fulfillment → authenticity (immediate)
      {:authenticity, 0.9, delay: 0},
      # Fulfillment → life satisfaction (30s)
      {:life_satisfaction, 0.8, delay: 30},
      # Fulfillment → self_esteem (60s)
      {:self_esteem, 0.7, delay: 60},
      # Fulfillment → well-being (60s)
      {:well_being, 0.7, delay: 60}
    ]
  )

  # ==========================================================================
  # VALUES & AUTHENTICITY MODALITIES
  # ==========================================================================

  defmodality(:personal_values,
    layer: :l11_existential,
    name: "Personal Values (Core Principles and Priorities)",
    description: """
    Awareness and endorsement of core values that guide decisions and behavior.
    Range: 0.0 (no clear values, value confusion) to 1.0 (crystal-clear values, unwavering).

    **Values Theory** (Schwartz, 1992; Rokeach, 1973):

    - **Values**: Desirable transsituational goals varying in importance (guiding principles)
    - **Universal Values** (Schwartz): 10 basic values across cultures
      - **Self-Direction**: Autonomy, creativity, freedom
      - **Stimulation**: Excitement, novelty, challenge
      - **Hedonism**: Pleasure, enjoyment
      - **Achievement**: Success, competence, ambition
      - **Power**: Status, prestige, control
      - **Security**: Safety, stability, order
      - **Conformity**: Restrain actions that might harm others
      - **Tradition**: Respect customs, commit to cultural/religious ideas
      - **Benevolence**: Preserve welfare of close others
      - **Universalism**: Understanding, tolerance, protection for all

    **Value Structure** (Schwartz Circumplex):

    - **Circular continuum**: Adjacent values compatible, opposite values conflict
    - **Dimensions**:
      - **Openness to Change** (self-direction, stimulation) ↔ **Conservation** (security, conformity, tradition)
      - **Self-Enhancement** (achievement, power) ↔ **Self-Transcendence** (universalism, benevolence)

    **Neural Architecture** (Brosch et al., 2013; Cunningham & Brosch, 2012):

    - **Ventromedial PFC (vmPFC)**: Value representation, personal significance
      - BA 10/11: Core values, moral values
      - Damage → value-free decisions, impaired moral judgment (Damasio)

    - **Medial PFC (mPFC)**: Self-referential values
      - BA 9/10: "What matters to me?" (personal relevance)
      - Values-congruent stimuli → mPFC activation

    - **Posterior Cingulate Cortex (PCC)**: Value-based autobiographical memory
      - Personal values integrated with life story

    - **Orbitofrontal Cortex (OFC)**: Value-based decision-making
      - BA 11/47: Choose options aligned with values

    - **Anterior Cingulate Cortex (ACC)**: Value conflict, moral dilemmas
      - Conflicting values → ACC activation (e.g., fairness vs loyalty)

    **Neurotransmitter Systems**:

    - **Serotonin**: Prosocial values, fairness, cooperation
      - High 5-HT → ↑ fairness, altruism (Crockett et al., 2008)
      - Low 5-HT → antisocial, impulsive decisions

    - **Oxytocin**: Affiliative values, care, bonding
      - ↑ oxytocin → ↑ trust, generosity, benevolence

    - **Testosterone**: Dominance values, competition, status
      - High testosterone → ↑ power, achievement values
      - Low testosterone → ↑ affiliation, security values

    **Measurement**:

    1. **Schwartz Value Survey (SVS)** (Schwartz, 1992):
       - 57 values: Rate importance as guiding principles (-1 to 7)
       - Calculate scores for 10 basic values

    2. **Portrait Values Questionnaire (PVQ)** (Schwartz et al., 2001):
       - 40 portraits: "How much like you is this person?"
       - Shorter, easier than SVS

    3. **Rokeach Value Survey (RVS)** (Rokeach, 1973):
       - 18 terminal values (end states: e.g., wisdom, happiness)
       - 18 instrumental values (modes of conduct: e.g., honesty, courage)

    4. **Values in Action (VIA)** (Peterson & Seligman, 2004):
       - 24 character strengths (positive psych values)

    **Individual Differences**:

    - **Age**: Older → ↑ conservation (security, tradition), ↓ openness to change
    - **Culture**: Collectivist → ↑ conformity, benevolence; Individualist → ↑ self-direction, achievement
    - **Personality**: Openness → ↑ self-direction, universalism; Conscientiousness → ↑ conformity, security
    - **Gender**: Women → ↑ benevolence, universalism (stereotype, not absolute)

    **Clinical Relevance**:

    - **Depression**: Value confusion, apathy toward values
      - "Nothing matters" → no guiding values
      - ACT: Clarify values → commit to values-based action → ↓ depression

    - **Borderline Personality Disorder**: Identity diffusion → unclear values
      - Unstable sense of self → shifting values
      - DBT: Build value system (wise mind)

    - **Moral Injury (PTSD)**: Values betrayal → distress
      - Violate core values (e.g., kill civilian) → guilt, shame, PTSD
      - Values repair (Litz et al., 2009)

    - **Substance Abuse**: Values-behavior discrepancy
      - Use substances despite valuing health, family
      - Motivational Interviewing (MI): Highlight discrepancy → change

    - **Burnout**: Values-work misalignment
      - Work contradicts values → moral distress, exhaustion
      - Job crafting → align work with values

    **Interventions**:

    - **Values Clarification** (Raths et al., 1966):
      - Identify core values via reflection, exercises
      - Rank values → prioritize top 5 values

    - **Acceptance and Commitment Therapy (ACT)** (Hayes et al., 1999):
      - "What do you want your life to stand for?"
      - Choose values → commit to valued action

    - **Motivational Interviewing (MI)** (Miller & Rollnick, 2012):
      - Explore values-behavior discrepancy → enhance motivation

    - **Moral Reconation Therapy (MRT)** (Little & Robinson, 1988):
      - For offenders: Build moral values, identity

    **Decay** (180 min): Personal values stable long-term (trait-like) but can shift with major life events.
    Values betrayal → distress. Restored by values reaffirmation, reflection.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 180 minutes (very slow decay, trait-like stability)
    decay_params: %{half_life: 10_800},
    unit: "normalized",
    tags: ["personal_values", "schwartz", "moral_values", "vmPFC"],
    metadata: %{
      category: "values_authenticity",
      brain_regions: [
        "vmPFC_ventromedial_PFC_BA10_11_value_representation_personal_significance_core_moral_damasio",
        "mPFC_medial_PFC_BA9_10_self_referential_values_what_matters_personal_relevance",
        "PCC_posterior_cingulate_cortex_value_based_autobiographical_memory_life_story",
        "OFC_orbitofrontal_cortex_BA11_47_value_based_decision_making_choose_aligned",
        "ACC_anterior_cingulate_value_conflict_moral_dilemmas_conflicting_values_fairness_loyalty"
      ],
      neurotransmitters: [
        "serotonin_prosocial_values_fairness_cooperation_high_5HT_altruism_crockett_2008_low_antisocial",
        "oxytocin_affiliative_values_care_bonding_trust_generosity_benevolence",
        "testosterone_dominance_values_competition_status_high_power_achievement_low_affiliation_security"
      ],
      values_theory: [
        "schwartz_1992_rokeach_1973_desirable_transsituational_goals_importance_guiding_principles",
        "universal_values_10_basic_self_direction_stimulation_hedonism_achievement_power_security_conformity_tradition_benevolence_universalism"
      ],
      schwartz_circumplex: [
        "circular_continuum_adjacent_compatible_opposite_conflict",
        "openness_to_change_self_direction_stimulation_vs_conservation_security_conformity_tradition",
        "self_enhancement_achievement_power_vs_self_transcendence_universalism_benevolence"
      ],
      measurement: [
        "SVS_schwartz_value_survey_1992_57_values_rate_importance_minus_1_to_7_10_basic",
        "PVQ_portrait_values_questionnaire_schwartz_2001_40_portraits_how_much_like_you_shorter",
        "RVS_rokeach_value_survey_1973_18_terminal_end_states_18_instrumental_modes_conduct",
        "VIA_values_action_peterson_seligman_2004_24_character_strengths_positive_psych"
      ],
      clinical: [
        "depression_value_confusion_apathy_nothing_matters_ACT_clarify_values_commit_action",
        "BPD_borderline_identity_diffusion_unclear_values_unstable_self_shifting_DBT_wise_mind",
        "moral_injury_PTSD_values_betrayal_distress_violate_core_kill_civilian_guilt_shame_litz_2009",
        "substance_abuse_values_behavior_discrepancy_use_despite_valuing_health_MI_motivational_interviewing",
        "burnout_values_work_misalignment_contradicts_moral_distress_exhaustion_job_crafting"
      ],
      interventions: [
        "values_clarification_raths_1966_identify_core_reflection_exercises_rank_prioritize_top_5",
        "ACT_acceptance_commitment_therapy_hayes_1999_what_life_stand_for_choose_commit_valued_action",
        "MI_motivational_interviewing_miller_rollnick_2012_explore_values_behavior_discrepancy_enhance_motivation",
        "MRT_moral_reconation_therapy_little_robinson_1988_offenders_build_moral_values_identity"
      ]
    }
  )

  defresonance(:personal_values,
    influences: [
      # Values → moral identity (immediate)
      {:moral_identity, 0.9, delay: 0},
      # Values → authenticity (immediate)
      {:authenticity, 0.8, delay: 0},
      # Values → decision making (30s)
      {:decision_making, 0.8, delay: 30},
      # Values → meaning in life (60s)
      {:meaning_in_life, 0.7, delay: 60},
      # Values → behavioral consistency (60s)
      {:behavioral_consistency, 0.7, delay: 60}
    ]
  )

  defmodality(:authenticity,
    layer: :l11_existential,
    name: "Authenticity (True Self Expression)",
    description: """
    Being true to oneself, expressing genuine self (not false self or social mask).
    Range: 0.0 (complete inauthenticity, false self) to 1.0 (perfect authenticity, true self).

    **Authenticity Theory** (Harter, 2002; Kernis & Goldman, 2006):

    - **Authentic Living**: Behave congruently with true self, values, feelings
    - **Self-Alienation**: Disconnect from true self (not knowing own thoughts/feelings)
    - **Accepting External Influence**: Conform to others' expectations (people-pleasing)
    - **Tripartite Model** (Wood et al., 2008): Authentic living + low self-alienation + low external influence

    **True Self vs False Self** (Winnicott, 1960; Rogers, 1961):

    - **True Self**: Core authentic self (genuine feelings, desires, values)
    - **False Self**: Defensive facade (please others, avoid rejection)
    - **Development**: Secure attachment → true self; Insecure → false self (adaptation)
    - **Rogers' Congruence**: Real self ↔ Ideal self alignment → authenticity

    **Neural Architecture** (Tamir & Mitchell, 2011; Spunt & Lieberman, 2012):

    - **Medial PFC (mPFC)**: Self-referential processing, true self
      - BA 9/10: "What do I really feel/want/believe?"
      - Authentic self-reflection → mPFC activation

    - **Anterior Insula**: Interoception, emotional awareness
      - Body signals → emotions → authentic self-awareness
      - Mindfulness → ↑ insula → ↑ authenticity (Farb et al., 2007)

    - **Ventromedial PFC (vmPFC)**: Personal values, authentic decisions
      - Decide based on true values (not external pressure)

    - **Dorsolateral PFC (dlPFC)**: Suppress authentic self (false self)
      - Cognitive control to maintain social mask
      - High dlPFC → suppression → inauthenticity fatigue

    - **Posterior Cingulate Cortex (PCC)**: Autobiographical self-continuity
      - Authentic self integrated across time (past-present-future)

    **Neurotransmitter Systems**:

    - **Oxytocin**: Secure attachment → authentic self-expression
      - High oxytocin → trust → safe to be authentic
      - Insecure attachment → low oxytocin → false self

    - **Serotonin**: Emotional regulation, authentic emotional expression
      - Low 5-HT → emotional dysregulation → difficulty with authentic emotions

    - **Dopamine**: Intrinsic motivation → authentic goals
      - Pursue authentic desires (not external rewards)

    **Measurement**:

    1. **Authenticity Scale** (Wood et al., 2008):
       - **Authentic Living**: 4 items ("I live in accordance with my values")
       - **Self-Alienation**: 4 items ("I feel alienated from myself")
       - **Accepting External Influence**: 4 items ("Other people influence me greatly")
       - 7-point Likert scale

    2. **Authenticity Inventory (AI-3)** (Kernis & Goldman, 2006):
       - 45 items across 4 dimensions: Awareness, unbiased processing, behavior, relational

    3. **Adolescent Authenticity Scale** (Harter, 2002):
       - 18 items: True self vs false self with parents, friends, teachers

    4. **Implicit Authenticity** (Schlegel et al., 2011):
       - Implicit Association Test (IAT): True self vs False self

    **Individual Differences**:

    - **High authenticity**: Secure attachment, high self-esteem, mindful, older adults
    - **Low authenticity**: Insecure attachment, social anxiety, people-pleasers, false self
    - **Culture**: Collectivist → context-dependent authenticity (flexible self); Individualist → stable authenticity

    **Clinical Relevance**:

    - **Depression**: Self-alienation, inauthenticity
      - Living false self → depression (Harter et al., 1997)
      - Authentic living → ↓ depression

    - **Social Anxiety**: Fear of authentic self-expression (rejection)
      - Hide true self → safety behavior → maintains anxiety
      - Acceptance and Commitment Therapy (ACT) → values-based authentic action

    - **Borderline Personality Disorder**: Identity diffusion, no stable authentic self
      - Who am I? (identity disturbance)
      - Dialectical Behavior Therapy (DBT) → build authentic identity (wise mind)

    - **Eating Disorders**: False self, people-pleasing
      - Suppress authentic needs → eating disorder as control
      - Family-Based Treatment (FBT): Restore authentic self-expression

    - **Burnout**: Chronic inauthenticity at work
      - Emotional labor (fake emotions) → exhaustion
      - Job crafting → authentic work engagement

    **Interventions**:

    - **Mindfulness-Based Interventions**: ↑ interoceptive awareness → authentic self
      - MBSR (8 weeks) → ↑ authenticity (Lakey et al., 2008)
      - Body scan → connect with authentic bodily feelings

    - **Acceptance and Commitment Therapy (ACT)**: Psychological flexibility → authentic living
      - Accept difficult emotions (not suppress) → be authentic
      - Committed action aligned with values → authentic behavior

    - **Emotion-Focused Therapy (EFT)**: Access authentic emotions
      - Primary emotions (authentic) vs secondary (defensive)
      - Process authentic emotions → integrated authentic self

    - **Journaling**: Expressive writing → authentic self-exploration
      - Pennebaker paradigm: Write authentic thoughts/feelings → well-being

    **Decay** (90 min): Authenticity stable but degrades with social pressure, inauthenticity demands.
    False self emerges. Restored by solitude, supportive relationships, mindfulness.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 90 minutes (moderate decay, sensitive to social context)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["authenticity", "true_self", "congruence", "genuine"],
    metadata: %{
      category: "values_authenticity",
      brain_regions: [
        "mPFC_medial_PFC_BA9_10_self_referential_processing_true_self_what_feel_want_believe",
        "anterior_insula_interoception_emotional_awareness_body_signals_mindfulness_farb_2007",
        "vmPFC_ventromedial_PFC_personal_values_authentic_decisions_true_values_not_external",
        "dlPFC_dorsolateral_PFC_suppress_authentic_self_false_self_cognitive_control_social_mask",
        "PCC_posterior_cingulate_cortex_autobiographical_self_continuity_authentic_self_time"
      ],
      neurotransmitters: [
        "oxytocin_secure_attachment_authentic_self_expression_high_trust_safe_insecure_low_false_self",
        "serotonin_emotional_regulation_authentic_emotional_expression_low_5HT_dysregulation",
        "dopamine_intrinsic_motivation_authentic_goals_pursue_authentic_desires_not_external"
      ],
      authenticity_theory: [
        "harter_2002_kernis_goldman_2006_authentic_living_congruent_true_self_values_feelings",
        "self_alienation_disconnect_true_self_not_knowing_own_thoughts_feelings",
        "accepting_external_influence_conform_others_expectations_people_pleasing",
        "tripartite_wood_2008_authentic_living_low_self_alienation_low_external_influence"
      ],
      true_false_self: [
        "winnicott_1960_rogers_1961_true_self_core_authentic_genuine_feelings_desires_values",
        "false_self_defensive_facade_please_others_avoid_rejection",
        "development_secure_attachment_true_self_insecure_false_self_adaptation",
        "rogers_congruence_real_self_ideal_self_alignment_authenticity"
      ],
      measurement: [
        "authenticity_scale_wood_2008_authentic_living_4_self_alienation_4_external_influence_4_7_point",
        "AI3_authenticity_inventory_kernis_goldman_2006_45_items_4_dimensions_awareness_unbiased_behavior_relational",
        "adolescent_authenticity_scale_harter_2002_18_items_true_false_self_parents_friends_teachers",
        "implicit_authenticity_schlegel_2011_IAT_implicit_association_test_true_false_self"
      ],
      clinical: [
        "depression_self_alienation_inauthenticity_living_false_self_harter_1997_authentic_living_decrease",
        "social_anxiety_fear_authentic_self_expression_rejection_hide_true_self_safety_ACT_values_based",
        "BPD_borderline_identity_diffusion_no_stable_authentic_self_who_am_I_DBT_wise_mind",
        "eating_disorders_false_self_people_pleasing_suppress_authentic_needs_control_FBT_family_based",
        "burnout_chronic_inauthenticity_work_emotional_labor_fake_emotions_exhaustion_job_crafting"
      ],
      interventions: [
        "mindfulness_based_interventions_interoceptive_awareness_authentic_self_MBSR_8_weeks_lakey_2008_body_scan",
        "ACT_acceptance_commitment_therapy_psychological_flexibility_authentic_living_accept_emotions_committed_action",
        "EFT_emotion_focused_therapy_access_authentic_emotions_primary_authentic_secondary_defensive",
        "journaling_expressive_writing_authentic_self_exploration_pennebaker_authentic_thoughts_feelings"
      ]
    }
  )

  defresonance(:authenticity,
    influences: [
      # Authenticity → existential fulfillment (immediate)
      {:existential_fulfillment, 0.9, delay: 0},
      # Authenticity → personal values (immediate)
      {:personal_values, 0.8, delay: 0},
      # Authenticity → self_esteem (30s)
      {:self_esteem, 0.7, delay: 30},
      # Authenticity → relational intimacy (60s)
      {:relational_intimacy, 0.7, delay: 60},
      # Authenticity → well-being (60s)
      {:well_being, 0.7, delay: 60}
    ]
  )

  defmodality(:moral_identity,
    layer: :l11_existential,
    name: "Moral Identity (Self-Concept as Moral Person)",
    description: """
    Extent to which being a moral person is central to self-concept and identity.
    Range: 0.0 (morality not self-defining) to 1.0 (morality central to identity).

    **Moral Identity Theory** (Blasi, 1984; Aquino & Reed, 2002):

    - **Moral Identity**: Self-concept organized around moral values (honesty, fairness, compassion)
    - **Centrality**: How important morality is to "who I am"
    - **Dimensions**:
      - **Internalization**: Private moral self-concept ("I see myself as caring")
      - **Symbolization**: Public moral self-presentation ("Others see me as honest")
    - **Moral Motivation**: High moral identity → strong motivation to act morally

    **Development of Moral Identity** (Kohlberg, 1984; Colby & Damon, 1992):

    - **Childhood**: Concrete moral rules (obey authority, reciprocity)
    - **Adolescence**: Abstract moral principles, identity exploration
      - Erikson: Identity vs Role Confusion (integrate morality into identity)
    - **Adulthood**: Moral exemplars (moral identity as life commitment)
      - Colby & Damon (1992): Moral exemplars (e.g., activists) - morality = self

    **Neural Architecture** (Greene, 2009; Moll et al., 2005):

    - **Ventromedial PFC (vmPFC)**: Moral values, personal significance
      - BA 10/11: Represent moral values as self-defining
      - Damage → impaired moral judgment, antisocial behavior

    - **Medial PFC (mPFC)**: Self-referential moral processing
      - BA 9/10: "Am I a moral person?" (moral self-reflection)
      - Moral traits as self-descriptive → mPFC activation

    - **Temporoparietal Junction (TPJ)**: Theory of Mind, moral reasoning
      - Right TPJ: Consider others' perspectives (empathy, fairness)
      - Moral scenarios → TPJ activation

    - **Anterior Cingulate Cortex (ACC)**: Moral conflict, guilt
      - Moral dilemmas (e.g., trolley problem) → ACC activation
      - Violate moral identity → ACC (conflict, distress)

    - **Anterior Insula**: Moral disgust, empathy for suffering
      - Unfairness, harm → insula (gut feeling of "wrong")

    **Neurotransmitter Systems**:

    - **Serotonin**: Prosocial moral behavior, fairness
      - High 5-HT → ↑ fairness, altruism (Crockett et al., 2008)
      - Low 5-HT (antisocial personality) → immoral behavior

    - **Oxytocin**: Care-based morality, empathy, bonding
      - ↑ oxytocin → ↑ trust, generosity, care for in-group
      - Moral identity via attachment, care ethics

    - **Testosterone**: Dominance-based morality, justice (competitive)
      - High testosterone → ↑ justice (fairness), ↓ care (empathy)

    **Measurement**:

    1. **Moral Identity Scale** (Aquino & Reed, 2002):
       - **Internalization**: 5 items ("Being someone who has these characteristics is an important part of who I am")
       - **Symbolization**: 5 items ("I often wear clothes that identify me as having these characteristics")
       - Characteristics: Caring, compassionate, fair, friendly, generous, hardworking, helpful, honest, kind

    2. **Self-Importance of Moral Identity (SIMI)** (Aquino et al., 2009):
       - 7 items: "I would feel good if I were a caring person"

    3. **Moral Foundations Questionnaire (MFQ)** (Haidt & Graham, 2007):
       - 5 moral foundations: Care/harm, Fairness/cheating, Loyalty/betrayal, Authority/subversion, Sanctity/degradation

    4. **Good Self-Assessment** (Nisan, 1991):
       - "How good a person are you?" (moral self-evaluation)

    **Individual Differences**:

    - **High moral identity**: Moral exemplars, religious/spiritual, helpers, older adults
    - **Low moral identity**: Antisocial personality, psychopathy, immoral behavior
    - **Culture**: Collectivist → relational morality (care, loyalty); Individualist → justice morality (fairness, rights)

    **Clinical Relevance**:

    - **Antisocial Personality Disorder (ASPD)**: Absent or weak moral identity
      - No guilt, no empathy, immoral behavior
      - vmPFC dysfunction → impaired moral values

    - **Psychopathy**: Affective deficit, no moral emotions
      - Know right/wrong (cognitive), don't feel it (affective)
      - Reduced amygdala, vmPFC → no moral emotions (Blair, 2007)

    - **Moral Injury (PTSD)**: Betrayal of moral identity
      - Violate deeply held moral beliefs (e.g., kill civilian) → guilt, shame
      - "I'm a bad person" → moral identity shattered (Litz et al., 2009)

    - **Depression**: Moral failure, self-condemnation
      - "I'm a bad person" (negative moral self-concept)
      - Cognitive therapy: Challenge distorted moral self-view

    - **Borderline Personality Disorder**: Unstable moral identity
      - Identity diffusion → unclear moral self
      - DBT: Build value system (wise mind)

    **Interventions**:

    - **Moral Reconation Therapy (MRT)** (Little & Robinson, 1988):
       - For offenders: Build moral identity, values
       - 12-16 sessions: Moral reasoning, identity development

    - **Character Education**: School-based moral development
      - Teach virtues (honesty, courage, compassion)
      - Integrate morality into identity (Lickona, 1991)

    - **Moral Exemplar Reflection**: Study moral role models
      - Reflect on moral exemplars → internalize moral identity
      - Colby & Damon (1992): Moral exemplar biographies

    - **Restorative Justice**: Offender confronts harm, repairs moral identity
      - Accountability → moral growth → reintegrate moral self

    **Decay** (150 min): Moral identity stable long-term (trait-like) but can be shattered by moral violations.
    Moral injury → identity crisis. Restored by moral repair, atonement, meaning-making.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 150 minutes (slow decay, trait-like stability)
    decay_params: %{half_life: 9000},
    unit: "normalized",
    tags: ["moral_identity", "moral_self", "virtue", "ethics"],
    metadata: %{
      category: "values_authenticity",
      brain_regions: [
        "vmPFC_ventromedial_PFC_BA10_11_moral_values_personal_significance_self_defining_damage_antisocial",
        "mPFC_medial_PFC_BA9_10_self_referential_moral_processing_am_I_moral_person_moral_self_reflection",
        "TPJ_temporoparietal_junction_right_theory_mind_moral_reasoning_consider_others_empathy_fairness",
        "ACC_anterior_cingulate_moral_conflict_guilt_moral_dilemmas_trolley_violate_moral_identity",
        "anterior_insula_moral_disgust_empathy_suffering_unfairness_harm_gut_feeling_wrong"
      ],
      neurotransmitters: [
        "serotonin_prosocial_moral_behavior_fairness_high_5HT_altruism_crockett_2008_low_antisocial_immoral",
        "oxytocin_care_based_morality_empathy_bonding_trust_generosity_care_in_group_attachment",
        "testosterone_dominance_based_morality_justice_competitive_high_fairness_decrease_care_empathy"
      ],
      moral_identity_theory: [
        "blasi_1984_aquino_reed_2002_self_concept_organized_moral_values_honesty_fairness_compassion",
        "centrality_how_important_morality_who_I_am",
        "internalization_private_moral_self_concept_see_myself_caring",
        "symbolization_public_moral_self_presentation_others_see_me_honest",
        "moral_motivation_high_moral_identity_strong_motivation_act_morally"
      ],
      development: [
        "childhood_concrete_moral_rules_obey_authority_reciprocity",
        "adolescence_abstract_moral_principles_identity_exploration_erikson_identity_role_confusion",
        "adulthood_moral_exemplars_moral_identity_life_commitment_colby_damon_1992_activists_morality_self"
      ],
      measurement: [
        "moral_identity_scale_aquino_reed_2002_internalization_5_symbolization_5_caring_compassionate_fair_honest_kind",
        "SIMI_self_importance_moral_identity_aquino_2009_7_items_feel_good_caring_person",
        "MFQ_moral_foundations_questionnaire_haidt_graham_2007_5_foundations_care_fairness_loyalty_authority_sanctity",
        "good_self_assessment_nisan_1991_how_good_person_moral_self_evaluation"
      ],
      clinical: [
        "ASPD_antisocial_personality_disorder_absent_weak_moral_identity_no_guilt_empathy_vmPFC_dysfunction",
        "psychopathy_affective_deficit_no_moral_emotions_know_right_wrong_cognitive_dont_feel_affective_amygdala_vmPFC_blair_2007",
        "moral_injury_PTSD_betrayal_moral_identity_violate_deeply_held_moral_beliefs_kill_civilian_guilt_shame_litz_2009",
        "depression_moral_failure_self_condemnation_bad_person_negative_moral_self_concept_cognitive_therapy",
        "BPD_borderline_unstable_moral_identity_identity_diffusion_unclear_moral_self_DBT_wise_mind"
      ],
      interventions: [
        "MRT_moral_reconation_therapy_little_robinson_1988_offenders_build_moral_identity_values_12_16_sessions",
        "character_education_school_based_moral_development_teach_virtues_honesty_courage_compassion_lickona_1991",
        "moral_exemplar_reflection_study_moral_role_models_internalize_moral_identity_colby_damon_1992",
        "restorative_justice_offender_confronts_harm_repairs_moral_identity_accountability_moral_growth"
      ]
    }
  )

  defresonance(:moral_identity,
    influences: [
      # Moral identity → personal values (immediate)
      {:personal_values, 0.9, delay: 0},
      # Moral identity → authenticity (immediate)
      {:authenticity, 0.8, delay: 0},
      # Moral identity → prosocial behavior (30s)
      {:prosocial_behavior, 0.8, delay: 30},
      # Moral identity → meaning in life (60s)
      {:meaning_in_life, 0.7, delay: 60},
      # Moral identity → self_esteem (60s)
      {:self_esteem, 0.7, delay: 60}
    ]
  )

  # ==========================================================================
  # EXISTENTIAL CONCERNS MODALITIES
  # ==========================================================================

  defmodality(:death_awareness,
    layer: :l11_existential,
    name: "Death Awareness (Mortality Salience)",
    description: """
    Conscious awareness of one's mortality and finitude; acceptance of death.
    Range: 0.0 (death denial, no awareness) to 1.0 (full acceptance, integrated awareness).

    **Terror Management Theory (TMT)** (Greenberg et al., 1986):

    - **Mortality Salience**: Awareness of inevitable death → anxiety
    - **Terror Management**: Defend against death anxiety via:
      - **Cultural Worldview**: Belief in meaning, values, afterlife
      - **Self-Esteem**: Feel valuable, significant (symbolic immortality)
    - **Dual-Process Model**:
      - **Proximal defenses**: Conscious (suppress death thoughts)
      - **Distal defenses**: Unconscious (worldview, self-esteem bolstering)

    **Death Acceptance** (Wong et al., 1994):

    - **Three Types**:
      - **Neutral Acceptance**: Death is natural, inevitable (intellectual)
      - **Approach Acceptance**: Death as gateway (afterlife, reunion)
      - **Escape Acceptance**: Death as relief from suffering (passive suicidal)
    - **Death Acceptance** (healthy) vs **Death Anxiety** (unhealthy)

    **Neural Architecture** (Shi et al., 2017; Han et al., 2015):

    - **Anterior Cingulate Cortex (ACC)**: Death-related distress, anxiety
      - Mortality salience → ACC activation (conflict, threat)

    - **Medial PFC (mPFC)**: Self-referential death thoughts
      - "I will die" (personal mortality) → mPFC

    - **Anterior Insula**: Death anxiety, visceral fear
      - Mortality salience → insula (gut feeling of dread)

    - **Amygdala**: Fear of death (implicit)
      - Death-related stimuli → amygdala activation
      - Death acceptance → ↓ amygdala reactivity

    - **Posterior Cingulate Cortex (PCC)**: Meaning-making about death
      - Integrate mortality into life narrative

    **Neurotransmitter Systems**:

    - **Serotonin**: Death anxiety, existential distress
      - Low 5-HT → ↑ death anxiety, ↑ suicidal ideation
      - SSRIs → ↓ death anxiety (indirect, via mood)

    - **Norepinephrine**: Arousal, fear of death
      - High NE (stress) → ↑ death anxiety

    - **Oxytocin**: Attachment, death acceptance via connection
      - Secure attachment → ↓ death anxiety (not alone)

    **Mortality Salience Effects** (Burke et al., 2010):

    - **Worldview Defense**: Mortality salience → ↑ in-group bias, ↑ out-group hostility
      - Death reminder → cling to cultural values, punish violators
    - **Self-Esteem Striving**: Mortality salience → ↑ achievement, status pursuit
    - **Prosocial Behavior**: Mortality salience → ↑ generativity, legacy (leave mark)
    - **Risky Behavior**: Mortality salience → ↑ risk-taking (denial, heroism)

    **Measurement**:

    1. **Death Anxiety Scale (DAS)** (Templer, 1970):
       - 15 true/false items: "I am very much afraid to die"

    2. **Death Acceptance Scale** (Wong et al., 1994):
       - 3 subscales: Neutral, Approach, Escape acceptance

    3. **Mortality Salience Manipulation**:
       - "Please briefly describe the emotions that the thought of your own death arouses in you"
       - "Jot down, as specifically as you can, what you think will happen to you physically when you die"

    4. **Stages of Change (Death Acceptance)** (Kübler-Ross, 1969):
       - Denial → Anger → Bargaining → Depression → Acceptance

    **Individual Differences**:

    - **High death acceptance**: Older adults, terminally ill, spiritual/religious, meaning-makers
    - **High death anxiety**: Young adults, anxious, depressed, no meaning, atheists (some)
    - **U-shaped curve**: High anxiety (youth), low (midlife), varies (older age - acceptance or denial)

    **Clinical Relevance**:

    - **Terminal Illness**: Death awareness, acceptance crucial
      - Dignity therapy, life review → ↑ acceptance, ↓ distress
      - Meaning-making → peaceful death (e.g., hospice)

    - **Anxiety Disorders**: Death anxiety as core fear
      - Panic disorder: Fear of dying (misinterpret body sensations)
      - GAD: Worry about death, illness, loss
      - CBT: Expose to death-related thoughts, reduce avoidance

    - **Depression**: Suicidal ideation as escape acceptance
      - "Death as relief from suffering"
      - Suicide prevention: ↑ reasons for living, ↓ death ideation

    - **PTSD**: Trauma → heightened mortality salience
      - Near-death experience → hypervigilance, death anxiety
      - Meaning-making → integrate trauma, accept mortality

    - **Existential Crisis**: Confronting mortality → search for meaning
      - Midlife crisis: Awareness of aging, limited time
      - Existential therapy: Accept death, live authentically

    **Interventions**:

    - **Existential Therapy** (Yalom, 1980):
      - Confront death anxiety directly (not avoid)
      - Accept mortality → live more fully (carpe diem)

    - **Meaning-Centered Psychotherapy** (Breitbart et al., 2010):
      - For terminal cancer: Find meaning → accept death
      - Legacy project → symbolic immortality

    - **Dignity Therapy** (Chochinov et al., 2005):
      - Life review, create legacy document
      - ↑ dignity, ↓ death distress (end-of-life)

    - **Mindfulness of Death** (Buddhist practice):
      - Contemplate impermanence, mortality
      - Paradox: Death awareness → appreciate life

    **Decay** (60 min): Death awareness fluctuates (can be triggered or avoided).
    Mortality salience → defenses activated. Decay = return to baseline denial.
    Restored by death reminders, reflection, existential events.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 60 minutes (moderate decay, fluctuates with reminders)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["death_awareness", "mortality_salience", "TMT", "terror_management"],
    metadata: %{
      category: "existential_concerns",
      brain_regions: [
        "ACC_anterior_cingulate_cortex_death_related_distress_anxiety_mortality_salience_activation_conflict_threat",
        "mPFC_medial_PFC_self_referential_death_thoughts_I_will_die_personal_mortality",
        "anterior_insula_death_anxiety_visceral_fear_mortality_salience_gut_feeling_dread",
        "amygdala_fear_death_implicit_death_related_stimuli_activation_acceptance_decrease_reactivity",
        "PCC_posterior_cingulate_cortex_meaning_making_death_integrate_mortality_life_narrative"
      ],
      neurotransmitters: [
        "serotonin_death_anxiety_existential_distress_low_5HT_suicidal_ideation_SSRIs_decrease_anxiety",
        "norepinephrine_arousal_fear_death_high_NE_stress_increase_death_anxiety",
        "oxytocin_attachment_death_acceptance_connection_secure_attachment_decrease_death_anxiety_not_alone"
      ],
      terror_management_theory: [
        "greenberg_1986_mortality_salience_awareness_inevitable_death_anxiety",
        "terror_management_defend_death_anxiety_cultural_worldview_meaning_values_afterlife_self_esteem_valuable_symbolic_immortality",
        "dual_process_proximal_defenses_conscious_suppress_death_thoughts_distal_defenses_unconscious_worldview_self_esteem"
      ],
      death_acceptance: [
        "wong_1994_three_types_neutral_acceptance_natural_inevitable_intellectual",
        "approach_acceptance_death_gateway_afterlife_reunion",
        "escape_acceptance_death_relief_suffering_passive_suicidal",
        "death_acceptance_healthy_vs_death_anxiety_unhealthy"
      ],
      mortality_salience_effects: [
        "burke_2010_worldview_defense_mortality_salience_in_group_bias_out_group_hostility_cling_cultural_punish",
        "self_esteem_striving_mortality_salience_achievement_status_pursuit",
        "prosocial_behavior_mortality_salience_generativity_legacy_leave_mark",
        "risky_behavior_mortality_salience_risk_taking_denial_heroism"
      ],
      measurement: [
        "DAS_death_anxiety_scale_templer_1970_15_true_false_afraid_die",
        "death_acceptance_scale_wong_1994_3_subscales_neutral_approach_escape",
        "mortality_salience_manipulation_briefly_describe_emotions_death_arouses_what_happens_physically",
        "kubler_ross_1969_stages_denial_anger_bargaining_depression_acceptance"
      ],
      clinical: [
        "terminal_illness_death_awareness_acceptance_crucial_dignity_therapy_life_review_decrease_distress_hospice",
        "anxiety_disorders_death_anxiety_core_fear_panic_disorder_dying_GAD_worry_death_illness_CBT_expose",
        "depression_suicidal_ideation_escape_acceptance_death_relief_suffering_suicide_prevention_reasons_living",
        "PTSD_trauma_heightened_mortality_salience_near_death_hypervigilance_death_anxiety_meaning_making_integrate",
        "existential_crisis_confronting_mortality_search_meaning_midlife_crisis_aging_limited_time_existential_therapy"
      ],
      interventions: [
        "existential_therapy_yalom_1980_confront_death_anxiety_directly_accept_mortality_live_fully_carpe_diem",
        "meaning_centered_psychotherapy_breitbart_2010_terminal_cancer_find_meaning_accept_death_legacy_symbolic_immortality",
        "dignity_therapy_chochinov_2005_life_review_create_legacy_document_dignity_decrease_death_distress_end_life",
        "mindfulness_death_buddhist_practice_contemplate_impermanence_mortality_paradox_death_awareness_appreciate_life"
      ]
    }
  )

  defresonance(:death_awareness,
    influences: [
      # Death awareness → existential anxiety (immediate)
      {:existential_anxiety, 0.8, delay: 0},
      # Death awareness → meaning in life (30s)
      {:meaning_in_life, 0.7, delay: 30},
      # Death awareness → values clarification (60s)
      {:values_clarification, 0.7, delay: 60},
      # Death awareness → legacy concerns (60s)
      {:legacy_concerns, 0.6, delay: 60},
      # Death awareness → present moment awareness (30s)
      {:present_moment_awareness, 0.6, delay: 30}
    ]
  )

  defmodality(:existential_anxiety,
    layer: :l11_existential,
    name: "Existential Anxiety (Fundamental Life Concerns)",
    description: """
    Anxiety arising from existential givens: death, freedom, isolation, meaninglessness.
    Range: 0.0 (no existential anxiety) to 1.0 (overwhelming existential dread).

    **Existential Anxiety** (May, 1950; Yalom, 1980):

    - **Normal Anxiety**: Proportionate to threat, motivates growth (existential awareness)
    - **Neurotic Anxiety**: Disproportionate, avoidance-based, paralyzing
    - **Four Existential Givens** (Yalom, 1980):
      - **Death**: Awareness of mortality → death anxiety
      - **Freedom**: Responsibility for choices → anxiety of uncertainty
      - **Isolation**: Fundamental aloneness → loneliness anxiety
      - **Meaninglessness**: No inherent purpose → existential vacuum anxiety

    **Types of Existential Anxiety**:

    1. **Death Anxiety**: Fear of non-existence, annihilation
    2. **Freedom Anxiety**: Overwhelmed by choices, responsibility (Sartre: "condemned to be free")
    3. **Isolation Anxiety**: Cannot fully know/be known by others (existential loneliness)
    4. **Meaninglessness Anxiety**: Life has no inherent meaning (absurdity)

    **Neural Architecture** (Paulus & Stein, 2006; Etkin & Wager, 2007):

    - **Amygdala**: Fear, threat detection (existential threats)
      - Death anxiety, isolation anxiety → amygdala hyperactivity
      - Trait anxiety → larger amygdala volume

    - **Anterior Cingulate Cortex (ACC)**: Uncertainty, conflict
      - Freedom anxiety (choice overload) → ACC activation
      - Subgenual ACC (sgACC): Existential distress, hopelessness

    - **Anterior Insula**: Interoceptive anxiety (body sensations)
      - Visceral existential dread → insula activation
      - Anxiety sensitivity: Interoception → catastrophic interpretation

    - **Medial PFC (mPFC)**: Self-referential worry
      - "What's the meaning of my life?" (existential rumination)

    - **Bed Nucleus of Stria Terminalis (BNST)**: Sustained anxiety (not acute fear)
      - Existential anxiety (diffuse, prolonged) → BNST (not amygdala)

    **Neurotransmitter Systems**:

    - **GABA**: Inhibitory, reduces anxiety
      - Benzodiazepines (e.g., alprazolam) → ↑ GABA → ↓ existential anxiety (short-term)
      - Low GABA → anxiety disorders

    - **Serotonin**: Mood, anxiety regulation
      - Low 5-HT → ↑ anxiety, ↑ rumination
      - SSRIs (e.g., sertraline) → ↓ existential anxiety (long-term)

    - **Norepinephrine**: Arousal, vigilance
      - High NE → hyperarousal, catastrophizing
      - β-blockers (e.g., propranolol) → ↓ physical anxiety symptoms

    - **CRF (Corticotropin-Releasing Factor)**: Stress hormone
      - Chronic existential stress → HPA axis dysregulation → ↑ cortisol

    **Measurement**:

    1. **Existential Anxiety Questionnaire (EAQ)** (Weems et al., 2004):
       - 3 subscales: Death anxiety, Freedom anxiety, Meaninglessness anxiety

    2. **Death Anxiety Scale (DAS)** (Templer, 1970):
       - 15 items: Specific to death anxiety

    3. **State-Trait Anxiety Inventory (STAI)** (Spielberger, 1983):
       - Not existential-specific but captures trait anxiety (includes existential)

    4. **Existential Concerns Questionnaire (ECQ)** (van Bruggen et al., 2017):
       - 37 items across 5 themes: Mortality, Loneliness, Freedom, Meaninglessness, Identity

    **Individual Differences**:

    - **High existential anxiety**: Anxious temperament, trauma, existential crisis, adolescence, midlife
    - **Low existential anxiety**: Meaning-makers, secure attachment, spiritual/religious, older adults (acceptance)
    - **Protective factors**: Meaning in life, social connection, spirituality, acceptance

    **Clinical Relevance**:

    - **Generalized Anxiety Disorder (GAD)**: Chronic existential worry
      - "What if something bad happens?" (uncertainty anxiety)
      - Intolerance of uncertainty → existential anxiety

    - **Panic Disorder**: Death anxiety, loss of control
      - Panic attack → "I'm going to die" (catastrophic misinterpretation)
      - Anxiety sensitivity → panic vulnerability

    - **Depression**: Meaninglessness anxiety, hopelessness
      - "Life has no meaning" → existential despair
      - Suicidal ideation as escape from existential pain

    - **Existential OCD**: Obsessions about meaning, death, existence
      - "What if there's no purpose?" (intrusive existential thoughts)
      - Compulsions: Ruminate, seek reassurance

    - **PTSD**: Shattered assumptions, existential threat
      - Trauma → "World is not safe" (existential insecurity)
      - Hypervigilance, re-experiencing existential threat

    **Interventions**:

    - **Existential Therapy** (May, 1950; Yalom, 1980):
      - Confront existential givens (not avoid)
      - Find personal meaning despite anxiety
      - "Anxiety of being" vs "anxiety of non-being"

    - **Acceptance and Commitment Therapy (ACT)** (Hayes et al., 1999):
      - Accept existential anxiety (not eliminate)
      - Commit to values-based action despite anxiety
      - Psychological flexibility

    - **Mindfulness-Based Stress Reduction (MBSR)** (Kabat-Zinn, 1990):
      - Present-moment focus → ↓ existential rumination
      - 8 weeks → ↓ anxiety, ↑ acceptance

    - **Logotherapy** (Frankl, 1959):
      - Find meaning → reduce meaninglessness anxiety
      - "He who has a why can bear any how"

    - **Pharmacotherapy**: SSRIs (sertraline, escitalopram) for chronic existential anxiety
      - Benzodiazepines for acute (short-term only)

    **Decay** (60 min): Existential anxiety fluctuates (triggered by existential reminders).
    Defenses activated → temporary relief. Chronic anxiety = persistent low-level.
    Restored (worsened) by stress, loss, trauma; reduced by meaning, connection, acceptance.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.4},
    decay: :exponential,
    # 60 minutes (moderate decay, fluctuates with triggers)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["existential_anxiety", "death_anxiety", "freedom_anxiety", "meaninglessness"],
    metadata: %{
      category: "existential_concerns",
      brain_regions: [
        "amygdala_fear_threat_detection_existential_threats_death_isolation_anxiety_hyperactivity_trait_anxiety_larger",
        "ACC_anterior_cingulate_cortex_uncertainty_conflict_freedom_anxiety_choice_overload_sgACC_existential_distress",
        "anterior_insula_interoceptive_anxiety_body_sensations_visceral_existential_dread_anxiety_sensitivity",
        "mPFC_medial_PFC_self_referential_worry_meaning_life_existential_rumination",
        "BNST_bed_nucleus_stria_terminalis_sustained_anxiety_not_acute_fear_diffuse_prolonged"
      ],
      neurotransmitters: [
        "GABA_inhibitory_reduces_anxiety_benzodiazepines_alprazolam_short_term_low_GABA_anxiety_disorders",
        "serotonin_mood_anxiety_regulation_low_5HT_anxiety_rumination_SSRIs_sertraline_long_term",
        "norepinephrine_arousal_vigilance_high_NE_hyperarousal_catastrophizing_beta_blockers_propranolol_physical_symptoms",
        "CRF_corticotropin_releasing_factor_stress_hormone_chronic_existential_stress_HPA_axis_dysregulation_cortisol"
      ],
      existential_anxiety: [
        "may_1950_yalom_1980_normal_anxiety_proportionate_threat_motivates_growth_neurotic_anxiety_disproportionate_avoidance_paralyzing",
        "four_existential_givens_yalom_death_mortality_freedom_responsibility_isolation_aloneness_meaninglessness_no_purpose"
      ],
      types_existential_anxiety: [
        "death_anxiety_fear_non_existence_annihilation",
        "freedom_anxiety_overwhelmed_choices_responsibility_sartre_condemned_be_free",
        "isolation_anxiety_cannot_fully_know_be_known_others_existential_loneliness",
        "meaninglessness_anxiety_life_no_inherent_meaning_absurdity"
      ],
      measurement: [
        "EAQ_existential_anxiety_questionnaire_weems_2004_3_subscales_death_freedom_meaninglessness",
        "DAS_death_anxiety_scale_templer_1970_15_items_specific_death",
        "STAI_state_trait_anxiety_inventory_spielberger_1983_not_existential_specific_captures_trait",
        "ECQ_existential_concerns_questionnaire_van_bruggen_2017_37_items_5_themes_mortality_loneliness_freedom_meaninglessness_identity"
      ],
      clinical: [
        "GAD_generalized_anxiety_disorder_chronic_existential_worry_what_if_uncertainty_anxiety_intolerance_uncertainty",
        "panic_disorder_death_anxiety_loss_control_panic_attack_going_to_die_catastrophic_misinterpretation_anxiety_sensitivity",
        "depression_meaninglessness_anxiety_hopelessness_life_no_meaning_existential_despair_suicidal_ideation_escape_pain",
        "existential_OCD_obsessions_meaning_death_existence_what_if_no_purpose_intrusive_existential_thoughts_ruminate_reassurance",
        "PTSD_shattered_assumptions_existential_threat_trauma_world_not_safe_existential_insecurity_hypervigilance"
      ],
      interventions: [
        "existential_therapy_may_1950_yalom_1980_confront_existential_givens_not_avoid_find_personal_meaning_despite_anxiety",
        "ACT_acceptance_commitment_therapy_hayes_1999_accept_existential_anxiety_not_eliminate_commit_values_based_action_psychological_flexibility",
        "MBSR_mindfulness_based_stress_reduction_kabat_zinn_1990_present_moment_focus_decrease_existential_rumination_8_weeks",
        "logotherapy_frankl_1959_find_meaning_reduce_meaninglessness_anxiety_who_has_why_bear_any_how",
        "pharmacotherapy_SSRIs_sertraline_escitalopram_chronic_benzodiazepines_acute_short_term_only"
      ]
    }
  )

  defresonance(:existential_anxiety,
    influences: [
      # Existential anxiety → meaning search (immediate)
      {:meaning_search, 0.7, delay: 0},
      # Existential anxiety → rumination (immediate)
      {:rumination, 0.7, delay: 0},
      # Existential anxiety → avoidance (30s)
      {:avoidance_behavior, 0.6, delay: 30},
      # Existential anxiety → depression (60s)
      {:depression, 0.6, delay: 60},
      # Existential anxiety → substance use (60s, maladaptive coping)
      {:substance_use_risk, 0.5, delay: 60}
    ]
  )
end
