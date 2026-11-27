# ETK 800-Series EV Modu — Mühendislik ve Teslim Kuralları (`RULES.md`)

**Sürüm:** 1.0 (20 Kasım 2026)  
**Taban Oyun:** `BeamNG.drive 0.40.6.0.312033`  
**Yetkili Mod Hedefi:** `C:\Users\Levent\AppData\Local\BeamNG\BeamNG.drive\current\mods\unpacked\etk800_ev`

---

## 1. Dosya, Kodlama ve Sürüm Güvenliği
- **UTF-8 (BOM Olmadan):** Tüm JBeam, `.pc`, `.json`, `.lua`, `.dae`, `.html`, `.js`, `.css`, `.md`, `.mjs` ve `.ps1` dosyaları BOM (`EF BB BF`) içermeyen UTF-8 olarak kaydedilir (`QA-01`).
- **İngilizce Kod ve Değişkenler:** Tüm Lua/JS/JBeam kodları, parça adları (`etk800_ev_*`), slot adları ve değişken/fonksiyon isimleri işlevini açıklayan İngilizce adlarla yazılır.
- **Orijinal Oyun Dosyaları Salt Okunurdur:** Steam dizinindeki `etk800.zip`, `common.zip` ve diğer oyun çekirdek dosyalarına kesinlikle yazılmaz; stok araçlar bozulmaz (`QA-02`).
- **Çakışmasız Parça Dağıtımı:** Vanilla `etk800.jbeam`, `etk800_body_sedan.jbeam`, `etk800_body_wagon.jbeam`, `etk800_suspension_F/R.jbeam`, `etk800_fueltank.jbeam`, `etk800_differential_F/R.jbeam` dosyalarının üzerine yazılmaz.

## 2. Sürüş ve Kişisel Ayar Kuralları (`P08`, `P09`, `P15`)
- **P08 — Başlangıç ve Mod Hafızası:** Kayıtlı seçim yoksa `Comfort` (`ESP/TCS Normal`) ve `Torque Vectoring Off` ile başlanır. Sport başlangıç parçası açıkça seçilebilir. `Ctrl+R` veya yeniden yüklemede son seçilen mod donanım ve emniyet koşulları doğrulanarak geri yüklenir; mevcut donanım seçili modu desteklemiyorsa güvenli başlangıç ayarına dönülür (`DRV-12`).
- **P09 — Ortak Pedal Tepkisi:** Tüm modlarda aynı doğrusal gaz pedalı girişi kullanılır (`REG-04`). Moda özel doğrusal olmayan gaz eğrisi eklenmez (`REG-05` kapsam dışı). Modlar arasındaki hızlanma/güç farkı ayrı tork/güç/hız (`Eco`/`Comfort`/`Gravel` `110 km/s`) limitleri ile uygulanır.
- **P15 — Kişisel Konfigürasyon İzolasyonu:** Kişisel ayarlar ve test konfigürasyonları yalnızca `personal/` klasöründe tutulur; kullanıcı açıkça onaylamadıkça `src/` içine veya resmî `.pc` kataloğuna kopyalanmaz (`CFG-08`).

## 3. ETK 800 Teknik Koruma Kuralları (Percheron Dersleri #1–#8)
- **`PWR-13` Ortak `etk_engine` İzolasyonu:** `etk_engine` yuvası `vehicles/common/etk` tarafından paylaşıldığı için ETK 800 EV parçaları diğer ETK araçlarına sızmayacak şekilde yalnız ETK 800 yuvalarına izole edilir.
- **`EAX-09` / `CFG-06` Dinamik Motor Keşfi:** Kontrolcüler yalnızca takılı motorları dinamik keşfeder; stok araçtan elle EV dönüşümünde de `P/R/N/D` ve çekiş eksiksiz çalışır.
- **`BRK-01` Porya ve Jant Geometri Bütünlüğü:** Seçili `wheel_F_5` / `wheel_R_5` jantının kendi ölçü ve ışın geometrisi üzerine sabit değer yazılmaz.
- **`D14` / `BAT-06` / `BAT-08` Tekil Batarya ve Kütle Dağıtımı:** Tüm EV bataryaları yalnızca `etk800_fueltank` yuvasında `mainBattery` (`40/65/85/105 kWh` × `Li-Ion`/`ETK Solid-State` + `55 kWh` Track Silicon, `250 Wh/L`) olarak yer alır; kütle şasi fizik düğümlerine dağıtılır ve tam süspansiyon/direksiyon hareketinde sıfır çakışma doğrulanır (`BAT-12`).
- **`EXT-10` Çok Düğümlü Flexbody & DAE Doğrulaması:** Görsel modeller şasi veya aks grubunda en az 4–8 uygun düğüme bağlanır; dışa aktarılan `.dae` dosyalarında `material → effect → image` zinciri bozuk bırakılmaz.
- **`REG-06` / `DRV-08` Sıfır Park Torku ve Merkez TV:** P/N konumunda ve komut sıfırken artık sürtünme torku sıfırlanır; direksiyon merkez ölü bölgesinde sağ/sol TV tork farkı sıfır tutulur.
- **`SUS-06` Reset vs Yeni Araç Ayrımı:** Aynı araçta `Ctrl+R` sürücünün son ön/arka yükseklik hedeflerini geri getirir; yeni oluşturulan araç fabrika seviyesinden başlar.

## 4. Kurulum ve Doğrulama Kuralları (`Kural 11`)
- Her değişiklik sonrası `node scripts/validate_mod.mjs` çalıştırılır (`QA-03`).
- Ertelenen kurulum işleri `KURULACAKLAR.md` dosyasında takip edilir; oyun kapalıyken `scripts/install_mod.ps1 -Apply` ile yedek alınarak kurulur, diskten SHA-256 ile doğrulanır ve yalnızca kanıtlanan kalemler kuyruktan düşülür (`QA-11`).

## 5. Oyun İçi Ekran Görüntüsü ve Remote Kuralları (`QA-12`)
- **Ekran Görüntüsü Aracı (`scripts/capture_ingame_screenshots.ps1`):** Oyun içi aktif aero çekimleri bu araç üzerinden yapılır (`-Vehicle`, `-Preset`, `-Level smallgrid`, `-Shots`, `-OutputDir`, `-ListPresets`, `-CheckOnly`).
- **Harita Zorunluluğu (`smallgrid`):** Oyun içi ekran görüntüsü alınırken harita olarak her zaman boş grid map olan **`smallgrid`** (`Grid, Small, Pure`) kullanılır.
- **Varsayılan Çekim Seti (8 Kare):**
  - Arka kanat: Kapalı (`01_rear_wing_closed.png`), Yarı Açık (`02_rear_wing_half_open.png`), Full Açık (`03_rear_wing_full_open.png`), Air Brake (`04_rear_wing_airbrake.png`)
  - Ön kısım: Kapalı (`05_front_closed.png`), Açık (`06_front_open.png`)
  - Difüzör: Kapalı (`07_diffuser_closed.png`), Açık (`08_diffuser_open.png`)
- **Araç / Hazır Preset ve Uygun Versiyon Kuralı:** Araç ve hazır `.pc` preset seçimi kullanılır. Seçilen aracın/presetin aktif aero parçalarını taşıyan **uygun versiyonu** (ör. `Interceptor` → `interceptor ev.pc`, `rennspecht_8eR_quad.pc`, `848xe_quad_400.pc`) kullanılır. Uygun versiyon yoksa oyun başlatılmaz; kullanıcıya uygun versiyonun oluşturulup oluşturulmayacağı veya başka bir işlem yapılıp yapılmayacağı sorulur (`exit 3` / `ACTION_REQUIRED`).
- **Remote 2 MB Sınırı (`< 2097152` byte):** Remote üzerinden açılabilmesi için tüm ekran görüntüleri otomatik olarak `HighQualityBicubic` ile `2097152` byte sınırının altına düşürülür ve boyutları doğrulanır.
- **Konfigürasyon Önizleme Fotoğrafları (`QA-13`, `scripts/capture_config_thumbnails.ps1`):** Araç menüsü thumbnail fotoğrafları BeamNG 0.40 resmi stüdyo haritası **`showroom_v2_lighting_simple`** ve `util_screenshotCreator` pipeline'ı (`procedural` kadraj, `800x448` `.jpg`, `3x` supersampling) ile çekilir. Resmi mod konfigürasyonlarının `.jpg` çıktıları `src/vehicles/etk800/` içine konup `validate_mod.mjs` + `install_mod.ps1 -Apply` ile kurulur; kişisel konfigürasyonların (`interceptor ev.jpg` vb.) fotoğrafları kural `P15` gereği yalnızca `BeamNG.drive\current\vehicles\etk800\` içinde kalır.


## Graphify (kod haritası)
- Mimari / dosya ilişkisi / 'bu fonksiyon nerede kullanılıyor' sorularında önce `graphify-out/GRAPH_REPORT.md` ve `graphify-out/graph.json` dosyalarına bak (`graphify query "soru"`), gerekirse sonra grep/dosya okuma yap.
- Kod büyük ölçüde değişirse grafiği `/graphify . --update` ile güncelle. `backups/` klasörü `.graphifyignore` ile hariç tutulur.

## Otomatik commit
- Anlamlı bir iş bitince (özellik, hata düzeltmesi, doküman güncellemesi) ve testler/doğrulama geçtikten sonra değişiklikleri kendiliğinden commit'le: `git add -A` sonra `git commit -m "kısa, açıklayıcı mesaj"`.
- Commit'ten önce `git status` ile kontrol et. `node_modules/`, `backups/` ve `graphify-out/cache/` commit'e girmemeli (`.gitignore` içinde).
- Yarım kalmış veya doğrulanmamış işi commit'leme. `reset --hard` veya `--force` gibi geri alınması zor komutları kullanıcı istemeden çalıştırma.
- Birkaç commit birikince ya da önemli bir iş bitince (en geç oturum sonunda) normal push yap: `git push Beamg.drive-ETK800-EV-mod main` (remote adı bu; ilk seferde `-u` ekle). `git push --force` asla kullanma. Push reddedilirse `git pull --rebase` dene, çakışma olursa dur ve kullanıcıya sor.
