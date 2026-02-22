# PriSC Constitution

**Prismatic Succession Control - Grand Finale Dead-Man Switch System**

**Version**: 1.0.0
**Classification**: COSMIC CLEARANCE - EYES ONLY
**Authority**: Author (Tomas Korcak) | Guardian Council
**Status**: SPECIFICATION COMPLETE

---

## Preamble

This Constitution establishes the authoritative specification for the Prismatic Succession Control (PriSC) system - a cryptographically verifiable dead-man switch designed to ensure controlled information release and system state management upon the Author's permanent unavailability.

**Core Philosophy**: *"The system must be unstoppable once triggered, yet pausable by trusted parties during legitimate circumstances."*

---

## Article I: Definitions

### Section 1.1: Key Terms

| Term | Definition |
|------|------------|
| **Author** | Tomas Korcak - sole authority during ALIVE state |
| **Guardian** | Member of Guardian Council with governance rights |
| **Heartbeat** | Cryptographically verifiable proof of Author life |
| **Grand Finale** | Controlled execution sequence upon EXECUTED state |
| **Decision Input** | Verified signal contributing to life/death determination |
| **NI-12** | NABLA Intelligence 12-factor life status verdict system |
| **Vault** | Encrypted storage containing succession materials |

### Section 1.2: State Definitions

| State | Description | Duration |
|-------|-------------|----------|
| **ALIVE** | Normal operation, Author active | Indefinite |
| **PENDING** | Heartbeat timeout, monitoring active | 21 days |
| **FINALIZING** | Preparation for execution | 30 days |
| **EXECUTED** | Grand Finale complete | Terminal + 10 days grace |

---

## Article II: State Machine Specification

### Section 2.1: State Transition Diagram

```
                    ┌─────────────────────────────────────────────────┐
                    │                                                 │
                    │  ╔═══════════╗    heartbeat     ╔═══════════╗  │
                    │  ║   ALIVE   ║◄─────────────────║  PENDING  ║  │
                    │  ╚═════╤═════╝                  ╚═════╤═════╝  │
                    │        │                              │        │
                    │        │ no heartbeat                 │ 21 days│
                    │        │ for 21 days                  │ elapsed│
                    │        │                              │        │
                    │        └──────────────┬───────────────┘        │
                    │                       │                        │
                    │                       ▼                        │
                    │               ╔═══════════════╗                │
                    │               ║  FINALIZING   ║                │
                    │               ╚═══════╤═══════╝                │
                    │                       │                        │
                    │                       │ 30 days elapsed        │
                    │                       │ OR guardian 2-of-3     │
                    │                       │                        │
                    │                       ▼                        │
                    │               ╔═══════════════╗                │
                    │               ║   EXECUTED    ║ ──► Terminal   │
                    │               ╚═══════════════╝                │
                    │                                                 │
                    │  ──────────────────────────────────────────    │
                    │  Guardian 1-of-3 PAUSE available at any state  │
                    │  (except EXECUTED terminal)                    │
                    └─────────────────────────────────────────────────┘
```

### Section 2.2: Transition Rules

#### 2.2.1: ALIVE → PENDING

**Trigger**: No valid heartbeat received for 21 consecutive days

**Conditions**:
- Last heartbeat timestamp > 21 days ago
- No Guardian PAUSE active
- System integrity verified

**Actions**:
1. Log state transition to immutable EventStore
2. Notify all Guardians via secure channels
3. Activate enhanced monitoring
4. Begin Decision Input collection

#### 2.2.2: PENDING → ALIVE

**Trigger**: Valid heartbeat received

**Conditions**:
- Heartbeat cryptographically valid
- Heartbeat timestamp within acceptable window (< 1 hour drift)
- No evidence of coercion (optional NI-12 check)

**Actions**:
1. Log state transition
2. Notify Guardians of Author return
3. Deactivate enhanced monitoring
4. Archive Decision Inputs collected during PENDING

#### 2.2.3: PENDING → FINALIZING

**Trigger**: 21 days elapsed in PENDING state without valid heartbeat

**Conditions**:
- PENDING state duration >= 21 days
- No Guardian PAUSE active
- Decision Input score >= 0.7 (death probability)

**Actions**:
1. Log state transition with full evidence chain
2. Notify all Guardians - URGENT
3. Activate Grand Finale preparation systems
4. Begin pre-execution verification checklist
5. Lock new secret additions to Vault

#### 2.2.4: FINALIZING → EXECUTED

**Trigger**: 30 days elapsed in FINALIZING OR Guardian 2-of-3 expedite vote

**Conditions**:
- FINALIZING duration >= 30 days, OR
- Guardian Council 2-of-3 majority vote for expedited execution
- All pre-execution checks passed
- No Guardian PAUSE active

**Actions**:
1. Log final state transition
2. Execute Grand Finale sequence (Article V)
3. Enter terminal state with 10-day grace period
4. Notify designated recipients

#### 2.2.5: Any State → PAUSED (Overlay)

**Trigger**: Guardian 1-of-3 PAUSE vote

**Conditions**:
- Current state != EXECUTED (terminal)
- Valid Guardian signature on PAUSE request
- Reason provided and logged

**Actions**:
1. Freeze state timer
2. Log PAUSE with Guardian identity and reason
3. Notify all Guardians
4. PAUSE duration: 30 days maximum, renewable by 1-of-3

---

## Article III: Heartbeat Specification

### Section 3.1: Valid Heartbeat Types

| Type | Weight | Verification Method | Minimum Frequency |
|------|--------|---------------------|-------------------|
| **Signed Git Commit** | 1.0 | GPG signature verification | Weekly |
| **PGP-Signed Email** | 0.9 | PGP key verification | Weekly |
| **Mobile Ping** | 0.7 | Device attestation + biometric | Daily |
| **Physical Presence** | 1.0 | Guardian witnessed + signed | Monthly |
| **Video Proof-of-Life** | 0.95 | Temporal markers + Guardian verification | Bi-weekly |

### Section 3.2: Heartbeat Validation

```elixir
defmodule PriSC.Heartbeat do
  @type t :: %__MODULE__{
    type: heartbeat_type(),
    timestamp: DateTime.t(),
    signature: binary(),
    payload: map(),
    verified_by: list(guardian_id()),
    weight: float()
  }

  @spec valid?(t()) :: {:ok, float()} | {:error, reason()}
  def valid?(heartbeat) do
    with :ok <- verify_signature(heartbeat),
         :ok <- verify_timestamp(heartbeat),
         :ok <- verify_no_coercion(heartbeat) do
      {:ok, heartbeat.weight}
    end
  end
end
```

### Section 3.3: Heartbeat Freshness

- **Fresh**: Received within last 24 hours
- **Stale**: 1-7 days old
- **Critical**: 7-21 days old
- **Expired**: > 21 days old (triggers PENDING)

---

## Article IV: Guardian Council

### Section 4.1: Council Composition

| Role | Identity | Public Key Fingerprint | Contact Priority |
|------|----------|----------------------|------------------|
| **Guardian Alpha** | Linh | `[REDACTED - stored in Vault]` | 1 |
| **Guardian Beta** | Klob | `[REDACTED - stored in Vault]` | 2 |
| **Guardian Gamma** | Zadr | `[REDACTED - stored in Vault]` | 3 |

### Section 4.2: Governance Rules

#### 4.2.1: PAUSE Authority (1-of-3)

Any single Guardian may:
- PAUSE state transitions for up to 30 days
- Request investigation period
- Extend PAUSE by additional 30 days (renewable)

**Use Cases**:
- Author traveling without connectivity
- Medical emergency with expected recovery
- System integrity concerns
- Verification pending

#### 4.2.2: ACTION Authority (2-of-3)

Two Guardians together may:
- Expedite FINALIZING → EXECUTED transition
- Override PAUSE (with documented justification)
- Authorize emergency Grand Finale
- Modify recipient list (within bounds)

**Voting Mechanism**:
```elixir
defmodule PriSC.GuardianVote do
  @spec tally(list(vote())) :: {:pass, :action} | {:pass, :pause} | :insufficient
  def tally(votes) do
    action_votes = Enum.count(votes, & &1.type == :action)
    pause_votes = Enum.count(votes, & &1.type == :pause)

    cond do
      action_votes >= 2 -> {:pass, :action}
      pause_votes >= 1 -> {:pass, :pause}
      true -> :insufficient
    end
  end
end
```

#### 4.2.3: Succession of Guardians

If a Guardian becomes unavailable:
1. Remaining 2 Guardians may appoint replacement
2. Author (if ALIVE) may veto within 7 days
3. New Guardian receives key share via Shamir Secret Sharing

### Section 4.3: Guardian Notifications

| Event | Notification Method | Urgency |
|-------|---------------------|---------|
| State transition | Encrypted email + Signal | HIGH |
| Heartbeat received | Weekly digest | LOW |
| PAUSE requested | Immediate all channels | CRITICAL |
| Grand Finale prep | All channels + phone | CRITICAL |

---

## Article V: Grand Finale Execution

### Section 5.1: Pre-Execution Checklist

Before EXECUTED state activation:

- [ ] All Guardians notified (proof of delivery required)
- [ ] 10-day grace period countdown started
- [ ] Recipient verification complete
- [ ] Secret decryption keys staged
- [ ] Delivery mechanisms tested
- [ ] Legal document distribution prepared
- [ ] Digital asset access verified
- [ ] Memorial content prepared

### Section 5.2: Execution Sequence

```
┌─────────────────────────────────────────────────────────────────┐
│                    GRAND FINALE SEQUENCE                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  T+0:00  ──► State enters EXECUTED                             │
│              - All timers stop                                  │
│              - Grace period begins (10 days)                    │
│                                                                 │
│  T+0:01  ──► Immediate Notifications                           │
│              - Guardian confirmation request                    │
│              - Family notification (if configured)              │
│              - Legal representative alert                       │
│                                                                 │
│  T+1:00  ──► Phase 1: Legal Documents                          │
│              - Will distribution                                │
│              - Power of Attorney activation                     │
│              - Business succession documents                    │
│                                                                 │
│  T+24:00 ──► Phase 2: Digital Access                           │
│              - Password manager master key release              │
│              - Recovery codes distribution                      │
│              - Account access instructions                      │
│                                                                 │
│  T+48:00 ──► Phase 3: Personal Messages                        │
│              - Pre-written letters to designated recipients     │
│              - Memorial instructions                            │
│              - Final wishes documentation                       │
│                                                                 │
│  T+72:00 ──► Phase 4: Asset Transfer                           │
│              - Cryptocurrency wallet access                     │
│              - Investment account information                   │
│              - Property documentation                           │
│                                                                 │
│  T+168:00 ─► Phase 5: Public Transition (if configured)        │
│  (7 days)    - Social media scheduled posts                     │
│              - Professional network notifications               │
│              - Domain/service succession                        │
│                                                                 │
│  T+240:00 ─► Grace Period Ends                                 │
│  (10 days)   - System enters maintenance mode                   │
│              - No further automated actions                     │
│              - Guardians assume full control                    │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### Section 5.3: Delivery Mechanisms

| Mechanism | Use Case | Verification |
|-----------|----------|--------------|
| **Encrypted Email** | Documents, keys | Read receipt |
| **Signal Message** | Urgent notifications | Delivery confirmation |
| **Physical Mail** | Legal documents | Registered mail tracking |
| **Secure Portal** | Large file access | Guardian-verified access |
| **Hardware Token** | Critical keys | Physical handoff |

---

## Article VI: Decision Inputs

### Section 6.1: Input Types and Weights

| Input Type | Description | Weight | Source |
|------------|-------------|--------|--------|
| **Obituary Detection** | Automated news/obituary scan | 0.9 | OSINT engines |
| **Social Silence** | No social media activity | 0.3 | Social monitoring |
| **Email Bounce** | Known addresses bouncing | 0.2 | Email systems |
| **Guardian Report** | Guardian-provided information | 0.8 | Guardian input |
| **Official Record** | Death certificate, hospital | 1.0 | Official sources |
| **Employer Notification** | Workplace report | 0.7 | Designated contacts |
| **Family Contact** | Designated family report | 0.85 | Pre-registered family |

### Section 6.2: NI-12 Integration

The NABLA Intelligence 12-factor system provides life status verdicts:

```elixir
defmodule PriSC.NI12.LifeStatusVerdict do
  @type t :: %__MODULE__{
    verdict: :alive | :uncertain | :deceased,
    confidence: float(),
    factors: list(factor()),
    evidence_chain: list(evidence()),
    timestamp: DateTime.t(),
    valid_until: DateTime.t()
  }

  @spec calculate_life_probability(list(decision_input())) :: float()
  def calculate_life_probability(inputs) do
    weighted_sum = Enum.reduce(inputs, 0.0, fn input, acc ->
      acc + (input.weight * input.death_probability)
    end)

    total_weight = Enum.reduce(inputs, 0.0, & &1.weight + &2)

    weighted_sum / total_weight
  end
end
```

### Section 6.3: Scoring Thresholds

| Score Range | Interpretation | System Action |
|-------------|----------------|---------------|
| 0.0 - 0.3 | Likely alive | Maintain ALIVE state |
| 0.3 - 0.5 | Uncertain | Enhanced monitoring |
| 0.5 - 0.7 | Probably deceased | PENDING state valid |
| 0.7 - 1.0 | Confirmed deceased | FINALIZING authorized |

---

## Article VII: Vault and Secret Management

### Section 7.1: Vault Structure

```
vault/
├── legal/
│   ├── will.encrypted
│   ├── power_of_attorney.encrypted
│   └── succession_plan.encrypted
├── access/
│   ├── master_password.encrypted
│   ├── recovery_codes.encrypted
│   └── 2fa_backup.encrypted
├── personal/
│   ├── letters/
│   │   ├── family.encrypted
│   │   └── friends.encrypted
│   └── memorial_wishes.encrypted
├── assets/
│   ├── crypto_wallets.encrypted
│   ├── investment_access.encrypted
│   └── property_docs.encrypted
└── professional/
    ├── business_succession.encrypted
    └── project_handoff.encrypted
```

### Section 7.2: Encryption Specification

| Layer | Algorithm | Key Management |
|-------|-----------|----------------|
| **At Rest** | AES-256-GCM | Vault master key |
| **Per Secret** | ChaCha20-Poly1305 | Individual secret keys |
| **Key Wrapping** | RSA-OAEP-SHA256 | Guardian public keys |
| **Key Shares** | Shamir 2-of-3 | Guardian distribution |

### Section 7.3: Access Control

```elixir
defmodule PriSC.Vault.AccessControl do
  @spec can_access?(state(), guardian_id(), secret_path()) :: boolean()
  def can_access?(state, guardian_id, secret_path) do
    case state do
      :alive -> author_only?(secret_path)
      :pending -> false  # No access during monitoring
      :finalizing -> guardian_preview?(guardian_id, secret_path)
      :executed -> guardian_full_access?(guardian_id, secret_path)
    end
  end
end
```

---

## Article VIII: Prohibitions and Safety Constraints

### Section 8.1: Absolute Prohibitions

The following actions are FORBIDDEN under all circumstances:

1. **NO PUBLIC VAULT DUMP**
   - Secrets are NEVER released publicly
   - All releases are to designated, verified recipients only
   - No bulk data exposure under any circumstances

2. **NO AUTOMATED PUBLIC DISCLOSURE**
   - No social media posts revealing sensitive information
   - No public announcements without Guardian approval
   - No automated press releases

3. **NO THIRD-PARTY KEY ESCROW**
   - Keys remain within Guardian Council control
   - No cloud key management services
   - No attorney-held keys without Guardian oversight

4. **NO RETROACTIVE STATE CHANGES**
   - Once EXECUTED, state cannot be reversed
   - Historical states are immutable
   - Audit trail cannot be modified

### Section 8.2: Safety Constraints

1. **Minimum Delay Enforcement**
   - PENDING → FINALIZING: minimum 21 days
   - FINALIZING → EXECUTED: minimum 30 days (unless Guardian 2-of-3)
   - Grace period: minimum 10 days
   - Total minimum: 61 days from last heartbeat to execution

2. **Guardian Oversight**
   - Every state transition logged with Guardian notification
   - Every secret access logged with Guardian audit
   - Every execution phase requires Guardian confirmation

3. **Coercion Detection**
   - Heartbeats with anomalous patterns flagged
   - Forced ALIVE signals investigated
   - Guardian may request proof-of-life verification

### Section 8.3: Post-Author Mode

When system enters EXECUTED state:

| Capability | Status | Notes |
|------------|--------|-------|
| New secret addition | DISABLED | Vault locked |
| Secret modification | DISABLED | Immutable |
| Recipient changes | LIMITED | Guardian 2-of-3 only |
| Timeline modification | DISABLED | Locked at transition |
| System shutdown | ENABLED | Guardian unanimous |
| Audit access | ENABLED | Full transparency |

---

## Article IX: Audit and Compliance

### Section 9.1: Immutable Audit Trail

All events recorded to EventStore with:
- Cryptographic hash chain
- Timestamp with NTP verification
- Actor identification (Author/Guardian/System)
- Full payload for deterministic replay

### Section 9.2: Required Audit Events

| Event Type | Retention | Access Level |
|------------|-----------|--------------|
| State transitions | Forever | Guardian + Author |
| Heartbeat received | Forever | Guardian + Author |
| Guardian votes | Forever | All Guardians |
| Secret access | Forever | All Guardians |
| Notifications sent | Forever | Guardian + Author |
| System health | 1 year | System only |

### Section 9.3: Deterministic Replay

```elixir
defmodule PriSC.EventStore.Replay do
  @spec replay_from(DateTime.t()) :: {:ok, state()} | {:error, reason()}
  def replay_from(timestamp) do
    events = EventStore.fetch_from(timestamp)

    Enum.reduce(events, initial_state(), fn event, state ->
      apply_event(state, event)
    end)
  end
end
```

---

## Article X: Technical Implementation

### Section 10.1: Module Structure

```
apps/prismatic_prisc/
├── lib/
│   ├── prisc/
│   │   ├── state_machine.ex       # Core FSM
│   │   ├── heartbeat/
│   │   │   ├── validator.ex       # Heartbeat validation
│   │   │   ├── collector.ex       # Heartbeat collection
│   │   │   └── types.ex           # Type definitions
│   │   ├── guardian/
│   │   │   ├── council.ex         # Guardian governance
│   │   │   ├── vote.ex            # Voting logic
│   │   │   └── notification.ex    # Guardian alerts
│   │   ├── vault/
│   │   │   ├── storage.ex         # Encrypted storage
│   │   │   ├── access_control.ex  # Access rules
│   │   │   └── release.ex         # Controlled release
│   │   ├── decision_input/
│   │   │   ├── collector.ex       # Input gathering
│   │   │   ├── scorer.ex          # NI-12 integration
│   │   │   └── sources.ex         # Input sources
│   │   ├── grand_finale/
│   │   │   ├── executor.ex        # Execution orchestration
│   │   │   ├── phases.ex          # Phase definitions
│   │   │   └── delivery.ex        # Delivery mechanisms
│   │   └── audit/
│   │       ├── event_store.ex     # Immutable logging
│   │       └── replay.ex          # Deterministic replay
│   └── prisc.ex                   # Public API
├── test/
│   ├── state_machine_test.exs
│   ├── heartbeat_test.exs
│   ├── guardian_test.exs
│   └── simulation_test.exs        # Full lifecycle simulation
└── priv/
    └── vault/                     # Encrypted vault storage
```

### Section 10.2: Integration Points

| System | Integration | Purpose |
|--------|-------------|---------|
| **EventStore** | `Prismatic.Investigations.Events.EventStore` | Audit trail |
| **VerdictSchema** | `Prismatic.Epistemic.VerdictSchema` | NI-12 verdicts |
| **Blackboard** | `PrismaticBlackboard` | State memory |
| **RBAC** | `PrismaticCore.Auth.RBAC` | Access control |
| **SocialVault** | `SocialVault.Vault` | Encryption (AES-256-GCM) |

### Section 10.3: Database Schema

```elixir
defmodule PriSC.Schema.State do
  use Ecto.Schema

  schema "prisc_states" do
    field :state, Ecto.Enum, values: [:alive, :pending, :finalizing, :executed]
    field :entered_at, :utc_datetime_usec
    field :metadata, :map
    field :hash_chain, :binary

    has_many :heartbeats, PriSC.Schema.Heartbeat
    has_many :guardian_votes, PriSC.Schema.GuardianVote
    has_many :decision_inputs, PriSC.Schema.DecisionInput

    timestamps(type: :utc_datetime_usec)
  end
end
```

---

## Article XI: Amendments

### Section 11.1: Amendment Process

While Author is ALIVE:
- Author may amend any Article unilaterally
- Major amendments require 30-day notice to Guardians
- Guardians may object but not veto

While Author is not ALIVE:
- Articles I-VIII: Immutable (core protections)
- Articles IX-X: Guardian 2-of-3 for technical updates
- Article XI: Immutable (amendment process)

### Section 11.2: Version Control

All amendments:
- Recorded with timestamp and rationale
- Signed by Author or Guardian quorum
- Hash-chained to previous version
- Replayed on system restart

---

## Signatures

### Author

```
Tomas Korcak
Date: [TO BE SIGNED]
GPG Fingerprint: [TO BE PROVIDED]
```

### Guardian Council

```
Guardian Alpha (Linh)
Date: [TO BE SIGNED]
GPG Fingerprint: [REDACTED]

Guardian Beta (Klob)
Date: [TO BE SIGNED]
GPG Fingerprint: [REDACTED]

Guardian Gamma (Zadr)
Date: [TO BE SIGNED]
GPG Fingerprint: [REDACTED]
```

---

## Appendices

### Appendix A: Glossary

| Term | Definition |
|------|------------|
| **FSM** | Finite State Machine |
| **GPG** | GNU Privacy Guard |
| **NI-12** | NABLA Intelligence 12-factor system |
| **OSINT** | Open Source Intelligence |
| **Shamir** | Shamir Secret Sharing scheme |

### Appendix B: Contact Information

Stored in encrypted Vault section: `vault/contacts/guardians.encrypted`

### Appendix C: Technical Specifications

See: `docs/prisc/TECHNICAL_SPEC.md` (to be created)

### Appendix D: Simulation Protocol

See: `docs/prisc/SIMULATION_PROTOCOL.md` (to be created)

---

**Document Control**

| Field | Value |
|-------|-------|
| Created | 2025-12-29 |
| Last Modified | 2025-12-29 |
| Version | 1.0.0 |
| Classification | COSMIC CLEARANCE |
| Review Schedule | Annual or upon major amendment |

---

*"The system must be unstoppable once triggered, yet pausable by trusted parties during legitimate circumstances."*

**This Constitution is the authoritative specification for PriSC. All implementations MUST conform to this document.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
