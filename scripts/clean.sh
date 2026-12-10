#!/bin/bash

set -u
source "$(dirname "$0")/lib.sh"

if [[ ! -s "$HASIL_TMP" ]]; then
    log ERROR "File hasil ingest tidak ada/kosong: $HASIL_TMP"
    exit 1
fi


olah_csv() {
    {
        echo "waktu,kecamatan,adm4,latitude,longitude,suhu,kelembapan,pm2_5,pm10,us_aqi,hujan_mm,awan_persen,kode_cuaca,status_cuaca,status_suhu,status_kelembapan,kondisi_udara"

        awk 'BEGIN { FS = OFS = "," }
        {
            # Kolom numerik (suhu s.d. kode_cuaca) yang bukan angka -> kosong
            for (i = 6; i <= 13; i++)
                if ($i != "" && $i !~ /^-?[0-9]+(\.[0-9]+)?$/) $i = ""

            suhu = $6
            hum  = $7
            aqi  = $10

            # Status cuaca langsung dari BMKG (weather_desc)
            if ($14 == "") $14 = "Tidak ada data"

            # Klasifikasi suhu
            if (suhu == "")       st = "Tidak ada data"
            else if (suhu < 24)   st = "Sejuk"
            else if (suhu <= 30)  st = "Normal"
            else if (suhu <= 35)  st = "Panas"
            else                  st = "Sangat Panas"

            # Klasifikasi kelembapan
            if (hum == "")        sk = "Tidak ada data"
            else if (hum < 60)    sk = "Kering"
            else if (hum <= 80)   sk = "Normal"
            else                  sk = "Lembap"

            # Klasifikasi kualitas udara (US AQI)
            if (aqi == "")        ku = "Tidak ada data"
            else if (aqi <= 50)   ku = "Baik"
            else if (aqi <= 100)  ku = "Sedang"
            else if (aqi <= 150)  ku = "Tidak Sehat (Sensitif)"
            else if (aqi <= 200)  ku = "Tidak Sehat"
            else if (aqi <= 300)  ku = "Sangat Tidak Sehat"
            else                  ku = "Berbahaya"

            print $0, st, sk, ku
        }' "$HASIL_TMP"
    } > "$CSV"

    log INFO "CSV bersih dibuat: $CSV"
}

buat_ringkasan() {
    local alog="$RAW_DIR/apache_access_${JAM}.log"

    {
        echo "Ringkasan data run $TGL ${JAM:0:2}:${JAM:2:2}"
        echo "Jumlah kecamatan : $(tail -n +2 "$CSV" | wc -l)"

        awk -F, 'NR > 1 && $6 != "" {
            v = $6 + 0; s += v; n++
            if (n == 1 || v < min) min = v
            if (n == 1 || v > max) max = v
        }
        END { if (n) printf "Suhu rata-rata   : %.1f C (min %s, max %s)\n", s / n, min, max }' "$CSV"

        awk -F, 'NR > 1 && $7 != "" { s += $7; n++ }
        END { if (n) printf "Kelembapan rata2 : %.1f %%\n", s / n }' "$CSV"

        echo "AQI tertinggi    : $(tail -n +2 "$CSV" | awk -F, '$10 != ""' \
            | sort -t, -k10,10 -nr | head -1 | awk -F, '{print $2 " (AQI " $10 ")"}')"

        echo
        echo "Sebaran status cuaca:"
        tail -n +2 "$CSV" | cut -d, -f14 | sort | uniq -c | sort -nr

        echo
        echo "Sebaran kualitas udara:"
        tail -n +2 "$CSV" | cut -d, -f17 | sort | uniq -c | sort -nr

        if [[ -s "$alog" ]]; then
            echo
            echo "Akses web server hari ini : $(wc -l < "$alog") request"
            echo "Unduhan CSV dashboard     : $(grep -c 'latest\.csv' "$alog")"
            echo "Top 3 IP pengakses:"
            awk '{print $1}' "$alog" | sort | uniq -c | sort -nr | head -3
        fi
    } > "$RINGKASAN"

    log INFO "Ringkasan dibuat: $RINGKASAN"
}


perbarui_latest() {
    ln -sfn "$TGL/data_${JAM}.csv" "$LATEST_CSV"
    ln -sfn "$TGL/ringkasan_${JAM}.txt" "$LATEST_RINGKASAN"
}

olah_csv
buat_ringkasan
perbarui_latest
rm -f "$HASIL_TMP"