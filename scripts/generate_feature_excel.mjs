import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const ExcelJS = require('../tools/node_modules/exceljs/excel.js');

const ROOT_DIR = 'C:\\Users\\Levent\\.gemini\\antigravity\\scratch\\etk800_ev';
const OUTPUT_PATH = path.join(ROOT_DIR, 'ETK800_EV_Ozellik_Listesi.xlsx');

const CATEGORIES = [
  '01. Mimari & Güç Aktarma (Powertrain)',
  '02. Elektrikli Akslar, Şanzıman & Diferansiyel',
  '03. Batarya, Kimya & Enerji Yerleşimi',
  '04. Sürüş Modları, Çekiş (TCS/ESP) & Torque Vectoring',
  '05. Rejenerasyon, Frenleme & Pedal Kontrolü',
  '06. Süspansiyon, Yükseklik & Direksiyon (AWS/EPS)',
  '07. Jant, Lastik & Fren Donanımı',
  '08. Kokpit, Dijital Gösterge & Ekranlar (UI)',
  '09. Ses Tasarımı (EV Whine, AVAS & Sentetik Ses)',
  '10. Dış Tasarım, Aerodinamik & 3D Modeller (DAE)',
  '11. Termal Yönetim, Şarj & Yardımcı Sistemler',
  '12. Hazır Araçlar (.pc), Gövde Tipleri & Kariyer',
  '13. Mühendislik Kuralları, Test, Doğrulama & Kurulum',
];

const FEATURES = [
  // 01. Mimari & Güç Aktarma (13)
  {
    id: 'PWR-01',
    cat: CATEGORIES[0],
    sub: 'Merkezi Düzen',
    name: 'Merkezi EV Motor Mimarisi (Tek Motor + Şaft / Mevcut AWD)',
    desc: 'Stok etk_engine yuvasına oturan tek merkezi elektrik motoru; mevcut ETK 800 AWD transfer kutusu ve şaftlarıyla doğrudan uyum sağlar.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Stok aktarma ve diferansiyellerle en hızlı çalışan EV dönüşümünü sağlar; kullanıcı parçaları tek tek değiştirebilir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'etk_engine uyumlu özel EV motor yuvası + aktarma adaptörü',
  },
  {
    id: 'PWR-02',
    cat: CATEGORIES[0],
    sub: 'Elektrikli Aks',
    name: 'RWD Tek Elektrikli Aks (Arka E-Axle — Temel Arkadan İtiş)',
    desc: 'etk800_differential_R bölgesine entegre elektrikli arka aks; önde motor olmadan temiz arkadan itişli EV mimarisi sunar.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800 karakterine (BMW 3/5 touring & sedan ruhu) en çok yakışan baz EV sürüş düzenidir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'etk800_suspension_R / _wide uyumlu arka e-aks JBeam',
  },
  {
    id: 'PWR-03',
    cat: CATEGORIES[0],
    sub: 'Elektrikli Aks',
    name: 'FWD Tek Elektrikli Aks (Ön E-Axle — Önden Çekiş)',
    desc: 'Sadece ön aksta tek elektrik motoru bulunan ekonomik/giriş seviyesi çekiş düzeni.',
    ref: "Percheron'dan Uyarlama",
    rec: 'İsteğe Bağlı',
    why: 'Giriş seviyesi filo/taksi kurulumları için mantıklı ama ETK spor ruhundan uzak; RWD ve Dual AWD öncelikli olmalı.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'etk800_differential_F bölgesi ön e-aks yuvası',
  },
  {
    id: 'PWR-04',
    cat: CATEGORIES[0],
    sub: 'Çoklu Motor AWD',
    name: 'Dual Motor AWD (Ön + Arka Bağımsız E-Axle)',
    desc: 'Önde ve arkada ayrı elektrikli akslar; mekanik merkez şaft olmadan tam değişken ön/arka tork dağılımı sağlar.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Modern 4x4 elektrikli sedan/wagon (xDrive EV / Taycan / i5 M60) mimarisinin temelidir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'PWR-02 + ön e-aks + ortak e-aks kontrolcüsü',
  },
  {
    id: 'PWR-05',
    cat: CATEGORIES[0],
    sub: 'Çoklu Motor AWD',
    name: 'Tri-Motor Performans AWD (1 Ön + 2 Bağımsız Arka Motor)',
    desc: 'Önde tek motor, arkada sağ ve sol tekerleği ayrı süren çift motor (Dual Rear E-Axle); gerçek arka Torque Vectoring sunar.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Kesinlikle Olsun',
    why: 'Model S Plaid / Lucid Sapphire benzeri saf arka tork yönlendirmeli süper wagon/sedan hissi verir; Quad kadar ağır değildir.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'Arka Dual E-Axle + TV kontrolcüsü',
  },
  {
    id: 'PWR-06',
    cat: CATEGORIES[0],
    sub: 'Çoklu Motor AWD',
    name: 'Quad-Motor AWD (4 Tekerleğe 4 Bağımsız Motor — 2F + 2R)',
    desc: 'Hem ön hem arka aksta sağ ve sol için ayrı motor (toplam 4 bağımsız motor); tam 4 tekerlek Torque Vectoring ve Point Turn destekler.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Percheron 8x8 projesindeki en güçlü deneyimi (4 bağımsız motor TV + yerinde dönüş) ETK 800 amiral gemisi Rennspecht/XC üzerine taşır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'Ön ve Arka Dual E-Axle + EAX-06 + DRV-09',
  },
  {
    id: 'PWR-07',
    cat: CATEGORIES[0],
    sub: 'Deneysel Mimari',
    name: 'Deneysel Hub (Tekerlek İçi) Motorlar',
    desc: 'Motorların süspansiyon taşıyıcısının içine değil doğrudan jant/porya içerisine yerleştirildiği düzen.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilmez / Gerekli Değil',
    why: 'BeamNG lastik/jant fiziğinde yaysız kütleyi aşırı bozar ve Percheron Ders #2 (jant geometrisi) ile çakışma riski doğurur.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Çok Yüksek',
    dep: 'Özel hub node yapısı ve tüm jantlarla test',
  },
  {
    id: 'PWR-08',
    cat: CATEGORIES[0],
    sub: 'Hibrit Mimari',
    name: 'PHEV (Şarj Edilebilir Hibrit) Güç Ünitesi Seçeneği',
    desc: 'Mevcut ETK 2.0 I4 benzinli motor ile elektrik motorunu şanzıman içinde birleştiren plug-in hibrit seçeneği.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'BeamNG powertrain mantığında çift enerji kaynağı + otomatik motor çalıştırma/kavrama karmaşıklığı saf EV kapsamını çok geciktirir.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Çok Yüksek',
    dep: 'İçten yanmalı motor + hibrit Lua yöneticisi',
  },
  {
    id: 'PWR-09',
    cat: CATEGORIES[0],
    sub: 'Hibrit Mimari',
    name: 'EREV (Menzil Uzatıcılı EV / Seri Hibrit Jeneratör)',
    desc: 'Tekerlekleri yalnızca elektrik motorları sürer; öndeki küçük içten yanmalı motor jeneratör olarak bataryayı şarj eder.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'PHEV kadar karışık değildir ama ana EV mimarisi oturmadan eklenmesi gereksiz test yükü oluşturur.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Yüksek',
    dep: 'Batarya şarj enjeksiyon Lua + küçük benzin deposu',
  },
  {
    id: 'PWR-10',
    cat: CATEGORIES[0],
    sub: 'Güç Kademeleri',
    name: 'Gerçekçi Güç Kademeleri (180 kW – 1.000 kW OEM / Sport / Rennspecht)',
    desc: '840e (180–220 kW), 850xe (320–420 kW), ttSport e (500–650 kW) ve 8e-R (800–1.000 kW) dengeli tork/devir eğrileri.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Farklı ETK 800 gövdeleri ve günlük/pist sürüşleri arasında gerçekçi performans basamakları kurar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Motor JBeam tork tabloları & devir sınırları',
  },
  {
    id: 'PWR-11',
    cat: CATEGORIES[0],
    sub: 'Güç Kademeleri',
    name: 'Ekstrem Drag / Ludicrous Güç Kademesi (1.500 – 2.000+ kW)',
    desc: 'Percheron’daki 2.500 kW seviyesi gibi yüksek devirli (20.000+ dev/dk) pist/drag odaklı aşırı güçlü motor paketi.',
    ref: "Percheron'da Var",
    rec: 'İsteğe Bağlı',
    why: 'Eğlencelidir ancak ETK 800 lastik ve şaft sınırlarını zorlar; ayrı bir opsiyonel performans parçası olarak sunulabilir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'EAX-10 güçlendirilmiş şaftlar + semi-slick lastikler',
  },
  {
    id: 'PWR-12',
    cat: CATEGORIES[0],
    sub: 'Voltaj Mimarisi',
    name: '400V ve 800V Mimari Seçenekleri (Güç & Voltaj Profili)',
    desc: 'Giriş paketlerinde 400V, ttSport/8e-R paketlerinde 800V mimari; yüksek hızda güç düşümünü ve DC şarj hızını etkiler.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Yüksek hız otoyol ivmelenmesi ve şarj eğrileri arasında anlamlı mühendislik farkı yaratır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Batarya + motor invertör voltaj parametreleri',
  },
  {
    id: 'PWR-13',
    cat: CATEGORIES[0],
    sub: 'Yuva İzolasyonu',
    name: 'etk_engine Ortak Yuva İzolasyonu (Diğer ETK Araçlarını Bozmama)',
    desc: 'etk800.zip incelemesinde etk_engine yuvasının vehicles/common/etk ile paylaşıldığı görüldü; EV parçaları yalnız etk800 için izole edilmeli.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'K-Series veya I-Series araçlarına ETK 800 düğümlerine bağlı EV parçası sızarsa oyun çökmesi veya uçan düğümler oluşur.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'etk800_ev_powertrain veya etk_engine_etk800_ev slot tasarımı',
  },

  // 02. Elektrikli Akslar, Şanzıman & Diferansiyel (10)
  {
    id: 'EAX-01',
    cat: CATEGORIES[1],
    sub: 'Redüksiyon',
    name: 'Tek Kademeli Sabit Redüksiyon Kutusu (1-Speed EV Gearbox)',
    desc: 'Modern EV’lerde standart olan tek ileri + tek geri oranlı (ör. 8.0–9.5) kayıpsız sabit redüksiyon kutusu.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Basit, kararlı, vites geçiş darbesi olmayan temel EV aktarmasıdır.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Motor devir sınırına göre son dişli hesabı',
  },
  {
    id: 'EAX-02',
    cat: CATEGORIES[1],
    sub: 'Redüksiyon',
    name: '2 Kademeli EV Şanzımanı (Taycan / Percheron Tipi Heavy+Road Oranları)',
    desc: 'Kalkış için kısa 1. oran, otoyol ve 260+ km/sa son hız için uzun 2. oran sunan çift kademeli EV şanzımanı.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’daki 2 kademeli aktarma deneyimini ETK 800 ttSport / 8e-R Autobahn performansına mükemmel taşır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Otomatik hız/tork bazlı 1-2 vites geçiş mantığı',
  },
  {
    id: 'EAX-03',
    cat: CATEGORIES[1],
    sub: 'Dişli Ayarı',
    name: 'Ayarlanabilir Son Dişli Oranı (5.50 – 12.00 Arası Tuning Slider)',
    desc: 'Tuning menüsünden aks başına veya sabit oran seçenekleriyle son dişli oranını hassas ayarlama imkânı.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Pist, drift, drag ve otoyol ayarları için kullanıcıya doğrudan esneklik verir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'JBeam variables bloğu',
  },
  {
    id: 'EAX-04',
    cat: CATEGORIES[1],
    sub: 'Verimlilik',
    name: 'Ön Aks Mekanik Ayırıcı Kavrama (Front Motor Decoupler / Eco Freewheel)',
    desc: 'Eco ve sabit hız otoyol sürüşünde ön motoru mekanik olarak ayırıp sürtünme kaybını ve tüketimi düşüren kavrama.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'AWD EV’lerde gerçekçi menzil artışı ve Drift/RWD moduna geçiş temizliği sağlar.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'Ön e-aks clutch/shaft + Lua sürüş modu tetiklemesi',
  },
  {
    id: 'EAX-05',
    cat: CATEGORIES[1],
    sub: 'Diferansiyel',
    name: 'Tek Motorlu Aksta Diferansiyel Seçenekleri (Open / LSD / Active-LSD / Welded)',
    desc: 'Single e-axle düzeninde mevcut ETK 800 Open, LSD, Active-LSD ve Welded (Drift) diferansiyel davranışlarını destekleme.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800’ün zaten sahip olduğu etk800_differential_R/F seçenekleriyle drift, pist ve günlük sürüş çeşitliliği korunur.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'etk800_differential_F / _R uyumu',
  },
  {
    id: 'EAX-06',
    cat: CATEGORIES[1],
    sub: 'Dual Aks Yolu',
    name: 'Çift Motorlu (Dual) Aksta Bağımsız Sağ-Sol Tahrik Yolu',
    desc: 'Mekanik diferansiyel yerine sağ ve sol yarım şaftları doğrudan kendi elektrik motoru + redüksiyonuna bağlayan aktarma ağacı.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Gerçek aktif Torque Vectoring, motor bazlı TCS ve Point Turn’ün ön şartıdır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'Sol/sağ ayrı halfshaft powertrain bağlantısı',
  },
  {
    id: 'EAX-07',
    cat: CATEGORIES[1],
    sub: 'Sanal Şanzıman',
    name: 'Simüle Çok Vitesli Sanal Şanzıman (e-Shift — Ioniq 5 N Tarzı)',
    desc: 'İsteğe bağlı açılan, kulakçıklarla 6–8 sanal vites ve vites kesicisi/sarsıntısı simüle eden eğlence odaklı mod.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Pist keyfi için harika bir sürpriz özelliktir ama ilk fazda zorunlu değildir.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Yüksek',
    dep: 'Özel powertrain tork kesme Lua + SND-04',
  },
  {
    id: 'EAX-08',
    cat: CATEGORIES[1],
    sub: 'Yuva Temizliği',
    name: 'Kullanılmayan Mekanik Şaft & Egzoz Yuvalarının Temiz Yönetimi',
    desc: 'Bağımsız e-aks seçildiğinde merkez şaft yuvasını ve egzoz borularını boş bırakan temiz parça hiyerarşisi.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron kuralına göre elektrikli aksta kullanılmayan şaftların fiziksel ağırlık ve çakışma yaratması engellenir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Parça slot kurgusu & alt difüzör uyumu',
  },
  {
    id: 'EAX-09',
    cat: CATEGORIES[1],
    sub: 'Motor Keşfi',
    name: 'Takılı Motorları Otomatik Tanıyan Dinamik Denetleyici (Percheron Ders #1)',
    desc: 'Hazır .pc dışında stok araçtan elle EV dönüşümü yapıldığında da takılı olan tüm motorları dinamik keşfeden Lua kontrolcüsü.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’da stok 4x2 dönüşümünde yaşanan "motor bulunamadı" arızasını en baştan kalıcı olarak önler.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'powertrain.getDevicesByCategory("motor") dinamik tarama',
  },
  {
    id: 'EAX-10',
    cat: CATEGORIES[1],
    sub: 'Dayanıklılık',
    name: 'Güçlendirilmiş Yarım Şaftlar ve Motor Takozları (Percheron Ders #5)',
    desc: 'Anlık yüksek EV torku ve sert kalkışlarda şaft kırılmasını ve motor gövdesi salınımını önleyen güçlendirilmiş beam/damping ayarları.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800’ün stok benzinli şaftları 800+ Nm anlık EV torkunda kırılabilir; özellikle launch ve rampa inişlerinde kritik.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'etk800_halfshafts_F/R_ev + yüksek mukavemetli motor mount',
  },

  // 03. Batarya, Kimya & Enerji Yerleşimi (12)
  {
    id: 'BAT-01',
    cat: CATEGORIES[2],
    sub: 'Ana Batarya',
    name: 'Şasi Altı Kaykay (Skateboard) Ana Batarya Paketleri (65 / 85 / 105 kWh)',
    desc: 'Taban sacı altına yayılan düşük ağırlık merkezli ana batarya seçenekleri; Sedan ve Wagon zeminine uygun.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Aracın yol tutuşunu iyileştiren ve gerçek menzil sağlayan ana enerji deposudur.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'Taban düğümleri & şasi altı boşluk ölçümü',
  },
  {
    id: 'BAT-02',
    cat: CATEGORIES[2],
    sub: 'Kompakt Yuva',
    name: 'etk800_fueltank Yuvasına Uyumlu Kompakt Arka Koltuk Altı Batarya',
    desc: 'Orijinal 50L yakıt deposunun yerine doğrudan takılan (ör. 35–45 kWh) hafif/kompakt veya menzil uzatma paketi.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’daki depo yerine batarya yaklaşımıyla stok araçtan parça menüsüyle hızlı EV dönüşümü sağlar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'etk800_fueltank yuvası uyumu',
  },
  {
    id: 'BAT-03',
    cat: CATEGORIES[2],
    sub: 'Ek Modüller',
    name: 'Orta Tünel (Center Tunnel) T-Tipi Ekstra Batarya Modülü',
    desc: 'Şaftsız Dual E-Axle düzeninde boş kalan orta şaft tünelini değerlendiren ek +15/20 kWh modül.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Merkez şaft olmadığı için ölü hacmi ağırlık merkezini bozmadan ekstra kapasiteye çevirir.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'EAX-08 (şaftsız düzenle uyumlu)',
  },
  {
    id: 'BAT-04',
    cat: CATEGORIES[2],
    sub: 'Ek Modüller',
    name: 'Ön Kaput Altı (Motor Bölmesi) Menzil Uzatıcı Batarya Paketi',
    desc: 'E-Axle kullanılan araçlarda boş kalan ön motor kaputu altına yerleşen yüksek kapasiteli ek batarya seçeneği (Frunk yerine).',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Percheron’un kabin arkası 240/600 kWh taşıyıcısının ETK 800 karşılığıdır; uzun menzil veya 50:50 ağırlık dengesi sunar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'EXT-09 Frunk ile karşılıklı dışlayıcı slot',
  },
  {
    id: 'BAT-05',
    cat: CATEGORIES[2],
    sub: 'Ek Modüller',
    name: 'Bagaj / Stepne Havuzu Yardımcı Batarya Paketi',
    desc: 'Stepne havuzu veya arka bagaj zemini altına eklenen kompakt yardımcı batarya modülü.',
    ref: "Percheron'dan Uyarlama",
    rec: 'İsteğe Bağlı',
    why: 'Drag veya polis kovalamaca ayarlarında arka aksa ekstra çekiş ağırlığı ve enerji verir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'Sedan/Wagon arka gövde düğüm farkı kontrolü',
  },
  {
    id: 'BAT-06',
    cat: CATEGORIES[2],
    sub: 'Muhasebe',
    name: 'Modüler Çoklu Batarya Toplama Mantığı (Tekil Çift Sayım Önleme)',
    desc: 'Birden fazla batarya yuvası (taban + tünel + depo) aynı anda takıldığında toplam kWh ve kütleyi tek kez doğru toplayan sistem.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Geliştirme Rehberi Adım 3 gereği modüler bataryaların enerjisinin çift sayılmasını veya kaybolmasını önler.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'energyStorage modül keşif & toplama Lua',
  },
  {
    id: 'BAT-07',
    cat: CATEGORIES[2],
    sub: 'Batarya Kimyası',
    name: 'Batarya Kimyası Seçenekleri (LFP / NMC Li-Ion / Deneysel CATL Solid-State)',
    desc: 'Aynı fiziksel muhafazada kapasiteyi koruyup Wh/kg yoğunluğuna göre paket kütlesini değiştiren kimya seçimi (Li-Ion 160 Wh/kg vs CATL 350 Wh/kg).',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’daki en ayırt edici özelliklerden biri; piste/yola göre araç ağırlığını yüzlerce kg hafifletme seçeneği sunar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'Aynı JBeam slotunda kütle/yoğunluk değişkeni',
  },
  {
    id: 'BAT-08',
    cat: CATEGORIES[2],
    sub: 'Fizik Boyutlandırma',
    name: 'Kapalı Hacim Hesabı (250 Wh/L) & Fizik Düğümlerine Kütle Dağıtımı (Ders #3)',
    desc: 'Kutu/konektör taşmaları hariç kapalı hacimden kWh hesabı ve batarya ağırlığının şasi node’larına dengeli dağıtımı.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #3: Dış ölçüden tahmin yanıltır, kütle tek noktaya binerse şasi esnemesi ve yol tutuş bozulur.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'ETK 800 alt şasi ölçümü',
  },
  {
    id: 'BAT-09',
    cat: CATEGORIES[2],
    sub: 'Ayar Menüsü',
    name: 'Parça Ayar Menüsünden Başlangıç Şarj Seviyesi (% SoC Tuning Slider)',
    desc: 'Araç oluşturulurken veya Tuning menüsünden başlangıç batarya doluluğunu %5–%100 arası seçebilme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Kesinlikle Olsun',
    why: 'Menzil, düşük batarya kısıtlaması ve şarj testleri için %100 dolu doğmayı beklemek zorunda bırakmaz.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'variables $charge / startingEnergyCapacity',
  },
  {
    id: 'BAT-10',
    cat: CATEGORIES[2],
    sub: 'Güvenlik',
    name: 'Kaza Anında Yüksek Voltaj Piro-Sigorta Kesicisi (HV Pyrofuse Cutoff)',
    desc: 'Belirli G kuvveti veya şasi deformasyonu aşıldığında çekiş akımını otomatik kesen gerçekçi güvenlik mantığı.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Percheron güvenlik kuralı ve postCrashBrake ile birlikte çalışarak gerçekçi EV kaza senaryosu sunar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'deformGroup / breakTriggerBeam + Lua enerji kesici',
  },
  {
    id: 'BAT-11',
    cat: CATEGORIES[2],
    sub: 'Hasar Fiziği',
    name: 'Ağır Çarpışmada Termal Kaçak / Batarya Yangını Fiziği',
    desc: 'Batarya paketi ciddi hasar aldığında duman, sıcaklık artışı ve opsiyonel yangın çıkması (chemEnergy/fire node).',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Kaza simülasyonu sevenler için etkileyici olsa da aşırı hassas ayarlanırsa normal sürüşte sinir bozucu olabilir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'batarya node chemEnergy ayarları',
  },
  {
    id: 'BAT-12',
    cat: CATEGORIES[2],
    sub: 'Geometri Kontrol',
    name: 'Tam Süspansiyon Sıkışması & Direksiyon Boşluk Doğrulaması (Ders #3)',
    desc: 'Batarya muhafazasının tam sıkışma, tam direksiyon ve süspansiyon hareketinde lastik veya şafta değmediğinin doğrulanması.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #3: Statik boşluk ölçümü yetmez; tüm hareket zarfında sıfır çakışma şarttır.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'JBeam / Blender çakışma testi',
  },

  // 04. Sürüş Modları, Çekiş (TCS/ESP) & Torque Vectoring (15)
  {
    id: 'DRV-01',
    cat: CATEGORIES[3],
    sub: 'Yol Modları',
    name: 'Yol Sürüş Modları (Eco / Comfort / Sport / Sport+ / Race / Off)',
    desc: 'ETK DSE üzerine oturan asfalt odaklı sürüş modları; güç limiti, gaz/direksiyon/amortisör/ESP davranışını koordine eder.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800’ün yerleşik Comfort/Sport/Sport+ DSE yapısını Percheron’un Eco/Race zenginliğiyle birleştirir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'etk_DSE_drivemodes genişletmesi',
  },
  {
    id: 'DRV-02',
    cat: CATEGORIES[3],
    sub: 'Arazi Modları',
    name: 'Arazi & Kötü Hava Modları (Snow / Off-Road / Sand / Mud — XC İçin)',
    desc: 'Percheron’daki arazi modlarının ETK 800 XC Cross-Country ve AWD modelleri için uyarlanmış gevşek zemin çekiş profilleri.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: '856xc Cross-Country versiyonunu gerçek bir elektrikli all-road makineye dönüştürür.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'DRV-01 + XC donanım/modül kapısı',
  },
  {
    id: 'DRV-03',
    cat: CATEGORIES[3],
    sub: 'Özel Mod',
    name: 'Özel Drift Modu (Arka Odaklı Güç + Ön Kilitsiz / Serbest Bırakma)',
    desc: 'AWD araçlarda torku büyük oranda arkaya aktaran, kayma açısına izin veren ve drift TV profili kullanan özel mod.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'ETK 800’de zaten 858_drift_M konsepti var; elektrikli drift için mükemmel uyum.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'AWD tork dağılım kontrolü + Drift TV',
  },
  {
    id: 'DRV-04',
    cat: CATEGORIES[3],
    sub: 'Kişisel Mod',
    name: 'Özelleştirilebilir Individual (Kişisel) Sürüş Modu',
    desc: 'Kullanıcının motor gücü, direksiyon sertliği, süspansiyon ve TV seviyesini ayrı ayrı seçip kaydedebildiği mod.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'Tuning menüsü ve ayrı UI kontrolü gerektirir; ana modlar oturduktan sonra eklenmesi daha sağlıklıdır.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Yüksek',
    dep: 'Özel UI uygulaması + profil saklama',
  },
  {
    id: 'DRV-05',
    cat: CATEGORIES[3],
    sub: 'Patinaj Kontrolü',
    name: 'Motor Bazlı Hassas Patinaj Kontrolü (Per-Motor EV TCS)',
    desc: 'Her elektrik motorunun sürdüğü tekerleği bağımsız izleyip milisaniye hızında yalnızca kayan motorun komutunu azaltan EV TCS.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’un en güçlü özelliklerinden biri; içten yanmalı TCS’den çok daha pürüzsüz ve hızlı tutunma sağlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'Motor-tekerlek eşleştirme tablosu + Lua TCS',
  },
  {
    id: 'DRV-06',
    cat: CATEGORIES[3],
    sub: 'Stabilite (ESP)',
    name: 'ETK DSE Uyumlu Gelişmiş Stabilite Kontrolü (EV ESP / Yaw Control)',
    desc: 'Araç sürücünün istediği yönden saptığında fren veya karşı taraf motor müdahalesi ile yön kararlılığını koruyan ESP.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Yüksek güçlü EV’lerin ani tork nedeniyle savrulmasını önler; ESP Off seçeneği de korunur.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'etk_DSE yawControl + motor/fren entegrasyonu',
  },
  {
    id: 'DRV-07',
    cat: CATEGORIES[3],
    sub: 'Torque Vectoring',
    name: 'Seçilebilir Torque Vectoring (TV) Profilleri (Off / Normal / Sport-Race / Drift / Off-Road)',
    desc: 'ESP’den bağımsız seçilebilen sağ-sol motor tork yönlendirme mantığı; virajda dış tekerleğe fazla tork verip dönüşü keskinleştirir.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Tri-Motor ve Quad-Motor ETK 800’ü sıradan EV’lerden ayıran en büyük sürüş teknolojisidir.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'En az bir Dual E-Axle (EAX-06)',
  },
  {
    id: 'DRV-08',
    cat: CATEGORIES[3],
    sub: 'TV Güvenlik Kuralı',
    name: 'Direksiyon Merkezdeyken Sıfır TV Tork Farkı Garantisi (Ders #7)',
    desc: 'Direksiyon merkez ölü bölgesindeyken sağ ve sol motor komut farkını sıfırlayan kontrolcü koruması.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #7: ESP Off + Race TV seçiliyken tam gazda bir tarafa çekme (sol 1.0 / sağ 0.20) hatasını önler.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'Direksiyon açısı ölü bölge filtresi',
  },
  {
    id: 'DRV-09',
    cat: CATEGORIES[3],
    sub: 'Özel Manevra',
    name: 'Quad-Motor Yerinde Dönüş (Point Turn / Tank Turn)',
    desc: 'Yalnızca tüm akslarda Dual E-Axle varken ve araç tam duruyorken aktif edilebilen, iki tarafı zıt yönde döndüren manevra.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Percheron’un imza özelliklerinden biri; Quad-Motor ETK 800 XC veya şov aracı için müthiş bir vitrin özelliği.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'PWR-06 Quad-Motor + hız=0 + fren/emniyet kilidi',
  },
  {
    id: 'DRV-10',
    cat: CATEGORIES[3],
    sub: 'Kalkış',
    name: 'Kalkış Kontrolü (EV Launch Control)',
    desc: 'Fren + tam gaz basılıyken motorları ön yüklemeye alıp fren bırakıldığında lastik tutunma sınırında maksimum ivmelenme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'ETK DSE’de zaten twoStepLaunch bulunuyor; EV karakterine uyarlandığında 0–100 rekorları için harika çalışır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'DRV-05 Per-Motor TCS + brake/throttle eşzamanlı kontrol',
  },
  {
    id: 'DRV-11',
    cat: CATEGORIES[3],
    sub: 'Performans Tuşu',
    name: 'Anlık Güç Artışı / Push-to-Pass (Overboost Tuşu)',
    desc: '10 saniye boyunca %10–15 ek tepe gücü açan ve soğuma süresi (cooldown) olan sportif sollama tuşu.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'ttSport+ ve 8e-R modellerine Porsche/Audi tarzı oyun içi heyecan katar.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'Termal limit kontrolü + tuş ataması',
  },
  {
    id: 'DRV-12',
    cat: CATEGORIES[3],
    sub: 'Mod Hafızası',
    name: 'Kural P08 Başlangıç Varsayılanları, Reset Hafızası ve Donanım Kapısı',
    desc: 'Kayıtsız başlangıçta Comfort/Normal + TV Off; Sport başlangıç parçası desteği; Ctrl+R’de son modun donanım uyumu kontrol edilerek geri yüklenmesi.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Kural P08: Donanım değiştiğinde geçersiz modda takılı kalmayı önler, sıfırlamada kullanıcı deneyimini korur.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Mod kalıcılık Lua + donanım kontrolü',
  },
  {
    id: 'DRV-13',
    cat: CATEGORIES[3],
    sub: 'Verimlilik Limiti',
    name: 'Eco Modu Azami Hız ve Güç Sınırlaması (Örn. 130 km/sa veya 65 mph)',
    desc: 'Pedal eğrisini bozmadan Eco modunda hız sınırını ve azami çekiş gücünü sınırlandıran mod kuralı.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Percheron Kural P09 ile uyumlu şekilde pedal tepkisini değiştirmeden gerçekçi Eco menzili sağlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'DRV-01 + hız/güç tavanı',
  },
  {
    id: 'DRV-14',
    cat: CATEGORIES[3],
    sub: 'Hız Kontrolü',
    name: 'Vale Modu ve Kullanıcı Ayarlı Hız Sınırlayıcı (Valet / Speed Limiter)',
    desc: 'Gücü %35’e ve hızı 70 km/sa’e sabitleyen Vale modu veya kullanıcı ayarlı hız limiti.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Gerçek otomobil menülerinde bulunur; rol yapma/Kariyer için hoş ama öncelikli değil.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Düşük',
    dep: 'Sürüş modu veya UI toggle',
  },
  {
    id: 'DRV-15',
    cat: CATEGORIES[3],
    sub: 'AWD Ayarı',
    name: 'Kullanıcı Ayarlı Ön/Arka Tork Dağıtım Kaydırıcısı (AWD Bias Tuning)',
    desc: 'Tuning menüsünden veya anlık olarak ön/arka tork dağılım oranını (%0–100 arka) ayarlayabilme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Pist ve drift sürücüleri için aracı tek tıkla önden çekişli dengeden arkadan itişli karaktere yaklaştırır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'Dual / Tri / Quad AWD tork yöneticisi',
  },

  // 05. Rejenerasyon, Frenleme & Pedal Kontrolü (8)
  {
    id: 'REG-01',
    cat: CATEGORIES[4],
    sub: 'Rejen Kademeleri',
    name: 'Çok Kademeli Rejeneratif Fren Kolu (Off / Auto / 1–5 Kademe + Kısayol)',
    desc: 'Percheron motor freni kolunun ETK 800 uyarlaması: kulakçık/kısayol ile Off, hıza/eğime duyarlı Auto ve 5 elle rejen seviyesi.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’un güçlü yönlerinden biri; sürüş hissini ve menzili doğrudan kontrol ettirir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'gtevPercheronMotorBrake benzeri Lua kontrolcüsü',
  },
  {
    id: 'REG-02',
    cat: CATEGORIES[4],
    sub: 'Tek Pedal',
    name: 'Tek Pedal Sürüş (One-Pedal Driving — 0 km/sa Tam Durma + Auto-Hold)',
    desc: 'B modunda veya yüksek rejen kademesinde gaz bırakıldığında aracı sarsıntısız 0 km/sa hızda durdurup tutan mantık.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Modern EV binek araçların vazgeçilmez şehir içi özelliğidir; düşük hızda geri kaymayı da önler.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'REG-01 + düşük hız tutma freni',
  },
  {
    id: 'REG-03',
    cat: CATEGORIES[4],
    sub: 'Fren Entegrasyonu',
    name: 'Harmanlanmış Frenleme (Blended Braking — Rejen + Hidrolik + ABS Kesintisi)',
    desc: 'Fren pedalına basıldığında önce elektrik motorlarıyla maksimum rejenerasyon yapıp yetmediğinde hidrolik kaliperleri devreye sokma; ABS tetiklenince rejeni kesme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Pistte ve kaygan zeminde ABS ile rejenin tekerleği kilitlemesini önler, enerji geri kazanımını maksimize eder.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'Fren pedalı girişi okuma + ABS durumu izleme',
  },
  {
    id: 'REG-04',
    cat: CATEGORIES[4],
    sub: 'Pedal Kuralı',
    name: 'Kural P09 Ortak Gaz Pedalı Tepkisi (Tüm Modlarda Aynı Pedal Haritası)',
    desc: 'Eco/Normal/Sport/Race modlarının hiçbirine özel pedal çarpanı/eğrisi eklememe; mod farkını güç ve hız tavanıyla verme.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Kural P09: Sürücünün gaz kontrolünde öngörülebilirliği korur, mod değiştirince ani sıçrama veya uyuşukluk yaratmaz.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'REG-05 ile karşılıklı dışlayıcı — birini seçin!',
  },
  {
    id: 'REG-05',
    cat: CATEGORIES[4],
    sub: 'Pedal Kuralı (Alt.)',
    name: '[Alternatif] Moda Özel Gaz Pedalı Eğrisi (P09 ile Karşılıklı Dışlayıcı)',
    desc: 'Eco’da yumuşak S-eğrisi, Sport+’da daha keskin ilk gaz tepkisi isteyen kullanıcılar için alternatif yaklaşım.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilmez / Gerekli Değil',
    why: 'Percheron Kural P09 özellikle bunu yasaklar; illa istenirse ayrı bir "Pedal Eğrisi" opsiyonu olarak düşünülebilir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'REG-04 seçilirse bu Olmasın olmalı',
  },
  {
    id: 'REG-06',
    cat: CATEGORIES[4],
    sub: 'Park Sürtünmesi',
    name: 'Park & Boşta Sıfır Komut Sürtünme/Sürüklenme Torku Düzeltmesi (Ders #7)',
    desc: 'Park/Boş konumunda ve motor komutu sıfırken motor başına görülen artık sürtünme torkunu (~1.2 Nm) tamamen kesen mantık.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #7: Araç park hâlindeyken görülen titreşim ve hafif hareketlenmeyi kökünden çözer.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Park/Boş çekiş izni kilidi',
  },
  {
    id: 'REG-07',
    cat: CATEGORIES[4],
    sub: 'Düşük Hız',
    name: 'Açılır/Kapanır Sürünme Modu (Creep Mode — Fren Bırakınca İlerleme)',
    desc: 'Otomatik şanzıman alışkanlığı olanlar için D/R konumunda fren bırakılınca ~6 km/sa ile yumuşak ilerleme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Tek pedal sürüşü (REG-02) sevenler genelde Creep istemez; opsiyonel bir ayar olarak hoş olur.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'Düşük hız tork kontrolü',
  },
  {
    id: 'REG-08',
    cat: CATEGORIES[4],
    sub: 'Fren Lambası',
    name: 'Güçlü Rejende Otomatik Fren Lambası & Acil Durum Yanıp Sönme',
    desc: 'Rejen kaynaklı yavaşlama belirli G eşiğinin (~0.13g) üzerine çıktığında fren lambalarını yakma ve sert frende flaşör.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'ETK 800’de adaptiveBrakeLights zaten var; rejen sinyaliyle bağlandığında hem gerçekçi hem trafikte güvenli olur.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'electrics.brakelights + ivmeölçer eşiği',
  },

  // 06. Süspansiyon, Yükseklik & Direksiyon (12)
  {
    id: 'SUS-01',
    cat: CATEGORIES[5],
    sub: 'Havalı Süspansiyon',
    name: 'EV Adaptif Havalı Süspansiyon (Std / Wide / XC İçin Kabin Yükseklik Kontrolü)',
    desc: 'Sürücünün ön, arka veya tüm aksların hedef yüksekliğini 10–15 mm adımlarla (-40 mm ile +50 mm arası) kabinden ayarlaması.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’un EV Adaptive Air sisteminin binek/XC karşılığıdır; piste basık, araziye yüksek geçiş sağlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'Özel EV Air Strut F & Air Spring R JBeam + Lua',
  },
  {
    id: 'SUS-02',
    cat: CATEGORIES[5],
    sub: 'Seviyeleme',
    name: 'Bağımsız Sol-Sağ Devre Ölçümü ve Arka Yük Dengeleme (Self-Leveling)',
    desc: 'Sol ve sağ hava devrelerini ayrı ölçen, bagaj yükü veya römork takıldığında aracı otomatik teraziye getiren valf kontrolü.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Percheron standardıyla uyumlu olarak viraj/yük altında tek tarafa çökme veya çapraz kilitlenmeyi önler.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'SUS-01 + sol/sağ ayrı sensör okuma',
  },
  {
    id: 'SUS-03',
    cat: CATEGORIES[5],
    sub: 'Otomatik Yükseklik',
    name: 'Hıza Duyarlı Otoyol Alçaltma (Autobahn Aero Lowering)',
    desc: '120–140 km/sa üzerinde hava direncini düşürmek için süspansiyonu otomatik -15/-20 mm alçaltıp yavaşlayınca yükseltme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Alman EV sedan/wagon ruhuna çok yakışır ve yüksek hız stabilitesini belirgin iyileştirir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'SUS-01 havalı süspansiyon',
  },
  {
    id: 'SUS-04',
    cat: CATEGORIES[5],
    sub: 'Ön Kaldırma',
    name: 'Kasis / Rampa İçin Ön Burun Kaldırma (Front Axle Nose Lift)',
    desc: 'Düşük hızda tek tuşla yalnızca ön aksı +35 mm kaldırıp 40 km/sa geçilince otomatik indiren sistem.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Alçak ön lip’li ttSport/Rennspecht versiyonlarında rampa ve kasis sürtmelerini önler.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'SUS-01 ön yükseklik hedefi kontrolü',
  },
  {
    id: 'SUS-05',
    cat: CATEGORIES[5],
    sub: 'Park Yüksekliği',
    name: 'Parkta İniş-Biniş Kolaylığı (Park Kneel / Easy Entry)',
    desc: 'Park (P) konumuna alınınca aracı hafifçe alçaltıp sürüşe geçince seçili yüksekliğe dönme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Görsel şov olarak güzel; özellikle XC veya yüksek ayarlarda fark edilir.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Düşük',
    dep: 'SUS-01 + P vitesi durumu',
  },
  {
    id: 'SUS-06',
    cat: CATEGORIES[5],
    sub: 'Reset Davranışı',
    name: 'Ctrl+R Reset Sonrası Yükseklik Hafızası vs Yeni Araç Fabrika Seviyesi (Ders #8)',
    desc: 'Aynı araç Ctrl+R ile sıfırlandığında sürücünün son ön/arka yükseklik hedeflerini geri getirme; yeni oluşturulan araçta fabrika seviyesinden başlama.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #8: Testlerde tutarlılığı ve kullanıcı beklentisini korumak için ayrı doğrulanması gereken zorunlu davranış.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'SUS-01 kalıcı state ayrımı',
  },
  {
    id: 'SUS-07',
    cat: CATEGORIES[5],
    sub: 'Adaptif Amortisör',
    name: 'Mod Bağlantılı Adaptif Amortisörler (Yerleşik adaptiveFront/RearDamper)',
    desc: 'ETK 800’de zaten mevcut olan adaptiveFrontDamper ve adaptiveRearDamper kontrolcülerini EV sürüş modlarına bağlama.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Orijinal ETK 800 JBeam’de hazır altyapı var! Çok az eforla Percheron’daki ESP-bağlı amortisör davranışını verir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'etk800_strut_F_adaptive / shock_R_adaptive + DSE',
  },
  {
    id: 'SUS-08',
    cat: CATEGORIES[5],
    sub: 'Aktif Viraj Denge',
    name: 'Aktif Viraj Denge Çubuğu Kontrolü (Yerleşik adaptiveSwayBar)',
    desc: 'ETK 800’ün adaptiveFrontSwayBar / adaptiveRearSwayBar sistemini ağır EV batarya kütlesine göre sertlik ayarlı çalıştırma.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Kesinlikle Olsun',
    why: 'Batarya ağırlığının getirdiği gövde salınımını mevcut ETK altyapısını yeniden kullanarak çözer.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'etk800_swaybar_F/R aktif ayarları',
  },
  {
    id: 'SUS-09',
    cat: CATEGORIES[5],
    sub: '4 Teker Yönlendirme',
    name: 'Arka Aks Yönlendirme (Rear-Axle Steering / 4WS — Düşük & Yüksek Hız)',
    desc: 'Düşük hızda dönüş çapını küçültmek için arka tekerleri ters yöne (~3–5°), yüksek hızda stabilite için aynı yöne (~2°) çeviren sistem.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Ağır bir EV sedan/wagon’un dar virajlarda küçük otomobil gibi çevik hissettirmesini sağlar.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Yüksek',
    dep: 'Arka aks direksiyon hydro beam + hıza duyarlı Lua',
  },
  {
    id: 'SUS-10',
    cat: CATEGORIES[5],
    sub: 'Direksiyon',
    name: 'Sürüş Modu Bağlantılı Değişken Elektrikli Direksiyon (Adaptive EPS)',
    desc: 'ETK 800’deki etk800_power_steering_adaptive parçasını Eco/Comfort/Sport+/Drift modlarına göre tork geri bildirimiyle uyarlama.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Altyapı araçta hazır; EV sürüş modlarının direksiyondan hissedilmesini sağlar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'etk800_power_steering_adaptive',
  },
  {
    id: 'SUS-11',
    cat: CATEGORIES[5],
    sub: 'Aktif Süspansiyon',
    name: 'Aktif Şahlanma & Dalış Önleme (Active Anti-Squat / Anti-Dive Pitch Control)',
    desc: 'Sert gazda arka hava yaylarını/amortisörü, sert frende önleri anlık sertleştirerek burun kalkması ve dalmayı azaltma.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: '800+ kW güçlerde çok etkilidir ama SUS-01 ve SUS-07 olmadan çalışmaz; ileri faz için uygun.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Yüksek',
    dep: 'SUS-01 + SUS-07 + ivmeölçer kontrolü',
  },
  {
    id: 'SUS-12',
    cat: CATEGORIES[5],
    sub: 'Dayanıklılık',
    name: 'Rampa İnişi İçin Güçlendirilmiş Alt Şasi & Takoz Sönümlemesi (Ders #6)',
    desc: 'Ağır batarya kütlesiyle rampa inişi/zıplama sonrasında ilk kırılan bağlantıların oluşmaması için hızlı sönümleme ve bump-stop geçiş ayarı.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #6: Yüksek kütlenin rampa inişinde ön süspansiyon bağlantılarını kırmasını önler.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'beamDampFast / boundZone geçiş ayarları + QA-07 testi',
  },

  // 07. Jant, Lastik & Fren Donanımı (8)
  {
    id: 'BRK-01',
    cat: CATEGORIES[6],
    sub: 'Porya Bütünlüğü',
    name: 'Jant/Porya Geometri Bütünlüğü — Sabit Işın Sayısı Ezilmemesi (Ders #2)',
    desc: 'EV aks/porya JBeam dosyalarında wheel_F_5 ve wheel_R_5 yuvalarındaki seçili jantın kendi ölçü ve ışın sayısını asla ezmeme.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #2: Sabit yazılan porya değerleri stok veya modlu jantların geometrisini bozar ve tekerlek hız hatasına yol açar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'etk800_wheeldata_F / _R temiz şablon',
  },
  {
    id: 'BRK-02',
    cat: CATEGORIES[6],
    sub: 'Lastik',
    name: 'EV Eco Düşük Yuvarlanma Dirençli Yüksek Yük Lastikleri',
    desc: 'Batarya ağırlığını taşıyacak yüksek yük endeksli ve düşük sürtünme katsayılı uzun menzil yol lastikleri.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Percheron’daki EV Road lastik yaklaşımının ETK 800 18"/19" jantlara uyarlanmış menzil odaklı versiyonudur.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'common/wheels_5lug uyumlu lastik JBeam',
  },
  {
    id: 'BRK-03',
    cat: CATEGORIES[6],
    sub: 'Lastik',
    name: 'EV UHP Sport ve Pist Yarı-Slick / Speed Slick Lastikleri',
    desc: 'Anlık 1.000+ Nm EV torkunu yere aktarabilen yüksek tutunmalı EV Sport ve Pist lastikleri.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Yüksek güçlü ttSport / 8e-R modellerinde stok lastikler patinajdan kurtulamaz; tutunma dengesi için gereklidir.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Widebody 19"/20" lastik ebatları',
  },
  {
    id: 'BRK-04',
    cat: CATEGORIES[6],
    sub: 'Lastik',
    name: 'EV All-Terrain (XC Arazi) ve Kış / Kar Lastikleri',
    desc: '856xc Cross-Country ve kar/çamur testleri için özel hamurlu arazi ve kış lastikleri.',
    ref: "Percheron'dan Uyarlama",
    rec: 'İsteğe Bağlı',
    why: 'DRV-02 arazi modları ve XC versiyonları seçilirse anlam kazanır; standart oyun AT lastikleri de mevcut.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'XC jant uyumu',
  },
  {
    id: 'BRK-05',
    cat: CATEGORIES[6],
    sub: 'Jant',
    name: 'Aerodinamik EV Jantları ve Jant Kapakları (18" / 19" / 20" / 21")',
    desc: 'ETK 800 tasarım diline uygun kapalı türbin/aero EV jant modelleri (Blender → DAE).',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'Görsel olarak harika durur ama sıfırdan 3D jant modelleme eforu yüksek; önce stok ETK jantlarıyla sistem oturmalı.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Yüksek',
    dep: '3D jant DAE + wheel_5lug uyumu + Ders #4 DAE kontrolü',
  },
  {
    id: 'BRK-06',
    cat: CATEGORIES[6],
    sub: 'Fren Donanımı',
    name: 'EV Fren Yükseltmeleri, Rejen Uyumlu Balata ve Renkli Kaliperler',
    desc: 'ETK 800’ün Sport, Carbon-Ceramic ve Race frenlerini EV kütlesine uyarlama; elektrik mavisi/bakır renkli EV kaliper seçenekleri.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Mevcut etk800_brakes.jbeam çok zengin; düşük toz/yüksek termal EV balata ve renk dokunuşu kolay ve şıktır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'etk800_brakes.jbeam materyal & tork ayarı',
  },
  {
    id: 'BRK-07',
    cat: CATEGORIES[6],
    sub: 'Park Freni',
    name: 'Elektronik Park Freni (EPB) ve Yokuş Kalkış / Auto-Hold Desteği',
    desc: 'Park (P) seçildiğinde veya tam duruşta otomatik tutan elektronik park freni mantığı.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'REG-02 Tek Pedal Sürüş ve REG-06 park sıfır tork düzeltmesi ile birleştiğinde yokuşta kaçırmayı tamamen çözer.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'BeamNG parkingbrake/auto-hold entegrasyonu',
  },
  {
    id: 'BRK-08',
    cat: CATEGORIES[6],
    sub: 'Sensör',
    name: 'Lastik Basınç ve Sıcaklık İzleme Sistemi (TPMS Telemetrisi)',
    desc: 'Gösterge veya bilgi ekranında lastik basınç/sıcaklık uyarısı (ETK 800 glowMap’te lowpressure hazır!).',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'etk800.jbeam içinde lowpressure göstergesi zaten tanımlı; pist modunda sıcaklık takibi hoş bir detay olur.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'tekerlek sıcaklığı/basınç okuma Lua',
  },

  // 08. Kokpit, Dijital Gösterge & Ekranlar (10)
  {
    id: 'UI-01',
    cat: CATEGORIES[7],
    sub: 'Dijital Gösterge',
    name: 'EV Dijital Gösterge Paneli (gauges_screen.html/js — kW/Rejen, % SoC, Menzil, P/R/N/D/B)',
    desc: 'ETK 800’ün mevcut gauges_screen.html/js ekranını devir/yakıt yerine anlık kW güç-rejen barı, % batarya, tahmini menzil, kWh/100km ve P/R/N/D/B gösterecek şekilde EV’ye dönüştürme.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Kabin içi sürüşte EV kullandığınızı hissettiren en kritik görsel unsur; ETK 800’ün HTML/SVG kadran altyapısı buna çok müsait.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'vehicles/etk800/gauges_screen + EV customModules verisi',
  },
  {
    id: 'UI-02',
    cat: CATEGORIES[7],
    sub: 'Tema',
    name: 'Sürüş Moduna Göre Renk & Tema Değiştiren Gösterge Arayüzü',
    desc: 'Eco’da yeşil/mavi verimlilik odaklı, Comfort’ta sade, Sport+/Race’te kırmızı performans & sıcaklık/G-metre odaklı kadran görünümü.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'gauges_screen HTML/CSS içinde düşük eforla modern BMW i / Porsche Taycan tarzı premium kokpit hissi yaratır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'UI-01 + sürüş modu electrics sinyali',
  },
  {
    id: 'UI-03',
    cat: CATEGORIES[7],
    sub: 'Orta Ekran',
    name: 'Orta Bilgi-Eğlence Ekranında (navi_screen) Canlı Enerji Akışı & 4-Teker Tork/Yükseklik',
    desc: 'ETK 800 navi_screen.html içine enerji akış diyagramı, 4 teker anlık kW/TV çubukları, süspansiyon yüksekliği ve sürüş modu bilgisi ekleme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'TV, Point Turn ve havalı süspansiyonun çalıştığını oyun içindeki orta ekrandan canlı izlemek büyük keyif verir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'navi_screen HTML/JS özel sayfası',
  },
  {
    id: 'UI-04',
    cat: CATEGORIES[7],
    sub: 'UI App',
    name: 'BeamNG Oyun İçi EV Hızlı Kontrol UI Uygulaması (Mod / Yükseklik / Rejen / Point Turn)',
    desc: 'Ekran köşesine koyulabilen özel UI App: rejen seviyesi, ön/arka havalı süspansiyon yüksekliği, TV profili, Point Turn ve anlık batarya verisi.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Klavye kısayollarını ezberlemeden tüm gelişmiş EV özelliklerini fareyle tek tıkla yönetmeyi ve test etmeyi sağlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'ui/modules/apps/ altında BeamNG Angular/Vue uygulaması',
  },
  {
    id: 'UI-05',
    cat: CATEGORIES[7],
    sub: 'Uyarı Işıkları',
    name: 'Kokpit EV Uyarı Işıkları (Düşük Pil, Kaplumbağa/Güç Kısıtı, HV Arıza, TV Aktif)',
    desc: 'etk800.jbeam glowMap ve dijital ekranda düşük SoC, aşırı ısınma güç kısıtlaması (Turtle Mode), HV kesici ve ESP/TCS ikonları.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Termal kısıt veya kaza sonrası HV kesildiğinde sürücüye net geri bildirim verir.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'glowMap / gauges_screen ikaz alanları',
  },
  {
    id: 'UI-06',
    cat: CATEGORIES[7],
    sub: 'Kokpit Tetikleyicileri',
    name: 'Kokpit İçi Etkileşimli Tetikleyiciler (Vehicle Triggers — Kaput/Şarj Kapağı/Mod Butonu)',
    desc: 'Aracın içinde/dışında fare ile tıklanabilen BeamNG tetikleyicileri: şarj kapağı aç/kapat, frunk aç, sürüş modu seç.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'etk800_default.interaction.json altyapısı zaten mevcut; gerçekçiliği artırır ama şart değil.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'triggers + triggerEventLinks JBeam',
  },
  {
    id: 'UI-07',
    cat: CATEGORIES[7],
    sub: 'İç Donanım',
    name: 'EV Vites Seçici & Orta Konsol Donanımı (etk800_shifter_EV)',
    desc: 'Manuel/Otomatik vites kolu yerine şık EV kristal/tuşlu P-R-N-D-B vites seçici parçası.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'İç mekan bütünlüğünü tamamlar; basit bir 3D vites kolu düzenlemesi gerektirir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'Blender içi düzenleme + DAE dışa aktarım',
  },
  {
    id: 'UI-08',
    cat: CATEGORIES[7],
    sub: 'İç Donanım',
    name: 'EV İç Mekân Döşeme Detayları ve Ambiyans Aydınlatması',
    desc: 'Mavi/bakır dikişler, EV kapı eşiği ve sürüş moduna duyarlı iç ambiyans ışık şeridi.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'Estetik bir dokunuştur ancak sürüş mekaniği oturmadan zaman harcamaya değmez.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Orta',
    dep: 'materyal/glowMap + iç mekân mesh',
  },
  {
    id: 'UI-09',
    cat: CATEGORIES[7],
    sub: 'HUD',
    name: 'Ön Cam Head-Up Display (HUD) Yansıtma Projeksiyonu',
    desc: 'Ön camda şeffaf hız, mod ve güç bilgisi yansıtan sanal HTML ekran.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilmez / Gerekli Değil',
    why: 'Kamera açısına göre hizalanması zor ve çoğu oyuncu kokpitte zaten gauges_screen kullanıyor.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Yüksek',
    dep: 'Ön cam içi özel UV mesh + HTML ekran',
  },
  {
    id: 'UI-10',
    cat: CATEGORIES[7],
    sub: 'Tuş Atamaları',
    name: 'Özel Klavye / Direksiyon Seti Tuş Atamaları (input_actions.json)',
    desc: 'Rejen artır/azalt, Point Turn, Ön/Arka/Tüm Yükseklik, Overboost ve Şarj için BeamNG Controls menüsünde özel atanabilir tuşlar.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Direksiyon seti veya gamepad kullananlar UI’a tıklamadan rejen ve yüksekliği anlık değiştirebilir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'input_actions.json + inputmaps',
  },

  // 09. Ses Tasarımı (6)
  {
    id: 'SND-01',
    cat: CATEGORIES[8],
    sub: 'Motor Sesi',
    name: 'Gerçekçi Ön/Arka Elektrik Motoru & İnvertör İnce Sesi (EV Whine)',
    desc: 'Devre ve tork yüküne göre ton değiştiren, rejen sırasında farklı harmonik üreten yüksek kaliteli elektrik motor sesi.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Ses olmadan EV hızlanma hissiyatı çok yapay kalır; tork ve hız algısını doğrudan verir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'BeamNG motor soundConfig + örnek/sentez ses',
  },
  {
    id: 'SND-02',
    cat: CATEGORIES[8],
    sub: 'Yaya Uyarısı',
    name: 'AVAS Yaya Uyarı Sesi (<30 km/sa Düşük Hız Vızıltısı & Geri Vites Sinyali)',
    desc: '30 km/sa altında dışarıdan duyulan düşük frekanslı uzaysal AVAS tonu ve R konumunda yumuşak geri vites uyarısı.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Gerçek AB/Alman EV regülasyonudur; dış kamerada araca müthiş bir modern kimlik kazandırır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'Hıza ve vitese bağlı soundscape Lua',
  },
  {
    id: 'SND-03',
    cat: CATEGORIES[8],
    sub: 'Sentetik Ses',
    name: 'Sürüş Moduna Bağlı Seçilebilir Fütüristik EV Ses Profilleri (IconicSounds Tarzı)',
    desc: 'Eco’da neredeyse sessiz, Sport+/Race’te güçlü uzay/türbin tınısı üreten kabin içi opsiyonel ses profili.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'BMW IconicSounds benzeri premium deneyim sunar ama istemeyenler için kapatılabilir olmalı.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'Mod duyarlı ses katmanı + kapatma seçeneği',
  },
  {
    id: 'SND-04',
    cat: CATEGORIES[8],
    sub: 'Sentetik Egzoz',
    name: 'Açılır/Kapanır Sentetik İçten Yanmalı / Egzoz Sesi (e-Shift Eşlikçisi)',
    desc: 'EAX-07 sanal şanzımanla birlikte çalışan sahte vites değişim ve spor egzoz hoparlör sesi.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'Sadece EAX-07 seçilirse anlamlıdır; saf EV ses tasarımı öncelikli olmalı.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Orta',
    dep: 'EAX-07 sanal şanzıman',
  },
  {
    id: 'SND-05',
    cat: CATEGORIES[8],
    sub: 'Sistem Sesleri',
    name: 'HV Kontaktor Açılış Rölesi & Şarj/Rejen Akustik Geri Bildirimleri',
    desc: 'Aracı çalıştırırken röle kapanma "klik" sesi, hızlı şarj başlangıç/bitiş sinyali ve mod değişim tonu.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Küçük ama kalite algısını çok yükselten ince detaylardır.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'Lua sound.playOnce2d/3d çağrıları',
  },
  {
    id: 'SND-06',
    cat: CATEGORIES[8],
    sub: 'Akustik Yalıtım',
    name: 'Sessiz EV Kabin İzolasyonu & Rüzgar/Yol NVH Dengesi',
    desc: 'Motor gürültüsü olmadığı için kabin içi ses yalıtımı (cabinFilterCoef) ve lastik/rüzgar ses dengesinin rafine edilmesi.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Gerçekçi EV sürüşünde yol/rüzgar sesi ve motor vızıltısı dengesi kaliteyi belirler.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'body JBeam sounds ayarları',
  },

  // 10. Dış Tasarım, Aerodinamik & 3D Modeller (12)
  {
    id: 'EXT-01',
    cat: CATEGORIES[9],
    sub: 'Ön Tasarım',
    name: 'Kapalı Aerodinamik EV Ön Izgara / Böbrek Seçenekleri (LED Çerçeveli / Düz)',
    desc: 'Ön radyatör açıklığını küçülten veya kapatan, elektrikli ETK kimliği taşıyan özel ön panjur/tampon parçası.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Dışarıdan bakıldığında aracın benzinli/dizel ETK 800’den ilk bakışta ayrılmasını sağlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Blender ızgara/tampon eki + DAE',
  },
  {
    id: 'EXT-02',
    cat: CATEGORIES[9],
    sub: 'Arka Tasarım',
    name: 'Egzozsuz Temiz EV Arka Difüzörler (Standart / ttSport / Widebody)',
    desc: 'ETK 800 arka tamponundaki tekli/çiftli egzoz çıkışlarını kaldıran tamamen kapalı aerodinamik EV difüzörler.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Kesinlikle Olsun',
    why: 'Egzozsuz EV aracın arkasında boş egzoz deliği kalması amatör görünür; temiz EV difüzörü şarttır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'etk800_bumper_R diffüzör slotlarına uygun DAE',
  },
  {
    id: 'EXT-03',
    cat: CATEGORIES[9],
    sub: 'Alt Aerodinami',
    name: 'Tam Düz Aerodinamik Batarya Alt Koruması (EV Undertray)',
    desc: 'Alt şasiyi düzleyip sürtünme katsayısını (Cd) azaltan ve bataryayı darbeden koruyan tam boy alt koruma plakası.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'HEM görsel alt koruma hem gerçekçi aerodinamik menzil kazancı sağlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'etk800_undertray + dragCoef ayarı',
  },
  {
    id: 'EXT-04',
    cat: CATEGORIES[9],
    sub: 'Aktif Aero',
    name: 'Aktif Arka Spoiler ve Hava Freni (Hız & Fren Tepkili Airbrake)',
    desc: 'Yüksek hızda açılan, Sport+/Race modunda yükselen ve sert frende dikleşerek yere basma/frenleme sağlayan hareketli arka kanat.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: '8e-R veya Rennspecht EV amiral gemisine çok yakışır; hydro/torsionBar ile kolayca hareket ettirilir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'Spoiler JBeam hydro + hız/fren Lua',
  },
  {
    id: 'EXT-05',
    cat: CATEGORIES[9],
    sub: 'Aktif Aero',
    name: 'Aktif Ön Tampon Hava Perdeleri / Panjurları (Active Grille Shutters)',
    desc: 'Batarya ve invertör soğukken kapalı kalarak aerodinamiyi artıran, ısınınca açılan hareketli ön panjur kanatçıkları.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'Detay olarak şık ama sürüş hissiyatına katkısı az ve ek animasyon/mesh işi çıkarır.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Orta',
    dep: 'THM-02 termal sistem + prop animasyonu',
  },
  {
    id: 'EXT-06',
    cat: CATEGORIES[9],
    sub: 'Şarj Kapağı',
    name: 'Çamurluk Üstü Animasyonlu Şarj Kapağı ve LED Dolum Göstergesi',
    desc: 'Ön veya arka çamurlukta açılabilen CCS2/NACS şarj kapağı ve yeşil/mavi yanıp sönen LED durum halkası.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Şarj simülasyonu (THM-04/05) istenirse harika bir görsel karşılık sunar; çamurluk mesh kesimi gerektirir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Yüksek',
    dep: 'Fender/Quarterpanel 3D revizyonu + glowMap',
  },
  {
    id: 'EXT-07',
    cat: CATEGORIES[9],
    sub: 'Logolar',
    name: 'EV Model Logoları & Rozetleri (840e, 850e, 850xe, 850xce, ttSport e, 8e-R)',
    desc: 'etk800_lettering yuvasına uygun yeni EV bagaj yazıları ve çamurluk rozetleri.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron’daki parça ve konfigürasyon kimliğini netleştirir; düşük eforla profesyonel görünüm sağlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'etk800_lettering slotu + doku/mesh',
  },
  {
    id: 'EXT-08',
    cat: CATEGORIES[9],
    sub: '3D Mekanik Model',
    name: 'Motor, E-Aks, Batarya Kutusu ve Turuncu HV Kablolar İçin Özel 3D Blender/DAE Modelleri',
    desc: 'Kaputu açınca veya aracın altına/kaza sonrası içine bakıldığında görünen gerçekçi turuncu HV kablolar, invertör, e-akslar ve alt batarya kasası.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron projesinde kabin arkası batarya ve motorlar 3D olarak modellenmişti; kaputu açınca boşluk veya benzinli blok görmemek için şart.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Yüksek',
    dep: 'Blender kaynak dosyası + DAE dışa aktarım',
  },
  {
    id: 'EXT-09',
    cat: CATEGORIES[9],
    sub: 'Ön Bagaj',
    name: 'Kullanılabilir Ön Bagaj (Frunk) 3D Havuzu ve Kapağı',
    desc: 'E-Axle versiyonlarında ön motorun yerini alan, Kariyer kargo kutusu (cargoBox) veya eşya koyulabilen gerçek ön bagaj.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'ETK 800’ün Kariyer yük taşıma özelliğiyle harika bütünleşir ve ön motor boşluğunu gerçek EV gibi değerlendirir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'BAT-04 ile alternatif slot + cargoBox JBeam',
  },
  {
    id: 'EXT-10',
    cat: CATEGORIES[9],
    sub: 'DAE & Flexbody',
    name: 'Çok Düğümlü Flexbody & DAE Malzeme/Efekt/Doku Doğrulama Standardı (Ders #4 & #5)',
    desc: 'Tüm yeni parçaların en az 4–8 fizik düğümüne bağlanması ve dışa aktarılan DAE’lerde malzeme-efekt-doku zincirinin otomatik kontrolü.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #4 (eksik DAE bağı yüzünden oyun çökmesi) ve Ders #5 (3 düğümlü görsel titreme) doğrudan bu standardı zorunlu kılar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Blender saklama + DAE XML doğrulayıcı',
  },
  {
    id: 'EXT-11',
    cat: CATEGORIES[9],
    sub: 'Boyalar & Kaplama',
    name: 'EV Özel Boyalar & Kaplamalar (Polis EV, Taksi, Rennspecht e-Sport, Prototip)',
    desc: 'ETK 800 Police, European Taxi, özel EV prototip kamuflajı ve Rennspecht e-Sport yarış kaplamaları.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Hazır araç çeşitliliğini ve görsel cazibeyi artırır; temel EV sistemi bittikten sonra kolayca eklenir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'paint_design skin.materials.json + UV kaplama',
  },
  {
    id: 'EXT-12',
    cat: CATEGORIES[9],
    sub: 'Aydınlatma',
    name: 'EV Karşılama & Şarj Durumu LED Far/Stop Animasyonları',
    desc: 'Araç çalıştırıldığında veya şarj olurken önde/arkada sırayla yanan LED ışık şovu.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'Güzel bir görsel şov ama oyun içi sürüşe doğrudan etkisi yok; son cila aşamasına bırakılmalı.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Orta',
    dep: 'glowMap + zamanlayıcı Lua',
  },

  // 11. Termal Yönetim, Şarj & Yardımcı Sistemler (9)
  {
    id: 'THM-01',
    cat: CATEGORIES[10],
    sub: 'Motor Termal',
    name: 'Motor & İnvertör Termal Simülasyonu ve Güç Kısıtlama (Thermal Derating)',
    desc: 'Sürekli yüksek güç veya pist kullanımında motor/invertör sıcaklığını simüle edip aşırı ısınınca güvenli güç kısması.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Süresiz sonsuz güç yerine soğutma paketi seçimini (Standart vs Sport/Race radyatör) anlamlı kılar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Motor ısı birikim/soğuma katsayıları',
  },
  {
    id: 'THM-02',
    cat: CATEGORIES[10],
    sub: 'Batarya Soğutma',
    name: 'Batarya Sıcaklık Modeli ve etk800_radiator Üzerinden Sıvı Soğutma Döngüsü',
    desc: 'ETK 800 radyatör yuvalarını EV termal eşanjörü olarak kullanıp batarya ısınmasını hava akışına bağlama; soğuk havada menzil/güç etkisi.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'Önerilen',
    why: 'Aracın mevcut etk800_radiator seçeneklerini (High Perf / Race) atıl bırakmaz, gerçek mühendislik derinliği katar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'etk800_radiator slot uyumu + çevre sıcaklığı okuma',
  },
  {
    id: 'THM-03',
    cat: CATEGORIES[10],
    sub: 'Ön Koşullandırma',
    name: 'Pist / Drag Öncesi Batarya Ön Koşullandırma (Battery Preconditioning)',
    desc: 'UI üzerinden açılabilen, bataryayı ideal 30–35 °C çıkış penceresine getirip maksimum anlık deşarj gücünü açan özellik.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Çok gerçekçi bir detay ama yalnız THM-02 sıcaklık simülasyonu varsa anlam kazanır.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'THM-02 batarya sıcaklık modeli',
  },
  {
    id: 'THM-04',
    cat: CATEGORIES[10],
    sub: 'Harita Şarjı',
    name: 'BeamNG Harita EV Şarj İstasyonları ile Tam Uyumluluk',
    desc: 'BeamNG’deki benzinlik / EV şarj noktalarına park edildiğinde enerji depolama sisteminin tanınıp doldurulabilmesi.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'Oyun içi Career ve serbest sürüşte aracın "yakıt/enerji" ikmali yapabilmesi temel oyun işlevidir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'BeamNG electricBattery energyType uyumu',
  },
  {
    id: 'THM-05',
    cat: CATEGORIES[10],
    sub: 'Şarj Eğrisi',
    name: 'Gerçekçi 400V / 800V DC Hızlı Şarj Eğrisi ve Manuel Şarj Tetikleyicisi',
    desc: '%10–%80 arası hızlı, %80 sonrası yavaşlayan kW şarj eğrisi ve şarj hızını UI’dan gözlemleyebilme.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Rol yapma ve menzil dayanıklılık testleri için çok hoş; şarj süresi oyun akışını sıkmayacak hız çarpanı da içermeli.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'PWR-12 + THM-04',
  },
  {
    id: 'THM-06',
    cat: CATEGORIES[10],
    sub: 'Yardımcı Tüketim',
    name: 'Isı Pompası / Kabin Klima (HVAC) Enerji Tüketimi ve Menzil Etkisi',
    desc: 'Kış veya çok sıcak haritalarda kabin ısıtma/soğutmanın sürekli 1–3 kW elektrik tüketmesi (açılıp kapatılabilir).',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'Menzil gerçekçiliğini artırır ama günlük testlerde sadece arka planda küçük bir enerji kalemi olarak kalır.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'environmentData.temperatureEnv + batarya tüketim Lua',
  },
  {
    id: 'THM-07',
    cat: CATEGORIES[10],
    sub: 'Yardımcı Sistemler',
    name: 'Elektrikli Yardımcı Sistemler (EPS, Fren Güçlendirici, Polis Tepe Lambası Yükü)',
    desc: 'ETK 800’de motor devri 0 iken bile direksiyon, fren vakumu, ışıklar ve polis sireni/barının ana bataryadan beslenmesi.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron projesinde elektrikli direksiyon ve yardımcı sistemler özellikle uyarlanmıştı; dururken direksiyonun taşlaşmasını önler.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'electricalLoadCoef & güç besleme bağlantısı',
  },
  {
    id: 'THM-08',
    cat: CATEGORIES[10],
    sub: 'Çeki Demiri',
    name: 'etk800_towhitch ile EV Römork Çekme Modu ve Menzil/Termal Hesabı',
    desc: 'Römork bağlandığında arka havalı süspansiyon seviyeleme, çekme uyumlu ESP/rejen ve menzil düşümü uyumu.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Wagon EV ile römork çekmek BeamNG’de popüler bir senaryodur; towhitch ETK 800’de hazır bulunuyor.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'SUS-02 + etk800_towhitch uyumu',
  },
  {
    id: 'THM-09',
    cat: CATEGORIES[10],
    sub: 'Harici Güç',
    name: 'V2L (Araçtan Dışarıya Güç Verme — Harici Priz Çıkışı)',
    desc: 'Percheron’daki PTO işlevinin binek araç karşılığı olan harici ekipman veya diğer EV’yi besleme konsepti.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilmez / Gerekli Değil',
    why: 'Kamyonda PTO iş görür ama BeamNG’de binek ETK 800’ün V2L ile besleyeceği standart bir harici yük yok.',
    phase: 'Faz 4 (Ekstra)',
    effort: 'Orta',
    dep: 'Görsel priz + yapay yük tüketimi',
  },

  // 12. Hazır Araçlar (.pc), Gövde Tipleri & Kariyer (9)
  {
    id: 'CFG-01',
    cat: CATEGORIES[11],
    sub: 'Gövde Desteği',
    name: 'Sedan Gövde (etk800_body_sedan — 84xe Serisi) Tam Desteği',
    desc: 'ETK 800 Sedan gövdesinin tüm EV motor, batarya, difüzör ve süspansiyon parçalarıyla tam uyumu.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800’ün iki ana gövde tipinden biridir; sportif 84xe sedan serisi olmadan mod yarım kalır.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'etk800_body_sedan uyumlu yuvalar',
  },
  {
    id: 'CFG-02',
    cat: CATEGORIES[11],
    sub: 'Gövde Desteği',
    name: 'Wagon / Touring Gövde (etk800_body_wagon — 85xe Serisi) Tam Desteği',
    desc: 'ETK 800 Wagon gövdesi için tüm EV parçaları, arka yük dengeleme ve bagaj altı batarya uyumu.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800’ün varsayılan gövdesi Wagon’dur; yüksek performanslı elektrikli touring (i5 Touring / RS6 e-tron) hissi verir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'etk800_body_wagon uyumlu yuvalar',
  },
  {
    id: 'CFG-03',
    cat: CATEGORIES[11],
    sub: 'Gövde Desteği',
    name: 'Widebody (ttSport / Rennspecht Geniş Çamurluk & Süspansiyon) Desteği',
    desc: 'etk800_suspension_F_wide / _R_wide kullanan geniş izli modellerle elektrikli akslar ve havalı süspansiyonun tam uyumu.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Kesinlikle Olsun',
    why: 'İncelemede F/R differential yuvalarının wide süspansiyonda da ortak olduğu doğrulandı; 8e-R süper EV için ideal.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Wide ön/arka şaft ve yay geometrisi',
  },
  {
    id: 'CFG-04',
    cat: CATEGORIES[11],
    sub: 'Gövde Desteği',
    name: 'Cross-Country (xc Yükseltilmiş & Plastik Korumalı Gövde) Desteği',
    desc: 'etk800_cladding ve lifted süspansiyonlu Cross-Country versiyonlarının EV ve arazi modlarıyla tam uyumu.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Percheron arazi/havalı süspansiyon tecrübesini ETK 800’ün tek all-road gövdesinde değerlendirir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'DRV-02 + SUS-01 XC yükseklik aralığı',
  },
  {
    id: 'CFG-05',
    cat: CATEGORIES[11],
    sub: 'Resmî Katalog',
    name: 'Resmî Hazır Araçlar (.pc) ve Eksiksiz info_*.json Kataloğu',
    desc: 'Her önemli çekiş, gövde ve donanım birleşimi için oyun seçicisinde düzgün önizleme, güç/ağırlık ve açıklama gösteren .pc + info json dosyaları.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Kullanıcının seçtiği hazır araçları doğrudan oynanabilir hâlde teslim etmenin temel şartıdır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Hazır Araç (.pc) Fikirleri sayfasındaki seçimler',
  },
  {
    id: 'CFG-06',
    cat: CATEGORIES[11],
    sub: 'Elle Dönüşüm',
    name: 'Stok Benzinli/Dizel ETK 800’den Parça Menüsüyle Elle EV Dönüşümü (Ders #1)',
    desc: 'Kullanıcının herhangi bir stok benzinli/dizel ETK 800 yükleyip Ctrl+W menüsünden parça değiştirerek sorunsuz EV’ye çevirebilmesi.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #1’in ana kuralı; mod kalitesinin en büyük göstergesidir.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'EAX-09 + temiz slot varsayılanları',
  },
  {
    id: 'CFG-07',
    cat: CATEGORIES[11],
    sub: 'Kariyer Modu',
    name: 'Kariyer Modu (Career Mode) Fiyatları, Sigorta Sınıfı ve Frunk+Bagaj cargoBox Yuvaları',
    desc: 'Parça değerlerinin dengeli yazılması, Career sigorta etiketleri ve kargo kutusu uyumluluğu.',
    ref: 'Yeni Fikir (ETK 800)',
    rec: 'İsteğe Bağlı',
    why: 'BeamNG Career Mode oynayanlar için modun hileli/bedava veya kırık görünmemesini sağlar.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Düşük',
    dep: 'information.value + EXT-09',
  },
  {
    id: 'CFG-08',
    cat: CATEGORIES[11],
    sub: 'Kişisel Ayarlar',
    name: 'Kural P15 Kişisel Konfigürasyon İzolasyonu (Resmî Katalog Temizliği)',
    desc: 'Kişisel test ayarlarının kullanıcı açıkça istemedikçe resmî dağıtım paketine veya kataloğa karıştırılmaması.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Kural P15: Mod paketinin temiz, profesyonel ve tekrarlanabilir kalmasını sağlar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Paketleme & doğrulama filtresi',
  },
  {
    id: 'CFG-09',
    cat: CATEGORIES[11],
    sub: 'Otomasyon',
    name: 'Otomatik .pc Üretici ve Parça Yuvası Senkronizasyon Betiği',
    desc: 'Bir parça adı veya alt yuvası değiştiğinde etkilenen tüm resmî .pc ve info_*.json dosyalarını güncelleyip doğrulayan betik.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Percheron teslim kuralı: Yuva değişikliği yüzünden bozuk doğan veya eksik parçalı hazır araç kalmaz.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Node/PowerShell yardımcı betiği',
  },

  // 13. Mühendislik Kuralları, Test, Doğrulama & Kurulum (12)
  {
    id: 'QA-01',
    cat: CATEGORIES[12],
    sub: 'Kod Standardı',
    name: 'UTF-8 (BOM Olmadan) Dosya Formatı ve İngilizce Kod/Değişken Standardı',
    desc: 'Tüm JBeam, PC, JSON, Lua, DAE ve materyal dosyalarının EF BB BF baytı olmadan UTF-8 kaydedilmesi ve kod/değişken adlarının İngilizce olması.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'BeamNG JSON/JBeam ayrıştırıcısı UTF-8 BOM görürse dosya yükleme hatası verebilir; okunaklılık ve stabilite için zorunludur.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Otomatik BOM kontrolü',
  },
  {
    id: 'QA-02',
    cat: CATEGORIES[12],
    sub: 'Dosya Güvenliği',
    name: 'Orijinal Oyun Dosyalarının Salt Okunur Korunması (Sıfır Çakışma İlkesi)',
    desc: 'Steam altındaki etk800.zip ve oyun çekirdek dosyalarına kesinlikle dokunulmaması; modun sadece kendi kullanıcı/mod klasöründe yaşaması ve stok araçları bozmaması.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Oyun güncellemelerinde modun silinmesini ve orijinal ETK 800 araçlarının bozulmasını engeller.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'Temiz mod adlandırma (etk800_ev_ / gtev_etk800_)',
  },
  {
    id: 'QA-03',
    cat: CATEGORIES[12],
    sub: 'Yerel Doğrulayıcı',
    name: 'Otomatik Yerel Doğrulayıcı (BOM, JSON/JBeam Sözdizimi, Yuva, Kütle, DAE Kontrolü)',
    desc: 'Her değişiklikten sonra çalışan; BOM, parça yuvaları, motor-tekerlek yolları, batarya kütlesi, DAE malzeme/doku ve .pc montajını tarayan araç.',
    ref: "Percheron'da Var",
    rec: 'Kesinlikle Olsun',
    why: 'Percheron başarısının temelidir; oyun açmadan hataların %90’ını saniyeler içinde yakalar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Orta',
    dep: 'Node/PowerShell doğrulama paketi',
  },
  {
    id: 'QA-04',
    cat: CATEGORIES[12],
    sub: 'Telemetri',
    name: 'Eş Zamanlı Oyun İçi Telemetri Kayıt Aracı (Direksiyon + Pedal + Hız + Tork + Yükseklik — Ders #7)',
    desc: 'Test sırasında direksiyon açısı, pedal girdisi, her tekerleğin hızı, motor komutu, gerçek tork, yükseklik ve ilk kırılan bağı aynı zaman çizelgesinde kaydeden Lua.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Ders #7: Direksiyon girdisini kaydetmeden yapılan analiz yanlış tanı koydurur; hata ayıklamayı 10 kat hızlandırır.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Orta',
    dep: 'Opsiyonel test/debug controller Lua',
  },
  {
    id: 'QA-05',
    cat: CATEGORIES[12],
    sub: 'Kabul Testi',
    name: 'Parkta Sıfır Tork & Titreşim Kabul Testi (Ders #5 & #7)',
    desc: 'Araç P/N konumunda ve komut sıfırken artık tork (0 Nm) ve ön/arka gövde titreşimi olmadığını doğrulayan standart test.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'REG-06 ve EXT-10 düzeltmelerinin sahada gerçekten çalıştığını kanıtlar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'REG-06 + QA-04',
  },
  {
    id: 'QA-06',
    cat: CATEGORIES[12],
    sub: 'Kabul Testi',
    name: 'Düz Zeminde Tam Gaz Sağa/Sola Çekme Kabul Testi (Ders #7)',
    desc: 'ESP Off ve Race TV seçiliyken düz zeminde direksiyon merkezde tam gaz kalkışta sağ/sol motor komutlarının eşitlendiğini doğrulama.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'DRV-08 Torque Vectoring ölü bölge korumasını kanıtlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'DRV-08 + QA-04',
  },
  {
    id: 'QA-07',
    cat: CATEGORIES[12],
    sub: 'Kabul Testi',
    name: 'Rampa İnişi ve İlk Kırılan Bağlantı Dayanıklılık Testi (Ders #6)',
    desc: 'Aynı araç ayarı ve giriş hızıyla rampadan inişte kırılan ilk beam’i ve süspansiyon/batarya temasını kaydeden tekrarlanabilir test.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'SUS-12 ve BAT-12 dayanıklılık ayarlarının kararsızlık üretmeden çalıştığını kanıtlar.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'SUS-12 + QA-04',
  },
  {
    id: 'QA-08',
    cat: CATEGORIES[12],
    sub: 'Kabul Testi',
    name: 'Ctrl+R Reset vs Yeni Araç Oluşturma Kabul Testi (Ders #8)',
    desc: 'Önce yüksekliği/modu değiştirip Ctrl+R ile sıfırlamayı, sonra yeni bir araç oluşturmayı ayrı ayrı test edip iki durumun davranışını doğrulama.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'DRV-12 ve SUS-06’nın birbirine karışmadığını doğrular.',
    phase: 'Faz 2 (Çekirdek)',
    effort: 'Düşük',
    dep: 'DRV-12 + SUS-06',
  },
  {
    id: 'QA-09',
    cat: CATEGORIES[12],
    sub: 'Kabul Testi',
    name: 'Stok Araçtan Elle EV Dönüşümü Kabul Testi (Ders #1)',
    desc: 'Hazır .pc yanında stok 854_190_A/844_250_A üzerinden elle EV parçaları seçilerek D/R/N/P ve çekişin çalışmasının doğrulanması.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'CFG-06 ve EAX-09’un gerçekten her senaryoda çalıştığını kanıtlar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'CFG-06 + EAX-09',
  },
  {
    id: 'QA-10',
    cat: CATEGORIES[12],
    sub: 'Performans Testi',
    name: 'Menzil, 0–100 km/sa ve Termal Dayanım Kıyaslama (Benchmark) Testleri',
    desc: 'Başlangıç/bitiş SoC, gidilen km, 0–100/100–200 km/sa süreleri ve pistte sıcaklık artışının kanıt dosyalarına kaydedilmesi.',
    ref: "Percheron'dan Uyarlama",
    rec: 'Önerilen',
    why: 'Güç ve batarya boyutlandırmasının hedef rakamları tutturduğunu belgelendirir.',
    phase: 'Faz 3 (Gelişmiş)',
    effort: 'Orta',
    dep: 'THM-01/02 + UI-01',
  },
  {
    id: 'QA-11',
    cat: CATEGORIES[12],
    sub: 'Kurulum & SHA-256',
    name: 'Güvenli Kurulum, Geri Alma Yedeği, SHA-256 Doğrulama & KURULACAKLAR.md Akışı',
    desc: 'Oyun kapalıyken kurulum, önceki sürüm yedeği, diskte tüm dosyaların SHA-256 kontrolü, çift mod kopyası taraması ve kuyruk yönetimi.',
    ref: 'Percheron Dersi / Kuralı',
    rec: 'Kesinlikle Olsun',
    why: 'Percheron Kural 11 ve kurulum disiplini: yarım kalan kurulum veya eski dosya çakışması yaşanmaz.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'PowerShell kurulum & doğrulama betiği',
  },
  {
    id: 'QA-12',
    cat: CATEGORIES[12],
    sub: 'Dokümantasyon',
    name: 'Proje Dokümantasyon Paketi (PROJECT_STATE, HANDOFF, DECISIONS, INTERFACES, BUG_TRACKER)',
    desc: 'Percheron projesindeki profesyonel dokümantasyon disiplininin (kararlar, arayüzler, parça listesi, hata takibi) bu projede de tutulması.',
    ref: "Percheron'da Var",
    rec: 'Önerilen',
    why: 'Uzun soluklu mod geliştirmede geçmiş kararları, test kanıtlarını ve açık işleri unutmamayı sağlar.',
    phase: 'Faz 1 (MVP)',
    effort: 'Düşük',
    dep: 'docs/ klasörü şablonları',
  },
];

const CONFIG_IDEAS = [
  {
    code: '840e_sedan_RWD',
    name: 'ETK 840e Sedan (Base RWD)',
    body: 'Sedan (84x)',
    drive: 'RWD Tek E-Aks (Arka)',
    powerBat: '210 kW | 65 kWh (Li-Ion)',
    hw: '1-Speed Redüksiyon, Open/LSD Diff, EV Eco Lastik, Standart Süspansiyon, EV Dijital Kadran',
    rec: 'Kesinlikle Olsun',
    why: 'Giriş seviyesi günlük elektrikli sedan referansı; hafif ve uzun menzilli.',
  },
  {
    code: '850e_wagon_RWD',
    name: 'ETK 850e Touring (Base RWD)',
    body: 'Wagon (85x)',
    drive: 'RWD Tek E-Aks (Arka)',
    powerBat: '240 kW | 85 kWh (Li-Ion)',
    hw: '1-Speed, Arka Seviyelemeli Süspansiyon, Frunk + Geniş Bagaj, EV Eco Lastik',
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800’ün ana gövdesi olan Wagon için gerçekçi günlük Avrupa EV Touring modeli.',
  },
  {
    code: '840xe_sedan_AWD',
    name: 'ETK 840xe Sedan (Dual AWD)',
    body: 'Sedan (84x)',
    drive: 'Dual Motor AWD (1F + 1R)',
    powerBat: '360 kW | 85 kWh (Li-Ion)',
    hw: 'Ön Ayırıcı Kavrama (Decoupler), Adaptif Amortisör, Comfort/Sport/Eco Modları',
    rec: 'Kesinlikle Olsun',
    why: 'Dört mevsim dengeli ve hızlı çift motorlu sedan.',
  },
  {
    code: '850xe_wagon_AWD',
    name: 'ETK 850xe Touring (Dual AWD)',
    body: 'Wagon (85x)',
    drive: 'Dual Motor AWD (1F + 1R)',
    powerBat: '360 kW | 105 kWh (Li-Ion)',
    hw: 'Uzun Menzil Paket, Havalı Süspansiyon, Çeki Demiri Uyumlu, Frunk',
    rec: 'Kesinlikle Olsun',
    why: 'Uzun yol ve otoyol odaklı, maksimum menzilli Touring EV.',
  },
  {
    code: '850xce_cross',
    name: 'ETK 850xce Cross-Country EV',
    body: 'Wagon XC (85xc)',
    drive: 'Dual Motor AWD (veya Quad Ops.)',
    powerBat: '340 kW | 105 kWh',
    hw: 'XC Plastik Korumalar, EV Adaptive Air (-40/+50mm), Off-Road/Sand/Snow/Mud Modları, AT Lastik',
    rec: 'Önerilen',
    why: 'Percheron arazi ve havalı süspansiyon mirasını ETK 800’e taşıyan en özgün versiyon.',
  },
  {
    code: '846e_ttsport_tri',
    name: 'ETK 846e ttSport Tri-Motor Sedan',
    body: 'Sedan (84x)',
    drive: 'Tri-Motor AWD (1F + Dual 2R)',
    powerBat: '620 kW | 85 kWh (NMC/CATL)',
    hw: 'Arka TV (Normal/Race), 2-Kademeli Şanzıman, Sport Frenler, ttSport Aero & Difüzör',
    rec: 'Kesinlikle Olsun',
    why: 'Süper sportif sedan segmentinde arka aksta gerçek Torque Vectoring gösteren yıldız model.',
  },
  {
    code: '856e_ttsport_plus_wagon',
    name: 'ETK 856e ttSport+ Widebody Touring',
    body: 'Wagon Widebody (856)',
    drive: 'Tri-Motor veya Quad-Motor AWD',
    powerBat: '750 kW | 105 kWh (CATL Hafif)',
    hw: 'Wide Süspansiyon, Adaptif Amortisör + Aktif Swaybar, Karbon Seramik Fren, UHP Sport Lastik',
    rec: 'Kesinlikle Olsun',
    why: 'ETK 800 Widebody görünümünü süper wagon performansıyla birleştirir.',
  },
  {
    code: 'rennspecht_8eR_quad',
    name: 'Rennspecht 8e-R (Quad-Motor Flagship)',
    body: 'Sedan / Wagon Widebody',
    drive: 'Quad-Motor AWD (2F + 2R)',
    powerBat: '950 kW | 105 kWh (CATL)',
    hw: '4 Bağımsız Motor, 4-Teker TV, Point Turn, 4WS, Aktif Arka Kanat, Speed Slick Pist Lastik',
    rec: 'Kesinlikle Olsun',
    why: 'Projenin zirve mühendislik vitrini: Percheron’un tüm ileri özellikleri bu binek canavarda toplanır.',
  },
  {
    code: '858e_drift_EV',
    name: 'ETK 858e Drift Spec EV',
    body: 'Sedan veya Wagon',
    drive: 'RWD Dual-Motor (veya Quad Drift)',
    powerBat: '700 kW | 65 kWh (CATL Hafif)',
    hw: 'Quick Ratio Drift Direksiyon, Welded/TV Drift Profili, Hidrolik El Freni, Kafes, Yarı-Slick',
    rec: 'Önerilen',
    why: 'Mevcut 858_drift_M konseptine elektrikli anlık tork ve sıfır vites kaybıyla yepyeni bir tat verir.',
  },
  {
    code: '854e_police_eu',
    name: 'ETK 854e Polizei / Interceptor EV',
    body: 'Wagon / Sedan',
    drive: 'Dual Motor AWD',
    powerBat: '420 kW | 85 kWh',
    hw: 'etk800_police Işık Barı, Elektrik Yükü Simülasyonu, Güçlü Soğutma, Polis Boyası',
    rec: 'Önerilen',
    why: 'Otoyol kovalamaca ve ışık barı yardımcı güç yükünü test eden eğlenceli bir resmî araç.',
  },
  {
    code: '844e_track_lightweight',
    name: 'ETK 844e Track Clubsport EV',
    body: 'Sedan (Sökülmüş İç Mekân)',
    drive: 'RWD veya Dual AWD',
    powerBat: '550 kW | 65 kWh (CATL Ultra Hafif)',
    hw: 'Stripped Interior, Roll Cage, Race Coilovers, Carbon Seramik Fren, Speed Slick',
    rec: 'İsteğe Bağlı',
    why: 'Ağırlığı minimumda tutup pist tur zamanına odaklanan hafif EV konsepti.',
  },
  {
    code: '840e_central_retrofit',
    name: 'ETK 840e Central Motor Retrofit',
    body: 'Sedan / Wagon',
    drive: 'Merkezi Motor + Stok AWD/RWD Aktarma',
    powerBat: '300 kW | 45 kWh (Tank Yuvası)',
    hw: 'etk_engine yuvasında merkezi EV motor + mevcut ETK şaft/diferansiyel uyumu',
    rec: 'Önerilen',
    why: 'Stok araçtan basit/klasik EV dönüşümünü örnekleyen referans araç.',
  },
  {
    code: '850e_drag_ludicrous',
    name: 'ETK 850e Drag 2000 kW Prototype',
    body: 'Sedan Widebody',
    drive: 'Quad-Motor Ekstrem',
    powerBat: '1.800–2.000 kW | 65 kWh (CATL)',
    hw: '20.000+ RPM Motorlar, Güçlendirilmiş Şaftlar, Drag/Slick Lastikler, Launch Control',
    rec: 'İsteğe Bağlı',
    why: 'PWR-11 seçilirse çeyrek mil rekorları için özel gösteri aracı.',
  },
  {
    code: '850xce_point_turn_demo',
    name: 'ETK 850xce Point Turn / Tech Demo',
    body: 'Wagon XC (85xc)',
    drive: 'Quad-Motor AWD (2F + 2R)',
    powerBat: '500 kW | 105 kWh (CATL)',
    hw: 'Point Turn, EV Adaptive Air, Tüm Arazi Modları, Canlı TV Telemetri Ekranı',
    rec: 'İsteğe Bağlı',
    why: 'Percheron’daki Point Turn demonstrasyon aracının XC karşılığı (ya da 850xce’ye entegre edilebilir).',
  },
  {
    code: '850e_taxi_career',
    name: 'ETK 850e Fleet / Taxi / Cargo',
    body: 'Wagon (85x)',
    drive: 'FWD veya RWD Tek E-Aks',
    powerBat: '180 kW | 65 kWh (LFP Uzun Ömür)',
    hw: 'Career Frunk+Bagaj cargoBox Yuvaları, EV Eco Lastik, Maksimum Verim',
    rec: 'İsteğe Bağlı',
    why: 'Kariyer Modu ve ekonomi odaklı sürücüler için gerçekçi ticari/filo konfigürasyonu.',
  },
  {
    code: '844e_phev_concept',
    name: 'ETK 844e PHEV Hybrid',
    body: 'Sedan / Wagon',
    drive: '2.0 I4 Benzin + Şanzıman İçi EV Motor',
    powerBat: '260 kW Kombine | 18 kWh + 35L Depo',
    hw: 'Hibrit Güç Yöneticisi, Rejen + Benzinli Destek',
    rec: 'Sonraki Faz (Şu an değil)',
    why: 'Sadece PWR-08 (PHEV) Faz 4’te istenirse eklenmelidir; ilk fazda saf EV odağını dağıtır.',
  },
];

const PERCHERON_LESSONS = [
  {
    ref: 'Ders #1: Stok Araçtan Dönüşüm',
    summary: 'Hazır EV’de çalışan motor seçimi, stok 4x2’ye tek arka e-aks takılınca başarısız oldu; denetleyici motoru bulamadı.',
    etkRisk: 'etk_engine / etk800_differential_F/R yuvaları stok benzinli parçalarla karma seçilebilir.',
    control: 'EAX-09 + CFG-06 + QA-09: Motorları dinamik keşfet; her fazda hem hazır .pc hem stoktan elle dönüşümle P/R/N/D test et.',
  },
  {
    ref: 'Ders #2: Jant Geometri Bütünlüğü',
    summary: 'Ön taşıyıcıya sabit yazılan porya ışın/ölçü değerleri, seçilen jantın kendi geometrisini eziyordu.',
    etkRisk: 'etk800_wheeldata_F/R veya e-aks hub düzeni ortak wheel_F_5 / wheel_R_5 jantlarını bozabilir.',
    control: 'BRK-01: Porya ve jant ölçülerini sabit yazma, seçili common/wheels_5lug jantından devral; sağ/sol teker hızını doğrula.',
  },
  {
    ref: 'Ders #3: Hacim, Kütle & Süspansiyon Boşluğu',
    summary: 'Dış ölçüden kapasite tahmini yanlıştır; kapalı hacimden 250 Wh/L ile hesaplanmalı ve kütle düğümlere dağıtılmalı.',
    etkRisk: 'etk800_fueltank (arka koltuk altı) ve alt taban bataryaları alçak gövdede şaft/lastiğe çarpabilir.',
    control: 'BAT-08 + BAT-12: Kapalı hacmi ölç, LFP/NMC/CATL Wh/kg kullan, tam sıkışma ve tam direksiyonda çakışma testi yap.',
  },
  {
    ref: 'Ders #4: Blender → DAE Zinciri Doğrulama',
    summary: 'Sağ batarya ve 1.200 kW motor DAE dosyalarındaki kırık malzeme/efekt/doku bağları oyunu çökertti.',
    etkRisk: 'Yeni batarya, motor, difüzör, ızgara ve frunk 3D modellerinde kırık DAE referansı yükleme çökmesine yol açar.',
    control: 'EXT-10 + QA-03: Blender kaynaklarını sakla, dışa aktarılan DAE XML’inde materyal→efekt→doku zincirini otomatik kontrol et.',
  },
  {
    ref: 'Ders #5: Çok Düğümlü Flexbody & Mekanik Ayrım',
    summary: 'Ön aks gövdesindeki 3 düğümlü görsel bağ titreşim yarattı; görsel bağ 8 düğüme çıkarılıp mekanik kırılma ayrı izlendi.',
    etkRisk: 'Subframe’e veya hub’a bağlanan yeni e-aks/batarya mesh’leri 3 veya yanlış node’a bağlanırsa titrer.',
    control: 'EAX-10 + EXT-10 + QA-05: Şasi/subframe/aks düğümlerini ayır, en az 4–8 düğüm bağla, sabit kamera ile titreşimi ayrı izle.',
  },
  {
    ref: 'Ders #6: Rampa İnişi & İlk Kırılan Bağ',
    summary: 'Red Menice rampa inişinde önce f14l–fa4l bağlantısı kırıldı; geniş çaplı mekanik oynama yerine hızlı sönümleme ve sıkışma sonu düzeltildi.',
    etkRisk: 'Ağır bataryalı ETK 800 rampa inişinde veya kasislerde ön strut/subframe bağlantılarını kırabilir.',
    control: 'SUS-12 + QA-07: Aynı rampa/hızla test et, ilk kırılan beam’i kaydet; beamDampFast ve sıkışma sonu geçişini hedefli ayarla.',
  },
  {
    ref: 'Ders #7: Eş Zamanlı Telemetri, Sıfır Tork & Merkez TV',
    summary: 'Parkta ~1.2 Nm sürtünme torku ve direksiyon merkezdeyken TV kaynaklı sağa çekme yaşandı; direksiyon kaydı eklenince çözüldü.',
    etkRisk: 'Tri/Quad ETK 800’de direksiyon ölü bölgesi yoksa düz yolda çekme; parkta sızıntı tork varsa titreme oluşur.',
    control: 'DRV-08 + REG-06 + QA-04/05/06: Direksiyon, pedal, hız, komut ve gerçek torku birlikte kaydet; merkezde TV farkını ve park torkunu sıfırla.',
  },
  {
    ref: 'Ders #8: Ctrl+R Reset vs Yeni Araç Oluşturma',
    summary: 'Havalı süspansiyonda Ctrl+R son ön/arka hedefleri geri getirmeli, yeni araç ise fabrika yüksekliğiyle başlamalıdır.',
    etkRisk: 'SUS-01 ve DRV-12 state değişkenleri yanlış saklanırsa yeni doğan araç basık başlar ya da reset ayarı unutur.',
    control: 'SUS-06 + QA-08: Reset ve yeni araç doğuşunu ayrı senaryolarla test edip sonuçları ayrı belgele.',
  },
  {
    ref: 'Kural P08: Başlangıç & Mod Hafızası',
    summary: 'Kayıtsız başlangıçta Comfort/Normal + TV Off; reset/yeniden yüklemede son seçimi donanım kapısından geçirerek geri yükle.',
    etkRisk: 'Dual E-Axle sökülüp Single’a geçilince araç geçersiz Race TV modunda takılı kalabilir.',
    control: 'DRV-12: Her mod geri yüklemesinde önce donanım uyumluluğunu doğrula, uygun değilse güvenli başlangıç moduna düş.',
  },
  {
    ref: 'Kural P09: Ortak Gaz Pedalı Tepkisi',
    summary: 'Tüm sürüş modlarında aynı gaz pedalı giriş eğrisi kullanılır; mod farkı hız/güç limiti ile verilir.',
    etkRisk: 'Moda özel agresif pedal eğrisi yüksek torklu EV’de kalkış hassasiyetini bozar.',
    control: 'REG-04 (veya bilinçli seçimle REG-05): Scope tablosunda ikisinden birini kilitle.',
  },
  {
    ref: 'Kural P15: Kişisel Ayar İzolasyonu',
    summary: 'Kullanıcı açıkça seçip onaylamadan kişisel test ayarları resmî kataloğa ve dağıtım paketine alınmaz.',
    etkRisk: 'Geliştirme sırasındaki deneme .pc dosyaları son kullanıcı mod paketini kirletebilir.',
    control: 'CFG-08: Kişisel ve geliştirici test konfigürasyonlarını ayrı klasörde tut.',
  },
  {
    ref: 'ETK 800 Mimari Keşfi: Ortak etk_engine Uyarısı',
    summary: 'etk800.zip incelemesinde etk_engine slotunun vehicles/common/etk ile diğer ETK araçlarınca paylaşıldığı görüldü.',
    etkRisk: 'Doğrudan etk_engine slotuna ETK 800 düğümlerine bağlı motor konursa diğer ETK modelleri bozulabilir.',
    control: 'PWR-13: ETK 800’e özel alt slot veya gövde izolasyonu kullan.',
  },
  {
    ref: 'ETK 800 Mimari Keşfi: Hazır DSE & Adaptif Altyapı',
    summary: 'etk_DSE zaten adaptiveFront/RearDamper, adaptiveSwayBar, motorTorqueControl, brakeControl, twoStepLaunch ve adaptiveBrakeLights içeriyor.',
    etkRisk: 'Mevcut sistemi yok sayıp sıfırdan yazmak gereksiz çakışma ve ekstra iş çıkarır.',
    control: 'SUS-07 + SUS-08 + SUS-10 + DRV-06: Yerleşik ETK DSE ve adaptive power steering altyapısını genişleterek kullan.',
  },
  {
    ref: 'ETK 800 Mimari Keşfi: Dijital Kadran & Bilgi Ekranı',
    summary: 'vehicles/etk800/gauges_screen/gauges_screen.html/js ve navi_screen.html Angular/SVG tabanlı çalışan HTML ekranlardır.',
    etkRisk: 'Sadece combustionEngineData okuyan JS kodu EV modunda sıfır/hata gösterebilir.',
    control: 'UI-01 + UI-02 + UI-03: EV customModules verisi yayan Lua köprüsü yaz ve gauges_screen’i EV’ye uyarla.',
  },
  {
    ref: 'Dosya & Kurulum Disiplini (Kural 11 & SHA-256)',
    summary: 'UTF-8 (BOM’suz), İngilizce kod, salt okunur orijinal oyun dosyaları, yedek + SHA-256 disk doğrulama ve KURULACAKLAR.md kuyruğu.',
    etkRisk: 'BOM’lu JSON veya yarım kalan kurulum modun oyun içinde hiç yüklenmemesine yol açar.',
    control: 'QA-01 + QA-02 + QA-03 + QA-11: Her kurulumda otomatik doğrulama + SHA-256 kanıtı üret.',
  },
];

// Style palettes (ARGB)
const COLORS = {
  navyDark: 'FF1B365D',
  navyMid: 'FF2C4D75',
  slateHeader: 'FF334155',
  white: 'FFFFFFFF',
  zebra: 'FFF8FAFC',
  border: 'FFD1D5DB',
  borderDark: 'FF94A3B8',
  textDark: 'FF0F172A',
  textMuted: 'FF475569',
  inputHeader: 'FF0F766E',
  inputFill: 'FFF0FDFA',
  noteFill: 'FFFEFCE8',
  infoBg: 'FFEFF6FF',
  infoBorder: 'FF93C5FD',
  warnBg: 'FFFFF7ED',
  warnBorder: 'FFFDBA74',
};

const REC_STYLES = {
  'Kesinlikle Olsun': { bg: 'FFD1FAE5', fg: 'FF065F46', bold: true },
  'Önerilen': { bg: 'FFDBEAFE', fg: 'FF1E40AF', bold: true },
  'İsteğe Bağlı': { bg: 'FFF1F5F9', fg: 'FF334155', bold: false },
  'Sonraki Faz (Şu an değil)': { bg: 'FFFEF3C7', fg: 'FF92400E', bold: false },
  'Önerilmez / Gerekli Değil': { bg: 'FFFEE2E2', fg: 'FF991B1B', bold: true },
};

const PHASE_STYLES = {
  'Faz 1 (MVP)': { bg: 'FFECFDF5', fg: 'FF047857' },
  'Faz 2 (Çekirdek)': { bg: 'FFEFF6FF', fg: 'FF1D4ED8' },
  'Faz 3 (Gelişmiş)': { bg: 'FFF5F3FF', fg: 'FF6D28D9' },
  'Faz 4 (Ekstra)': { bg: 'FFF8FAFC', fg: 'FF475569' },
};

const EFFORT_STYLES = {
  'Düşük': { bg: 'FFD1FAE5', fg: 'FF065F46' },
  'Orta': { bg: 'FFFEF3C7', fg: 'FF92400E' },
  'Yüksek': { bg: 'FFFFEDD5', fg: 'FF9A3412' },
  'Çok Yüksek': { bg: 'FFFEE2E2', fg: 'FF991B1B' },
};

const THIN_BORDER = {
  top: { style: 'thin', color: { argb: COLORS.border } },
  left: { style: 'thin', color: { argb: COLORS.border } },
  bottom: { style: 'thin', color: { argb: COLORS.border } },
  right: { style: 'thin', color: { argb: COLORS.border } },
};

const INPUT_BORDER = {
  top: { style: 'thin', color: { argb: COLORS.borderDark } },
  left: { style: 'medium', color: { argb: COLORS.inputHeader } },
  bottom: { style: 'thin', color: { argb: COLORS.borderDark } },
  right: { style: 'thin', color: { argb: COLORS.borderDark } },
};

function calcRowHeight(textsWithWidths, minHeight = 26) {
  let maxLines = 1;
  for (const [text, colWidth] of textsWithWidths) {
    if (!text) continue;
    const str = String(text);
    const effectiveChars = Math.max(12, colWidth - 3);
    const paragraphs = str.split('\n');
    let lines = 0;
    for (const p of paragraphs) {
      lines += Math.max(1, Math.ceil(p.length / effectiveChars));
    }
    if (lines > maxLines) maxLines = lines;
  }
  return Math.max(minHeight, maxLines * 14.5 + 8);
}

function addDecisionConditionalFormatting(sheet, refRange) {
  const rules = [
    { val: '"Olsun"', bg: 'FFD9F2E6', fg: 'FF0F5132', priority: 1 },
    { val: '"Olmasın"', bg: 'FFFCE4E4', fg: 'FF842029', priority: 2 },
    { val: '"Şu an değil"', bg: 'FFFFF3CD', fg: 'FF664D03', priority: 3 },
    { val: '"Tartışalım"', bg: 'FFCFE2FF', fg: 'FF084298', priority: 4 },
  ];
  sheet.addConditionalFormatting({
    ref: refRange,
    rules: rules.map((r) => ({
      type: 'cellIs',
      operator: 'equal',
      priority: r.priority,
      formulae: [r.val],
      style: {
        fill: { type: 'pattern', pattern: 'solid', bgColor: { argb: r.bg } },
        font: { name: 'Segoe UI', size: 10, bold: true, color: { argb: r.fg } },
      },
    })),
  });
}

const DECISION_VALIDATION = {
  type: 'list',
  allowBlank: true,
  formulae: ['_Listeler!$A$1:$A$4'],
  showInputMessage: true,
  promptTitle: 'Karar Seçiniz',
  prompt: 'Açılır listeden seçin: Olsun | Olmasın | Şu an değil | Tartışalım',
  showErrorMessage: true,
  errorStyle: 'warning',
  errorTitle: 'Liste Dışı Değer',
  error: 'Önerilen değerler: Olsun, Olmasın, Şu an değil, Tartışalım. Devam etmek istiyor musunuz?',
};

function styleBanner(cell, title, bg = COLORS.navyDark, fontSize = 14) {
  cell.value = title;
  cell.font = { name: 'Segoe UI', size: fontSize, bold: true, color: { argb: COLORS.white } };
  cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: bg } };
  cell.alignment = { vertical: 'middle', horizontal: 'left', indent: 1, wrapText: true };
}

async function buildWorkbook() {
  const wb = new ExcelJS.Workbook();
  wb.creator = 'Antigravity';
  wb.created = new Date('2026-11-20T12:30:00Z');
  wb.modified = new Date('2026-11-20T12:30:00Z');
  wb.calcProperties.fullCalcOnLoad = true;

  // Create sheets in exact order
  const wsSummary = wb.addWorksheet('Özet & Nasıl Kullanılır', {
    views: [{ showGridLines: true }],
  });
  const wsFeatures = wb.addWorksheet('Özellik Listesi', {
    views: [{ state: 'frozen', ySplit: 3, xSplit: 0, showGridLines: true }],
  });
  const wsConfigs = wb.addWorksheet('Hazır Araç (.pc) Fikirleri', {
    views: [{ state: 'frozen', ySplit: 3, xSplit: 0, showGridLines: true }],
  });
  const wsLessons = wb.addWorksheet('Percheron Dersleri & Eşleme', {
    views: [{ state: 'frozen', ySplit: 3, xSplit: 0, showGridLines: true }],
  });
  const wsLists = wb.addWorksheet('_Listeler', {
    state: 'veryHidden',
  });

  // Populate hidden validation list
  ['Olsun', 'Olmasın', 'Şu an değil', 'Tartışalım'].forEach((val, idx) => {
    wsLists.getCell(`A${idx + 1}`).value = val;
  });

  // =========================================================================
  // SHEET 2: Özellik Listesi
  // =========================================================================
  const lastFeatureRow = 3 + FEATURES.length; // 139

  wsFeatures.columns = [
    { key: 'id', width: 10 },
    { key: 'cat', width: 31 },
    { key: 'sub', width: 21 },
    { key: 'name', width: 34 },
    { key: 'desc', width: 54 },
    { key: 'ref', width: 22 },
    { key: 'rec', width: 23 },
    { key: 'why', width: 42 },
    { key: 'phase', width: 17 },
    { key: 'effort', width: 15 },
    { key: 'dep', width: 32 },
    { key: 'decision', width: 18 },
    { key: 'note', width: 36 },
  ];

  wsFeatures.mergeCells('A1:M1');
  styleBanner(
    wsFeatures.getCell('A1'),
    'ETK 800-Series EV Modu — Kapsamlı Özellik Listesi & Karar Matrisi (136 Madde | 13 Kategori)',
    COLORS.navyDark,
    13
  );
  wsFeatures.getRow(1).height = 30;

  wsFeatures.mergeCells('A2:M2');
  const legCell = wsFeatures.getCell('A2');
  legCell.value =
    'Nasıl Kullanılır: L sütununda ("Kullanıcı Kararı") açılır listeden "Olsun / Olmasın / Şu an değil / Tartışalım" seçin; M sütununa ("Kullanıcı Notu") isteklerinizi veya özel değerleri (ör. kW, kWh, km/sa) yazın. Özet sayfası seçimlerinizi otomatik sayar.';
  legCell.font = { name: 'Segoe UI', size: 9.5, italic: true, color: { argb: COLORS.textDark } };
  legCell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.infoBg } };
  legCell.alignment = { vertical: 'middle', horizontal: 'left', indent: 1, wrapText: true };
  wsFeatures.getRow(2).height = 24;

  const featureHeaders = [
    'ID',
    'Kategori',
    'Alt Kategori',
    'Özellik Adı',
    'Detaylı Açıklama & ETK 800 Uyarlaması',
    'Percheron Referansı',
    'Senin Önerin (Asistan)',
    'Öneri Gerekçesi',
    'Önerilen Faz',
    'Zorluk / Efor',
    'Bağımlılık / Teknik Not',
    'Kullanıcı Kararı',
    'Kullanıcı Notu',
  ];
  const headerRowF = wsFeatures.getRow(3);
  headerRowF.height = 30;
  featureHeaders.forEach((h, i) => {
    const c = headerRowF.getCell(i + 1);
    c.value = h;
    const isInput = i >= 11;
    c.font = { name: 'Segoe UI', size: 10.5, bold: true, color: { argb: COLORS.white } };
    c.fill = {
      type: 'pattern',
      pattern: 'solid',
      fgColor: { argb: isInput ? COLORS.inputHeader : COLORS.navyMid },
    };
    c.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
    c.border = THIN_BORDER;
  });

  FEATURES.forEach((f, idx) => {
    const rNum = 4 + idx;
    const row = wsFeatures.getRow(rNum);
    const isZebra = idx % 2 === 1;
    const baseBg = isZebra ? COLORS.zebra : COLORS.white;

    const values = [
      f.id,
      f.cat,
      f.sub,
      f.name,
      f.desc,
      f.ref,
      f.rec,
      f.why,
      f.phase,
      f.effort,
      f.dep,
      null, // L: Kullanıcı Kararı (EMPTY by default)
      null, // M: Kullanıcı Notu (EMPTY by default)
    ];

    values.forEach((v, cIdx) => {
      const cell = row.getCell(cIdx + 1);
      cell.value = v;
      cell.font = { name: 'Segoe UI', size: 10, color: { argb: COLORS.textDark } };
      cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: baseBg } };
      cell.border = THIN_BORDER;
      cell.alignment = {
        vertical: 'top',
        horizontal: cIdx === 0 || cIdx === 5 || cIdx === 6 || cIdx === 8 || cIdx === 9 || cIdx === 11 ? 'center' : 'left',
        wrapText: true,
      };

      if (cIdx === 0 || cIdx === 3) {
        cell.font = { name: 'Segoe UI', size: 10, bold: true, color: { argb: COLORS.textDark } };
      }
      if (cIdx === 6 && REC_STYLES[f.rec]) {
        const st = REC_STYLES[f.rec];
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: st.bg } };
        cell.font = { name: 'Segoe UI', size: 9.5, bold: st.bold, color: { argb: st.fg } };
        cell.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
      }
      if (cIdx === 8 && PHASE_STYLES[f.phase]) {
        const st = PHASE_STYLES[f.phase];
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: st.bg } };
        cell.font = { name: 'Segoe UI', size: 9.5, bold: true, color: { argb: st.fg } };
        cell.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
      }
      if (cIdx === 9 && EFFORT_STYLES[f.effort]) {
        const st = EFFORT_STYLES[f.effort];
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: st.bg } };
        cell.font = { name: 'Segoe UI', size: 9.5, bold: true, color: { argb: st.fg } };
        cell.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
      }
      if (cIdx === 11) {
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.inputFill } };
        cell.border = INPUT_BORDER;
        cell.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
      }
      if (cIdx === 12) {
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.noteFill } };
        cell.border = THIN_BORDER;
      }
    });

    row.height = calcRowHeight([
      [f.name, 34],
      [f.desc, 54],
      [f.why, 42],
      [f.dep, 32],
    ]);
  });

  wsFeatures.dataValidations.add(`L4:L${lastFeatureRow}`, DECISION_VALIDATION);
  wsFeatures.autoFilter = {
    from: { row: 3, column: 1 },
    to: { row: lastFeatureRow, column: 13 },
  };
  addDecisionConditionalFormatting(wsFeatures, `L4:L${lastFeatureRow}`);

  // =========================================================================
  // SHEET 3: Hazır Araç (.pc) Fikirleri
  // =========================================================================
  const lastConfigRow = 3 + CONFIG_IDEAS.length; // 19

  wsConfigs.columns = [
    { key: 'code', width: 24 },
    { key: 'name', width: 32 },
    { key: 'body', width: 22 },
    { key: 'drive', width: 26 },
    { key: 'powerBat', width: 26 },
    { key: 'hw', width: 46 },
    { key: 'rec', width: 23 },
    { key: 'why', width: 40 },
    { key: 'decision', width: 18 },
    { key: 'note', width: 34 },
  ];

  wsConfigs.mergeCells('A1:J1');
  styleBanner(
    wsConfigs.getCell('A1'),
    'ETK 800 EV — Resmî Hazır Araç (.pc) Konfigürasyon Önerileri (16 Araç Fikri)',
    COLORS.navyDark,
    13
  );
  wsConfigs.getRow(1).height = 30;

  wsConfigs.mergeCells('A2:J2');
  const cfgInfo = wsConfigs.getCell('A2');
  cfgInfo.value =
    'Percheron projesinde 18 resmî hazır araç vardı. Aşağıda ETK 800 (Sedan, Wagon, Cross-Country XC, Widebody, Track, Police, Drift) için önerilen hazır araç kataloğu yer alır. I sütunundan istediğiniz araçları seçin.';
  cfgInfo.font = { name: 'Segoe UI', size: 9.5, italic: true, color: { argb: COLORS.textDark } };
  cfgInfo.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.infoBg } };
  cfgInfo.alignment = { vertical: 'middle', horizontal: 'left', indent: 1, wrapText: true };
  wsConfigs.getRow(2).height = 24;

  const cfgHeaders = [
    'Kod (.pc)',
    'Hazır Araç Adı',
    'Gövde Tipi',
    'Çekiş Düzeni',
    'Hedef Güç & Batarya',
    'Öne Çıkan Donanım',
    'Senin Önerin (Asistan)',
    'Öneri Gerekçesi',
    'Kullanıcı Kararı',
    'Kullanıcı Notu',
  ];
  const headerRowC = wsConfigs.getRow(3);
  headerRowC.height = 30;
  cfgHeaders.forEach((h, i) => {
    const c = headerRowC.getCell(i + 1);
    c.value = h;
    const isInput = i >= 8;
    c.font = { name: 'Segoe UI', size: 10.5, bold: true, color: { argb: COLORS.white } };
    c.fill = {
      type: 'pattern',
      pattern: 'solid',
      fgColor: { argb: isInput ? COLORS.inputHeader : COLORS.navyMid },
    };
    c.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
    c.border = THIN_BORDER;
  });

  CONFIG_IDEAS.forEach((cfg, idx) => {
    const rNum = 4 + idx;
    const row = wsConfigs.getRow(rNum);
    const baseBg = idx % 2 === 1 ? COLORS.zebra : COLORS.white;
    const vals = [
      cfg.code,
      cfg.name,
      cfg.body,
      cfg.drive,
      cfg.powerBat,
      cfg.hw,
      cfg.rec,
      cfg.why,
      null, // I: Kullanıcı Kararı
      null, // J: Kullanıcı Notu
    ];
    vals.forEach((v, cIdx) => {
      const cell = row.getCell(cIdx + 1);
      cell.value = v;
      cell.font = { name: 'Segoe UI', size: 10, color: { argb: COLORS.textDark } };
      cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: baseBg } };
      cell.border = THIN_BORDER;
      cell.alignment = {
        vertical: 'top',
        horizontal: cIdx === 6 || cIdx === 8 ? 'center' : 'left',
        wrapText: true,
      };
      if (cIdx === 0 || cIdx === 1) {
        cell.font = { name: 'Segoe UI', size: 10, bold: true, color: { argb: COLORS.textDark } };
      }
      if (cIdx === 6 && REC_STYLES[cfg.rec]) {
        const st = REC_STYLES[cfg.rec];
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: st.bg } };
        cell.font = { name: 'Segoe UI', size: 9.5, bold: st.bold, color: { argb: st.fg } };
        cell.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
      }
      if (cIdx === 8) {
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.inputFill } };
        cell.border = INPUT_BORDER;
        cell.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
      }
      if (cIdx === 9) {
        cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.noteFill } };
      }
    });
    row.height = calcRowHeight([
      [cfg.name, 32],
      [cfg.hw, 46],
      [cfg.why, 40],
    ]);
  });

  wsConfigs.dataValidations.add(`I4:I${lastConfigRow}`, DECISION_VALIDATION);
  wsConfigs.autoFilter = {
    from: { row: 3, column: 1 },
    to: { row: lastConfigRow, column: 10 },
  };
  addDecisionConditionalFormatting(wsConfigs, `I4:I${lastConfigRow}`);

  // =========================================================================
  // SHEET 4: Percheron Dersleri & Eşleme
  // =========================================================================
  wsLessons.columns = [
    { key: 'ref', width: 32 },
    { key: 'summary', width: 46 },
    { key: 'etkRisk', width: 46 },
    { key: 'control', width: 52 },
  ];

  wsLessons.mergeCells('A1:D1');
  styleBanner(
    wsLessons.getCell('A1'),
    'Gavril Percheron EV Dersleri, Kuralları & ETK 800 Teknik Eşleme Tablosu (15 Başlık)',
    COLORS.navyDark,
    13
  );
  wsLessons.getRow(1).height = 30;

  wsLessons.mergeCells('A2:D2');
  const lesInfo = wsLessons.getCell('A2');
  lesInfo.value =
    'Bu sayfa, incelediğiniz Percheron EV notlarındaki 8 arıza dersi + P08/P09/P15/Kural 11 kuralları + gerçek etk800.zip inceleme bulgularının ETK 800 moduna nasıl uygulanacağını özetler.';
  lesInfo.font = { name: 'Segoe UI', size: 9.5, italic: true, color: { argb: COLORS.textDark } };
  lesInfo.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.infoBg } };
  lesInfo.alignment = { vertical: 'middle', horizontal: 'left', indent: 1, wrapText: true };
  wsLessons.getRow(2).height = 24;

  const lesHeaders = [
    'Percheron Kaynağı / Kuralı',
    'Özetlenen Ders / Bulgu',
    'ETK 800 Karşılığı & Risk Alanı',
    'ETK 800 EV Projesinde Uygulanacak Önlem & İlgili Özellik ID',
  ];
  const headerRowL = wsLessons.getRow(3);
  headerRowL.height = 28;
  lesHeaders.forEach((h, i) => {
    const c = headerRowL.getCell(i + 1);
    c.value = h;
    c.font = { name: 'Segoe UI', size: 10.5, bold: true, color: { argb: COLORS.white } };
    c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.navyMid } };
    c.alignment = { vertical: 'middle', horizontal: 'center', wrapText: true };
    c.border = THIN_BORDER;
  });

  PERCHERON_LESSONS.forEach((item, idx) => {
    const row = wsLessons.getRow(4 + idx);
    const baseBg = idx % 2 === 1 ? COLORS.zebra : COLORS.white;
    [item.ref, item.summary, item.etkRisk, item.control].forEach((val, cIdx) => {
      const cell = row.getCell(cIdx + 1);
      cell.value = val;
      cell.font = {
        name: 'Segoe UI',
        size: 10,
        bold: cIdx === 0,
        color: { argb: COLORS.textDark },
      };
      cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: baseBg } };
      cell.border = THIN_BORDER;
      cell.alignment = { vertical: 'top', horizontal: 'left', wrapText: true };
    });
    row.height = calcRowHeight([
      [item.ref, 32],
      [item.summary, 46],
      [item.etkRisk, 46],
      [item.control, 52],
    ]);
  });

  // =========================================================================
  // SHEET 1: Özet & Nasıl Kullanılır
  // =========================================================================
  wsSummary.columns = [
    { width: 38 }, // A
    { width: 14 }, // B
    { width: 14 }, // C
    { width: 15 }, // D
    { width: 14 }, // E
    { width: 14 }, // F
    { width: 14 }, // G
    { width: 24 }, // H
  ];

  wsSummary.mergeCells('A1:H1');
  styleBanner(
    wsSummary.getCell('A1'),
    'BeamNG.drive — ETK 800-Series EV Modu | Özellik Kapsam ve Karar Matrisi',
    COLORS.navyDark,
    15
  );
  wsSummary.getRow(1).height = 34;

  wsSummary.mergeCells('A2:H2');
  const subTitle = wsSummary.getCell('A2');
  subTitle.value =
    'Gavril Percheron EV mühendislik notları + kurulu etk800.zip analizi temelinde hazırlanmıştır | 20 Kasım 2026';
  subTitle.font = { name: 'Segoe UI', size: 10, italic: true, color: { argb: COLORS.textMuted } };
  subTitle.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.zebra } };
  subTitle.alignment = { vertical: 'middle', horizontal: 'left', indent: 1 };
  wsSummary.getRow(2).height = 22;

  // Instructions block
  wsSummary.mergeCells('A4:H4');
  styleBanner(wsSummary.getCell('A4'), '1. Çalışma Akışı ve Nasıl Doldurulur?', COLORS.navyMid, 11);
  wsSummary.getRow(4).height = 24;

  const instructions = [
    '• "Özellik Listesi" (136 madde) ve "Hazır Araç (.pc) Fikirleri" (16 araç) sayfalarını inceleyin.',
    '• Her satırda "Kullanıcı Kararı" hücresindeki açılır listeden birini seçin:  Olsun  |  Olmasın  |  Şu an değil  |  Tartışalım',
    '• Eklemek istediğiniz özel hedef (kW, kWh, hız limiti, renk, isim vb.) varsa sağındaki "Kullanıcı Notu" sütununa yazın.',
    '• Süreç: 1) Bu Excel’i doldurup kaydedin  →  2) Kapsamı kilitleyelim  →  3) Fazlı geliştirme planı çıkaralım  →  4) Kodlama & Test.',
  ];
  instructions.forEach((line, i) => {
    const r = 5 + i;
    wsSummary.mergeCells(`A${r}:H${r}`);
    const c = wsSummary.getCell(`A${r}`);
    c.value = line;
    c.font = { name: 'Segoe UI', size: 10, color: { argb: COLORS.textDark } };
    c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.infoBg } };
    c.alignment = { vertical: 'middle', horizontal: 'left', indent: 1, wrapText: true };
    wsSummary.getRow(r).height = 20;
  });

  // Table 1: Genel Karar Durumu (rows 10..17) + Table 3: Hazır Araç Özeti side-by-side? No, clean stacked layout!
  wsSummary.mergeCells('A10:C10');
  styleBanner(wsSummary.getCell('A10'), '2. Genel Özellik Karar Durumu', COLORS.navyMid, 11);
  wsSummary.mergeCells('E10:H10');
  styleBanner(wsSummary.getCell('E10'), '3. Hazır Araç (.pc) Karar Durumu', COLORS.navyMid, 11);
  wsSummary.getRow(10).height = 24;

  // Headers for mini tables (row 11)
  [
    ['A11', 'Durum'],
    ['B11', 'Adet'],
    ['C11', 'Oran'],
    ['E11', 'Hazır Araç Durumu'],
    ['F11', 'Adet'],
    ['G11', 'Oran'],
    ['H11', 'Açıklama'],
  ].forEach(([ref, txt]) => {
    const c = wsSummary.getCell(ref);
    c.value = txt;
    c.font = { name: 'Segoe UI', size: 10, bold: true, color: { argb: COLORS.white } };
    c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.slateHeader } };
    c.alignment = { vertical: 'middle', horizontal: 'center' };
    c.border = THIN_BORDER;
  });
  wsSummary.getRow(11).height = 22;

  const featureSummaryRows = [
    { label: 'Toplam Özellik', formula: `COUNTA('Özellik Listesi'!A4:A${lastFeatureRow})`, result: FEATURES.length, bg: 'FFF1F5F9', bold: true },
    { label: 'Olsun', formula: `COUNTIF('Özellik Listesi'!L4:L${lastFeatureRow},"Olsun")`, result: 0, bg: 'FFD9F2E6', bold: true },
    { label: 'Şu an değil', formula: `COUNTIF('Özellik Listesi'!L4:L${lastFeatureRow},"Şu an değil")`, result: 0, bg: 'FFFFF3CD', bold: false },
    { label: 'Olmasın', formula: `COUNTIF('Özellik Listesi'!L4:L${lastFeatureRow},"Olmasın")`, result: 0, bg: 'FFFCE4E4', bold: false },
    { label: 'Tartışalım', formula: `COUNTIF('Özellik Listesi'!L4:L${lastFeatureRow},"Tartışalım")`, result: 0, bg: 'FFCFE2FF', bold: false },
    { label: 'Henüz Seçilmedi (Boş)', formula: `COUNTBLANK('Özellik Listesi'!L4:L${lastFeatureRow})`, result: FEATURES.length, bg: 'FFFFFFFF', bold: false },
  ];

  const cfgSummaryRows = [
    { label: 'Toplam Hazır Araç Önerisi', formula: `COUNTA('Hazır Araç (.pc) Fikirleri'!A4:A${lastConfigRow})`, result: CONFIG_IDEAS.length, bg: 'FFF1F5F9', bold: true, note: 'Önerilen .pc listesi' },
    { label: 'Olsun', formula: `COUNTIF('Hazır Araç (.pc) Fikirleri'!I4:I${lastConfigRow},"Olsun")`, result: 0, bg: 'FFD9F2E6', bold: true, note: 'İlk teslim / hedef katalog' },
    { label: 'Şu an değil', formula: `COUNTIF('Hazır Araç (.pc) Fikirleri'!I4:I${lastConfigRow},"Şu an değil")`, result: 0, bg: 'FFFFF3CD', bold: false, note: 'Sonraki fazlara bırakılanlar' },
    { label: 'Olmasın', formula: `COUNTIF('Hazır Araç (.pc) Fikirleri'!I4:I${lastConfigRow},"Olmasın")`, result: 0, bg: 'FFFCE4E4', bold: false, note: 'Kapsam dışı' },
    { label: 'Tartışalım', formula: `COUNTIF('Hazır Araç (.pc) Fikirleri'!I4:I${lastConfigRow},"Tartışalım")`, result: 0, bg: 'FFCFE2FF', bold: false, note: 'Netleştirilecek araçlar' },
    { label: 'Henüz Seçilmedi (Boş)', formula: `COUNTBLANK('Hazır Araç (.pc) Fikirleri'!I4:I${lastConfigRow})`, result: CONFIG_IDEAS.length, bg: 'FFFFFFFF', bold: false, note: 'Karar bekleniyor' },
  ];

  for (let i = 0; i < 6; i++) {
    const r = 12 + i;
    wsSummary.getRow(r).height = 21;

    const fsRow = featureSummaryRows[i];
    const cA = wsSummary.getCell(`A${r}`);
    const cB = wsSummary.getCell(`B${r}`);
    const cC = wsSummary.getCell(`C${r}`);
    cA.value = fsRow.label;
    cB.value = { formula: fsRow.formula, result: fsRow.result };
    cC.value = { formula: `IF($B$12=0,0,B${r}/$B$12)`, result: i === 0 || i === 5 ? 1 : 0 };
    cC.numFmt = '0.0%';

    [cA, cB, cC].forEach((c, idx) => {
      c.font = { name: 'Segoe UI', size: 10, bold: fsRow.bold, color: { argb: COLORS.textDark } };
      c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: fsRow.bg } };
      c.border = THIN_BORDER;
      c.alignment = { vertical: 'middle', horizontal: idx === 0 ? 'left' : 'center' };
    });

    const csRow = cfgSummaryRows[i];
    const cE = wsSummary.getCell(`E${r}`);
    const cF = wsSummary.getCell(`F${r}`);
    const cG = wsSummary.getCell(`G${r}`);
    const cH = wsSummary.getCell(`H${r}`);
    cE.value = csRow.label;
    cF.value = { formula: csRow.formula, result: csRow.result };
    cG.value = { formula: `IF($F$12=0,0,F${r}/$F$12)`, result: i === 0 || i === 5 ? 1 : 0 };
    cG.numFmt = '0.0%';
    cH.value = csRow.note;

    [cE, cF, cG, cH].forEach((c, idx) => {
      c.font = { name: 'Segoe UI', size: 10, bold: csRow.bold && idx < 3, color: { argb: COLORS.textDark } };
      c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: csRow.bg } };
      c.border = THIN_BORDER;
      c.alignment = { vertical: 'middle', horizontal: idx === 0 || idx === 3 ? 'left' : 'center' };
    });
  }

  // Table 2: Kategori Bazlı Dağılım (rows 19..34)
  wsSummary.mergeCells('A19:H19');
  styleBanner(wsSummary.getCell('A19'), '4. Kategori Bazlı Dağılım (Canlı Formüllü)', COLORS.navyMid, 11);
  wsSummary.getRow(19).height = 24;

  const catHeaders = [
    'Kategori',
    'Toplam',
    'Olsun',
    'Şu an değil',
    'Olmasın',
    'Tartışalım',
    'Boş',
    'Asistan: Kesinlikle/Önerilen',
  ];
  const row20 = wsSummary.getRow(20);
  row20.height = 26;
  catHeaders.forEach((h, i) => {
    const c = row20.getCell(i + 1);
    c.value = h;
    c.font = { name: 'Segoe UI', size: 10, bold: true, color: { argb: COLORS.white } };
    c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: COLORS.slateHeader } };
    c.alignment = { vertical: 'middle', horizontal: i === 0 ? 'left' : 'center', wrapText: true };
    c.border = THIN_BORDER;
  });

  CATEGORIES.forEach((catName, idx) => {
    const r = 21 + idx;
    const row = wsSummary.getRow(r);
    row.height = 21;
    const catCount = FEATURES.filter((f) => f.cat === catName).length;
    const recCount = FEATURES.filter(
      (f) => f.cat === catName && (f.rec === 'Kesinlikle Olsun' || f.rec === 'Önerilen')
    ).length;
    const bg = idx % 2 === 1 ? COLORS.zebra : COLORS.white;

    const cellsData = [
      { val: catName, align: 'left', bold: true },
      { val: { formula: `COUNTIF('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r})`, result: catCount }, align: 'center', bold: true },
      { val: { formula: `COUNTIFS('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r},'Özellik Listesi'!$L$4:$L$${lastFeatureRow},"Olsun")`, result: 0 }, align: 'center', bold: false },
      { val: { formula: `COUNTIFS('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r},'Özellik Listesi'!$L$4:$L$${lastFeatureRow},"Şu an değil")`, result: 0 }, align: 'center', bold: false },
      { val: { formula: `COUNTIFS('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r},'Özellik Listesi'!$L$4:$L$${lastFeatureRow},"Olmasın")`, result: 0 }, align: 'center', bold: false },
      { val: { formula: `COUNTIFS('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r},'Özellik Listesi'!$L$4:$L$${lastFeatureRow},"Tartışalım")`, result: 0 }, align: 'center', bold: false },
      { val: { formula: `COUNTIFS('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r},'Özellik Listesi'!$L$4:$L$${lastFeatureRow},"")`, result: catCount }, align: 'center', bold: false },
      {
        val: {
          formula: `COUNTIFS('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r},'Özellik Listesi'!$G$4:$G$${lastFeatureRow},"Kesinlikle Olsun")+COUNTIFS('Özellik Listesi'!$B$4:$B$${lastFeatureRow},A${r},'Özellik Listesi'!$G$4:$G$${lastFeatureRow},"Önerilen")`,
          result: recCount,
        },
        align: 'center',
        bold: false,
      },
    ];

    cellsData.forEach((cd, cIdx) => {
      const c = row.getCell(cIdx + 1);
      c.value = cd.val;
      c.font = { name: 'Segoe UI', size: 10, bold: cd.bold, color: { argb: COLORS.textDark } };
      c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: bg } };
      c.border = THIN_BORDER;
      c.alignment = { vertical: 'middle', horizontal: cd.align };
    });
  });

  // Total row (row 34)
  const totRowNum = 21 + CATEGORIES.length; // 34
  const totRow = wsSummary.getRow(totRowNum);
  totRow.height = 23;
  const totalRec = FEATURES.filter(
    (f) => f.rec === 'Kesinlikle Olsun' || f.rec === 'Önerilen'
  ).length;
  const colLetters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
  colLetters.forEach((col, i) => {
    const c = totRow.getCell(i + 1);
    if (i === 0) {
      c.value = 'TOPLAM';
    } else {
      const expected = i === 1 || i === 6 ? FEATURES.length : i === 7 ? totalRec : 0;
      c.value = { formula: `SUM(${col}21:${col}33)`, result: expected };
    }
    c.font = { name: 'Segoe UI', size: 10, bold: true, color: { argb: COLORS.textDark } };
    c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: 'FFE2E8F0' } };
    c.border = THIN_BORDER;
    c.alignment = { vertical: 'middle', horizontal: i === 0 ? 'left' : 'center' };
  });

  // ETK 800 Technical Discovery Box (rows 36..43)
  wsSummary.mergeCells('A36:H36');
  styleBanner(
    wsSummary.getCell('A36'),
    '5. Kurulu BeamNG etk800.zip Teknik Keşif Özeti (Doğrudan Oyun Dosyalarından)',
    COLORS.navyMid,
    11
  );
  wsSummary.getRow(36).height = 24;

  const discoveryLines = [
    '• Gövdeler & Varyantlar: Sedan (etk800_body_sedan — 84x) ve Wagon (etk800_body_wagon — 85x); ayrıca Cross-Country (xc), Widebody (ttSport/Rennspecht), Police ve Cargo/Towhitch destekli.',
    '• Aktarma & Aks Yuvaları: Standart ve Wide süspansiyonların ikisi de etk800_differential_F ve etk800_differential_R yuvalarını kabul ediyor — e-aks yerleşimi için ideal.',
    '• Kritik İzolasyon Uyarısı: etk_engine yuvası vehicles/common/etk ile diğer ETK modellerince paylaşılıyor. ETK 800 EV parçaları diğer araçları bozmamak için izole tasarlanmalı (PWR-13).',
    '• Hazır DSE & Adaptif Donanım: etk_DSE içinde adaptiveFront/RearDamper, adaptiveSwayBar, motorTorqueControl, brakeControl, twoStepLaunch, adaptiveBrakeLights ve power_steering_adaptive zaten var.',
    '• Kokpit Ekranları: gauges_screen/gauges_screen.html + gauges_screen.js (Angular/SVG dijital kadran) ve navi_screen.html EV telemetrisi için doğrudan özelleştirilebilir.',
    '• Yakıt Deposu Yuvası: etk800_fueltank arka koltuk altında kompakt enerji modülü için hazır referans noktaları sunuyor; ek olarak alt taban ve ön motor bölmesi değerlendirilebilir.',
  ];
  discoveryLines.forEach((line, idx) => {
    const r = 37 + idx;
    wsSummary.mergeCells(`A${r}:H${r}`);
    const c = wsSummary.getCell(`A${r}`);
    c.value = line;
    c.font = { name: 'Segoe UI', size: 9.5, color: { argb: COLORS.textDark } };
    c.fill = {
      type: 'pattern',
      pattern: 'solid',
      fgColor: { argb: idx === 2 ? COLORS.warnBg : 'FFF8FAFC' },
    };
    c.border = THIN_BORDER;
    c.alignment = { vertical: 'middle', horizontal: 'left', indent: 1, wrapText: true };
    wsSummary.getRow(r).height = 28;
  });

  // Page setup for clean printing / PDF preview if needed
  [wsSummary, wsFeatures, wsConfigs, wsLessons].forEach((ws) => {
    ws.pageSetup.orientation = 'landscape';
    ws.pageSetup.fitToPage = true;
    ws.pageSetup.fitToWidth = 1;
    ws.pageSetup.fitToHeight = 0;
  });

  await wb.xlsx.writeFile(OUTPUT_PATH);
  console.log(`Generated: ${OUTPUT_PATH}`);
  console.log(`Features: ${FEATURES.length}, Config Ideas: ${CONFIG_IDEAS.length}, Lessons: ${PERCHERON_LESSONS.length}`);
}

buildWorkbook().catch((err) => {
  console.error(err);
  process.exit(1);
});
