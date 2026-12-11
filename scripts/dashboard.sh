#!/bin/bash
# =====================================================================
# 05_dashboard.sh
# Tahap 4: Generate dashboard HTML dari template web/dashboard.template.html
#          Placeholder __XXX__ di template diganti dengan data terbaru,
#          lalu hasilnya ditulis ke $WEB_DIR/index.html (disajikan Apache).
#
# Keluaran ($WEB_DIR):
#   - index.html                  dashboard (data CSV tertanam di dalamnya)
#   - data/latest.csv             CSV bersih terbaru (tombol "Unduh CSV")
#   - data/latest_ringkasan.txt   ringkasan statistik (tombol "Ringkasan")
# =====================================================================

set -u
source "$(dirname "$0")/lib.sh"

TEMPLATE="$BASE_DIR/web/dashboard.template.html"

if [[ ! -f "$TEMPLATE" ]]; then
    log ERROR "Template dashboard tidak ditemukan: $TEMPLATE"
    exit 1
fi
if ! mkdir -p "$WEB_DIR/data" 2>/dev/null; then
    log ERROR "Tidak bisa menulis ke $WEB_DIR"
    exit 1
fi

# Buang karakter yang bisa merusak HTML/JavaScript saat disisipkan
bersih() { printf '%s' "$1" | tr -d '`$<>\\&|'; }

# --- Status kesehatan pipeline (ditulis run_pipeline.sh) ---
st_waktu="-" st_status="BELUM ADA" st_ket="Pipeline belum pernah selesai dijalankan"
if [[ -f "$STATUS_FILE" ]]; then
    IFS='|' read -r st_waktu st_status st_ket < "$STATUS_FILE"
fi
case "$st_status" in
    SUKSES)     st_dot="bg-emerald-500" ;;
    PERINGATAN) st_dot="bg-amber-500" ;;
    GAGAL)      st_dot="bg-rose-500" ;;
    *)          st_dot="bg-slate-400" ;;
esac

# --- Data terbaru ---
csv_tmp=$(mktemp)
waktu_data="-" jumlah=0 csv_name="belum ada data"
if [[ -e "$LATEST_CSV" ]]; then
    cp -L "$LATEST_CSV" "$WEB_DIR/data/latest.csv"
    cp -L "$LATEST_RINGKASAN" "$WEB_DIR/data/latest_ringkasan.txt" 2>/dev/null
    tr -d '`$<>\\&' < "$LATEST_CSV" > "$csv_tmp"
    waktu_data=$(awk -F, 'NR == 2 { print $1; exit }' "$LATEST_CSV")
    jumlah=$(( $(wc -l < "$LATEST_CSV") - 1 ))
    csv_name=$(basename "$(readlink -f "$LATEST_CSV")")
else
    log WARN "Belum ada CSV terbaru, dashboard dibuat tanpa data"
fi

# --- Isi template ---
tmp_html=$(mktemp "$WEB_DIR/.index.XXXXXX")

awk -v st="$(bersih "$st_status")" -v ket="$(bersih "$st_ket")" \
    -v dot="$st_dot" -v wrun="$(bersih "$st_waktu")" \
    -v wdata="$(bersih "$waktu_data")" -v jml="$jumlah" \
    -v nama="$(bersih "$csv_name")" '
    # ganti semua kemunculan ph dengan val (tanpa regex, aman untuk isi apa pun)
    function rep(s, ph, val,    i, out) {
        out = ""
        while ((i = index(s, ph)) > 0) {
            out = out substr(s, 1, i - 1) val
            s = substr(s, i + length(ph))
        }
        return out s
    }
    FILENAME == ARGV[1] { csv = csv (csv == "" ? "" : "\n") $0; next }
    {
        line = $0
        line = rep(line, "__CSV_DATA__", csv)
        line = rep(line, "__CSV_NAME__", nama)
        line = rep(line, "__STATUS_DOT__", dot)
        line = rep(line, "__STATUS_KET__", ket)
        line = rep(line, "__STATUS__", st)
        line = rep(line, "__WAKTU_RUN__", wrun)
        line = rep(line, "__WAKTU_DATA__", wdata)
        line = rep(line, "__JUMLAH_KEC__", jml)
        print line
    }' "$csv_tmp" "$TEMPLATE" > "$tmp_html"

rm -f "$csv_tmp"
chmod 640 "$tmp_html"
mv "$tmp_html" "$WEB_DIR/index.html"
log INFO "Dashboard diperbarui: $WEB_DIR/index.html ($jumlah kecamatan, data $waktu_data)"