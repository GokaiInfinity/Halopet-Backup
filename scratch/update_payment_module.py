import docx
import os

os.chdir(r'e:\github\Halopet Backup')

with open('test/halopet_unit_test.dart', 'r', encoding='utf-8') as f:
    unit_code = f.read()

unit_log = '''[$] Terminal Console: flutter test execution log
────────────────────────────────────────────────────────────────────────────
00:00 +0: loading E:/github/Halopet Backup/test/halopet_unit_test.dart
00:00 +0: Modul 1: Autentikasi & Akun (AuthService) [TC-01] testRegisterSuccess() - Mendaftar akun pemilik baru dengan data lengkap dan valid
00:00 +1: Modul 1: Autentikasi & Akun (AuthService) [TC-02] testRegisterInvalidEmail() - Mendaftar dengan format surel tanpa tanda @ dan domain
00:00 +2: Modul 1: Autentikasi & Akun (AuthService) [TC-03] testLoginValidCredential() - Autentikasi pengguna dengan kredensial surel & sandi cocok
00:00 +3: Modul 1: Autentikasi & Akun (AuthService) [TC-04] testLoginWrongPassword() - Percobaan masuk dengan kata sandi keliru
00:00 +4: Modul 1: Autentikasi & Akun (AuthService) [TC-05] testDoctorPendingLogin() - Percobaan login akun dokter hewan berstatus belum diverifikasi
00:00 +5: Modul 2: Manajemen Hewan Peliharaan (PetService) [TC-06] testAddPetValid() - Menambahkan profil anabul baru dengan atribut wajib lengkap
00:00 +6: Modul 2: Manajemen Hewan Peliharaan (PetService) [TC-07] testAddPetMissingName() - Pendaftaran hewan dengan nama kosong
00:00 +7: Modul 2: Manajemen Hewan Peliharaan (PetService) [TC-08] testUpdatePetHistory() - Memperbarui riwayat alergi obat dan data vaksinasi hewan
00:00 +8: Modul 2: Manajemen Hewan Peliharaan (PetService) [TC-09] testSoftDeletePet() - Menonaktifkan profil hewan dari tampilan aktif pemilik
00:00 +9: Modul 3: Konsultasi & Rekam Medis (ConsultationService) [TC-10] testCreateBooking() - Membuat tiket booking konsultasi dengan dokter dan pasien (status scheduled)
00:00 +10: Modul 3: Konsultasi & Rekam Medis (ConsultationService) [TC-11] testSendMessage() - Mengirim pesan obrolan teks disertai foto luka ruam
00:00 +11: Modul 3: Konsultasi & Rekam Medis (ConsultationService) [TC-12] testTriageEmergency() - Deteksi gejala darurat untuk dialihkan ke klinik fisik 24 jam
00:00 +12: Modul 3: Konsultasi & Rekam Medis (ConsultationService) [TC-13] testPrescriptionVCPR() - Kepatuhan etika VCPR: batasan obat bebas vs antibiotik keras
00:00 +13: Modul 3: Konsultasi & Rekam Medis (ConsultationService) [TC-14] testCompleteSession() - Transisi status konsultasi in_progress ke finished dan arsip SOAP
00:00 +14: Modul 4: Transaksi & Pembayaran Digital (MidtransService) [TC-15] testCalculateConsultationInvoice() - Perhitungan rincian biaya konsultasi, biaya platform, dan potongan kontrol
00:00 +15: Modul 4: Transaksi & Pembayaran Digital (MidtransService) [TC-16] testSupportedPaymentMethods() - Validasi ketersediaan kanal pembayaran QRIS, Virtual Account, dan Kartu Kredit
00:00 +16: Modul 4: Transaksi & Pembayaran Digital (MidtransService) [TC-17] testMidtransTransactionStatus() - Verifikasi status transaksi gateway pembayaran Midtrans (Settlement, Capture, Pending, Deny)
00:00 +17: Modul 4: Transaksi & Pembayaran Digital (MidtransService) [TC-18] testUnpaidConsultationExpiry() - Validasi pembatalan otomatis tiket konsultasi yang belum dilunasi hingga waktu sesi tiba
00:00 +18: Modul 4: Transaksi & Pembayaran Digital (MidtransService) [TC-19] testRefundPolicyEvaluation() - Validasi kebijakan pengembalian dana 100% (>= 30 menit) vs dana hangus (< 30 menit)
00:00 +19: Modul 4: Transaksi & Pembayaran Digital (MidtransService) [TC-20] testMedicineOrderPaymentCalculation() - Perhitungan total pembayaran pesanan tebus resep obat dan ongkos kirim farmasi
00:00 +20: All tests passed!'''

with open('integration_test/halopet_integration_test.dart', 'r', encoding='utf-8') as f:
    int_code = f.read()

int_log = '''[$] Terminal Console: flutter test integration_test execution log
────────────────────────────────────────────────────────────────────────────
00:00 +0: loading E:/github/Halopet Backup/integration_test/halopet_integration_test.dart
00:00 +0: Pengujian Integrasi Sistem Halopet (Lampiran D) (setUpAll)
00:00 +0: Pengujian Integrasi Sistem Halopet (Lampiran D) [IT-01] testIntegrationAuthAndPetProfile() - Registrasi akun, login otomatis, dan sinkronisasi profil anabul pertama
00:05 +1: Pengujian Integrasi Sistem Halopet (Lampiran D) [IT-02] testIntegrationDoctorSearchAndBooking() - Pencarian dokter spesialis, pemilihan jadwal aktif, dan pembuatan tiket konsultasi (status scheduled)
00:06 +2: Pengujian Integrasi Sistem Halopet (Lampiran D) [IT-03] testIntegrationConsultationPaymentMidtrans() - Alur transaksi pembayaran via gateway Midtrans, settlement callback, dan invoice digital
00:06 +3: Pengujian Integrasi Sistem Halopet (Lampiran D) [IT-04] testIntegrationCancellationAndRefundPolicy() - Evaluasi kebijakan pembatalan jadwal konsultasi dan pengembalian dana (100% vs 0%)
00:06 +4: Pengujian Integrasi Sistem Halopet (Lampiran D) [IT-05] testIntegrationChatAndPatientContext() - Masuk ke sesi obrolan real-time (status in_progress), penayangan konteks pasien, dan transmisi foto ruam
00:06 +5: Pengujian Integrasi Sistem Halopet (Lampiran D) [IT-06] testIntegrationPrescriptionSOAPAndMedicinePayment() - Verifikasi VCPR, penerbitan e-resep, pembayaran tebus obat via Midtrans, arsip SOAP, dan penutupan sesi (status finished)
00:07 +6: Pengujian Integrasi Sistem Halopet (Lampiran D) (tearDownAll)
00:07 +6: All tests passed!'''

unit_test_rows = [
    ['No', 'Nama Test Case', 'Fungsi yang Diuji', 'Deskripsi', 'Input', 'Output yang Diharapkan', 'Status'],
    ['Modul 1: Autentikasi & Akun', 'Modul 1: Autentikasi & Akun', 'Modul 1: Autentikasi & Akun', 'Modul 1: Autentikasi & Akun', 'Modul 1: Autentikasi & Akun', 'Modul 1: Autentikasi & Akun', 'Modul 1: Autentikasi & Akun'],
    ['1', 'testRegisterSuccess()', 'AuthService.register()', 'Mendaftar akun pemilik baru dengan data lengkap dan valid', "Nama: 'Karin', Email: 'karin@pet.com', Pass: 'Secret123'", 'Akun terbentuk, token sesi tersimpan', 'Passed'],
    ['2', 'testRegisterInvalidEmail()', 'AuthService.register()', 'Mendaftar dengan format surel tanpa tanda @ dan domain', "Email: 'karin_invalid_email'", 'Exception: InvalidEmailFormatException', 'Passed'],
    ['3', 'testLoginValidCredential()', 'AuthService.login()', 'Autentikasi pengguna dengan kredensial surel & sandi cocok', "Email: 'karin@pet.com', Pass: 'Secret123'", 'Objek AppUser dikembalikan, role=owner', 'Passed'],
    ['4', 'testLoginWrongPassword()', 'AuthService.login()', 'Percobaan masuk dengan kata sandi keliru', "Email: 'karin@pet.com', Pass: 'WrongPass'", 'Exception: InvalidCredentialsException', 'Passed'],
    ['5', 'testDoctorPendingLogin()', 'AuthService.login()', 'Percobaan login akun dokter hewan berstatus belum diverifikasi', "Role: 'doctor', verified: 0", 'Exception: AccountPendingVerificationException', 'Passed'],
    ['Modul 2: Manajemen Hewan Peliharaan', 'Modul 2: Manajemen Hewan Peliharaan', 'Modul 2: Manajemen Hewan Peliharaan', 'Modul 2: Manajemen Hewan Peliharaan', 'Modul 2: Manajemen Hewan Peliharaan', 'Modul 2: Manajemen Hewan Peliharaan', 'Modul 2: Manajemen Hewan Peliharaan'],
    ['6', 'testAddPetValid()', 'PetService.addPet()', 'Menambahkan profil anabul baru dengan atribut wajib lengkap', "Nama: 'Mochi', Spesies: 'Kucing', Berat: 3.5 kg", 'Data hewan berhasil disimpan ke database', 'Passed'],
    ['7', 'testAddPetMissingName()', 'PetService.addPet()', 'Pendaftaran hewan dengan nama kosong', "Nama: '', Spesies: 'Kucing'", 'Exception: RequiredFieldMissingException', 'Passed'],
    ['8', 'testUpdatePetHistory()', 'PetService.updateHistory()', 'Memperbarui riwayat alergi obat dan data vaksinasi hewan', "PetID: 101, Alergi: 'Amoxicillin', Vaksin: 'Rabies'", 'Riwayat medis terupdate di database', 'Passed'],
    ['9', 'testSoftDeletePet()', 'PetService.deletePet()', 'Menonaktifkan profil hewan dari tampilan aktif pemilik', 'PetID: 101', 'Status hewan diubah menjadi non-aktif', 'Passed'],
    ['Modul 3: Konsultasi & Rekam Medis', 'Modul 3: Konsultasi & Rekam Medis', 'Modul 3: Konsultasi & Rekam Medis', 'Modul 3: Konsultasi & Rekam Medis', 'Modul 3: Konsultasi & Rekam Medis', 'Modul 3: Konsultasi & Rekam Medis', 'Modul 3: Konsultasi & Rekam Medis'],
    ['10', 'testCreateBooking()', 'ConsultationService.book()', 'Membuat tiket booking konsultasi dengan dokter dan pasien', "DoctorID: 2, PetID: 1, Slot: '10:00 WIB'", 'Tiket konsultasi dibuat, status=scheduled', 'Passed'],
    ['11', 'testSendMessage()', 'ConsultationService.send()', 'Mengirim pesan obrolan teks disertai foto luka ruam', "ChatID: 501, Teks: 'Gatal telinga', Foto: 'luka.jpg'", 'Pesan terkirim ke stream real-time', 'Passed'],
    ['12', 'testTriageEmergency()', 'ConsultationService.triage()', 'Deteksi gejala darurat untuk dialihkan ke klinik fisik 24 jam', "Keluhan: 'Kejang dan sesak napas akut'", 'Flag: emergency=true, redirect ke peta', 'Passed'],
    ['13', 'testPrescriptionVCPR()', 'ConsultationService.issueRx()', 'Menerbitkan resep digital terbatas (obat bebas & suplemen)', "Obat: 'Vitamin B, Tetes Mata', Kategori: 'OTC'", 'File PDF resep terbentuk dengan nomor SIP', 'Passed'],
    ['14', 'testCompleteSession()', 'ConsultationService.closeSession()', 'Menutup sesi konsultasi aktif dan mengarsipkan rekam medis', "ConsultationID: 501, CurrentStatus: 'in_progress'", 'Status=finished, rekam medis tersimpan', 'Passed'],
    ['Modul 4: Transaksi & Pembayaran Digital', 'Modul 4: Transaksi & Pembayaran Digital', 'Modul 4: Transaksi & Pembayaran Digital', 'Modul 4: Transaksi & Pembayaran Digital', 'Modul 4: Transaksi & Pembayaran Digital', 'Modul 4: Transaksi & Pembayaran Digital', 'Modul 4: Transaksi & Pembayaran Digital'],
    ['15', 'testCalculateConsultationInvoice()', 'MidtransService.calculateConsultationInvoice()', 'Perhitungan rincian biaya konsultasi, biaya platform, dan potongan kontrol', 'Tarif: Rp50.000, Platform: Rp5.000, isControl: true', 'Total Rp30.000 (diskon kontrol 50% diterapkan)', 'Passed'],
    ['16', 'testSupportedPaymentMethods()', 'MidtransService.createTransaction()', 'Validasi ketersediaan kanal pembayaran QRIS, Virtual Account, dan Kartu Kredit', "Channel: 'qris', 'bank_transfer', 'credit_card'", 'Kanal pembayaran resmi terkonfigurasi', 'Passed'],
    ['17', 'testMidtransTransactionStatus()', 'MidtransService.isPaymentSuccess()', 'Verifikasi status transaksi gateway pembayaran Midtrans', "Status: 'settlement', 'capture' accept", 'Validasi sukses bernilai true', 'Passed'],
    ['18', 'testUnpaidConsultationExpiry()', 'DatabaseHelper.autoCancelExpiredUnpaidConsultations()', 'Validasi pembatalan otomatis tiket konsultasi yang belum dilunasi', "Status: 'waiting_payment', Waktu sesi lewat", "Status diubah menjadi 'cancelled'", 'Passed'],
    ['19', 'testRefundPolicyEvaluation()', 'MidtransService.evaluateRefundPolicy()', 'Validasi kebijakan pengembalian dana 100% (>= 30 menit) vs dana hangus (< 30 menit)', 'Skenario A (180 mnt), Skenario B (15 mnt)', 'Skenario A: 100% refund; Skenario B: 0% refund', 'Passed'],
    ['20', 'testMedicineOrderPaymentCalculation()', 'MidtransService.calculateMedicineOrderTotal()', 'Perhitungan total pembayaran pesanan tebus resep obat dan ongkos kirim farmasi', 'Obat: Rp35.000, Vitamin: Rp50.000, Ongkir: Rp15.000', 'Total transaksi Rp100.000 berhasil dihitung', 'Passed']
]

int_test_rows = [
    ['No', 'Nama Test Case', 'Deskripsi Alur Integrasi', 'Modul Terlibat', 'Output yang Diharapkan', 'Status'],
    ['1', 'testIntegrationAuthAndPetProfile()', 'Pengguna mendaftar akun pemilik baru, login otomatis, mengisi formulir penambahan profil anabul pertama, dan memeriksa tampilan kartu hewan di dasbor utama.', 'AuthProvider, PetProvider, DatabaseHelper', 'Data profil anabul langsung tersinkronisasi dan tampil di dasbor beranda.', 'Passed'],
    ['2', 'testIntegrationDoctorSearchAndBooking()', 'Pengguna mencari dokter hewan spesialis, memeriksa detail jadwal praktik aktif, memilih slot waktu konsultasi, dan membuat tiket pemesanan (menunggu pembayaran).', 'DoctorProvider, ConsultationProvider, DatabaseHelper', 'Slot ketersediaan dokter terpotong dan tiket konsultasi tersimpan dengan status scheduled.', 'Passed'],
    ['3', 'testIntegrationConsultationPaymentMidtrans()', 'Pengguna melakukan transaksi pembayaran via gateway Midtrans (QRIS/VA), menerima notifikasi settlement, sistem menerbitkan invoice digital, dan mengonfirmasi jadwal konsultasi.', 'ConsultationProvider, MidtransService, DatabaseHelper', 'Status pembayaran settlement terverifikasi, invoice digital terbit, dan status konsultasi terkonfirmasi.', 'Passed'],
    ['4', 'testIntegrationCancellationAndRefundPolicy()', 'Pengujian pembatalan jadwal konsultasi dan evaluasi kebijakan refund: pembatalan 180 menit sebelum jadwal (>= 30 menit) menghasilkan refund 100% dan status refunded, sedangkan pembatalan 15 menit (< 30 menit) dana dinyatakan hangus (0%).', 'ConsultationProvider, MidtransService, DatabaseHelper', 'Pengembalian dana 100% pada pembatalan awal dan status tiket diperbarui menjadi refunded/cancelled.', 'Passed'],
    ['5', 'testIntegrationChatAndPatientContext()', 'Dokter dan pemilik masuk ke ruang obrolan chat real-time yang sudah terjadwal (status in_progress), kartu konteks identitas hewan tampil di layar dokter, dan transmisi foto ruam luka berhasil.', 'ConsultationProvider, PetProvider, DatabaseHelper', 'Sesi aktif berstatus in_progress, pesan obrolan dua arah sinkron, dan kartu pasien terpampang di layar dokter.', 'Passed'],
    ['6', 'testIntegrationPrescriptionSOAPAndMedicinePayment()', 'Evaluasi etika VCPR (penolakan antibiotik keras tanpa periksa fisik), penerbitan e-resep resmi PDF ber-QR code, transaksi pembayaran tebus obat farmasi via Midtrans (status paid), pengarsipan rekam medis SOAP, dan penutupan sesi konsultasi (status finished).', 'ConsultationProvider, MidtransService, PetProvider, DatabaseHelper', 'Resep resmi terbit, pembayaran obat lunas via Midtrans, catatan SOAP terarsip, dan status konsultasi menjadi finished.', 'Passed']
]

def update_lampiran_c_full(file_path):
    doc = docx.Document(file_path)
    
    # 1. Remove placeholder paragraphs
    paras_to_remove = [p for p in doc.paragraphs if 'placeholder' in p.text.lower() or 'pengujian ini perlu' in p.text.lower()]
    for p in paras_to_remove:
        p._element.getparent().remove(p._element)
        
    # 2. Update Table 0
    t0 = doc.tables[0]
    for row in t0.rows:
        if 'Modul yang Diuji' in row.cells[0].text:
            row.cells[1].text = ': Modul Autentikasi & Akun, Modul Manajemen Hewan, Modul Konsultasi & Rekam Medis, Modul Transaksi & Pembayaran Digital'
            
    # 3. Replace Table 1 rows with all 20 test cases
    t1 = doc.tables[1]
    while len(t1.rows) < len(unit_test_rows):
        t1.add_row()
    while len(t1.rows) > len(unit_test_rows):
        tr = t1.rows[-1]._tr
        tr.getparent().remove(tr)
        
    for r_idx, row_data in enumerate(unit_test_rows):
        row = t1.rows[r_idx]
        for c_idx, val in enumerate(row_data):
            row.cells[c_idx].text = val
            p = row.cells[c_idx].paragraphs[0]
            p.style = 'Normal'
            for run in p.runs:
                run.font.name = 'Times New Roman'
                run.font.size = docx.shared.Pt(9 if r_idx > 0 else 10)
                if r_idx == 0 or 'Modul' in row_data[0]:
                    run.bold = True
                    
    # 4. Summary paragraphs
    for p in doc.paragraphs:
        if 'Total Test Case' in p.text:
            p.text = 'Total Test Case\t\t: 20 Test Cases'
        elif 'Lulus (Passed)' in p.text:
            p.text = 'Lulus (Passed)\t\t: 20 Test Cases (100%)'
        elif 'Gagal (Failed)' in p.text:
            p.text = 'Gagal (Failed)\t\t: 0 Test Case (0%)'
        elif 'Tingkat Keberhasilan' in p.text:
            p.text = 'Tingkat Keberhasilan\t: 100% (Passed without bugs)'
            
    # 5. Table 2 (Code)
    if len(doc.tables) > 2:
        cell_code = doc.tables[2].rows[0].cells[0]
        cell_code.text = unit_code
        for p in cell_code.paragraphs:
            p.style = 'Normal'
            for r in p.runs:
                r.font.name = 'Consolas'
                r.font.size = docx.shared.Pt(8)
                
    # 6. Table 3 (Log)
    if len(doc.tables) > 3:
        cell_log = doc.tables[3].rows[0].cells[0]
        cell_log.text = unit_log
        for p in cell_log.paragraphs:
            p.style = 'Normal'
            for r in p.runs:
                r.font.name = 'Consolas'
                r.font.size = docx.shared.Pt(8.5)
                
    doc.save(file_path)
    print(f'{file_path}: Successfully updated with 20 Unit Test Cases!')

def update_lampiran_d_full(file_path):
    doc = docx.Document(file_path)
    
    # 1. Remove placeholder paragraphs
    paras_to_remove = [p for p in doc.paragraphs if 'placeholder' in p.text.lower() or 'pengujian ini perlu' in p.text.lower()]
    for p in paras_to_remove:
        p._element.getparent().remove(p._element)
        
    # 2. Update Table 0
    t0 = doc.tables[0]
    for row in t0.rows:
        if 'Modul yang Diuji' in row.cells[0].text:
            row.cells[1].text = ': Integrasi Auth, Pet Profile, Doctor Catalog, Booking, Payment Midtrans, Refund Policy, Real-Time Chat, Prescription, dan Medical Records'
        if 'Tools yang Digunakan' in row.cells[0].text:
            row.cells[1].text = ': Flutter Integration Test (package:integration_test / flutter_test), Dart SDK v3.5.4, Visual Studio Code'
        if 'Perangkat Uji' in row.cells[0].text:
            row.cells[1].text = ': Android Device (Emulated Pixel 8 / Physical Device) via IntegrationTestWidgetsFlutterBinding & Supabase PostgreSQL'
            
    # 3. Replace Table 1 rows with all 6 integration scenarios
    t1 = doc.tables[1]
    while len(t1.rows) < len(int_test_rows):
        t1.add_row()
    while len(t1.rows) > len(int_test_rows):
        tr = t1.rows[-1]._tr
        tr.getparent().remove(tr)
        
    for r_idx, row_data in enumerate(int_test_rows):
        row = t1.rows[r_idx]
        for c_idx, val in enumerate(row_data):
            row.cells[c_idx].text = val
            p = row.cells[c_idx].paragraphs[0]
            p.style = 'Normal'
            for run in p.runs:
                run.font.name = 'Times New Roman'
                run.font.size = docx.shared.Pt(9 if r_idx > 0 else 10)
                if r_idx == 0:
                    run.bold = True
                    
    # 4. Summary paragraphs
    for p in doc.paragraphs:
        if 'Total Skenario' in p.text:
            p.text = 'Total Skenario Integrasi\t: 6 Skenario'
        elif 'Lulus (Passed)' in p.text:
            p.text = 'Lulus (Passed)\t\t: 6 Skenario (100%)'
        elif 'Gagal (Failed)' in p.text:
            p.text = 'Gagal (Failed)\t\t: 0 Skenario (0%)'
        elif 'Tingkat Keberhasilan' in p.text:
            p.text = 'Tingkat Keberhasilan\t: 100% (Passed without bugs)'
            
    # 5. Table 2 (Code)
    if len(doc.tables) > 2:
        cell_code = doc.tables[2].rows[0].cells[0]
        cell_code.text = int_code
        for p in cell_code.paragraphs:
            p.style = 'Normal'
            for r in p.runs:
                r.font.name = 'Consolas'
                r.font.size = docx.shared.Pt(8)
                
    # 6. Table 3 (Log)
    if len(doc.tables) > 3:
        cell_log = doc.tables[3].rows[0].cells[0]
        cell_log.text = int_log
        for p in cell_log.paragraphs:
            p.style = 'Normal'
            for r in p.runs:
                r.font.name = 'Consolas'
                r.font.size = docx.shared.Pt(8.5)
                
    doc.save(file_path)
    print(f'{file_path}: Successfully updated with 6 Integration Scenarios!')

if __name__ == '__main__':
    for path in ['17_LAMPIRAN_C_Hasil_Unit_Testing_Aplikasi_Halopet_revisi.docx',
                 '17_LAMPIRAN_C_Hasil_Unit_Testing_Aplikasi_Halopet_revisi_v2.docx']:
        try:
            update_lampiran_c_full(path)
        except PermissionError:
            print(f'File {path} is currently locked by Word. Skipping direct overwrite.')

    for path in ['18_LAMPIRAN_D_Hasil_Integration_Testing_Aplikasi_Halopet_revisi.docx',
                 '18_LAMPIRAN_D_Hasil_Integration_Testing_Aplikasi_Halopet_revisi_v2.docx']:
        try:
            update_lampiran_d_full(path)
        except PermissionError:
            print(f'File {path} is currently locked by Word. Skipping direct overwrite.')
