#!/bin/bash

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$BASE_DIR/config/pipeline.conf"

umask 027   


export TGL="${TGL:-$(date +%F)}"
export JAM="${JAM:-$(date +%H%M)}"

DATA_DIR="$BASE_DIR/data"
RAW_DIR="$DATA_DIR/raw/$TGL"
CLEAN_DIR="$DATA_DIR/clean/$TGL"
ARCHIVE_DIR="$DATA_DIR/archive"
LOG_DIR="$BASE_DIR/logs"

LOG_FILE="$LOG_DIR/pipeline.log"
STATUS_FILE="$LOG_DIR/status.txt"
RESOURCE_LOG="$LOG_DIR/resource.log"

HASIL_TMP="$RAW_DIR/hasil_${JAM}.tmp"         
CSV="$CLEAN_DIR/data_${JAM}.csv"
RINGKASAN="$CLEAN_DIR/ringkasan_${JAM}.txt"
LATEST_CSV="$DATA_DIR/clean/latest.csv"
LATEST_RINGKASAN="$DATA_DIR/clean/latest_ringkasan.txt"

mkdir -p "$RAW_DIR" "$CLEAN_DIR" "$ARCHIVE_DIR" "$LOG_DIR"

log() {
    local level="$1"
    shift
    printf '%s [%s] %s\n' "$(date '+%F %T')" "$level" "$*" | tee -a "$LOG_FILE"
}

status() {
    printf '%s|%s|%s\n' "$(date '+%F %T')" "$1" "$2" > "$STATUS_FILE"
}