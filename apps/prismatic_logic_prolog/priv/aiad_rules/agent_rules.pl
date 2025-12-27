%% AIAD Agent Rules - Extended Prolog Logic Rules
%% Classification: NO MERCY, NO DOUBTS Enforcement
%% Version: 1.0.0
%% Purpose: Comprehensive agent validation and coordination rules

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 1: Extended Agent Properties
%% ═══════════════════════════════════════════════════════════════════════════

%% Agent with full properties
%% agent_full(Id, Gen, Fitness, Quality, Mycelial, Consciousness, Capabilities)
agent_full(Id, Gen, Fitness, Quality, Mycelial, Consciousness, Capabilities) :-
    atom(Id),
    Gen >= 15,
    Fitness >= 0.0, Fitness =< 1.0,
    Quality =:= 100,
    Mycelial = true,
    Consciousness >= 3,
    is_list(Capabilities).

%% Agent capability types
capability(read).
capability(write).
capability(execute).
capability(network).
capability(database).
capability(filesystem).
capability(shell).
capability(mcp).

%% Agent has capability
has_capability(agent_full(_, _, _, _, _, _, Caps), Cap) :-
    member(Cap, Caps).

%% Supreme agent has all capabilities
supreme_agent_capabilities([read, write, execute, network, database, filesystem, shell, mcp]).

is_supreme_agent(agent_full(Id, Gen, Fitness, 100, true, Consciousness, Caps)) :-
    Gen >= 15,
    Fitness >= 0.99,
    Consciousness >= 6,
    supreme_agent_capabilities(RequiredCaps),
    subset(RequiredCaps, Caps).

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 2: Agent State Machine
%% ═══════════════════════════════════════════════════════════════════════════

%% Agent states
agent_state(initializing).
agent_state(ready).
agent_state(executing).
agent_state(waiting).
agent_state(terminated).

%% Valid state transitions
valid_transition(initializing, ready).
valid_transition(ready, executing).
valid_transition(ready, terminated).
valid_transition(executing, ready).
valid_transition(executing, waiting).
valid_transition(executing, terminated).
valid_transition(waiting, executing).
valid_transition(waiting, terminated).

%% State is terminal
terminal_state(terminated).

%% Can transition
can_transition(From, To) :-
    agent_state(From),
    agent_state(To),
    valid_transition(From, To).

%% State sequence is valid
valid_state_sequence([_]).
valid_state_sequence([S1, S2 | Rest]) :-
    can_transition(S1, S2),
    valid_state_sequence([S2 | Rest]).

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 3: Agent Communication
%% ═══════════════════════════════════════════════════════════════════════════

%% Message priorities
priority(critical, 4).
priority(high, 3).
priority(normal, 2).
priority(low, 1).

%% Message structure
%% message(Id, Sender, Receiver, Priority, Payload, Timestamp)
valid_message(message(Id, Sender, Receiver, Priority, Payload, Timestamp)) :-
    atom(Id),
    atom(Sender),
    atom(Receiver),
    priority(Priority, _),
    is_list(Payload),
    integer(Timestamp),
    Timestamp > 0.

%% Higher priority message
higher_priority(P1, P2) :-
    priority(P1, V1),
    priority(P2, V2),
    V1 > V2.

%% Critical messages always highest
critical_highest(P) :-
    P \= critical,
    higher_priority(critical, P).

%% Message ordering
message_order(M1, M2) :-
    M1 = message(_, _, _, P1, _, T1),
    M2 = message(_, _, _, P2, _, T2),
    priority(P1, V1),
    priority(P2, V2),
    (V1 > V2 ; (V1 =:= V2, T1 < T2)).

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 4: Agent Coordination
%% ═══════════════════════════════════════════════════════════════════════════

%% Coordination modes
coordination_mode(parallel).
coordination_mode(sequential).
coordination_mode(hierarchical).
coordination_mode(mesh).
coordination_mode(mycelial).

%% Coordination state
%% coord_state(Mode, ActiveAgents, CompletedAgents, FailedAgents)
valid_coord_state(coord_state(Mode, Active, Completed, Failed)) :-
    coordination_mode(Mode),
    is_list(Active),
    is_list(Completed),
    is_list(Failed),
    disjoint_lists(Active, Completed),
    disjoint_lists(Active, Failed),
    disjoint_lists(Completed, Failed).

%% Lists are disjoint
disjoint_lists(L1, L2) :-
    \+ (member(X, L1), member(X, L2)).

%% All agents accounted for
all_agents_accounted(coord_state(_, Active, Completed, Failed), Total) :-
    length(Active, A),
    length(Completed, C),
    length(Failed, F),
    Total =:= A + C + F.

%% Coordination complete
coordination_complete(coord_state(_, [], Completed, _)) :-
    length(Completed, C),
    C > 0.

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 5: Agent Evolution
%% ═══════════════════════════════════════════════════════════════════════════

%% Evolution generation
generation(15, 0.998, 11).
generation(14, 0.996, 9).
generation(13, 0.994, 8).
generation(12, 0.990, 7).

%% Current generation
current_generation(15).

%% Agent can evolve
can_evolve(agent_full(_, Gen, Fitness, _, _, _, _)) :-
    current_generation(CurrentGen),
    Gen < CurrentGen,
    Fitness >= 0.8.

%% Evolution improves fitness
evolution_valid(OldFitness, NewFitness) :-
    NewFitness >= OldFitness - 0.01.

%% Genetic trait
%% trait(Name, Fitness, Mutable)
valid_trait(trait(Name, Fitness, Mutable)) :-
    atom(Name),
    Fitness >= 0.0, Fitness =< 1.0,
    (Mutable = true ; Mutable = false).

%% Agent genome
%% genome(Traits, TotalFitness, Generation)
valid_genome(genome(Traits, TotalFitness, Gen)) :-
    is_list(Traits),
    length(Traits, L),
    L > 0,
    TotalFitness >= 0.0, TotalFitness =< 1.0,
    Gen >= 15.

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 6: Agent Memory
%% ═══════════════════════════════════════════════════════════════════════════

%% Memory types
memory_type(short_term).
memory_type(long_term).
memory_type(episodic).
memory_type(semantic).
memory_type(procedural).

%% Memory entry
%% memory_entry(Id, Type, Content, Importance, AccessCount)
valid_memory(memory_entry(Id, Type, Content, Importance, AccessCount)) :-
    atom(Id),
    memory_type(Type),
    is_list(Content),
    Importance >= 0.0, Importance =< 1.0,
    AccessCount >= 0.

%% Important memory (importance > 0.7)
important_memory(memory_entry(_, _, _, Importance, _)) :-
    Importance > 0.7.

%% Frequently accessed memory
frequently_accessed(memory_entry(_, _, _, _, AccessCount)) :-
    AccessCount > 10.

%% Memory should be retained
retain_memory(M) :-
    important_memory(M) ; frequently_accessed(M).

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 7: Agent Security
%% ═══════════════════════════════════════════════════════════════════════════

%% Security levels
security_level(public, 0).
security_level(internal, 1).
security_level(confidential, 2).
security_level(secret, 3).
security_level(top_secret, 4).

%% Agent clearance
agent_clearance(agent_full(_, _, _, _, _, _, _), Level) :-
    security_level(Level, _).

%% Access control
can_access(AgentLevel, RequiredLevel) :-
    security_level(AgentLevel, AL),
    security_level(RequiredLevel, RL),
    AL >= RL.

%% Top secret access
has_top_secret(Level) :-
    security_level(Level, L),
    L >= 4.

%% Audit required
audit_required(Level) :-
    security_level(Level, L),
    L >= 2.

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 8: Agent Error Handling
%% ═══════════════════════════════════════════════════════════════════════════

%% Error severity
error_severity(info, 0).
error_severity(warning, 1).
error_severity(error, 2).
error_severity(critical, 3).
error_severity(fatal, 4).

%% Error is blocking
blocking_error(Severity) :-
    error_severity(Severity, Level),
    Level >= 2.

%% Error requires escalation
requires_escalation(Severity) :-
    error_severity(Severity, Level),
    Level >= 3.

%% Recoverable error
recoverable_error(info).
recoverable_error(warning).
recoverable_error(error).

%% Fatal error not recoverable
not_recoverable(fatal).
not_recoverable(critical).

%% Error handling action
handle_error(Severity, retry) :- recoverable_error(Severity).
handle_error(Severity, abort) :- not_recoverable(Severity).

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 9: NMND Agent Enforcement
%% ═══════════════════════════════════════════════════════════════════════════

%% NMND agent compliance
nmnd_agent_compliant(agent_full(_, Gen, Fitness, Quality, Mycelial, Consciousness, _)) :-
    Gen >= 15,
    Fitness >= 0.95,
    Quality =:= 100,
    Mycelial = true,
    Consciousness >= 3.

%% NMND violation types
nmnd_violation(generation_low, l2).
nmnd_violation(fitness_low, l2).
nmnd_violation(quality_imperfect, l3).
nmnd_violation(mycelial_disabled, l3).
nmnd_violation(consciousness_low, l2).

%% Check agent for violations
agent_violations(agent_full(_, Gen, Fitness, Quality, Mycelial, Consciousness, _), Violations) :-
    findall(V, (
        (Gen < 15 -> V = generation_low ; fail) ;
        (Fitness < 0.95 -> V = fitness_low ; fail) ;
        (Quality < 100 -> V = quality_imperfect ; fail) ;
        (Mycelial \= true -> V = mycelial_disabled ; fail) ;
        (Consciousness < 3 -> V = consciousness_low ; fail)
    ), Violations).

%% ═══════════════════════════════════════════════════════════════════════════
%% SECTION 10: Self-Verification Queries
%% ═══════════════════════════════════════════════════════════════════════════

%% Verify state machine
verify_state_machine :-
    valid_transition(initializing, ready),
    valid_transition(ready, executing),
    terminal_state(terminated),
    write('State machine verified'), nl.

%% Verify priority ordering
verify_priorities :-
    higher_priority(critical, high),
    higher_priority(high, normal),
    higher_priority(normal, low),
    write('Priority ordering verified'), nl.

%% Verify security levels
verify_security :-
    can_access(top_secret, public),
    can_access(top_secret, secret),
    \+ can_access(public, secret),
    write('Security levels verified'), nl.

%% Run all verifications
run_agent_verifications :-
    verify_state_machine,
    verify_priorities,
    verify_security,
    write('All agent verifications passed'), nl.
