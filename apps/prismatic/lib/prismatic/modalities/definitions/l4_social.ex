defmodule Prismatic.Modalities.Definitions.L4Social do
  @moduledoc """
  Layer 4: Social Modalities (12 modalities)

  Interpersonal states, social cognition, and relationship dynamics that govern
  agent-to-agent and agent-to-society interactions. These modalities represent
  measurable social states grounded in social neuroscience, attachment theory,
  and interpersonal psychology.

  ## Theoretical Foundations

  - **Social Brain Hypothesis** (Dunbar, 1998) - Brain size correlates with social group size
  - **Theory of Mind** (Premack & Woodruff, 1978) - Understanding others' mental states
  - **Mirror Neuron System** (Rizzolatti & Craighero, 2004) - Neural basis of empathy
  - **Attachment Theory** (Bowlby, 1969; Ainsworth, 1978) - Secure, anxious, avoidant patterns
  - **Social Penetration Theory** (Altman & Taylor, 1973) - Intimacy development stages
  - **Politeness Theory** (Brown & Levinson, 1987) - Face-saving in communication

  ## Categories

  - **Empathy & Resonance**: empathy_resonance, emotional_contagion, compassion
  - **Trust & Safety**: trust_level, psychological_safety, social_threat_perception
  - **Connection & Distance**: social_connection_strength, interpersonal_distance, social_presence
  - **Communication Quality**: communication_clarity, active_listening_engagement, turn_taking_smoothness

  ## Typical Decay

  Social modalities use exponential decay with half-lives ranging from 5 minutes
  (turn-taking smoothness) to 4 hours (trust level). Trust decays slowly (reflecting
  real relationship dynamics), while transient states like turn-taking decay rapidly.

  ## Resonance Patterns

  Social modalities bidirectionally influence:
  - L2 Affective (joy, anxiety, contentment, trust)
  - L3 Cognitive (attention, theory of mind, social cognition)
  - L5 Meta-cognitive (self-awareness, perspective-taking)
  - Other L4 Social (cascading social effects)

  ## Clinical & Research Relevance

  - **Autism Spectrum Disorder** - Empathy, theory of mind deficits
  - **Social Anxiety Disorder** - Social threat perception, interpersonal distance
  - **Borderline Personality Disorder** - Trust instability, emotional contagion
  - **Schizophrenia** - Social cognition impairments, theory of mind deficits
  - **Depression** - Social withdrawal, reduced social connection
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # EMPATHY & RESONANCE MODALITIES
  # ==========================================================================

  defmodality(:empathy_resonance,
    layer: :l4_social,
    name: "Empathy Resonance",
    description: """
    Degree of empathic attunement to another agent's emotional state.
    Range: 0.0 (no empathy/alexithymia) to 1.0 (complete emotional resonance).

    **Neural Basis**: Mirror neuron system (inferior frontal gyrus, inferior parietal lobule),
    anterior insula (interoceptive awareness), anterior cingulate cortex (affective empathy).

    **Components**:
    - **Cognitive empathy** - Understanding others' thoughts (theory of mind)
    - **Affective empathy** - Feeling others' emotions (emotional contagion)
    - **Compassionate empathy** - Motivated to help (prosocial behavior)

    **Individual Differences**: Empathy Quotient (EQ) ranges 0-80, mean ~42.
    Reduced in ASD (mean ~20), antisocial personality disorder, psychopathy.

    **Decay** (30 min): Empathic resonance fades after interaction ends.
    Maintained by ongoing social cues (facial expressions, vocal prosody).

    **Measurement**: Interpersonal Reactivity Index (IRI), Empathy Quotient (EQ),
    fMRI activation in mirror neuron system during emotion observation.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["empathy", "mirror_neurons", "social_cognition"],
    metadata: %{
      category: "empathy_resonance",
      brain_regions: ["mirror_neuron_system", "anterior_insula", "acc"],
      components: ["cognitive", "affective", "compassionate"],
      clinical_relevance: ["asd", "psychopathy", "borderline_pd"],
      measurement: ["iri", "eq", "fmri_mirror_system"]
    }
  )

  defresonance(:empathy_resonance,
    influences: [
      # Empathy → contagion (immediate)
      {:emotional_contagion, 0.7, delay: 0},
      # Empathy → compassion (30s)
      {:compassion, 0.6, delay: 30},
      # Empathy → trust (1 min)
      {:trust_level, 0.4, delay: 60},
      # Empathy → connection
      {:social_connection_strength, 0.5, delay: 30},
      # Empathy → perspective (L5)
      {:perspective_taking, 0.6, delay: 0}
    ]
  )

  defmodality(:emotional_contagion,
    layer: :l4_social,
    name: "Emotional Contagion",
    description: """
    Automatic mimicry and synchronization of emotions with others.
    Range: 0.0 (no contagion/emotional detachment) to 1.0 (complete synchronization).

    **Mechanism**: Primitive emotional sharing via automatic facial mimicry,
    vocal prosody matching, and postural synchronization. Precursor to empathy.

    **Neural Basis**: Mirror neuron system, limbic resonance circuits,
    subcortical pathways (amygdala-amygdala coupling between individuals).

    **Speed**: Very fast (milliseconds) - occurs before conscious awareness.
    Measured via facial EMG (corrugator supercilii, zygomaticus major).

    **Individual Differences**: Higher in borderline PD (emotion dysregulation),
    lower in alexithymia, autism, schizophrenia.

    **Decay** (15 min): Automatic mimicry stops shortly after exposure.
    Faster decay than cognitive empathy (more reflexive, less controlled).

    **Hatfield's Emotional Contagion Scale**: Self-report measure (15 items).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 15 minutes (faster than empathy)
    decay_params: %{half_life: 900},
    unit: "normalized",
    tags: ["emotional_contagion", "mimicry", "limbic_resonance"],
    metadata: %{
      category: "empathy_resonance",
      speed: "milliseconds",
      mechanism: "automatic_mimicry",
      measurement: ["facial_emg", "emotional_contagion_scale"],
      clinical_relevance: ["borderline_pd", "alexithymia", "asd"]
    }
  )

  defresonance(:emotional_contagion,
    influences: [
      # Contagion → match emotion (immediate)
      {:joy, 0.5, delay: 0},
      # Contagion → match anxiety
      {:anxiety, 0.5, delay: 0},
      # Contagion → empathy (30s)
      {:empathy_resonance, 0.4, delay: 30},
      # Contagion → connection
      {:social_connection_strength, 0.3, delay: 60}
    ]
  )

  defmodality(:compassion,
    layer: :l4_social,
    name: "Compassion",
    description: """
    Concern for another's suffering coupled with motivation to alleviate it.
    Range: 0.0 (indifference/callousness) to 1.0 (profound compassionate concern).

    **Components** (Gilbert, 2009):
    - **Recognition of suffering** - Awareness of distress
    - **Emotional resonance** - Feeling moved by suffering
    - **Motivation to help** - Desire to alleviate distress

    **Neural Basis**: Different from empathy! Activates:
    - Ventral striatum (reward processing) - helping is rewarding
    - Medial orbitofrontal cortex (value computation)
    - Ventromedial prefrontal cortex (prosocial motivation)

    **Compassion vs Empathy**: Empathy can lead to empathic distress (burnout).
    Compassion is resilient - associated with positive affect and approach motivation.

    **Training**: Compassion meditation (metta, loving-kindness) increases compassion
    and alters brain structure (insula, TPJ thickness).

    **Decay** (45 min): Longer than empathy - compassion persists after interaction.
    Reflects motivational component (not just emotional resonance).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 45 minutes (longer than empathy)
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["compassion", "prosocial", "altruism"],
    metadata: %{
      category: "empathy_resonance",
      brain_regions: ["ventral_striatum", "vmPFC", "mOFC"],
      components: ["recognition", "resonance", "motivation"],
      training: "compassion_meditation",
      measurement: ["compassion_scale", "fmri_reward_circuits"]
    }
  )

  defresonance(:compassion,
    influences: [
      # Compassion ← empathy
      {:empathy_resonance, 0.5, delay: 0},
      # Compassion → helping (L6)
      {:prosocial_motivation, 0.7, delay: 30},
      # Compassion → positive affect
      {:joy, 0.3, delay: 60},
      # Compassion → stress reduction
      {:stress, -0.4, delay: 0}
    ]
  )

  # ==========================================================================
  # TRUST & SAFETY MODALITIES
  # ==========================================================================

  defmodality(:trust_level,
    layer: :l4_social,
    name: "Trust Level",
    description: """
    Degree of confidence in another agent's reliability, integrity, and benevolence.
    Range: 0.0 (complete distrust/paranoia) to 1.0 (unconditional trust/naivety).

    **Components** (Mayer et al., 1995):
    - **Ability** - Competence and expertise
    - **Benevolence** - Caring and goodwill
    - **Integrity** - Consistency between words and actions

    **Neural Basis**: Oxytocin system (facilitates trust), caudate nucleus (trust decisions),
    dorsolateral prefrontal cortex (trust evaluation), amygdala (threat detection).

    **Development**: Trust builds slowly (repeated positive interactions),
    breaks quickly (single betrayal can shatter trust - "asymmetry of trust").

    **Trust Game** (Berg et al., 1995): Economic measure of trust.
    Investors send money → trustees return portion → measures trust & reciprocity.

    **Slow Decay** (4 hours): Trust persists long after interaction.
    Reflects relationship history, not just current state. Most stable social modality.

    **Individual Differences**: Lower in paranoid personality, avoidant attachment,
    post-traumatic stress disorder. Higher in secure attachment, agreeableness (Big Five).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 4 hours (very slow - trust is stable)
    decay_params: %{half_life: 14_400},
    unit: "normalized",
    tags: ["trust", "relationship", "oxytocin"],
    metadata: %{
      category: "trust_safety",
      components: ["ability", "benevolence", "integrity"],
      brain_regions: ["caudate", "dlPFC", "amygdala"],
      neurotransmitters: ["oxytocin"],
      asymmetry: "builds_slow_breaks_fast",
      measurement: ["trust_game", "trust_scale"],
      clinical_relevance: ["paranoia", "ptsd", "avoidant_attachment"]
    }
  )

  defresonance(:trust_level,
    influences: [
      # Trust → safety (1 min)
      {:psychological_safety, 0.8, delay: 60},
      # Trust → connection
      {:social_connection_strength, 0.6, delay: 0},
      # Trust → anxiety down
      {:anxiety, -0.5, delay: 0},
      # Trust → openness
      {:openness_to_communication, 0.5, delay: 30},
      # Trust → collaboration
      {:collaboration_quality, 0.7, delay: 60}
    ]
  )

  defmodality(:psychological_safety,
    layer: :l4_social,
    name: "Psychological Safety",
    description: """
    Belief that the social environment is safe for interpersonal risk-taking.
    Range: 0.0 (threat/danger) to 1.0 (complete safety).

    **Definition** (Edmondson, 1999): "A shared belief that the team is safe for
    interpersonal risk taking... a sense of confidence that the team will not
    embarrass, reject, or punish someone for speaking up."

    **Key Behaviors Enabled**:
    - Speaking up with ideas, questions, concerns
    - Admitting mistakes without fear
    - Asking for help
    - Challenging status quo

    **Team Psychological Safety Scale** (Edmondson, 1999): 7-item measure.
    Strong predictor of team learning, innovation, performance (Google's Project Aristotle).

    **Neural Basis**: Threat detection systems (amygdala) downregulated,
    ventral striatum (reward) activated, prefrontal cortex (exploration) engaged.

    **Decay** (90 min): Moderate persistence - safety belief maintained between interactions
    but degrades without ongoing positive signals.

    **Organizational Impact**: High psychological safety → 2× innovation,
    50% faster learning, 27% reduction in errors (healthcare study).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 90 minutes
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["psychological_safety", "team_dynamics", "learning"],
    metadata: %{
      category: "trust_safety",
      behaviors_enabled: ["speaking_up", "admitting_mistakes", "asking_help", "challenging"],
      measurement: ["edmondson_scale", "google_project_aristotle"],
      organizational_impact: "2x_innovation_50pct_faster_learning",
      brain_regions: ["amygdala_downregulated", "ventral_striatum", "pfc"]
    }
  )

  defresonance(:psychological_safety,
    influences: [
      # Safety ← trust
      {:trust_level, 0.6, delay: 0},
      # Safety → anxiety down
      {:anxiety, -0.7, delay: 0},
      # Safety → learning (L3)
      {:openness_to_learning, 0.6, delay: 60},
      # Safety → creativity (L3)
      {:creative_thinking, 0.5, delay: 120},
      # Safety → threat down
      {:social_threat_perception, -0.8, delay: 0}
    ]
  )

  defmodality(:social_threat_perception,
    layer: :l4_social,
    name: "Social Threat Perception",
    description: """
    Perceived threat from social environment (rejection, exclusion, judgment).
    Range: 0.0 (no threat/safety) to 1.0 (severe social threat/paranoia).

    **SCARF Model** (Rock, 2008) - Five social threats:
    - **Status** - Threat to relative importance
    - **Certainty** - Threat to predictability
    - **Autonomy** - Threat to control
    - **Relatedness** - Threat to connection
    - **Fairness** - Threat to justice

    **Neural Response**: Social pain (rejection, exclusion) activates dorsal anterior
    cingulate cortex (dACC) and anterior insula - same regions as physical pain!
    (Eisenberger et al., 2003, "Why rejection hurts")

    **Evolutionary Basis**: Social exclusion was death sentence in ancestral environment
    (humans are obligate social species). Social threat detection is hypersensitive.

    **Individual Differences**: Heightened in social anxiety disorder, avoidant PD,
    paranoid PD, rejection sensitivity.

    **Fast Decay** (20 min): Threat perception decays quickly once threat signals removed.
    But repeated threats → chronic hypervigilance (sustained high baseline).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 20 minutes (moderately fast)
    decay_params: %{half_life: 1200},
    unit: "normalized",
    tags: ["social_threat", "rejection", "scarf_model"],
    metadata: %{
      category: "trust_safety",
      scarf_domains: ["status", "certainty", "autonomy", "relatedness", "fairness"],
      brain_regions: ["dACC", "anterior_insula"],
      neural_overlap: "social_pain_physical_pain",
      clinical_relevance: ["social_anxiety", "avoidant_pd", "paranoia"],
      evolutionary_basis: "social_exclusion_death"
    }
  )

  defresonance(:social_threat_perception,
    influences: [
      # Threat → anxiety (immediate)
      {:anxiety, 0.8, delay: 0},
      # Threat → safety down
      {:psychological_safety, -0.8, delay: 0},
      # Threat → trust down (1 min)
      {:trust_level, -0.6, delay: 60},
      # Threat → cortisol (5 min)
      {:cortisol_level, 0.5, delay: 300},
      # Threat → withdrawal (2 min)
      {:social_withdrawal, 0.7, delay: 120}
    ]
  )

  # ==========================================================================
  # CONNECTION & DISTANCE MODALITIES
  # ==========================================================================

  defmodality(:social_connection_strength,
    layer: :l4_social,
    name: "Social Connection Strength",
    description: """
    Degree of perceived closeness, intimacy, and bond with another agent.
    Range: 0.0 (strangers/disconnected) to 1.0 (deep intimacy/bonding).

    **Development Stages** (Social Penetration Theory, Altman & Taylor, 1973):
    1. **Orientation** (0.0-0.2) - Small talk, superficial exchange
    2. **Exploratory affective** (0.2-0.5) - Casual friendship, some personal disclosure
    3. **Affective** (0.5-0.8) - Close friendship, emotional disclosure
    4. **Stable** (0.8-1.0) - Committed relationship, deep interdependence

    **Neural Basis**: Oxytocin release (social bonding hormone), ventral striatum
    (reward for social connection), medial prefrontal cortex (self-other representation).

    **Dunbar's Number**: Humans maintain ~5 close bonds, ~15 good friends,
    ~50 friends, ~150 meaningful relationships (cognitive limit).

    **Measurement**: Inclusion of Other in Self (IOS) Scale (Aron et al., 1992) -
    Overlapping circles representing self-other closeness.

    **Decay** (6 hours): Connection persists long after interaction.
    But requires maintenance - relationships decay without interaction over weeks/months.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.3},
    decay: :exponential,
    # 6 hours (very slow - bonds persist)
    decay_params: %{half_life: 21_600},
    unit: "normalized",
    tags: ["connection", "intimacy", "bonding", "oxytocin"],
    metadata: %{
      category: "connection_distance",
      stages: ["orientation", "exploratory", "affective", "stable"],
      brain_regions: ["ventral_striatum", "mPFC"],
      neurotransmitters: ["oxytocin"],
      dunbar_number: 150,
      measurement: ["ios_scale", "relationship_closeness_inventory"]
    }
  )

  defresonance(:social_connection_strength,
    influences: [
      # Connection → trust
      {:trust_level, 0.6, delay: 0},
      # Connection → empathy
      {:empathy_resonance, 0.5, delay: 30},
      # Connection → loneliness down
      {:loneliness, -0.8, delay: 60},
      # Connection → contentment (2 min)
      {:contentment, 0.5, delay: 120},
      # Connection → support
      {:social_support_perceived, 0.7, delay: 0}
    ]
  )

  defmodality(:interpersonal_distance,
    layer: :l4_social,
    name: "Interpersonal Distance",
    description: """
    Preferred physical and psychological distance from others.
    Range: 0.0 (intimate/merged) to 1.0 (distant/detached).

    **Proxemics** (Hall, 1966) - Four distance zones:
    - **Intimate** (0.0-0.25): 0-18 inches - Close relationships only
    - **Personal** (0.25-0.5): 1.5-4 feet - Friends, casual conversation
    - **Social** (0.5-0.75): 4-12 feet - Acquaintances, formal interaction
    - **Public** (0.75-1.0): 12+ feet - Public speaking, strangers

    **Neural Basis**: Peripersonal space neurons (intraparietal sulcus, premotor cortex)
    encode "body buffer zone". Amygdala activation when zone violated.

    **Individual Differences**: Smaller personal space in collectivist cultures (Asia, Latin America),
    larger in individualist cultures (US, Northern Europe). Enlarged in social anxiety,
    autism, schizophrenia.

    **Violation Effects**: Unwanted closeness → discomfort, anxiety, arousal (SCR increase).

    **Decay** (30 min): Preferred distance adjusts based on relationship quality.
    Becomes closer (distance decreases) as trust and connection increase.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.5},
    decay: :exponential,
    # 30 minutes
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["proxemics", "personal_space", "boundaries"],
    metadata: %{
      category: "connection_distance",
      zones: ["intimate", "personal", "social", "public"],
      brain_regions: ["intraparietal_sulcus", "premotor_cortex", "amygdala"],
      cultural_variation: true,
      violation_effects: "discomfort_anxiety_arousal",
      clinical_relevance: ["social_anxiety", "asd", "schizophrenia"]
    }
  )

  defresonance(:interpersonal_distance,
    influences: [
      # Distance → connection down
      {:social_connection_strength, -0.6, delay: 0},
      # Distance → trust down
      {:trust_level, -0.5, delay: 0},
      # Distance → anxiety (when violated)
      {:anxiety, 0.4, delay: 0},
      # Distance → intimacy down
      {:intimacy_comfort, -0.5, delay: 0}
    ]
  )

  defmodality(:social_presence,
    layer: :l4_social,
    name: "Social Presence",
    description: """
    Subjective sense of "being there" with another person in mediated communication.
    Range: 0.0 (absent/disconnected) to 1.0 (co-present/face-to-face equivalent).

    **Definition** (Short et al., 1976): Degree of salience of the other person
    in a mediated interaction and consequent salience of interpersonal relationships.

    **Factors Influencing Presence**:
    - **Richness** - Video > audio > text (bandwidth, cues)
    - **Synchronicity** - Real-time > asynchronous
    - **Interactivity** - Bidirectional > one-way
    - **Personalization** - Tailored > generic

    **Neural Correlates**: Similar to in-person interaction when high presence:
    - Theory of mind network activation
    - Gaze-following and joint attention
    - Emotional contagion and mimicry

    **Virtual Presence**: VR > video conferencing > phone > email (Social Presence Theory).
    Zoom fatigue due to high cognitive load maintaining social presence without full cues.

    **Decay** (10 min): Social presence fades quickly after mediated interaction ends.
    Requires ongoing communication signals to maintain.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.4},
    decay: :exponential,
    # 10 minutes (fast - requires ongoing signals)
    decay_params: %{half_life: 600},
    unit: "normalized",
    tags: ["social_presence", "mediated_communication", "virtuality"],
    metadata: %{
      category: "connection_distance",
      factors: ["richness", "synchronicity", "interactivity", "personalization"],
      media_richness: "video > audio > text",
      phenomenon: "zoom_fatigue",
      measurement: ["social_presence_scale", "networked_minds_questionnaire"]
    }
  )

  defresonance(:social_presence,
    influences: [
      # Presence → connection
      {:social_connection_strength, 0.5, delay: 0},
      # Presence → empathy (30s)
      {:empathy_resonance, 0.4, delay: 30},
      # Presence → clarity
      {:communication_clarity, 0.6, delay: 0},
      # Presence → loneliness down (1 min)
      {:loneliness, -0.5, delay: 60}
    ]
  )

  # ==========================================================================
  # COMMUNICATION QUALITY MODALITIES
  # ==========================================================================

  defmodality(:communication_clarity,
    layer: :l4_social,
    name: "Communication Clarity",
    description: """
    Degree to which messages are understood clearly and accurately.
    Range: 0.0 (completely unclear/ambiguous) to 1.0 (perfectly clear).

    **Components**:
    - **Linguistic clarity** - Word choice, grammar, structure
    - **Semantic clarity** - Meaning unambiguous
    - **Pragmatic clarity** - Appropriate for context
    - **Mutual understanding** - Grounding and common ground

    **Grounding** (Clark & Brennan, 1991): Process of establishing mutual understanding
    through contributions, acknowledgments, and repairs. Essential for successful communication.

    **Clarity Metrics**:
    - Flesch-Kincaid readability score (linguistic)
    - Semantic similarity (NLP embeddings)
    - Backchannel signals (uh-huh, yeah, nods)
    - Repair frequency (huh?, what?, clarification requests)

    **Breakdown Indicators**: Increased repair frequency, mismatched responses,
    confusion markers, communication failure.

    **Decay** (20 min): Clarity maintained during conversation.
    Ambiguity accumulates if not repaired (drift in mutual understanding).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 20 minutes
    decay_params: %{half_life: 1200},
    unit: "normalized",
    tags: ["communication", "clarity", "grounding"],
    metadata: %{
      category: "communication_quality",
      components: ["linguistic", "semantic", "pragmatic", "mutual_understanding"],
      metrics: ["readability", "semantic_similarity", "backchannels", "repairs"],
      theory: "grounding_clark_brennan"
    }
  )

  defresonance(:communication_clarity,
    influences: [
      # Comm clarity ← cognition
      {:cognitive_clarity, 0.5, delay: 0},
      # Clarity → trust (1 min)
      {:trust_level, 0.4, delay: 60},
      # Clarity → collaboration
      {:collaboration_quality, 0.6, delay: 30},
      # Clarity → frustration down
      {:frustration, -0.5, delay: 60}
    ]
  )

  defmodality(:active_listening_engagement,
    layer: :l4_social,
    name: "Active Listening Engagement",
    description: """
    Degree of attentive, empathic listening with focus on understanding (not just responding).
    Range: 0.0 (not listening/distracted) to 1.0 (fully engaged active listening).

    **Active Listening Behaviors** (Rogers & Farson, 1957):
    - **Attending** - Eye contact, posture, minimal encouragers (mm-hmm, yeah)
    - **Paraphrasing** - Restating in own words to confirm understanding
    - **Reflecting** - Mirroring emotions and feelings
    - **Clarifying** - Asking questions to deepen understanding
    - **Summarizing** - Integrating and synthesizing key points

    **Neural Basis**: Requires sustained attention (dlPFC), theory of mind (TPJ, mPFC),
    working memory (to hold and integrate information), empathy (mirror neurons, insula).

    **Measurement**: Active-Empathic Listening Scale (AELS, Bodie, 2011).
    Observational coding: backchannel frequency, gaze duration, paraphrase rate.

    **Impact**: Active listening → increased trust, better problem-solving,
    deeper relationships, reduced conflict. Core counseling skill (motivational interviewing).

    **Decay** (15 min): Attention wanes rapidly without conscious effort.
    Sustained active listening is cognitively demanding (fatigue factor).
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.6},
    decay: :exponential,
    # 15 minutes (moderate decay)
    decay_params: %{half_life: 900},
    unit: "normalized",
    tags: ["active_listening", "empathy", "communication"],
    metadata: %{
      category: "communication_quality",
      behaviors: ["attending", "paraphrasing", "reflecting", "clarifying", "summarizing"],
      brain_regions: ["dlPFC", "TPJ", "mPFC", "mirror_neurons"],
      measurement: ["aels", "backchannel_frequency", "gaze_duration"],
      counseling_skill: "motivational_interviewing"
    }
  )

  defresonance(:active_listening_engagement,
    influences: [
      # Listening → empathy
      {:empathy_resonance, 0.7, delay: 0},
      # Listening → trust (1 min)
      {:trust_level, 0.5, delay: 60},
      # Listening → clarity (30s)
      {:communication_clarity, 0.6, delay: 30},
      # Listening requires attention (L3)
      {:attention_focus, 0.8, delay: 0},
      # Listening is cognitively demanding
      {:cognitive_load, 0.4, delay: 0}
    ]
  )

  defmodality(:turn_taking_smoothness,
    layer: :l4_social,
    name: "Turn-Taking Smoothness",
    description: """
    Fluidity and coordination of conversational turn-taking (transitions between speakers).
    Range: 0.0 (chaotic/interruptions) to 1.0 (seamless turn exchanges).

    **Turn-Taking System** (Sacks et al., 1974): Universal conversation rules:
    1. One speaker at a time (mostly)
    2. Transitions minimize gaps and overlaps
    3. Current speaker selects next, or self-selection
    4. Turns allocated by turn-construction units (TCUs)

    **Turn Completion Cues**:
    - **Linguistic** - Syntactic completion, final intonation contour
    - **Pragmatic** - Question completion, statement completion
    - **Prosodic** - Pitch fall, lengthening
    - **Gestural** - Gaze shift, hand gesture completion

    **Timing**: Average gap ~200ms, overlaps ~100ms (remarkably precise cross-culturally).
    Humans predict turn-end ~200ms in advance (requires real-time comprehension + planning).

    **Breakdown Indicators**: Long gaps (awkward silence), overlaps (interruptions),
    simultaneous starts, floor competition.

    **Very Fast Decay** (5 min): Turn-taking coordination is moment-to-moment.
    Smoothness maintained only during active conversation.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 5 minutes (very fast - immediate interaction)
    decay_params: %{half_life: 300},
    unit: "normalized",
    tags: ["turn_taking", "conversation", "coordination"],
    metadata: %{
      category: "communication_quality",
      timing: "200ms_gap_100ms_overlap",
      cues: ["linguistic", "pragmatic", "prosodic", "gestural"],
      theory: "sacks_schegloff_jefferson_1974",
      cross_cultural: "universal_timing_patterns"
    }
  )

  defresonance(:turn_taking_smoothness,
    influences: [
      # Smooth turns → clarity
      {:communication_clarity, 0.5, delay: 0},
      # Smooth turns → connection
      {:social_connection_strength, 0.3, delay: 60},
      # Smooth turns → coordination
      {:coordination_quality, 0.7, delay: 0},
      # Smooth turns → frustration down
      {:frustration, -0.4, delay: 30}
    ]
  )
end
