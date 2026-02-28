# Universal Deployment Guide for Prismatic Platform

## Overview

The Prismatic Platform universal deployment system provides automated deployment to any major cloud provider or local environment with zero manual intervention, comprehensive error handling, rollback procedures, and health monitoring.

## Quick Start

### Auto-Deploy (Recommended)
```bash
# Auto-detect best provider and deploy to development
./scripts/deploy/universal-deploy.sh

# Auto-detect and deploy to production with health checks
./scripts/deploy/universal-deploy.sh auto production --verbose
```

### Provider-Specific Deployment
```bash
# AWS production deployment
./scripts/deploy/aws-deploy.sh production

# Google Cloud staging
./scripts/deploy/gcp-deploy.sh staging --verbose

# Azure development
./scripts/deploy/azure-deploy.sh development

# Fly.io production (current live)
./scripts/deploy/fly-deploy.sh production

# Local Docker development
./scripts/deploy/docker-local.sh development

# Kubernetes cluster
./scripts/deploy/kubernetes-deploy.sh production

# Vercel static site (promo)
./scripts/deploy/vercel-deploy.sh production
```

## Deployment Architecture

### Universal Master Script
The `universal-deploy.sh` script serves as the intelligent router:

1. **Auto-Detection** - Analyzes environment and configuration
2. **Provider Selection** - Chooses optimal cloud provider
3. **Validation** - Checks prerequisites and permissions
4. **Routing** - Delegates to appropriate provider script
5. **Monitoring** - Tracks deployment progress and health

### Provider Scripts
Each provider script follows a consistent pattern:

```bash
# Standard deployment flow for all providers
check_prerequisites()      # Verify tools and permissions
initialize_config()        # Set up provider-specific configuration
setup_infrastructure()     # Create networking, security, storage
build_and_deploy()        # Build images and deploy application
run_migrations()          # Execute database migrations
perform_health_checks()   # Verify deployment success
show_deployment_info()    # Display access URLs and commands
```

## Environments

### Development
- **Target**: Local development and testing
- **Providers**: Docker, Kubernetes (kind/minikube)
- **Features**: Hot reload, debug mode, test databases
- **Scaling**: Single instance, minimal resources

```bash
# Local development with full stack
./scripts/deploy/docker-local.sh development

# Kubernetes development cluster
./scripts/deploy/kubernetes-deploy.sh development
```

### Staging
- **Target**: Pre-production testing and validation
- **Providers**: All cloud providers
- **Features**: Production-like configuration, monitoring
- **Scaling**: Multi-instance, moderate resources

```bash
# Cloud staging environments
./scripts/deploy/fly-deploy.sh staging
./scripts/deploy/aws-deploy.sh staging
./scripts/deploy/gcp-deploy.sh staging
./scripts/deploy/azure-deploy.sh staging
```

### Production
- **Target**: Live production system
- **Providers**: AWS, GCP, Azure, Fly.io, Kubernetes
- **Features**: High availability, auto-scaling, monitoring
- **Scaling**: Multi-region, high-performance resources

```bash
# Production deployments with confirmation
./scripts/deploy/universal-deploy.sh fly production
./scripts/deploy/kubernetes-deploy.sh production --verbose
```

## Cloud Provider Details

### AWS (Amazon Web Services)
**Resources**: ECS Fargate, ECR, RDS PostgreSQL, Application Load Balancer, VPC

```bash
# Setup AWS credentials
aws configure
export AWS_PROFILE=prismatic

# Deploy to AWS
./scripts/deploy/aws-deploy.sh production --verbose

# Monitor deployment
aws ecs describe-services --cluster prismatic-production --services prismatic-production-service
aws logs tail /ecs/prismatic-production --follow
```

**Cost Optimization**:
- Development: t3.micro instances, single AZ
- Staging: t3.small instances, single AZ
- Production: t3.medium instances, multi-AZ, auto-scaling

### Google Cloud Platform (GCP)
**Resources**: Cloud Run, Container Registry, Cloud SQL, Cloud Load Balancer

```bash
# Setup GCP credentials
gcloud auth login
gcloud config set project prismatic-platform

# Deploy to GCP
./scripts/deploy/gcp-deploy.sh production

# Monitor deployment
gcloud run services list
gcloud run services logs tail prismatic-production --follow
```

**Features**:
- Serverless auto-scaling
- Pay-per-request pricing
- Global load balancing
- Integrated monitoring

### Microsoft Azure
**Resources**: Container Apps, Container Registry, PostgreSQL Flexible Server, Key Vault

```bash
# Setup Azure credentials
az login
az account set --subscription "Prismatic Platform"

# Deploy to Azure
./scripts/deploy/azure-deploy.sh production --verbose

# Monitor deployment
az containerapp list
az containerapp logs tail --name prismatic-production --follow
```

**Security Features**:
- Key Vault integration
- Managed identities
- Network security groups
- Private endpoints

### Fly.io (Current Production)
**Resources**: App deployment, PostgreSQL, Redis, CDN

```bash
# Setup Fly.io
fly auth login

# Deploy to Fly.io
./scripts/deploy/fly-deploy.sh production

# Monitor deployment
fly status --app prismatic-prod
fly logs --app prismatic-prod
```

**Advantages**:
- Edge deployment
- Simple configuration
- Integrated PostgreSQL
- Developer-friendly

### Kubernetes
**Resources**: Helm charts, Deployments, Services, Ingress, PVCs

```bash
# Setup kubectl and Helm
kubectl config current-context
helm repo add bitnami https://charts.bitnami.com/bitnami

# Deploy to Kubernetes
./scripts/deploy/kubernetes-deploy.sh production

# Monitor deployment
kubectl get pods -n prismatic-production
kubectl logs -f deployment/prismatic-production -n prismatic-production
```

**Enterprise Features**:
- Auto-scaling (HPA/VPA)
- Rolling updates
- Health checks
- Resource quotas
- Network policies

### Docker Local
**Resources**: Docker Compose, PostgreSQL, Redis, Meilisearch

```bash
# Local development environment
./scripts/deploy/docker-local.sh development

# Monitor services
docker-compose ps
docker-compose logs -f app
```

**Development Features**:
- Hot reload
- Volume mounting
- Service discovery
- Log aggregation

### Vercel (Static Sites)
**Resources**: CDN deployment, Domain management, Build optimization

```bash
# Setup Vercel
vercel login

# Deploy promo site
./scripts/deploy/vercel-deploy.sh production

# Monitor deployment
vercel ls
vercel logs https://prismatic-platform.vercel.app
```

**Static Site Features**:
- Global CDN
- Automatic HTTPS
- Branch previews
- Build optimization

## Configuration Management

### Environment Variables
All deployments support consistent environment configuration:

```bash
# Core Application
MIX_ENV=prod|dev|test
NODE_ENV=production|development
PHX_HOST=domain.example.com
PORT=4000
POOL_SIZE=20

# Database
DATABASE_URL=postgres://user:pass@host:port/db
DB_POOL_SIZE=20

# Cache
REDIS_URL=redis://host:port/db

# Search
MEILISEARCH_URL=http://host:port
MEILISEARCH_API_KEY=key

# Security
SECRET_KEY_BASE=64_char_secret
LIVE_VIEW_SIGNING_SALT=32_char_salt
```

### Secrets Management
Provider-specific secret storage:

- **AWS**: Secrets Manager + Parameter Store
- **GCP**: Secret Manager
- **Azure**: Key Vault
- **Kubernetes**: Secrets + Sealed Secrets
- **Docker**: Environment files (development only)

### Configuration Templates
Use provided templates as starting points:

```bash
# Copy and customize templates
cp scripts/deploy/config/aws-config.template.json aws-config.json
cp scripts/deploy/config/kubernetes-values.template.yaml values-production.yaml
cp scripts/deploy/config/docker-compose.template.yml docker-compose.yml
```

## Security Best Practices

### Network Security
- VPC/VNet isolation with private subnets
- Security groups with minimal required access
- Network policies for Kubernetes
- TLS/SSL termination at load balancer
- Web Application Firewall (WAF) where available

### Access Control
- IAM roles and policies with least privilege
- Service accounts with minimal permissions
- RBAC for Kubernetes deployments
- API authentication and authorization
- Multi-factor authentication for admin access

### Data Protection
- Encrypted data at rest
- Encrypted data in transit
- Database connection encryption
- Secrets encryption in storage
- Regular security updates

### Monitoring and Alerting
- Comprehensive logging and monitoring
- Security event detection
- Intrusion detection systems
- Vulnerability scanning
- Compliance reporting

## Monitoring and Observability

### Health Checks
All deployments include:

```bash
# Application health endpoint
curl https://app-url/health

# Database connectivity
curl https://app-url/health/deep

# External dependencies
curl https://app-url/health/external
```

### Logging
Structured logging with:

- **AWS**: CloudWatch Logs
- **GCP**: Cloud Logging
- **Azure**: Log Analytics
- **Kubernetes**: EFK/ELK stack
- **Docker**: Container logs

### Metrics
Application metrics:

- Response time and throughput
- Error rates and availability
- Resource utilization
- Database performance
- Cache hit rates
- Business metrics

### Alerting
Automated alerts for:

- Application errors and downtime
- High resource utilization
- Security incidents
- Performance degradation
- Infrastructure failures

## Troubleshooting

### Common Issues

#### Permission Errors
```bash
# AWS
aws sts get-caller-identity
aws iam simulate-principal-policy --policy-source-arn USER_ARN --action-names ACTION

# GCP
gcloud auth list
gcloud projects get-iam-policy PROJECT_ID

# Azure
az account show
az role assignment list --assignee USER_ID

# Kubernetes
kubectl auth can-i '*' '*' --as=USER
```

#### Network Connectivity
```bash
# Test external connectivity
curl -v https://api.provider.com
telnet hostname 443

# DNS resolution
nslookup hostname
dig hostname

# Port accessibility
nc -zv hostname port
```

#### Resource Conflicts
```bash
# Check existing resources
aws ec2 describe-instances --filters "Name=tag:Project,Values=prismatic-platform"
gcloud compute instances list --filter="labels.project=prismatic-platform"
az resource list --tag project=prismatic-platform
kubectl get all --all-namespaces -l project=prismatic-platform
```

#### Application Issues
```bash
# Check application logs
./scripts/deploy/universal-deploy.sh provider environment --verbose
kubectl logs -f deployment/prismatic-production
docker-compose logs -f app

# Check health endpoints
curl -v http://localhost:4000/health
curl -v https://production-url/health/deep

# Database connectivity
psql $DATABASE_URL -c "SELECT 1;"
redis-cli -u $REDIS_URL ping
```

### Debug Mode

Enable comprehensive debugging:
```bash
# Dry run mode (no actual deployment)
./scripts/deploy/universal-deploy.sh provider environment --dry-run --verbose

# Skip tests and build for faster iteration
./scripts/deploy/universal-deploy.sh provider environment --skip-tests --skip-build --verbose

# Health check debugging
./scripts/deploy/universal-deploy.sh provider environment --no-health-check --verbose
```

### Recovery Procedures

#### Rollback Deployment
```bash
# Rollback to previous version
./scripts/deploy/universal-deploy.sh provider environment --rollback

# Provider-specific rollbacks
fly releases rollback v123 --app prismatic-prod
kubectl rollout undo deployment/prismatic-production
helm rollback prismatic-production 1
```

#### Emergency Procedures
```bash
# Scale down application
kubectl scale deployment/prismatic-production --replicas=0

# Stop services
docker-compose down
fly scale count 0 --app prismatic-prod

# Database recovery
pg_dump $DATABASE_URL > backup.sql
psql $NEW_DATABASE_URL < backup.sql
```

## Performance Optimization

### Resource Sizing
Recommended resource allocation:

#### Development
- CPU: 0.5 cores
- Memory: 1GB
- Storage: 20GB

#### Staging
- CPU: 1 core
- Memory: 2GB
- Storage: 50GB

#### Production
- CPU: 2-4 cores
- Memory: 4-8GB
- Storage: 100GB+

### Scaling Configuration

#### Horizontal Pod Autoscaler (Kubernetes)
```yaml
autoscaling:
  enabled: true
  minReplicas: 3
  maxReplicas: 20
  targetCPUUtilizationPercentage: 70
  targetMemoryUtilizationPercentage: 80
```

#### ECS Auto Scaling (AWS)
```json
{
  "minCapacity": 2,
  "maxCapacity": 20,
  "targetValue": 70.0,
  "scaleOutCooldown": 300,
  "scaleInCooldown": 300
}
```

### Database Optimization

#### Connection Pooling
```elixir
config :prismatic, PrismaticStorage.Repo,
  pool_size: 20,
  queue_target: 5000,
  queue_interval: 1000
```

#### Query Optimization
```sql
-- Create indexes for frequent queries
CREATE INDEX CONCURRENTLY idx_users_email ON users(email);
CREATE INDEX CONCURRENTLY idx_events_timestamp ON events(inserted_at);

-- Analyze query performance
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM users WHERE email = 'user@example.com';
```

### CDN and Caching

#### Static Asset Caching
```elixir
# Phoenix static asset versioning
config :prismatic, PrismaticWeb.Endpoint,
  cache_static_manifest: "priv/static/cache_manifest.json"
```

#### Redis Caching
```elixir
# Application-level caching
defmodule PrismaticWeb.Cache do
  @cache_ttl 3600  # 1 hour

  def get_or_set(key, fun) do
    case Redis.get(key) do
      {:ok, nil} ->
        result = fun.()
        Redis.setex(key, @cache_ttl, result)
        result
      {:ok, cached} ->
        cached
    end
  end
end
```

## CI/CD Integration

### GitLab CI/CD
```yaml
# .gitlab-ci.yml
deploy:
  stage: deploy
  script:
    - ./scripts/deploy/universal-deploy.sh fly production
  only:
    - main
  when: manual
  environment:
    name: production
    url: https://prismatic-prod.fly.dev
```

### GitHub Actions
```yaml
# .github/workflows/deploy.yml
name: Deploy to Production
on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Deploy to Production
        run: ./scripts/deploy/universal-deploy.sh fly production
        env:
          FLY_API_TOKEN: ${{ secrets.FLY_API_TOKEN }}
```

### Deployment Strategies

#### Blue-Green Deployment
```bash
# Deploy to blue environment
./scripts/deploy/kubernetes-deploy.sh production --set image.tag=v2.0.0

# Test blue environment
curl -H "Host: blue.prismatic.com" https://load-balancer-ip/health

# Switch traffic to blue
kubectl patch service prismatic-production -p '{"spec":{"selector":{"version":"v2.0.0"}}}'
```

#### Canary Deployment
```bash
# Deploy canary with 10% traffic
helm upgrade prismatic . --set canary.enabled=true --set canary.weight=10

# Monitor canary metrics
kubectl get pods -l version=canary
prometheus-query "rate(http_requests_total[5m])"

# Promote or rollback based on metrics
helm upgrade prismatic . --set canary.weight=100  # Promote
helm rollback prismatic 1  # Rollback
```

## Cost Optimization

### Resource Management
- Use appropriate instance sizes for each environment
- Enable auto-scaling to handle traffic spikes
- Schedule non-production environments to shut down overnight
- Use spot/preemptible instances for development and staging

### Storage Optimization
- Use appropriate storage classes (SSD vs HDD)
- Enable compression for databases
- Implement data lifecycle policies
- Regular cleanup of old logs and backups

### Network Optimization
- Use CDNs for static assets
- Enable gzip compression
- Optimize database queries
- Implement caching strategies

## Support and Maintenance

### Regular Maintenance Tasks

#### Weekly
- Review deployment logs and metrics
- Update dependencies and security patches
- Run database maintenance queries
- Check backup and recovery procedures

#### Monthly
- Review resource utilization and costs
- Update deployment configurations
- Test disaster recovery procedures
- Security vulnerability scans

#### Quarterly
- Performance optimization review
- Architecture and scaling assessment
- Security audit and compliance check
- Documentation updates

### Support Resources

#### Documentation
- Provider-specific documentation links
- Platform architecture diagrams
- Runbook procedures
- Troubleshooting guides

#### Community Support
- GitHub Issues: [prismatic-platform/issues](https://github.com/korczis/prismatic-platform/issues)
- Discussions: Platform-specific forums and communities
- Stack Overflow: Tagged questions and answers

#### Professional Support
- Cloud provider support plans
- Third-party consulting services
- Platform engineering teams
- DevOps specialists

---

## Conclusion

The Prismatic Platform universal deployment system provides a comprehensive, automated solution for deploying to any cloud provider or local environment. With consistent interfaces, comprehensive error handling, and extensive monitoring, it enables reliable and efficient deployments across the entire software development lifecycle.

For additional support or questions, please refer to the platform documentation or reach out to the development team.

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)**
**Version**: 1.0.0
**Last Updated**: February 2026