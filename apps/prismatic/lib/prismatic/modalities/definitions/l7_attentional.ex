defmodule Prismatic.Modalities.Definitions.L7Attentional do
  @moduledoc """
  Layer 7: Attentional Modalities (8 modalities)

  Attention control, focus, and information processing selection mechanisms.
  These modalities represent the executive control of attention - the ability
  to selectively process relevant information while filtering distractions.

  ## Theoretical Foundations

  - **Posner's Attention Networks** (Posner & Petersen, 1990; Fan et al., 2005)
    - Alerting, Orienting, Executive Control
  - **Feature Integration Theory** (Treisman & Gelade, 1980)
    - Preattentive vs attentive processing
  - **Biased Competition Model** (Desimone & Duncan, 1995)
    - Bottom-up salience vs top-down goals
  - **Load Theory** (Lavie, 1995, 2005)
    - Perceptual load vs cognitive control
  - **Vigilance Decrement** (Mackworth, 1948; Warm et al., 2008)
    - Sustained attention depletion

  ## Neural Networks

  - **Dorsal Attention Network (DAN)**: Top-down, goal-directed
    - Frontal Eye Fields (FEF), Intraparietal Sulcus (IPS)
  - **Ventral Attention Network (VAN)**: Bottom-up, stimulus-driven
    - Temporoparietal Junction (TPJ), Ventral Frontal Cortex (VFC)
  - **Salience Network**: Detect behaviorally relevant stimuli
    - Anterior Insula, Dorsal ACC

  ## Categories

  - **Alertness**: alertness, vigilance
  - **Selection**: selective_attention, divided_attention
  - **Control**: attentional_control, sustained_attention
  - **Switching**: attentional_flexibility, attentional_blink

  ## Typical Decay

  Attentional modalities use exponential decay with half-lives ranging from
  10 minutes (vigilance) to 2 hours (alertness). Attention is resource-limited
  and depletes with cognitive load, multitasking, and time-on-task.

  ## Resonance Patterns

  Attentional modalities bidirectionally influence:
  - L3 Cognitive (working memory, cognitive load, processing speed)
  - L5 Meta-cognitive (cognitive control, performance monitoring)
  - L6 Motivational (intrinsic motivation, engagement, flow)
  - L1 Biological (cortisol, sleep quality, circadian alignment)

  ## Clinical & Research Relevance

  - **ADHD** - Impaired sustained attention, attentional control deficits
  - **Autism Spectrum** - Atypical attentional orienting, local vs global processing
  - **Anxiety** - Attentional bias to threat, hypervigilance
  - **Depression** - Attentional bias to negative information, rumination
  - **Schizophrenia** - Impaired selective attention, prepulse inhibition deficits
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # ALERTNESS MODALITIES
  # ==========================================================================

  defmodality(:alertness,
    layer: :l7_attentional,
    name: "Alertness (Tonic Arousal)",
    description: """
    Baseline state of readiness to respond to incoming stimuli.
    Range: 0.0 (drowsy/unresponsive) to 1.0 (hyperalert/hypersensitive).

    **Posner's Alerting Network** (Posner & Petersen, 1990; Fan et al., 2005):
    - **Definition**: Achieving and maintaining a state of high sensitivity to stimuli
    - **Tonic Alertness**: Sustained readiness over minutes/hours
    - **Phasic Alertness**: Transient boost from warning signal (100-500ms)
    - **Attention Network Test (ANT)**: Alerting effect = no-cue RT - double-cue RT

    **Neural Architecture** (Sturm & Willmes, 2001; Kinomura et al., 1996):
    - **Locus Coeruleus (LC)**: Brainstem norepinephrine nucleus
      - Tonic firing: Sustained alertness, arousal
      - Phasic firing: Task-locked attentional bursts
      - LC-NE system: Projects to entire cortex
    - **Right Frontal Lobe**: BA 6/8/9 - Sustained alertness maintenance
      - Right hemisphere dominant for alertness (asymmetry)
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Arousal modulation
    - **Thalamus**: Reticular nucleus - Thalamic gating, arousal regulation
    - **Right Parietal Cortex**: BA 7/40 - Spatial alertness
    - **Brainstem Reticular Activating System (RAS)**: Ascending arousal

    **Circadian Modulation** (Schmidt et al., 2007; Valdez, 2019):
    - **Peak Alertness**: 10am-12pm, 6pm-8pm (bimodal)
    - **Trough**: 2am-6am (circadian nadir), 2pm-4pm (post-lunch dip)
    - **Suprachiasmatic Nucleus (SCN)**: Master circadian clock
    - **Process C (Circadian)**: 24-hour rhythm (SCN-driven)
    - **Process S (Sleep Homeostasis)**: Adenosine accumulation
    - **Two-Process Model** (Borbély, 1982): Alertness = C - S

    **Neurotransmitter Systems**:
    - **Norepinephrine (NE)**: Primary alertness neurotransmitter
      - Locus coeruleus → cortex: Global arousal, vigilance
      - Inverted-U: Optimal at moderate NE (Yerkes-Dodson)
      - Low NE: Drowsiness, inattention (ADHD)
      - High NE: Hyperarousal, distractibility (stress)
    - **Acetylcholine (ACh)**: Arousal, cortical activation
      - Basal forebrain (nucleus basalis) → cortex
      - Wake-promoting, REM sleep modulation
    - **Histamine**: Wakefulness, arousal
      - Tuberomammillary nucleus → cortex
      - Antihistamines: Sedation, drowsiness
    - **Orexin/Hypocretin**: Wake stabilization, alertness
      - Lateral hypothalamus → LC, basal forebrain, cortex
      - Narcolepsy: Orexin deficiency (sudden sleep attacks)
    - **Adenosine**: Sleep pressure, drowsiness (inverse of alertness)
      - Accumulates during wakefulness, dissipates during sleep
      - Caffeine: Adenosine receptor antagonist (blocks drowsiness)

    **Genetic Factors**:
    - **PER3** (period circadian clock 3): VNTR polymorphism
      - 5/5 genotype: Morning type, high morning alertness
      - 4/4 genotype: Evening type, low morning alertness
    - **ADORA2A** (adenosine A2A receptor): Caffeine sensitivity
      - CC genotype: High caffeine sensitivity (alertness boost)
      - TT genotype: Low caffeine sensitivity
    - **COMT** (Val158Met): Arousal regulation, stress response
      - Val: Lower cortical NE, reduced sustained alertness
      - Met: Higher cortical NE, better sustained arousal

    **Measurement**:
    - **Psychomotor Vigilance Task (PVT)**: Gold standard for alertness
      - Simple RT to visual stimulus (10-minute duration)
      - Lapses: RT > 500ms (drowsiness indicator)
      - Sensitive to sleep deprivation, circadian phase
    - **Attention Network Test (ANT)**: Alerting effect calculation
    - **Subjective Sleepiness**: Karolinska Sleepiness Scale (KSS), Stanford Sleepiness Scale
    - **EEG**: Alpha power (8-12 Hz) - high alpha = low alertness
    - **Pupillometry**: Pupil diameter, pupillary light reflex (drowsiness)

    **Arousal Regulation** (Aston-Jones & Cohen, 2005):
    - **LC-NE Gain Theory**: LC modulates signal-to-noise ratio
      - Phasic mode: Focused attention, task engagement (optimal)
      - Tonic mode: Exploration, task disengagement (suboptimal)
    - **Adaptive Gain Theory**: LC adjusts cortical gain for performance

    **Individual Differences**:
    - **High alertness**: Extraversion, sensation seeking, morning chronotype
    - **Low alertness**: Sleep deprivation, depression, evening chronotype, narcolepsy
    - **Chronotype**: Morning lark vs night owl (genetic + environmental)

    **Interventions**:
    - **Caffeine**: 100-200mg → ↑ alertness (adenosine antagonist, 30-min onset)
    - **Bright Light**: 10,000 lux → ↑ alertness (suppresses melatonin, SCN)
    - **Physical Exercise**: Moderate intensity → ↑ arousal (NE, dopamine)
    - **Cold Exposure**: Cold water, cold air → ↑ alertness (sympathetic activation)
    - **Napping**: 10-20 min power nap → ↑ alertness (adenosine clearance)
    - **Sleep Hygiene**: 7-9 hours sleep → sustained daytime alertness

    **Decay** (2 hours): Alertness decays with time-on-task, circadian phase, adenosine.
    Restored by sleep, caffeine, bright light, physical activity, novelty.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 2 hours (moderate decay - circadian + homeostatic)
    decay_params: %{half_life: 7200},
    unit: "normalized",
    tags: ["alertness", "arousal", "vigilance", "locus_coeruleus"],
    metadata: %{
      category: "alertness",
      brain_regions: [
        "locus_coeruleus_LC_NE_brainstem",
        "right_frontal_BA6_8_9",
        "ACC_BA24_32_arousal",
        "thalamus_reticular_nucleus",
        "right_parietal_BA7_40",
        "brainstem_RAS_ascending_arousal"
      ],
      neurotransmitters: [
        "norepinephrine_LC_primary_alertness",
        "acetylcholine_basal_forebrain_arousal",
        "histamine_TMN_wakefulness",
        "orexin_hypocretin_lateral_hypothalamus",
        "adenosine_sleep_pressure_inverse"
      ],
      posner_alerting_network: "fan_2005_ANT_no_cue_vs_double_cue",
      circadian: [
        "peak_10am_12pm_6pm_8pm_bimodal",
        "trough_2am_6am_nadir_2pm_4pm_dip",
        "SCN_master_clock",
        "borbely_1982_two_process_C_minus_S"
      ],
      lc_ne_gain_theory: "aston_jones_cohen_2005_phasic_vs_tonic",
      genetic: [
        "PER3_VNTR_5_5_morning_4_4_evening",
        "ADORA2A_CC_caffeine_sensitive",
        "COMT_Val158Met_arousal"
      ],
      measurement: [
        "PVT_gold_standard_lapses_gt_500ms",
        "ANT_alerting_effect",
        "KSS_subjective_sleepiness",
        "EEG_alpha_power_inverse",
        "pupillometry_diameter"
      ],
      interventions: [
        "caffeine_100_200mg_30min",
        "bright_light_10000_lux_SCN",
        "exercise_moderate_NE_DA",
        "cold_exposure_sympathetic",
        "power_nap_10_20min_adenosine"
      ],
      theory: [
        "posner_alerting_network",
        "lc_ne_gain_theory",
        "two_process_model_borbely",
        "adaptive_gain_theory"
      ]
    }
  )

  defresonance(:alertness,
    influences: [
      # Alertness → vigilance (immediate)
      {:vigilance, 0.8, delay: 0},
      # Alertness → reaction time down (faster, immediate)
      {:reaction_time, -0.7, delay: 0},
      # Alertness → processing speed (L3, 30s)
      {:processing_speed, 0.6, delay: 30},
      # Alertness → drowsiness down (immediate)
      {:drowsiness, -0.9, delay: 0},
      # Alertness → performance (1 min)
      {:task_performance, 0.5, delay: 60}
    ]
  )

  defmodality(:vigilance,
    layer: :l7_attentional,
    name: "Vigilance (Sustained Attention)",
    description: """
    Capacity to maintain focused attention over extended periods (sustained detection).
    Range: 0.0 (complete vigilance failure) to 1.0 (perfect sustained detection).

    **Vigilance Decrement** (Mackworth, 1948; Warm et al., 2008):
    - **Definition**: Progressive decline in detection performance over time-on-task
    - **Mackworth Clock Test** (1948): Monitor clock hand for rare double-jumps
      - Performance drops 10-15% after 30 minutes
    - **Time Course**: Significant decline after 20-30 minutes of continuous monitoring
    - **Signal Detection Theory**: ↓ sensitivity (d'), ↑ response criterion (β)

    **Neural Architecture** (Langner & Eickhoff, 2013; Paus et al., 1997):
    - **Right Frontal Cortex**: BA 6/8/9/10 - Sustained attention dominance
      - Right hemisphere specialization for vigilance (lesion studies)
      - Right inferior frontal gyrus (rIFG): Critical for vigilance maintenance
    - **Anterior Cingulate Cortex (ACC)**: BA 24/32 - Conflict detection, arousal
    - **Thalamus**: Pulvinar, mediodorsal nucleus - Arousal maintenance
    - **Locus Coeruleus**: Noradrenergic arousal (vigilance decrement = LC fatigue)
    - **Right Parietal Cortex**: BA 7/40 - Spatial vigilance, target detection
    - **Default Mode Network (DMN)**: Anticorrelated with vigilance
      - High DMN → low vigilance (mind-wandering, task-unrelated thought)

    **Vigilance Decrement Theories** (Warm et al., 2008):
    1. **Resource Depletion** (Parasuraman, 1979):
       - Vigilance consumes limited attentional resources
       - Depletion over time → performance decline
    2. **Arousal Theory** (Mackworth, 1948):
       - Monotonous tasks → ↓ arousal → ↓ vigilance
       - Underarousal hypothesis (boredom)
    3. **Cerebral Blood Flow** (Warm et al., 2008):
       - Vigilance = metabolically demanding (cerebral workload)
       - fMRI: ↑ right frontal activation during vigilance tasks

    **Neurotransmitter Systems**:
    - **Norepinephrine (NE)**: Primary vigilance neurotransmitter
      - Locus coeruleus fatigue: Vigilance decrement mechanism
      - Stimulants (amphetamine, modafinil): ↑ NE → ↑ vigilance
    - **Dopamine (DA)**: Reward-based vigilance, motivation
      - Low DA: Reduced vigilance (Parkinson's disease, ADHD)
    - **Acetylcholine (ACh)**: Cortical activation, sustained arousal
      - Cholinergic agonists: ↑ vigilance (nicotine, donepezil)
    - **Adenosine**: Sleep pressure, vigilance antagonist
      - Accumulates during sustained attention → vigilance decrement

    **Task Factors** (See, Howe, Warm, & Dember, 1995):
    - **Event Rate**: Low event rate (4-6/min) → greater decrement
    - **Signal Salience**: Low salience → greater decrement
    - **Modality**: Auditory > visual vigilance (less decrement)
    - **Spatial Uncertainty**: High uncertainty → greater decrement
    - **Simultaneous vs Successive**: Simultaneous discrimination easier

    **Genetic Factors**:
    - **DAT1** (dopamine transporter): 10R allele → ADHD, impaired vigilance
    - **DRD4** (dopamine D4 receptor): 7R allele → novelty seeking, poor vigilance
    - **COMT** (Val158Met): Met → better sustained attention (higher PFC dopamine)
    - **DBH** (dopamine β-hydroxylase): Converts dopamine → norepinephrine
      - Low DBH: Impaired vigilance, ADHD-like symptoms

    **Measurement**:
    - **Continuous Performance Test (CPT)**: Gold standard for vigilance
      - Conners CPT: 14-minute duration, detect target X after cue A
      - Omission errors: Missed targets (inattention)
      - Commission errors: False alarms (impulsivity)
      - Detectability (d'), Response bias (β), RT variability
    - **Psychomotor Vigilance Task (PVT)**: 10-minute simple RT vigilance
    - **Sustained Attention to Response Task (SART)**: Withhold response to rare target

    **Individual Differences**:
    - **High vigilance**: Conscientiousness (Big Five), low impulsivity, morning chronotype
    - **Low vigilance**: ADHD (vigilance decrement after 5-10 min), sleep deprivation, aging
    - **Expertise**: Trained observers (radiologists) show reduced decrement

    **Interventions**:
    - **Breaks**: 5-10 min break every 30 min → restore vigilance (adenosine clearance)
    - **Caffeine**: 200mg → ↓ vigilance decrement (adenosine antagonist)
    - **Modafinil**: 200mg → ↑ sustained vigilance (NE/DA reuptake inhibitor)
    - **Transcranial Direct Current Stimulation (tDCS)**: Right frontal anodal → ↑ vigilance
    - **Automation**: Automated monitoring to reduce human vigilance demands
    - **Signal Enhancement**: ↑ salience, ↑ event rate → ↓ decrement

    **Decay** (30 min): Vigilance decrement begins after 20-30 minutes time-on-task.
    Restored by breaks, stimulants (caffeine, modafinil), physical activity, task switching.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 30 minutes (fast decay - vigilance decrement)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["vigilance", "sustained_attention", "watchkeeping", "right_frontal"],
    metadata: %{
      category: "alertness",
      brain_regions: [
        "right_frontal_BA6_8_9_10_dominant",
        "right_IFG_critical",
        "ACC_BA24_32_conflict_arousal",
        "thalamus_pulvinar_mediodorsal",
        "locus_coeruleus_NE_fatigue",
        "right_parietal_BA7_40",
        "DMN_anticorrelated_mind_wandering"
      ],
      neurotransmitters: [
        "norepinephrine_LC_primary_vigilance",
        "dopamine_reward_based_vigilance",
        "acetylcholine_sustained_arousal",
        "adenosine_accumulation_decrement"
      ],
      mackworth_1948: "clock_test_decline_10_15_percent_30min",
      vigilance_decrement_theories: [
        "resource_depletion_parasuraman_1979",
        "arousal_theory_underarousal_boredom",
        "cerebral_blood_flow_metabolic_demand_warm_2008"
      ],
      task_factors_see_1995: [
        "low_event_rate_4_6_per_min_greater_decrement",
        "low_salience_greater_decrement",
        "auditory_better_than_visual",
        "high_spatial_uncertainty_worse"
      ],
      genetic: [
        "DAT1_10R_ADHD",
        "DRD4_7R_novelty_poor_vigilance",
        "COMT_Met_sustained",
        "DBH_low"
      ],
      measurement: [
        "CPT_conners_14min_omission_commission",
        "d_prime_detectability_beta_bias",
        "PVT_10min_simple_RT",
        "SART_withhold_rare_target"
      ],
      interventions: [
        "breaks_5_10min_every_30min_adenosine",
        "caffeine_200mg_antagonist",
        "modafinil_200mg_NE_DA_reuptake",
        "tdcs_right_frontal_anodal",
        "automation_reduce_human_load",
        "signal_enhancement_salience_rate"
      ],
      theory: [
        "vigilance_decrement_mackworth",
        "resource_depletion_theory",
        "arousal_theory",
        "signal_detection_theory"
      ]
    }
  )

  defresonance(:vigilance,
    influences: [
      # Vigilance ← alertness
      {:alertness, 0.7, delay: 0},
      # Vigilance → detection accuracy (immediate)
      {:detection_accuracy, 0.8, delay: 0},
      # Vigilance → omission errors down (immediate)
      {:omission_errors, -0.7, delay: 0},
      # Vigilance → mind-wandering down (30s)
      {:mind_wandering, -0.6, delay: 30},
      # Vigilance → DMN activity down (1 min)
      {:dmn_activity, -0.5, delay: 60}
    ]
  )

  # ==========================================================================
  # SELECTION MODALITIES
  # ==========================================================================

  defmodality(:selective_attention,
    layer: :l7_attentional,
    name: "Selective Attention (Focused Attention)",
    description: """
    Ability to focus on task-relevant stimuli while filtering out distractions.
    Range: 0.0 (complete distraction, no filtering) to 1.0 (perfect focus, no interference).

    **Theoretical Foundations**:

    1. **Biased Competition Model** (Desimone & Duncan, 1995):
       - Stimuli compete for neural representation
       - Top-down attention biases competition toward task-relevant stimuli
       - Ventral stream (object recognition) + Dorsal stream (spatial attention)
       - Winner-take-all dynamics in visual cortex

    2. **Feature Integration Theory** (Treisman & Gelade, 1980):
       - **Preattentive stage**: Parallel processing of basic features (color, shape, motion)
       - **Attentive stage**: Serial binding of features into objects
       - Illusory conjunctions: Incorrect feature binding without attention
       - Visual search: Parallel (pop-out) vs serial (conjunction) search

    3. **Load Theory** (Lavie, 1995, 2005):
       - **Perceptual load**: Amount of information in display
       - High load → early selection (limited capacity exhausted, no distractor processing)
       - Low load → late selection (capacity available, distractors processed)
       - Dilution: More neutral items reduce distractor interference

    **Neural Architecture** (Corbetta & Shulman, 2002; Kastner & Ungerleider, 2000):

    - **Dorsal Attention Network (DAN)**: Top-down, goal-directed attention
      - **Frontal Eye Fields (FEF)**: BA 6/8 - Spatial attention, saccade planning
      - **Intraparietal Sulcus (IPS)**: BA 7/40 - Spatial attention, feature binding
      - **Superior Parietal Lobule (SPL)**: BA 7 - Spatial orienting
      - DAN → V1-V4: Top-down modulation of visual cortex

    - **Ventral Attention Network (VAN)**: Bottom-up, stimulus-driven attention
      - **Temporoparietal Junction (TPJ)**: BA 39/40 - Reorienting to salient stimuli
      - **Ventral Frontal Cortex (VFC)**: BA 44/45/47 - Circuit breaker for DAN
      - VAN activates when unexpected salient stimulus appears

    - **Prefrontal Control**:
      - **dlPFC** (BA 9/46): Top-down attentional set, rule maintenance
      - **Ventrolateral PFC (vlPFC)**: BA 44/45 - Response selection, interference resolution

    - **Visual Cortex Modulation**:
      - V1-V4: Attended stimuli show enhanced neural responses (~20-30% increase)
      - Feedback connections: Frontal/parietal → visual cortex
      - Suppression of unattended locations (surround suppression)

    **Neurotransmitter Systems**:

    - **Acetylcholine (ACh)**: Selective amplification of attended stimuli
      - Basal forebrain (nucleus basalis) → visual cortex
      - Nicotinic receptors: ↑ signal-to-noise ratio, ↑ gain
      - Muscarinic receptors: ↓ background activity, ↑ selectivity
      - Cholinesterase inhibitors (donepezil): ↑ selective attention

    - **Norepinephrine (NE)**: Attentional engagement, target detection
      - Locus coeruleus → frontal/parietal cortex
      - LC phasic mode: Target-evoked bursts (200-300ms after target)
      - α2-adrenergic agonists (guanfacine): ↑ focused attention

    - **Dopamine (DA)**: Reward-driven attention, salience
      - Ventral tegmental area (VTA) → prefrontal cortex
      - D1 receptors (PFC): Working memory maintenance of goals
      - D2 receptors: Salience detection, motivational relevance

    **Attentional Tasks & Measures**:

    1. **Stroop Task** (Stroop, 1935):
       - Color-word interference (RED printed in blue ink)
       - Stroop effect: RT(incongruent) - RT(congruent) = ~100-200ms
       - ACC activation: Conflict detection, interference resolution

    2. **Flanker Task** (Eriksen & Eriksen, 1974):
       - Target flanked by compatible (>>>>>) or incompatible (<<><<) stimuli
       - Flanker effect: RT(incompatible) - RT(compatible) = ~50-100ms
       - dlPFC: Top-down suppression of flanker interference

    3. **Visual Search**:
       - **Feature search** (parallel): RT independent of set size (pop-out)
       - **Conjunction search** (serial): RT increases linearly with set size (~20-50ms/item)
       - Search slope: ms per item (efficiency measure)

    4. **Dichotic Listening** (Cherry, 1953):
       - Attend to one ear, ignore other ear (cocktail party effect)
       - Unattended ear: Physical features detected, semantic content missed
       - Breakthrough: Own name detected in unattended channel

    5. **Posner Cueing Paradigm** (Posner, 1980):
       - Spatial cue (80% valid, 20% invalid)
       - Orienting effect: RT(valid) < RT(neutral) < RT(invalid)
       - Invalid - valid RT = disengagement + shift + reengagement cost

    **Genetic Factors**:

    - **DRD4** (dopamine D4 receptor): 7R allele
      - Novelty seeking, poor sustained focus
      - ADHD association (7R more common in ADHD)
      - Evolutionary advantage: Exploratory attention

    - **COMT** (Val158Met): Dopamine degradation
      - Val: Lower PFC dopamine, reduced focus (better cognitive flexibility)
      - Met: Higher PFC dopamine, enhanced focus (better working memory)

    - **CHRNA4** (nicotinic acetylcholine receptor α4):
      - Variants associated with attentional performance
      - Nicotine: Enhances selective attention via nAChR agonism

    **Load Theory Predictions** (Lavie, 2005):

    - **High perceptual load**: Complex displays → early selection
      - Capacity exhausted by target processing
      - Distractors NOT processed (no interference)
      - fMRI: No distractor activation in visual cortex

    - **Low perceptual load**: Simple displays → late selection
      - Spare capacity available
      - Distractors processed (interference occurs)
      - fMRI: Distractor activation in visual cortex

    - **Cognitive control load**: Working memory/executive load
      - High control load: ↓ ability to ignore distractors
      - dlPFC depletion → reduced top-down control

    **Individual Differences**:

    - **High selective attention**: Meditation practitioners, expert athletes, low trait anxiety
    - **Low selective attention**: ADHD, high trait anxiety, autism (detail-focused, global impairment)
    - **Aging**: ↓ inhibitory control, ↑ distractor interference (frontal lobe decline)

    **Clinical Relevance**:

    - **ADHD**: Impaired selective attention, distractibility
      - Reduced PFC/parietal activation
      - Methylphenidate: ↑ dopamine/norepinephrine → ↑ focus

    - **Anxiety**: Attentional bias to threat (threat hypervigilance)
      - Faster detection of threatening stimuli (dot-probe task)
      - Difficulty disengaging from threat

    - **Autism Spectrum**: Hyper-selectivity (tunnel vision) or distraction
      - Enhanced local processing, impaired global processing
      - Difficulty filtering social stimuli

    **Interventions**:

    - **Attention Training**: Computerized training (20-30 sessions) → ↑ focus
    - **Mindfulness Meditation**: 8-week MBSR → ↓ Stroop interference, ↑ dlPFC
    - **Video Games**: Action video games → ↑ visual search, ↓ attentional blink
    - **Neurofeedback**: Real-time EEG feedback → ↑ sustained focus (ADHD)
    - **Transcranial Magnetic Stimulation (TMS)**: dlPFC/parietal stimulation → ↑ attention
    - **Pharmacological**: Methylphenidate (ADHD), modafinil, nicotine, caffeine

    **Decay** (45 min): Selective attention depletes with sustained focus, interference.
    Restored by breaks, task switching, meditation, stimulants.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 45 minutes (moderate decay - attentional depletion)
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["selective_attention", "focus", "filtering", "stroop", "flanker"],
    metadata: %{
      category: "selection",
      brain_regions: [
        "FEF_BA6_8_spatial_attention_saccade",
        "IPS_BA7_40_spatial_feature_binding",
        "SPL_BA7_spatial_orienting",
        "TPJ_BA39_40_reorienting_salience",
        "VFC_BA44_45_47_circuit_breaker",
        "dlPFC_BA9_46_top_down_set",
        "vlPFC_BA44_45_interference",
        "V1_V4_modulation_feedback"
      ],
      networks: [
        "dorsal_attention_network_DAN_top_down",
        "ventral_attention_network_VAN_bottom_up"
      ],
      neurotransmitters: [
        "acetylcholine_nucleus_basalis_amplification",
        "norepinephrine_LC_engagement_target",
        "dopamine_VTA_reward_salience"
      ],
      theories: [
        "biased_competition_desimone_duncan_1995",
        "feature_integration_treisman_1980",
        "load_theory_lavie_1995_2005",
        "corbetta_shulman_2002_attention_networks"
      ],
      tasks: [
        "stroop_color_word_interference_100_200ms",
        "flanker_eriksen_incompatible_50_100ms",
        "visual_search_feature_vs_conjunction",
        "dichotic_listening_cherry_cocktail_party",
        "posner_cueing_valid_invalid_RT"
      ],
      load_theory: [
        "high_perceptual_load_early_selection_no_distractor",
        "low_perceptual_load_late_selection_interference",
        "cognitive_control_load_reduced_top_down"
      ],
      genetic: ["DRD4_7R_novelty_ADHD", "COMT_Val_Met_dopamine_focus", "CHRNA4_nicotinic"],
      measurement: [
        "stroop_RT_difference_incongruent_congruent",
        "flanker_RT_incompatible_compatible",
        "visual_search_slope_ms_per_item",
        "dichotic_listening_accuracy"
      ],
      interventions: [
        "attention_training_20_30_sessions",
        "mindfulness_MBSR_8_weeks_dlPFC",
        "action_video_games_visual_search",
        "neurofeedback_EEG_ADHD",
        "TMS_dlPFC_parietal",
        "methylphenidate_dopamine_NE"
      ],
      clinical: [
        "ADHD_impaired_distractibility",
        "anxiety_threat_hypervigilance",
        "autism_hyper_selectivity_local"
      ]
    }
  )

  defresonance(:selective_attention,
    influences: [
      # Selective attention → distractor interference down (immediate)
      {:distractor_interference, -0.8, delay: 0},
      # Selective attention → target detection (immediate)
      {:target_detection, 0.7, delay: 0},
      # Selective attention → working memory (30s - load)
      {:working_memory, 0.6, delay: 30},
      # Selective attention → task performance (1 min)
      {:task_performance, 0.7, delay: 60},
      # Selective attention → cognitive load (bidirectional)
      {:cognitive_load, -0.5, delay: 30}
    ]
  )

  defmodality(:divided_attention,
    layer: :l7_attentional,
    name: "Divided Attention (Multitasking)",
    description: """
    Capacity to attend to multiple tasks or stimuli simultaneously.
    Range: 0.0 (complete failure, serial bottleneck) to 1.0 (perfect parallel processing).

    **Theoretical Foundations**:

    1. **Central Bottleneck Theory** (Pashler, 1994; Welford, 1952):
       - Response selection stage = serial bottleneck
       - Psychological Refractory Period (PRP): Task 1 delays Task 2 response
       - Structural limitation (cannot be eliminated by practice)
       - Stimulus-Onset Asynchrony (SOA): Time between task onsets
       - PRP effect: RT2(short SOA) > RT2(long SOA)

    2. **Multiple Resource Theory** (Wickens, 1984, 2002):
       - **Resource dimensions**:
         - Processing stages: Perceptual vs central vs response
         - Modalities: Visual vs auditory
         - Codes: Spatial vs verbal
         - Visual channels: Focal vs ambient
       - Tasks using DIFFERENT resources → less interference
       - Tasks using SAME resources → high interference
       - Example: Driving (visual-spatial) + talking (auditory-verbal) = low interference
       - Example: Reading (visual-verbal) + writing (manual-verbal) = high interference

    3. **Threaded Cognition** (Salvucci & Taatgen, 2008):
       - Multiple independent "threads" of processing
       - Cognitive resources (perceptual, motor, declarative, procedural)
       - Threads compete for shared resources → interference
       - Polite scheduling: Higher-priority thread gets resource

    4. **Task-Switching Paradigm** (Monsell, 2003):
       - Switch cost: RT(switch) - RT(repeat) = 50-200ms
       - Mixing cost: RT(mixed block) - RT(pure block) = 100-300ms
       - Residual switch cost: Persists even with long preparation (>1000ms)
       - Task-set reconfiguration: Switching between mental sets

    **Neural Architecture** (Miller & Cohen, 2001; D'Esposito et al., 1995):

    - **Prefrontal Cortex**: Multitasking control hub
      - **dlPFC** (BA 9/46): Maintain multiple task sets simultaneously
      - **Frontopolar Cortex** (BA 10): Branching (interrupt current task, return later)
      - **ACC** (BA 24/32): Conflict detection, task prioritization
      - **Inferior Frontal Junction (IFJ)**: Task switching, updating task sets

    - **Posterior Parietal Cortex (PPC)**:
      - BA 7/40: Spatial attention allocation across tasks
      - Intraparietal sulcus: Dual-task coordination

    - **Basal Ganglia**:
      - Striatum: Procedural learning, automaticity
      - Dual-task training → striatal engagement (automatization)

    - **Cerebellum**:
      - Motor coordination, timing
      - Dual-task performance involving motor components

    **Dual-Task Interference**:

    1. **Dual-Task Cost**:
       - DT cost = (Single-task RT - Dual-task RT) / Single-task RT × 100%
       - Typical cost: 10-50% performance decrement

    2. **Task Prioritization**:
       - Fixed priority: Task A always prioritized (asymmetric cost)
       - Equal priority: Both tasks equally affected (symmetric cost)
       - Variable priority: Instructions to prioritize one task

    3. **Practice Effects**:
       - Extended practice (100+ hours) → ↓ dual-task cost
       - Automatization: Shift from controlled (PFC) to automatic (striatum)
       - Example: Expert typists (typing + talking = minimal interference)

    **Neurotransmitter Systems**:

    - **Dopamine**: Task switching, cognitive flexibility
      - dlPFC D1 receptors: Working memory for task sets
      - Striatal dopamine: Reinforcement learning, automaticity
      - Low dopamine (Parkinson's): Impaired task switching

    - **Norepinephrine**: Attentional resource allocation
      - LC-NE system: Flexible resource distribution
      - β-adrenergic receptors: Task prioritization

    - **Acetylcholine**: Attentional capacity
      - Basal forebrain → PFC/PPC
      - Cholinergic deficits → dual-task impairment (Alzheimer's)

    **Measurement**:

    1. **Psychological Refractory Period (PRP)**:
       - Two choice-RT tasks (T1, T2)
       - Vary SOA (50-1000ms)
       - Plot RT2 vs SOA (decreasing function)

    2. **Dual-Task Paradigm**:
       - Perform Task A alone, Task B alone, then A+B together
       - Calculate dual-task cost for each task

    3. **Task-Switching**:
       - AABBAABB pattern (task sequence)
       - Switch cost: RT(switch trial) - RT(repeat trial)

    **Genetic Factors**:

    - **COMT** (Val158Met): Dopamine degradation
      - Val: Better task switching (cognitive flexibility)
      - Met: Better sustained focus, worse switching

    - **DAT1** (dopamine transporter): 10R allele
      - ADHD association
      - Impaired divided attention, task switching

    - **MAOA** (monoamine oxidase A): Dopamine/NE degradation
      - Low activity: Higher dopamine, better multitasking

    **Individual Differences**:

    - **High divided attention**: Musicians (bimanual coordination), video gamers, air traffic controllers
    - **Low divided attention**: Older adults (PFC decline), ADHD, stroke patients
    - **Aging**: ↓ divided attention (↓ PFC function, ↓ dopamine)

    **Interventions**:

    - **Dual-Task Training**: Practice-specific improvement (~20-30% reduction in cost)
    - **Video Games**: Action games → ↑ multitasking, ↑ task switching
    - **Working Memory Training**: n-back training → ↑ dual-task performance
    - **Physical Exercise**: Aerobic exercise → ↑ PFC function, ↑ multitasking
    - **Pharmacological**: Methylphenidate (ADHD), modafinil (shift workers)

    **Limitations**:

    - Cannot truly "multitask" - rapid serial switching
    - Dual-task cost ALWAYS present (even with extensive practice)
    - Complex tasks (driving + texting) = dangerous (~4× crash risk)

    **Decay** (30 min): Divided attention depletes with sustained multitasking.
    Restored by breaks, single-task focus, automatization (practice).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.65},
    decay: :exponential,
    # 30 minutes (fast decay - multitasking depletion)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["divided_attention", "multitasking", "dual_task", "task_switching"],
    metadata: %{
      category: "selection",
      brain_regions: [
        "dlPFC_BA9_46_task_sets",
        "frontopolar_BA10_branching",
        "ACC_BA24_32_conflict_priority",
        "IFJ_task_switching_updating",
        "PPC_BA7_40_spatial_allocation",
        "IPS_dual_task_coordination",
        "striatum_automaticity",
        "cerebellum_motor_timing"
      ],
      neurotransmitters: [
        "dopamine_dlPFC_D1_task_sets_switching",
        "dopamine_striatal_automaticity",
        "norepinephrine_LC_resource_allocation",
        "acetylcholine_basal_forebrain_capacity"
      ],
      theories: [
        "central_bottleneck_pashler_1994",
        "multiple_resource_wickens_1984_2002",
        "threaded_cognition_salvucci_2008",
        "task_switching_monsell_2003"
      ],
      prp: "psychological_refractory_period_RT2_SOA",
      switch_cost: "RT_switch_minus_RT_repeat_50_200ms",
      mixing_cost: "RT_mixed_minus_RT_pure_100_300ms",
      dual_task_cost: "10_50_percent_performance_decrement",
      genetic: ["COMT_Val_switching_Met_focus", "DAT1_10R_ADHD", "MAOA_low_multitasking"],
      measurement: [
        "PRP_paradigm_RT2_vs_SOA",
        "dual_task_cost_percent",
        "switch_cost_ms",
        "mixing_cost_ms"
      ],
      interventions: [
        "dual_task_training_20_30_percent",
        "action_video_games_multitasking",
        "n_back_working_memory_training",
        "aerobic_exercise_PFC",
        "methylphenidate_ADHD"
      ],
      limitations: [
        "rapid_serial_switching_not_true_parallel",
        "dual_task_cost_always_present",
        "complex_tasks_dangerous_driving_texting_4x_crash"
      ]
    }
  )

  defresonance(:divided_attention,
    influences: [
      # Divided attention → multitasking performance (immediate)
      {:multitasking_performance, 0.7, delay: 0},
      # Divided attention → dual-task cost down (immediate)
      {:dual_task_cost, -0.6, delay: 0},
      # Divided attention → working memory (load)
      {:working_memory, -0.5, delay: 30},
      # Divided attention → cognitive load up
      {:cognitive_load, 0.7, delay: 0},
      # Divided attention → task switching ability
      {:task_switching, 0.6, delay: 30}
    ]
  )

  # ==========================================================================
  # CONTROL MODALITIES
  # ==========================================================================

  defmodality(:attentional_control,
    layer: :l7_attentional,
    name: "Attentional Control (Executive Control of Attention)",
    description: """
    Top-down voluntary control of attention, including conflict resolution and inhibition.
    Range: 0.0 (no control, stimulus-driven) to 1.0 (perfect executive control).

    **Posner's Executive Control Network** (Posner & Petersen, 1990; Fan et al., 2005):
    - **Definition**: Monitoring and resolving conflict among thoughts, feelings, and responses
    - **Attention Network Test (ANT)**: Executive control effect
      - Conflict effect: RT(incongruent) - RT(congruent)
      - Typically ~100-150ms
    - Developmental trajectory: Matures late (adolescence, prefrontal development)

    **Theoretical Foundations**:

    1. **Conflict Monitoring Theory** (Botvinick et al., 2001):
       - **ACC**: Detects response conflict (competing response tendencies)
       - High conflict → signal to dlPFC for increased cognitive control
       - Conflict adaptation: Trial n-1 conflict → ↓ trial n interference
       - Gratton effect: Sequential modulation of Stroop/flanker interference

    2. **Dual Mechanisms of Control** (Braver, 2012):
       - **Proactive control**: Sustained, anticipatory (goal maintenance)
         - High cognitive cost, resource-intensive
         - dlPFC sustained activity, dopamine D1 receptors
       - **Reactive control**: Transient, stimulus-driven (late correction)
         - Low cognitive cost, efficient
         - ACC/lateral PFC phasic activity
       - Aging: Shift from proactive → reactive control (PFC decline)

    3. **Inhibition of Return (IOR)** (Posner & Cohen, 1984):
       - Attention inhibited from returning to previously attended locations
       - Time course: Facilitation (0-300ms) → IOR (>300ms)
       - Adaptive: Encourages exploration of novel locations
       - Reduced IOR in Parkinson's disease (dopamine deficiency)

    **Neural Architecture** (MacDonald et al., 2000; Miller & Cohen, 2001):

    - **Anterior Cingulate Cortex (ACC)**: BA 24/32
      - **Dorsal ACC (dACC)**: Conflict detection, error monitoring
      - Error-related negativity (ERN): ERP 50-100ms after error
      - Feedback-related negativity (FRN): Response to negative feedback
      - ACC lesions: Impaired conflict detection, perseveration

    - **Dorsolateral Prefrontal Cortex (dlPFC)**: BA 9/46
      - Top-down control implementation
      - Rule representation, goal maintenance
      - Sends bias signals to posterior cortex (enhance task-relevant processing)
      - dlPFC TMS → disrupted cognitive control

    - **Inferior Frontal Cortex (IFC)**: BA 44/45/47
      - Response inhibition (stop-signal task)
      - Right IFC critical for stopping motor responses
      - Go/No-Go task: IFC activation on No-Go trials

    - **Pre-Supplementary Motor Area (pre-SMA)**: BA 6
      - Response selection, switching
      - Connectivity with ACC, striatum (action selection)

    - **Frontoparietal Control Network**:
      - dlPFC ↔ posterior parietal cortex (BA 7/40)
      - Flexible cognitive control, task switching

    **Neurotransmitter Systems**:

    - **Dopamine**: Primary control neurotransmitter
      - **dlPFC D1 receptors**: Proactive control, working memory maintenance
        - Inverted-U: Optimal at moderate dopamine
        - Low DA: Impaired sustained control (ADHD, Parkinson's)
        - High DA: Impaired flexible control (schizophrenia)
      - **Striatal dopamine**: Action selection, reinforcement learning
      - **COMT** (Val158Met): Val = low PFC DA, Met = high PFC DA

    - **Norepinephrine**: Conflict-driven control adjustments
      - LC activation after errors, conflict
      - Post-error slowing: Adaptive control adjustment
      - Pupil dilation: Index of LC-NE activity, cognitive effort

    - **Serotonin**: Behavioral inhibition, patience
      - Ventromedial PFC 5-HT: Impulse control
      - Low serotonin: Impulsivity, aggression
      - SSRIs: ↑ impulse control (OCD, ADHD comorbidity)

    **Measurement & Tasks**:

    1. **Stroop Task** (Stroop, 1935):
       - Classic conflict resolution task
       - Conflict effect: RT(incongruent) - RT(congruent)
       - ACC activation on incongruent trials

    2. **Flanker Task** (Eriksen & Eriksen, 1974):
       - Spatial conflict (<<><<)
       - Conflict adaptation: ↓ flanker effect after incongruent trial

    3. **Simon Task** (Simon & Rudell, 1967):
       - Spatial stimulus-response conflict
       - Left/right stimulus location conflicts with response side
       - Automatic spatial S-R mapping interference

    4. **Antisaccade Task**:
       - Look AWAY from visual target (inhibit prepotent saccade)
       - Error rate: 20-40% (healthy adults)
       - dlPFC lesions: ↑ error rate (inability to inhibit)

    5. **Stop-Signal Task** (Logan & Cowan, 1984):
       - Go/No-Go with occasional stop signal
       - Stop-signal reaction time (SSRT): ~200-250ms (inhibition speed)
       - Right IFC critical for successful stopping

    6. **Go/No-Go Task**:
       - Respond to frequent Go stimuli, withhold to rare No-Go (20%)
       - Commission errors: False alarms (impulsivity)
       - IFC activation on No-Go trials

    **Error Monitoring**:

    - **Error-Related Negativity (ERN)**: ERP component
      - Medial frontal negativity 50-100ms post-error
      - Generator: ACC (conflict detection, error detection)
      - Amplitude: Correlates with anxiety, OCD (hyperactive error monitoring)

    - **Post-Error Slowing (PES)**:
      - RT(post-error trial) > RT(post-correct trial)
      - Adaptive control adjustment (↑ caution after error)
      - Reduced PES in ADHD (impaired error monitoring)

    - **Error Awareness**:
      - ~50% of errors go unnoticed (implicit error detection)
      - Awareness: Requires additional processing beyond ERN
      - Insula activation: Interoceptive awareness of error

    **Genetic Factors**:

    - **DRD2** (dopamine D2 receptor): Taq1A polymorphism
      - A1 allele: ↓ striatal D2 receptors
      - Impaired reinforcement learning, impulse control

    - **COMT** (Val158Met): Dopamine degradation
      - Val: Better flexible/reactive control (low baseline PFC DA)
      - Met: Better sustained/proactive control (high baseline PFC DA)

    - **5-HTTLPR** (serotonin transporter): Short/long allele
      - Short: ↓ serotonin, ↑ anxiety, hyperactive ACC
      - Long: Better emotional regulation, impulse control

    - **MAOA** (monoamine oxidase A): Low activity variant
      - Higher dopamine/serotonin
      - Better cognitive control (under normal conditions)
      - Risk factor for aggression (under stress)

    **Individual Differences**:

    - **High control**: Meditation practitioners, expert gamers, low impulsivity
    - **Low control**: ADHD, substance use disorders, OCD (over-control), schizophrenia
    - **Aging**: ↓ proactive control, ↑ reactive control (dlPFC decline, dopamine ↓)

    **Clinical Relevance**:

    - **ADHD**: Impaired response inhibition, conflict resolution
      - ↓ ACC/dlPFC activation, ↓ dopamine
      - Methylphenidate: ↑ dopamine → ↑ control

    - **OCD**: Hyperactive error monitoring
      - ↑ ERN amplitude (excessive conflict detection)
      - ↑ ACC activity, serotonergic dysfunction

    - **Schizophrenia**: Impaired cognitive control
      - ↓ dlPFC activation (hypofrontality)
      - Dopamine dysregulation (↑ striatum, ↓ PFC)

    **Interventions**:

    - **Cognitive Training**: Stroop/flanker training → ↑ ACC/dlPFC activation
    - **Mindfulness Meditation**: 8-week MBSR → ↑ ACC thickness, ↓ Stroop interference
    - **Working Memory Training**: n-back → ↑ dlPFC, transfer to cognitive control
    - **Neurofeedback**: Real-time fMRI feedback (ACC/dlPFC) → ↑ control
    - **tDCS**: dlPFC anodal stimulation → ↑ cognitive control
    - **Pharmacological**: Methylphenidate (dopamine), atomoxetine (norepinephrine)

    **Decay** (40 min): Cognitive control depletes with sustained effortful tasks.
    Restored by breaks, glucose, motivation, rewarding feedback.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 40 minutes (moderate-fast decay - ego depletion)
    decay_params: %{half_life: 2400},
    unit: "normalized",
    tags: ["attentional_control", "executive_control", "conflict_resolution", "inhibition"],
    metadata: %{
      category: "control",
      brain_regions: [
        "ACC_BA24_32_dACC_conflict_detection_error",
        "dlPFC_BA9_46_top_down_implementation",
        "IFC_BA44_45_47_response_inhibition",
        "pre_SMA_BA6_response_selection_switching",
        "frontoparietal_control_network_dlPFC_PPC"
      ],
      neurotransmitters: [
        "dopamine_dlPFC_D1_proactive_control",
        "dopamine_striatal_action_selection",
        "norepinephrine_LC_conflict_post_error",
        "serotonin_vmPFC_5HT_impulse_control"
      ],
      theories: [
        "posner_executive_control_network_fan_2005",
        "conflict_monitoring_botvinick_2001_ACC",
        "dual_mechanisms_braver_2012_proactive_reactive",
        "inhibition_of_return_posner_cohen_1984"
      ],
      tasks: [
        "stroop_conflict_RT_incongruent_congruent",
        "flanker_eriksen_conflict_adaptation",
        "simon_spatial_S_R_conflict",
        "antisaccade_inhibit_prepotent_20_40_error",
        "stop_signal_SSRT_200_250ms",
        "go_no_go_commission_errors"
      ],
      error_monitoring: [
        "ERN_error_related_negativity_50_100ms_ACC",
        "post_error_slowing_adaptive_control",
        "FRN_feedback_related_negativity",
        "error_awareness_50_percent_unnoticed"
      ],
      genetic: [
        "DRD2_Taq1A_A1_impaired_impulse",
        "COMT_Val_flexible_Met_sustained",
        "5_HTTLPR_short_anxiety_hyperactive_ACC",
        "MAOA_low_activity_better_control"
      ],
      measurement: [
        "ANT_executive_control_effect_100_150ms",
        "stroop_flanker_simon_conflict_effect",
        "SSRT_stop_signal_reaction_time",
        "ERN_amplitude_microvolts",
        "post_error_slowing_ms"
      ],
      interventions: [
        "cognitive_training_stroop_flanker_ACC_dlPFC",
        "mindfulness_MBSR_8_weeks_ACC_thickness",
        "n_back_working_memory_dlPFC_transfer",
        "neurofeedback_real_time_fMRI_ACC_dlPFC",
        "tdcs_dlPFC_anodal_control",
        "methylphenidate_dopamine_atomoxetine_NE"
      ],
      clinical: [
        "ADHD_impaired_inhibition_conflict",
        "OCD_hyperactive_error_monitoring_ERN",
        "schizophrenia_hypofrontality_dopamine"
      ]
    }
  )

  defresonance(:attentional_control,
    influences: [
      # Control → conflict resolution (immediate)
      {:conflict_resolution, 0.8, delay: 0},
      # Control → response inhibition (immediate)
      {:response_inhibition, 0.7, delay: 0},
      # Control → impulsivity down
      {:impulsivity, -0.7, delay: 0},
      # Control → working memory (bidirectional)
      {:working_memory, 0.6, delay: 30},
      # Control → task performance
      {:task_performance, 0.6, delay: 60}
    ]
  )

  defmodality(:sustained_attention,
    layer: :l7_attentional,
    name: "Sustained Attention (Concentration)",
    description: """
    Ability to maintain focused attention on a single task over extended periods.
    Range: 0.0 (cannot sustain focus) to 1.0 (indefinite concentration).

    Note: Overlaps with vigilance but broader (not just detection, but all sustained focus).

    **Theoretical Foundations**:

    1. **Resource Depletion Model** (Warm et al., 2008):
       - Sustained attention consumes limited cognitive resources
       - Time-on-task → resource depletion → performance decline
       - Cerebral blood flow studies: ↑ right frontal metabolic demand

    2. **Mind-Wandering Framework** (Smallwood & Schooler, 2006):
       - Sustained attention failures = mind-wandering episodes
       - Task-unrelated thoughts (TUTs): ~30-50% of waking time
       - Default Mode Network (DMN) activation during mind-wandering
       - Anticorrelation: DMN activity ↔ task-positive networks

    3. **Ego Depletion** (Baumeister et al., 1998):
       - Self-control/attention = limited resource
       - Exerting control → temporary depletion → reduced subsequent control
       - Glucose hypothesis: ↓ blood glucose → ↓ sustained attention
       - Controversial: Replication failures, publication bias

    **Neural Architecture** (Rosenberg et al., 2016; Christoff et al., 2009):

    - **Right Frontal Cortex**: BA 6/8/9/10
      - Right hemisphere dominance for sustained attention
      - Right dlPFC: Sustained goal maintenance
      - Right IFG: Critical for sustained focus

    - **Anterior Cingulate Cortex (ACC)**: BA 24/32
      - Monitoring sustained performance
      - Detects lapses, mind-wandering

    - **Posterior Parietal Cortex**: BA 7/40
      - Sustained spatial attention
      - Intraparietal sulcus: Sustained visual focus

    - **Default Mode Network (DMN)**: Anticorrelated
      - Medial PFC, posterior cingulate cortex (PCC), angular gyrus
      - High DMN activity → low sustained attention (mind-wandering)
      - Suppression of DMN during focused tasks

    - **Thalamus**: Pulvinar, mediodorsal nucleus
      - Arousal maintenance, attentional gating

    - **Locus Coeruleus**: Noradrenergic arousal
      - Sustained LC phasic activity → sustained attention
      - LC fatigue → attentional lapses

    **Time-on-Task Effects**:

    - **Performance Curve**:
      - Initial learning (0-5 min): Performance ↑
      - Sustained performance (5-20 min): Plateau
      - Decline phase (>20-30 min): Performance ↓
      - Individual differences: Some maintain 60+ min

    - **Lapses**:
      - Attention lapses: Temporary disengagement (1-10s)
      - PVT lapses (RT > 500ms): Increase with time-on-task
      - Microsleeps: Brief sleep intrusions (<30s)

    - **Mind-Wandering**:
      - Frequency ↑ with time-on-task
      - Low-demand tasks → more mind-wandering
      - High-demand tasks → less frequent but more disruptive

    **Neurotransmitter Systems**:

    - **Norepinephrine**: Sustained arousal, alertness
      - LC-NE system: Maintains tonic arousal
      - Depletion with sustained effort
      - α2-agonists (guanfacine): ↑ sustained attention (ADHD)

    - **Dopamine**: Reward-based sustained motivation
      - Low dopamine: Rapid task disengagement (ADHD, Parkinson's)
      - Dopamine agonists: ↑ sustained focus

    - **Acetylcholine**: Cortical activation
      - Basal forebrain → cortex: Sustained arousal
      - Cholinergic depletion (Alzheimer's): Impaired sustained attention

    - **Histamine**: Wakefulness maintenance
      - Tuberomammillary nucleus → cortex
      - Antihistamines: ↓ sustained attention (sedation)

    **Measurement**:

    1. **Continuous Performance Test (CPT)**:
       - 10-20 minute sustained attention task
       - Omission errors: Missed targets (inattention)
       - RT variability: Attentional consistency

    2. **Psychomotor Vigilance Task (PVT)**:
       - 10-minute simple RT task
       - Lapses (RT > 500ms): Sustained attention failures

    3. **Sustained Attention to Response Task (SART)**:
       - Withhold response to rare target (3 = no-go)
       - Commission errors: Failures of sustained inhibition

    4. **Reading Comprehension**:
       - 30-60 minute sustained reading
       - Comprehension accuracy: Sustained focus index

    **Genetic Factors**:

    - **DAT1** (dopamine transporter): 10R allele
      - ADHD association
      - Impaired sustained attention

    - **DRD4** (dopamine D4 receptor): 7R allele
      - Novelty seeking, rapid task disengagement
      - Evolutionary advantage: Exploration

    - **COMT** (Val158Met): Dopamine degradation
      - Met: Better sustained attention (higher PFC dopamine)

    - **CHRNA4** (nicotinic receptor): Attentional variants
      - Nicotine: ↑ sustained attention via nAChR agonism

    **Individual Differences**:

    - **High sustained attention**: Meditation practitioners, chess players, expert readers
    - **Low sustained attention**: ADHD, sleep deprivation, chronic fatigue, depression
    - **Aging**: ↓ sustained attention (frontal lobe decline, dopamine ↓)

    **Interventions**:

    - **Breaks**: Pomodoro Technique (25 min work, 5 min break) → maintain performance
    - **Mindfulness Meditation**: 8-week MBSR → ↑ sustained attention, ↓ mind-wandering
    - **Physical Exercise**: Acute exercise → ↑ sustained attention (30-60 min post)
    - **Glucose**: ↑ blood glucose → ↑ sustained attention (controversial)
    - **Caffeine**: 100-200mg → ↑ sustained focus (adenosine antagonist)
    - **Modafinil**: 200mg → ↑ sustained wakefulness, attention (shift workers)
    - **Neurofeedback**: EEG-based training → ↑ sustained focus (ADHD)

    **Decay** (30 min): Sustained attention depletes with time-on-task, low motivation.
    Restored by breaks, task switching, rewards, novelty, physical movement.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 30 minutes (fast decay - time-on-task depletion)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["sustained_attention", "concentration", "focus", "mind_wandering"],
    metadata: %{
      category: "control",
      brain_regions: [
        "right_frontal_BA6_8_9_10_dominant",
        "right_dlPFC_goal_maintenance",
        "right_IFG_sustained_focus",
        "ACC_BA24_32_monitoring_lapses",
        "PPC_BA7_40_sustained_spatial",
        "DMN_anticorrelated_mind_wandering_mPFC_PCC",
        "thalamus_pulvinar_mediodorsal_arousal",
        "locus_coeruleus_sustained_phasic"
      ],
      neurotransmitters: [
        "norepinephrine_LC_sustained_arousal",
        "dopamine_reward_sustained_motivation",
        "acetylcholine_basal_forebrain_cortical",
        "histamine_TMN_wakefulness"
      ],
      theories: [
        "resource_depletion_warm_2008",
        "mind_wandering_smallwood_schooler_2006",
        "ego_depletion_baumeister_1998_controversial"
      ],
      time_on_task: [
        "initial_learning_0_5min_performance_up",
        "sustained_plateau_5_20min",
        "decline_phase_gt_20_30min",
        "lapses_increase_with_duration"
      ],
      mind_wandering: [
        "TUTs_30_50_percent_waking_time",
        "DMN_activation_task_unrelated_thought",
        "low_demand_more_mind_wandering",
        "high_demand_less_frequent_more_disruptive"
      ],
      genetic: [
        "DAT1_10R_ADHD_impaired",
        "DRD4_7R_novelty_disengagement",
        "COMT_Met_sustained_high_PFC_DA",
        "CHRNA4_nicotinic_variants"
      ],
      measurement: [
        "CPT_10_20min_omission_errors_RT_variability",
        "PVT_10min_lapses_gt_500ms",
        "SART_commission_errors_sustained_inhibition",
        "reading_comprehension_30_60min"
      ],
      interventions: [
        "breaks_pomodoro_25_5_maintain",
        "mindfulness_MBSR_8_weeks_mind_wandering",
        "acute_exercise_30_60min_post",
        "glucose_controversial_blood_sugar",
        "caffeine_100_200mg_adenosine",
        "modafinil_200mg_wakefulness",
        "neurofeedback_EEG_ADHD"
      ]
    }
  )

  defresonance(:sustained_attention,
    influences: [
      # Sustained attention → mind-wandering down (immediate)
      {:mind_wandering, -0.7, delay: 0},
      # Sustained attention → DMN activity down
      {:dmn_activity, -0.6, delay: 0},
      # Sustained attention → task performance
      {:task_performance, 0.7, delay: 0},
      # Sustained attention → vigilance
      {:vigilance, 0.6, delay: 30},
      # Sustained attention → cognitive load (effort)
      {:cognitive_load, 0.5, delay: 60}
    ]
  )

  # ==========================================================================
  # SWITCHING MODALITIES
  # ==========================================================================

  defmodality(:attentional_flexibility,
    layer: :l7_attentional,
    name: "Attentional Flexibility (Set-Shifting)",
    description: """
    Ability to rapidly shift attention between different tasks, mental sets, or stimuli.
    Range: 0.0 (complete rigidity, perseveration) to 1.0 (effortless flexible switching).

    **Theoretical Foundations**:

    1. **Task-Set Switching** (Monsell, 2003; Rogers & Monsell, 1995):
       - **Task set**: Configuration of mental processes for a task
       - **Switch cost**: RT(switch trial) - RT(repeat trial) = 50-200ms
       - **Mixing cost**: RT(mixed block) - RT(pure block) = 100-300ms
       - **Residual switch cost**: Persists even with long preparation (>1000ms)
       - **Asymmetric switch cost**: Stronger → weaker task easier than weak → strong

    2. **Task-Set Reconfiguration** (Rogers & Monsell, 1995):
       - Switching requires reconfiguring cognitive control
       - Two stages:
         - Endogenous reconfiguration: Proactive, intentional (can be prepared)
         - Exogenous triggering: Reactive, stimulus-driven (cannot be fully prepared)
       - Preparation reduces but doesn't eliminate switch cost

    3. **Task-Set Inertia** (Allport et al., 1994):
       - Previous task set lingers (persists) after switch
       - Proactive interference from previous task
       - Stronger tasks (dominant, practiced) → greater inertia

    4. **Wisconsin Card Sorting Test (WCST)** (Grant & Berg, 1948):
       - Classic measure of cognitive flexibility
       - Sort cards by color, shape, or number (rule changes without warning)
       - Perseverative errors: Inability to switch rules
       - Set-loss errors: Inability to maintain new rule

    **Neural Architecture** (Dove et al., 2000; Brass & von Cramon, 2004):

    - **Inferior Frontal Junction (IFJ)**: BA 6/8/44/45
      - Critical for task switching, updating task sets
      - Activation during switch trials
      - IFJ TMS → ↑ switch cost

    - **Dorsolateral Prefrontal Cortex (dlPFC)**: BA 9/46
      - Task-set representation, rule maintenance
      - Working memory for task rules
      - Preparation-related activity before switch

    - **Anterior Cingulate Cortex (ACC)**: BA 24/32
      - Switch-related conflict detection
      - Monitors need to switch (task-set conflict)

    - **Posterior Parietal Cortex (PPC)**: BA 7/40
      - Attentional shifting, reorienting
      - Switch-related activation (spatial tasks)

    - **Basal Ganglia**: Striatum (caudate, putamen)
      - Action selection, gating of task sets
      - Dopamine-dependent switching
      - Parkinson's disease: Impaired switching (dopamine depletion)

    - **Pre-Supplementary Motor Area (pre-SMA)**: BA 6
      - Response set switching
      - Connectivity with striatum (selection)

    **Switch Cost Components**:

    1. **Exogenous (stimulus-driven)**: Cannot be eliminated by preparation
       - ~50-100ms (irreducible minimum)
       - Automatic task-set retrieval triggered by stimulus

    2. **Endogenous (control-driven)**: Can be reduced by preparation
       - ~50-100ms (preparation-sensitive)
       - Intentional reconfiguration process

    3. **Total switch cost**: Exogenous + Endogenous = 100-200ms

    **Neurotransmitter Systems**:

    - **Dopamine**: Primary switching neurotransmitter
      - **Striatal dopamine**: Gating of task sets, action selection
      - **PFC dopamine**: Working memory for task rules, rule updating
      - **COMT** (Val158Met):
        - Val: Better switching (lower baseline PFC DA, better updating)
        - Met: Worse switching (higher baseline PFC DA, more stable)
      - Parkinson's disease: Impaired switching (dopamine depletion)
      - L-DOPA: Restores switching in PD

    - **Norepinephrine**: Switching-related arousal, surprise
      - LC bursts during unexpected switches
      - Pupil dilation: Noradrenergic switching response

    - **Glutamate**: Cortical-striatal switching circuits
      - PFC → striatum: Rule selection, gating
      - Glutamate dysfunction: Perseveration (schizophrenia)

    **Measurement & Tasks**:

    1. **Task-Switching Paradigm**:
       - AABBAABB design (predictable switching)
       - Cued switching: Cue indicates task on each trial
       - Calculate switch cost, mixing cost

    2. **Wisconsin Card Sorting Test (WCST)**:
       - 128 cards, sort by color/shape/number
       - Perseverative errors: Switching failures
       - Categories completed: Switching success

    3. **Trail Making Test (TMT)**:
       - **Part A**: Connect numbers 1-25 (baseline speed)
       - **Part B**: Alternate numbers-letters (1-A-2-B-3-C...)
       - TMT B-A: Switching cost (~30-60s difference)

    4. **Local-Global Task** (Navon, 1977):
       - Large letter made of small letters (H made of S's)
       - Switch between global (big H) and local (small S) levels
       - Global-to-local switch cost > local-to-global

    5. **Stroop Switching**:
       - Alternate color naming and word reading
       - Switch cost superimposed on Stroop interference

    **Genetic Factors**:

    - **COMT** (Val158Met): Dopamine degradation
      - Val: Better switching, worse stability (cognitive flexibility)
      - Met: Worse switching, better stability (cognitive stability)

    - **DAT1** (dopamine transporter): 10R allele
      - ADHD association
      - Impaired switching, perseveration

    - **DRD2** (dopamine D2 receptor): Taq1A
      - A1 allele: ↓ striatal D2 receptors
      - Impaired switching, rule learning

    **Individual Differences**:

    - **High flexibility**: Bilinguals (language switching), video gamers, young adults
    - **Low flexibility**: Aging (PFC decline), Parkinson's disease, ADHD, autism (rigidity)
    - **Aging**: ↓ switching ability (↓ PFC function, ↓ dopamine)

    **Clinical Relevance**:

    - **Parkinson's Disease**: Impaired switching (striatal dopamine depletion)
      - L-DOPA: Restores switching ability
      - Freezing of gait: Switching failure (motor)

    - **ADHD**: Switching deficits (overlap with perseveration)
      - Methylphenidate: ↑ dopamine → ↑ switching

    - **Autism Spectrum**: Cognitive rigidity, perseveration
      - WCST perseverative errors
      - Difficulty with transitions, change

    - **Schizophrenia**: Impaired switching (PFC dysfunction)
      - WCST impairment (perseveration)
      - Dopamine dysregulation

    **Interventions**:

    - **Cognitive Training**: Task-switching practice → ↑ switching speed (~20-30%)
    - **Bilingualism**: Lifelong language switching → ↑ cognitive flexibility
    - **Video Games**: Strategy/action games → ↑ switching ability
    - **Physical Exercise**: Aerobic exercise → ↑ PFC function, ↑ switching
    - **Pharmacological**: L-DOPA (Parkinson's), methylphenidate (ADHD)

    **Decay** (45 min): Switching flexibility depletes with repeated switching (switch fatigue).
    Restored by breaks, single-task periods, novelty, dopamine.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 45 minutes (moderate decay - switching fatigue)
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["attentional_flexibility", "set_shifting", "task_switching", "cognitive_flexibility"],
    metadata: %{
      category: "switching",
      brain_regions: [
        "IFJ_BA6_8_44_45_critical_switching_updating",
        "dlPFC_BA9_46_task_set_representation",
        "ACC_BA24_32_switch_conflict",
        "PPC_BA7_40_attentional_shifting",
        "striatum_caudate_putamen_action_selection",
        "pre_SMA_BA6_response_set_switching"
      ],
      neurotransmitters: [
        "dopamine_striatal_gating_task_sets",
        "dopamine_PFC_rule_updating",
        "norepinephrine_LC_switching_arousal_surprise",
        "glutamate_PFC_striatum_rule_selection"
      ],
      theories: [
        "task_set_switching_monsell_2003",
        "task_set_reconfiguration_rogers_monsell_1995",
        "task_set_inertia_allport_1994",
        "WCST_grant_berg_1948"
      ],
      switch_cost: "RT_switch_minus_RT_repeat_50_200ms",
      mixing_cost: "RT_mixed_minus_RT_pure_100_300ms",
      residual_switch_cost: "persists_gt_1000ms_preparation",
      switch_cost_components: [
        "exogenous_stimulus_driven_50_100ms_irreducible",
        "endogenous_control_driven_50_100ms_preparation_sensitive"
      ],
      genetic: [
        "COMT_Val_switching_Met_stability",
        "DAT1_10R_ADHD_perseveration",
        "DRD2_Taq1A_A1_impaired_switching"
      ],
      measurement: [
        "task_switching_AABBAABB_switch_cost",
        "WCST_perseverative_errors_categories",
        "TMT_trail_making_B_minus_A_30_60s",
        "local_global_navon_switch_cost",
        "stroop_switching_superimposed"
      ],
      interventions: [
        "cognitive_training_20_30_percent_improvement",
        "bilingualism_lifelong_language_switching",
        "video_games_strategy_action",
        "aerobic_exercise_PFC_function",
        "L_DOPA_parkinsons_methylphenidate_ADHD"
      ],
      clinical: [
        "parkinsons_impaired_striatal_dopamine",
        "ADHD_switching_deficits_perseveration",
        "autism_cognitive_rigidity_transitions",
        "schizophrenia_WCST_PFC_dysfunction"
      ]
    }
  )

  defresonance(:attentional_flexibility,
    influences: [
      # Flexibility → task switching performance (immediate)
      {:task_switching_performance, 0.8, delay: 0},
      # Flexibility → perseveration down
      {:perseveration, -0.7, delay: 0},
      # Flexibility → cognitive rigidity down
      {:cognitive_rigidity, -0.7, delay: 0},
      # Flexibility → divided attention (multitasking)
      {:divided_attention, 0.6, delay: 30},
      # Flexibility → working memory (bidirectional)
      {:working_memory, 0.5, delay: 30}
    ]
  )

  defmodality(:attentional_blink,
    layer: :l7_attentional,
    name: "Attentional Blink (Temporal Attention Limitation)",
    description: """
    Temporal limitation in detecting a second target following a first target.
    Range: 0.0 (complete blink, T2 never detected) to 1.0 (no blink, perfect T2 detection).

    **Attentional Blink Paradigm** (Raymond et al., 1992; Chun & Potter, 1995):

    - **Rapid Serial Visual Presentation (RSVP)**:
      - Stream of items (letters, digits, words) presented rapidly (10-20 Hz)
      - 100ms per item (10 items/second) typical
      - Two targets (T1, T2) embedded in distractor stream

    - **Attentional Blink Effect**:
      - **T1**: First target (e.g., white letter in stream of black letters)
      - **T2**: Second target (e.g., X in stream of letters)
      - **Lag**: Temporal separation between T1 and T2 (positions, ~100ms/item)
      - **Blink**: Impaired T2 detection at lag 2-5 (~200-500ms post-T1)
      - **Sparing**: Good T2 detection at lag 1 (~100ms) - "lag-1 sparing"

    - **Typical Pattern**:
      - Lag 1 (~100ms): ~80-90% T2 accuracy (sparing)
      - Lag 2-3 (~200-300ms): ~40-60% T2 accuracy (blink minimum)
      - Lag 5+ (~500ms+): Recovery, ~80-90% T2 accuracy

    **Theoretical Explanations**:

    1. **Two-Stage Model** (Chun & Potter, 1995):
       - **Stage 1**: Rapid, parallel detection of all items (100-150ms)
         - Detects potential targets based on features
       - **Stage 2**: Slow, serial consolidation into working memory (200-500ms)
         - Limited capacity bottleneck
         - T1 consolidation interferes with T2 consolidation

    2. **Temporary Loss of Control** (Di Lollo et al., 2005):
       - Attentional control system disrupted by T1 processing
       - T1 → distractor following T1 → interference with control filter
       - Control filter: Suppresses distractors, enhances targets
       - Disruption lasts ~500ms

    3. **Attentional Dwell Time** (Duncan et al., 1994):
       - Attention "dwells" on T1 for ~500ms
       - During dwell, cannot engage with T2
       - Dwell time = time needed to fully process T1

    4. **Bottleneck Model** (Jolicœur & Dell'Acqua, 1998):
       - Central processing bottleneck (response selection)
       - T1 response selection blocks T2 processing
       - Similar to Psychological Refractory Period (PRP)

    **Neural Mechanisms** (Kranczioch et al., 2007; Marois et al., 2004):

    - **Lateral Prefrontal Cortex**: BA 9/46
      - Working memory consolidation bottleneck
      - ↑ activation during blink period (T1 consolidation)
      - Reduced PFC capacity → larger blink

    - **Posterior Parietal Cortex**: BA 7/40
      - Attentional engagement, target selection
      - P3 ERP component: Reflects T2 consolidation
      - Reduced P3 during blink (impaired consolidation)

    - **Anterior Cingulate Cortex (ACC)**: BA 24/32
      - Monitoring, conflict detection
      - Error-related activity when T2 missed

    - **Temporal-Parietal Junction (TPJ)**: BA 39/40
      - Reorienting attention from T1 to T2
      - Impaired reorienting during blink

    **ERP Components**:

    - **N2pc** (N2-posterior-contralateral): 200-300ms
      - Target selection in visual cortex
      - Reduced N2pc for T2 during blink (selection failure)

    - **P3** (P300): 300-600ms
      - Working memory consolidation, conscious access
      - Reduced/absent P3 for T2 during blink (consolidation failure)
      - P3 amplitude correlates with T2 accuracy

    **Modulating Factors**:

    1. **T1 Difficulty**:
       - Easy T1 → smaller blink (faster consolidation)
       - Difficult T1 → larger blink (slower consolidation, longer dwell)

    2. **T1-T2 Similarity**:
       - Similar targets → smaller blink (shared processing)
       - Dissimilar targets → larger blink (task-set switch)

    3. **Emotional Stimuli**:
       - Emotional T2 (arousing words, faces) → reduced blink
       - Emotional arousal overcomes bottleneck (amygdala → PFC)

    4. **Practice**:
       - Extended practice → ↓ blink magnitude (~20-30% reduction)
       - Automatization of T1 processing → faster release of resources

    5. **Individual Differences**:
      - Video game players: Smaller blink (faster processing)
      - Meditation practitioners: Smaller blink (↓ T1 dwell time)
      - Older adults: Larger blink (slower processing, ↓ PFC capacity)

    **Neurotransmitter Systems**:

    - **Dopamine**: Attentional resource allocation
      - Higher dopamine → smaller blink (faster T1 processing)
      - Parkinson's disease: Larger blink (dopamine depletion)

    - **Norepinephrine**: Arousal, target detection
      - LC phasic bursts: Enhance target consolidation
      - Emotional stimuli → LC activation → reduced blink

    - **Acetylcholine**: Attentional capacity
      - Cholinergic enhancement → smaller blink (↑ capacity)

    **Measurement**:

    1. **Classic RSVP Paradigm**:
       - T1 accuracy (baseline): Should be >80% (else discard trial)
       - T2 | T1 correct accuracy: Conditional T2 accuracy given T1 detected
       - Blink magnitude: T2(lag 8) - T2(lag 3) = depth of blink

    2. **Lag-1 Sparing**:
       - T2(lag 1) accuracy: Often ~80-90% (spared from blink)
       - Mechanism: T1 and T2 processed together (temporal integration)

    **Interventions to Reduce Blink**:

    - **Action Video Games**: 10-20 hours → ↓ blink magnitude (~25%)
    - **Meditation Training**: 3-month intensive retreat → ↓ blink (↓ T1 dwell)
    - **Dual-Task Training**: Practice RSVP → ↓ blink (~20-30% reduction)
    - **Caffeine**: 200mg → ↓ blink (↑ arousal, ↑ processing speed)
    - **Music**: Arousing music during task → ↓ blink (↑ arousal)

    **Clinical Relevance**:

    - **ADHD**: Larger attentional blink (impaired target processing)
    - **Autism**: Atypical blink (sometimes larger, sometimes absent)
    - **Schizophrenia**: Larger blink (PFC dysfunction, working memory deficit)
    - **Aging**: Larger blink (slower processing, ↓ PFC capacity)
    - **Depression**: Emotional blink modulation (attentional bias to negative)

    **Lag-1 Sparing Mechanism**:

    - T1 and T2 presented <100ms apart → processed as single event
    - Temporal integration window: ~100ms
    - Both targets consolidated together (no blink)
    - Exception to blink (U-shaped recovery curve)

    **Decay** (60 min): Attentional blink magnitude increases with fatigue, time-on-task.
    Restored by breaks, arousal, practice (automatization).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 60 minutes (slow decay - relatively stable temporal attention)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["attentional_blink", "temporal_attention", "RSVP", "T1_T2"],
    metadata: %{
      category: "switching",
      brain_regions: [
        "lateral_PFC_BA9_46_WM_consolidation_bottleneck",
        "PPC_BA7_40_attentional_engagement_P3",
        "ACC_BA24_32_monitoring_error",
        "TPJ_BA39_40_reorienting_T1_T2",
        "visual_cortex_target_selection_N2pc"
      ],
      neurotransmitters: [
        "dopamine_resource_allocation_faster_T1",
        "norepinephrine_LC_phasic_target_consolidation",
        "acetylcholine_attentional_capacity"
      ],
      theories: [
        "two_stage_model_chun_potter_1995_stage1_detection_stage2_consolidation",
        "temporary_loss_of_control_di_lollo_2005",
        "attentional_dwell_time_duncan_1994_500ms",
        "bottleneck_model_jolicoeur_1998_response_selection"
      ],
      rsvp: "rapid_serial_visual_presentation_10_20_Hz_100ms_per_item",
      blink_pattern: [
        "lag_1_sparing_80_90_percent_T2_accuracy",
        "lag_2_3_blink_minimum_40_60_percent",
        "lag_5_plus_recovery_80_90_percent"
      ],
      erp_components: [
        "N2pc_200_300ms_target_selection_reduced_during_blink",
        "P3_P300_300_600ms_consolidation_absent_during_blink"
      ],
      modulating_factors: [
        "T1_difficulty_easy_smaller_blink",
        "T1_T2_similarity_similar_smaller_blink",
        "emotional_T2_reduced_blink_amygdala_PFC",
        "practice_20_30_percent_reduction",
        "video_gamers_meditation_smaller_blink"
      ],
      measurement: [
        "T1_accuracy_baseline_gt_80_percent",
        "T2_given_T1_correct_conditional_accuracy",
        "blink_magnitude_T2_lag8_minus_T2_lag3",
        "lag_1_sparing_temporal_integration_100ms"
      ],
      interventions: [
        "action_video_games_10_20_hours_25_percent",
        "meditation_3_month_retreat_reduced_T1_dwell",
        "dual_task_training_RSVP_20_30_percent",
        "caffeine_200mg_arousal_processing_speed",
        "arousing_music_during_task"
      ],
      clinical: [
        "ADHD_larger_blink_impaired_target",
        "autism_atypical_blink_variable",
        "schizophrenia_larger_blink_PFC_WM",
        "aging_larger_blink_slower_PFC",
        "depression_emotional_blink_negative_bias"
      ]
    }
  )

  defresonance(:attentional_blink,
    influences: [
      # Blink → T2 detection accuracy (immediate, inverse)
      {:t2_detection_accuracy, 0.7, delay: 0},
      # Blink → temporal attention resolution
      {:temporal_attention_resolution, 0.6, delay: 0},
      # Blink → working memory consolidation (bottleneck)
      {:working_memory_consolidation, 0.5, delay: 30},
      # Blink → processing speed (bidirectional)
      {:processing_speed, 0.5, delay: 60},
      # Blink → arousal (emotional stimuli reduce blink)
      {:arousal, -0.4, delay: 0}
    ]
  )
end
