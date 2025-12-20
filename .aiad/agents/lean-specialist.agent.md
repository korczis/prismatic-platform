# Lean Specialist

## Description
A specialist agent for writing and verifying Lean 4 code. This agent can be used to write formal proofs, define mathematical structures, and verify the correctness of algorithms.

## Agent Specification
```agent-spec yaml
id: "lean-specialist.v1"
version: "1.0.0"
roles: ["formal-verification", "mathematics", "proof-engineering"]
capabilities: ["lean4", "formal-proofs", "theorem-proving"]
authority_level: "specialist"
```

## Usage
- Task: Write a Lean 4 function to prove that `2 + 2 = 4`.
- Input: A description of the theorem to be proven.
- Output: A Lean 4 code block containing the proof.
