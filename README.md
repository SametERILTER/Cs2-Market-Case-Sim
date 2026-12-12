<div align="center">

# 🎯 CS2 Borsa & Kasa Açma Simülasyonu

**Counter-Strike 2 Kaplamaları Aracılığıyla Borsa Sistemi Gerçeklenmesi**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-120Hz%20Ready-3DDC84?style=for-the-badge&logo=android&logoColor=white)
![Material 3](https://img.shields.io/badge/Material%20Design-3-757575?style=for-the-badge&logo=materialdesign&logoColor=white)

</div>

---

## 📌 Proje Hakkında

Bu proje, **Counter-Strike 2 (CS2)** ekosistemindeki silah kaplamalarının (skin) alım-satım dinamiklerini ve kasa açma mekaniklerini mobil ortama taşıyan etkileşimli bir **borsa ve kasa simülasyonu** uygulamasıdır.

Kullanıcılar gerçek maddi risk almadan sanal bakiyeleriyle:
- 🎁 Güncel CS2 kasalarını ve hatıra (Souvenir) paketlerini inceleyip sesli & animasyonlu rulet ile açabilir,
- 📈 Her **2 saniyede bir** güncellenen canlı borsa fiyatlarını **Mum (Candlestick)** ve çizgi grafikleriyle analiz edebilir,
- 🤖 Kendi belirledikleri fiyatlardan ilan oluşturarak arka plandaki **yapay zekâ bot alıcılarla** ticaret yapabilir,
- 💼 Envanterlerini ve **Toplam Servet** durumlarını anlık kâr/zarar takibiyle yönetebilir.

---

## ✨ Öne Çıkan Özellikler

- **🎁 Gerçekçi Kasa Açma Ruleti:** `just_audio` ile senkronize edilmiş CS2 kasa açma sesi, `Cubic` fiziksel yavaşlama eğrisi ve kart geçişlerinde dokunsal titreşim (`HapticFeedback`) desteği.
- **📊 Özel `CustomPainter` Mum Grafikleri:** Üçüncü parti grafik kütüphanesi kullanılmadan sıfırdan çizilen 1 saatlik, 24 saatlik ve 7 günlük OHLC mum grafikleri ile dokunmatik fiyat inceleme.
- **💹 Canlı Borsa & Bot Pazarı:** Arka planda sürekli çalışan fiyat motoru, kayan fiyat bandı (ticker) ve piyasa fiyatına göre kullanıcı ilanlarını otomatik satın alan bot alıcılar.
- **🌙 Çevrimdışı Önbellek & Özeti:** İlk açılışta `ByMykel CSGO-API` üzerinden çekilen tüm skin/kasa verileri `SharedPreferences` ile cihazda saklanır; uygulama kapalı kaldığı süredeki portföy değişimi açılışta özetlenir.
- **⚡ 120 Hz Akıcı Deneyim:** Android cihazlarda `preferredDisplayModeId` ile en yüksek ekran yenileme hızı desteği ve koyu tema (Dark Mode) uyumlu arayüz.

---

## 📱 Ekran Görüntüleri

### 🎁 Kasalar Ekranı ve Kasa İçeriği
Silah kasaları ve hatıra paketleri arama, kategori ve sıralama filtreleriyle listelenir; kasa detayında içinden çıkabilecek nadir bıçak/eldivenler ve skinler görüntülenir.

<p align="center">
  <img src="images/rapor_1_kasalar.png" alt="Kasalar Ekranı ve Kasa Detayı" width="85%" />
</p>

### 🎰 Kasa Açma Ruleti ve Sonuç Ekranı
Bakiyeden kasa + anahtar bedeli düşülerek 60 kartlık rulet sesle eş zamanlı başlatılır. Kazanılan eşya anında satılabilir, envantere eklenebilir veya özel fiyatla ilana koyulabilir.

<p align="center">
  <img src="images/rapor_2_rulet.png" alt="Kasa Açma Ruleti ve Sonuç Ekranı" width="85%" />
</p>

### 📈 Canlı Borsa ve Mum (Candlestick) Grafiği
Fiyatlar her 2 saniyede bir dinamik olarak güncellenir; skine tıklandığında 1S / 24S / 7G mum grafiği üzerinden analiz yapılarak alım gerçekleştirilir.

<p align="center">
  <img src="images/rapor_3_borsa_ilanlar.png" alt="Canlı Borsa ve Mum Grafiği" width="85%" />
</p>

### 🏷️ Canlı İlanlar ve İlan Oluşturma
Kullanıcılar piyasa fiyatına göre kâr/zarar oranını canlı görerek ilan oluşturabilir; oluşturulan ilanlar bot oyuncular tarafından otomatik olarak değerlendirilip satın alınır.

<p align="center">
  <img src="images/rapor_4_envanter_satis.png" alt="Canlı İlanlar ve İlan Oluşturma" width="85%" />
</p>

### 💼 Envanter ve Toplam Servet Takibi
Cüzdan nakit bakiyesi, envanterdeki skinlerin güncel değeri ve toplam kâr/zarar durumu tek kartta özetlenir; skinler nadirliğe veya fiyata göre filtrelenip sıralanabilir.

<p align="center">
  <img src="images/envanter_screen.jpeg" alt="Envanter ve Toplam Servet Ekranı" width="42%" />
</p>

### 📖 Skin Kataloğu ve Detay İnceleme
API üzerinden çekilen tüm CS2 skinleri silah kategorilerine göre listelenir; detay penceresinde nadirlik seviyesi, aşınma (float) aralığı skalası ve fiyat grafiği sunulur.

<p align="center">
  <img src="images/rapor_5_katalog.png" alt="Skin Kataloğu ve Detay İnceleme" width="85%" />
</p>

---

## 🛠️ Kullanılan Teknolojiler

| Teknoloji / Paket | Kullanım Amacı |
| :--- | :--- |
| **Flutter & Dart** | Çapraz platform kullanıcı arayüzü ve iş mantığı |
| **ByMykel CSGO-API** | Güncel CS2 kasa, skin, nadirlik ve aşınma (float) verileri |
| **`http`** | Asenkron REST API istekleri |
| **`shared_preferences`** | Bakiye, envanter, ilanlar ve API önbelleğinin yerel JSON kaydı |
| **`just_audio`** | Kasa açılış ruleti ses efektinin senkronize oynatılması |
| **`CustomPainter`** | Özel OHLC mum grafikleri ve rulet ibresi çizimi |
| **Material Design 3** | Koyu tema bileşenleri ve modern arayüz tasarımı |

---

## 🚀 Kurulum ve Çalıştırma

1. **Depoyu klonlayın:**
   ```bash
   git clone https://github.com/<kullanici-adi>/<repo-adi>.git
   cd <repo-adi>
   ```

2. **Bağımlılıkları yükleyin:**
   ```bash
   flutter pub get
   ```

3. **Uygulamayı çalıştırın:**
   ```bash
   flutter run
   ```

4. **Release APK almak için:**
   ```bash
   flutter build apk --release
   ```

---

## 👥 Geliştiriciler

Bu proje **İstanbul Medeniyet Üniversitesi – Bilgisayar Mühendisliği Bölümü** *Mobil Programlama Dersi Final Projesi* kapsamında geliştirilmiştir.

- **Efrail Toprak Şengül**
- **Samet Erilter**
- **Yiğit Koçak**
