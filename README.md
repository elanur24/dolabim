# Dolabım – Kıyafet Dolabı ve Kombin Planlayıcı

Veri Tabanı Yönetim Sistemleri dersi dönem projesi. Kullanıcılar kıyafetlerini fotoğraflarıyla dolaplarına ekler, kombin oluşturur, giydikleri kombinleri takip eder ve renk uyumuna göre "yarın ne giyeyim?" önerisi alır. Her kullanıcı yalnızca kendi dolabını görür.

**Teknolojiler:** SQL Server (T-SQL), Python, Flask, pyodbc, Bootstrap 5

## Özellikler

- Kayıt ve giriş (şifreler hash'lenerek saklanır)
- Fotoğraflı kıyafet ekleme (kategori, renk, marka, mevsim, etkinlik)
- Kombin oluşturma, kopyalama ve fotoğraflı görüntüleme
- Kombin giyme: giyilen parçalar otomatik kirli olur, giyilme sayıları artar (trigger)
- Kirli parçası olan kombinin giyilmesi veri tabanı tarafından engellenir
- Mevsim ve etkinliğe göre renk uyumlu kombin önerisi
- İstatistik view'ları: en az giyilenler, giyim başına maliyet
- **Takılarım:** takılar ayrı bir bölümde tutulur, kombinlere eklenebilir; giyilince kirli sayılmaz
- **Keşfet:** kombinler varsayılan olarak gizlidir; istenen kombin herkese açık paylaşılır ve tüm kullanıcılar Keşfet sayfasında görür
- Elle kombin oluşturma (dolaptan ve takılardan parça seçerek)

## Veri tabanı

13 tablo, 3NF. Ayrıntılar proje raporundadır (`rapor/` klasörü).

| Dosya | İçerik |
|-------|--------|
| `sql/01_schema.sql` | Veri tabanı ve tablolar (varsa eski `Dolabim` veri tabanını siler) |
| `sql/02_seed_data.sql` | Örnek veriler |
| `sql/03_queries_views.sql` | Örnek sorgular ve view'lar |
| `sql/04_triggers_procedures.sql` | Trigger ve stored procedure'ler |
| `sql/05_color_matching.sql` | Renk uyum tablosu ve renk uyumlu öneri procedure'ü |
| `sql/06_taki_ve_paylasim.sql` | Takı kategorisi, herkese açık kombinler, Keşfet view'ı, sahiplik trigger'ı (mevcut veriyi silmez) |

## Kurulum

### 1. Veri tabanı

SQL Server Management Studio'da (SSMS) `sql` klasöründeki dosyaları **01'den 06'ya sırayla**, her biri için yeni bir sorgu penceresinde çalıştırın.

> Örnek veri dosyasındaki kullanıcının şifresi yer tutucudur. Uygulamayı denemek için kayıt sayfasından yeni bir hesap oluşturun.

### 2. Web uygulaması

Gereksinimler: Python 3, [ODBC Driver 18 for SQL Server](https://learn.microsoft.com/sql/connect/odbc/download-odbc-driver-for-sql-server)

```
pip install flask pyodbc
cd app
python app.py
```

Tarayıcıda http://127.0.0.1:5000 adresini açın.

`app/app.py` içindeki `SERVER=localhost\\SQLEXPRESS` değerini kendi SQL Server örnek adınıza göre düzenleyin. Adlandırılmış örneğe (SQLEXPRESS) bağlanmak için Windows'ta **SQL Server Browser** servisinin çalışıyor olması gerekir.

Oturum anahtarı `DOLABIM_SECRET` ortam değişkeniyle verilebilir. Gerçek bir yayında koddaki varsayılan değer kullanılmamalıdır.

## Proje yapısı

```
dolabim/
├── app/
│   ├── app.py            # Flask uygulaması
│   ├── templates/        # HTML şablonları
│   └── static/uploads/   # Yüklenen fotoğraflar (repoya dahil değil)
├── sql/                  # Veri tabanı betikleri
└── rapor/                # Proje raporu
```

## Sınırlamalar

- Geliştirme sunucusuyla çalışır, gerçek yayın için bir üretim sunucusu ve HTTPS gerekir.
- Renk uyumu kural tabanlıdır (`color_matches` tablosu), kişisel zevki bilmez.
