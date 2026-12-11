#!/bin/bash
# =====================================================================
# 04_backup.sh
# Tahap 3: Backup data bersih & arsip ke user/VM lain via rsync + SSH key
# =====================================================================

set -u
source "$(dirname "$0")/lib.sh"

if [[ ! -f "$SSH_KEY" ]]; then
    log WARN "SSH key tidak ditemukan ($SSH_KEY), backup dilewati."
    exit 1
fi

if rsync -az --timeout=30 --exclude='latest*' \
        -e "ssh -i $SSH_KEY -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10" \
        --rsync-path="mkdir -p $BACKUP_DIR && rsync" \
        "$DATA_DIR/clean" "$DATA_DIR/archive" \
        "$BACKUP_USER@$BACKUP_HOST:$BACKUP_DIR/" >> "$LOG_FILE" 2>&1; then
    log INFO "Backup OK -> $BACKUP_USER@$BACKUP_HOST:$BACKUP_DIR"
else
    log ERROR "Backup rsync gagal (kode $?)"
    exit 1
fi
