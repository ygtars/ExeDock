# ExeDock

**Windows programlarını Mac'ten çıkmadan test edin.** Bir `.exe` dosyasına çift tıklarsınız; program Linux sunucunuzdaki sanal Windows'ta çalışır, penceresi ise Mac'inizde sıradan bir uygulama gibi açılır.

[English](README.md)

## Neden yaptım?

8 GB RAM'li bir M1 iMac kullanıyorum. Geliştirdiğim yazılımları arada bir Windows'ta da denemem gerekiyor, ama bu bellekle Mac'te bir de sanal Windows çalıştırmak istemedim. Elimde boş kapasitesi olan bir Linux sunucu vardı, Windows'u oraya kurdum.

İlk başta uzak masaüstüyle bağlanıyordum. Küçük bir programı denemek için her seferinde koca bir masaüstü açmak can sıkıcıydı. Önce programları ayrı pencerelere taşıdım, ardından her birine kendi Dock simgesini verdim. Derken ortaya ExeDock çıktı.

ExeDock'un amacı, **masaüstü programlarını test etmek ve ara sıra kullanmak**. **Oyun, 3D ve video için uygun değildir**; ekran kartı ve ses desteği yoktur. Bu tür işler için Parallels, CrossOver veya gerçek bir Windows bilgisayar daha doğru seçimdir.

> [!WARNING]
> Proje henüz çok yeni ve yalnızca aşağıda anlattığım sistemde denendi. Bir sorunla karşılaşırsanız lütfen issue açın.

## Özellikler

- **Ayrı uygulamalar:** Her Windows programının kendi Dock simgesi vardır. Cmd+Tab ve Cmd+Q da beklediğiniz gibi çalışır.
- **Çift tıklayıp çalıştırma:** `.exe` ve `.msi` dosyaları Windows'a gönderilir ve hemen açılır.
- **Otomatik ekleme:** Windows'a kurduğunuz programlar Mac'te `/Applications/Windows` klasöründe görünür. Programı kaldırdığınızda buradan da silinir.
- **Mac'ten kaldırma:** Bir programı Çöp Sepeti'ne attığınızda, Windows'tan da kaldırılsın mı diye sorulur.
- **Temiz başlangıç:** Windows'u tek tıkla ilk kurulduğu hâline döndürebilirsiniz.
- **Gerçek simgeler:** Finder, `.exe` dosyalarını kendi simgeleriyle gösterir.
- **Ortak pano:** Mac ile Windows arasında metin kopyalayıp yapıştırabilirsiniz.
- **Kopyalama penceresi:** Büyük dosyalarda ne kadarının gittiğini ve kalan süreyi gösterir, isterseniz vazgeçebilirsiniz.
- **Yer açma:** Windows'taki eski kurulum dosyalarını, geçici dosyaları ve inmiş güncellemeleri siler, boşalan yeri sunucuya geri verir.
- **Tam masaüstü:** Gerektiğinde Windows masaüstünü şifre sormadan ayrı bir pencerede açar.
- **Arkada süren kurulumlar:** Kurulum penceresini gizleyip arkada çalışırsa küçük bir pencere kurulumun sürdüğünü gösterir.
- **Otomatik kapanma:** Windows, yaklaşık 30 dakika kullanılmadığında kapanır.

**Henüz desteklenmeyenler:** ses, resim ve dosya kopyalama, bağlantı koptuğunda otomatik yeniden bağlanma, Mac'teki belgeleri Windows programlarıyla açma. İkinci monitörle henüz denemedim.

## Nasıl çalışıyor?

```
Paint.app   ─┐
Notepad.app ─┼─ yerel soket + paylaşımlı bellek ─ çekirdek ─ SSH içinde RDP ─ Linux sunucu ─ Windows
Kurulum.app ─┘
```

Arka planda çalışan çekirdek, [FreeRDP](https://www.freerdp.com) ile Windows'a tek bir RemoteApp (RAIL) bağlantısı kurar. Gelen her pencereyi, ait olduğu programın Mac uygulamasına aktarır.

## Kullandığım sistem

| | |
|---|---|
| **Mac** | iMac M1, 8 GB RAM, 4.5K Retina ekran |
| **Sunucu** | Intel Core i7-11700F, 16 GB RAM, NVMe disk, Ubuntu 24.04 |
| **Sanal Windows** | Windows Server 2019, 4 vCPU, 4 GB RAM |
| **Ağ** | 5 GHz Wi-Fi, FortiGate 60F ve maalesef 100 Mbit switch'ler |

```
iMac M1
  )))  5 GHz Wi-Fi
Erişim noktası
  │    100 Mbit switch
FortiGate 60F
  │    100 Mbit switch
Gigabit switch
  │
Linux sunucu ── özel ağ ── Windows
```

FortiGate'in iki bacağı da 100 Mbit switch'lere bağlı. Sunucunun önünde gigabit switch var, ama bu hatta pek işe yaramıyor. 😄 Mac ile sunucu arasında yaklaşık 11 MB/sn hız alıyorum, ping de 7 ms civarında.

Buna rağmen günlük kullanımda hız veya görüntü sorunu yaşamıyorum. Yazı yazarken, menülerde gezinirken, pencereleri taşırken ya da boyutlandırırken rahatsız edici bir gecikme olmuyor.

| İşlem | Süre |
|---|---|
| Bağlantı açıkken program başlatma | 1,5-3 saniye |
| Bağlantı dahil ilk programı başlatma | 9-18 saniye |
| Windows kapalıyken iki programı birden başlatma | 18 saniye |
| Pencere kapatma | 0,04 saniye |

Süreleri Not Defteri, Paint ve WordPad gibi küçük programlarla birer kez ölçtüm; kapsamlı bir performans testi değildir. İnternet üzerinden veya daha yavaş bir ağda denemedim.

## Gereksinimler

- [Homebrew](https://brew.sh) ve Xcode komut satırı araçları kurulu bir Mac (`xcode-select --install`)
- KVM destekli, x86_64 mimarisinde bir Ubuntu veya Debian sunucu. En az 4 GB boş RAM, 40 GB boş disk alanı, SSH anahtarıyla erişim ve `sudo` yetkisi gerekir.
- [Microsoft Evaluation Center](https://www.microsoft.com/evalcenter/) üzerinden indirilmiş, 64 bit İngilizce **Windows Server 2019 deneme sürümü** ISO dosyası. Deneme süresi 180 gündür. ExeDock, Windows'u içermez; lisans koşullarına uymak sizin sorumluluğunuzdadır.

## Kurulum

```bash
git clone https://github.com/ygtars/ExeDock.git
cd ExeDock
./setup.sh kullanici@sunucu ~/Downloads/windows-server-2019.iso
```

Kurulum betiği sunucuya KVM'yi ve Windows'u kurar, ardından uygulamayı Mac'inizde derler. Bende yaklaşık 17 dakika sürdü, bunun büyük kısmı ISO dosyasının kopyalanmasıydı. Kurulumun sonunda macOS, `.exe` ve `.msi` dosyalarının ExeDock ile açılmasını isteyip istemediğinizi sorar.

Windows için en fazla 32 GB'lık bir disk oluşturulur. Sunucuda yer azsa daha küçük bir disk seçebilirsiniz: `DISK_GB=24 MIN_GB=30 ./setup.sh ...`. Ayarları `~/.config/exedock/config` dosyasından değiştirebilirsiniz.

## Güvenlik

- Windows'a yalnızca sunucunuz üzerinden, SSH ile erişilir. RDP bağlantı noktası ağa açılmaz.
- Windows parolası rastgele oluşturulur ve macOS Anahtar Zinciri'nde saklanır. RDP sertifikası her bağlantıda doğrulanır.
- Çift tıkladığınız programlar Windows'ta **yönetici yetkisiyle** çalışır. Sanal Windows internete çıkabilir ve sunucunun bulunduğu ağa erişebilir. Bu nedenle zararlı yazılım incelemek için kullanmayın.

## Katkıda bulunma

Türkçe veya İngilizce issue ve pull request gönderebilirsiniz.

| Klasör | İçerik |
|---|---|
| `client/` | Çekirdek (`cekirdek.m`) ve program pencereleri (`yuz.m`) |
| `preview/` | Finder simge eklentisi |
| `guest/` | Windows'ta çalışan betikler |
| `server/` | Sanal Windows kurulumu |

## Lisans

[Apache 2.0](LICENSE). ExeDock'un Microsoft ile bir bağlantısı yoktur. Windows, Microsoft'un ticari markasıdır.
