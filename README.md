# Parla

Bilgisayar mühendisliği öğrencilerini İngilizce staj görüşmelerine hazırlayan mobil uygulama. Flutter ile yazıldı, tek kodla Android ve iOS'u hedefler.

- **Yol haritası:** Dokuz alan (Backend, Frontend, Full Stack, Mobil, Veri Analisti, Veri Mühendisi, DevOps, Yapay Zekâ, Siber Güvenlik). Her alanda Temel, Orta ve İleri düzeyde çalışma konuları, her düzeyin sonunda o alana özel mülakat.
- **Türkçe ve İngilizce:** Konu notları, sorular, örnek cevaplar ve mülakatlar iki dilde. Mülakat dilini kullanıcı seçer.
- **Mülakat:** İpucu olmadan sorular, sonunda puan ve eksik noktalar. Geçme sınırı %60. Ayrıca beş kategoride 28 genel soru.
- **Stella:** Yapay zekâ öğretmeni. Üç boyutlu modellenmiş kıvırcık saçlı bir karakter; okuduğu cümlenin seslerine göre dudakları hareket eder. Derslerde sohbet eder, mülakatlarda soruları sorar. Cevap yazarak ya da mikrofonla verilir.
- **Dersler:** A1'den C1'e 100 ünite, her seviyede 20. Her ünitede altı derse bölünmüş 50 kelime, dil bilgisi, dinleme, Stella ile bir konuşma durumu ve ünite testi. Üniteler kıvrılan bir yol üzerinde durur.
- **Seviye sınavları:** Her seviyenin sonunda 30 soruluk süreli sınav (kelime, dil bilgisi, okuma, dinleme). Bölümler eşit sayılır, geçme sınırı %70. Uygulamanın kendi ölçümüdür, resmî bir CEFR belgesi değildir.
- **Kelimeler:** Her seviyede 1000, derslerde toplam 5000; teknik konular ve yol haritalarıyla birlikte 5228 farklı kelime. Resmi olan kelimeler çıkartmalarla gösterilir ve resimli sorularda sorulur. Kartlardaki Bilmedim, Zor, İyi, Kolay cevapları SM-2 algoritmasına göre sonraki tekrar gününü belirler.
- **Amerikan telaffuzu:** Seslendirme yalnızca Amerikan İngilizcesi sesle yapılır, kelimelerin yanında Amerikan okunuşu (IPA) yazar. Cihazda bu ses yoksa uygulama başka sese geçmez, nasıl indirileceğini söyler.
- **Sohbet:** 100 ünite durumu, staj görüşmesi, alana özel canlı mülakat, teknik mülakat, daily stand-up ve code review. Hatalar Türkçe açıklamayla düzeltilir, sonunda özet çıkar.
- **Quiz ve ilerleme:** Sık yanlış yapılan kelimelerden 10 soru; alan ve seviye gelişimi, seri, son 30 gün, CSV dışa aktarma.

## Kurulum

Gerekenler: Flutter 3.47 veya üstü (`flutter --version`) ve Android Studio ya da bağlı bir telefon.

```bash
dart run tool/kurulum.dart
flutter run
```

`kurulum.dart` yalnızca ilk seferde gerekir. `android` ve `ios` klasörlerini oluşturur, internet ve mikrofon izinlerini, ses motoru erişimini, uygulama adını ve simgesini ayarlar.

Testler: `flutter test`
Android paketi: `flutter build apk --release`

## SM-2 kısaca

Her kelimenin bir kolaylık katsayısı (başta 2.5), üst üste hatırlama sayısı ve gün aralığı vardır.

- **Bilmedim (1):** Aralık 1 güne döner, katsayı değişmez.
- **Zor (3), İyi (4), Kolay (5):** Önce katsayı güncellenir (en az 1.3), sonra aralık 1 gün, 6 gün, ardından önceki aralık × katsayı olur.

Quiz'de doğru 4, yanlış 1 puandır. Zamanı gelmemiş bir kelimeyi quiz'de doğru bilmek aralığı uzatmaz, yalnızca kayda geçer. Kod: `lib/logic/sm2.dart`

## Yapay zekâ

Anahtar olmadan sohbet hazır senaryolarla, cevap kontrolü anahtar kelimelerle çalışır. Canlı sohbet ve cevap değerlendirmesi için:

1. aistudio.google.com adresinden bir Gemini API anahtarı al.
2. Bugün > Ayarlar > Sohbet botu bölümüne yapıştır.

Varsayılan model `gemini-3.5-flash-lite`, aynı ekrandan değiştirilebilir. Anahtar cihazda düz metin olarak saklanır ve koda yazılmaz. Uygulamayı yayımlarken istekler bir sunucudan geçmeli, anahtar uygulamada durmamalıdır.

Başka bir sağlayıcı eklemek için `lib/services/live_tutor.dart` içindeki `LiveTutor` sınıfından yalnızca `complete` yöntemini yazan yeni bir sınıf türet.

## Klasör yapısı

```
assets/content/   Dersler, kelimeler, yol haritaları, sorular, okunuşlar (JSON)
assets/stella/    Stella'nın görselleri ve ağız kareleri
lib/models/       Veri sınıfları
lib/data/         İçeriği okuma, cihazda saklama
lib/logic/        SM-2, quiz, mülakat kontrolü, ders ve sınav üretimi, ağız hareketleri, durum yönetimi
lib/services/     Sohbet motorları, seslendirme, konuşma tanıma
lib/screens/      Ekranlar
lib/widgets/      Ortak bileşenler
test/             Mantık testleri
tool/             Kurulum betiği ve simgeler
```

## Bilinen eksikler

- Hesap ve bulut yedeği yok; veriler yalnızca cihazda durur.
- Sohbet isteği telefondan doğrudan Gemini'ye gider.
- Çevrimdışı cevap kontrolü anlamı değil, kelimeleri kontrol eder.
- Ekran (widget) testleri yok.
- Dudak hareketi yazıdan hesaplanır, sesin kendisinden değil; bazı seslerde küçük kayma olabilir.

## Lisans notu

Yazı tipleri: ParlaDisplay Grandstander'dan, ParlaText Nunito'dan alınmış alt kümelerdir; okunuşlar Noto Sans kullanır. Hepsi SIL Open Font License ile dağıtılır, metinler `assets/fonts/` içindedir. Stella'nın yüzü ICT-FaceKit (USC Institute for Creative Technologies, MIT) taban modelinden özgün olarak biçimlendirildi, lisansı `NOTICE-ICT-FaceKit.txt` dosyasında. Okunuşlar CMU Pronouncing Dictionary'den türetildi, lisansı `NOTICE-CMUdict.txt` dosyasında. Çıkartmalar Microsoft'un Fluent Emoji setindendir (MIT), beyaz kenarları sonradan eklendi; lisansı `NOTICE-Fluent-Emoji.txt` dosyasında. Kelime örneklerinin büyük bölümü Tatoeba'nın açık Türkçe–İngilizce cümlelerinden seçildi (CC BY 2.0 FR), ayrıntısı `NOTICE-Tatoeba.txt` dosyasında. Alan seçme fikri roadmap.sh'ten esinlendi; dil bilgisi, dinleme, konuşma, sınav ve konu metinleri bu uygulama için yazıldı.
