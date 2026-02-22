# Prismatic Self-Healing Kernel - System Architecture Diagrams

## 1. Overall System Architecture

```mermaid
graph TB
    subgraph "Prismatic Platform"
        subgraph "Existing Apps"
            PC[prismatic_core]
            PW[prismatic_web]
            PA[prismatic_agents]
            PS[prismatic_storage_*]
            SC[social_*]
        end
        
        subgraph "NEW: Prismatic Kernel"
            PK[prismatic_kernel]
            
            subgraph "Core Components"
                KC[Kernel Core]
                MM[Mode Manager]
                DE[Decision Engine]
                SC_NEW[Safety Controller]
            end
            
            subgraph "Diagnostics"
                HM[Health Monitor]
                TR[Test Runner]
                BM[Build Monitor]
                DA[Dependency Analyzer]
                PA_NEW[Performance Analyzer]
            end
            
            subgraph "Implementation"
                FG[Fix Generator]
                CM[Code Modifier]
                DR[Dependency Resolver]
                TF[Test Fixer]
            end
            
            subgraph "Verification"
                CV[Change Validator]
                TV[Test Validator]
                BV[Build Validator]
                RM[Rollback Manager]
            end
            
            subgraph "ADR System"
                AM[ADR Manager]
                AG[ADR Generator]
                AT[ADR Tracker]
            end
        end
    end
    
    subgraph "External Systems"
        GIT[Git Repository]
        CI[CI/CD Pipeline]
        DB[(PostgreSQL)]
        NOTIFY[Notification Systems]
    end
    
    %% Core connections
    KC --> MM
    KC --> DE
    KC --> SC_NEW
    
    %% Diagnostic connections
    HM --> TR
    HM --> BM
    HM --> DA
    HM --> PA_NEW
    
    %% Implementation connections
    DE --> FG
    FG --> CM
    CM --> DR
    CM --> TF
    
    %% Verification connections
    CM --> CV
    CV --> TV
    TV --> BV
    BV --> RM
    
    %% ADR connections
    DE --> AM
    AM --> AG
    AM --> AT
    
    %% External connections
    PK --> GIT
    PK --> CI
    PK --> DB
    PK --> NOTIFY
    
    %% Integration with existing apps
    PK --> PC
    PK --> PW
    PK --> PA
    PK --> PS
    
    %% LiveView integration
    PW --> PK
```

## 2. Operational Mode Flow

```mermaid
stateDiagram-v2
    [*] --> Idle
    
    Idle --> Detecting : Health Check Triggered
    Detecting --> Analyzing : Issue Detected
    Detecting --> Idle : No Issues Found
    
    Analyzing --> AutoMode : Mode = AUTO
    Analyzing --> AssistMode : Mode = ASSIST
    Analyzing --> DriveMode : Mode = DRIVE
    
    state AutoMode {
        [*] --> GeneratingFix
        GeneratingFix --> ApplyingFix : Fix Generated
        GeneratingFix --> Failed : Cannot Generate Fix
        ApplyingFix --> Verifying : Fix Applied
        Verifying --> Success : Verification Passed
        Verifying --> RollingBack : Verification Failed
        RollingBack --> Failed : Rollback Complete
    }
    
    state AssistMode {
        [*] --> GeneratingFix
        GeneratingFix --> WaitingApproval : Fix Generated
        GeneratingFix --> Failed : Cannot Generate Fix
        WaitingApproval --> ApplyingFix : Approved
        WaitingApproval --> Cancelled : Rejected
        ApplyingFix --> Verifying : Fix Applied
        Verifying --> Success : Verification Passed
        Verifying --> RollingBack : Verification Failed
        RollingBack --> Failed : Rollback Complete
    }
    
    state DriveMode {
        [*] --> WaitingInput
        WaitingInput --> GeneratingOptions : User Input Received
        GeneratingOptions --> WaitingSelection : Options Generated
        WaitingSelection --> ApplyingFix : Option Selected
        ApplyingFix --> Verifying : Fix Applied
        Verifying --> Success : Verification Passed
        Verifying --> RollingBack : Verification Failed
        RollingBack --> Failed : Rollback Complete
    }
    
    Success --> CreatingADR : ADR Enabled
    Success --> Idle : ADR Disabled
    Failed --> CreatingADR : ADR Enabled
    Failed --> Idle : ADR Disabled
    Cancelled --> Idle
    
    CreatingADR --> Idle : ADR Created
```

## 3. Diagnostic System Flow

```mermaid
flowchart TD
    START([Diagnostic Cycle Start]) --> SCHEDULE{Scheduled Check?}
    
    SCHEDULE -->|Yes| HEALTH[Health Monitor]
    SCHEDULE -->|No| TRIGGER[Manual Trigger]
    TRIGGER --> HEALTH
    
    HEALTH --> BUILD[Build Monitor]
    HEALTH --> TEST[Test Runner]
    HEALTH --> DEPS[Dependency Analyzer]
    HEALTH --> PERF[Performance Analyzer]
    HEALTH --> QUALITY[Code Quality Monitor]
    
    BUILD --> BUILD_RESULT{Build OK?}
    BUILD_RESULT -->|No| BUILD_ISSUE[Build Issue Detected]
    BUILD_RESULT -->|Yes| BUILD_OK[Build Healthy]
    
    TEST --> TEST_RESULT{Tests Pass?}
    TEST_RESULT -->|No| TEST_ISSUE[Test Failure Detected]
    TEST_RESULT -->|Yes| TEST_OK[Tests Healthy]
    
    DEPS --> DEPS_RESULT{Dependencies OK?}
    DEPS_RESULT -->|No| DEPS_ISSUE[Dependency Issue Detected]
    DEPS_RESULT -->|Yes| DEPS_OK[Dependencies Healthy]
    
    PERF --> PERF_RESULT{Performance OK?}
    PERF_RESULT -->|No| PERF_ISSUE[Performance Issue Detected]
    PERF_RESULT -->|Yes| PERF_OK[Performance Healthy]
    
    QUALITY --> QUALITY_RESULT{Quality OK?}
    QUALITY_RESULT -->|No| QUALITY_ISSUE[Quality Issue Detected]
    QUALITY_RESULT -->|Yes| QUALITY_OK[Quality Healthy]
    
    BUILD_ISSUE --> AGGREGATE
    TEST_ISSUE --> AGGREGATE
    DEPS_ISSUE --> AGGREGATE
    PERF_ISSUE --> AGGREGATE
    QUALITY_ISSUE --> AGGREGATE
    
    BUILD_OK --> AGGREGATE
    TEST_OK --> AGGREGATE
    DEPS_OK --> AGGREGATE
    PERF_OK --> AGGREGATE
    QUALITY_OK --> AGGREGATE
    
    AGGREGATE[Aggregate Results] --> PRIORITIZE[Prioritize Issues]
    PRIORITIZE --> DECISION{Issues Found?}
    
    DECISION -->|Yes| KERNEL[Notify Kernel Core]
    DECISION -->|No| HEALTHY[System Healthy]
    
    KERNEL --> END([End])
    HEALTHY --> END
```

## 4. Fix Implementation Pipeline

```mermaid
sequenceDiagram
    participant KC as Kernel Core
    participant FG as Fix Generator
    participant CM as Code Modifier
    participant RM as Rollback Manager
    participant VER as Verification Pipeline
    participant GIT as Git Repository
    participant ADR as ADR Manager
    
    KC->>FG: Generate fix for issue
    FG->>FG: Analyze issue type
    FG->>FG: Select fix strategy
    FG->>KC: Return fix plan
    
    KC->>RM: Create rollback point
    RM->>GIT: Create backup commit
    RM->>RM: Backup affected files
    RM->>KC: Rollback point created
    
    KC->>CM: Apply fix plan
    CM->>CM: Modify code files
    CM->>CM: Update configurations
    CM->>KC: Changes applied
    
    KC->>VER: Verify changes
    VER->>VER: Run build validation
    VER->>VER: Run test validation
    VER->>VER: Run quality validation
    
    alt Verification Success
        VER->>KC: Verification passed
        KC->>GIT: Commit changes
        KC->>ADR: Create decision record
        ADR->>ADR: Generate ADR document
        ADR->>KC: ADR created
    else Verification Failed
        VER->>KC: Verification failed
        KC->>RM: Initiate rollback
        RM->>GIT: Reset to backup commit
        RM->>RM: Restore backed up files
        RM->>KC: Rollback completed
        KC->>ADR: Create failure record
    end
```

## 5. Database Schema Relationships

```mermaid
erDiagram
    KERNEL_OPERATIONS {
        uuid id PK
        varchar operation_id UK
        varchar operation_type
        varchar mode
        varchar status
        varchar issue_type
        text issue_description
        jsonb proposed_solution
        jsonb implementation_steps
        jsonb verification_steps
        jsonb rollback_plan
        timestamptz started_at
        timestamptz completed_at
        boolean success
        jsonb results
        boolean requires_approval
        varchar approved_by
        timestamptz approved_at
    }
    
    DECISION_RECORDS {
        uuid id PK
        integer adr_number UK
        varchar title
        varchar status
        text context
        text decision
        text consequences
        text alternatives_considered
        varchar category
        text[] tags
        text[] stakeholders
        uuid supersedes_adr_id FK
        uuid superseded_by_adr_id FK
        uuid related_operation_id FK
        varchar author
        text[] reviewers
    }
    
    DIAGNOSTIC_RESULTS {
        uuid id PK
        uuid operation_id FK
        varchar diagnostic_type
        varchar component
        varchar status
        decimal score
        jsonb details
        jsonb recommendations
        timestamptz executed_at
        integer duration_ms
    }
    
    FIX_ATTEMPTS {
        uuid id PK
        uuid operation_id FK
        integer attempt_number
        varchar fix_type
        text fix_description
        jsonb changes_made
        text[] files_modified
        boolean success
        jsonb verification_results
        jsonb error_details
        uuid rollback_point_id FK
        boolean rolled_back
    }
    
    ROLLBACK_POINTS {
        uuid id PK
        uuid operation_id FK
        varchar snapshot_type
        jsonb snapshot_data
        text description
        varchar git_commit_hash
        varchar git_branch
        jsonb backed_up_files
        varchar schema_version
        varchar migration_version
    }
    
    KERNEL_OPERATIONS ||--o{ DIAGNOSTIC_RESULTS : "has"
    KERNEL_OPERATIONS ||--o{ FIX_ATTEMPTS : "contains"
    KERNEL_OPERATIONS ||--o{ ROLLBACK_POINTS : "creates"
    KERNEL_OPERATIONS ||--o| DECISION_RECORDS : "generates"
    DECISION_RECORDS ||--o| DECISION_RECORDS : "supersedes"
    FIX_ATTEMPTS }o--|| ROLLBACK_POINTS : "uses"
```

## 6. Phoenix LiveView Integration Architecture

```mermaid
graph TB
    subgraph "Phoenix LiveView UI"
        subgraph "Kernel Dashboards"
            KD[Kernel Dashboard Live]
            KO[Kernel Operations Live]
            KDG[Kernel Diagnostics Live]
            KA[Kernel ADR Live]
            KS[Kernel Settings Live]
        end
        
        subgraph "Existing Dashboards"
            DL[Dashboard Live]
            AL[Analytics Live]
            SHL[System Health Live]
            AGL[Agent Registry Live]
        end
    end
    
    subgraph "Real-time Communication"
        PS[Phoenix PubSub]
        WS[WebSocket Connections]
        SSE[Server-Sent Events]
    end
    
    subgraph "Kernel Backend"
        KC[Kernel Core]
        HM[Health Monitor]
        OP[Operation Manager]
        ADR[ADR Manager]
    end
    
    subgraph "Data Layer"
        DB[(PostgreSQL)]
        CACHE[ETS Cache]
    end
    
    %% LiveView connections
    KD --> PS
    KO --> PS
    KDG --> PS
    KA --> PS
    KS --> PS
    
    %% PubSub connections
    PS --> WS
    PS --> SSE
    
    %% Backend to PubSub
    KC --> PS
    HM --> PS
    OP --> PS
    ADR --> PS
    
    %% Data connections
    KC --> DB
    KC --> CACHE
    HM --> DB
    OP --> DB
    ADR --> DB
    
    %% Integration with existing
    KD -.-> DL
    KDG -.-> SHL
    KO -.-> AGL
```

## 7. Agent System Integration

```mermaid
sequenceDiagram
    participant KC as Kernel Core
    participant AC as Agent Coordinator
    participant AR as Agent Registry
    participant SA as Specialized Agent
    participant AM as Agent Monitor
    
    KC->>AC: Request specialized diagnostic
    AC->>AR: Find suitable agent
    AR->>AR: Query by capabilities
    AR->>AC: Return agent list
    
    AC->>AC: Select best agent
    AC->>SA: Execute diagnostic task
    
    SA->>SA: Perform specialized analysis
    SA->>AM: Report progress
    AM->>KC: Progress update
    
    SA->>AC: Return results
    AC->>KC: Aggregated results
    
    KC->>KC: Process agent findings
    KC->>AC: Request implementation assistance
    AC->>SA: Execute fix task
    
    SA->>SA: Apply specialized fix
    SA->>AC: Return fix results
    AC->>KC: Fix completion status
```

## 8. Mix Task Integration Flow

```mermaid
flowchart LR
    subgraph "Kernel Operations"
        KC[Kernel Core]
        TR[Task Runner]
    end
    
    subgraph "Existing Mix Tasks"
        MT1[mix precommit]
        MT2[mix test.all]
        MT3[mix quality]
        MT4[mix audit]
        MT5[mix deps.update]
    end
    
    subgraph "New Kernel Mix Tasks"
        KMT1[mix kernel.diagnose]
        KMT2[mix kernel.heal]
        KMT3[mix kernel.status]
        KMT4[mix kernel.rollback]
    end
    
    subgraph "Integration Layer"
        MTR[Mix Task Runner]
        RES[Result Processor]
    end
    
    KC --> TR
    TR --> MTR
    
    MTR --> MT1
    MTR --> MT2
    MTR --> MT3
    MTR --> MT4
    MTR --> MT5
    
    MT1 --> RES
    MT2 --> RES
    MT3 --> RES
    MT4 --> RES
    MT5 --> RES
    
    RES --> KC
    
    KC --> KMT1
    KC --> KMT2
    KC --> KMT3
    KC --> KMT4
```

## 9. Telemetry and Monitoring Architecture

```mermaid
graph TB
    subgraph "Kernel Components"
        KC[Kernel Core]
        HM[Health Monitor]
        FG[Fix Generator]
        VER[Verification Pipeline]
    end
    
    subgraph "Telemetry System"
        TE[Telemetry Events]
        TM[Telemetry Metrics]
        TH[Telemetry Handlers]
    end
    
    subgraph "Monitoring Backends"
        PROM[Prometheus]
        GRAF[Grafana]
        ALERT[AlertManager]
    end
    
    subgraph "Notification Channels"
        EMAIL[Email]
        SLACK[Slack]
        PUBSUB[Phoenix PubSub]
        WEBHOOK[Webhooks]
    end
    
    subgraph "Storage"
        TSDB[(Time Series DB)]
        LOGS[(Log Storage)]
    end
    
    %% Event generation
    KC --> TE
    HM --> TE
    FG --> TE
    VER --> TE
    
    %% Telemetry processing
    TE --> TH
    TH --> TM
    TM --> PROM
    
    %% Monitoring
    PROM --> GRAF
    PROM --> ALERT
    PROM --> TSDB
    
    %% Alerting
    ALERT --> EMAIL
    ALERT --> SLACK
    ALERT --> WEBHOOK
    
    %% Real-time updates
    TH --> PUBSUB
    
    %% Logging
    KC --> LOGS
    HM --> LOGS
    FG --> LOGS
    VER --> LOGS
```

## 10. Security and Safety Architecture

```mermaid
graph TB
    subgraph "Safety Controllers"
        SC[Safety Controller]
        AC[Authorization Controller]
        VC[Validation Controller]
        RC[Rollback Controller]
    end
    
    subgraph "Security Layers"
        AUTH[Authentication]
        RBAC[Role-Based Access Control]
        AUDIT[Audit Logging]
        CRYPTO[Cryptographic Verification]
    end
    
    subgraph "Safety Mechanisms"
        RP[Rollback Points]
        BU[Backup Systems]
        VER[Verification Gates]
        LIMIT[Operation Limits]
    end
    
    subgraph "External Security"
        GIT[Git Signing]
        CI[CI/CD Security]
        VAULT[Secret Management]
    end
    
    %% Safety flow
    SC --> AC
    AC --> AUTH
    AUTH --> RBAC
    RBAC --> VC
    VC --> VER
    
    %% Security integration
    SC --> AUDIT
    AC --> CRYPTO
    VC --> LIMIT
    RC --> RP
    RC --> BU
    
    %% External integration
    SC --> GIT
    SC --> CI
    AC --> VAULT
```

These diagrams provide a comprehensive visual representation of the Prismatic Self-Healing Kernel
architecture, showing how all components interact and integrate with the existing Prismatic platform
infrastructure.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
