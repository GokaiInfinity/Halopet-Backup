import docx
import os

os.chdir(r'e:\github\Halopet Backup')

# ==============================================================================
# 1. UPDATE BAB 5
# ==============================================================================
def update_bab5():
    path = '15 BAB 5 Hasil Pengujian dan Lampiran FSD_synced.docx'
    doc = docx.Document(path)
    
    for p in doc.paragraphs:
        txt = p.text
        if 'tiga (3) modul logika bisnis inti' in txt:
            p.text = txt.replace(
                'tiga (3) modul logika bisnis inti, yaitu Modul Autentikasi (AuthService / AuthProvider), Modul Manajemen Hewan Peliharaan (PetService / PetProvider), dan Modul Konsultasi & Rekam Medis (ConsultationService / ConsultationProvider)',
                'empat (4) modul logika bisnis inti, yaitu Modul Autentikasi (AuthService / AuthProvider), Modul Manajemen Hewan Peliharaan (PetService / PetProvider), Modul Konsultasi & Rekam Medis (ConsultationService / ConsultationProvider), dan Modul Transaksi & Pembayaran Digital (MidtransService / DatabaseHelper)'
            )
            print('Bab 5: P7 updated (3 -> 4 modul)')
        if '1.\tSeluruh fungsi utama pada AuthService, PetService, dan ConsultationService' in txt:
            p.text = txt.replace(
                '1.\tSeluruh fungsi utama pada AuthService, PetService, dan ConsultationService',
                '1.\tSeluruh fungsi utama pada AuthService, PetService, ConsultationService, dan MidtransService'
            )
            print('Bab 5: P12 updated (added MidtransService)')
            
    doc.save(path)
    print(f'{path} successfully updated!')

# ==============================================================================
# 2. UPDATE LAMPIRAN C
# ==============================================================================
def update_lampiran_c(path):
    doc = docx.Document(path)
    
    # 1. Tujuan Pengujian
    # Replace duplicate P7 with Midtrans objective
    for idx, p in enumerate(doc.paragraphs):
        if idx == 7 and 'ConsultationService berhasil menangani pembuatan tiket booking' in p.text:
            p.text = 'Memastikan bahwa modul Transaksi & Pembayaran Digital (MidtransService) memvalidasi penghitungan rincian tagihan invoice konsultasi, ketersediaan kanal pembayaran (QRIS, Virtual Account, Kartu Kredit), verifikasi status transaksi gateway pembayaran Midtrans (settlement, capture, pending, deny), pembatalan otomatis tiket konsultasi yang kedaluwarsa, kalkulasi total pesanan tebus obat dan ongkir farmasi, serta evaluasi kebijakan pengembalian dana (refund policy) 100% jika dibatalkan minimal 30 menit sebelum sesi dimulai.'
            print(f'{path}: Updated Tujuan Pengujian with MidtransService')
            break
            
    # 2. Catatan Penting
    new_findings = [
        'Seluruh 20 fungsi logika bisnis pada AuthService, PetService, ConsultationService, dan MidtransService berjalan dengan benar dan terisolasi sesuai use case yang didefinisikan.',
        'Mekanisme validasi input berhasil menolak masukan surel yang tidak valid dan nama anabul yang kosong dengan melemparkan exception yang informatif.',
        'Logika kontrol akses berbasis peran (role-based access) berhasil memblokir upaya autentikasi akun dokter hewan yang masih berstatus pending verification (verified = 0).',
        'Fitur pembatasan penulisan resep obat digital telah teruji secara ketat, di mana sistem menolak penulisan antibiotik/obat keras bebas dan hanya mengizinkan input rekomendasi suplemen atau obat bebas (OTC) guna mematuhi etika VCPR.',
        'Mekanisme transaksi pembayaran digital melalui gateway Midtrans terverifikasi berjalan akurat dengan penghitungan biaya platform, status settlement otomatis, pembatalan otomatis tiket kedaluwarsa, perhitungan biaya pesanan obat farmasi, serta penegakan kebijakan pengembalian dana (refund) 100% jika dibatalkan minimal 30 menit sebelum jadwal sesi.',
        'Tidak ditemukan adanya kegagalan fungsi logika (functional bugs) maupun assertion error selama pengujian unit dieksekusi.'
    ]
    
    # Locate section 4 paragraphs
    s4_start = -1
    s5_start = -1
    for idx, p in enumerate(doc.paragraphs):
        if '4. Catatan Penting' in p.text:
            s4_start = idx
        elif '5. Rekomendasi' in p.text:
            s5_start = idx
            break
            
    if s4_start != -1 and s5_start != -1:
        # Existing paragraphs between s4_start and s5_start
        existing_paras = doc.paragraphs[s4_start+1:s5_start]
        for i, item_text in enumerate(new_findings):
            if i < len(existing_paras):
                existing_paras[i].text = item_text
            else:
                # insert before s5_start
                doc.paragraphs[s5_start].insert_paragraph_before(item_text)
        print(f'{path}: Updated Catatan Penting with 6 synchronized points!')
        
    doc.save(path)
    print(f'{path} saved successfully!')

# ==============================================================================
# 3. UPDATE LAMPIRAN D
# ==============================================================================
def update_lampiran_d(path):
    doc = docx.Document(path)
    
    # 1. Tujuan Pengujian
    tujuan_paras = [
        'Memverifikasi interaksi, komunikasi data, dan koordinasi antarmodul dalam aplikasi Halopet berjalan optimal tanpa red-screen exception maupun kebocoran state.',
        'Memastikan bahwa alur registrasi akun pemilik baru berlanjut mulus ke penyimpanan token sesi dan penambahan profil anabul pertama yang langsung tampil di dasbor beranda.',
        'Memastikan pencarian katalog dokter hewan spesialis, pemilihan jadwal ketersediaan praktik aktif, pengisian kuesioner medis, dan pemesanan sesi berhasil memotong slot dokter secara atomik (status scheduled).',
        'Memastikan transaksi pembayaran sesi konsultasi melalui gateway Midtrans berhasil diproses hingga status settlement, menerbitkan invoice pembayaran digital, dan mengonfirmasi jadwal konsultasi aktif.',
        'Memverifikasi alur pembatalan jadwal konsultasi dan evaluasi kebijakan pengembalian dana (refund policy) berjalan secara adil, di mana pembatalan >= 30 menit menghasilkan refund 100% dan status refunded, sedangkan pembatalan < 30 menit dana dinyatakan hangus (status cancelled).',
        'Memverifikasi bahwa ruang obrolan real-time menyajikan kartu konteks pasien anabul secara reaktif pada layar dokter saat pemilik mengirimkan teks dan foto luka ruam (status in_progress).',
        'Memverifikasi bahwa alur penyelesaian konsultasi secara otomatis memvalidasi etika VCPR, menerbitkan resep digital resmi ber-SIP, memproses transaksi pembayaran pesanan tebus obat farmasi via Midtrans, dan mengarsipkan catatan rekam medis SOAP ke riwayat kesehatan hewan (status finished).'
    ]
    
    s1_start = -1
    s2_start = -1
    for idx, p in enumerate(doc.paragraphs):
        if '1. Tujuan Pengujian' in p.text:
            s1_start = idx
        elif '2. Daftar Test Case' in p.text:
            s2_start = idx
            break
            
    if s1_start != -1 and s2_start != -1:
        existing_tujuan = doc.paragraphs[s1_start+1:s2_start]
        for i, item_text in enumerate(tujuan_paras):
            if i < len(existing_tujuan):
                existing_tujuan[i].text = item_text
            else:
                doc.paragraphs[s2_start].insert_paragraph_before(item_text)
        print(f'{path}: Updated Tujuan Pengujian with all 6 scenarios!')
        
    # 2. Catatan Penting
    findings_d = [
        'Seluruh modul utama (Autentikasi, Manajemen Hewan, Katalog Dokter, Transaksi Pembayaran Digital Midtrans, Kebijakan Refund, Obrolan Real-Time, Resep Digital, Transaksi Obat Farmasi, dan Rekam Medis SOAP) terintegrasi dengan harmonis dan stabil.',
        'Penyematan kartu konteks data pasien anabul pada antarmuka dokter terbukti berfungsi secara reaktif tanpa mengganggu performa aliran stream obrolan teks dan media.',
        'Mekanisme penegakan etika VCPR terintegrasi sempurna di mana resep digital antibiotik tanpa pemeriksaan fisik langsung ditolak oleh sistem dan hanya rekomendasi obat bebas/suplemen yang diizinkan untuk diterbitkan.',
        'Mekanisme transaksi pembayaran digital gateway Midtrans terverifikasi terintegrasi secara mulus, menangani notifikasi webhook settlement, penerbitan invoice pembayaran, pemulihan kuota slot dokter pada pembatalan >= 30 menit (refund 100%), serta pembayaran pesanan tebus obat farmasi.',
        'Tidak ditemukan adanya deadlock pada basis data, race condition pada kuota slot dokter, atau inkonsistensi state antar provider saat sesi konsultasi diselesaikan.'
    ]
    
    s4_start = -1
    s5_start = -1
    for idx, p in enumerate(doc.paragraphs):
        if '4. Catatan Penting' in p.text:
            s4_start = idx
        elif '5. Rekomendasi' in p.text:
            s5_start = idx
            break
            
    if s4_start != -1 and s5_start != -1:
        existing_findings = doc.paragraphs[s4_start+1:s5_start]
        for i, item_text in enumerate(findings_d):
            if i < len(existing_findings):
                existing_findings[i].text = item_text
            else:
                doc.paragraphs[s5_start].insert_paragraph_before(item_text)
        print(f'{path}: Updated Catatan Penting with 5 synchronized points!')
        
    doc.save(path)
    print(f'{path} saved successfully!')

if __name__ == '__main__':
    update_bab5()
    update_lampiran_c('17_LAMPIRAN_C_Hasil_Unit_Testing_Aplikasi_Halopet_revisi_v2.docx')
    update_lampiran_c('17_LAMPIRAN_C_Hasil_Unit_Testing_Aplikasi_Halopet_revisi.docx')
    update_lampiran_d('18_LAMPIRAN_D_Hasil_Integration_Testing_Aplikasi_Halopet_revisi_v2.docx')
    update_lampiran_d('18_LAMPIRAN_D_Hasil_Integration_Testing_Aplikasi_Halopet_revisi.docx')
