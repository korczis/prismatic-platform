%% Trinity Gate Layer 14: Quantum Cryptographic Validation Bridge
%% Prolog inference rules for post-quantum cryptographic validation
%%
%% This bridge provides logical inference predicates for Trinity Gate Layer 14
%% quantum cryptographic validation using rule-based symbolic reasoning.

%% NIST security level thresholds (facts)
nist_quantum_threshold(level1, 128).
nist_quantum_threshold(level3, 192).
nist_quantum_threshold(level5, 256).

%% Post-quantum algorithm families (facts)
post_quantum_family(kyber).
post_quantum_family(dilithium).
post_quantum_family(falcon).
post_quantum_family(sphincs).

%% Security level ordering (facts)
security_level_order(level1, level3).
security_level_order(level3, level5).
security_level_order(level1, level5).

%% Algorithm variant classifications
kyber_variant(kyber512, level1).
kyber_variant(kyber768, level3).
kyber_variant(kyber1024, level5).

dilithium_variant(dilithium2, level1).
dilithium_variant(dilithium3, level3).
dilithium_variant(dilithium5, level5).

falcon_variant(falcon512, level1).
falcon_variant(falcon1024, level3).

sphincs_variant(sphincs_sha256, level3).
sphincs_variant(sphincs_shake256, level3).

%% Structural validation rules
structural_valid(Algorithm) :-
    algorithm_config(Algorithm, Family, _, Level, ClassicalBits, QuantumBits, KeySize),
    post_quantum_family(Family),
    KeySize > 0,
    ClassicalBits > 0,
    QuantumBits > 0,
    member(Level, [level1, level3, level5]).

%% Cryptographic validation rules
cryptographic_valid(Algorithm) :-
    algorithm_config(Algorithm, _, _, _, ClassicalBits, QuantumBits, _),
    ClassicalBits >= QuantumBits.

%% Quantum resistance validation rules
quantum_resistance_valid(Algorithm) :-
    algorithm_config(Algorithm, Family, _, Level, _, QuantumBits, _),
    post_quantum_family(Family),
    nist_quantum_threshold(Level, RequiredBits),
    QuantumBits >= RequiredBits.

%% NIST level compliance checking
nist_level_compliant(Algorithm, Level) :-
    algorithm_config(Algorithm, _, _, Level, _, QuantumBits, _),
    nist_quantum_threshold(Level, RequiredBits),
    QuantumBits >= RequiredBits.

%% Post-quantum safety verification
post_quantum_safe(Algorithm) :-
    algorithm_config(Algorithm, Family, _, _, _, _, _),
    post_quantum_family(Family).

%% Overall algorithm validation
quantum_algorithm_valid(Algorithm) :-
    structural_valid(Algorithm),
    cryptographic_valid(Algorithm),
    quantum_resistance_valid(Algorithm).

%% Family-specific validation rules
kyber_algorithm_valid(Algorithm) :-
    algorithm_config(Algorithm, kyber, Variant, Level, _, _, KeySize),
    kyber_variant(Variant, Level),
    KeySize >= 800,
    KeySize =< 4000.

dilithium_algorithm_valid(Algorithm) :-
    algorithm_config(Algorithm, dilithium, Variant, Level, _, _, _),
    dilithium_variant(Variant, Level),
    algorithm_config(Algorithm, _, _, _, _, _, _).

falcon_algorithm_valid(Algorithm) :-
    algorithm_config(Algorithm, falcon, Variant, Level, _, _, KeySize),
    falcon_variant(Variant, Level),
    KeySize >= 500,
    KeySize =< 2000.

sphincs_algorithm_valid(Algorithm) :-
    algorithm_config(Algorithm, sphincs, Variant, Level, _, _, KeySize),
    sphincs_variant(Variant, Level),
    KeySize = 32.

%% Performance consistency rules
performance_consistent(Algorithm, fast) :-
    algorithm_config(Algorithm, _, _, _, _, _, KeySize),
    KeySize =< 1500.

performance_consistent(Algorithm, medium) :-
    algorithm_config(Algorithm, _, _, _, _, _, KeySize),
    KeySize > 1500,
    KeySize =< 3000.

performance_consistent(Algorithm, slow) :-
    algorithm_config(Algorithm, _, _, _, _, _, KeySize),
    KeySize > 3000.

%% Security level consistency rules
security_consistent(Algorithm) :-
    algorithm_config(Algorithm, _, _, Level, ClassicalBits, QuantumBits, _),
    nist_quantum_threshold(Level, MinQuantumBits),
    QuantumBits >= MinQuantumBits,
    ClassicalBits >= QuantumBits.

%% Layer 14 validation completeness
layer14_complete :-
    forall(algorithm_config(Algorithm, _, _, _, _, _, _),
           quantum_algorithm_valid(Algorithm)).

%% Trinity Gate Layer 14 passes predicate
trinity_gate_14_passes :-
    layer14_complete,
    forall(algorithm_config(Algorithm, Family, _, _, _, _, _),
           (post_quantum_family(Family),
            quantum_algorithm_valid(Algorithm))).

%% Validation phase checking
phase_passes(Algorithm, structural) :-
    structural_valid(Algorithm).

phase_passes(Algorithm, cryptographic) :-
    cryptographic_valid(Algorithm).

phase_passes(Algorithm, quantum_resistance) :-
    quantum_resistance_valid(Algorithm).

%% All phases pass for algorithm
all_phases_pass(Algorithm) :-
    phase_passes(Algorithm, structural),
    phase_passes(Algorithm, cryptographic),
    phase_passes(Algorithm, quantum_resistance).

%% Security level hierarchy validation
higher_security_level(Level1, Level2) :-
    security_level_order(Level1, Level2).

sufficient_security(Algorithm, TargetLevel) :-
    algorithm_config(Algorithm, _, _, AlgorithmLevel, _, _, _),
    (AlgorithmLevel = TargetLevel;
     higher_security_level(TargetLevel, AlgorithmLevel)).

%% Cryptographic strength validation
adequate_key_strength(Algorithm) :-
    algorithm_config(Algorithm, _, _, Level, _, QuantumBits, _),
    nist_quantum_threshold(Level, MinBits),
    QuantumBits >= MinBits.

%% Algorithm family completeness check
all_families_represented :-
    algorithm_config(_, kyber, _, _, _, _, _),
    algorithm_config(_, dilithium, _, _, _, _, _),
    algorithm_config(_, falcon, _, _, _, _, _),
    algorithm_config(_, sphincs, _, _, _, _, _).

%% Validation result aggregation
validation_summary(PassedCount, FailedCount, TotalCount) :-
    findall(Algorithm,
            (algorithm_config(Algorithm, _, _, _, _, _, _),
             quantum_algorithm_valid(Algorithm)),
            PassedAlgorithms),
    findall(Algorithm,
            (algorithm_config(Algorithm, _, _, _, _, _, _),
             \+ quantum_algorithm_valid(Algorithm)),
            FailedAlgorithms),
    length(PassedAlgorithms, PassedCount),
    length(FailedAlgorithms, FailedCount),
    TotalCount is PassedCount + FailedCount.

%% Layer 14 health check
layer14_healthy :-
    validation_summary(PassedCount, FailedCount, TotalCount),
    TotalCount > 0,
    FailedCount = 0,
    PassedCount = TotalCount.

%% Critical failure detection
layer14_critical_failure :-
    validation_summary(0, FailedCount, TotalCount),
    FailedCount > 0,
    TotalCount > 0.

%% Partial validation success
layer14_partial_success :-
    validation_summary(PassedCount, FailedCount, TotalCount),
    PassedCount > 0,
    FailedCount > 0,
    TotalCount > 0.

%% Example algorithm configurations (for testing)
%% These would normally be asserted dynamically by the Elixir system

example_algorithm_config(kyber512_example) :-
    assert(algorithm_config(kyber512_example, kyber, kyber512, level1, 256, 128, 1632)).

example_algorithm_config(dilithium2_example) :-
    assert(algorithm_config(dilithium2_example, dilithium, dilithium2, level1, 256, 128, 1312)).

example_algorithm_config(falcon512_example) :-
    assert(algorithm_config(falcon512_example, falcon, falcon512, level1, 256, 128, 897)).

example_algorithm_config(sphincs_example) :-
    assert(algorithm_config(sphincs_example, sphincs, sphincs_sha256, level3, 384, 192, 32)).

%% Utility predicates for debugging and introspection
list_valid_algorithms(ValidAlgorithms) :-
    findall(Algorithm,
            quantum_algorithm_valid(Algorithm),
            ValidAlgorithms).

list_invalid_algorithms(InvalidAlgorithms) :-
    findall(Algorithm,
            (algorithm_config(Algorithm, _, _, _, _, _, _),
             \+ quantum_algorithm_valid(Algorithm)),
            InvalidAlgorithms).

algorithm_validation_details(Algorithm, Details) :-
    algorithm_config(Algorithm, Family, Variant, Level, ClassicalBits, QuantumBits, KeySize),
    (structural_valid(Algorithm) -> StructuralValid = true; StructuralValid = false),
    (cryptographic_valid(Algorithm) -> CryptographicValid = true; CryptographicValid = false),
    (quantum_resistance_valid(Algorithm) -> QuantumValid = true; QuantumValid = false),
    Details = validation_details(Algorithm, Family, Variant, Level,
                                ClassicalBits, QuantumBits, KeySize,
                                StructuralValid, CryptographicValid, QuantumValid).