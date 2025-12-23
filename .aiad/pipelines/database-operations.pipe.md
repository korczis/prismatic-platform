# Database Operations Pipeline

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Safe database migration, backup, and optimization workflow**

```pipeline-spec yaml
pipeline-spec:
  id: database-operations
  name: Database Operations Pipeline
  version: 1.0.0
  description: Safe database schema evolution with backup, migration, validation, and optimization
  category: infrastructure
  priority: P0

  stages:
    - id: pre_migration_validation
      name: Pre-Migration Validation
      agent: database-core-specialist
      duration: 10-20min
      dependencies: []
      quality_gates:
        - Migration scripts validated
        - Schema changes reviewed
        - Performance impact assessed
        - Dependencies identified
      outputs:
        - validation_report
        - migration_plan

    - id: backup_execution
      name: Database Backup
      agent: backup-restore-specialist
      duration: 15-30min
      dependencies: [pre_migration_validation]
      quality_gates:
        - Backup completed successfully
        - Backup verified
        - Backup size reasonable
        - Restore tested
      outputs:
        - backup_file
        - backup_verification_report

    - id: schema_migration
      name: Schema Migration
      agent: database-migration-specialist
      duration: 20-60min
      dependencies: [backup_execution]
      quality_gates:
        - Migration executed successfully
        - Zero downtime maintained
        - Data integrity preserved
        - Rollback script generated
      outputs:
        - migration_report
        - rollback_script

    - id: data_integrity_check
      name: Data Integrity Validation
      agent: data-integrity-specialist
      duration: 10-20min
      dependencies: [schema_migration]
      quality_gates:
        - All constraints validated
        - Referential integrity verified
        - No data corruption detected
        - Data quality metrics met
      outputs:
        - integrity_report
        - validation_results

    - id: performance_optimization
      name: Performance Optimization
      agent: database-performance-specialist
      duration: 15-30min
      dependencies: [data_integrity_check]
      quality_gates:
        - Query performance optimized
        - Indexes created/updated
        - Statistics refreshed
        - Performance within SLA
      outputs:
        - optimization_report
        - performance_metrics

    - id: replication_sync
      name: Replication Synchronization
      agent: replication-specialist
      duration: 10-20min
      dependencies: [performance_optimization]
      quality_gates:
        - Replication lag minimal
        - All replicas synchronized
        - Replication health verified
        - Failover tested
      outputs:
        - replication_report
        - sync_status

  success_criteria:
    - Migration completed successfully
    - Zero data loss
    - Performance within SLA
    - All replicas synchronized
    - Rollback capability verified

  rollback_strategy:
    automatic: false
    triggers:
      - data_integrity_failure
      - performance_degradation
      - replication_failure
    agent: database-migration-specialist

  duration:
    estimated: 80-180min
    parallel_optimized: 80-180min

  related:
    commands:
      - /migrate-db
      - /backup
      - /deploy
    agents:
      - database-core-specialist
      - backup-restore-specialist
      - database-migration-specialist
      - data-integrity-specialist
      - database-performance-specialist
      - replication-specialist
    pipelines:
      - deployment
```

## Overview

The Database Operations Pipeline orchestrates safe database schema evolution through validation, backup, migration, integrity checking, optimization, and replication synchronization.

## Pipeline Stages

### 1. Pre-Migration Validation (10-20min)

Validates migration safety:
- Migration script syntax
- Schema change impact
- Performance implications
- Dependency analysis

**Quality Gates:**
- All migration scripts valid
- Impact assessment complete
- Dependencies identified
- Rollback strategy defined

### 2. Database Backup (15-30min)

Creates verified backup:
- Full database backup
- Backup verification
- Restore capability test
- Backup storage confirmation

**Quality Gates:**
- Backup completed successfully
- Backup integrity verified
- Restore procedure tested
- Backup accessible

### 3. Schema Migration (20-60min)

Executes zero-downtime migration:
- Schema changes application
- Data migration execution
- Index creation/modification
- Rollback script generation

**Quality Gates:**
- Migration successful
- Zero downtime maintained
- Data integrity preserved
- Rollback capability confirmed

### 4. Data Integrity Check (10-20min)

Validates data consistency:
- Constraint validation
- Referential integrity
- Data quality checks
- Corruption detection

**Quality Gates:**
- All constraints valid
- Referential integrity maintained
- No corruption detected
- Data quality acceptable

### 5. Performance Optimization (15-30min)

Optimizes database performance:
- Query optimization
- Index optimization
- Statistics refresh
- Cache warming

**Quality Gates:**
- Query performance optimal
- Indexes effective
- Statistics current
- Performance within SLA

### 6. Replication Synchronization (10-20min)

Synchronizes replicas:
- Replication lag check
- Replica synchronization
- Health validation
- Failover testing

**Quality Gates:**
- Replication lag minimal
- All replicas synchronized
- Health checks passing
- Failover capability verified

## Rollback Strategy

Manual rollback with automatic triggers:

**Rollback Triggers:**
- Data integrity failures
- Performance degradation
- Replication failures
- Critical errors

**Rollback Process:**
1. Stop migration
2. Execute rollback script
3. Restore from backup if needed
4. Validate data integrity
5. Verify system health

## Success Criteria

- ✅ Migration completed successfully
- ✅ Zero data loss or corruption
- ✅ Performance within SLA
- ✅ All replicas synchronized
- ✅ Rollback capability verified

## Best Practices

1. **Always backup first** - Never migrate without verified backup
2. **Test in staging** - Validate migration in staging environment
3. **Monitor continuously** - Watch performance metrics during migration
4. **Use transactions** - Ensure atomicity where possible
5. **Plan rollback** - Have rollback strategy ready

## Usage

```bash
/migrate-db up 20251113
```

## Metadata

- **Created**: 2025-11-13
- **Wave**: 5 (Infrastructure & Operations Layer)
- **Status**: Production Ready
- **Last Updated**: 2025-11-13
