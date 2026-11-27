# ETK 800 EV — Batarya Kapasiteleri, Kütle Dağıtımı ve Enerji Referansı (`ETK800_BATTERY_RATINGS.md`)

**Tarih:** 20 Kasım 2026  
**JBeam Kaynağı:** `src/vehicles/etk800/etk800_ev_batteries.jbeam`  
**Karar Referansı:** `D14` (Seçenek A + 2 Kimya + `250 Wh/L` + `BAT-01/02/06/07/08/09/12`)

---

## 1. Kapasite, Kapalı Hacim ve Kimya Tablosu

- **Yuva (`slotType`):** Yalnızca `"etk800_fueltank"` (`energyStorage`: `electricBattery` / `mainBattery`, `energyType`: `electricEnergy`).
- **Tekil Enerji Muhasebesi (`BAT-06`):** Tüm paketler tek `"mainBattery"` deposu üzerinden tanımlandığı için aynı araçta birden fazla deponun çakışması veya enerji çift sayımı yapısal olarak imkânsızdır.
- **Hacim & Yoğunluk Varsayımları (`BAT-07`, `BAT-08`):**
  - Kapalı muhafaza enerji yoğunluğu: **`250 Wh/L`**
  - Kütle yoğunluğu: **Li-Ion = `160 Wh/kg`**, **ETK Solid-State = `350 Wh/kg`**

| Parça Adı | Kapasite | Yerleşim | Kapalı Hacim (`250 Wh/L`) | Kimya | Fizik Düğüm Toplam Kütlesi |
|---|---:|---|---:|---|---:|
| `etk800_ev_battery_40_liion` | 40 kWh | Arka Koltuk Altı (`BAT-02`) | ~160 L | Li-Ion (`160 Wh/kg`) | **250 kg** (`4×42 + 2×41`) |
| `etk800_ev_battery_40_solidstate` | 40 kWh | Arka Koltuk Altı (`BAT-02`) | ~160 L | ETK Solid-State (`350 Wh/kg`) | **115 kg** (`1×20 + 5×19`) |
| `etk800_ev_battery_65_liion` | 65 kWh | Alt Taban Kaykay (`BAT-01`) | ~260 L | Li-Ion (`160 Wh/kg`) | **406 kg** (`3×62 + 4×54 + 2×2`) |
| `etk800_ev_battery_65_solidstate` | 65 kWh | Alt Taban Kaykay (`BAT-01`) | ~260 L | ETK Solid-State (`350 Wh/kg`) | **186 kg** (`7×26 + 2×2`) |
| `etk800_ev_battery_85_liion` | 85 kWh | Alt Taban Kaykay (`BAT-01`) | ~340 L | Li-Ion (`160 Wh/kg`) | **531 kg** (`3×81 + 4×71 + 2×2`) |
| `etk800_ev_battery_85_solidstate` | 85 kWh | Alt Taban Kaykay (`BAT-01`) | ~340 L | ETK Solid-State (`350 Wh/kg`) | **243 kg** (`3×37 + 4×32 + 2×2`) |
| `etk800_ev_battery_105_liion` | 105 kWh | Alt Taban Uzatılmış (`BAT-01`) | ~420 L | Li-Ion (`160 Wh/kg`) | **656 kg** (`3×100 + 4×88 + 2×2`) |
| `etk800_ev_battery_105_solidstate` | 105 kWh | Alt Taban Uzatılmış (`BAT-01`) | ~420 L | ETK Solid-State (`350 Wh/kg`) | **300 kg** (`3×44 + 4×41 + 2×2`) |
| `etk800_ev_battery_55_track` | 55 kWh | Alt Taban Kaykay (Pist) | ~220 L | Track Silicon-Anode (`track_silicon`) | **148 kg** |

---

## 2. Fizik Düğümleri & `BAT-12` Zarf Uyumu

- **Kompakt `40 kWh` (`evb1`, `evb1l/r`, `evb2`, `evb2l/r`):**
  - Koordinatlar: `X ∈ [-0,34, +0,34] m`, `Y ∈ [+0,78, +0,98] m`, `Z ∈ [+0,28, +0,30] m` (`BAT-02` zarfı içinde, `rdiff`'in >430 mm önünde).
  - Bağlantı: `f4l/r`, `f9l/r`, `r1`, `r1ll/rr`.
- **Alt Taban `65 / 85 / 105 kWh` (`evb1..evb5r` + `evbrg1/2`):**
  - Ana kütle düğümleri: `X ∈ [-0,52, +0,52] m`, `Y ∈ [-0,75, +0,85] m`, `Z ∈ [+0,24, +0,25] m` (`BAT-01` zarfı içinde; alt taban koruması `ut3 z = 0,185` üstünde, koltuk altı `f7/f8 z = 0,43` altında).
  - Bağlantı: `f1..f4` sol/sağ rayları ve `f5r/l`, `f7r/l`, `f8r/l`, `f9r/l` tünel üst rayları.

---

## 3. Başlangıç Şarjı, Harita Şarjı ve Yardımcı Sistemler

- **`BAT-09` Tuning `% SoC` Kaydırıcısı:** Tüm paketler `$fuel` (`0 .. <kapasite> kWh`, `stepDis: 0.5`) değişkenini sunar.
- **`THM-04` Harita EV Şarj İstasyonları:** `electricBattery` + `electricEnergy` yapısı BeamNG `0.40.6` içindeki tüm harita EV şarj noktalarıyla ve Career enerji ikmaliyle doğrudan çalışır.
- **`THM-07` Elektrikli Yardımcı Sistemler:** `etk800EvDrive.lua` kontrolcüsü batarya doluluğu >0 iken `electricalLoadCoef = 1` değerini korur ve far, direksiyon (`powerSteering` `wheelspeed` tabanlı çalıştığı için 0 motor devrinde aktiftir), polis ışık barı ve sistem taban yükünü `mainBattery.storedEnergy` üzerinden Joule cinsinden düşer.
