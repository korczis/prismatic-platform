%% bifurcation_rules.pl - Prolog Constraint Solving for Bifurcation Detection
%% Part of Prismatic Platform - prismatic_bifurcation
%% ARCHER SUPREME: Logical reasoning for parameter optimization and type inference

%% ============================================================================
%% Module Declaration
%% ============================================================================

:- module(bifurcation_rules, [
    classify_bifurcation/2,
    parameter_optimization/3,
    multi_detector_consensus/3,
    veto_condition/2,
    halt_condition/2,
    trinity_gate_passed/1,
    axiom_compliant/2,
    all_axioms_satisfied/1,
    optimal_detector_config/3
]).

%% ============================================================================
%% Bifurcation Type Classification
%% ============================================================================

%% Facts: Bifurcation types with their codimensions
codimension(saddle_node, 1).
codimension(pitchfork, 1).
codimension(hopf, 1).
codimension(period_doubling, 1).
codimension(transcritical, 1).
codimension(neimark_sacker, 1).
codimension(bogdanov_takens, 2).
codimension(cusp, 2).
codimension(double_hopf, 2).
codimension(none, 0).
codimension(unknown, 0).

%% Facts: Eigenvalue conditions for each bifurcation type
eigenvalue_condition(saddle_node, zero_eigenvalue, 1).
eigenvalue_condition(pitchfork, zero_eigenvalue, 1).
eigenvalue_condition(hopf, conjugate_imaginary_pair, 1).
eigenvalue_condition(period_doubling, eigenvalue_at_minus_one, 1).
eigenvalue_condition(neimark_sacker, unit_circle_crossing, 1).
eigenvalue_condition(bogdanov_takens, zero_eigenvalue, 2).
eigenvalue_condition(transcritical, zero_eigenvalue, 1).

%% Rule: Classify bifurcation based on eigenvalue analysis
classify_bifurcation(Eigenvalues, Type) :-
    count_zero_eigenvalues(Eigenvalues, ZeroCount),
    classify_by_zeros(Eigenvalues, ZeroCount, Type).

classify_by_zeros(_, 0, none) :- !.
classify_by_zeros(_, 1, saddle_node) :- !.
classify_by_zeros(_, 2, bogdanov_takens) :- !.
classify_by_zeros(Eigenvalues, _, Type) :-
    has_conjugate_imaginary_pair(Eigenvalues),
    Type = hopf, !.
classify_by_zeros(Eigenvalues, _, Type) :-
    has_eigenvalue_at_minus_one(Eigenvalues),
    Type = period_doubling, !.
classify_by_zeros(_, _, unknown).

%% Helper: Count zero eigenvalues (within tolerance)
count_zero_eigenvalues([], 0).
count_zero_eigenvalues([eigen(Re, Im)|Rest], Count) :-
    count_zero_eigenvalues(Rest, RestCount),
    (is_zero_eigenvalue(Re, Im) -> Count is RestCount + 1 ; Count = RestCount).

is_zero_eigenvalue(Re, Im) :-
    Epsilon = 1.0e-10,
    abs(Re) < Epsilon,
    abs(Im) < Epsilon.

%% Helper: Check for conjugate imaginary pair
has_conjugate_imaginary_pair(Eigenvalues) :-
    member(eigen(Re1, Im1), Eigenvalues),
    member(eigen(Re2, Im2), Eigenvalues),
    Epsilon = 1.0e-10,
    abs(Re1) < Epsilon,
    abs(Re2) < Epsilon,
    abs(Im1 + Im2) < Epsilon,
    abs(Im1) > Epsilon.

%% Helper: Check for eigenvalue at -1
has_eigenvalue_at_minus_one(Eigenvalues) :-
    member(eigen(Re, Im), Eigenvalues),
    Epsilon = 1.0e-10,
    abs(Re + 1.0) < Epsilon,
    abs(Im) < Epsilon.

%% ============================================================================
%% Parameter Optimization Rules
%% ============================================================================

%% Rule: Find optimal parameters for detection
parameter_optimization(SignalCharacteristics, DetectorType, OptimalParams) :-
    extract_signal_features(SignalCharacteristics, Features),
    select_detector_type(Features, DetectorType),
    compute_optimal_params(DetectorType, Features, OptimalParams).

%% Signal feature extraction
extract_signal_features(Signal, features(Variance, Trend, NoiseLevel, Length)) :-
    signal_variance(Signal, Variance),
    signal_trend(Signal, Trend),
    signal_noise_level(Signal, NoiseLevel),
    signal_length(Signal, Length).

%% Fallback for unknown signal structure
extract_signal_features(_, features(unknown, unknown, unknown, unknown)).

%% Detector selection based on features
select_detector_type(features(Variance, _, _, _), saddle_node) :-
    Variance > 1.0, !.
select_detector_type(features(_, oscillating, _, _), hopf) :- !.
select_detector_type(features(_, _, NoiseLevel, _), robust_detector) :-
    NoiseLevel > 0.5, !.
select_detector_type(_, saddle_node). % Default

%% Parameter computation
compute_optimal_params(saddle_node, features(_, _, NoiseLevel, Length), Params) :-
    WindowSize is max(32, min(Length // 4, 256)),
    Threshold is 0.1 + NoiseLevel * 0.2,
    Params = [window_size(WindowSize), threshold(Threshold)].

compute_optimal_params(hopf, features(_, _, _, Length), Params) :-
    WindowSize is max(64, min(Length // 2, 512)),
    Params = [window_size(WindowSize), fft_size(WindowSize)].

compute_optimal_params(_, _, [window_size(64), threshold(0.1)]).

%% ============================================================================
%% Multi-Detector Consensus
%% ============================================================================

%% Rule: Aggregate results from multiple detectors
multi_detector_consensus(DetectorResults, ConsensusType, Confidence) :-
    count_detector_votes(DetectorResults, VoteCounts),
    select_consensus_type(VoteCounts, ConsensusType),
    compute_consensus_confidence(DetectorResults, ConsensusType, Confidence).

%% Count votes for each type
count_detector_votes(Results, VoteCounts) :-
    findall(Type-Count,
        (member(Type, [saddle_node, hopf, pitchfork, period_doubling, none, unknown]),
         count_type_votes(Results, Type, Count)),
        VoteCounts).

count_type_votes(Results, Type, Count) :-
    include(is_type_result(Type), Results, TypeResults),
    length(TypeResults, Count).

is_type_result(Type, result(Type, _, _)).

%% Select type with most votes
select_consensus_type(VoteCounts, Type) :-
    max_member(_-MaxCount, VoteCounts),
    member(Type-MaxCount, VoteCounts).

%% Compute weighted confidence
compute_consensus_confidence(Results, ConsensusType, Confidence) :-
    include(is_type_result(ConsensusType), Results, TypeResults),
    extract_confidences(TypeResults, Confidences),
    average(Confidences, AvgConf),
    length(TypeResults, AgreementCount),
    length(Results, TotalCount),
    AgreementRatio is AgreementCount / TotalCount,
    Confidence is AvgConf * AgreementRatio.

extract_confidences([], []).
extract_confidences([result(_, Conf, _)|Rest], [Conf|RestConf]) :-
    extract_confidences(Rest, RestConf).

average([], 0.0) :- !.
average(List, Avg) :-
    sum_list(List, Sum),
    length(List, Len),
    Avg is Sum / Len.

%% ============================================================================
%% VETO Authority Rules
%% ============================================================================

%% VETO reasons
veto_reason(low_confidence).
veto_reason(signal_plurality_violation).
veto_reason(trinity_gate_failure).
veto_reason(axiom_violation).
veto_reason(knowledge_boundary_violation).
veto_reason(halt_required).

%% Rule: Check if VETO should be triggered
veto_condition(Context, Reason) :-
    low_confidence_veto(Context, Reason).
veto_condition(Context, Reason) :-
    signal_plurality_veto(Context, Reason).
veto_condition(Context, Reason) :-
    trinity_gate_veto(Context, Reason).
veto_condition(Context, Reason) :-
    axiom_veto(Context, Reason).

%% VETO for low confidence
low_confidence_veto(context(Confidence, _, _, _), low_confidence) :-
    Confidence < 0.6.

%% VETO for signal plurality violation
signal_plurality_veto(context(_, SignalCount, _, _), signal_plurality_violation) :-
    SignalCount < 2.

%% VETO for Trinity Gate failure
trinity_gate_veto(context(_, _, TrinityStatus, _), trinity_gate_failure) :-
    TrinityStatus \= passed.

%% VETO for axiom violation
axiom_veto(context(_, _, _, AxiomStatus), axiom_violation) :-
    member(axiom(_, failed), AxiomStatus).

%% Rule: Check if proceeding is allowed (no VETO conditions)
may_proceed(Context) :-
    \+ veto_condition(Context, _).

%% ============================================================================
%% HALT Decision Rules
%% ============================================================================

%% HALT types
halt_type(gather_data, 24).      % Duration in hours
halt_type(resolve_contradiction, 72).
halt_type(await_clarity, 168).
halt_type(escalate, 0).
halt_type(indefinite, -1).

%% Rule: Check if HALT is optimal
halt_condition(State, HaltType) :-
    high_uncertainty_halt(State, HaltType).
halt_condition(State, HaltType) :-
    low_confidence_halt(State, HaltType).
halt_condition(State, HaltType) :-
    contradiction_halt(State, HaltType).

%% HALT for high uncertainty
high_uncertainty_halt(state(_, Uncertainty, _, _), await_clarity) :-
    Uncertainty > 0.7.

%% HALT for low confidence
low_confidence_halt(state(Confidence, _, _, _), gather_data) :-
    Confidence < 0.4.

%% HALT for contradictions
contradiction_halt(state(_, _, HasContradictions, _), resolve_contradiction) :-
    HasContradictions = true.

%% Rule: Action is preferred when HALT not optimal
action_preferred(State) :-
    \+ halt_condition(State, _).

%% ============================================================================
%% Trinity Gate Validation
%% ============================================================================

%% Trinity Gate layers
trinity_layer(structural).
trinity_layer(logical).
trinity_layer(formal).
trinity_layer(consciousness).

%% Rule: Trinity Gate passes when all layers pass
trinity_gate_passed(Context) :-
    layer_passed(Context, structural),
    layer_passed(Context, logical),
    layer_passed(Context, formal),
    layer_passed(Context, consciousness).

%% Layer status extraction
layer_passed(context_trinity(Structural, _, _, _), structural) :- Structural = passed.
layer_passed(context_trinity(_, Logical, _, _), logical) :- Logical = passed.
layer_passed(context_trinity(_, _, Formal, _), formal) :- Formal = passed.
layer_passed(context_trinity(_, _, _, Consciousness), consciousness) :- Consciousness = passed.

%% Rule: Find blocking layer
trinity_blocking_layer(Context, Layer) :-
    trinity_layer(Layer),
    \+ layer_passed(Context, Layer).

%% ============================================================================
%% NABLA Axiom Enforcement
%% ============================================================================

%% Axiom definitions with enforcement level
nabla_axiom(signal_plurality, hard).
nabla_axiom(contradiction_evidence, hard).
nabla_axiom(absence_informative, soft).
nabla_axiom(time_decay, hard).
nabla_axiom(unknown_valid, hard).
nabla_axiom(source_independence, soft).
nabla_axiom(provenance_mandatory, hard).

%% Rule: Check axiom compliance
axiom_compliant(Detection, signal_plurality) :-
    detection_signal_count(Detection, Count),
    Count >= 2.

axiom_compliant(Detection, time_decay) :-
    detection_has_timestamps(Detection).

axiom_compliant(Detection, provenance_mandatory) :-
    detection_has_provenance(Detection).

axiom_compliant(Detection, unknown_valid) :-
    \+ detection_forces_conclusion(Detection).

axiom_compliant(Detection, contradiction_evidence) :-
    detection_preserves_contradictions(Detection).

%% Soft axioms - always compliant for now
axiom_compliant(_, absence_informative).
axiom_compliant(_, source_independence).

%% Rule: Check all hard axioms
all_axioms_satisfied(Detection) :-
    forall(
        nabla_axiom(Axiom, hard),
        axiom_compliant(Detection, Axiom)
    ).

%% Detection property extraction
detection_signal_count(detection(Signals, _, _), Count) :-
    length(Signals, Count).
detection_signal_count(_, 0).

detection_has_timestamps(detection(Signals, _, _)) :-
    forall(member(Signal, Signals), signal_has_timestamp(Signal)).
detection_has_timestamps(_).

detection_has_provenance(detection(Signals, _, _)) :-
    forall(member(Signal, Signals), signal_has_provenance(Signal)).
detection_has_provenance(_).

detection_forces_conclusion(detection(_, _, Options)) :-
    member(force_conclusion(true), Options).

detection_preserves_contradictions(detection(_, _, Options)) :-
    member(preserve_contradictions(true), Options).
detection_preserves_contradictions(_).

signal_has_timestamp(signal(_, Timestamp, _)) :- Timestamp \= none.
signal_has_provenance(signal(Source, _, _)) :- Source \= unknown.

%% ============================================================================
%% Optimal Detector Configuration
%% ============================================================================

%% Rule: Select optimal detector configuration
optimal_detector_config(SignalPattern, PreviousResults, Config) :-
    analyze_signal_pattern(SignalPattern, PatternType),
    learn_from_history(PreviousResults, HistoricalBest),
    combine_selection(PatternType, HistoricalBest, Config).

%% Pattern analysis
analyze_signal_pattern(pattern(Variance, Trend, _), high_variance) :-
    Variance > 1.0, !.
analyze_signal_pattern(pattern(_, oscillating, _), oscillating) :- !.
analyze_signal_pattern(pattern(_, _, Complexity), complex) :-
    Complexity > 0.5, !.
analyze_signal_pattern(_, standard).

%% Historical learning
learn_from_history([], none) :- !.
learn_from_history(Results, BestConfig) :-
    findall(Config-SuccessRate,
        (member(history(Config, Successes, Total), Results),
         Total > 0,
         SuccessRate is Successes / Total),
        ConfigRates),
    max_member(_-MaxRate, ConfigRates),
    MaxRate > 0.7,
    member(BestConfig-MaxRate, ConfigRates), !.
learn_from_history(_, none).

%% Combine pattern-based and historical selection
combine_selection(high_variance, none, config(saddle_node, [threshold(0.15)])) :- !.
combine_selection(oscillating, none, config(hopf, [fft_size(256)])) :- !.
combine_selection(_, BestConfig, BestConfig) :- BestConfig \= none, !.
combine_selection(_, _, config(saddle_node, [threshold(0.1)])).

%% ============================================================================
%% Utility Predicates
%% ============================================================================

%% Signal properties (stubs for external data)
signal_variance(_, 0.5).
signal_trend(_, stable).
signal_noise_level(_, 0.1).
signal_length(_, 256).

%% List utilities
max_member(Max, [H|T]) :-
    max_member_(T, H, Max).

max_member_([], Max, Max).
max_member_([H|T], CurrentMax, Max) :-
    (H @> CurrentMax -> max_member_(T, H, Max) ; max_member_(T, CurrentMax, Max)).
