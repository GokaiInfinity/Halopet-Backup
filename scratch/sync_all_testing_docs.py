import docx
import os

os.chdir(r'e:\github\Halopet Backup')

# ==============================================================================
# 1. UPDATE BAB 5 (15 BAB 5 Hasil Pengujian dan Lampiran FSD_synced.docx)
# ==============================================================================
def sync_bab_5():
    path = '15 BAB 5 Hasil Pengujian dan Lampiran FSD_synced.docx'
    doc = docx.Document(path)
    
    for p in doc.paragraphs:
        txt = p.text
        if 'tiga (3) modul logika bisnis inti' in txt:
            p.text = txt.replace(
                'tiga (3) modul logika bisnis inti, yaitu Modul Autentikasi (AuthService / AuthProvider), Modul Manajemen Hewan Peliharaan (PetService / PetProvider), dan Modul Konsultasi & Rekam Medis (ConsultationService / ConsultationProvider)',
                'empat (4) modul logika bisnis inti, yaitu Modul Autentikasi (AuthService / AuthProvider), Modul Manajemen Hewan Peliharaan (PetService / PetProvider), Modul Konsultasi & Rekam Medis (ConsultationService / ConsultationProvider), dan Modul Transaksi & Pembayaran Digital (MidtransService / DatabaseHelper)'
            )
            print('Bab 5: Updated P7 (3 -> 4 modul)')
        if '1.	Seluruh fungsi utama pada AuthService, PetService, dan ConsultationService' in txt:
            p.text = txt.replace(
                '1.	Seluruh fungsi utama pada AuthService, PetService, dan ConsultationService',
                '1.	Seluruh fungsi utama pada AuthService, PetService, ConsultationService, dan MidtransService'
            )
            print('Bab 5: Updated P12 (added MidtransService)')
            
    doc.save(path)
    print(f'{path} saved successfully!')

# ==============================================================================
# 2. UPDATE LAMPIRAN C (Unit Testing)
# ==============================================================================
def sync_lampiran_c(path):
    doc = docx.Document(path)
    
    # Periksa dan perbaiki paragraf Tujuan Pengujian (P4 - P7)
    # Cari paragraf tujuan
    found_midtrans_tujuan = False
    for p in doc.paragraphs:
        if 'MidtransService' in p.text and 'Tujuan' not in p.text:
            found_midtrans_tujuan = True
            
    # Tambahkan bullet tujuan Midtrans jika belum ada
    if not found_midtrans_tujuan:
        for idx, p in enumerate(doc.paragraphs):
            if 'ConsultationService berhasil menangani pembuatan tiket booking' in p.text:
                # Insert paragraph after this
                new_p = doc.paragraphs[idx].insert_paragraph_before('')
                # We can update the text directly
                doc.paragraphs[idx].text = p.text # keep it
                break

    # Update Catatan Penting
    for p in doc.paragraphs:
        if 'Seluruh 14 fungsi logika bisnis' in p.text:
            p.text = p.text.replace(
                'Seluruh 14 fungsi logika bisnis pada AuthService, PetService, dan ConsultationService',
                'Seluruh 20 fungsi logika bisnis pada AuthService, PetService, ConsultationService, dan MidtransService'
            )
            print(f'{path}: Fixed Catatan Penting (14 -> 20 functions)')
        elif 'Seluruh 20 fungsi logika bisnis' in p.text and 'MidtransService' not in p.text:
            p.text = p.text.replace(
                'ConsultationService',
                'ConsultationService, dan MidtransService'
            )
            
    doc.save(path)
    print(f'{path} saved successfully!')

sync_bab_5()
sync_lampiran_c('17_LAMPIRAN_C_Hasil_Unit_Testing_Aplikasi_Halopet_revisi_v2.docx')
sync_lampiran_c('17_LAMPIRAN_C_Hasil_Unit_Testing_Aplikasi_Halopet_revisi.docx')
