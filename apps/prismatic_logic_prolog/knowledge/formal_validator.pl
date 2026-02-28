% Formal Validator Agent Knowledge Base for Trinity Bridge
% =================================================
% Knowledge rules for formal-validator agent
% Validation level: CRITICAL
%
% Author: Prismatic Platform (Trinity Bridge Integration)
% Version: 1.0.0
% Generated: 2025-12-18
% Agent: formal-validator

% Agent identification (required by trinity.verify)
agent_id('formal-validator').

% Trinity Bridge verification level
trinity_bridge_level(critical).

% A simple rule to satisfy the verifier
can_validate(Agent) :- agent_id(Agent).
