defmodule Prismatic.Modalities.Definitions.L12Transcendent do
  @moduledoc """
  Layer 12: Transcendent Modalities (8 modalities)

  Transcendent experiences - peak experiences, flow states, awe, self-transcendence,
  mystical states, and expanded consciousness. These modalities represent the highest
  levels of human experience involving dissolution of ego boundaries, unity consciousness,
  and profound altered states.

  ## Theoretical Foundations

  - **Peak Experiences** (Maslow, 1962)
    - Self-actualization moments, transcendent joy, unity
    - Characteristics: Loss of time, ego transcendence, intrinsic value
  - **Flow Theory** (Csikszentmihalyi, 1990)
    - Optimal experience, complete absorption in activity
    - Challenge-skill balance, clear goals, immediate feedback
  - **Awe** (Keltner & Haidt, 2003)
    - Vastness (perceived greatness) + Need for accommodation (update schemas)
    - Diminished self, time dilation, prosocial behavior
  - **Self-Transcendence** (Reed, 1991; Cloninger, 2004)
    - Expansion beyond personal concerns, boundaries
    - Connection to larger whole (nature, humanity, cosmos, divine)
  - **Mystical Experience** (James, 1902; Stace, 1960)
    - Ineffability, noetic quality, transiency, passivity
    - Unity consciousness (introvertive/extrovertive)

  ## Neural Architecture

  - **Default Mode Network (DMN)**: Ego dissolution, self-transcendence
    - **mPFC, PCC**: Self-referential processing (↓ activity → ego dissolution)
    - Psychedelics, meditation → ↓ DMN → transcendence
  - **Parietal Cortex**: Self-other boundaries, spatial processing
    - ↓ parietal → boundary dissolution, unity experience
  - **Anterior Cingulate Cortex (ACC)**: Absorption, effortless attention
    - Flow states → ↓ ACC (reduced cognitive control)
  - **Dopamine/Serotonin Systems**: Reward, meaning, altered states
    - Psychedelics (5-HT2A agonists) → mystical experiences

  ## Categories

  - **Optimal Experience**: flow_state, peak_experience
  - **Vastness & Wonder**: awe_experience, cosmic_consciousness
  - **Self-Transcendence**: self_transcendence, unity_consciousness
  - **Mystical States**: mystical_experience, spiritual_experience

  ## Typical Decay

  Transcendent modalities use exponential decay with half-lives ranging from
  30 minutes (flow state - fragile) to 720 minutes (mystical experience - lasting impact).
  Transcendent states are transient by nature but can have enduring aftereffects
  on personality, values, and well-being.

  ## Resonance Patterns

  Transcendent modalities bidirectionally influence:
  - L11 Existential (meaning in life, death acceptance, existential fulfillment)
  - L6 Motivational (intrinsic motivation, self-actualization)
  - L5 Meta-cognitive (insight, perspective shift, self-awareness)
  - L8 Temporal (timelessness, present moment, time dilation)

  ## Clinical & Research Relevance

  - **Well-Being** - Peak experiences → lasting ↑ life satisfaction, meaning
  - **Creativity** - Flow states → enhanced performance, innovation
  - **Mental Health** - Awe, self-transcendence → ↓ depression, anxiety
  - **Psychedelic Therapy** - Mystical experiences predict therapeutic outcomes
  - **End-of-Life** - Transcendent experiences → death acceptance, peace
  - **PTSD** - MDMA-assisted therapy → self-transcendence → healing
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # OPTIMAL EXPERIENCE MODALITIES
  # ==========================================================================

  defmodality(:flow_state,
    layer: :l12_transcendent,
    name: "Flow State (Optimal Experience)",
    description: """
    Complete absorption in challenging activity; effortless attention, time distortion.
    Range: 0.0 (no flow, boredom/anxiety) to 1.0 (complete flow, optimal experience).

    **Flow Theory** (Csikszentmihalyi, 1990):

    - **Definition**: Optimal experience where skill matches challenge
      - "Being completely involved in an activity for its own sake"
      - Time flies, self-consciousness disappears, actions flow effortlessly
    - **Flow Channel**: Balance between challenge (high) and skill (high)
      - High challenge + Low skill → Anxiety
      - Low challenge + High skill → Boredom
      - Low challenge + Low skill → Apathy
      - High challenge + High skill → **FLOW**

    **Nine Dimensions of Flow** (Csikszentmihalyi, 1990):

    1. **Challenge-Skill Balance**: Optimal difficulty (not too hard/easy)
    2. **Action-Awareness Merging**: Automatic, effortless actions
    3. **Clear Goals**: Know exactly what to do (immediate)
    4. **Unambiguous Feedback**: Instant knowledge of progress
    5. **Concentration on Task**: Complete focus, no distractions
    6. **Sense of Control**: Mastery, competence (not domination)
    7. **Loss of Self-Consciousness**: No self-monitoring, ego dissolution
    8. **Time Distortion**: Hours feel like minutes (usually fast)
    9. **Autotelic Experience**: Intrinsically rewarding (end in itself)

    **Neural Architecture** (Ulrich et al., 2016; Harris et al., 2017):

    - **Transient Hypofrontality** (Dietrich, 2004):
      - **↓ Dorsolateral PFC (dlPFC)**: Reduced cognitive control, self-monitoring
      - **↓ Medial PFC (mPFC)**: Ego dissolution, no self-consciousness
      - **↓ Anterior Cingulate Cortex (ACC)**: Effortless attention (no conflict)
      - Result: Implicit processing, automatic actions, flow

    - **Enhanced Task-Relevant Networks**:
      - Motor cortex, sensory cortex, cerebellum (for motor flow)
      - Heightened efficiency, reduced metabolic cost

    - **Reward System Activation**:
      - Ventral striatum, nucleus accumbens: Intrinsic reward
      - Dopamine release → pleasure, motivation to repeat

    - **Default Mode Network (DMN)**: Deactivated
      - ↓ mPFC, PCC → reduced self-referential thought
      - Present-moment focus (not past/future rumination)

    **Neurotransmitter Systems**:

    - **Dopamine**: Reward, motivation, focused attention
      - Flow → dopamine release (intrinsic reward)
      - "Flow junkies": Seek flow for DA hit (extreme sports, gaming)

    - **Norepinephrine**: Arousal, alertness, heightened focus
      - Optimal arousal for flow (Yerkes-Dodson curve)

    - **Endorphins**: Pain suppression, pleasure (physical flow)
      - Runners high, extreme sports → endorphin release

    - **Anandamide**: Endocannabinoid, lateral thinking, time distortion
      - Flow → anandamide (bliss molecule)

    - **Serotonin**: Post-flow afterglow, well-being

    **Measurement**:

    1. **Flow State Scale (FSS)** (Jackson & Marsh, 1996):
       - 36 items across 9 dimensions
       - 5-point Likert scale

    2. **Core Flow State Scale (C-FSS)** (Martin & Jackson, 2008):
       - 10 items: Short version of FSS

    3. **Experience Sampling Method (ESM)** (Csikszentmihalyi & Larson, 1987):
       - Beeper method: Random prompts throughout day
       - "What are you doing? Challenge? Skill? Mood?"

    4. **Flow Short Scale (FKS)** (Rheinberg et al., 2003):
       - 10 items: German flow scale (validated cross-culturally)

    **Individual Differences**:

    - **High flow**: Athletes, musicians, gamers, surgeons, creatives (autotelic personality)
    - **Low flow**: Anxious, depressed, bored, unskilled, unclear goals
    - **Autotelic Personality**: Intrinsically motivated, seek challenges, enjoy mastery

    **Clinical Relevance**:

    - **Depression**: Anhedonia → no flow, no intrinsic reward
      - Behavioral activation → engage in flow activities → ↓ depression
      - Flow therapy: Find challenge-skill balance activities

    - **ADHD**: Hyperfocus (flow) in high-interest activities
      - Video games → flow (but not homework)
      - Use flow activities for motivation, skill-building

    - **Anxiety**: High challenge + low perceived skill → anxiety (not flow)
      - Build skills → shift from anxiety to flow zone
      - Exposure therapy: Gradual skill-building

    - **Addiction**: Pathological flow (e.g., gaming addiction)
      - Escape into flow → neglect responsibilities
      - Balance: Healthy flow without harm

    - **Performance Enhancement**: Athletes, musicians, surgeons
      - Flow training → peak performance
      - Mindfulness, pre-performance routines → enter flow

    **Interventions**:

    - **Flow Training** (Csikszentmihalyi, 1990):
      - Identify flow activities (match challenge-skill)
      - Set clear goals, seek immediate feedback
      - Eliminate distractions, focus completely

    - **Mindfulness-Based Flow**: Present-moment attention → flow
      - MBSR adapted for flow (Gardner & Moore, 2007)

    - **Performance Psychology**: Flow induction for athletes
      - Pre-performance routines, visualization, optimal arousal

    - **Game Design**: Flow principles in video games
      - Progressive difficulty, immediate feedback, clear goals

    **Decay** (30 min): Flow state fragile, easily disrupted (interruptions).
    Collapses rapidly with distraction, failure, self-consciousness.
    Restored by re-engagement, optimal challenge-skill balance.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 30 minutes (rapid decay, fragile state)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["flow_state", "optimal_experience", "csikszentmihalyi", "transient_hypofrontality"],
    metadata: %{
      category: "optimal_experience",
      brain_regions: [
        "transient_hypofrontality_dietrich_2004_decrease_dlPFC_cognitive_control_self_monitoring_mPFC_ego_dissolution_ACC_effortless",
        "enhanced_task_relevant_networks_motor_cortex_sensory_cortex_cerebellum_efficiency_reduced_metabolic",
        "reward_system_ventral_striatum_nucleus_accumbens_intrinsic_reward_dopamine_release_pleasure_motivation",
        "DMN_default_mode_network_deactivated_decrease_mPFC_PCC_reduced_self_referential_thought_present_moment"
      ],
      neurotransmitters: [
        "dopamine_reward_motivation_focused_attention_flow_release_intrinsic_reward_flow_junkies_seek_DA_hit",
        "norepinephrine_arousal_alertness_heightened_focus_optimal_arousal_yerkes_dodson_curve",
        "endorphins_pain_suppression_pleasure_physical_flow_runners_high_extreme_sports",
        "anandamide_endocannabinoid_lateral_thinking_time_distortion_flow_bliss_molecule",
        "serotonin_post_flow_afterglow_well_being"
      ],
      flow_theory: [
        "csikszentmihalyi_1990_optimal_experience_skill_matches_challenge_completely_involved_activity_own_sake",
        "flow_channel_high_challenge_high_skill_FLOW_high_challenge_low_skill_anxiety_low_challenge_high_skill_boredom_low_both_apathy"
      ],
      nine_dimensions: [
        "challenge_skill_balance_optimal_difficulty_not_too_hard_easy",
        "action_awareness_merging_automatic_effortless_actions",
        "clear_goals_know_exactly_what_do_immediate",
        "unambiguous_feedback_instant_knowledge_progress",
        "concentration_task_complete_focus_no_distractions",
        "sense_control_mastery_competence_not_domination",
        "loss_self_consciousness_no_self_monitoring_ego_dissolution",
        "time_distortion_hours_feel_minutes_usually_fast",
        "autotelic_experience_intrinsically_rewarding_end_itself"
      ],
      measurement: [
        "FSS_flow_state_scale_jackson_marsh_1996_36_items_9_dimensions_5_point",
        "C_FSS_core_flow_state_scale_martin_jackson_2008_10_items_short_version",
        "ESM_experience_sampling_method_csikszentmihalyi_larson_1987_beeper_random_prompts_challenge_skill_mood",
        "FKS_flow_short_scale_rheinberg_2003_10_items_german_validated_cross_culturally"
      ],
      clinical: [
        "depression_anhedonia_no_flow_no_intrinsic_reward_behavioral_activation_engage_flow_activities",
        "ADHD_hyperfocus_flow_high_interest_activities_video_games_not_homework_use_flow_motivation",
        "anxiety_high_challenge_low_perceived_skill_anxiety_not_flow_build_skills_shift_anxiety_to_flow",
        "addiction_pathological_flow_gaming_addiction_escape_into_flow_neglect_responsibilities_balance_healthy",
        "performance_enhancement_athletes_musicians_surgeons_flow_training_peak_performance_mindfulness_pre_performance_routines"
      ],
      interventions: [
        "flow_training_csikszentmihalyi_1990_identify_flow_activities_match_challenge_skill_clear_goals_immediate_feedback_eliminate_distractions",
        "mindfulness_based_flow_present_moment_attention_MBSR_adapted_gardner_moore_2007",
        "performance_psychology_flow_induction_athletes_pre_performance_routines_visualization_optimal_arousal",
        "game_design_flow_principles_video_games_progressive_difficulty_immediate_feedback_clear_goals"
      ]
    }
  )

  defresonance(:flow_state,
    influences: [
      # Flow → peak experience (immediate)
      {:peak_experience, 0.7, delay: 0},
      # Flow → intrinsic motivation (immediate)
      {:intrinsic_motivation, 0.8, delay: 0},
      # Flow → present moment awareness (immediate)
      {:present_moment_awareness, 0.8, delay: 0},
      # Flow → performance (30s)
      {:performance, 0.7, delay: 30},
      # Flow → well-being (60s)
      {:well_being, 0.6, delay: 60}
    ]
  )

  defmodality(:peak_experience,
    layer: :l12_transcendent,
    name: "Peak Experience (Self-Actualization Moments)",
    description: """
    Rare moments of highest happiness, fulfillment, transcendence; Maslow's peak experiences.
    Range: 0.0 (no peak experience) to 1.0 (profound transcendent peak).

    **Peak Experiences** (Maslow, 1962, 1964):

    - **Definition**: Rare, exciting, oceanic, deeply moving, exhilarating, elevating experiences
      - Generate advanced form of perceiving reality (B-cognition vs D-cognition)
      - Self-actualization moments (characteristic of self-actualizing people)
    - **Triggers**: Beauty, nature, love, sex, music, art, insight, childbirth, creative work
    - **Not Mystical**: Peak experiences secular (Maslow), mystical experiences religious

    **Characteristics of Peak Experiences** (Maslow, 1962):

    1. **Disorientation in Time & Space**: Timelessness, spacelessness
    2. **Ego Transcendence**: Loss of self-consciousness, boundary dissolution
    3. **Perception of Unity**: Everything interconnected, "one with universe"
    4. **Perception of Goodness**: World is good, right, desirable (not evil)
    5. **Intrinsic Value**: Experience valuable for its own sake (not means)
    6. **Passive, Receptive**: Experience happens to you (not controlled)
    7. **Awe, Wonder, Reverence**: Profound emotion (not ordinary happiness)
    8. **Gratitude**: Deep thankfulness for existence
    9. **Ineffability**: Can't fully describe in words
    10. **Aftereffects**: Lasting ↑ well-being, meaning, life satisfaction

    **B-Cognition vs D-Cognition** (Maslow):

    - **B-Cognition (Being)**: Peak experience perception
      - Whole, complete, unified, transcendent perception
      - Non-judgmental, ego-less, timeless, intrinsically valuable
    - **D-Cognition (Deficiency)**: Ordinary perception
      - Fragmented, judgmental, self-centered, time-bound, instrumentally valued

    **Neural Architecture** (Yaden et al., 2017; Carhart-Harris & Friston, 2019):

    - **Default Mode Network (DMN)**: Ego dissolution
      - ↓ mPFC, PCC → self-boundary dissolution, unity
      - Similar to psychedelics, meditation (↓ DMN → transcendence)

    - **Parietal Cortex**: Self-other boundaries
      - ↓ parietal → boundary dissolution (d'Aquili & Newberg, 1999)
      - "Oneness" experience

    - **Anterior Cingulate Cortex (ACC)**: Emotional salience
      - Peak experience → ACC activation (profound emotion)

    - **Reward System**: Intense positive affect
      - Ventral tegmental area (VTA), nucleus accumbens
      - Dopamine, endorphins, endocannabinoids

    - **Temporal Lobe**: Mystical/spiritual experiences
      - Temporal lobe epilepsy → peak-like experiences (Persinger)
      - "God helmet" (controversial)

    **Neurotransmitter Systems**:

    - **Dopamine**: Reward, pleasure, peak positive affect
      - Peak experience → massive DA release (euphoria)

    - **Endorphins**: Bliss, pain relief, oceanic feeling
      - Runner's high, orgasm, childbirth → endorphin peak

    - **Serotonin**: Meaning, significance, spiritual feelings
      - 5-HT2A receptor activation (similar to psychedelics)

    - **Oxytocin**: Connection, love-based peak experiences
      - Childbirth, bonding, connection → oxytocin peak

    - **Endocannabinoids**: Bliss, time distortion
      - "Anandamide" (Sanskrit: bliss, joy)

    **Measurement**:

    1. **Peak Experience Scale** (Mathes et al., 1982):
       - 70 items based on Maslow's characteristics
       - "I felt a sense of oneness with everything"

    2. **Mystical Experience Questionnaire (MEQ)** (Pahnke, 1966; MacLean et al., 2012):
       - 30 items (adapted for peak experiences)
       - Unity, transcendence of time/space, ineffability, sacredness

    3. **Transcendence Scale** (Piedmont, 1999):
       - Spiritual transcendence (includes peak experiences)

    4. **Narrative Analysis**: Open-ended descriptions
       - "Describe your most profound experience"

    **Individual Differences**:

    - **High frequency**: Self-actualizers, creatives, spiritual seekers, nature lovers
    - **Low frequency**: Depressed, materialistic, ego-focused, disconnected
    - **Triggers vary**: Some via nature, others via art, love, insight, psychedelics

    **Clinical Relevance**:

    - **Depression**: Absence of peak experiences → meaninglessness
      - Behavioral activation → seek peak activities (nature, music, connection)
      - Psychedelic therapy → peak experiences → lasting ↓ depression

    - **Psychedelic-Assisted Therapy**: Peak/mystical experiences predict outcomes
      - Psilocybin → peak experiences → ↓ depression, anxiety (Griffiths et al., 2016)
      - MDMA → peak connection → PTSD healing (Mithoefer et al., 2018)

    - **Terminal Illness**: Peak experiences → death acceptance
      - Psilocybin for cancer-related anxiety → peak experiences → ↓ death anxiety
      - "Death becomes less frightening, life more meaningful"

    - **Addiction**: Peak experiences → motivation for recovery
      - Spiritual awakening (12-step) as peak experience
      - Psychedelic therapy → transcendent insight → quit substance

    - **PTSD**: Peak experiences during therapy → healing
      - MDMA-assisted therapy → peak connection, self-compassion → integration

    **Interventions**:

    - **Psychedelic Therapy** (Griffiths et al., 2016):
      - Psilocybin (25mg) → peak/mystical experiences → lasting benefits
      - Set & setting crucial (preparation, safe space, integration)

    - **Nature Immersion**: Wilderness, mountains, ocean → peak experiences
      - Shinrin-yoku (forest bathing), wilderness therapy

    - **Sacred Ceremonies**: Rituals designed to induce peak states
      - Indigenous ceremonies (ayahuasca, peyote), religious rituals

    - **Peak Experience Cultivation** (Maslow, 1962):
      - Openness to experience, seek beauty, engage fully
      - Meditation, music, art, love, creative work

    **Decay** (720 min): Peak experiences transient (minutes to hours) but lasting aftereffects.
    The experience itself decays rapidly, but memory and impact persist (weeks, months, lifetime).
    Restored (triggered) by similar contexts, reminders, re-engagement.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 720 minutes (12 hours - slow decay due to lasting impact)
    decay_params: %{half_life: 43_200},
    unit: "normalized",
    tags: ["peak_experience", "maslow", "self_actualization", "transcendence"],
    metadata: %{
      category: "optimal_experience",
      brain_regions: [
        "DMN_default_mode_network_ego_dissolution_decrease_mPFC_PCC_self_boundary_dissolution_unity_psychedelics_meditation",
        "parietal_cortex_self_other_boundaries_decrease_parietal_boundary_dissolution_d_aquili_newberg_1999_oneness",
        "ACC_anterior_cingulate_cortex_emotional_salience_peak_experience_activation_profound_emotion",
        "reward_system_VTA_nucleus_accumbens_intense_positive_affect_dopamine_endorphins_endocannabinoids",
        "temporal_lobe_mystical_spiritual_experiences_temporal_lobe_epilepsy_peak_like_persinger_god_helmet"
      ],
      neurotransmitters: [
        "dopamine_reward_pleasure_peak_positive_affect_peak_experience_massive_DA_release_euphoria",
        "endorphins_bliss_pain_relief_oceanic_feeling_runners_high_orgasm_childbirth_endorphin_peak",
        "serotonin_meaning_significance_spiritual_feelings_5HT2A_receptor_activation_psychedelics",
        "oxytocin_connection_love_based_peak_experiences_childbirth_bonding_connection_oxytocin_peak",
        "endocannabinoids_bliss_time_distortion_anandamide_sanskrit_bliss_joy"
      ],
      peak_experiences_maslow: [
        "maslow_1962_1964_rare_exciting_oceanic_deeply_moving_exhilarating_elevating_experiences_B_cognition_D_cognition_self_actualization",
        "triggers_beauty_nature_love_sex_music_art_insight_childbirth_creative_work",
        "not_mystical_peak_experiences_secular_maslow_mystical_experiences_religious"
      ],
      characteristics: [
        "disorientation_time_space_timelessness_spacelessness",
        "ego_transcendence_loss_self_consciousness_boundary_dissolution",
        "perception_unity_everything_interconnected_one_with_universe",
        "perception_goodness_world_good_right_desirable_not_evil",
        "intrinsic_value_experience_valuable_own_sake_not_means",
        "passive_receptive_experience_happens_to_you_not_controlled",
        "awe_wonder_reverence_profound_emotion_not_ordinary_happiness",
        "gratitude_deep_thankfulness_existence",
        "ineffability_cant_fully_describe_words",
        "aftereffects_lasting_well_being_meaning_life_satisfaction"
      ],
      B_vs_D_cognition: [
        "B_cognition_being_peak_experience_perception_whole_complete_unified_transcendent_non_judgmental_ego_less_timeless_intrinsic",
        "D_cognition_deficiency_ordinary_perception_fragmented_judgmental_self_centered_time_bound_instrumental"
      ],
      measurement: [
        "peak_experience_scale_mathes_1982_70_items_maslow_characteristics_felt_sense_oneness_everything",
        "MEQ_mystical_experience_questionnaire_pahnke_1966_maclean_2012_30_items_unity_transcendence_time_space_ineffability_sacredness",
        "transcendence_scale_piedmont_1999_spiritual_transcendence_includes_peak_experiences",
        "narrative_analysis_open_ended_descriptions_describe_most_profound_experience"
      ],
      clinical: [
        "depression_absence_peak_experiences_meaninglessness_behavioral_activation_seek_peak_nature_music_connection_psychedelic_therapy",
        "psychedelic_assisted_therapy_peak_mystical_experiences_predict_outcomes_psilocybin_griffiths_2016_MDMA_mithoefer_2018_PTSD",
        "terminal_illness_peak_experiences_death_acceptance_psilocybin_cancer_anxiety_decrease_death_anxiety_life_more_meaningful",
        "addiction_peak_experiences_motivation_recovery_spiritual_awakening_12_step_psychedelic_therapy_transcendent_insight_quit",
        "PTSD_peak_experiences_therapy_healing_MDMA_assisted_peak_connection_self_compassion_integration"
      ],
      interventions: [
        "psychedelic_therapy_griffiths_2016_psilocybin_25mg_peak_mystical_experiences_lasting_benefits_set_setting_preparation_integration",
        "nature_immersion_wilderness_mountains_ocean_peak_experiences_shinrin_yoku_forest_bathing_wilderness_therapy",
        "sacred_ceremonies_rituals_designed_induce_peak_states_indigenous_ayahuasca_peyote_religious_rituals",
        "peak_experience_cultivation_maslow_1962_openness_experience_seek_beauty_engage_fully_meditation_music_art_love_creative"
      ]
    }
  )

  defresonance(:peak_experience,
    influences: [
      # Peak experience → meaning in life (immediate)
      {:meaning_in_life, 0.9, delay: 0},
      # Peak experience → self-transcendence (immediate)
      {:self_transcendence, 0.9, delay: 0},
      # Peak experience → awe (immediate)
      {:awe_experience, 0.8, delay: 0},
      # Peak experience → life satisfaction (60s)
      {:life_satisfaction, 0.8, delay: 60},
      # Peak experience → spiritual growth (60s)
      {:spiritual_growth, 0.7, delay: 60}
    ]
  )

  # ==========================================================================
  # VASTNESS & WONDER MODALITIES
  # ==========================================================================

  defmodality(:awe_experience,
    layer: :l12_transcendent,
    name: "Awe Experience (Vastness and Wonder)",
    description: """
    Experiencing vastness that transcends current understanding; profound wonder, reverence.
    Range: 0.0 (no awe) to 1.0 (overwhelming awe, transformative wonder).

    **Awe Theory** (Keltner & Haidt, 2003; Shiota et al., 2007):

    - **Two Core Features**:
      - **Vastness**: Perceived greatness (physical, social, conceptual)
        - Grand Canyon, starry sky, powerful idea, beautiful music
      - **Need for Accommodation**: Challenge to mental schemas, must update worldview
        - "Wow, I never thought about it that way" (schema shift)
    - **Prototypical Elicitors**: Nature, art, music, religious experiences, birth, death, insight

    **Types of Awe** (Keltner & Haidt, 2003):

    - **Positive Awe**: Beauty, virtue, exceptional ability (uplifting)
    - **Negative Awe**: Threat awe (fear + awe) - tornado, tyrant, war

    **Effects of Awe** (Piff et al., 2015; Rudd et al., 2012):

    1. **Diminished Self (Small Self Effect)**:
       - Feel smaller, less significant (ego shrinking)
       - ↓ self-focus, ↓ self-importance
    2. **Time Expansion**: More time available, less time pressure
       - Awe → expansive time perception (not scarcity)
    3. **Prosocial Behavior**: ↑ generosity, helping, ethical behavior
       - Small self → more for others
    4. **Humility**: ↓ narcissism, ↑ perspective-taking
    5. **Curiosity**: Want to understand vast phenomenon
    6. **Life Satisfaction**: ↑ meaning, purpose, well-being

    **Neural Architecture** (Guan et al., 2019; Sturm et al., 2013):

    - **Default Mode Network (DMN)**: Diminished self
      - ↓ mPFC → reduced self-focus, small self effect
      - Awe → DMN deactivation (similar to meditation)

    - **Salience Network**: Enhanced attention to vast stimuli
      - Anterior insula, ACC: "This is significant!"
      - Orienting to awe-inspiring stimuli

    - **Reward System**: Aesthetic pleasure, chills
      - Ventral striatum: Beauty, art, music → reward
      - Awe chills (frisson) → dopamine release

    - **Parietal Cortex**: Spatial processing, magnitude
      - Process vastness (physical/conceptual size)

    **Neurotransmitter Systems**:

    - **Dopamine**: Reward, motivation, awe pleasure
      - Beautiful stimuli → DA release
      - Aesthetic chills → phasic dopamine

    - **Oxytocin**: Social connection, prosocial awe
      - Awe → ↑ oxytocin → prosocial behavior

    - **Norepinephrine**: Arousal, attention, awe alertness
      - Orienting response to vast stimuli

    **Measurement**:

    1. **Dispositional Awe Scale** (Shiota et al., 2006):
       - 6 items: "I see beauty all around me"
       - Trait awe (proneness to experience awe)

    2. **Awe Experience Scale (AWE-S)** (Yaden et al., 2019):
       - 30 items across 6 factors: Time, self-loss, connectedness, vastness, physical, accommodation

    3. **Awe Induction**:
       - Nature videos (e.g., Planet Earth), music, art
       - Virtual reality (VR): Fly over Grand Canyon

    4. **Physiological**: Goosebumps/chills (piloerection) as awe marker

    **Individual Differences**:

    - **High awe**: Openness to experience, nature lovers, art appreciators, spiritual
    - **Low awe**: Depression, anhedonia, closed to experience, isolated
    - **Culture**: Collectivist → more awe (interconnectedness valued)

    **Clinical Relevance**:

    - **Depression**: Absence of awe, anhedonia
      - Awe walks (nature) → ↓ depression, ↑ well-being (Sturm et al., 2022)
      - Awe therapy: Expose to awe-eliciting experiences

    - **PTSD**: Trauma → loss of wonder, hypervigilance
      - Awe experiences → shift from threat to beauty
      - Nature-based therapy, wilderness programs

    - **Narcissism**: Inflated self, lack of humility
      - Awe → diminished self → ↓ narcissism (Piff et al., 2015)

    - **Existential Crisis**: Meaninglessness, despair
      - Awe → perspective shift, meaning, connectedness
      - Psychedelic therapy often induces awe

    - **Stress/Burnout**: Time scarcity, overwhelm
      - Awe → time expansion, reduced stress
      - Awe breaks at work (view nature, listen to music)

    **Interventions**:

    - **Awe Walks** (Sturm et al., 2020):
      - Walk in nature focusing on vastness (mountains, ocean, trees)
      - 15 min, 3× week → ↑ awe, ↓ distress

    - **Awe Videos/VR**: Virtual Grand Canyon, space, nature documentaries
      - Accessible awe for immobile (e.g., hospital patients)

    - **Art/Music Exposure**: Museums, concerts, sublime art
      - Aesthetic awe → meaning, connection

    - **Psychedelic Therapy**: Psilocybin, LSD → profound awe
      - Awe during session predicts therapeutic outcomes

    **Decay** (120 min): Awe experience transient (minutes) but lasting aftereffects (hours to days).
    Small self effect, prosocial boost persist. Restored by re-exposure to vastness.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.4},
    decay: :exponential,
    # 120 minutes (moderate decay, lasting aftereffects)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["awe_experience", "vastness", "wonder", "keltner"],
    metadata: %{
      category: "vastness_wonder",
      brain_regions: [
        "DMN_default_mode_network_diminished_self_decrease_mPFC_reduced_self_focus_small_self_effect_deactivation_meditation",
        "salience_network_enhanced_attention_vast_stimuli_anterior_insula_ACC_this_significant_orienting",
        "reward_system_aesthetic_pleasure_chills_ventral_striatum_beauty_art_music_reward_frisson_dopamine",
        "parietal_cortex_spatial_processing_magnitude_process_vastness_physical_conceptual_size"
      ],
      neurotransmitters: [
        "dopamine_reward_motivation_awe_pleasure_beautiful_stimuli_DA_release_aesthetic_chills_phasic",
        "oxytocin_social_connection_prosocial_awe_awe_increase_oxytocin_prosocial_behavior",
        "norepinephrine_arousal_attention_awe_alertness_orienting_response_vast_stimuli"
      ],
      awe_theory: [
        "keltner_haidt_2003_shiota_2007_two_core_features_vastness_perceived_greatness_physical_social_conceptual",
        "need_accommodation_challenge_mental_schemas_update_worldview_wow_never_thought_that_way_schema_shift",
        "prototypical_elicitors_nature_art_music_religious_experiences_birth_death_insight"
      ],
      types_awe: [
        "positive_awe_beauty_virtue_exceptional_ability_uplifting",
        "negative_awe_threat_awe_fear_plus_awe_tornado_tyrant_war"
      ],
      effects_awe: [
        "diminished_self_small_self_effect_feel_smaller_less_significant_ego_shrinking_decrease_self_focus_importance",
        "time_expansion_more_time_available_less_time_pressure_awe_expansive_time_perception_not_scarcity",
        "prosocial_behavior_generosity_helping_ethical_behavior_small_self_more_for_others",
        "humility_decrease_narcissism_increase_perspective_taking",
        "curiosity_want_understand_vast_phenomenon",
        "life_satisfaction_increase_meaning_purpose_well_being"
      ],
      measurement: [
        "dispositional_awe_scale_shiota_2006_6_items_see_beauty_all_around_trait_awe_proneness",
        "AWE_S_awe_experience_scale_yaden_2019_30_items_6_factors_time_self_loss_connectedness_vastness_physical_accommodation",
        "awe_induction_nature_videos_planet_earth_music_art_VR_virtual_reality_fly_grand_canyon",
        "physiological_goosebumps_chills_piloerection_awe_marker"
      ],
      clinical: [
        "depression_absence_awe_anhedonia_awe_walks_nature_decrease_depression_increase_well_being_sturm_2022_awe_therapy",
        "PTSD_trauma_loss_wonder_hypervigilance_awe_experiences_shift_threat_beauty_nature_based_therapy_wilderness",
        "narcissism_inflated_self_lack_humility_awe_diminished_self_decrease_narcissism_piff_2015",
        "existential_crisis_meaninglessness_despair_awe_perspective_shift_meaning_connectedness_psychedelic_therapy",
        "stress_burnout_time_scarcity_overwhelm_awe_time_expansion_reduced_stress_awe_breaks_work_nature_music"
      ],
      interventions: [
        "awe_walks_sturm_2020_walk_nature_focusing_vastness_mountains_ocean_trees_15_min_3_week_increase_awe_decrease_distress",
        "awe_videos_VR_virtual_grand_canyon_space_nature_documentaries_accessible_awe_immobile_hospital_patients",
        "art_music_exposure_museums_concerts_sublime_art_aesthetic_awe_meaning_connection",
        "psychedelic_therapy_psilocybin_LSD_profound_awe_awe_session_predicts_therapeutic_outcomes"
      ]
    }
  )

  defresonance(:awe_experience,
    influences: [
      # Awe → self-transcendence (immediate)
      {:self_transcendence, 0.8, delay: 0},
      # Awe → peak experience (immediate)
      {:peak_experience, 0.8, delay: 0},
      # Awe → prosocial behavior (30s)
      {:prosocial_behavior, 0.7, delay: 30},
      # Awe → meaning in life (60s)
      {:meaning_in_life, 0.7, delay: 60},
      # Awe → humility (60s)
      {:humility, 0.6, delay: 60}
    ]
  )

  defmodality(:cosmic_consciousness,
    layer: :l12_transcendent,
    name: "Cosmic Consciousness (Universal Awareness)",
    description: """
    Awareness of oneself as part of cosmic whole; interconnectedness with universe.
    Range: 0.0 (no cosmic awareness) to 1.0 (profound cosmic consciousness, unity with all).

    **Cosmic Consciousness** (Bucke, 1901):

    - **Definition**: Consciousness of cosmos, life and order of universe
      - "I saw that the universe is not dead matter but a living Presence"
      - Intellectual illumination, moral elevation, sense of immortality
    - **Characteristics** (Bucke, 1901):
      - Subjective light (inner illumination)
      - Moral elevation (↑ compassion, love)
      - Intellectual illumination (understand universe)
      - Sense of immortality (death is illusion)
      - Loss of fear of death
      - Ineffability (can't fully describe)

    **Related Concepts**:

    - **Oceanic Feeling** (Freud/Rolland): Limitless feeling, oneness with universe
    - **Nondual Awareness** (Advaita Vedanta): Subject-object collapse, pure awareness
    - **Collective Consciousness** (Jung): Universal unconscious, archetypes

    **Neural Architecture** (Carhart-Harris & Friston, 2019; Millière, 2017):

    - **Default Mode Network (DMN)**: Ego dissolution, boundary collapse
      - ↓ mPFC, PCC → self-boundary dissolution
      - Psychedelics (5-HT2A agonists) → ↓ DMN → cosmic consciousness

    - **Parietal Cortex**: Self-other boundary processing
      - ↓ superior parietal lobule → boundary dissolution
      - d'Aquili & Newberg (1999): "Absolute Unitary Being" (AUB)

    - **Thalamus**: Sensory gating, consciousness integration
      - ↓ thalamic filtering → sensory flooding → expanded awareness

    - **Claustrum**: Consciousness integration ("conductor" of brain)
      - Crick & Koch (2005): Claustrum = "seat of consciousness"
      - Cosmic consciousness → altered claustrum activity?

    **Neurotransmitter Systems**:

    - **Serotonin (5-HT2A)**: Psychedelic consciousness expansion
      - Psilocybin, LSD, DMT → 5-HT2A agonism → cosmic consciousness
      - ↓ DMN, ↑ entropy (brain disorder) → ego dissolution → unity

    - **Endogenous DMT**: "Spirit molecule" (Strassman, 2001)
      - Pineal gland DMT (controversial) → mystical states?

    - **Glutamate**: Consciousness, neural integration
      - NMDA receptors: Integration of information → unified consciousness

    **Triggers**:

    - **Psychedelics**: Psilocybin, LSD, DMT, ayahuasca (most reliable)
    - **Meditation**: Long-term practice (years) → glimpses of cosmic consciousness
    - **Near-Death Experiences (NDE)**: Life review, unity, cosmic perspective
    - **Peak Experiences**: Rare spontaneous moments (Maslow)
    - **Sensory Deprivation**: Float tanks → altered consciousness

    **Measurement**:

    1. **Mystical Experience Questionnaire (MEQ)** (MacLean et al., 2012):
       - Unity subscale: "Experience of unity with ultimate reality"

    2. **Ego Dissolution Inventory (EDI)** (Nour et al., 2016):
       - 8 items: "I experienced a dissolution of my 'self' or ego"

    3. **Non-Dual Awareness Questionnaire**: Measure boundary dissolution

    4. **Cosmic Consciousness Inventory** (hypothetical - needs development)

    **Individual Differences**:

    - **High cosmic consciousness**: Mystics, psychonauts, meditators, spiritual seekers
    - **Low cosmic consciousness**: Materialists, ego-identified, disconnected
    - **Spontaneous vs Induced**: Some experience spontaneously, most via practices/substances

    **Clinical Relevance**:

    - **Existential Distress**: Cosmic consciousness → existential relief
      - Cancer patients + psilocybin → cosmic consciousness → ↓ death anxiety
      - "Death is not the end, consciousness continues"

    - **Depression**: Ego-centric suffering → cosmic perspective → relief
      - Psilocybin therapy → cosmic consciousness experiences → ↓ depression
      - "My problems are small in cosmic scale"

    - **Addiction**: Ego-driven craving → cosmic unity → freedom
      - Psychedelic therapy → transcendent insight → quit substance
      - Griffiths et al. (2008): Psilocybin for smoking cessation (80% quit rate)

    - **PTSD**: Trauma → rigid ego boundaries → cosmic dissolution → healing
      - MDMA-assisted therapy → unity experiences → self-compassion

    - **Spiritual Emergency**: Overwhelming cosmic consciousness → distress
      - Misinterpreted as psychosis (differential diagnosis)
      - Need integration support (not just antipsychotics)

    **Interventions**:

    - **Psychedelic-Assisted Therapy** (Griffiths et al., 2016):
      - Psilocybin (high dose, 30mg) → cosmic consciousness → therapeutic benefits
      - Set & setting, integration crucial

    - **Advanced Meditation**: Jhanas, samadhi, nondual practices
      - Years of practice → glimpses of cosmic consciousness
      - Insight meditation (Vipassana), Zen, Dzogchen

    - **Holotropic Breathwork** (Grof, 1985):
      - Hyperventilation + music → altered state → cosmic experiences
      - Non-drug method

    - **Integration Therapy**: Process cosmic consciousness experiences
      - Meaning-making, life changes, spiritual growth

    **Decay** (720 min): Cosmic consciousness experience transient (minutes to hours during)
    but lasting perspective shift (weeks to lifetime). The state decays, but insights persist.
    Restored (re-accessed) by psychedelics, meditation, contemplation.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.2},
    decay: :exponential,
    # 720 minutes (12 hours - slow decay, lasting impact)
    decay_params: %{half_life: 43_200},
    unit: "normalized",
    tags: ["cosmic_consciousness", "unity", "universal_awareness", "psychedelics"],
    metadata: %{
      category: "vastness_wonder",
      brain_regions: [
        "DMN_default_mode_network_ego_dissolution_boundary_collapse_decrease_mPFC_PCC_self_boundary_dissolution_psychedelics_5HT2A",
        "parietal_cortex_self_other_boundary_processing_decrease_superior_parietal_lobule_boundary_dissolution_d_aquili_newberg_AUB",
        "thalamus_sensory_gating_consciousness_integration_decrease_thalamic_filtering_sensory_flooding_expanded_awareness",
        "claustrum_consciousness_integration_conductor_brain_crick_koch_2005_seat_consciousness_altered_activity"
      ],
      neurotransmitters: [
        "serotonin_5HT2A_psychedelic_consciousness_expansion_psilocybin_LSD_DMT_agonism_decrease_DMN_increase_entropy_ego_dissolution_unity",
        "endogenous_DMT_spirit_molecule_strassman_2001_pineal_gland_controversial_mystical_states",
        "glutamate_consciousness_neural_integration_NMDA_receptors_integration_information_unified_consciousness"
      ],
      cosmic_consciousness_bucke: [
        "bucke_1901_consciousness_cosmos_life_order_universe_saw_universe_not_dead_matter_living_presence_intellectual_illumination_moral_elevation_immortality",
        "characteristics_subjective_light_inner_illumination_moral_elevation_compassion_love_intellectual_illumination_understand_universe_sense_immortality_death_illusion_loss_fear_death_ineffability"
      ],
      related_concepts: [
        "oceanic_feeling_freud_rolland_limitless_feeling_oneness_universe",
        "nondual_awareness_advaita_vedanta_subject_object_collapse_pure_awareness",
        "collective_consciousness_jung_universal_unconscious_archetypes"
      ],
      triggers: [
        "psychedelics_psilocybin_LSD_DMT_ayahuasca_most_reliable",
        "meditation_long_term_practice_years_glimpses_cosmic_consciousness",
        "near_death_experiences_NDE_life_review_unity_cosmic_perspective",
        "peak_experiences_rare_spontaneous_moments_maslow",
        "sensory_deprivation_float_tanks_altered_consciousness"
      ],
      measurement: [
        "MEQ_mystical_experience_questionnaire_maclean_2012_unity_subscale_experience_unity_ultimate_reality",
        "EDI_ego_dissolution_inventory_nour_2016_8_items_experienced_dissolution_self_ego",
        "non_dual_awareness_questionnaire_measure_boundary_dissolution",
        "cosmic_consciousness_inventory_hypothetical_needs_development"
      ],
      clinical: [
        "existential_distress_cosmic_consciousness_existential_relief_cancer_patients_psilocybin_decrease_death_anxiety_death_not_end_consciousness_continues",
        "depression_ego_centric_suffering_cosmic_perspective_relief_psilocybin_therapy_cosmic_consciousness_decrease_depression_problems_small_cosmic_scale",
        "addiction_ego_driven_craving_cosmic_unity_freedom_psychedelic_therapy_transcendent_insight_quit_substance_griffiths_2008_smoking_80_percent",
        "PTSD_trauma_rigid_ego_boundaries_cosmic_dissolution_healing_MDMA_assisted_therapy_unity_experiences_self_compassion",
        "spiritual_emergency_overwhelming_cosmic_consciousness_distress_misinterpreted_psychosis_differential_diagnosis_integration_support_not_antipsychotics"
      ],
      interventions: [
        "psychedelic_assisted_therapy_griffiths_2016_psilocybin_high_dose_30mg_cosmic_consciousness_therapeutic_benefits_set_setting_integration",
        "advanced_meditation_jhanas_samadhi_nondual_practices_years_practice_glimpses_cosmic_consciousness_vipassana_zen_dzogchen",
        "holotropic_breathwork_grof_1985_hyperventilation_music_altered_state_cosmic_experiences_non_drug_method",
        "integration_therapy_process_cosmic_consciousness_experiences_meaning_making_life_changes_spiritual_growth"
      ]
    }
  )

  defresonance(:cosmic_consciousness,
    influences: [
      # Cosmic consciousness → unity consciousness (immediate)
      {:unity_consciousness, 0.9, delay: 0},
      # Cosmic consciousness → self-transcendence (immediate)
      {:self_transcendence, 0.9, delay: 0},
      # Cosmic consciousness → death acceptance (30s)
      {:death_acceptance, 0.8, delay: 30},
      # Cosmic consciousness → meaning in life (60s)
      {:meaning_in_life, 0.8, delay: 60},
      # Cosmic consciousness → spiritual growth (60s)
      {:spiritual_growth, 0.8, delay: 60}
    ]
  )

  # ==========================================================================
  # SELF-TRANSCENDENCE MODALITIES
  # ==========================================================================

  defmodality(:self_transcendence,
    layer: :l12_transcendent,
    name: "Self-Transcendence (Beyond Personal Boundaries)",
    description: """
    Expansion of self-boundaries to encompass wider aspects of life; connectedness beyond ego.
    Range: 0.0 (ego-bound, isolated) to 1.0 (complete self-transcendence, universal connection).

    **Self-Transcendence Theory** (Reed, 1991; Cloninger, 2004):

    - **Definition**: Expansion of personal boundaries
      - **Intrapersonal**: Inward toward greater awareness of beliefs, values, philosophy
      - **Interpersonal**: Outward toward others, relationships, community
      - **Temporal**: Integration of past and future into present
      - **Transpersonal**: Connection to dimensions beyond self (nature, cosmos, divine)

    **Cloninger's Character Dimensions** (Cloninger, 2004):

    - **Self-Transcendence (ST)**: One of 3 character traits (with Self-Directedness, Cooperativeness)
      - **Facets**:
        - **Self-forgetful vs self-conscious**: Absorption in experience vs ego focus
        - **Transpersonal identification vs personal identification**: Unity vs separation
        - **Spiritual acceptance vs rational materialism**: Openness to transcendent
      - **Measurement**: Temperament and Character Inventory (TCI)
        - 33 items, 5-point Likert scale
        - High ST: Mystical experiences, unity, connection
        - Low ST: Materialism, ego-focus, skepticism

    **Reed's Self-Transcendence Scale (STS)** (Reed, 1991):

    - **15 items**: "Accepting myself as I grow older"
    - **Dimensions**:
      - Generativity (sharing with others)
      - Introspective activities (inner reflection)
      - Creative activities (self-expression)
      - Time integration (past/present/future)
    - **Developed for**: Older adults, terminally ill (end-of-life transcendence)
    - **Psychometrics**: α = 0.80-0.90, test-retest r = 0.80

    **Neural Architecture** (Newberg & d'Aquili, 2001; Urgesi et al., 2010):

    - **Parietal Cortex**: Self-other boundaries, spatial representation of self
      - **Superior Parietal Lobule (SPL)**: BA 7 - Spatial self-location
      - ↓ Parietal activity → boundary dissolution → self-transcendence
      - Urgesi et al. (2010): TMS to parietal → ↑ self-transcendence ratings

    - **Default Mode Network (DMN)**: Self-referential processing
      - **mPFC**: Self-concept, personal identity
      - **PCC**: Autobiographical memory, self-continuity
      - Meditation, psychedelics → ↓ DMN → ego dissolution → transcendence

    - **Insular Cortex**: Interoception, body awareness
      - **Anterior insula**: Subjective awareness, "sense of self"
      - Boundary between self and world
      - ↓ Insula → diminished bodily self → transcendence

    - **Temporal-Parietal Junction (TPJ)**: Self-other distinction
      - Perspective-taking, out-of-body experiences
      - Altered TPJ → expanded sense of self

    **Neurotransmitter Systems**:

    - **Serotonin (5-HT)**: Spiritual experiences, transcendence
      - 5-HT2A receptor activation → mystical experiences
      - High 5-HT → openness, transcendence (psychedelics, meditation)
      - Low 5-HT → depression, self-focus

    - **Oxytocin**: Social connection, boundary dissolution
      - ↑ Oxytocin → ↑ empathy, compassion, connection
      - Prosocial self-transcendence (love, bonding)

    - **Dopamine**: Reward, spiritual experiences
      - Spiritual practices → DA release (prayer, meditation)
      - High D2 receptors → spiritual/religious interests

    **Genetic Influences**:

    - **VMAT2 Gene** (Vesicular Monoamine Transporter 2):
      - Hamer (2004): "God gene" - VMAT2 polymorphisms → ↑ self-transcendence
      - Controversial findings (not replicated consistently)
    - **DRD2 Gene** (Dopamine D2 receptor):
      - TaqIA polymorphism → religiosity, spiritual interests

    **Individual Differences**:

    - **High self-transcendence**: Mystics, artists, elderly, terminally ill, meditators
    - **Low self-transcendence**: Narcissists, materialists, young adults, depressed
    - **Developmental trajectory**: Generally ↑ with age, especially late life
    - **Life crises**: Illness, loss, near-death → ↑ self-transcendence

    **Clinical Relevance**:

    - **End-of-Life Care**: Self-transcendence → ↓ death anxiety, ↑ meaning
      - Coward (1991): Breast cancer patients - high ST → lower distress
      - STS used in palliative care assessment

    - **Depression**: Ego-centric rumination vs transcendent perspective
      - Psychedelic therapy → self-transcendence → ↓ depression
      - Meaning-centered therapy (Frankl) → transcendence → recovery

    - **Addiction**: Self-centered craving vs transcendent connection
      - 12-step programs: Spiritual awakening (Higher Power) as self-transcendence
      - Psychedelic therapy → transcendence → quit substance

    - **Aging**: Successful aging associated with ↑ self-transcendence
      - Erikson's ego integrity vs despair (transcendence in late life)
      - Gerotranscendence (Tornstam, 2005): Shift from materialistic to cosmic view

    - **PTSD**: Trauma → rigid self-boundaries → self-transcendence as healing
      - MDMA therapy → connection, compassion → transcendence → recovery

    **Interventions**:

    - **Meditation Practices**:
      - Loving-kindness meditation (LKM): ↑ compassion, connection → self-transcendence
      - Mindfulness: ↓ ego attachment, ↑ present-moment awareness
      - Transcendental Meditation (TM): Mantra → transcendent consciousness

    - **Psychedelic-Assisted Therapy**:
      - Psilocybin (25-30mg) → mystical experiences → lasting ↑ self-transcendence
      - Griffiths et al. (2011): Psilocybin → ↑ openness (personality change)

    - **Nature Immersion**: Connection to natural world → expanded self
      - Wilderness therapy, forest bathing (shinrin-yoku)

    - **Meaning-Centered Therapy** (Breitbart et al., 2010):
      - For cancer patients: Meaning, legacy, transcendence
      - 8 sessions → ↑ meaning, ↓ depression, ↑ self-transcendence

    - **Expressive Arts Therapy**: Creative self-expression → transcendence
      - Music, art, dance → loss of self in creative flow

    **Measurement Scales**:

    1. **Self-Transcendence Scale (STS)** (Reed, 1991): 15 items, α = 0.80-0.90
    2. **Temperament and Character Inventory (TCI)** Self-Transcendence subscale (Cloninger, 2004): 33 items
    3. **Adult Self-Transcendence Inventory (ASTI)** (Levenson et al., 2005): 10 items, 4-point scale

    **Philosophical Foundations**:

    - **Frankl's Logotherapy**: Self-transcendence via meaning, purpose
      - "Forget yourself, give yourself"
      - Self-actualization occurs as side-effect of self-transcendence
    - **Maslow**: Transcendence beyond self-actualization (late addition to hierarchy)
      - Peak experiences → transcendence of ego boundaries
    - **Buddhism**: Anatta (no-self), dissolution of ego illusion
    - **Existentialism**: Transcendence of facticity (Sartre, Heidegger)

    **Decay** (120 min): Self-transcendence state (during experience) transient,
    but perspective shifts can persist (days to lifetime). The feeling of unity fades,
    but insight into interconnectedness remains. Restored by practices, nature, connection.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 120 minutes (moderate decay, lasting perspective shift)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["self_transcendence", "boundary_dissolution", "connection", "reed", "cloninger"],
    metadata: %{
      category: "self_transcendence",
      brain_regions: [
        "parietal_cortex_self_other_boundaries_SPL_BA7_spatial_self_location_decrease_parietal_boundary_dissolution_urgesi_2010_TMS",
        "DMN_default_mode_network_self_referential_processing_mPFC_self_concept_PCC_autobiographical_memory_meditation_psychedelics_decrease_ego_dissolution",
        "insular_cortex_interoception_body_awareness_anterior_insula_subjective_awareness_sense_self_boundary_self_world_decrease_diminished_bodily_self",
        "TPJ_temporal_parietal_junction_self_other_distinction_perspective_taking_out_of_body_experiences_altered_expanded_sense_self"
      ],
      neurotransmitters: [
        "serotonin_5HT_spiritual_experiences_transcendence_5HT2A_receptor_activation_mystical_high_openness_psychedelics_meditation_low_depression_self_focus",
        "oxytocin_social_connection_boundary_dissolution_increase_empathy_compassion_connection_prosocial_self_transcendence_love_bonding",
        "dopamine_reward_spiritual_experiences_spiritual_practices_DA_release_prayer_meditation_high_D2_receptors_spiritual_religious_interests"
      ],
      genetic_influences: [
        "VMAT2_gene_vesicular_monoamine_transporter_2_hamer_2004_god_gene_polymorphisms_increase_self_transcendence_controversial",
        "DRD2_gene_dopamine_D2_receptor_TaqIA_polymorphism_religiosity_spiritual_interests"
      ],
      self_transcendence_theory: [
        "reed_1991_expansion_personal_boundaries_intrapersonal_inward_awareness_interpersonal_outward_others_temporal_past_future_present_transpersonal_nature_cosmos_divine",
        "cloninger_2004_character_dimensions_ST_self_forgetfulness_transpersonal_identification_spiritual_acceptance_vs_materialism"
      ],
      measurement: [
        "STS_self_transcendence_scale_reed_1991_15_items_generativity_introspection_creative_time_integration_alpha_0.80_0.90",
        "TCI_temperament_character_inventory_cloninger_2004_33_items_5_point_likert_high_ST_mystical_unity_low_materialism_ego",
        "ASTI_adult_self_transcendence_inventory_levenson_2005_10_items_4_point_scale"
      ],
      clinical: [
        "end_of_life_care_self_transcendence_decrease_death_anxiety_increase_meaning_coward_1991_breast_cancer_high_ST_lower_distress_palliative_care",
        "depression_ego_centric_rumination_vs_transcendent_perspective_psychedelic_therapy_self_transcendence_decrease_depression_meaning_centered_frankl",
        "addiction_self_centered_craving_vs_transcendent_connection_12_step_spiritual_awakening_higher_power_psychedelic_therapy_transcendence_quit",
        "aging_successful_aging_increase_self_transcendence_erikson_ego_integrity_gerotranscendence_tornstam_2005_materialistic_to_cosmic_view",
        "PTSD_trauma_rigid_self_boundaries_self_transcendence_healing_MDMA_therapy_connection_compassion_transcendence_recovery"
      ],
      interventions: [
        "meditation_practices_loving_kindness_LKM_increase_compassion_connection_mindfulness_decrease_ego_attachment_TM_transcendental_meditation_mantra",
        "psychedelic_assisted_therapy_psilocybin_25_30mg_mystical_experiences_lasting_increase_self_transcendence_griffiths_2011_increase_openness_personality",
        "nature_immersion_connection_natural_world_expanded_self_wilderness_therapy_forest_bathing_shinrin_yoku",
        "meaning_centered_therapy_breitbart_2010_cancer_patients_meaning_legacy_transcendence_8_sessions_increase_meaning_decrease_depression",
        "expressive_arts_therapy_creative_self_expression_transcendence_music_art_dance_loss_self_creative_flow"
      ],
      philosophical_foundations: [
        "frankl_logotherapy_self_transcendence_via_meaning_purpose_forget_yourself_give_yourself_self_actualization_side_effect",
        "maslow_transcendence_beyond_self_actualization_peak_experiences_transcendence_ego_boundaries",
        "buddhism_anatta_no_self_dissolution_ego_illusion",
        "existentialism_transcendence_facticity_sartre_heidegger"
      ]
    }
  )

  defresonance(:self_transcendence,
    influences: [
      {:unity_consciousness, 0.8, delay: 0},
      {:meaning_in_life, 0.7, delay: 30},
      {:spiritual_growth, 0.7, delay: 60}
    ]
  )

  defmodality(:unity_consciousness,
    layer: :l12_transcendent,
    name: "Unity Consciousness (Oneness Experience)",
    description: """
    Experience of fundamental unity with all existence; nondual awareness, "all is one".
    Range: 0.0 (complete separation) to 1.0 (absolute unity, nondual realization).

    **Unity Consciousness Theory** (Stace, 1960; Josipovic, 2014):

    - **Definition**: Experience of fundamental oneness with all existence
      - **Introvertive Unity**: Inward-focused unity (pure consciousness, contentless awareness)
        - "I am pure awareness, no subject-object distinction"
        - Achieved through meditation (samadhi, jhanas)
      - **Extrovertive Unity**: Outward-focused unity (all objects perceived as one)
        - "All is one, everything interconnected"
        - Achieved through nature, psychedelics, peak experiences

    **Stace's Mystical Experience Typology** (Stace, 1960):

    - **Introvertive Mysticism**:
      - Pure consciousness event (PCE): No thoughts, no perceptions, just awareness
      - Unitary consciousness: "I am everything and nothing"
      - Timelessness, spacelessness
      - Ineffability (cannot be put into words)
    - **Extrovertive Mysticism**:
      - All things perceived as one
      - Unity in diversity: Multiplicity remains, but all seen as manifestations of one
      - Inner subjectivity in all things (panpsychism)

    **Nondual Awareness** (Advaita Vedanta, Zen, Dzogchen):

    - **Advaita Vedanta**: "Not two" (non-duality)
      - **Brahman = Atman**: Ultimate reality (Brahman) identical to true self (Atman)
      - "Tat tvam asi" (Thou art that) - You are the universe
      - Maya (illusion) of separation dissolves → unity realization
    - **Zen**: Kensho (seeing true nature), Satori (sudden awakening)
      - Direct experience of oneness beyond conceptual mind
    - **Dzogchen**: Rigpa (primordial awareness)
      - Natural state of nondual awareness (always present, just obscured)

    **Neural Architecture** (Josipovic, 2014; Mrazek et al., 2013):

    - **Default Mode Network (DMN) vs Task-Positive Network (TPN)**:
      - **Normal state**: DMN (self) and TPN (world) anticorrelated (oppose each other)
      - **Nondual state**: DMN and TPN decouple → unified field of awareness
      - Josipovic (2014): Expert meditators → ↓ anticorrelation → unity consciousness

    - **Parietal Cortex**: Self-other boundary dissolution
      - **Superior Parietal Lobule (SPL)**: Spatial self-location
      - ↓ SPL → no boundary between self and environment → unity
      - d'Aquili & Newberg (1999): "Absolute Unitary Being" (AUB)

    - **Thalamus**: Sensory gating, consciousness integration
      - ↓ Thalamic filtering → sensory flood → expanded awareness
      - Psychedelics → ↓ thalamic gating → unity experience

    - **Claustrum**: Consciousness binding ("conductor of brain")
      - Crick & Koch (2005): Claustrum integrates all sensory streams
      - Unity consciousness → altered claustrum activity?

    **Neurotransmitter Systems**:

    - **Serotonin (5-HT2A)**: Psychedelic unity experiences
      - Psilocybin, LSD, DMT → 5-HT2A agonism → ego dissolution → unity
      - Carhart-Harris & Friston (2019): REBUS model
        - Relaxed Beliefs Under Psychedelics → unity experiences

    - **Glutamate (NMDA)**: Neural integration, consciousness binding
      - NMDA receptors: Integrate information across brain regions
      - Unity consciousness → enhanced global integration?

    - **Endogenous DMT**: "Spirit molecule" (Strassman, 2001)
      - Pineal gland DMT (controversial) → spontaneous unity experiences?
      - Near-death experiences, meditation → endogenous DMT release?

    **Triggers**:

    - **Psychedelics**: Psilocybin (25-30mg), LSD (100-200µg), DMT (30-50mg)
      - Most reliable trigger (60-70% experience unity with high doses)
    - **Meditation**: Years of practice (jhanas, samadhi, nondual meditation)
      - Vipassana retreats (10 days+), Zen sesshin, Dzogchen practice
    - **Near-Death Experiences (NDE)**: Life review, tunnel, light, oneness
    - **Sensory Deprivation**: Float tanks → altered consciousness → unity
    - **Spontaneous**: Rare, unpredictable (nature, childbirth, trauma)

    **Measurement**:

    1. **Mystical Experience Questionnaire (MEQ)** (MacLean et al., 2012):
       - **Unity subscale**:
         - Internal unity: "Experience of pure awareness"
         - External unity: "Experience of unity with all things"
       - 30 items, 6-point scale
       - "Complete" mystical experience: ≥60% max on all subscales

    2. **Ego Dissolution Inventory (EDI)** (Nour et al., 2016):
       - 8 items: "I experienced a dissolution of my 'self' or ego"
       - Measures boundary dissolution (prerequisite for unity)

    3. **Nondual Embodiment Thematic Inventory (NETI)** (Hanley et al., 2018):
       - Measures ongoing nondual awareness in daily life
       - Not just peak experiences, but stable trait

    4. **Hood Mysticism Scale** (Hood, 1975):
       - 32 items across 3 factors (introvertive, extrovertive, interpretation)

    **Individual Differences**:

    - **High unity**: Mystics, psychonauts, advanced meditators, NDE experiencers
    - **Low unity**: Materialists, ego-identified, skeptics, no practice/exposure
    - **Openness to experience**: High openness → more likely to experience unity
    - **Meditation experience**: 10,000+ hours → spontaneous nondual awareness

    **Clinical Relevance**:

    - **Existential Distress**: Unity consciousness → existential relief
      - "Death is illusion, consciousness continues" (NDE-like insights)
      - Cancer patients + psilocybin → unity experiences → ↓ death anxiety (Griffiths et al., 2016)

    - **Depression**: Ego-bound suffering → unity perspective → relief
      - Psilocybin for treatment-resistant depression → unity → lasting remission
      - 67% remission at 6 months (Carhart-Harris et al., 2017)

    - **Addiction**: Self-centered craving → unity realization → freedom
      - "My addiction is small in cosmic unity"
      - Psilocybin for smoking cessation: 80% quit rate (Griffiths et al., 2008)

    - **PTSD**: Trauma-induced fragmentation → unity → integration
      - MDMA-assisted therapy → unity, self-compassion → healing

    - **Schizophrenia**: Differentiate mystical unity from psychotic disorganization
      - Unity WITH functioning vs psychosis WITH impairment
      - Spiritual emergency vs psychotic break (differential diagnosis)

    **Interventions**:

    - **Psychedelic-Assisted Therapy** (Griffiths et al., 2016):
      - Psilocybin (high dose, 25-30mg) + supportive setting → unity
      - Set & setting crucial: Preparation, eyeshades, music, integration
      - Unity experience predicts therapeutic outcomes (r = 0.65)

    - **Nondual Meditation** (Josipovic, 2014):
      - Dzogchen (Rigpa pointing-out instructions)
      - Zen (shikantaza, just sitting)
      - Advaita (self-inquiry: "Who am I?")
      - Advanced practice: Years to stable nondual awareness

    - **Holotropic Breathwork** (Grof, 1985):
      - Hyperventilation (90-120 min) + evocative music → altered state → unity
      - Non-drug alternative to psychedelics

    - **Nature Immersion**: Wilderness, mountains, ocean → awe → unity
      - Shinrin-yoku (forest bathing), wilderness solo quests

    - **Integration Therapy**: Process unity experiences
      - Meaning-making, life changes, spiritual growth
      - Prevent "spiritual bypass" (using transcendence to avoid practical issues)

    **Philosophical Implications**:

    - **Metaphysical**: Unity consciousness as ontological insight vs brain state
      - Perennial philosophy: Mystics across cultures describe same ultimate reality
      - Neuroscience reductionism: Just brain states, not ultimate truth
      - Middle way: Brain states ARE the mechanism for accessing unity (not invalidating it)

    - **Ethics**: Unity → compassion (if all is one, harming others = harming self)
      - "Golden Rule" foundation: Treat others as self (because others ARE self)

    - **Consciousness studies**: Hard problem of consciousness
      - Unity consciousness → hints that consciousness more fundamental than matter?
      - Panpsychism, idealism, neutral monism

    **Aftereffects** (Lasting Personality Changes):

    - **↑ Openness**: Griffiths et al. (2011) - Psilocybin → ↑ openness (stable at 1 year)
      - Rare for personality to change in adults (unity experience does it)
    - **↑ Meaning in life**: Lasting sense of meaning, purpose
    - **↑ Prosocial behavior**: ↑ altruism, compassion, ethical behavior
    - **↓ Fear of death**: Death acceptance, reduced death anxiety
    - **↑ Environmental concern**: Interconnectedness → care for nature

    **Decay** (720 min): Unity consciousness experience transient (minutes to hours during peak),
    but perspective shifts can persist (weeks to lifetime). The acute sense of oneness fades,
    but understanding of interconnectedness remains. Restored by psychedelics, meditation,
    contemplation, nature. Some practitioners develop stable nondual awareness (no decay).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.2},
    decay: :exponential,
    # 720 minutes (12 hours - slow decay, lasting perspective shift)
    decay_params: %{half_life: 43_200},
    unit: "normalized",
    tags: ["unity_consciousness", "oneness", "nondual", "stace", "advaita"],
    metadata: %{
      category: "self_transcendence",
      brain_regions: [
        "DMN_TPN_default_mode_network_task_positive_network_normal_anticorrelated_nondual_decouple_unified_field_josipovic_2014_expert_meditators",
        "parietal_cortex_self_other_boundary_dissolution_SPL_superior_parietal_lobule_spatial_self_location_decrease_no_boundary_self_environment_d_aquili_newberg_AUB",
        "thalamus_sensory_gating_consciousness_integration_decrease_thalamic_filtering_sensory_flood_expanded_awareness_psychedelics",
        "claustrum_consciousness_binding_conductor_brain_crick_koch_2005_integrates_sensory_streams_unity_consciousness_altered_activity"
      ],
      neurotransmitters: [
        "serotonin_5HT2A_psychedelic_unity_experiences_psilocybin_LSD_DMT_agonism_ego_dissolution_unity_carhart_harris_friston_REBUS_relaxed_beliefs",
        "glutamate_NMDA_neural_integration_consciousness_binding_NMDA_receptors_integrate_information_brain_regions_unity_enhanced_global_integration",
        "endogenous_DMT_spirit_molecule_strassman_2001_pineal_gland_controversial_spontaneous_unity_near_death_meditation"
      ],
      unity_consciousness_theory: [
        "stace_1960_introvertive_unity_inward_pure_consciousness_contentless_awareness_extrovertive_unity_outward_all_objects_one",
        "nondual_awareness_advaita_vedanta_not_two_brahman_atman_tat_tvam_asi_zen_kensho_satori_dzogchen_rigpa_primordial_awareness"
      ],
      stace_mystical_typology: [
        "introvertive_mysticism_pure_consciousness_event_PCE_no_thoughts_perceptions_awareness_unitary_consciousness_timeless_spaceless_ineffable",
        "extrovertive_mysticism_all_things_one_unity_diversity_multiplicity_manifestations_inner_subjectivity_panpsychism"
      ],
      triggers: [
        "psychedelics_psilocybin_25_30mg_LSD_100_200ug_DMT_30_50mg_most_reliable_60_70_percent_high_doses",
        "meditation_years_practice_jhanas_samadhi_nondual_vipassana_retreats_10_days_zen_sesshin_dzogchen",
        "near_death_experiences_NDE_life_review_tunnel_light_oneness",
        "sensory_deprivation_float_tanks_altered_consciousness_unity",
        "spontaneous_rare_unpredictable_nature_childbirth_trauma"
      ],
      measurement: [
        "MEQ_mystical_experience_questionnaire_maclean_2012_unity_subscale_internal_unity_pure_awareness_external_unity_all_things_30_items_6_point_complete_60_percent",
        "EDI_ego_dissolution_inventory_nour_2016_8_items_dissolution_self_ego_boundary_dissolution_prerequisite_unity",
        "NETI_nondual_embodiment_thematic_inventory_hanley_2018_ongoing_nondual_awareness_daily_life_stable_trait",
        "hood_mysticism_scale_hood_1975_32_items_3_factors_introvertive_extrovertive_interpretation"
      ],
      clinical: [
        "existential_distress_unity_consciousness_existential_relief_death_illusion_consciousness_continues_cancer_psilocybin_griffiths_2016_decrease_death_anxiety",
        "depression_ego_bound_suffering_unity_perspective_relief_psilocybin_treatment_resistant_unity_remission_67_percent_6_months_carhart_harris_2017",
        "addiction_self_centered_craving_unity_realization_freedom_addiction_small_cosmic_unity_psilocybin_smoking_80_percent_quit_griffiths_2008",
        "PTSD_trauma_fragmentation_unity_integration_MDMA_assisted_therapy_unity_self_compassion_healing",
        "schizophrenia_differentiate_mystical_unity_psychotic_disorganization_unity_WITH_functioning_vs_psychosis_WITH_impairment_spiritual_emergency"
      ],
      interventions: [
        "psychedelic_assisted_therapy_griffiths_2016_psilocybin_high_dose_25_30mg_supportive_setting_preparation_eyeshades_music_integration_unity_predicts_outcomes_r_0.65",
        "nondual_meditation_josipovic_2014_dzogchen_rigpa_pointing_out_zen_shikantaza_advaita_self_inquiry_who_am_i_years_stable_nondual_awareness",
        "holotropic_breathwork_grof_1985_hyperventilation_90_120_min_evocative_music_altered_state_unity_non_drug_alternative",
        "nature_immersion_wilderness_mountains_ocean_awe_unity_shinrin_yoku_forest_bathing_wilderness_solo_quests",
        "integration_therapy_process_unity_experiences_meaning_making_life_changes_spiritual_growth_prevent_spiritual_bypass"
      ],
      philosophical_implications: [
        "metaphysical_unity_consciousness_ontological_insight_vs_brain_state_perennial_philosophy_mystics_describe_same_ultimate_reality_neuroscience_reductionism",
        "ethics_unity_compassion_all_one_harming_others_harming_self_golden_rule_treat_others_as_self",
        "consciousness_studies_hard_problem_unity_consciousness_hints_consciousness_fundamental_matter_panpsychism_idealism_neutral_monism"
      ],
      aftereffects: [
        "increase_openness_griffiths_2011_psilocybin_increase_openness_stable_1_year_rare_personality_change_adults",
        "increase_meaning_life_lasting_sense_meaning_purpose",
        "increase_prosocial_behavior_altruism_compassion_ethical_behavior",
        "decrease_fear_death_death_acceptance_reduced_death_anxiety",
        "increase_environmental_concern_interconnectedness_care_nature"
      ]
    }
  )

  defresonance(:unity_consciousness,
    influences: [
      {:cosmic_consciousness, 0.9, delay: 0},
      {:mystical_experience, 0.9, delay: 0},
      {:death_acceptance, 0.8, delay: 30}
    ]
  )

  defmodality(:mystical_experience,
    layer: :l12_transcendent,
    name: "Mystical Experience (Sacred Unity)",
    description: """
    Ineffable, noetic, transient experience of sacred unity; classic mystical states (James, Stace).
    Range: 0.0 (no mystical experience) to 1.0 (complete mystical union).

    **William James' Four Marks** (James, 1902, "The Varieties of Religious Experience"):

    1. **Ineffability**: Cannot be adequately put into words
       - "Defies expression", "must be directly experienced to be understood"
       - No concepts can capture the experience (language fails)

    2. **Noetic Quality**: Revelatory, insight-giving (not just emotional)
       - "States of insight into depths of truth unplumbed by discursive intellect"
       - Profound knowledge, understanding, gnosis
       - Certainty about ultimate reality

    3. **Transiency**: Cannot be sustained for long (minutes to hours)
       - Fleeting nature, but memory persists
       - Afterglow: Feeling lingers even when state fades

    4. **Passivity**: Feeling of being grasped by superior power
       - Not self-willed, happens TO you (not controlled)
       - Surrender, receptivity, grace

    **Stace's Common Core** (Stace, 1960):

    - **Introvertive Mystical Experience**:
      - Unitary consciousness (pure awareness, no content)
      - Nonspatial, nontemporal (timelessness, spacelessness)
      - Sense of objectivity/reality (not illusion)
      - Paradoxicality (beyond logic, contradictions resolved)
      - Ineffability

    - **Extrovertive Mystical Experience**:
      - Unity of all things (multiplicity seen as one)
      - Life/consciousness in all things (panpsychism)
      - Sense of sacredness, holiness
      - Positive affect (bliss, peace, love, joy)

    **Hood's Mysticism Scale** (Hood, 1975, 2001):

    - **32 items** across 3 factors:
      1. **Introvertive**: Inward-focused unity ("I experienced myself as an aware, timeless 'center' of experience")
      2. **Extrovertive**: Outward-focused unity ("I experienced all things as a unity")
      3. **Interpretation**: Religious vs nonreligious framing
         - Same core experience, different interpretations (Christian mystic: "union with God", Buddhist: "emptiness")

    **Neural Architecture** (Newberg & d'Aquili, 2001; Griffiths et al., 2016):

    - **Default Mode Network (DMN)**: Ego dissolution, boundary loss
      - ↓ mPFC, PCC → self-boundary dissolution
      - Psychedelics → ↓ DMN → mystical experiences
      - Carhart-Harris et al. (2012): Psilocybin → ↓ DMN → mystical quality

    - **Parietal Cortex**: Self-other boundaries, spatial processing
      - **Superior Parietal Lobule (SPL)**: Spatial self-location
      - ↓ SPL → boundary dissolution → unity mystical experience
      - Newberg & d'Aquili (1999): "Absolute Unitary Being" (AUB) state

    - **Temporal Lobe**: Religious/spiritual experiences
      - Temporal lobe epilepsy → spontaneous mystical experiences (Persinger)
      - "God helmet" (controversial): TMS to temporal lobes → sense of presence
      - Hyperconnectivity to limbic system → spiritual feelings

    - **Frontal Cortex**: Meaning, significance, sacred feelings
      - Ventromedial PFC (vmPFC): Value, significance
      - Mystical experiences → ↑ vmPFC → sacredness, profundity

    **Neurotransmitter Systems**:

    - **Serotonin (5-HT2A)**: Psychedelic mystical experiences
      - Psilocybin, LSD, DMT → 5-HT2A agonism → mystical experiences
      - Griffiths et al. (2011): 61% psilocybin participants → "complete" mystical experience
      - Ketanserin (5-HT2A antagonist) blocks psychedelic mystical effects

    - **Endorphins/Endocannabinoids**: Bliss, oceanic feeling
      - Mystical bliss → endorphin release
      - Anandamide (endocannabinoid): Bliss molecule

    - **Dopamine**: Reward, meaning, salience
      - Mystical experiences → DA release (significance, profound meaning)
      - "This is the most important thing ever" (DA salience)

    - **Oxytocin**: Connection, love-based mysticism
      - MDMA → oxytocin → empathogenic mystical experiences

    **Measurement**:

    1. **Mystical Experience Questionnaire (MEQ)** (Pahnke, 1966; MacLean et al., 2012):
       - **30 items**, 6-point scale (0 = none to 5 = extreme)
       - **4 subscales**:
         - **Unity** (internal + external)
         - **Transcendence of time and space**
         - **Ineffability and paradoxicality**
         - **Sacredness**
       - **"Complete" mystical experience**: ≥60% max score on ALL subscales
       - Gold standard for psychedelic research

    2. **Hood Mysticism Scale (M-Scale)** (Hood, 1975): 32 items
    3. **States of Consciousness Questionnaire (SOCQ)** (Griffiths et al., 2006): 100 items
    4. **Mysticism Scale (MS)** (Doblin, 1991): 32 items (subset of SOCQ)

    **Triggers**:

    - **Psychedelics**: Psilocybin (high dose, 25-30mg), LSD (100-200µg), DMT (30-50mg)
      - Most reliable trigger: 60-80% "complete" mystical experience at high doses
    - **Meditation**: Years of intensive practice (retreats, monasticism)
      - Jhanas (Buddhism), Samadhi (Yoga), Fana (Sufism)
    - **Prayer**: Contemplative prayer, centering prayer, hesychasm
    - **Near-Death Experiences (NDE)**: Tunnel, light, life review, unity, bliss
    - **Spontaneous**: Rare, unpredictable (nature, childbirth, crisis, illness)
    - **Sensory Deprivation**: Float tanks, isolation retreats
    - **Religious Rituals**: Ecstatic dance, chanting, drumming, fasting

    **Individual Differences**:

    - **Openness to experience**: High openness → more likely mystical experiences
    - **Absorption**: High absorption (immersive imagination) → more mystical
    - **Suggestibility**: Moderate role (expectancy effects)
    - **Spiritual/religious background**: Shapes interpretation (not core experience)
    - **Previous experience**: Past mystical experiences → more likely to have again

    **Clinical Relevance**:

    - **Psychedelic Therapy Predictor**: Mystical experience predicts therapeutic outcomes
      - Griffiths et al. (2016): Psilocybin for cancer anxiety
        - Mystical experience (MEQ) → ↓ depression (r = -0.65), ↓ anxiety (r = -0.60)
        - Non-mystical sessions → minimal therapeutic benefit
      - Garcia-Romeu et al. (2015): Psilocybin for smoking cessation
        - Mystical experience → 80% quit rate (vs 35% varenicline)

    - **Depression**: Psilocybin-induced mystical experiences → rapid antidepressant effects
      - Carhart-Harris et al. (2017): Treatment-resistant depression
        - Mystical experiences → 67% remission at 6 months
      - Daws et al. (2022): Naturalistic psychedelic use → mystical → ↓ depression/anxiety

    - **Addiction**: Mystical experiences → lasting motivation for recovery
      - Spiritual awakening (12-step) often described as mystical
      - Psilocybin → mystical insights → quit substance

    - **End-of-Life Anxiety**: Mystical experiences → death acceptance
      - Ross et al. (2016): Cancer patients + psilocybin
        - Mystical experiences → ↓ death anxiety, ↑ meaning, ↑ quality of life
        - Effects sustained at 6-month follow-up

    - **PTSD**: MDMA-assisted therapy → mystical-like experiences → healing
      - Not classic psychedelic mysticism, but empathogenic transcendence

    **Interventions**:

    - **Psychedelic-Assisted Therapy** (Griffiths et al., 2016):
      - Psilocybin (25-30mg, high dose) in supportive setting
      - **Set & Setting**:
        - Preparation: 8 hours (build rapport, set intentions, safety education)
        - Session: 6-8 hours (eyeshades, music, lying down, minimal talk)
        - Integration: 3+ sessions (process insights, meaning-making, life changes)
      - Music: Classical, ambient (no lyrics) → facilitate transcendence
      - Mystical experience occurs in ~60-80% of high-dose sessions

    - **Meditation Retreats**: Intensive practice → rare mystical breakthroughs
      - Vipassana 10-day silent retreats (Goenka tradition)
      - Zen sesshin (5-7 days intensive meditation)
      - Monastic training (years to decades)

    - **Contemplative Prayer**: Christian mystical traditions
      - Centering prayer (Keating), Cloud of Unknowing, hesychasm
      - Prayer of quiet, prayer of union (St. Teresa of Avila)

    - **Holotropic Breathwork** (Grof, 1985): Hyperventilation → altered state → occasional mystical experiences

    - **Sensory Deprivation**: Float tanks (Restricted Environmental Stimulation Therapy)
      - Hours in dark, silent tank → occasional mystical experiences

    **Controversies**:

    - **Perennial Philosophy vs Cultural Construction**:
      - Perennialists (Huxley, Stace): Same core mystical experience across all religions
      - Constructivists (Katz): Experiences shaped by cultural/religious context
      - Middle way: Core phenomenology similar, interpretation varies

    - **Ontological Status**: Brain states vs genuine insight into ultimate reality?
      - Reductionism: "Just brain chemistry" (neurotransmitters, neural activity)
      - Mystical realism: Brain states = mechanism for accessing transcendent reality
      - Agnosticism: Cannot adjudicate (science can't prove/disprove metaphysical claims)

    - **Psychedelics vs "Earned" Mysticism**:
      - Critique: Psychedelics are "shortcuts" (not authentic like meditation)
      - Response: Same phenomenology, same outcomes, same brain patterns
      - Huxley: "Gratuitous grace" (unearned, but still grace)

    **Aftereffects** (Lasting Changes):

    - **Personality**: ↑ Openness (Griffiths et al., 2011)
      - Rare for adult personality to change (mystical experiences do it)
    - **Meaning in life**: Lasting ↑ sense of meaning, purpose
    - **Death acceptance**: ↓ fear of death, ↑ peace with mortality
    - **Prosocial behavior**: ↑ compassion, altruism, ethical behavior
    - **Spiritual transformation**: ↑ spirituality, regardless of religious affiliation
    - **Well-being**: Lasting ↑ life satisfaction, positive affect

    **Decay** (720 min): Mystical experience acute state transient (minutes to hours),
    but insights and aftereffects persist (weeks to lifetime). The overwhelming sense
    of unity, sacredness, and ineffability fades, but understanding remains.
    Restored by psychedelics, meditation, contemplation, grace.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.2},
    decay: :exponential,
    # 720 minutes (12 hours - slow decay, lasting impact)
    decay_params: %{half_life: 43_200},
    unit: "normalized",
    tags: ["mystical_experience", "sacred", "ineffable", "noetic", "james", "stace"],
    metadata: %{
      category: "mystical_states",
      brain_regions: [
        "DMN_default_mode_network_ego_dissolution_boundary_loss_decrease_mPFC_PCC_self_boundary_dissolution_psychedelics_carhart_harris_2012_psilocybin_mystical",
        "parietal_cortex_self_other_boundaries_SPL_superior_parietal_lobule_spatial_self_location_decrease_boundary_dissolution_unity_newberg_d_aquili_AUB",
        "temporal_lobe_religious_spiritual_experiences_temporal_lobe_epilepsy_spontaneous_mystical_persinger_god_helmet_TMS_sense_presence_hyperconnectivity_limbic",
        "frontal_cortex_meaning_significance_sacred_feelings_vmPFC_ventromedial_value_significance_mystical_increase_sacredness_profundity"
      ],
      neurotransmitters: [
        "serotonin_5HT2A_psychedelic_mystical_experiences_psilocybin_LSD_DMT_agonism_griffiths_2011_61_percent_complete_mystical_ketanserin_antagonist_blocks",
        "endorphins_endocannabinoids_bliss_oceanic_feeling_mystical_bliss_endorphin_release_anandamide_endocannabinoid_bliss_molecule",
        "dopamine_reward_meaning_salience_mystical_experiences_DA_release_significance_profound_meaning_most_important_thing_ever",
        "oxytocin_connection_love_based_mysticism_MDMA_oxytocin_empathogenic_mystical_experiences"
      ],
      james_four_marks: [
        "ineffability_cannot_adequately_words_defies_expression_must_directly_experienced_understood_no_concepts_capture_language_fails",
        "noetic_quality_revelatory_insight_giving_not_just_emotional_depths_truth_unplumbed_discursive_intellect_profound_knowledge_gnosis_certainty_ultimate_reality",
        "transiency_cannot_sustained_long_minutes_hours_fleeting_nature_memory_persists_afterglow_feeling_lingers_state_fades",
        "passivity_feeling_grasped_superior_power_not_self_willed_happens_to_you_not_controlled_surrender_receptivity_grace"
      ],
      stace_common_core: [
        "introvertive_mystical_unitary_consciousness_pure_awareness_no_content_nonspatial_nontemporal_timelessness_spacelessness_sense_objectivity_reality_paradoxicality_ineffability",
        "extrovertive_mystical_unity_all_things_multiplicity_seen_one_life_consciousness_all_things_panpsychism_sacredness_holiness_positive_affect_bliss_peace_love"
      ],
      measurement: [
        "MEQ_mystical_experience_questionnaire_pahnke_1966_maclean_2012_30_items_6_point_4_subscales_unity_transcendence_time_space_ineffability_paradoxicality_sacredness_complete_60_percent_max",
        "hood_mysticism_scale_M_scale_hood_1975_32_items_introvertive_extrovertive_interpretation",
        "SOCQ_states_consciousness_questionnaire_griffiths_2006_100_items",
        "MS_mysticism_scale_doblin_1991_32_items_subset_SOCQ"
      ],
      triggers: [
        "psychedelics_psilocybin_25_30mg_LSD_100_200ug_DMT_30_50mg_most_reliable_60_80_percent_complete_mystical_high_doses",
        "meditation_years_intensive_practice_retreats_monasticism_jhanas_samadhi_fana",
        "prayer_contemplative_centering_hesychasm_prayer_quiet_union_teresa_avila",
        "near_death_experiences_NDE_tunnel_light_life_review_unity_bliss",
        "spontaneous_rare_unpredictable_nature_childbirth_crisis_illness",
        "sensory_deprivation_float_tanks_isolation_retreats",
        "religious_rituals_ecstatic_dance_chanting_drumming_fasting"
      ],
      clinical: [
        "psychedelic_therapy_predictor_mystical_experience_predicts_therapeutic_outcomes_griffiths_2016_psilocybin_cancer_anxiety_MEQ_decrease_depression_r_minus_0.65_anxiety_r_minus_0.60_garcia_romeu_2015_smoking_80_percent_quit",
        "depression_psilocybin_induced_mystical_experiences_rapid_antidepressant_carhart_harris_2017_treatment_resistant_67_percent_remission_6_months_daws_2022_naturalistic_decrease_depression_anxiety",
        "addiction_mystical_experiences_lasting_motivation_recovery_spiritual_awakening_12_step_mystical_psilocybin_mystical_insights_quit_substance",
        "end_of_life_anxiety_mystical_experiences_death_acceptance_ross_2016_cancer_patients_psilocybin_decrease_death_anxiety_increase_meaning_quality_life_sustained_6_month",
        "PTSD_MDMA_assisted_therapy_mystical_like_experiences_healing_not_classic_psychedelic_mysticism_empathogenic_transcendence"
      ],
      interventions: [
        "psychedelic_assisted_therapy_griffiths_2016_psilocybin_25_30mg_high_dose_supportive_setting_preparation_8_hours_session_6_8_hours_eyeshades_music_integration_3_sessions_60_80_percent",
        "meditation_retreats_intensive_practice_rare_mystical_breakthroughs_vipassana_10_day_silent_goenka_zen_sesshin_5_7_days_monastic_training_years_decades",
        "contemplative_prayer_christian_mystical_traditions_centering_prayer_keating_cloud_unknowing_hesychasm_prayer_quiet_union_teresa_avila",
        "holotropic_breathwork_grof_1985_hyperventilation_altered_state_occasional_mystical_experiences",
        "sensory_deprivation_float_tanks_restricted_environmental_stimulation_therapy_hours_dark_silent_tank_occasional_mystical"
      ],
      controversies: [
        "perennial_philosophy_vs_cultural_construction_perennialists_huxley_stace_same_core_mystical_all_religions_constructivists_katz_experiences_shaped_cultural_religious_context",
        "ontological_status_brain_states_vs_genuine_insight_ultimate_reality_reductionism_just_brain_chemistry_mystical_realism_brain_states_mechanism_accessing_transcendent_agnosticism",
        "psychedelics_vs_earned_mysticism_critique_psychedelics_shortcuts_not_authentic_meditation_response_same_phenomenology_outcomes_brain_patterns_huxley_gratuitous_grace"
      ],
      aftereffects: [
        "personality_increase_openness_griffiths_2011_rare_adult_personality_change_mystical_experiences_do_it",
        "meaning_life_lasting_increase_sense_meaning_purpose",
        "death_acceptance_decrease_fear_death_increase_peace_mortality",
        "prosocial_behavior_increase_compassion_altruism_ethical_behavior",
        "spiritual_transformation_increase_spirituality_regardless_religious_affiliation",
        "well_being_lasting_increase_life_satisfaction_positive_affect"
      ]
    }
  )

  defresonance(:mystical_experience,
    influences: [
      {:spiritual_experience, 0.9, delay: 0},
      {:unity_consciousness, 0.9, delay: 0},
      {:meaning_in_life, 0.8, delay: 60}
    ]
  )

  defmodality(:spiritual_experience,
    layer: :l12_transcendent,
    name: "Spiritual Experience (Connection to Sacred/Divine)",
    description: """
    Sense of connection to sacred, divine, transcendent reality; spiritual awakening.
    Range: 0.0 (no spiritual experience) to 1.0 (profound spiritual connection/awakening).

    **Spiritual Experience Definition** (James, 1902; Pargament, 1999):

    - **Spiritual**: Connection to sacred, transcendent, ultimate reality
      - Broader than religious (can be secular or religious)
      - Core: Sense of something "beyond" ordinary experience
    - **Religious**: Institutionalized, doctrinal, communal
      - Specific traditions (Christianity, Islam, Buddhism, etc.)
    - **Overlap**: Spiritual experiences often occur within religious contexts

    **Types of Spiritual Experiences** (Hood, 2001; Miller & C'de Baca, 2001):

    1. **Conversion/Awakening**: Sudden spiritual transformation
       - "Born again" (Christianity), Satori (Zen), Metanoia (transformation)
       - Paul on road to Damascus (sudden conversion)
    2. **Communion with Divine**: Sense of divine presence, connection to God/universe
       - Prayer experiences, contemplation, devotional practices
    3. **Transcendent Insight**: Profound understanding of spiritual truths
       - Gnosis (knowing), revelation, enlightenment moments
    4. **Sacred Presence**: Feeling of holiness, reverence in nature/places/people
       - Wilderness, cathedrals, sacred sites, holy people
    5. **Synchronicity**: Meaningful coincidences, divine providence
       - Jung's synchronicity, "everything happens for a reason"

    **Spiritual Struggles** (Pargament et al., 2000):

    - **Divine struggles**: Anger at God, feeling abandoned, punished
    - **Demonic struggles**: Evil forces, spiritual warfare
    - **Interpersonal struggles**: Conflicts with religious community
    - **Ultimate meaning struggles**: Doubt, existential crisis, dark night of soul
    - **Moral struggles**: Guilt, sin, unworthiness

    **Neural Architecture** (Newberg et al., 2010; Beauregard & Paquette, 2006):

    - **Frontal Cortex**: Meaning, significance, devotional focus
      - **Prefrontal cortex (PFC)**: Executive control, intentional prayer/meditation
      - **Ventromedial PFC (vmPFC)**: Value, sacredness, significance
      - Spiritual experiences → ↑ vmPFC → sense of sacredness

    - **Temporal Lobe**: Religious/spiritual experiences, sense of presence
      - Temporal lobe epilepsy → spontaneous religious experiences
      - "Sensed presence" (God, angels, deceased loved ones)
      - Persinger's "God helmet" (controversial) - TMS → spiritual feelings

    - **Parietal Cortex**: Self-transcendence, boundary dissolution
      - ↓ Superior parietal lobule (SPL) → oneness with divine
      - Franciscan nuns praying → ↓ SPL (Newberg et al., 2003)

    - **Limbic System**: Emotional salience, spiritual feelings
      - **Amygdala**: Awe, fear of God, numinous experience (Otto, 1917)
      - **Anterior cingulate cortex (ACC)**: Devotional absorption
      - **Insula**: Felt sense of divine presence

    **Neurotransmitter Systems**:

    - **Dopamine**: Reward, spiritual bliss, divine connection
      - Prayer, worship, spiritual practices → DA release
      - "God spot" (controversial) - D2 receptors → religiosity?
      - Comings et al. (2000): DRD2 gene variants → religiosity

    - **Serotonin**: Spiritual openness, transcendent experiences
      - 5-HT2A activation (psychedelics) → spiritual experiences
      - High 5-HT → spiritual openness, meaning-making

    - **Oxytocin**: Love, connection, devotional experiences
      - Prayer, worship, communion → oxytocin release
      - Felt connection to God/divine → oxytocin-mediated bonding

    - **Endorphins**: Bliss, ecstatic prayer, spiritual euphoria
      - Prolonged prayer, meditation, worship → endorphin release
      - "Runner's high" equivalent for spiritual practices

    **Measurement**:

    1. **Daily Spiritual Experience Scale (DSES)** (Underwood & Teresi, 2002):
       - 16 items: "I feel God's presence", "I find strength in my religion/spirituality"
       - 6-point frequency scale
       - α = 0.94-0.95 (excellent reliability)
       - Widely used in health research (spirituality → better health outcomes)

    2. **Spiritual Transcendence Scale (STS)** (Piedmont, 1999):
       - 24 items, 5-point scale
       - 3 facets: Universality, prayer fulfillment, connectedness

    3. **Functional Assessment of Chronic Illness Therapy - Spiritual Well-Being (FACIT-Sp)**:
       - 12 items for cancer patients: Meaning, peace, faith
       - Used in palliative care, oncology

    4. **Brief Multidimensional Measure of Religiousness/Spirituality (BMMRS)**:
       - 38 items across 12 domains (daily experience, forgiveness, coping, etc.)

    **Individual Differences**:

    - **High spiritual experiences**: Religious practitioners, mystics, seekers, elderly
    - **Low spiritual experiences**: Atheists, materialists, young adults, skeptics
    - **Developmental trajectory**: ↑ with age (especially late life, near death)
    - **Cultural variation**: Individualist cultures (personal relationship with God) vs Collectivist (communal spirituality)
    - **Personality**: High openness → more spiritual experiences

    **Clinical Relevance**:

    - **Health Benefits**: Spirituality → better health outcomes (meta-analyses)
      - Koenig et al. (2012): Religious involvement → ↓ mortality (odds ratio 1.18)
      - 1,200+ studies: Spirituality → ↓ depression, anxiety, substance abuse
      - Mechanisms: Social support, meaning/purpose, healthy behaviors, stress buffering

    - **Depression**: Spiritual experiences → ↓ depression, ↑ resilience
      - Spiritual struggles → ↑ depression (anger at God, abandonment)
      - Religious coping (positive) → ↓ depression, (negative) → ↑ depression

    - **Addiction**: Spiritual awakening → recovery (12-step programs)
      - Alcoholics Anonymous: "Spiritual awakening" as core mechanism
      - Higher Power (God as understood) → surrender ego → recovery
      - 12-step spirituality → abstinence, meaning, community

    - **Grief/Bereavement**: Spiritual experiences → comfort, meaning
      - Sense of continued connection to deceased (spiritual bonds)
      - After-death communication experiences (ADCs) - dreams, signs, presence
      - Meaning-making through spiritual frameworks

    - **Terminal Illness**: Spiritual experiences → death acceptance, peace
      - Puchalski et al. (2009): Spiritual care in palliative care essential
      - Spiritual well-being → ↓ end-of-life despair, ↑ quality of life
      - Chaplaincy, spiritual counseling, sacred rituals

    - **PTSD**: Spiritual experiences → post-traumatic growth
      - Trauma → spiritual struggles (why did God allow this?)
      - Spiritual growth → meaning from suffering, forgiveness, connection
      - Chaplaincy in military (moral injury, spiritual wounds)

    **Interventions**:

    - **Spiritual Counseling/Chaplaincy**:
      - Professional spiritual care (hospital chaplains, pastoral counselors)
      - Address spiritual struggles, facilitate meaning-making
      - Respect diverse spiritual/religious traditions

    - **Meditation/Contemplative Prayer**:
      - Christian contemplative tradition (centering prayer, lectio divina)
      - Buddhist meditation (metta, vipassana)
      - Sufism (dhikr, remembrance of God)
      - Yoga, qigong, tai chi (embodied spirituality)

    - **Religious/Spiritual Rituals**:
      - Communion, baptism, confession (Christianity)
      - Salat (Islamic prayer 5× daily)
      - Sabbath observance, pilgrimage, fasting
      - Sacred ceremonies (vision quests, sweat lodges, ayahuasca rituals)

    - **Meaning-Centered Therapy** (Breitbart et al., 2010):
      - For cancer patients: Explore meaning, legacy, spirituality
      - 8 sessions → ↑ spiritual well-being, ↓ depression/anxiety

    - **Psychedelic-Assisted Therapy**: Spiritual experiences via psilocybin
      - Griffiths et al. (2018): Psilocybin → ↑ spiritual significance
      - 60% rate experience as "among top 5 most spiritually significant of life"
      - Lasting ↑ spirituality (14 months post-session)

    - **Nature-Based Spiritual Practices**:
      - Wilderness solo quests, vision fasts
      - Shinrin-yoku (forest bathing) as spiritual practice
      - Sacred site pilgrimages (Camino de Santiago, Mecca, Ganges)

    **Spiritual Emergencies** (Grof & Grof, 1989):

    - **Definition**: Overwhelming spiritual experiences causing crisis
      - Kundalini awakening (intense energy, visions, disorientation)
      - Dark night of the soul (spiritual desolation, emptiness)
      - Psychotic-like symptoms (visions, voices, paranoia)
    - **Differential Diagnosis**: Spiritual emergency vs psychosis
      - Spiritual emergency: Maintains functioning, seeks meaning, integrates eventually
      - Psychosis: Impaired functioning, bizarre delusions, persistent disorganization
    - **Treatment**: Integration support (not just antipsychotics)
      - Spiritual Emergency Network, Spiritual Competency Resource Center

    **Cross-Cultural Perspectives**:

    - **Christianity**: Born-again experiences, Holy Spirit, divine grace
    - **Islam**: Tawakkul (trust in God), Sufi ecstasy (Rumi)
    - **Buddhism**: Enlightenment (nirvana), emptiness (sunyata), Buddha-nature
    - **Hinduism**: Moksha (liberation), darshan (seeing divine), bhakti (devotion)
    - **Indigenous**: Vision quests, spirit guides, ancestor communication
    - **Secular**: Awe in nature, cosmic perspective, connection to humanity

    **Relationship to Meaning** (Park, 2005):

    - **Meaning-making**: Spiritual experiences provide ultimate meaning
      - Life has purpose (divine plan, karma, destiny)
      - Suffering has meaning (test, growth, redemption)
      - Death is not the end (afterlife, reincarnation, spiritual continuation)
    - **Global meaning**: Overarching worldview (why universe exists)
    - **Situational meaning**: Specific events (why did this happen to me?)

    **Decay** (720 min): Spiritual experience acute state transient (minutes to hours),
    but often catalyzes lasting spiritual transformation (weeks to lifetime).
    The felt sense of divine presence or sacredness fades, but conviction, faith,
    and spiritual orientation persist. Restored by spiritual practices, prayer,
    rituals, sacred spaces, spiritual community.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 720 minutes (12 hours - slow decay, lasting transformation)
    decay_params: %{half_life: 43_200},
    unit: "normalized",
    tags: ["spiritual_experience", "divine", "sacred", "awakening", "prayer"],
    metadata: %{
      category: "mystical_states",
      brain_regions: [
        "frontal_cortex_meaning_significance_devotional_focus_PFC_executive_control_intentional_prayer_meditation_vmPFC_value_sacredness_increase_vmPFC_sense_sacredness",
        "temporal_lobe_religious_spiritual_experiences_sense_presence_temporal_lobe_epilepsy_spontaneous_religious_sensed_presence_God_angels_deceased_persinger_god_helmet_TMS_spiritual_feelings",
        "parietal_cortex_self_transcendence_boundary_dissolution_decrease_SPL_superior_parietal_lobule_oneness_divine_newberg_2003_franciscan_nuns_praying",
        "limbic_system_emotional_salience_spiritual_feelings_amygdala_awe_fear_God_numinous_otto_1917_ACC_devotional_absorption_insula_felt_sense_divine_presence"
      ],
      neurotransmitters: [
        "dopamine_reward_spiritual_bliss_divine_connection_prayer_worship_spiritual_practices_DA_release_god_spot_D2_receptors_religiosity_comings_2000_DRD2_gene_variants",
        "serotonin_spiritual_openness_transcendent_experiences_5HT2A_activation_psychedelics_spiritual_high_spiritual_openness_meaning_making",
        "oxytocin_love_connection_devotional_experiences_prayer_worship_communion_oxytocin_release_felt_connection_God_divine_oxytocin_mediated_bonding",
        "endorphins_bliss_ecstatic_prayer_spiritual_euphoria_prolonged_prayer_meditation_worship_endorphin_release_runners_high_equivalent_spiritual_practices"
      ],
      spiritual_experience_types: [
        "conversion_awakening_sudden_spiritual_transformation_born_again_satori_metanoia_paul_damascus_sudden_conversion",
        "communion_divine_sense_divine_presence_connection_God_universe_prayer_experiences_contemplation_devotional_practices",
        "transcendent_insight_profound_understanding_spiritual_truths_gnosis_knowing_revelation_enlightenment_moments",
        "sacred_presence_feeling_holiness_reverence_nature_places_people_wilderness_cathedrals_sacred_sites_holy_people",
        "synchronicity_meaningful_coincidences_divine_providence_jung_synchronicity_everything_happens_reason"
      ],
      spiritual_struggles: [
        "divine_struggles_anger_God_feeling_abandoned_punished",
        "demonic_struggles_evil_forces_spiritual_warfare",
        "interpersonal_struggles_conflicts_religious_community",
        "ultimate_meaning_struggles_doubt_existential_crisis_dark_night_soul",
        "moral_struggles_guilt_sin_unworthiness"
      ],
      measurement: [
        "DSES_daily_spiritual_experience_scale_underwood_teresi_2002_16_items_feel_God_presence_find_strength_religion_spirituality_6_point_alpha_0.94_0.95_excellent",
        "STS_spiritual_transcendence_scale_piedmont_1999_24_items_5_point_3_facets_universality_prayer_fulfillment_connectedness",
        "FACIT_Sp_functional_assessment_chronic_illness_therapy_spiritual_well_being_12_items_cancer_patients_meaning_peace_faith_palliative_care_oncology",
        "BMMRS_brief_multidimensional_measure_religiousness_spirituality_38_items_12_domains_daily_experience_forgiveness_coping"
      ],
      clinical: [
        "health_benefits_spirituality_better_health_outcomes_meta_analyses_koenig_2012_religious_involvement_decrease_mortality_OR_1.18_1200_studies_spirituality_decrease_depression_anxiety_substance_abuse",
        "depression_spiritual_experiences_decrease_depression_increase_resilience_spiritual_struggles_increase_depression_anger_God_abandonment_religious_coping_positive_decrease_negative_increase",
        "addiction_spiritual_awakening_recovery_12_step_programs_alcoholics_anonymous_spiritual_awakening_core_mechanism_higher_power_God_surrender_ego_recovery_12_step_spirituality_abstinence_meaning_community",
        "grief_bereavement_spiritual_experiences_comfort_meaning_sense_continued_connection_deceased_spiritual_bonds_after_death_communication_ADCs_dreams_signs_presence_meaning_making_spiritual_frameworks",
        "terminal_illness_spiritual_experiences_death_acceptance_peace_puchalski_2009_spiritual_care_palliative_care_essential_spiritual_well_being_decrease_despair_increase_quality_life_chaplaincy_counseling_sacred_rituals",
        "PTSD_spiritual_experiences_post_traumatic_growth_trauma_spiritual_struggles_why_God_allow_this_spiritual_growth_meaning_suffering_forgiveness_connection_chaplaincy_military_moral_injury_spiritual_wounds"
      ],
      interventions: [
        "spiritual_counseling_chaplaincy_professional_spiritual_care_hospital_chaplains_pastoral_counselors_address_spiritual_struggles_facilitate_meaning_making_respect_diverse_spiritual_religious_traditions",
        "meditation_contemplative_prayer_christian_contemplative_centering_prayer_lectio_divina_buddhist_meditation_metta_vipassana_sufism_dhikr_remembrance_God_yoga_qigong_tai_chi_embodied_spirituality",
        "religious_spiritual_rituals_communion_baptism_confession_christianity_salat_islamic_prayer_5_daily_sabbath_observance_pilgrimage_fasting_sacred_ceremonies_vision_quests_sweat_lodges_ayahuasca",
        "meaning_centered_therapy_breitbart_2010_cancer_patients_explore_meaning_legacy_spirituality_8_sessions_increase_spiritual_well_being_decrease_depression_anxiety",
        "psychedelic_assisted_therapy_spiritual_experiences_psilocybin_griffiths_2018_psilocybin_increase_spiritual_significance_60_percent_top_5_most_spiritually_significant_life_lasting_increase_spirituality_14_months",
        "nature_based_spiritual_practices_wilderness_solo_quests_vision_fasts_shinrin_yoku_forest_bathing_spiritual_practice_sacred_site_pilgrimages_camino_santiago_mecca_ganges"
      ],
      spiritual_emergencies: [
        "definition_overwhelming_spiritual_experiences_causing_crisis_kundalini_awakening_intense_energy_visions_disorientation_dark_night_soul_spiritual_desolation_emptiness_psychotic_like_symptoms_visions_voices_paranoia",
        "differential_diagnosis_spiritual_emergency_vs_psychosis_spiritual_emergency_maintains_functioning_seeks_meaning_integrates_psychosis_impaired_functioning_bizarre_delusions_persistent_disorganization",
        "treatment_integration_support_not_just_antipsychotics_spiritual_emergency_network_spiritual_competency_resource_center"
      ],
      cross_cultural: [
        "christianity_born_again_experiences_holy_spirit_divine_grace",
        "islam_tawakkul_trust_God_sufi_ecstasy_rumi",
        "buddhism_enlightenment_nirvana_emptiness_sunyata_buddha_nature",
        "hinduism_moksha_liberation_darshan_seeing_divine_bhakti_devotion",
        "indigenous_vision_quests_spirit_guides_ancestor_communication",
        "secular_awe_nature_cosmic_perspective_connection_humanity"
      ],
      meaning_making: [
        "park_2005_spiritual_experiences_provide_ultimate_meaning_life_has_purpose_divine_plan_karma_destiny_suffering_has_meaning_test_growth_redemption_death_not_end_afterlife_reincarnation_spiritual_continuation",
        "global_meaning_overarching_worldview_why_universe_exists",
        "situational_meaning_specific_events_why_did_this_happen_me"
      ]
    }
  )

  defresonance(:spiritual_experience,
    influences: [
      {:mystical_experience, 0.9, delay: 0},
      {:meaning_in_life, 0.8, delay: 30},
      {:death_acceptance, 0.7, delay: 60}
    ]
  )
end
