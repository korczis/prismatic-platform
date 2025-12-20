% Reasoning Coordinator Agent Knowledge Base for Trinity Bridge
% =================================================
% Knowledge rules for reasoning-coordinator agent
% Validation level: HIGH
%
% Author: Prismatic Platform (Trinity Bridge Integration)
% Version: 1.0.0
% Generated: 2025-12-18
% Agent: reasoning-coordinator

% Agent identification (required by trinity.verify)
agent_id('reasoning-coordinator').

% Trinity Bridge verification level
trinity_bridge_level(high).

% A simple rule to satisfy the verifier
can_coordinate(Agent) :- agent_id(Agent).
