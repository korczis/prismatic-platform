#!/bin/bash

# Prismatic Storage Backup Script
# Handles backup of all data sources in the Prismatic Storage system

set -euo pipefail

# Configuration
BACKUP_DIR="${BACKUP_DIR:-/backups}"
RETENTION_DAYS="${RETENTION_DAYS:-30}"
S3_BUCKET="${S3_BUCKET:-}"
ENCRYPT_BACKUPS="${ENCRYPT_BACKUPS:-true}"
GPG_RECIPIENT="${GPG_RECIPIENT:-}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

# Create backup directory
create_backup_dir() {
    local timestamp=$(date +%Y%m%d_%H%M%S)
    BACKUP_PATH="$BACKUP_DIR/$timestamp"

    mkdir -p "$BACKUP_PATH"
    log_info "Created backup directory: $BACKUP_PATH"
}

# Backup PostgreSQL database
backup_postgres() {
    log_info "Starting PostgreSQL backup..."

    local db_name="prismatic_prod"
    local backup_file="$BACKUP_PATH/postgres_${db_name}.sql"

    # Get PostgreSQL pod
    local postgres_pod=$(kubectl get pods -n prismatic -l app=postgres -o jsonpath="{.items[0].metadata.name}")

    if [ -z "$postgres_pod" ]; then
        log_error "No PostgreSQL pod found"
        return 1
    fi

    # Create database dump
    kubectl exec -n prismatic "$postgres_pod" -- pg_dump -U prismatic -d "$db_name" --verbose --no-password > "$backup_file"

    # Compress the backup
    gzip "$backup_file"

    log_success "PostgreSQL backup completed: ${backup_file}.gz"
}

# Backup Redis data
backup_redis() {
    log_info "Starting Redis backup..."

    local backup_file="$BACKUP_PATH/redis_dump.rdb"

    # Get Redis pod
    local redis_pod=$(kubectl get pods -n prismatic -l app=redis -o jsonpath="{.items[0].metadata.name}")

    if [ -z "$redis_pod" ]; then
        log_error "No Redis pod found"
        return 1
    fi

    # Force Redis to save current state
    kubectl exec -n prismatic "$redis_pod" -- redis-cli BGSAVE

    # Wait for background save to complete
    while kubectl exec -n prismatic "$redis_pod" -- redis-cli LASTSAVE | grep -q "$(kubectl exec -n prismatic "$redis_pod" -- redis-cli LASTSAVE)"; do
        sleep 1
    done

    # Copy dump file
    kubectl cp "prismatic/$redis_pod:/data/dump.rdb" "$backup_file"

    # Compress the backup
    gzip "$backup_file"

    log_success "Redis backup completed: ${backup_file}.gz"
}

# Backup Meilisearch data
backup_meilisearch() {
    log_info "Starting Meilisearch backup..."

    local backup_file="$BACKUP_PATH/meilisearch_data.tar.gz"

    # Get Meilisearch pod
    local meili_pod=$(kubectl get pods -n prismatic -l app=meilisearch -o jsonpath="{.items[0].metadata.name}")

    if [ -z "$meili_pod" ]; then
        log_error "No Meilisearch pod found"
        return 1
    fi

    # Create dump using Meilisearch API
    local dump_uid=$(kubectl exec -n prismatic "$meili_pod" -- curl -s -X POST "http://localhost:7700/dumps" -H "Authorization: Bearer $MEILI_MASTER_KEY" | jq -r '.taskUid')

    if [ "$dump_uid" = "null" ]; then
        log_error "Failed to create Meilisearch dump"
        return 1
    fi

    # Wait for dump to complete
    while true; do
        local status=$(kubectl exec -n prismatic "$meili_pod" -- curl -s "http://localhost:7700/tasks/$dump_uid" -H "Authorization: Bearer $MEILI_MASTER_KEY" | jq -r '.status')

        if [ "$status" = "succeeded" ]; then
            break
        elif [ "$status" = "failed" ]; then
            log_error "Meilisearch dump failed"
            return 1
        fi

        sleep 5
    done

    # Copy the dump file
    kubectl cp "prismatic/$meili_pod:/meili_data/dumps" "$BACKUP_PATH/meilisearch_dumps"
    tar -czf "$backup_file" -C "$BACKUP_PATH" meilisearch_dumps
    rm -rf "$BACKUP_PATH/meilisearch_dumps"

    log_success "Meilisearch backup completed: $backup_file"
}

# Backup KuzuDB data
backup_kuzu() {
    log_info "Starting KuzuDB backup..."

    local backup_file="$BACKUP_PATH/kuzu_data.tar.gz"

    # Get KuzuDB pod
    local kuzu_pod=$(kubectl get pods -n prismatic -l app=kuzu -o jsonpath="{.items[0].metadata.name}")

    if [ -z "$kuzu_pod" ]; then
        log_error "No KuzuDB pod found"
        return 1
    fi

    # Copy database files
    kubectl cp "prismatic/$kuzu_pod:/kuzu/database" "$BACKUP_PATH/kuzu_database"
    tar -czf "$backup_file" -C "$BACKUP_PATH" kuzu_database
    rm -rf "$BACKUP_PATH/kuzu_database"

    log_success "KuzuDB backup completed: $backup_file"
}

# Backup Kubernetes configurations
backup_k8s_configs() {
    log_info "Starting Kubernetes configurations backup..."

    local config_file="$BACKUP_PATH/k8s_configs.yaml"

    # Export all Prismatic resources
    {
        echo "# Prismatic Kubernetes Resources Backup"
        echo "# Generated on $(date)"
        echo "---"

        # Export namespace
        kubectl get namespace prismatic -o yaml
        echo "---"

        # Export configmaps
        kubectl get configmaps -n prismatic -o yaml
        echo "---"

        # Export secrets (without data for security)
        kubectl get secrets -n prismatic -o yaml | sed '/data:/,/type:/c\  data: {}\ntype:'
        echo "---"

        # Export services
        kubectl get services -n prismatic -o yaml
        echo "---"

        # Export deployments
        kubectl get deployments -n prismatic -o yaml
        echo "---"

        # Export statefulsets
        kubectl get statefulsets -n prismatic -o yaml
        echo "---"

        # Export ingresses
        kubectl get ingresses -n prismatic -o yaml

    } > "$config_file"

    # Compress the config backup
    gzip "$config_file"

    log_success "Kubernetes configurations backup completed: ${config_file}.gz"
}

# Encrypt backup files
encrypt_backups() {
    if [ "$ENCRYPT_BACKUPS" = "true" ] && [ -n "$GPG_RECIPIENT" ]; then
        log_info "Encrypting backup files..."

        for file in "$BACKUP_PATH"/*.gz; do
            if [ -f "$file" ]; then
                gpg --trust-model always --encrypt --recipient "$GPG_RECIPIENT" --output "${file}.gpg" "$file"
                rm "$file"
                log_info "Encrypted: $(basename "$file")"
            fi
        done

        log_success "All backup files encrypted"
    fi
}

# Upload to cloud storage
upload_to_s3() {
    if [ -n "$S3_BUCKET" ]; then
        log_info "Uploading backups to S3..."

        local s3_path="s3://$S3_BUCKET/prismatic/$(basename "$BACKUP_PATH")"

        if command -v aws &> /dev/null; then
            aws s3 cp "$BACKUP_PATH" "$s3_path" --recursive
            log_success "Backups uploaded to: $s3_path"
        else
            log_warning "AWS CLI not found, skipping S3 upload"
        fi
    fi
}

# Clean old backups
cleanup_old_backups() {
    log_info "Cleaning up old backups..."

    # Local cleanup
    find "$BACKUP_DIR" -name "20*" -type d -mtime +$RETENTION_DAYS -exec rm -rf {} \; 2>/dev/null || true

    # S3 cleanup
    if [ -n "$S3_BUCKET" ] && command -v aws &> /dev/null; then
        local cutoff_date=$(date -d "$RETENTION_DAYS days ago" +%Y%m%d)
        aws s3 ls "s3://$S3_BUCKET/prismatic/" | awk '{print $2}' | while read -r dir; do
            local dir_date=$(echo "$dir" | cut -d'_' -f1)
            if [ "$dir_date" \< "$cutoff_date" ]; then
                aws s3 rm "s3://$S3_BUCKET/prismatic/$dir" --recursive
                log_info "Removed old S3 backup: $dir"
            fi
        done
    fi

    log_success "Old backups cleaned up"
}

# Create backup manifest
create_manifest() {
    log_info "Creating backup manifest..."

    local manifest_file="$BACKUP_PATH/manifest.json"

    # Collect file information
    local manifest_data=$(cat <<EOF
{
  "backup_date": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "backup_path": "$BACKUP_PATH",
  "retention_days": $RETENTION_DAYS,
  "encrypted": $ENCRYPT_BACKUPS,
  "files": [
EOF
)

    local first=true
    for file in "$BACKUP_PATH"/*; do
        if [ -f "$file" ] && [ "$(basename "$file")" != "manifest.json" ]; then
            if [ "$first" = false ]; then
                manifest_data="$manifest_data,"
            fi
            first=false

            local file_size=$(stat -c%s "$file")
            local file_hash=$(sha256sum "$file" | awk '{print $1}')

            manifest_data="$manifest_data
    {
      \"name\": \"$(basename "$file")\",
      \"size\": $file_size,
      \"sha256\": \"$file_hash\"
    }"
        fi
    done

    manifest_data="$manifest_data
  ]
}"

    echo "$manifest_data" > "$manifest_file"

    log_success "Backup manifest created: $manifest_file"
}

# Verify backup integrity
verify_backups() {
    log_info "Verifying backup integrity..."

    local manifest_file="$BACKUP_PATH/manifest.json"

    if [ ! -f "$manifest_file" ]; then
        log_error "Manifest file not found"
        return 1
    fi

    # Verify each file against manifest
    local files=$(jq -r '.files[].name' "$manifest_file")

    while read -r filename; do
        local file_path="$BACKUP_PATH/$filename"

        if [ ! -f "$file_path" ]; then
            log_error "File not found: $filename"
            return 1
        fi

        local expected_hash=$(jq -r ".files[] | select(.name == \"$filename\") | .sha256" "$manifest_file")
        local actual_hash=$(sha256sum "$file_path" | awk '{print $1}')

        if [ "$expected_hash" != "$actual_hash" ]; then
            log_error "Hash mismatch for file: $filename"
            return 1
        fi

        log_info "Verified: $filename"
    done <<< "$files"

    log_success "All backup files verified successfully"
}

# Send notification
send_notification() {
    local status="$1"
    local message="$2"

    # Slack notification (if webhook URL is set)
    if [ -n "${SLACK_WEBHOOK_URL:-}" ]; then
        local color="good"
        [ "$status" = "error" ] && color="danger"

        curl -X POST -H 'Content-type: application/json' \
            --data "{\"attachments\":[{\"color\":\"$color\",\"title\":\"Prismatic Backup $status\",\"text\":\"$message\"}]}" \
            "$SLACK_WEBHOOK_URL" || true
    fi

    # Email notification (if configured)
    if [ -n "${EMAIL_RECIPIENT:-}" ] && command -v mail &> /dev/null; then
        echo "$message" | mail -s "Prismatic Backup $status" "$EMAIL_RECIPIENT" || true
    fi
}

# Main backup function
main() {
    local start_time=$(date +%s)

    log_info "Starting Prismatic Storage backup..."

    # Check prerequisites
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl is not installed"
        exit 1
    fi

    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi

    # Create backup directory
    create_backup_dir

    # Perform backups
    local success=true

    backup_postgres || success=false
    backup_redis || success=false
    backup_meilisearch || success=false
    backup_kuzu || success=false
    backup_k8s_configs || success=false

    if [ "$success" = true ]; then
        # Create manifest and verify
        create_manifest
        verify_backups

        # Encrypt if configured
        encrypt_backups

        # Upload to cloud storage
        upload_to_s3

        # Clean old backups
        cleanup_old_backups

        local end_time=$(date +%s)
        local duration=$((end_time - start_time))

        log_success "Backup completed successfully in ${duration} seconds"
        send_notification "success" "Backup completed successfully in ${duration} seconds. Location: $BACKUP_PATH"
    else
        log_error "Backup failed"
        send_notification "error" "Backup failed. Check logs for details."
        exit 1
    fi
}

# Handle command line arguments
case "${1:-backup}" in
    "backup")
        main
        ;;
    "verify")
        if [ -z "${2:-}" ]; then
            log_error "Please specify backup path to verify"
            exit 1
        fi
        BACKUP_PATH="$2"
        verify_backups
        ;;
    "cleanup")
        cleanup_old_backups
        ;;
    *)
        echo "Usage: $0 [backup|verify|cleanup] [backup_path]"
        echo ""
        echo "Commands:"
        echo "  backup  - Perform full backup (default)"
        echo "  verify  - Verify backup integrity"
        echo "  cleanup - Clean old backups"
        echo ""
        echo "Environment variables:"
        echo "  BACKUP_DIR=/backups"
        echo "  RETENTION_DAYS=30"
        echo "  S3_BUCKET=your-backup-bucket"
        echo "  ENCRYPT_BACKUPS=true"
        echo "  GPG_RECIPIENT=backup@yourdomain.com"
        echo "  SLACK_WEBHOOK_URL=https://hooks.slack.com/..."
        echo "  EMAIL_RECIPIENT=admin@yourdomain.com"
        exit 1
        ;;
esac