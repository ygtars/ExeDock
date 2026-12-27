# ExeDock

**Windows programlarını Mac'ten, Mac uygulaması gibi test et.** Bir `.exe` dosyasına çift tıkla: program kendi Linux sunucundaki Windows'ta çalışır, penceresi Mac'inde kendi Dock simgesiyle açılır.

[English](README.md)

## Neden

Dürüst cevap: 8 GB RAM'li bir M1 Mac'te çalışıyorum. 😄

Yazdığım yazılımların Windows'ta da çalışması gerekiyor, arada bir kurulum dosyası ya da `.exe` denemem lazım. Bu küçücük makinede, açık duran onca şeyin yanında bir de koca Windows çalıştırmak pek keyifli olmayacaktı. Ama kenarda belleği boş duran bir Linux sunucum vardı. Ben de dedim ki: ağır işi sunucu yapsın, Mac'im sadece pencereyi göstersin.

Sonra tek bir düğmeye basmak için koca uzak masaüstüne bakmaktan sıkıldım, her programın kendi penceresi oldu. Sonra kendi Dock simgesi. Sonra bir uygulamayı Mac'te çöpe atınca Windows'tan da gitsin istedim, artık onu da soruyor. ExeDock aşağı yukarı böyle ortaya çıktı.

O yüzden onu olduğu gibi gör: **sıradan masaüstü programlarını test etmek ve ara sıra kullanmak** için bir araç. **Oyun için değil**, 3D ve video için de değil. Ekran kartı da ses de yok. Bunlar gerekiyorsa Parallels'a, CrossOver'a ya da gerçek bir PC'ye bak.

Senin de küçük bir Mac'in ve kenarda biraz yeri olan bir sunucun varsa umarım işini kolaylaştırır.

> [!WARNING]
> Erken sürüm. Geliştiricisi tek bir düzende kullanıyor: Apple silicon, macOS 26, Ubuntu 24.04. Sende sorun çıkarsa lütfen issue aç.

## Neler yapar

- **Her program ayrı bir Mac uygulamasıdır**: kendi Dock simgesi, Cmd+Tab'da kendi yeri, kendi Cmd+Q'su olur.
- **`.exe` ve `.msi` dosyalarına çift tıklayınca** dosya Windows'a gider ve açılır.
- **Kurulan programlar** `/Applications/Windows` klasörüne kendiliğinden gelir. Windows'tan kaldırılınca Mac'ten de gider.
- **Uygulamayı çöpe atınca** Windows'tan da kaldırmak isteyip istemediğini sorar.
- **Temiz hale dön:** Windows tek tıkla kurulumdan hemen sonraki haline döner, sıradaki teste hazır olur.
- **Finder, `.exe` dosyalarını** içindeki gerçek simgeyle gösterir.
- **Metin panosu** iki yönde de çalışır.
- **Windows, yaklaşık 30 dakika kullanılmazsa** kendini kapatır.

Henüz yok: ses, resim ve dosya panosu, otomatik yeniden bağlanma, Mac belgelerini Windows programıyla açma. İkinci monitör denenmedi.

## Nasıl çalışır

```
Paint.app   ─┐
Notepad.app ─┼─ yerel soket + paylaşımlı bellek ─ çekirdek ─ SSH içinde RDP ─ Linux sunucu ─ Windows
Kurulum.app ─┘
```

Görünmeyen bir çekirdek, [FreeRDP](https://www.freerdp.com) ile tek bir RemoteApp (RAIL) oturumu tutar. Her Windows penceresi, ait olduğu programın küçük Mac uygulamasına verilir.

## Gerekenler

- [Homebrew](https://brew.sh) ve Xcode komut satırı araçları kurulu bir Mac (`xcode-select --install`)
- KVM destekli, x86_64 Ubuntu ya da Debian sunucu: 4 GB boş RAM, 40 GB boş disk, SSH anahtarıyla giriş ve `sudo` yetkisi
- [Microsoft Evaluation Center](https://www.microsoft.com/evalcenter/)'dan 64 bit İngilizce **Windows Server 2019 deneme** ISO'su. 180 gün çalışır. ExeDock Windows'u içermez, lisansı senin sorumluluğundadır.

## Kurulum

```bash
git clone https://github.com/ygtars/ExeDock.git
cd ExeDock
./setup.sh kullanici@sunucu ~/Downloads/windows-server-2019.iso
```

Bu komut sunucuya KVM'yi kurar, Windows'u hazırlar, uygulamayı Mac'inde derler ve `.exe` ile `.msi` dosyalarını ona bağlar. Ayarlar `~/.config/exedock/config` dosyasındadır.

## Güvenlik

- Windows'a yalnız sunucuna SSH ile ulaşılır. RDP ağa açılmaz.
- Windows parolası rastgele üretilir ve macOS Anahtar Zinciri'nde durur. RDP sertifikası her bağlantıda denetlenir.
- Çift tıkladığın programlar Windows içinde **yönetici olarak** çalışır. Windows'un internet erişimi vardır ve sunucunun ağına ulaşabilir. Zararlı yazılım denemek için güvenli bir ortam sayma.

## Katkı

Issue ve pull request'ler Türkçe ya da İngilizce olabilir.

| Klasör | İçindekiler |
|---|---|
| `client/` | Çekirdek (`cekirdek.m`) ve program uygulaması (`yuz.m`) |
| `preview/` | Finder simge eklentisi |
| `guest/` | Windows içinde çalışan betikler |
| `server/` | Windows'un kurulumu |

## Lisans

[Apache 2.0](LICENSE). ExeDock'un Microsoft ile bağlantısı yoktur. Windows, Microsoft'un ticari markasıdır.
