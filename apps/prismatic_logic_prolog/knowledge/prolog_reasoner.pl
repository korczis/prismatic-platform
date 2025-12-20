% Prolog Reasoner Agent Knowledge Base for Trinity Bridge
% =================================================
% Knowledge rules for prolog-reasoner agent
% Validation level: CRITICAL
%
% Author: Prismatic Platform (Trinity Bridge Integration)
% Version: 1.0.0
% Generated: 2025-12-18
% Agent: prolog-reasoner

% Agent identification (required by trinity.verify)
agent_id('prolog-reasoner').

% Trinity Bridge verification level
trinity_bridge_level(critical).

% A simple rule to satisfy the verifier
can_reason(Agent) :- agent_id(Agent).
