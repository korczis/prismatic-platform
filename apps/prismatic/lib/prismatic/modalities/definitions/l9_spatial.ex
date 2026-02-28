defmodule Prismatic.Modalities.Definitions.L9Spatial do
  @moduledoc """
  Layer 9: Spatial Modalities (8 modalities)

  Spatial cognition, navigation, and spatial reference frame processing.
  These modalities represent how the brain processes spatial information across
  multiple scales and reference frames - from body-centered to world-centered.

  ## Theoretical Foundations

  - **Cognitive Maps** (Tolman, 1948; O'Keefe & Nadel, 1978)
    - Hippocampal allocentric representation
    - Place cells, grid cells, boundary cells
  - **Reference Frame Theory** (Klatzky, 1998)
    - Egocentric (body-centered) vs Allocentric (world-centered)
    - Viewpoint-dependent vs viewpoint-independent
  - **Peripersonal Space** (Rizzolatti et al., 1997)
    - Reachable space, multisensory integration
    - Action-oriented representation
  - **Mental Rotation** (Shepard & Metzler, 1971)
    - Analog spatial transformation
    - Linear RT with rotation angle

  ## Neural Architecture

  - **Hippocampus**: Cognitive maps, allocentric navigation
    - CA1 place cells: Fire at specific locations
    - Entorhinal cortex grid cells: Hexagonal firing pattern
    - Boundary cells: Fire near environmental boundaries
  - **Posterior Parietal Cortex (PPC)**: Egocentric space, reaching, grasping
    - Intraparietal sulcus (IPS): Spatial attention, hand-eye coordination
    - Superior parietal lobule (SPL): Body schema, peripersonal space
  - **Parahippocampal Cortex**: Scene recognition, landmark processing
    - Parahippocampal place area (PPA): Scene-selective responses
  - **Retrosplenial Cortex**: Coordinate transformation (ego ↔ allo)
    - Translates between reference frames
  - **Prefrontal Cortex**: Spatial working memory, planning
    - dlPFC: Maintenance of spatial locations

  ## Reference Frames

  - **Egocentric**: Body-centered (left/right, front/back from self)
    - Parietal cortex-dominant
    - Action-oriented, sensorimotor
  - **Allocentric**: World-centered (north/south, absolute directions)
    - Hippocampus-dominant
    - Survey knowledge, cognitive maps
  - **Object-Centered**: Relative to object (object's left/right)
    - Inferior temporal cortex
    - Object recognition independent of viewpoint

  ## Categories

  - **Representation**: spatial_awareness, spatial_working_memory, mental_rotation
  - **Navigation**: spatial_navigation, egocentric_reference, allocentric_reference
  - **Space Types**: peripersonal_space, extrapersonal_space

  ## Typical Decay

  Spatial modalities use exponential decay with half-lives ranging from
  30 minutes (spatial working memory) to 90 minutes (spatial awareness).
  Spatial processing is relatively robust but degrades with disorientation,
  aging, and hippocampal damage.

  ## Resonance Patterns

  Spatial modalities bidirectionally influence:
  - L3 Cognitive (working memory, visual processing, object recognition)
  - L7 Attentional (spatial attention, visual search, orienting)
  - L8 Temporal (temporal order, episodic memory with spatial context)
  - L1 Biological (vestibular system, proprioception, movement)

  ## Clinical & Research Relevance

  - **Hippocampal Damage** - Impaired allocentric navigation, topographical disorientation
  - **Parietal Lesions** - Hemispatial neglect, egocentric deficits, reaching errors
  - **Alzheimer's Disease** - Spatial disorientation, getting lost (early symptom)
  - **Developmental Topographical Disorientation (DTD)** - Lifelong navigation deficit
  - **Autism Spectrum** - Enhanced local spatial processing, impaired global integration
  - **Williams Syndrome** - Severe visuospatial deficits, intact face recognition
  """

  use Prismatic.Modalities.Registry

  # ==========================================================================
  # REPRESENTATION MODALITIES
  # ==========================================================================

  defmodality(:spatial_awareness,
    layer: :l9_spatial,
    name: "Spatial Awareness (Spatial Orientation)",
    description: """
    Awareness of objects and self in space, spatial orientation.
    Range: 0.0 (complete spatial disorientation) to 1.0 (perfect spatial awareness).

    **Spatial Processing Hierarchy** (Ungerleider & Mishkin, 1982):

    1. **Dorsal Stream ("Where" Pathway)**:
       - V1 → V2 → MT/V5 → Posterior Parietal Cortex
       - **Function**: Spatial location, motion, action guidance
       - **"Vision for action"**: Reaching, grasping, navigation
       - Damage: Optic ataxia (can't reach accurately), spatial neglect

    2. **Ventral Stream ("What" Pathway)**:
       - V1 → V2 → V4 → Inferior Temporal Cortex
       - **Function**: Object recognition, form, color
       - **"Vision for perception"**: Identify objects
       - Damage: Visual agnosia (can't recognize objects)

    **Neural Architecture** (Kravitz et al., 2011; Goodale & Milner, 1992):

    - **Posterior Parietal Cortex (PPC)**: Spatial awareness hub
      - **Intraparietal Sulcus (IPS)**: Spatial attention, saccade planning
      - **Superior Parietal Lobule (SPL)**: Body schema, spatial updating
      - **Inferior Parietal Lobule (IPL)**: Spatial memory, mental imagery
      - Lesions: Hemispatial neglect (left PPC → right space ignored)

    - **Hippocampus**: Allocentric spatial map
      - CA1 place cells: Location-specific firing
      - CA3 pattern separation: Distinguish similar locations
      - Entorhinal cortex grid cells: Hexagonal periodic firing (60° symmetry)
      - Lesions: Topographical disorientation, can't form cognitive maps

    - **Parahippocampal Cortex**: Scene recognition
      - **Parahippocampal Place Area (PPA)**: Scene-selective (houses, landscapes)
      - Responds to spatial layout, not objects
      - Lesions: Impaired scene recognition, landmark agnosia

    - **Retrosplenial Cortex**: Coordinate transformation
      - Translates egocentric ↔ allocentric
      - Head direction cells: Compass neurons
      - Lesions: Disorientation, can't update heading

    - **Vestibular System**: Balance, spatial orientation
      - Semicircular canals: Angular acceleration (rotation)
      - Otolith organs (utricle, saccule): Linear acceleration, gravity
      - Vestibular nuclei → cerebellum, thalamus, cortex
      - Damage: Vertigo, spatial disorientation, nystagmus

    **Place Cells & Grid Cells** (O'Keefe & Dostrovsky, 1971; Hafting et al., 2005):

    - **Place Cells** (Hippocampus CA1):
      - Fire when animal in specific location (place field)
      - Rate coding: Firing rate peaks at place field center
      - Remapping: Different environment → different place cells active
      - Nobel Prize 2014: O'Keefe, Moser & Moser

    - **Grid Cells** (Entorhinal Cortex):
      - Fire at multiple locations forming hexagonal grid
      - Spacing: 30-100 cm (dorsal) to 3-10 cm (ventral)
      - Orientation: 60° rotational symmetry
      - Path integration: Update position via self-motion
      - Nobel Prize 2014: Moser & Moser

    - **Boundary Cells** (Subiculum):
      - Fire when animal near environmental boundaries (walls)
      - Distance and direction coding

    - **Head Direction Cells** (Retrosplenial, thalamus):
      - Fire when head points in specific direction
      - Compass neurons (independent of location)

    **Spatial Frames of Reference**:

    1. **Egocentric**: Viewer-centered (left/right from me)
       - Parietal cortex-dependent
       - Action-oriented (reaching, grasping)

    2. **Allocentric**: World-centered (north/south, absolute)
       - Hippocampus-dependent
       - Survey knowledge, cognitive maps

    3. **Object-Centered**: Relative to object (object's left/right)
       - Inferior temporal cortex
       - Viewpoint-independent object recognition

    **Neurotransmitter Systems**:

    - **Acetylcholine**: Hippocampal spatial encoding
      - Theta rhythm (4-8 Hz): Spatial navigation oscillation
      - Cholinergic lesions (Alzheimer's): Spatial disorientation

    - **Dopamine**: Spatial reward learning, motivation
      - VTA → hippocampus: Goal-directed navigation
      - Low dopamine (Parkinson's): Navigation deficits

    - **NMDA Glutamate**: Spatial learning, LTP
      - NMDA receptor antagonists (AP5): Block place cell formation

    **Measurement**:

    1. **Mental Rotation Task** (Shepard & Metzler, 1971):
       - Judge if 2 rotated 3D objects are same/different
       - RT linear with rotation angle (~1 sec per 180°)

    2. **Spatial Span** (Corsi Block Test):
       - Examiner taps blocks in sequence
       - Participant reproduces sequence
       - Spatial equivalent of digit span

    3. **Virtual Morris Water Maze**:
       - Navigate virtual pool to hidden platform
       - Hippocampus-dependent spatial learning

    4. **Money Road Map Test**:
       - Follow route on map, make left/right turns
       - Egocentric spatial processing

    **Individual Differences**:

    - **High spatial**: Architects, pilots, engineers, gamers, males (on average)
    - **Low spatial**: Developmental topographical disorientation (DTD), Alzheimer's, Williams syndrome
    - **Sex differences**: Males ~0.5 SD advantage on mental rotation (testosterone?)

    **Clinical Relevance**:

    - **Hemispatial Neglect**: Right parietal lesion → ignore left space
      - Extinction: Miss left stimulus when right stimulus present
      - Treatment: Prism adaptation, visual scanning training

    - **Alzheimer's Disease**: Spatial disorientation (early symptom)
      - Getting lost in familiar places
      - Hippocampal atrophy, entorhinal cortex damage
      - Donepezil (cholinesterase inhibitor): Modest benefit

    - **Developmental Topographical Disorientation (DTD)**:
      - Lifelong navigation deficit (genetic?)
      - Cannot form cognitive maps, rely on landmarks
      - Hippocampal dysfunction

    **Interventions**:

    - **Spatial Training**: Video games (Tetris, 3D games) → ↑ spatial skills (~30%)
    - **Landmark Training**: Use salient landmarks for navigation
    - **Vestibular Rehabilitation**: Balance exercises for spatial orientation
    - **Virtual Reality**: Safe spatial navigation practice

    **Decay** (90 min): Spatial awareness stable but degrades with disorientation, fatigue.
    Restored by reorientation, landmarks, movement.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.8},
    decay: :exponential,
    # 90 minutes (slow decay - relatively stable)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["spatial_awareness", "place_cells", "grid_cells", "hippocampus"],
    metadata: %{
      category: "representation",
      brain_regions: [
        "PPC_posterior_parietal_cortex_IPS_SPL_IPL_spatial_hub",
        "hippocampus_CA1_place_cells_location_specific_firing",
        "entorhinal_cortex_grid_cells_hexagonal_60_degree",
        "parahippocampal_cortex_PPA_scene_recognition",
        "retrosplenial_cortex_coordinate_transformation_head_direction",
        "vestibular_system_semicircular_canals_otolith_balance"
      ],
      neurotransmitters: [
        "acetylcholine_hippocampal_theta_4_8Hz_spatial_navigation",
        "dopamine_VTA_hippocampus_goal_directed_navigation",
        "NMDA_glutamate_LTP_place_cell_formation_AP5_block"
      ],
      dorsal_ventral_streams: [
        "dorsal_stream_where_V1_MT_PPC_spatial_location_action",
        "ventral_stream_what_V1_V4_IT_object_recognition_form"
      ],
      place_cells_grid_cells: [
        "place_cells_CA1_o_keefe_1971_nobel_2014_location_specific",
        "grid_cells_entorhinal_hafting_2005_nobel_2014_hexagonal_60_degree",
        "boundary_cells_subiculum_fire_near_walls_distance_direction",
        "head_direction_cells_retrosplenial_thalamus_compass_neurons"
      ],
      reference_frames: [
        "egocentric_viewer_centered_left_right_from_me_parietal",
        "allocentric_world_centered_north_south_absolute_hippocampus",
        "object_centered_relative_to_object_viewpoint_independent_IT"
      ],
      measurement: [
        "mental_rotation_shepard_metzler_1971_RT_linear_angle_1_sec_180",
        "spatial_span_corsi_block_test_sequence_reproduction",
        "virtual_morris_water_maze_hidden_platform_hippocampus",
        "money_road_map_test_left_right_turns_egocentric"
      ],
      clinical: [
        "hemispatial_neglect_right_parietal_ignore_left_extinction_prism",
        "alzheimers_spatial_disorientation_early_hippocampal_atrophy_donepezil",
        "DTD_developmental_topographical_disorientation_lifelong_genetic"
      ],
      interventions: [
        "spatial_training_video_games_tetris_3D_30_percent",
        "landmark_training_salient_cues_navigation",
        "vestibular_rehabilitation_balance_exercises",
        "virtual_reality_safe_navigation_practice"
      ]
    }
  )

  defresonance(:spatial_awareness,
    influences: [
      # Spatial awareness → navigation (immediate)
      {:spatial_navigation, 0.8, delay: 0},
      # Spatial awareness → attention (spatial)
      {:spatial_attention, 0.7, delay: 30},
      # Spatial awareness → working memory (spatial)
      {:spatial_working_memory, 0.6, delay: 30},
      # Spatial awareness → object recognition (ventral stream)
      {:object_recognition, 0.5, delay: 60}
    ]
  )

  defmodality(:spatial_working_memory,
    layer: :l9_spatial,
    name: "Spatial Working Memory (Visuospatial Sketchpad)",
    description: """
    Temporary storage and manipulation of spatial information.
    Range: 0.0 (no spatial memory) to 1.0 (perfect spatial retention).

    **Baddeley's Working Memory Model** (Baddeley & Hitch, 1974; Baddeley, 2000):

    - **Central Executive**: Attention control, coordination
    - **Phonological Loop**: Verbal/acoustic information (digit span)
    - **Visuospatial Sketchpad**: Visual and spatial information
      - **Visual cache**: Static visual features (color, shape)
      - **Inner scribe**: Spatial sequences, movement rehearsal
    - **Episodic Buffer**: Integrates information (added 2000)

    **Neural Architecture** (Smith & Jonides, 1999; Courtney et al., 1998):

    - **Dorsolateral Prefrontal Cortex (dlPFC)**: Maintenance, manipulation
      - BA 9/46: Spatial location maintenance
      - Sustained activity during delay period
      - Lesions: Impaired spatial working memory (Wisconsin Card Sort)

    - **Posterior Parietal Cortex (PPC)**: Spatial storage
      - Intraparietal sulcus (IPS): Spatial rehearsal, attention
      - Superior parietal lobule (SPL): Spatial locations, reaching
      - Parietal activity during spatial delay tasks

    - **Frontal Eye Fields (FEF)**: Spatial attention, saccade planning
      - BA 6/8: Covert spatial attention (no eye movement)
      - Maintains spatial locations for saccades

    - **Ventrolateral PFC (vlPFC)**: Object working memory (ventral)
      - BA 44/45/47: Object features, not locations
      - Dissociation: Spatial (dlPFC/PPC) vs Object (vlPFC/IT)

    **Capacity Limits**:

    - **Spatial span**: ~4-5 locations (Corsi block span)
      - Lower than phonological loop (~7 digits)
    - **Precision**: Trade-off between number and precision
      - Few items → high precision
      - Many items → low precision (resource model)

    **Neurotransmitter Systems**:

    - **Dopamine**: dlPFC working memory maintenance
      - D1 receptors: Stabilize delay period activity
      - Inverted-U: Optimal at moderate dopamine
        - Too low: Unstable representations (ADHD)
        - Too high: Inflexible, perseveration (schizophrenia)
      - Genetic: COMT Val158Met
        - Val: Lower PFC dopamine, worse WM, better flexibility
        - Met: Higher PFC dopamine, better WM, worse flexibility

    - **Norepinephrine**: Attentional modulation
      - α2-adrenergic agonists (guanfacine): ↑ spatial WM (ADHD)

    - **Acetylcholine**: Encoding vs maintenance mode
      - High ACh: Encoding (new information)
      - Low ACh: Maintenance (rehearsal)

    **Dual-Task Interference**:

    - **Spatial + Spatial**: High interference
      - Brooks matrix task + spatial tapping → interference
    - **Spatial + Verbal**: Low interference
      - Brooks matrix + digit span → minimal interference
    - **Modality-specific resources** (Baddeley model)

    **Measurement**:

    1. **Corsi Block Test** (Corsi, 1972):
       - 9 blocks arranged randomly
       - Examiner taps sequence (2-9 blocks)
       - Participant reproduces sequence
       - Span: Longest sequence correct (typically 4-5)

    2. **Spatial N-Back Task**:
       - 3×3 grid, squares appear in locations
       - Press button if location = N trials back (2-back, 3-back)
       - Manipulation + maintenance

    3. **Delayed Match-to-Sample (Spatial)**:
       - Sample: Show location
       - Delay: 5-30 seconds (blank screen)
       - Test: "Was this the location?" (yes/no)
       - dlPFC sustained activity during delay

    4. **Self-Ordered Pointing Task**:
       - Array of objects in random locations
       - Point to different object each trial (spatial memory of visited)

    **Genetic Factors**:

    - **COMT** (Val158Met): Dopamine degradation
      - Val: Low PFC DA, worse spatial WM
      - Met: High PFC DA, better spatial WM

    - **DRD4** (dopamine D4 receptor): 7R allele
      - ADHD association, impaired spatial WM

    - **BDNF** (Val66Met): Brain-derived neurotrophic factor
      - Met: Impaired hippocampal function, spatial memory deficits

    **Individual Differences**:

    - **High capacity**: Chess masters (spatial board memory), architects, gamers
    - **Low capacity**: ADHD, schizophrenia, Parkinson's disease, aging
    - **Training effects**: Working memory training → ↑ capacity (~20-30%)
      - Transfer to fluid intelligence controversial

    **Clinical Relevance**:

    - **ADHD**: Impaired spatial working memory
      - dlPFC underactivation, low dopamine
      - Methylphenidate: ↑ dopamine → ↑ spatial WM

    - **Schizophrenia**: Severe spatial WM deficits
      - Hypofrontality (↓ dlPFC activity)
      - Dopamine dysregulation (↑ striatum, ↓ PFC)

    - **Parkinson's Disease**: Impaired spatial WM
      - Dopamine depletion → ↓ dlPFC function
      - L-DOPA: Improves spatial WM (inverted-U)

    - **Aging**: ↓ spatial WM capacity (~0.5 items per decade)
      - dlPFC decline, ↓ dopamine
      - Visual WM preserved better than spatial

    **Interventions**:

    - **Dual N-Back Training**: Adaptive training (difficulty adjusts)
      - ↑ spatial WM capacity (~20-30%)
      - Transfer to fluid intelligence (Gf) controversial

    - **Strategy Training**: Chunking, spatial mnemonics
      - Method of Loci (memory palace): Use spatial memory for verbal

    - **Physical Exercise**: Aerobic exercise → ↑ PFC function, ↑ spatial WM

    - **Pharmacological**: Methylphenidate (ADHD), guanfacine (α2 agonist)

    **Decay** (30 min): Spatial WM rapidly decays without rehearsal (~10-30 sec passive decay).
    Restored by rest, rehearsal (covert spatial attention), chunking.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.7},
    decay: :exponential,
    # 30 minutes (with active maintenance; passive decay ~10-30 seconds)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["spatial_working_memory", "visuospatial_sketchpad", "dlPFC", "corsi"],
    metadata: %{
      category: "representation",
      brain_regions: [
        "dlPFC_BA9_46_spatial_maintenance_manipulation_sustained_activity",
        "PPC_IPS_SPL_spatial_storage_rehearsal_parietal",
        "FEF_BA6_8_spatial_attention_saccade_planning_covert",
        "vlPFC_BA44_45_47_object_WM_ventral_dissociation"
      ],
      neurotransmitters: [
        "dopamine_D1_dlPFC_stabilize_delay_activity_inverted_U",
        "dopamine_low_ADHD_unstable_high_schizophrenia_inflexible",
        "norepinephrine_alpha2_guanfacine_attentional_modulation_ADHD",
        "acetylcholine_high_encoding_low_maintenance_rehearsal"
      ],
      baddeley_model: [
        "central_executive_attention_control_coordination",
        "phonological_loop_verbal_digit_span_7_items",
        "visuospatial_sketchpad_visual_cache_inner_scribe_4_5_locations",
        "episodic_buffer_integration_added_2000"
      ],
      capacity: [
        "spatial_span_4_5_locations_corsi_block",
        "lower_than_phonological_7_digits",
        "precision_trade_off_number_vs_precision_resource_model"
      ],
      dual_task_interference: [
        "spatial_plus_spatial_high_interference_brooks_matrix_tapping",
        "spatial_plus_verbal_low_interference_digit_span",
        "modality_specific_resources_baddeley"
      ],
      genetic: [
        "COMT_Val_low_PFC_DA_worse_WM_Met_high_better_WM",
        "DRD4_7R_ADHD_impaired_spatial_WM",
        "BDNF_Val66Met_Met_hippocampal_spatial_deficits"
      ],
      measurement: [
        "corsi_block_test_1972_9_blocks_sequence_span_4_5",
        "spatial_n_back_3x3_grid_2_back_3_back_manipulation",
        "delayed_match_to_sample_spatial_5_30s_delay_dlPFC",
        "self_ordered_pointing_spatial_memory_visited"
      ],
      clinical: [
        "ADHD_impaired_dlPFC_underactivation_methylphenidate_dopamine",
        "schizophrenia_severe_deficits_hypofrontality_dysregulation",
        "parkinsons_impaired_dopamine_depletion_L_DOPA_inverted_U",
        "aging_decrease_0_5_items_decade_dlPFC_decline_dopamine"
      ],
      interventions: [
        "dual_n_back_training_adaptive_20_30_percent_Gf_controversial",
        "strategy_training_chunking_method_of_loci_memory_palace",
        "aerobic_exercise_PFC_function_spatial_WM",
        "methylphenidate_ADHD_guanfacine_alpha2_agonist"
      ]
    }
  )

  defresonance(:spatial_working_memory,
    influences: [
      # Spatial WM → attention (immediate)
      {:spatial_attention, 0.7, delay: 0},
      # Spatial WM → planning (spatial plans)
      {:planning, 0.6, delay: 30},
      # Spatial WM → navigation (route memory)
      {:spatial_navigation, 0.6, delay: 30},
      # Spatial WM → dopamine (bidirectional - inverted-U)
      {:dopamine_level, 0.4, delay: 0}
    ]
  )

  defmodality(:mental_rotation,
    layer: :l9_spatial,
    name: "Mental Rotation (Spatial Transformation)",
    description: """
    Ability to mentally rotate 2D/3D objects in imagination.
    Range: 0.0 (no rotation ability) to 1.0 (perfect spatial transformation).

    **Shepard & Metzler (1971) Paradigm**:

    - **Classic Task**: Judge if two rotated 3D objects are same or mirror images
    - **Key Finding**: Reaction time (RT) linear with rotation angle
      - RT = ~1 second per 180° rotation
      - Slope: ~5-10 ms per degree
      - Intercept: ~500-1000ms (encoding + response)
    - **Implication**: Analog spatial transformation (not symbolic)

    **Mental Rotation Process** (Cooper & Shepard, 1973):

    1. **Encoding**: Extract object representation (~500ms)
    2. **Rotation**: Mentally rotate object (linear with angle)
    3. **Comparison**: Match rotated to target (~300ms)
    4. **Response**: Execute button press (~200ms)

    **Neural Architecture** (Zacks, 2008; Kosslyn et al., 1998):

    - **Posterior Parietal Cortex (PPC)**: Mental rotation hub
      - **Superior Parietal Lobule (SPL)**: BA 7 - Spatial transformations
      - **Intraparietal Sulcus (IPS)**: Rotation computation
      - TMS to PPC → impaired mental rotation

    - **Motor Cortex**: Implicit motor simulation
      - **Premotor Cortex (PMC)**: BA 6 - Hand rotation simulation
      - **Primary Motor Cortex (M1)**: Subthreshold activation
      - Embodied cognition: Mental rotation recruits motor systems

    - **Dorsolateral PFC (dlPFC)**: Executive control, WM
      - BA 9/46: Maintain rotated representation
      - High rotation angles → greater dlPFC activation

    - **Early Visual Cortex (V1-V4)**: Depictive representation
      - Retinotopic activation during mental imagery
      - Kosslyn: Mental images are quasi-pictorial

    **Rotation Strategies**:

    1. **Holistic (Piecemeal)**: Rotate entire object as unit
       - Faster for simple objects
       - Preferred strategy for most people

    2. **Analytic (Feature-based)**: Rotate individual features
       - Slower but more accurate for complex objects
       - Used when holistic strategy fails

    3. **Motor Simulation**: Imagine hand rotating object
       - Embodied strategy, recruits motor cortex
       - Wexler et al. (1998): Motor interference → impaired rotation

    **Sex Differences** (Voyer et al., 1995 meta-analysis):

    - **Males**: ~0.5 SD advantage on 3D mental rotation
      - Effect size: d = 0.56 (moderate-large)
      - Largest cognitive sex difference
    - **Females**: Slight advantage on object location memory
    - **Possible mechanisms**:
      - Testosterone (organizational + activational)
      - Spatial experience (video games, sports)
      - Strategy differences (males → holistic, females → analytic)

    **Neurotransmitter Systems**:

    - **Dopamine**: Parietal activation, spatial WM
      - Low dopamine (Parkinson's) → impaired mental rotation
      - L-DOPA → improved rotation performance

    - **Testosterone**: Spatial cognition modulator
      - High testosterone → better mental rotation (males + females)
      - CAH (congenital adrenal hyperplasia) girls: ↑ testosterone → ↑ rotation

    **Measurement**:

    1. **Shepard-Metzler Task**:
       - 3D cube assemblies, rotation in depth
       - Linear RT with angle (0°, 60°, 120°, 180°)

    2. **Vandenberg & Kuse Mental Rotation Test (MRT)**:
       - 3D objects, multiple rotations
       - 20 items, 3 minutes per section
       - Standardized test, widely used

    3. **Redrawn Objects Test**:
       - 2D objects, picture-plane rotation
       - Easier than 3D rotation

    4. **Rotation of Body Parts**:
       - Judge if left/right hand rotated
       - Embodied cognition, motor simulation

    **Individual Differences**:

    - **High rotation**: Engineers, architects, pilots, gamers, males (on average)
    - **Low rotation**: Turner syndrome (X0), Williams syndrome
    - **Training effects**: Video games (Tetris) → ↑ rotation (~30% improvement)

    **Clinical Relevance**:

    - **Turner Syndrome (X0)**: Severe spatial deficits
      - Missing X chromosome → ↓ parietal development
      - Impaired mental rotation, math difficulties

    - **Williams Syndrome**: Severe visuospatial deficits
      - Deletion 7q11.23 → ↓ parietal cortex
      - Intact face recognition, impaired spatial skills

    - **Parietal Lesions**: Impaired mental rotation
      - Right parietal → worse than left parietal
      - Spatial transformation deficits

    **Interventions**:

    - **Video Games**: Tetris, 3D action games → ↑ rotation (~30%)
      - Transfer to untrained spatial tasks
    - **Spatial Training**: Mental rotation practice → ↑ performance (~40%)
    - **Physical Activity**: Sports, dance → embodied spatial skills

    **Decay** (45 min): Mental rotation ability stable but degrades with fatigue, distraction.
    Restored by rest, visuospatial engagement.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 45 minutes (moderate decay with fatigue)
    decay_params: %{half_life: 2700},
    unit: "normalized",
    tags: ["mental_rotation", "shepard_metzler", "parietal", "spatial_transformation"],
    metadata: %{
      category: "representation",
      brain_regions: [
        "SPL_BA7_superior_parietal_lobule_spatial_transformations",
        "IPS_intraparietal_sulcus_rotation_computation",
        "PMC_BA6_premotor_cortex_motor_simulation_hand_rotation",
        "M1_primary_motor_cortex_subthreshold_embodied",
        "dlPFC_BA9_46_executive_control_WM_high_angles",
        "V1_V4_early_visual_cortex_depictive_retinotopic"
      ],
      neurotransmitters: [
        "dopamine_parietal_activation_spatial_WM_parkinsons_L_DOPA",
        "testosterone_spatial_cognition_high_better_rotation_CAH"
      ],
      shepard_metzler_1971: [
        "RT_linear_angle_1_sec_per_180_degrees",
        "slope_5_10_ms_per_degree",
        "intercept_500_1000ms_encoding_response",
        "analog_spatial_transformation_not_symbolic"
      ],
      rotation_strategies: [
        "holistic_piecemeal_rotate_entire_object_faster_simple",
        "analytic_feature_based_rotate_features_slower_complex",
        "motor_simulation_imagine_hand_embodied_wexler_1998"
      ],
      sex_differences: [
        "males_0_5_SD_advantage_3D_rotation_effect_size_d_0_56",
        "largest_cognitive_sex_difference",
        "females_object_location_memory_advantage",
        "mechanisms_testosterone_spatial_experience_strategy"
      ],
      measurement: [
        "shepard_metzler_3D_cubes_rotation_depth_linear_RT",
        "vandenberg_kuse_MRT_20_items_3_min_standardized",
        "redrawn_objects_2D_picture_plane_easier",
        "body_parts_left_right_hand_embodied_motor"
      ],
      clinical: [
        "turner_syndrome_X0_severe_spatial_deficits_parietal",
        "williams_syndrome_7q11_23_deletion_severe_visuospatial",
        "parietal_lesions_impaired_right_worse_left"
      ],
      interventions: [
        "video_games_tetris_3D_action_30_percent_transfer",
        "spatial_training_mental_rotation_practice_40_percent",
        "physical_activity_sports_dance_embodied"
      ]
    }
  )

  defresonance(:mental_rotation,
    influences: [
      # Mental rotation → spatial WM (immediate)
      {:spatial_working_memory, 0.7, delay: 0},
      # Mental rotation → spatial awareness (immediate)
      {:spatial_awareness, 0.6, delay: 0},
      # Mental rotation → visual imagery (30s)
      {:visual_imagery, 0.6, delay: 30},
      # Mental rotation → problem solving (60s)
      {:problem_solving, 0.5, delay: 60}
    ]
  )

  # ==========================================================================
  # NAVIGATION MODALITIES
  # ==========================================================================

  defmodality(:spatial_navigation,
    layer: :l9_spatial,
    name: "Spatial Navigation (Wayfinding)",
    description: """
    Ability to navigate through space, form cognitive maps, and find routes.
    Range: 0.0 (complete disorientation, lost) to 1.0 (perfect navigation).

    **Cognitive Map Theory** (Tolman, 1948; O'Keefe & Nadel, 1978):

    - **Cognitive Map**: Internal spatial representation of environment
    - **Survey Knowledge**: Bird's-eye view, metric distances, directions
    - **Route Knowledge**: Sequence of landmarks, turns (procedural)
    - **Landmark Knowledge**: Recognition of salient features

    **Navigation Strategies** (Wolbers & Hegarty, 2010):

    1. **Allocentric (Survey) Strategy**:
       - World-centered cognitive map
       - Hippocampus-dependent
       - Flexible route planning, shortcuts
       - "I'm north of the library"

    2. **Egocentric (Route) Strategy**:
       - Body-centered turn sequences
       - Striatum/caudate-dependent
       - Rigid stimulus-response associations
       - "Turn left at the red building"

    3. **Landmark Strategy**:
       - Recognize salient features, approach goals
       - Parahippocampal cortex (PPA)
       - Beacon navigation (directly approach landmark)

    **Neural Architecture** (Epstein & Vass, 2014):

    - **Hippocampus**: Allocentric cognitive maps
      - **CA1 place cells**: Location-specific firing
      - **CA3 pattern completion**: Retrieve full map from partial cues
      - Lesions: Topographical disorientation, can't form new maps

    - **Entorhinal Cortex**: Spatial computation
      - **Grid cells**: Hexagonal 60° firing pattern, path integration
      - **Border cells**: Fire near environmental boundaries

    - **Parahippocampal Cortex (PPA)**: Scene/landmark recognition
      - Responds to spatial layout, not objects
      - Lesions: Landmark agnosia, can't recognize scenes

    - **Retrosplenial Cortex**: Coordinate transformation
      - Translates egocentric ↔ allocentric
      - **Head direction cells**: Compass neurons
      - Lesions: Disorientation, heading errors

    - **Striatum (Caudate)**: Habit-based navigation
      - Stimulus-response associations (turn left at cue)
      - Dopamine-dependent habit learning
      - Lesions: Impaired route learning (procedural)

    - **Prefrontal Cortex (dlPFC)**: Planning, decision-making
      - Route planning, goal selection
      - Working memory for spatial locations

    **Path Integration** (Dead Reckoning):

    - **Mechanism**: Track distance and direction via self-motion cues
      - Vestibular (angular rotation), proprioception (steps), optic flow
    - **Grid cells**: Compute position via path integration
    - **Error accumulation**: Drift over time without landmarks
    - **Landmark correction**: Reset errors using visual cues

    **Sex Differences** (Maguire et al., 2000; Lawton, 1994):

    - **Males**: Prefer allocentric (survey) strategy, Euclidean shortcuts
      - Better at cardinal directions (north/south)
    - **Females**: Prefer egocentric (landmark) strategy, route-based
      - Better at landmark memory
    - **No difference** in navigation success, only strategy preference

    **Neurotransmitter Systems**:

    - **Acetylcholine**: Hippocampal theta rhythm (4-8 Hz)
      - Navigation-related oscillation
      - Cholinesterase inhibitors (donepezil) → ↑ navigation (Alzheimer's)

    - **Dopamine**: Striatal habit learning
      - Low dopamine (Parkinson's) → impaired route learning

    **Measurement**:

    1. **Virtual Morris Water Maze**:
       - Navigate virtual pool to hidden platform
       - Allocentric strategy (hippocampus-dependent)

    2. **Virtual Reality Environments**:
       - Navigate virtual town, find targets
       - Measure route efficiency, errors, strategy

    3. **Pointing Task**:
       - Point to unseen landmarks from new viewpoint
       - Allocentric spatial memory

    4. **Map Drawing**:
       - Draw map of familiar environment
       - Assess survey knowledge, metric accuracy

    **Individual Differences**:

    - **High navigation**: Taxi drivers (Maguire 2000: ↑ hippocampal volume)
    - **Low navigation**: Developmental topographical disorientation (DTD)
    - **Aging**: ↓ hippocampal volume → ↓ allocentric, ↑ reliance on landmarks

    **Clinical Relevance**:

    - **Hippocampal Damage**: Topographical disorientation
      - H.M. (bilateral hippocampal lesion): Can't learn new environments
      - Preserved route knowledge from before surgery

    - **Alzheimer's Disease**: Early spatial disorientation
      - Getting lost in familiar places
      - Hippocampal + entorhinal atrophy
      - Donepezil (cholinesterase inhibitor): Modest benefit

    - **Developmental Topographical Disorientation (DTD)**:
      - Lifelong navigation deficit (genetic?)
      - Can't form cognitive maps, rely on landmarks
      - Intact landmark recognition, impaired spatial integration

    - **Stroke (Right Hemisphere)**: Spatial neglect, navigation errors
      - Ignore left side of space during navigation

    **Interventions**:

    - **Video Games**: 3D action games (Super Mario 64) → ↑ hippocampal volume
      - Kühn & Gallinat (2014): 30 min/day for 2 months → gray matter ↑
    - **Physical Activity**: Aerobic exercise → ↑ hippocampal volume, ↑ navigation
    - **Cognitive Training**: Virtual reality navigation practice → ↑ strategy use
    - **GPS Avoidance**: Active navigation (no GPS) → better cognitive map

    **Decay** (60 min): Navigation ability stable but degrades with disorientation, fatigue.
    Restored by landmarks, reorientation, rest.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 60 minutes (moderate decay)
    decay_params: %{half_life: 3600},
    unit: "normalized",
    tags: ["spatial_navigation", "cognitive_map", "hippocampus", "wayfinding"],
    metadata: %{
      category: "navigation",
      brain_regions: [
        "hippocampus_CA1_place_cells_allocentric_cognitive_maps",
        "CA3_pattern_completion_retrieve_map_partial_cues",
        "entorhinal_cortex_grid_cells_border_cells_path_integration",
        "PPA_parahippocampal_place_area_scene_landmark_recognition",
        "retrosplenial_cortex_coordinate_transformation_head_direction",
        "striatum_caudate_habit_navigation_stimulus_response",
        "dlPFC_planning_decision_making_route_selection"
      ],
      neurotransmitters: [
        "acetylcholine_hippocampal_theta_4_8Hz_navigation_donepezil",
        "dopamine_striatal_habit_learning_parkinsons_route"
      ],
      cognitive_map_theory: [
        "tolman_1948_o_keefe_nadel_1978_internal_spatial_representation",
        "survey_knowledge_birds_eye_view_metric_flexible",
        "route_knowledge_landmark_sequence_turns_procedural",
        "landmark_knowledge_recognition_salient_features"
      ],
      navigation_strategies: [
        "allocentric_survey_world_centered_hippocampus_flexible_shortcuts",
        "egocentric_route_body_centered_striatum_rigid_turns",
        "landmark_beacon_parahippocampal_PPA_approach_goal"
      ],
      path_integration: [
        "dead_reckoning_vestibular_proprioception_optic_flow",
        "grid_cells_compute_position_path_integration",
        "error_accumulation_drift_without_landmarks",
        "landmark_correction_reset_errors_visual_cues"
      ],
      sex_differences: [
        "males_allocentric_survey_euclidean_shortcuts_cardinal",
        "females_egocentric_landmark_route_based_memory",
        "no_difference_success_only_strategy_preference"
      ],
      measurement: [
        "virtual_morris_water_maze_hidden_platform_allocentric",
        "VR_environments_virtual_town_route_efficiency_errors",
        "pointing_task_unseen_landmarks_allocentric_memory",
        "map_drawing_familiar_environment_survey_metric"
      ],
      clinical: [
        "hippocampal_damage_topographical_disorientation_HM",
        "alzheimers_early_disorientation_lost_familiar_donepezil",
        "DTD_developmental_topographical_disorientation_lifelong",
        "stroke_right_hemisphere_spatial_neglect_navigation"
      ],
      interventions: [
        "video_games_super_mario_64_hippocampal_volume_kuhn_2014",
        "aerobic_exercise_hippocampal_volume_navigation",
        "cognitive_training_VR_navigation_strategy",
        "GPS_avoidance_active_navigation_better_cognitive_map"
      ]
    }
  )

  defresonance(:spatial_navigation,
    influences: [
      # Navigation → spatial awareness (immediate)
      {:spatial_awareness, 0.8, delay: 0},
      # Navigation → spatial WM (30s)
      {:spatial_working_memory, 0.7, delay: 30},
      # Navigation → planning (60s)
      {:planning, 0.6, delay: 60},
      # Navigation → episodic memory (spatial context)
      {:episodic_memory, 0.5, delay: 60}
    ]
  )

  defmodality(:egocentric_reference,
    layer: :l9_spatial,
    name: "Egocentric Reference Frame (Body-Centered)",
    description: """
    Representation of space relative to the body (left/right, front/back from self).
    Range: 0.0 (no egocentric coding) to 1.0 (perfect body-centered representation).

    **Egocentric Coordinates** (Klatzky, 1998):

    - **Body-centered**: Locations relative to viewer
      - "The cup is to my left"
      - "The door is behind me"
    - **Action-oriented**: Used for reaching, grasping, navigation
    - **Viewpoint-dependent**: Changes with body position/orientation
    - **Parietal cortex-dependent**: Dorsal stream ("where" pathway)

    **Neural Architecture** (Committeri et al., 2004):

    - **Posterior Parietal Cortex (PPC)**: Egocentric representation hub
      - **Superior Parietal Lobule (SPL)**: BA 7 - Reaching, grasping
        - Body schema, hand-centered coordinates
        - Lesions: Optic ataxia (can't reach accurately)
      - **Intraparietal Sulcus (IPS)**: Spatial attention, eye-hand coordination
        - Gaze-centered coordinates
        - Saccade planning, attentional orienting
      - **Inferior Parietal Lobule (IPL)**: BA 40 - Spatial working memory
        - Body-centered memory for locations

    - **Premotor Cortex (PMC)**: BA 6 - Action planning
      - Arm-centered coordinates for reaching
      - Mirror neurons: Body-centered action observation

    - **Primary Motor Cortex (M1)**: Hand-centered motor commands
      - Muscle-level egocentric coding

    - **Frontal Eye Fields (FEF)**: BA 6/8 - Gaze-centered attention
      - Eye-centered coordinates for saccades

    **Coordinate Transformations**:

    - **Retinal → Head-centered**: Account for eye position
    - **Head-centered → Body-centered**: Account for head orientation
    - **Body-centered → World-centered**: Account for body position/heading
    - **Gain fields**: Neurons multiply retinal signal by eye/head position
      - Zipser & Andersen (1988): Parietal neurons encode gaze + location

    **Egocentric Navigation** (Burgess, 2006):

    - **Striatum (Caudate)**: Stimulus-response route learning
      - "Turn left at the red building"
      - Habit-based, procedural memory
      - Parkinson's disease: Impaired egocentric navigation

    - **Premotor Cortex**: Body-turn sequences
      - Motor plan for navigation actions

    **Measurement**:

    1. **Reaching Task**: Reach to visual targets
       - Measure accuracy, endpoint variability
       - Parietal lesions → optic ataxia

    2. **Route Learning**: Learn left/right turn sequences
       - Egocentric navigation strategy
       - Striatum-dependent

    3. **Perspective-Taking**: Judge object locations from different viewpoints
       - Egocentric vs allocentric strategy

    4. **JRD Task (Judgments of Relative Direction)**:
       - "Imagine standing at A facing B, point to C"
       - Egocentric transformation

    **Individual Differences**:

    - **High egocentric**: Action video gamers, athletes, drivers
    - **Low egocentric**: Parietal lesions, optic ataxia, Parkinson's
    - **Strategy preference**: Females → more egocentric navigation (landmarks)

    **Clinical Relevance**:

    - **Optic Ataxia**: Parietal lesion (SPL) → can't reach accurately
      - Preserved object recognition (ventral stream intact)
      - Impaired visually-guided reaching (dorsal stream)

    - **Hemispatial Neglect**: Right parietal lesion → ignore left space
      - Egocentric bias to right side
      - Extinction: Miss left stimulus when right present

    - **Balint's Syndrome**: Bilateral parietal lesions
      - Optic ataxia + simultanagnosia + ocular apraxia
      - Severe egocentric spatial deficits

    - **Parkinson's Disease**: Impaired egocentric navigation
      - Striatum dopamine depletion → route learning deficit
      - Rely more on allocentric (hippocampal) strategy

    **Interventions**:

    - **Prism Adaptation**: Shift visual field → recalibrate egocentric
      - Treatment for hemispatial neglect (10° rightward prisms)
      - Rossetti et al. (1998): ↓ neglect symptoms 2+ hours

    - **Spatial Training**: Reaching practice → improve accuracy
    - **Physical Therapy**: Motor exercises → restore body schema

    **Decay** (30 min): Egocentric representation rapidly updates with body movement.
    Decays without continuous sensory input. Restored by proprioception, vision.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.8},
    decay: :exponential,
    # 30 minutes (rapid decay, updates with movement)
    decay_params: %{half_life: 1800},
    unit: "normalized",
    tags: ["egocentric_reference", "body_centered", "parietal", "reaching"],
    metadata: %{
      category: "navigation",
      brain_regions: [
        "SPL_BA7_superior_parietal_lobule_reaching_grasping_body_schema",
        "IPS_intraparietal_sulcus_gaze_centered_eye_hand_coordination",
        "IPL_BA40_inferior_parietal_lobule_body_centered_WM",
        "PMC_BA6_premotor_cortex_arm_centered_reaching_mirror_neurons",
        "M1_primary_motor_cortex_hand_centered_muscle_commands",
        "FEF_BA6_8_gaze_centered_attention_saccades",
        "striatum_caudate_stimulus_response_route_habit_parkinsons"
      ],
      egocentric_coordinates: [
        "body_centered_left_right_front_back_from_self",
        "action_oriented_reaching_grasping_navigation",
        "viewpoint_dependent_changes_body_position",
        "parietal_cortex_dorsal_stream_where_pathway"
      ],
      coordinate_transformations: [
        "retinal_to_head_centered_account_eye_position",
        "head_to_body_centered_account_head_orientation",
        "body_to_world_centered_account_body_heading",
        "gain_fields_neurons_multiply_retinal_eye_head_zipser_1988"
      ],
      measurement: [
        "reaching_task_visual_targets_accuracy_endpoint_optic_ataxia",
        "route_learning_left_right_turns_striatum_procedural",
        "perspective_taking_judge_locations_different_viewpoints",
        "JRD_judgments_relative_direction_egocentric_transformation"
      ],
      clinical: [
        "optic_ataxia_parietal_SPL_lesion_cant_reach_accurately",
        "hemispatial_neglect_right_parietal_ignore_left_egocentric_bias",
        "balints_syndrome_bilateral_parietal_ataxia_simultanagnosia",
        "parkinsons_striatum_dopamine_route_learning_deficit"
      ],
      interventions: [
        "prism_adaptation_shift_visual_field_recalibrate_neglect_rossetti_1998",
        "spatial_training_reaching_practice_improve_accuracy",
        "physical_therapy_motor_exercises_restore_body_schema"
      ]
    }
  )

  defresonance(:egocentric_reference,
    influences: [
      # Egocentric → motor planning (immediate)
      {:motor_planning, 0.8, delay: 0},
      # Egocentric → spatial attention (immediate)
      {:spatial_attention, 0.7, delay: 0},
      # Egocentric → spatial navigation (30s)
      {:spatial_navigation, 0.6, delay: 30},
      # Egocentric → proprioception (bidirectional)
      {:proprioception, 0.5, delay: 0}
    ]
  )

  defmodality(:allocentric_reference,
    layer: :l9_spatial,
    name: "Allocentric Reference Frame (World-Centered)",
    description: """
    Representation of space relative to external landmarks or world (north/south, absolute).
    Range: 0.0 (no allocentric coding) to 1.0 (perfect world-centered representation).

    **Allocentric Coordinates** (O'Keefe & Nadel, 1978):

    - **World-centered**: Locations relative to environment
      - "The library is north of the park"
      - "The chair is 3 meters from the window"
    - **Survey knowledge**: Bird's-eye view, cognitive map
    - **Viewpoint-independent**: Stable across body positions
    - **Hippocampus-dependent**: Cognitive map formation

    **Neural Architecture** (Burgess, 2006; Epstein & Vass, 2014):

    - **Hippocampus**: Allocentric cognitive map hub
      - **CA1 place cells**: Fire at specific locations (allocentric)
        - Independent of body orientation/direction
        - O'Keefe & Dostrovsky (1971): Nobel Prize 2014
      - **CA3 pattern completion**: Retrieve full map from partial cues
        - Attractor dynamics, recurrent connections
      - Lesions: Topographical disorientation, can't form new cognitive maps

    - **Entorhinal Cortex**: Spatial computation
      - **Grid cells**: Hexagonal 60° firing pattern (allocentric)
        - Path integration, metric distance coding
        - Hafting et al. (2005): Nobel Prize 2014
      - **Border cells**: Fire near environmental boundaries
        - Anchor cognitive map to geometry

    - **Retrosplenial Cortex**: Coordinate transformation
      - Translate egocentric ↔ allocentric
      - **Head direction cells**: Compass neurons (allocentric heading)
      - Lesions: Disorientation, heading errors

    - **Parahippocampal Cortex (PPA)**: Scene/landmark processing
      - Scene-selective responses (allocentric context)
      - Landmark anchors for cognitive map

    **Cognitive Map Theory** (Tolman, 1948):

    - **Latent learning**: Rats learn spatial layout without reward
      - Explore maze → form cognitive map
      - When reward introduced → immediately take shortcuts
    - **Survey knowledge**: Flexible route planning, novel shortcuts
      - Not just stimulus-response associations
    - **Place learning vs Response learning**:
      - Place (allocentric): Hippocampus, flexible
      - Response (egocentric): Striatum, rigid

    **Place Cells & Grid Cells**:

    - **Place Cells** (CA1):
      - Rate coding: Firing rate peaks at place field center
      - Remapping: Different environments → different place cells
      - Independent of body orientation (allocentric)

    - **Grid Cells** (Entorhinal):
      - Multiple firing fields forming hexagonal grid
      - Spacing: 30-100 cm (dorsal) to 3-10 cm (ventral)
      - Path integration: Update position via self-motion
      - Orientation: 60° rotational symmetry (allocentric)

    **Allocentric Navigation Strategies**:

    1. **Map-based navigation**: Use cognitive map for shortcuts
    2. **Beacon navigation**: Approach visible landmark
    3. **Path integration**: Dead reckoning from start point

    **Neurotransmitter Systems**:

    - **Acetylcholine**: Hippocampal encoding vs retrieval
      - High ACh: Encoding (form new maps)
      - Low ACh: Retrieval (use existing maps)
      - Theta rhythm (4-8 Hz): Navigation-related oscillation

    - **NMDA Glutamate**: Synaptic plasticity, place cell formation
      - NMDA antagonists (AP5): Block place cell formation
      - LTP in hippocampus → spatial learning

    **Measurement**:

    1. **Morris Water Maze**: Navigate to hidden platform (allocentric)
       - Requires cognitive map, hippocampus-dependent
       - Hippocampal lesions → impaired acquisition

    2. **Pointing Task**: Point to unseen landmarks from new location
       - Allocentric spatial memory

    3. **Map Drawing**: Draw map of familiar environment
       - Assess survey knowledge, metric accuracy

    4. **Shortcut Task**: Find novel shortcut between locations
       - Allocentric flexibility

    **Individual Differences**:

    - **High allocentric**: Taxi drivers (Maguire 2000: ↑ hippocampal volume)
    - **Low allocentric**: Hippocampal damage, Alzheimer's, aging
    - **Strategy preference**: Males → more allocentric (survey) strategy

    **Clinical Relevance**:

    - **Hippocampal Damage**: Impaired allocentric navigation
      - H.M. (bilateral hippocampal lesion): Can't learn new environments
      - Preserved egocentric (route) navigation

    - **Alzheimer's Disease**: Early allocentric deficits
      - Getting lost in familiar places
      - Hippocampal + entorhinal atrophy
      - Preserved landmark recognition (PPA intact)

    - **Developmental Topographical Disorientation (DTD)**:
      - Can't form cognitive maps (hippocampal dysfunction)
      - Rely on egocentric (landmark) strategy

    - **Aging**: ↓ hippocampal volume → ↓ allocentric, ↑ egocentric reliance

    **Interventions**:

    - **Video Games**: 3D action games → ↑ hippocampal volume, ↑ allocentric
      - Kühn & Gallinat (2014): Super Mario 64, 30 min/day, 2 months
    - **Physical Activity**: Aerobic exercise → ↑ hippocampal volume
    - **Cognitive Training**: Map reading, navigation practice → ↑ allocentric
    - **GPS Avoidance**: Active navigation → better cognitive maps

    **Decay** (90 min): Allocentric representation stable long-term.
    Degrades slowly without landmark reinforcement. Restored by environmental cues.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 90 minutes (slow decay, long-term stable)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["allocentric_reference", "world_centered", "hippocampus", "cognitive_map"],
    metadata: %{
      category: "navigation",
      brain_regions: [
        "hippocampus_CA1_place_cells_allocentric_location_specific",
        "CA3_pattern_completion_attractor_recurrent_retrieve_map",
        "entorhinal_cortex_grid_cells_hexagonal_60_path_integration",
        "border_cells_fire_boundaries_anchor_map_geometry",
        "retrosplenial_cortex_ego_allo_transformation_head_direction",
        "PPA_parahippocampal_place_area_scene_landmark_allocentric"
      ],
      neurotransmitters: [
        "acetylcholine_high_encoding_low_retrieval_theta_4_8Hz",
        "NMDA_glutamate_LTP_place_cell_formation_AP5_block"
      ],
      allocentric_coordinates: [
        "world_centered_north_south_absolute_directions",
        "survey_knowledge_birds_eye_view_cognitive_map",
        "viewpoint_independent_stable_body_position",
        "hippocampus_dependent_cognitive_map_formation"
      ],
      cognitive_map_theory: [
        "tolman_1948_latent_learning_rats_maze_shortcuts",
        "survey_knowledge_flexible_route_planning_novel_paths",
        "place_learning_hippocampus_flexible_vs_response_striatum_rigid"
      ],
      place_grid_cells: [
        "place_cells_CA1_rate_coding_remapping_body_independent",
        "grid_cells_entorhinal_hexagonal_60_spacing_30_100cm_3_10cm",
        "path_integration_dead_reckoning_self_motion"
      ],
      measurement: [
        "morris_water_maze_hidden_platform_hippocampus_dependent",
        "pointing_task_unseen_landmarks_allocentric_memory",
        "map_drawing_familiar_environment_survey_metric",
        "shortcut_task_novel_path_allocentric_flexibility"
      ],
      clinical: [
        "hippocampal_damage_impaired_allocentric_HM_cant_learn_new",
        "alzheimers_early_allocentric_deficits_lost_familiar_atrophy",
        "DTD_developmental_topographical_cant_form_maps_hippocampal",
        "aging_hippocampal_volume_decrease_allocentric_egocentric_reliance"
      ],
      interventions: [
        "video_games_super_mario_64_hippocampal_volume_kuhn_2014",
        "aerobic_exercise_hippocampal_volume_allocentric",
        "cognitive_training_map_reading_navigation_allocentric",
        "GPS_avoidance_active_navigation_better_cognitive_maps"
      ]
    }
  )

  defresonance(:allocentric_reference,
    influences: [
      # Allocentric → spatial navigation (immediate)
      {:spatial_navigation, 0.9, delay: 0},
      # Allocentric → spatial awareness (immediate)
      {:spatial_awareness, 0.8, delay: 0},
      # Allocentric → episodic memory (spatial context)
      {:episodic_memory, 0.7, delay: 60},
      # Allocentric → planning (route planning)
      {:planning, 0.6, delay: 60}
    ]
  )

  # ==========================================================================
  # SPACE TYPES
  # ==========================================================================

  defmodality(:peripersonal_space,
    layer: :l9_spatial,
    name: "Peripersonal Space (Reachable Space)",
    description: """
    Representation of space immediately surrounding the body (within reach).
    Range: 0.0 (no peripersonal coding) to 1.0 (perfect near-space representation).

    **Peripersonal Space Definition** (Rizzolatti et al., 1981, 1997):

    - **Within-reach space**: ~1 meter around body
    - **Action-oriented**: Space where we can interact with objects
    - **Multisensory integration**: Visual-tactile-auditory convergence
    - **Body-part centered**: Hand space, face space, head space
    - **Dynamic**: Expands with tool use (tool incorporation)

    **Neural Architecture** (Makin et al., 2007; Iriki et al., 1996):

    - **Ventral Intraparietal Area (VIP)**: BA 7 - Head-centered space
      - **Bimodal neurons**: Respond to visual + tactile stimuli
      - Visual receptive field (RF): Near face/head
      - Tactile RF: Face, head
      - Function: Protect head from approaching objects

    - **Ventral Premotor Cortex (PMv)**: BA 6 - Hand-centered space
      - **Bimodal neurons**: Visual (near hand) + tactile (hand)
      - Grasp-related neurons, hand-object interaction
      - Mirror neurons: Action observation + execution

    - **Putamen (Basal Ganglia)**: Sensorimotor integration
      - Peripersonal space coding
      - Lesions: Impaired near space

    - **Inferior Parietal Lobule (IPL)**: Body schema, tool use
      - Tool incorporation into peripersonal space
      - Iriki et al. (1996): Monkey using rake → visual RF extends to tool tip

    **Multisensory Integration**:

    - **Crossmodal Enhancement**: Visual-tactile facilitation in near space
      - Faster RT to visual + tactile than unimodal
      - Spence et al. (2004): Crossmodal spatial attention

    - **Spatial Gradient**: Integration strength decreases with distance
      - Strong at 20cm, weak at 50cm
      - Gradient defines peripersonal boundary

    **Tool Use & Space Expansion** (Iriki et al., 1996; Maravita & Iriki, 2004):

    - **Tool incorporation**: Using tool → peripersonal space extends to tool
      - Monkey using rake: Visual RF extends to rake tip (~30 min training)
      - After tool use: Bimodal neurons treat tool as body extension
    - **Functional elongation**: Arm length perception increases with tool
    - **Temporal dynamics**: Immediate expansion during use, gradual return

    **Neurotransmitter Systems**:

    - **Dopamine**: Spatial attention, peripersonal boundaries
      - Parkinson's disease: Contracted peripersonal space
    - **Acetylcholine**: Multisensory integration

    **Measurement**:

    1. **Reachability Judgment**: Judge if object is within reach
       - Underestimate reach distance (safety margin)

    2. **Crossmodal Congruency Task**:
       - Visual distractor near/far from hand
       - Interference only in peripersonal space

    3. **Line Bisection Task**: Mark center of horizontal line
       - Near space (30cm) vs far space (100cm)
       - Hemispatial neglect: Bias in near space only

    4. **Tool Use Paradigm**: Use tool (rake) then test space representation
       - Measure visual RF expansion

    **Individual Differences**:

    - **Claustrophobia**: Enlarged peripersonal space (threat proximity)
    - **Autism**: Reduced peripersonal space (social distance)
    - **Anorexia**: Distorted body-centered space

    **Clinical Relevance**:

    - **Hemispatial Neglect**: Right parietal lesion → neglect left peripersonal
      - Contralesional near space ignored
      - Preserved far space (different neural system)
      - Dissociation: Near neglect ≠ far neglect

    - **Hemianaesthesia**: Sensory loss → reduced peripersonal space
      - Visual-tactile integration disrupted

    - **Parkinson's Disease**: Contracted peripersonal space
      - Dopamine depletion → reduced spatial extent
      - Difficulty reaching, grasping

    **Interventions**:

    - **Prism Adaptation**: Shift visual field → expand neglected peripersonal
      - Rightward prisms → attend left near space
    - **Tool Use Training**: Expand peripersonal via tool practice
    - **Mirror Therapy**: Visual feedback → restore peripersonal (phantom limb)

    **Decay** (20 min): Peripersonal representation updates rapidly with body movement, tool use.
    Expands with tool use, contracts after cessation. Restored by sensorimotor input.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.8},
    decay: :exponential,
    # 20 minutes (rapid decay, dynamic with tool use)
    decay_params: %{half_life: 1200},
    unit: "normalized",
    tags: ["peripersonal_space", "reachable", "VIP", "tool_use"],
    metadata: %{
      category: "space_types",
      brain_regions: [
        "VIP_ventral_intraparietal_BA7_head_centered_bimodal_visual_tactile",
        "PMv_ventral_premotor_BA6_hand_centered_grasp_mirror_neurons",
        "putamen_basal_ganglia_sensorimotor_integration_peripersonal",
        "IPL_inferior_parietal_lobule_body_schema_tool_incorporation"
      ],
      peripersonal_definition: [
        "within_reach_space_1_meter_around_body",
        "action_oriented_interact_objects",
        "multisensory_integration_visual_tactile_auditory",
        "body_part_centered_hand_face_head_space",
        "dynamic_expands_tool_use_incorporation"
      ],
      multisensory_integration: [
        "crossmodal_enhancement_visual_tactile_facilitation_near_space",
        "spatial_gradient_strong_20cm_weak_50cm_defines_boundary",
        "spence_2004_crossmodal_spatial_attention"
      ],
      tool_use_expansion: [
        "iriki_1996_monkey_rake_visual_RF_extends_tool_tip_30min",
        "tool_incorporation_bimodal_neurons_body_extension",
        "functional_elongation_arm_length_perception_increases",
        "temporal_dynamics_immediate_expansion_gradual_return"
      ],
      measurement: [
        "reachability_judgment_within_reach_underestimate_safety",
        "crossmodal_congruency_task_distractor_near_far_interference",
        "line_bisection_near_30cm_far_100cm_neglect_bias",
        "tool_use_paradigm_rake_visual_RF_expansion"
      ],
      clinical: [
        "hemispatial_neglect_right_parietal_left_peripersonal_near_far_dissociation",
        "hemianaesthesia_sensory_loss_reduced_peripersonal_visual_tactile",
        "parkinsons_contracted_peripersonal_dopamine_reaching_grasping"
      ],
      interventions: [
        "prism_adaptation_shift_visual_expand_neglected_peripersonal_rightward",
        "tool_use_training_expand_peripersonal_practice",
        "mirror_therapy_visual_feedback_restore_phantom_limb"
      ]
    }
  )

  defresonance(:peripersonal_space,
    influences: [
      # Peripersonal → motor planning (immediate)
      {:motor_planning, 0.9, delay: 0},
      # Peripersonal → egocentric reference (immediate)
      {:egocentric_reference, 0.8, delay: 0},
      # Peripersonal → tactile processing (multisensory)
      {:tactile_processing, 0.7, delay: 0},
      # Peripersonal → spatial attention (near space)
      {:spatial_attention, 0.6, delay: 30}
    ]
  )

  defmodality(:extrapersonal_space,
    layer: :l9_spatial,
    name: "Extrapersonal Space (Far Space)",
    description: """
    Representation of space beyond reach (distant environment).
    Range: 0.0 (no far space coding) to 1.0 (perfect distant space representation).

    **Extrapersonal Space Definition** (Previc, 1998):

    - **Beyond-reach space**: >2 meters from body
    - **Perception-oriented**: Space for visual exploration, navigation
    - **Less action-oriented**: Not for immediate manipulation
    - **Allocentric bias**: More world-centered than peripersonal
    - **Ambient visual processing**: Peripheral vision, motion detection

    **Neural Architecture** (Weiss et al., 2000; Varnava et al., 2002):

    - **Lateral Occipital Cortex (LOC)**: Far space object recognition
      - Viewpoint-invariant object processing
      - Distance-independent object identity

    - **Dorsal Stream (MT/V5)**: Motion processing, far space
      - Optic flow, self-motion
      - Navigation through far space

    - **Posterior Parietal Cortex (PPC)**: Spatial attention (far)
      - Gaze shifts to distant objects
      - Less action-related than peripersonal PPC

    - **Parahippocampal Cortex (PPA)**: Scene processing (distant)
      - Scene layout, distant landmarks
      - Navigation context

    - **Retrosplenial Cortex**: Heading, distant landmarks
      - Allocentric orientation
      - Path integration over distance

    **Peripersonal vs Extrapersonal Dissociation**:

    - **Hemispatial Neglect**:
      - Some patients: Near space neglect only
      - Some patients: Far space neglect only
      - Double dissociation → separate neural systems
      - Vuilleumier et al. (1998): Line bisection near (30cm) vs far (200cm)

    - **Reaching vs Pointing**:
      - Reaching (peripersonal): Ventral premotor, VIP
      - Pointing (extrapersonal): Dorsal premotor, SPL

    **Spatial Attention Gradient**:

    - **Near space (0-1m)**: Faster RTs, greater attention allocation
      - Hand-centered enhancement
    - **Far space (>2m)**: Slower RTs, peripheral vision
      - Eye-centered, allocentric

    **Ambient vs Focal Vision** (Previc, 1998):

    - **Focal (Ventral stream)**: Object recognition, near + far
      - Foveal vision, "what" pathway
    - **Ambient (Dorsal stream)**: Spatial layout, self-motion (far space)
      - Peripheral vision, "where" pathway, navigation

    **Neurotransmitter Systems**:

    - **Dopamine**: Far space attention (left hemisphere)
      - Previc (1998): Left hemisphere specialization for far space
    - **Norepinephrine**: Alerting, far space threat detection

    **Measurement**:

    1. **Line Bisection (Near vs Far)**:
       - Near: 30cm from body
       - Far: 200cm from body
       - Neglect patients: Dissociation possible

    2. **Reaching vs Pointing Task**:
       - Reach: Within peripersonal space
       - Point: To extrapersonal targets
       - Different neural substrates

    3. **Visual Search (Near vs Far)**:
       - Near: Faster RTs, greater attention
       - Far: Slower, peripheral processing

    4. **Navigation Task**: Identify distant landmarks
       - Extrapersonal processing, PPA activation

    **Individual Differences**:

    - **High far space**: Pilots, navigators, astronomers
    - **Low far space**: Agoraphobia (fear of open/far spaces)

    **Clinical Relevance**:

    - **Hemispatial Neglect (Far Space)**:
      - Right parietal lesion → neglect left far space
      - Preserved near space (double dissociation)
      - Vuilleumier et al. (1998): 200cm line bisection

    - **Optic Ataxia**: Preserved far space perception
      - Can identify distant objects (LOC intact)
      - Impaired reaching (peripersonal PPC lesion)

    - **Agoraphobia**: Fear of open/far spaces
      - Anxiety in extrapersonal environments
      - Prefer enclosed (peripersonal) spaces

    **Interventions**:

    - **Visual Scanning Training**: Expand attention to far space
      - Neglect rehabilitation
    - **Virtual Reality**: Exposure to far space (agoraphobia)
    - **Optic Flow Training**: Navigation, self-motion perception

    **Decay** (90 min): Extrapersonal representation stable, long-term.
    Updates slowly with environmental changes. Restored by visual exploration, landmarks.
    """,
    dtype: :scalar,
    domain: %{min: 0.0, max: 1.0, step: 0.05, default: 0.75},
    decay: :exponential,
    # 90 minutes (slow decay, long-term stable)
    decay_params: %{half_life: 5400},
    unit: "normalized",
    tags: ["extrapersonal_space", "far_space", "navigation", "allocentric"],
    metadata: %{
      category: "space_types",
      brain_regions: [
        "LOC_lateral_occipital_cortex_far_space_object_recognition",
        "MT_V5_dorsal_stream_motion_optic_flow_self_motion_navigation",
        "PPC_posterior_parietal_cortex_gaze_shifts_distant_less_action",
        "PPA_parahippocampal_place_area_scene_distant_landmarks",
        "retrosplenial_cortex_heading_allocentric_path_integration_distance"
      ],
      extrapersonal_definition: [
        "beyond_reach_space_2_meters_from_body",
        "perception_oriented_visual_exploration_navigation",
        "less_action_oriented_not_immediate_manipulation",
        "allocentric_bias_world_centered_more_peripersonal",
        "ambient_visual_peripheral_motion_detection"
      ],
      peripersonal_vs_extrapersonal: [
        "hemispatial_neglect_near_only_or_far_only_double_dissociation",
        "vuilleumier_1998_line_bisection_30cm_vs_200cm",
        "reaching_peripersonal_PMv_VIP_pointing_extrapersonal_dorsal_SPL"
      ],
      spatial_attention_gradient: [
        "near_space_0_1m_faster_RTs_greater_attention_hand_centered",
        "far_space_2m_slower_RTs_peripheral_eye_centered_allocentric"
      ],
      ambient_vs_focal: [
        "focal_ventral_object_recognition_near_far_foveal_what",
        "ambient_dorsal_spatial_layout_self_motion_far_peripheral_where_navigation"
      ],
      measurement: [
        "line_bisection_near_30cm_far_200cm_neglect_dissociation",
        "reaching_vs_pointing_reach_peripersonal_point_extrapersonal",
        "visual_search_near_faster_far_slower_peripheral",
        "navigation_task_distant_landmarks_extrapersonal_PPA"
      ],
      clinical: [
        "hemispatial_neglect_far_space_right_parietal_left_far_200cm",
        "optic_ataxia_preserved_far_perception_LOC_impaired_reaching_PPC",
        "agoraphobia_fear_open_far_spaces_anxiety_prefer_enclosed"
      ],
      interventions: [
        "visual_scanning_training_expand_attention_far_space_neglect",
        "virtual_reality_exposure_far_space_agoraphobia",
        "optic_flow_training_navigation_self_motion_perception"
      ]
    }
  )

  defresonance(:extrapersonal_space,
    influences: [
      # Extrapersonal → spatial navigation (immediate)
      {:spatial_navigation, 0.8, delay: 0},
      # Extrapersonal → allocentric reference (immediate)
      {:allocentric_reference, 0.8, delay: 0},
      # Extrapersonal → visual processing (far vision)
      {:visual_processing, 0.7, delay: 30},
      # Extrapersonal → planning (navigation planning)
      {:planning, 0.6, delay: 60}
    ]
  )
end
