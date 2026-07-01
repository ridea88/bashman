#!/bin/bash

# Path file penyimpanan koleksi JSON
COLLECTION_FILE="/home/$(whoami)/.bashman_collection.json"

# Inisialisasi file JSON jika belum ada
if [ ! -s "$COLLECTION_FILE" ]; then
    echo "[]" > "$COLLECTION_FILE"
fi

# Pastikan jq sudah terinstal
if ! command -v jq &> /dev/null; then
    echo "Error: 'jq' belum terinstal di sistem Anda. Silakan install dulu (sudo apt install jq)."
    exit 1
fi

while true
do
    clear 
    echo "======================================="
    echo "   BASHMAN - Mini Postman di Terminal  "
    echo "======================================="
    
    # MENU UTAMA UTK KOLEKSI ATAU REQUEST BARU
    echo "Menu Utama:"
    echo "1) Buat Request Baru"
    echo "2) Lihat & Jalankan dari Koleksi"
    echo "3) Keluar"
    read -p "Pilih menu (1-3): " MAIN_MENU

    if [ "$MAIN_MENU" == "3" ]; then
        echo "Terima kasih telah menggunakan BashMan! Sampai jumpa."
        exit 0
    fi

    # JIKA MEMILIH LIHAT KOLEKSI
    if [ "$MAIN_MENU" == "2" ]; then
        clear
        echo "======================================="
        echo "          DAFTAR KOLEKSI ANDA          "
        echo "======================================="
        
        # Cek apakah koleksi kosong 
        TOTAL_COLL=$(jq '. | length' "$COLLECTION_FILE" 2>/dev/null)
        
        
        if [[ ! "$TOTAL_COLL" =~ ^[0-9]+$ ]]; then
            TOTAL_COLL=0
        fi

        if [ "$TOTAL_COLL" -eq 0 ]; then
            echo "Koleksi Anda masih kosong!"
            echo "---------------------------------------"
            read -n 1 -s -r -p "Tekan tombol apa saja untuk kembali..."
            continue
        fi
        # Tampilkan daftar koleksi dengan format rapi
        jq -r 'keys[] as $i | "\($i+1)) [\(.[$i].method)] - \(.[$i].name) (\(.[$i].url))"' "$COLLECTION_FILE"
        echo "$((TOTAL_COLL+1))) Kembali ke Menu Utama"
        echo "---------------------------------------"
        read -p "Pilih request untuk dijalankan: " COLL_CHOICE

        if [ "$COLL_CHOICE" -gt "$TOTAL_COLL" ] || [ "$COLL_CHOICE" -lt 1 ]; then
            continue
        fi

        # Ambil data dari JSON berdasarkan indeks yang dipilih
        IDX=$((COLL_CHOICE-1))
        METHOD=$(jq -r ".[$IDX].method" "$COLLECTION_FILE")
        URL=$(jq -r ".[$IDX].url" "$COLLECTION_FILE")
        
        echo "Menggunakan konfigurasi dari koleksi..."
    else
        # JIKA MEMILIH REQUEST BARU (ALUR LAMA)
        clear
        echo "Pilih HTTP Method:"
        options=("GET" "POST" "PUT" "DELETE")
        METHOD=""
        select OPT in "${options[@]}"
        do
            case $OPT in
                "GET"|"POST"|"PUT"|"DELETE") METHOD=$OPT; break;;
                *) echo "Pilihan tidak valid";;
            esac
        done

        echo "---------------------------------------"
        while true; do
            read -p "Masukkan URL Endpoint: " URL
            if [ -z "$URL" ] || [[ "$URL" =~ ^[0-9]+$ ]]; then
                echo "❌ URL tidak valid!"
            else
                break
            fi
        done
    fi

    # ALUR PENGISIAN PARAMETER & EKSEKUSI (BERLAKU UTK BARU & KOLEKSI)
    read -p "Masukkan Bearer Token (Kosongkan jika tidak ada): " TOKEN

    DATA=""
    if [ "$METHOD" == "POST" ] || [ "$METHOD" == "PUT" ]; then
        echo "---------------------------------------"
        read -p "Masukkan Data JSON: " DATA
    fi

    echo "---------------------------------------"
    echo "Mengirim Request... Silakan Tunggu."
    echo "---------------------------------------"

    CURL_CMD="curl -s --max-time 5 -X $METHOD \"$URL\""
    CURL_CMD="$CURL_CMD -H \"Content-Type: application/json\""

    if [ -n "$TOKEN" ]; then CURL_CMD="$CURL_CMD -H \"Authorization: Bearer $TOKEN\""; fi
    if [ -n "$DATA" ]; then CURL_CMD="$CURL_CMD -d '$DATA'"; fi

    echo "Respon dari Server:"
    echo "---------------------------------------"
    RESPON=$(eval $CURL_CMD)
    
    if [ -z "$RESPON" ]; then
        echo "❌ Gagal terhubung ke server!"
    else
        echo "$RESPON" | jq . 2>/dev/null || echo "$RESPON"
    fi

    # Cek jika URL mengandung kata 'login' dan respon mengandung token
    if [[ "$URL" == *"login"* ]]; then
        # Ambil token dari respon menggunakan jq
        EXTRACTED_TOKEN=$(echo "$RESPON" | jq -r '.token' 2>/dev/null)
        
        # Jika token ditemukan dan tidak bernilai 'null'
        if [ -n "$EXTRACTED_TOKEN" ] && [ "$EXTRACTED_TOKEN" != "null" ]; then
            # Simpan token ke file sementara agar bisa dipakai di request berikutnya
            echo "$EXTRACTED_TOKEN" > /tmp/bashman_current_token
            echo "---------------------------------------"
            echo "💾 [BashMan Info]: Token login terdeteksi dan disimpan otomatis!"
        fi
    fi
    echo "---------------------------------------"

    # PENAWARAN UNTUK MENYIMPAN KE KOLEKSI (Hanya muncul jika ini request baru)
    if [ "$MAIN_MENU" == "1" ]; then
        read -p "Apakah Anda ingin menyimpan request ini ke Koleksi? (y/n): " SAVE_CHOICE
        if [ "$SAVE_CHOICE" == "y" ] || [ "$SAVE_CHOICE" == "Y" ]; then
            read -p "Masukkan nama untuk request ini (misal: Cek Versi API): " REQ_NAME
            
            # Tambahkan objek baru ke dalam file JSON menggunakan jq
            NEW_REQ=$(jq -n --arg name "$REQ_NAME" --arg method "$METHOD" --arg url "$URL" '{name: $name, method: $method, url: $url}')
            jq ". += [$NEW_REQ]" "$COLLECTION_FILE" > "$COLLECTION_FILE.tmp" && mv "$COLLECTION_FILE.tmp" "$COLLECTION_FILE"
            
            echo "✅ Request berhasil disimpan ke koleksi!"
            echo "---------------------------------------"
        fi
    fi

    read -n 1 -s -r -p "Tekan tombol apa saja di keyboard untuk melanjutkan..."
done
