#!/bin/bash

set -u
cd "$(dirname "$0")" || exit 1
source scripts/lib.sh

exec 9>"$LOG_DIR/.pipeline.lock"
if ! flock -n 9; then
    log WARN "Pipeline masih berjalan, run ini dilewati."
    exit 0
fi

MULAI=$(date +%s)

jalankan() {
    local nama="$1" t0 rc
    t0=$(date +%s)
    "scripts/$nama"
    rc=$?
    echo "$(date '+%F %T') $nama rc=$rc durasi=$(( $(date +%s) - t0 ))s" >> "$RESOURCE_LOG"
    return $rc
}

selesai() {
    local hasil="$1" ket="$2" durasi
    durasi=$(( $(date +%s) - MULAI ))
    {
        echo "--- snapshot $(date '+%F %T') ---"
        top -bn1 | head -5
        ps -u "$(id -un)" -o pid,%cpu,%mem,rss,etime,cmd --sort=-%cpu | head -6
    } >> "$RESOURCE_LOG"
    status "$hasil" "$ket (durasi ${durasi}s)"
    jalankan 05_dashboard.sh || log WARN "Dashboard gagal diperbarui"
    log INFO "===== Pipeline selesai: $hasil ====="
}

log INFO "===== Pipeline mulai (run $TGL $JAM) ====="

jalankan ingest.sh || { selesai GAGAL "Tahap ingest gagal"; exit 1; }
jalankan clean.sh  || { selesai GAGAL "Tahap cleaning gagal"; exit 1; }

peringatan=""
jalankan archive.sh || peringatan+=" arsip gagal;"
jalankan backup.sh  || peringatan+=" backup gagal;"

if [[ -n "$peringatan" ]]; then
    selesai PERINGATAN "Data diperbarui, tetapi:$peringatan"
else
    selesai SUKSES "Semua tahap berhasil"
fi