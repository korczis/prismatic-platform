# What Are Prismatic's Deployment Options?

Prismatic is deployed as containerized Elixir application with flexibility across infrastructure:

**Single-instance deployment (≤100 concurrent investigations)**:
- Docker container on single VM (AWS EC2, Azure VM, DigitalOcean droplet)
- Embedded KuzuDB (in-process graph database, no separate service)
- Suitable for: Law firms, single compliance teams, smaller organizations
- Setup: Docker Compose file + ENV variables + Let's Encrypt SSL
- Cost: ~$50-100/month (VM + bandwidth)

**Distributed deployment (100-10k concurrent investigations)**:
- Kubernetes cluster (EKS, AKS, on-prem) with 3+ Prismatic replicas
- Separate KuzuDB cluster with replication for high availability
- Load balancer (AWS ELB, NGINX) distributes investigator connections
- Redis for distributed session management
- Suitable for: Large enterprises, multi-tenant SaaS, government agencies
- Setup: Helm chart + PostgreSQL backup + KuzuDB cluster formation
- Cost: $500-5,000/month depending on scale

**Hybrid edge deployment**:
- Prismatic edge nodes at regional offices (branches of law firm, government field offices)
- Central Prismatic hub for cross-regional federation
- Enables investigators to work offline (investigation updates sync when connection restored)
- Suitable for: Distributed organizations, low-connectivity regions
- Setup: Zygote replication + eventually-consistent federation

**Air-gapped deployment**:
- Fully isolated Prismatic instance with no internet access
- OSINT sources restricted to internal databases or manual uploads
- Suitable for: Government agencies, classified work, jurisdiction-locked requirements
- Compliance: Meets most stringent data residency and operational security requirements

**Deployment checklist**:
- [ ] TLS certificates (Let's Encrypt or corporate PKI)
- [ ] Secret management (AWS Secrets Manager, Vault, or on-prem equivalent)
- [ ] Database backups (automatic snapshots to S3 or equivalent)
- [ ] Monitoring (Prometheus, Grafana, or DataDog for health metrics)
- [ ] Log aggregation (ELK stack or cloud provider equivalent)
- [ ] User authentication (OAuth2/OIDC, LDAP, or SAML)

**Managed deployment**:
- Prismatic offers managed cloud deployments on AWS/Azure with automated scaling, backups, security hardening
- No infrastructure management overhead; focus on investigations

**Further reading**: [Infrastructure](/architecture/) | [Getting Started](/about/)