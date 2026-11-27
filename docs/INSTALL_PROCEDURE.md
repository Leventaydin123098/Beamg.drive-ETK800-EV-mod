# Güvenli Kurulum ve Geri Alma Prosedürü (`INSTALL_PROCEDURE.md`)

**Tarih:** 20 Kasım 2026  
**Yetkili Mod Hedefi:** `C:\Users\Levent\AppData\Local\BeamNG\BeamNG.drive\current\mods\unpacked\etk800_ev`  
**Steam Oyun Dizini (`Salt Okunur`):** `C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive`

---

## 1. Ön Koşullar
1. `BeamNG.drive` tamamen kapalı olmalıdır (`BeamNG.drive` / `BeamNG.drive.x64` süreci çalışmıyor olmalıdır).
2. `node scripts/validate_mod.mjs` komutu hatasız (`exit code 0`) tamamlanmalıdır.
3. Kurulum öncesi kuru deneme (`DryRun`) çalıştırılarak eklenecek/güncellenecek dosyalar ve olası çakışmalar kontrol edilmelidir.

## 2. Komutlar
- **Kuru Deneme (Salt Okunur Kontrol):**
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\scripts\install_mod.ps1"
  ```
- **Yetkili Kurulum (`-Apply`):**
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\scripts\install_mod.ps1" -Apply
  ```

## 3. Betiğin Yaptığı Güvenlik Adımları (`QA-11`)
1. Çalışan `BeamNG.drive` süreci varsa kurulumu durdurur.
2. `mods\` ve `mods\unpacked\` altında ikinci bir `etk800_ev` kopyası veya çakışan paket olup olmadığını tarar.
3. `scripts/validate_mod.mjs` çalıştırır; doğrulama başarısızsa kurulumu iptal eder.
4. Mevcut hedef klasörü varsa `backups\etk800_ev_<yyyyMMdd_HHmmss>\` altına geri alma yedeği alır.
5. `src\` altındaki tüm geçerli mod dosyalarını hedef klasöre kopyalar.
6. Kopyalanan her dosyanın diskteki SHA-256 özetini kaynak SHA-256 ile birebir karşılaştırır; uyuşmazlık olursa hata verir.
7. Kurulum kanıtını `docs/validation/install_latest/installation.json` dosyasına yazar.
8. Yalnız kurulumu kanıtlanan maddeler `KURULACAKLAR.md` dosyasından çıkarılır.

## 4. Geri Alma (Rollback)
Sorun yaşanırsa oyun kapatılır, hedef `mods\unpacked\etk800_ev` silinir ve en son `backups\etk800_ev_<timestamp>\` klasörü yerine geri kopyalanır.
