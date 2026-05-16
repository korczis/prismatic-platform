# How Does Prismatic Ensure Multi-Tenant Security?

Multi-tenant deployments (where multiple organizations investigate simultaneously via shared Prismatic instance) require strong isolation: Company A's confidential acquisition investigations must be invisible to Company B; regulatory oversight agencies must not cross-contaminate jurisdiction data.

**Prismatic's multi-tenant security model**:

1. **Database-level isolation**: Each tenant gets isolated KuzuDB graphs. Data is never co-mingled at the storage layer. A query from Tenant A cannot read Tenant B's graph even if a vulnerability exists in application code.

2. **Cryptographic record tagging**: Every investigation record includes a cryptographic tag derived from its owning tenant's key. Decryption requires tenant-specific secrets stored in HSM (hardware security module). Even database backups are unreadable without proper key.

3. **Query-level access control**: Phoenix application layer validates that every query originates from authenticated user + applies tenant filter before executing. If user from Tenant A somehow submits query parameter "tenant_b", application rejects it before KuzuDB receives it.

4. **Row-level security policies**: KuzuDB supports row-level security (RLS) at the database layer. Policies enforce that queries automatically filter results to the requesting tenant's data.

5. **Audit logging**: Every access is logged with timestamp, user ID, tenant ID, and query type. Regulatory audit trails are separate per tenant and cryptographically signed.

6. **Encryption in transit**: All investigator-to-Prismatic communication uses TLS 1.3; all Prismatic-to-source-API communication uses TLS with certificate pinning.

**Practical multi-tenant topology**:
```
├─ Tenant A (Law Firm)
│  ├─ KuzuDB graph: 147 companies, 3,200 relationships
│  └─ Access: 6 users, role-based (senior partner, analyst, intern)
├─ Tenant B (Compliance Authority)
│  ├─ KuzuDB graph: 8,400 companies, 45k relationships
│  └─ Access: 12 users (all government employees)
└─ Tenant C (Investment Fund)
   ├─ KuzuDB graph: 92 portfolio companies, 1,200 relationships
   └─ Access: 3 users (investment committee only)
```

Each tenant's data is completely isolated; they never see each other's investigations.

**Further reading**: [Infrastructure](/architecture/) | [Security](/docs/answers/)