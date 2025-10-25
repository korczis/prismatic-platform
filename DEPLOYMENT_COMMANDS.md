# Production Deployment Commands Reference

**Quick Reference Guide** for deploying Prismatic Platform to production environments.

---

## Table of Contents

1. [Pre-Deployment Setup](#pre-deployment-setup)
2. [Fly.io Deployment](#flyio-deployment)
3. [Docker Deployment](#docker-deployment)
4. [VPS Deployment](#vps-deployment)
5. [Database Operations](#database-operations)
6. [Health Checks](#health-checks)
7. [Troubleshooting](#troubleshooting)
8. [Emergency Procedures](#emergency-procedures)

---

## Pre-Deployment Setup

### Generate Production Secrets

```bash
# Generate all required secrets at once
SECRET_KEY_BASE=$(mix phx.gen.secret)
JWT_SECRET=$(mix phx.gen.secret)
MCP_TOKEN=$(mix phx.gen.secret)

# Display for verification
echo "SECRET_KEY_BASE=$SECRET_KEY_BASE"
echo "JWT_SECRET=$JWT_SECRET"
echo "MCP_TOKEN=$MCP_TOKEN"

# Save to .env file (DO NOT COMMIT)
cat > .env.production <<EOF
SECRET_KEY_BASE=$SECRET_KEY_BASE
JWT_SECRET=$JWT_SECRET
MCP_TOKEN=$MCP_TOKEN
DATABASE_URL=postgresql://user:password@host:5432/prismatic_prod
MAILGUN_API_KEY=your_mailgun_key
MAILGUN_DOMAIN=prismatic.app
DB_POOL_SIZE=15
EOF
```

### Local Production Build Test

```bash
# Test production build locally
MIX_ENV=prod mix deps.get --only prod
MIX_ENV=prod mix compile --warnings-as-errors
MIX_ENV=prod mix assets.deploy
MIX_ENV=prod mix phx.digest

# Create release
MIX_ENV=prod mix release

# Test release locally
_build/prod/rel/prismatic/bin/prismatic start
```

### Database Verification

```bash
# Check migration status
mix ecto.migrations

# Verify all migrations applied
psql $DATABASE_URL -c "SELECT version FROM schema_migrations ORDER BY version DESC LIMIT 5;"

# Count critical tables
psql $DATABASE_URL -c "SELECT 'users' as table_name, COUNT(*) as count FROM users
UNION ALL SELECT 'users_tokens', COUNT(*) FROM users_tokens
UNION ALL SELECT 'contact_inquiries', COUNT(*) FROM contact_inquiries;"
```

---

## Fly.io Deployment

### Initial Setup

```bash
# Install flyctl CLI
curl -L https://fly.io/install.sh | sh

# Add to PATH (if not automatic)
export PATH="$HOME/.fly/bin:$PATH"

# Verify installation
fly version

# Login to Fly.io
fly auth login

# Create new app (first time only)
fly launch --name prismatic-prod --region sjc

# Or use existing app
fly apps list
```

### Configure Secrets

```bash
# Set all secrets at once
fly secrets set \
  SECRET_KEY_BASE="$(mix phx.gen.secret)" \
  JWT_SECRET="$(mix phx.gen.secret)" \
  MCP_TOKEN="$(mix phx.gen.secret)" \
  DATABASE_URL="postgresql://user:password@host:5432/prismatic_prod" \
  MAILGUN_API_KEY="your_key" \
  MAILGUN_DOMAIN="prismatic.app" \
  DB_POOL_SIZE="15"

# Verify secrets are set
fly secrets list

# Update individual secret
fly secrets set MAILGUN_API_KEY="new_key"

# Remove secret
fly secrets unset OLD_SECRET_NAME
```

### Database Setup (Fly Postgres)

```bash
# Create Postgres cluster
fly postgres create --name prismatic-db --region sjc

# Attach database to app
fly postgres attach prismatic-db --app prismatic-prod

# Get database URL
fly postgres connect -a prismatic-db
\conninfo
\q

# Or get from secrets
fly secrets list | grep DATABASE_URL
```

### Deploy Application

```bash
# Deploy from current directory
fly deploy

# Deploy with specific Dockerfile
fly deploy --dockerfile Dockerfile.production

# Deploy with build-time args
fly deploy --build-arg MIX_ENV=prod

# Force rebuild
fly deploy --no-cache

# Deploy to specific region
fly deploy --region sjc

# Deploy with specific instance count
fly scale count 2 --region sjc
```

### Run Migrations

```bash
# SSH into app and run migrations
fly ssh console -C "bin/prismatic eval 'Prismatic.Release.migrate()'"

# Or run in IEx session
fly ssh console
> Prismatic.Release.migrate()

# Run specific migration
fly ssh console -C "bin/prismatic eval 'Ecto.Migrator.run(Prismatic.Repo, \"priv/repo/migrations\", :up, step: 1)'"
```

### Monitoring

```bash
# Check app status
fly status

# View logs (follow mode)
fly logs

# View logs for specific instance
fly logs --instance <instance-id>

# View last 100 lines
fly logs -n 100

# Filter logs
fly logs | grep ERROR
fly logs | grep "User registered"

# Open app in browser
fly open

# Check app health
curl https://prismatic-prod.fly.dev/health
```

### Scaling

```bash
# Scale instances
fly scale count 3

# Scale to specific regions
fly scale count 2 --region sjc
fly scale count 1 --region lhr

# Scale VM size
fly scale vm shared-cpu-1x
fly scale vm dedicated-cpu-1x
fly scale vm dedicated-cpu-2x

# Check current scaling
fly scale show

# Autoscaling
fly autoscale set min=2 max=10
fly autoscale show
```

### Rollback

```bash
# List releases
fly releases

# Rollback to previous release
fly releases rollback

# Rollback to specific version
fly releases rollback v5

# Check rollback status
fly status
```

---

## Docker Deployment

### Build Image

```bash
# Build for production
docker build -t prismatic:latest .

# Build with specific Dockerfile
docker build -f Dockerfile.production -t prismatic:prod .

# Build with build args
docker build --build-arg MIX_ENV=prod -t prismatic:latest .

# Build without cache
docker build --no-cache -t prismatic:latest .

# Multi-platform build
docker buildx build --platform linux/amd64,linux/arm64 -t prismatic:latest .

# Tag for registry
docker tag prismatic:latest registry.example.com/prismatic:v1.0.0
```

### Run Container

```bash
# Run with environment variables
docker run -d \
  --name prismatic \
  --restart unless-stopped \
  -p 4000:4000 \
  -e SECRET_KEY_BASE="$SECRET_KEY_BASE" \
  -e JWT_SECRET="$JWT_SECRET" \
  -e MCP_TOKEN="$MCP_TOKEN" \
  -e DATABASE_URL="$DATABASE_URL" \
  -e MAILGUN_API_KEY="$MAILGUN_API_KEY" \
  -e MAILGUN_DOMAIN="prismatic.app" \
  -e DB_POOL_SIZE="15" \
  -e PHX_HOST="prismatic.app" \
  -e PORT="4000" \
  prismatic:latest

# Run with env file
docker run -d \
  --name prismatic \
  --restart unless-stopped \
  -p 4000:4000 \
  --env-file .env.production \
  prismatic:latest

# Run with mounted volumes
docker run -d \
  --name prismatic \
  -p 4000:4000 \
  -v /opt/prismatic/uploads:/app/uploads \
  -v /opt/prismatic/logs:/app/logs \
  --env-file .env.production \
  prismatic:latest
```

### Database Migration

```bash
# Run migrations in running container
docker exec prismatic bin/prismatic eval "Prismatic.Release.migrate()"

# Run migrations in new container
docker run --rm \
  --env-file .env.production \
  prismatic:latest \
  bin/prismatic eval "Prismatic.Release.migrate()"
```

### Container Management

```bash
# Check container status
docker ps | grep prismatic

# View logs
docker logs prismatic

# Follow logs
docker logs -f prismatic

# View last 100 lines
docker logs --tail 100 prismatic

# Stop container
docker stop prismatic

# Start container
docker start prismatic

# Restart container
docker restart prismatic

# Remove container
docker rm -f prismatic

# Execute command in running container
docker exec -it prismatic bin/prismatic remote

# Shell access
docker exec -it prismatic /bin/sh
```

### Docker Compose

```yaml
# docker-compose.yml
version: '3.8'

services:
  prismatic:
    image: prismatic:latest
    build: .
    restart: unless-stopped
    ports:
      - "4000:4000"
    environment:
      - SECRET_KEY_BASE=${SECRET_KEY_BASE}
      - JWT_SECRET=${JWT_SECRET}
      - MCP_TOKEN=${MCP_TOKEN}
      - DATABASE_URL=${DATABASE_URL}
      - MAILGUN_API_KEY=${MAILGUN_API_KEY}
      - MAILGUN_DOMAIN=prismatic.app
      - PHX_HOST=prismatic.app
    depends_on:
      - db
    volumes:
      - ./uploads:/app/uploads
      - ./logs:/app/logs

  db:
    image: postgres:14
    restart: unless-stopped
    environment:
      - POSTGRES_USER=prismatic
      - POSTGRES_PASSWORD=secret
      - POSTGRES_DB=prismatic_prod
    volumes:
      - postgres_data:/var/lib/postgresql/data
    ports:
      - "5432:5432"

volumes:
  postgres_data:
```

```bash
# Start all services
docker-compose up -d

# View logs
docker-compose logs -f

# Run migrations
docker-compose exec prismatic bin/prismatic eval "Prismatic.Release.migrate()"

# Stop all services
docker-compose down

# Stop and remove volumes
docker-compose down -v
```

---

## VPS Deployment

### System Setup (Ubuntu/Debian)

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install dependencies
sudo apt install -y \
  build-essential \
  git \
  curl \
  postgresql-client \
  nginx \
  certbot \
  python3-certbot-nginx

# Install Erlang and Elixir
wget https://packages.erlang-solutions.com/erlang-solutions_2.0_all.deb
sudo dpkg -i erlang-solutions_2.0_all.deb
sudo apt update
sudo apt install -y esl-erlang elixir

# Verify installations
elixir --version
psql --version
```

### Application Setup

```bash
# Create app user
sudo useradd -m -s /bin/bash prismatic
sudo su - prismatic

# Clone repository
git clone https://github.com/your-org/prismatic-platform.git
cd prismatic-platform

# Checkout production branch
git checkout main

# Install dependencies
mix local.hex --force
mix local.rebar --force
mix deps.get --only prod

# Compile
MIX_ENV=prod mix compile

# Build assets
MIX_ENV=prod mix assets.deploy

# Create release
MIX_ENV=prod mix release
```

### Environment Configuration

```bash
# Create environment file
sudo mkdir -p /etc/prismatic
sudo nano /etc/prismatic/prismatic.env

# Add configuration
SECRET_KEY_BASE=<secret>
JWT_SECRET=<secret>
MCP_TOKEN=<secret>
DATABASE_URL=postgresql://user:password@localhost:5432/prismatic_prod
MAILGUN_API_KEY=<key>
MAILGUN_DOMAIN=prismatic.app
PHX_HOST=prismatic.app
PORT=4000
DB_POOL_SIZE=15

# Secure file
sudo chmod 600 /etc/prismatic/prismatic.env
sudo chown prismatic:prismatic /etc/prismatic/prismatic.env
```

### Systemd Service

```bash
# Create service file
sudo nano /etc/systemd/system/prismatic.service
```

```ini
[Unit]
Description=Prismatic Platform
After=network.target postgresql.service

[Service]
Type=simple
User=prismatic
Group=prismatic
WorkingDirectory=/home/prismatic/prismatic-platform
EnvironmentFile=/etc/prismatic/prismatic.env
ExecStart=/home/prismatic/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/home/prismatic/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop
Restart=on-failure
RestartSec=10
StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic

[Install]
WantedBy=multi-user.target
```

```bash
# Reload systemd
sudo systemctl daemon-reload

# Enable service
sudo systemctl enable prismatic

# Start service
sudo systemctl start prismatic

# Check status
sudo systemctl status prismatic

# View logs
sudo journalctl -u prismatic -f
```

### Nginx Configuration

```bash
# Create nginx config
sudo nano /etc/nginx/sites-available/prismatic
```

```nginx
upstream prismatic {
    server 127.0.0.1:4000;
}

server {
    listen 80;
    listen [::]:80;
    server_name prismatic.app www.prismatic.app;

    location ~ /.well-known/acme-challenge {
        allow all;
        root /var/www/html;
    }

    location / {
        return 301 https://$host$request_uri;
    }
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name prismatic.app www.prismatic.app;

    # SSL configuration (managed by certbot)
    ssl_certificate /etc/letsencrypt/live/prismatic.app/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/prismatic.app/privkey.pem;
    ssl_session_timeout 1d;
    ssl_session_cache shared:SSL:50m;
    ssl_session_tickets off;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers 'ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256';
    ssl_prefer_server_ciphers off;

    # Proxy settings
    location / {
        proxy_pass http://prismatic;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 90;
    }

    # Static files
    location ~* ^.+\.(jpg|jpeg|gif|png|ico|css|js|svg|woff|woff2|ttf|eot)$ {
        proxy_pass http://prismatic;
        proxy_cache_valid 200 1y;
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
}
```

```bash
# Enable site
sudo ln -s /etc/nginx/sites-available/prismatic /etc/nginx/sites-enabled/

# Test configuration
sudo nginx -t

# Reload nginx
sudo systemctl reload nginx

# Get SSL certificate
sudo certbot --nginx -d prismatic.app -d www.prismatic.app
```

### Deployment Updates

```bash
# As prismatic user
cd /home/prismatic/prismatic-platform

# Pull latest code
git pull origin main

# Update dependencies
MIX_ENV=prod mix deps.get --only prod

# Recompile
MIX_ENV=prod mix compile

# Rebuild assets
MIX_ENV=prod mix assets.deploy

# Create new release
MIX_ENV=prod mix release --overwrite

# Restart service
sudo systemctl restart prismatic

# Check status
sudo systemctl status prismatic
```

---

## Database Operations

### Backup

```bash
# Full database backup
pg_dump $DATABASE_URL > prismatic_backup_$(date +%Y%m%d_%H%M%S).sql

# Compressed backup
pg_dump $DATABASE_URL | gzip > prismatic_backup_$(date +%Y%m%d_%H%M%S).sql.gz

# Schema only
pg_dump --schema-only $DATABASE_URL > schema_backup.sql

# Data only
pg_dump --data-only $DATABASE_URL > data_backup.sql

# Specific tables
pg_dump -t users -t contact_inquiries $DATABASE_URL > critical_tables.sql

# Automated daily backups
cat > /home/prismatic/backup.sh <<'EOF'
#!/bin/bash
BACKUP_DIR="/home/prismatic/backups"
DATE=$(date +%Y%m%d_%H%M%S)
pg_dump $DATABASE_URL | gzip > $BACKUP_DIR/prismatic_$DATE.sql.gz
# Keep only last 7 days
find $BACKUP_DIR -name "prismatic_*.sql.gz" -mtime +7 -delete
EOF

chmod +x /home/prismatic/backup.sh

# Add to crontab (daily at 2 AM)
crontab -e
0 2 * * * /home/prismatic/backup.sh
```

### Restore

```bash
# Restore from backup
psql $DATABASE_URL < prismatic_backup.sql

# Restore compressed backup
gunzip -c prismatic_backup.sql.gz | psql $DATABASE_URL

# Restore to new database
createdb prismatic_restore
psql postgresql://user:pass@host:5432/prismatic_restore < backup.sql
```

### Migrations

```bash
# Check migration status
mix ecto.migrations

# Run pending migrations
mix ecto.migrate

# Rollback last migration
mix ecto.rollback

# Rollback to specific version
mix ecto.rollback --to 20251023071726

# Run specific migration
mix ecto.migrate --to 20251023112423

# Create new migration
mix ecto.gen.migration add_new_feature
```

---

## Health Checks

### Application Health

```bash
# HTTP health check
curl https://prismatic.app/health

# With timeout
curl --max-time 5 https://prismatic.app/health

# Check all routes
curl -s https://prismatic.app/
curl -s https://prismatic.app/users/register
curl -s https://prismatic.app/users/log_in
curl -s https://prismatic.app/contact

# Check response time
curl -w "@-" -o /dev/null -s https://prismatic.app <<'EOF'
HTTP Status: %{http_code}
Time Total: %{time_total}s
Time Connect: %{time_connect}s
Time Start Transfer: %{time_starttransfer}s
EOF
```

### Database Health

```bash
# Connection test
psql $DATABASE_URL -c "SELECT 1;"

# Check active connections
psql $DATABASE_URL -c "SELECT count(*) FROM pg_stat_activity;"

# Check table sizes
psql $DATABASE_URL -c "SELECT tablename, pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size FROM pg_tables WHERE schemaname = 'public' ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC LIMIT 10;"

# Check slow queries
psql $DATABASE_URL -c "SELECT query, calls, total_time, mean_time FROM pg_stat_statements ORDER BY mean_time DESC LIMIT 10;"
```

### System Health

```bash
# Process status
ps aux | grep beam

# Memory usage
free -h

# Disk usage
df -h

# CPU usage
top -b -n 1 | head -20

# Open file descriptors
lsof -p $(pgrep beam.smp) | wc -l

# Network connections
netstat -an | grep :4000 | wc -l
```

---

## Troubleshooting

### Application Logs

```bash
# Fly.io logs
fly logs
fly logs | grep ERROR
fly logs | grep "User registered"

# Docker logs
docker logs prismatic
docker logs -f prismatic | grep ERROR

# Systemd logs
sudo journalctl -u prismatic -f
sudo journalctl -u prismatic --since "1 hour ago"
sudo journalctl -u prismatic | grep ERROR
```

### Common Issues

#### Port Already in Use

```bash
# Find process using port 4000
lsof -ti:4000

# Kill process
kill -9 $(lsof -ti:4000)

# Or use specific PID
lsof -i:4000
kill -9 <PID>
```

#### Database Connection Errors

```bash
# Test connection
psql $DATABASE_URL -c "SELECT 1;"

# Check pg_hba.conf
sudo cat /etc/postgresql/14/main/pg_hba.conf

# Check PostgreSQL status
sudo systemctl status postgresql

# Restart PostgreSQL
sudo systemctl restart postgresql
```

#### Memory Issues

```bash
# Check memory usage
free -h
ps aux | grep beam.smp | awk '{print $4, $11}'

# Restart application
sudo systemctl restart prismatic

# Increase swap (if needed)
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

#### SSL Certificate Issues

```bash
# Renew certificate
sudo certbot renew

# Force renewal
sudo certbot renew --force-renewal

# Test renewal
sudo certbot renew --dry-run

# Check certificate expiry
sudo certbot certificates
```

---

## Emergency Procedures

### Emergency Rollback (Fly.io)

```bash
# Quick rollback to previous version
fly releases rollback

# Check status
fly status
fly logs | tail -50
```

### Emergency Rollback (Docker)

```bash
# Stop current container
docker stop prismatic

# Start previous version
docker run -d \
  --name prismatic \
  --env-file .env.production \
  -p 4000:4000 \
  prismatic:v1.0.0

# Check logs
docker logs -f prismatic
```

### Emergency Rollback (VPS)

```bash
# Stop service
sudo systemctl stop prismatic

# Checkout previous version
cd /home/prismatic/prismatic-platform
git log --oneline -10
git checkout <previous-commit>

# Rebuild
MIX_ENV=prod mix deps.get
MIX_ENV=prod mix compile
MIX_ENV=prod mix release --overwrite

# Start service
sudo systemctl start prismatic
```

### Emergency Database Restore

```bash
# Stop application
sudo systemctl stop prismatic  # or fly apps stop, docker stop

# Drop current database
dropdb prismatic_prod

# Create fresh database
createdb prismatic_prod

# Restore from backup
psql prismatic_prod < /path/to/backup.sql

# Run migrations
mix ecto.migrate

# Restart application
sudo systemctl start prismatic
```

### Emergency Hotfix

```bash
# Create hotfix branch
git checkout -b hotfix/critical-fix main

# Make fix
# ... edit files ...

# Commit
git add .
git commit -m "HOTFIX: Critical bug fix"

# Push
git push origin hotfix/critical-fix

# Deploy immediately
fly deploy  # or docker build && docker run, or systemctl restart
```

---

## Security Checklist

- [ ] All secrets generated and secured
- [ ] SSL/TLS enabled with valid certificate
- [ ] Database credentials are strong (16+ chars)
- [ ] Firewall configured (only 80, 443, 22 open)
- [ ] SSH key-based authentication (no password)
- [ ] Regular automated backups configured
- [ ] Log rotation configured
- [ ] Application running as non-root user
- [ ] Environment files have correct permissions (600)
- [ ] Security headers configured (HSTS, CSP)
- [ ] Rate limiting enabled
- [ ] CSRF protection enabled

---

## Maintenance Schedule

### Daily

- [ ] Check application logs for errors
- [ ] Verify backup completion
- [ ] Check disk space usage
- [ ] Monitor response times

### Weekly

- [ ] Review database performance
- [ ] Check for dependency updates
- [ ] Review security advisories
- [ ] Test backup restoration

### Monthly

- [ ] Update system packages
- [ ] Review and rotate logs
- [ ] Performance optimization review
- [ ] Security audit

---

_Last Updated: 2025-10-23_
_Version: 1.0.0_
