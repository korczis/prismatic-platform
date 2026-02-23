# Universal Deployment Configuration Templates

This directory contains configuration templates and supporting files for the universal deployment scripts.

## Overview

The universal deployment system provides automated deployment to any major cloud provider or local environment with zero manual intervention, comprehensive error handling, and rollback procedures.

## Deployment Scripts

| Script | Provider | Description |
|--------|----------|-------------|
| `universal-deploy.sh` | Master | Auto-detects environment and routes to appropriate provider |
| `aws-deploy.sh` | AWS | ECS/ECR/RDS deployment with VPC and security |
| `gcp-deploy.sh` | Google Cloud | Cloud Run/SQL deployment with IAM and networking |
| `azure-deploy.sh` | Microsoft Azure | Container Apps/PostgreSQL with Key Vault |
| `fly-deploy.sh` | Fly.io | Enhanced deployment with scaling and monitoring |
| `docker-local.sh` | Docker | Local development with full service stack |
| `kubernetes-deploy.sh` | Kubernetes | Helm-based deployment with auto-scaling |
| `vercel-deploy.sh` | Vercel | Static site deployment with CDN |

## Usage Patterns

### Quick Start
```bash
# Auto-detect and deploy to development
./scripts/deploy/universal-deploy.sh

# Deploy to specific provider and environment
./scripts/deploy/universal-deploy.sh aws production
./scripts/deploy/universal-deploy.sh gcp staging --verbose
./scripts/deploy/universal-deploy.sh docker development --dry-run
```

### Environment-Specific
```bash
# Development (local)
./scripts/deploy/docker-local.sh development

# Staging (cloud)
./scripts/deploy/fly-deploy.sh staging
./scripts/deploy/aws-deploy.sh staging --verbose

# Production (with confirmations)
./scripts/deploy/universal-deploy.sh fly production
./scripts/deploy/kubernetes-deploy.sh production --verbose
```

### Maintenance Operations
```bash
# Health checks
./scripts/deploy/universal-deploy.sh fly production --no-health-check

# Rollback
./scripts/deploy/universal-deploy.sh aws production --rollback

# Cleanup
./scripts/deploy/docker-local.sh development --rollback
```

## Configuration Files

### AWS Configuration
- `aws-config.template.json` - AWS resource configuration template
- `aws-secrets.template.env` - Required AWS secrets template
- `aws-policies.json` - Required IAM policies

### GCP Configuration
- `gcp-config.template.yaml` - Google Cloud configuration template
- `gcp-secrets.template.env` - Required GCP secrets template
- `cloudbuild.yaml` - Cloud Build configuration

### Azure Configuration
- `azure-config.template.json` - Azure resource configuration template
- `azure-secrets.template.env` - Required Azure secrets template
- `azure-pipelines.yml` - Azure DevOps pipeline

### Kubernetes Configuration
- `helm-values-*.yaml` - Environment-specific Helm values
- `ingress-config.yaml` - Ingress controller configuration
- `monitoring-config.yaml` - Monitoring and observability

### Docker Configuration
- `docker-compose.*.yml` - Environment-specific Docker Compose files
- `Dockerfile.dev` - Development Docker image
- `docker-healthcheck.sh` - Container health check script

## Security Configuration

### Secrets Management
Each provider uses its native secrets management:
- AWS: Secrets Manager + Parameter Store
- GCP: Secret Manager
- Azure: Key Vault
- Kubernetes: Secrets + Sealed Secrets
- Docker: Environment files (development only)

### Network Security
- VPC/VNet configuration with private subnets
- Security groups with minimal required access
- Network policies for Kubernetes
- TLS/SSL termination at load balancer

### Access Control
- IAM roles with least privilege
- Service accounts with minimal permissions
- RBAC for Kubernetes deployments
- API authentication and authorization

## Monitoring and Observability

### Health Checks
All deployments include comprehensive health monitoring:
- Application health endpoints (`/health`)
- Database connectivity checks
- External service connectivity
- Performance metrics collection

### Logging
Centralized logging configuration:
- Structured JSON logging
- Log aggregation and indexing
- Error tracking and alerting
- Performance monitoring

### Metrics
Application and infrastructure metrics:
- Response time and throughput
- Error rates and availability
- Resource utilization
- Business metrics

## Integration with `/quickstart`

The deployment scripts are designed to integrate seamlessly with the `/quickstart` command:

```bash
# From quickstart command
/quickstart complete senior backend

# This can trigger:
./scripts/deploy/universal-deploy.sh docker development --skip-tests
```

### QuickStart Integration Points
1. **Environment Detection** - Auto-selects appropriate provider
2. **Dependency Management** - Ensures prerequisites are met
3. **Configuration Generation** - Creates environment-specific configs
4. **Health Validation** - Verifies successful deployment
5. **Developer Guidance** - Provides next steps and documentation

## Troubleshooting

### Common Issues

**Permission Errors**
```bash
# AWS
aws sts get-caller-identity
aws iam get-user

# GCP
gcloud auth list
gcloud projects get-iam-policy PROJECT_ID

# Azure
az account show
az role assignment list --assignee USER_ID
```

**Network Issues**
```bash
# Check connectivity
curl -I https://api.provider.com
telnet hostname 443

# DNS resolution
nslookup hostname
dig hostname
```

**Resource Conflicts**
```bash
# Check existing resources
aws ec2 describe-instances
gcloud compute instances list
az vm list
kubectl get pods --all-namespaces
```

### Debug Mode
Enable verbose logging and debug output:
```bash
./scripts/deploy/universal-deploy.sh provider environment --verbose --dry-run
```

## Contributing

### Adding New Providers
1. Create `{provider}-deploy.sh` script following the established pattern
2. Add provider detection logic to `universal-deploy.sh`
3. Create configuration templates in `config/`
4. Add documentation and examples
5. Test with all three environments (development, staging, production)

### Script Requirements
All deployment scripts must include:
- Comprehensive error handling with cleanup
- Dry-run mode for testing
- Health checks and verification
- Rollback capabilities
- Verbose logging option
- Help documentation
- Integration points for quickstart

### Testing
```bash
# Test all scripts with dry-run
for script in scripts/deploy/*-deploy.sh; do
  echo "Testing $script..."
  $script development --dry-run
done

# Test universal routing
./scripts/deploy/universal-deploy.sh auto development --dry-run --verbose
```

## Support

For deployment issues:
1. Check prerequisites with `--dry-run --verbose`
2. Review logs in `.claude/deploy-logs/`
3. Verify configuration templates
4. Test connectivity to target provider
5. Check permissions and access rights

For provider-specific issues:
- AWS: Check CloudFormation/CloudTrail
- GCP: Check Cloud Build/Cloud Logging
- Azure: Check Activity Log/Resource Health
- Kubernetes: Check pod/event logs
- Docker: Check container logs and status