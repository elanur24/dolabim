import os
import uuid
import pyodbc
from functools import wraps
from flask import (Flask, render_template, request, redirect, url_for,
                   flash, session)
from werkzeug.security import generate_password_hash, check_password_hash

app = Flask(__name__)
# Bu metni kendi uzun ve rastgele bir metninle değiştir
app.secret_key = os.environ.get("DOLABIM_SECRET", "bunu-uzun-rastgele-bir-metinle-degistir-93hf72")
app.config["MAX_CONTENT_LENGTH"] = 5 * 1024 * 1024  # en fazla 5 MB

YUKLEME_KLASORU = os.path.join(app.root_path, "static", "uploads")
os.makedirs(YUKLEME_KLASORU, exist_ok=True)
IZINLI_UZANTILAR = {"png", "jpg", "jpeg", "webp", "gif"}
TAKI = "Takı"  # takı kategorisinin veri tabanındaki adı

BAGLANTI = (
    "DRIVER={ODBC Driver 18 for SQL Server};"
    "SERVER=localhost\\SQLEXPRESS;"
    "DATABASE=Dolabim;"
    "Trusted_Connection=yes;"
    "TrustServerCertificate=yes;"
)


def sorgula(sql, parametreler=()):
    """SELECT veya sonuç döndüren EXEC için."""
    conn = pyodbc.connect(BAGLANTI, timeout=5, autocommit=True)
    try:
        cur = conn.cursor()
        cur.execute(sql, parametreler)
        return cur.fetchall()
    finally:
        conn.close()


def degistir(sql, parametreler=()):
    """UPDATE / INSERT / sonuç döndürmeyen EXEC için."""
    conn = pyodbc.connect(BAGLANTI, timeout=5, autocommit=True)
    try:
        conn.cursor().execute(sql, parametreler)
    finally:
        conn.close()


def uid():
    return session["kullanici_id"]


def giris_gerekli(f):
    @wraps(f)
    def sarmal(*args, **kwargs):
        if "kullanici_id" not in session:
            flash("Devam etmek için giriş yapın.", "warning")
            return redirect(url_for("giris"))
        return f(*args, **kwargs)
    return sarmal


def kombin_benim_mi(kombin_id):
    return bool(sorgula(
        "SELECT 1 FROM outfits WHERE outfit_id = ? AND user_id = ?",
        (kombin_id, uid()),
    ))


def taki_kategori_id():
    satir = sorgula("SELECT category_id FROM categories WHERE name = ?", (TAKI,))
    return satir[0].category_id if satir else None


def parca_listesi(taki_mi):
    """Kullanıcının kıyafetlerini ya da takılarını döndürür."""
    kosul = "c.name = ?" if taki_mi else "c.name <> ?"
    return sorgula(
        f"""
        SELECT i.item_id, i.name, c.name AS category, co.name AS color,
               co.hex_code, b.name AS brand, i.price, i.wear_count,
               i.is_clean, i.image_url
        FROM clothing_items i
        JOIN categories c ON c.category_id = i.category_id
        JOIN colors co    ON co.color_id   = i.color_id
        LEFT JOIN brands b ON b.brand_id   = i.brand_id
        WHERE i.user_id = ? AND {kosul}
        ORDER BY c.name, i.name
        """,
        (uid(), TAKI),
    )


def kombin_parcalari(kosul_sql, parametreler):
    """Kombin id'sine göre gruplanmış parça listesi (fotoğraf gösterimi için)."""
    satirlar = sorgula(
        f"""
        SELECT oi.outfit_id, i.name, i.image_url, co.hex_code, c.name AS category
        FROM outfit_items oi
        JOIN outfits o        ON o.outfit_id   = oi.outfit_id
        JOIN clothing_items i ON i.item_id     = oi.item_id
        JOIN colors co        ON co.color_id   = i.color_id
        JOIN categories c     ON c.category_id = i.category_id
        WHERE {kosul_sql}
        ORDER BY oi.outfit_id, i.category_id
        """,
        parametreler,
    )
    parcalar = {}
    for s in satirlar:
        parcalar.setdefault(s.outfit_id, []).append(s)
    return parcalar


def kombin_kaydet(isim, not_, idler, herkese_acik):
    """Kombini ve parçalarını tek transaction içinde kaydeder."""
    conn = pyodbc.connect(BAGLANTI, timeout=5)  # transaction için autocommit kapalı
    try:
        cur = conn.cursor()
        cur.execute(
            "INSERT INTO outfits (user_id, name, note, is_public, shared_at) "
            "OUTPUT INSERTED.outfit_id "
            "VALUES (?, ?, ?, ?, CASE WHEN ? = 1 THEN GETDATE() END)",
            (uid(), isim, not_, int(herkese_acik), int(herkese_acik)),
        )
        yeni_id = cur.fetchone()[0]
        for k in idler:
            cur.execute(
                "INSERT INTO outfit_items (outfit_id, item_id) "
                "SELECT ?, item_id FROM clothing_items WHERE item_id = ? AND user_id = ?",
                (yeni_id, int(k), uid()),
            )
        conn.commit()
    except pyodbc.Error:
        conn.rollback()
        raise
    finally:
        conn.close()


def foto_kaydet(dosya):
    """Yüklenen fotoğrafı kaydeder, veri tabanına yazılacak yolu döndürür."""
    if not dosya or dosya.filename == "" or "." not in dosya.filename:
        return None
    uzanti = dosya.filename.rsplit(".", 1)[-1].lower()
    if uzanti not in IZINLI_UZANTILAR:
        return None
    ad = uuid.uuid4().hex + "." + uzanti
    dosya.save(os.path.join(YUKLEME_KLASORU, ad))
    return "uploads/" + ad


# ---------------- Giriş / Kayıt / Çıkış ----------------

@app.route("/kayit", methods=["GET", "POST"])
def kayit():
    if request.method == "POST":
        ad = request.form.get("username", "").strip()
        eposta = request.form.get("email", "").strip().lower()
        sifre = request.form.get("password", "")
        sifre2 = request.form.get("password2", "")

        if len(ad) < 3 or len(ad) > 50:
            flash("Kullanıcı adı 3-50 karakter olmalı.", "danger")
        elif "@" not in eposta or len(eposta) > 100:
            flash("Geçerli bir e-posta adresi girin.", "danger")
        elif len(sifre) < 6:
            flash("Şifre en az 6 karakter olmalı.", "danger")
        elif sifre != sifre2:
            flash("Şifreler aynı değil.", "danger")
        else:
            try:
                satir = sorgula(
                    "INSERT INTO users (username, email, password_hash) "
                    "OUTPUT INSERTED.user_id VALUES (?, ?, ?)",
                    (ad, eposta, generate_password_hash(sifre)),
                )
            except pyodbc.IntegrityError:
                flash("Bu kullanıcı adı veya e-posta zaten kayıtlı.", "danger")
            else:
                session.clear()
                session["kullanici_id"] = satir[0][0]
                session["kullanici_adi"] = ad
                flash("Hesabın oluşturuldu, hoş geldin! Dolabın şimdilik boş, ilk parçanı ekleyebilirsin.", "success")
                return redirect(url_for("dolap"))
    return render_template("register.html")


@app.route("/giris", methods=["GET", "POST"])
def giris():
    if request.method == "POST":
        ad = request.form.get("username", "").strip()
        sifre = request.form.get("password", "")
        satir = sorgula(
            "SELECT user_id, username, password_hash FROM users WHERE username = ?",
            (ad,),
        )
        gecerli = False
        if satir:
            try:
                gecerli = check_password_hash(satir[0].password_hash, sifre)
            except ValueError:
                gecerli = False
        if gecerli:
            session.clear()
            session["kullanici_id"] = satir[0].user_id
            session["kullanici_adi"] = satir[0].username
            return redirect(url_for("dolap"))
        flash("Kullanıcı adı veya şifre hatalı.", "danger")
    return render_template("login.html")


@app.route("/cikis", methods=["POST"])
def cikis():
    session.clear()
    flash("Çıkış yaptın.", "success")
    return redirect(url_for("giris"))


# ---------------- Sayfalar ----------------

@app.route("/")
def anasayfa():
    return redirect(url_for("dolap"))


@app.route("/dolap")
@giris_gerekli
def dolap():
    return render_template("closet.html", parcalar=parca_listesi(False), taki_mi=False)


@app.route("/takilarim")
@giris_gerekli
def takilar():
    return render_template(
        "closet.html",
        parcalar=parca_listesi(True),
        taki_mi=True,
        taki_id=taki_kategori_id(),
    )


@app.route("/parca-ekle", methods=["GET", "POST"])
@giris_gerekli
def parca_ekle():
    if request.method == "POST":
        isim = request.form.get("name", "").strip()
        try:
            fiyat = float(request.form.get("price", "0").replace(",", "."))
        except ValueError:
            fiyat = -1
        if not isim or fiyat < 0:
            flash("Parça adı ve geçerli bir fiyat girin.", "danger")
            return redirect(url_for("parca_ekle"))

        dosya = request.files.get("foto")
        foto_yolu = foto_kaydet(dosya)
        if dosya and dosya.filename and not foto_yolu:
            flash("Fotoğraf png, jpg, jpeg, webp veya gif olmalı.", "danger")
            return redirect(url_for("parca_ekle"))

        marka = request.form.get("brand_id") or None
        tarih = request.form.get("purchase_date") or None

        conn = pyodbc.connect(BAGLANTI, timeout=5)  # transaction için autocommit kapalı
        try:
            cur = conn.cursor()
            cur.execute(
                """
                INSERT INTO clothing_items
                  (user_id, category_id, brand_id, color_id, name, price,
                   purchase_date, size, material, image_url)
                OUTPUT INSERTED.item_id
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    uid(),
                    int(request.form["category_id"]),
                    marka,
                    int(request.form["color_id"]),
                    isim,
                    fiyat,
                    tarih,
                    request.form.get("size", "").strip() or None,
                    request.form.get("material", "").strip() or None,
                    foto_yolu,
                ),
            )
            yeni_id = cur.fetchone()[0]
            for m in request.form.getlist("mevsim"):
                cur.execute(
                    "INSERT INTO item_seasons (item_id, season_id) VALUES (?, ?)",
                    (yeni_id, int(m)),
                )
            for e in request.form.getlist("etkinlik"):
                cur.execute(
                    "INSERT INTO item_occasions (item_id, occasion_id) VALUES (?, ?)",
                    (yeni_id, int(e)),
                )
            conn.commit()
        except pyodbc.Error as hata:
            conn.rollback()
            flash("Parça eklenemedi: " + str(hata), "danger")
            return redirect(url_for("parca_ekle"))
        finally:
            conn.close()

        flash(f"'{isim}' dolabına eklendi.", "success")
        if int(request.form["category_id"]) == taki_kategori_id():
            return redirect(url_for("takilar"))
        return redirect(url_for("dolap"))

    return render_template(
        "add_item.html",
        secili_kategori=request.args.get("kategori", type=int),
        kategoriler=sorgula("SELECT category_id, name FROM categories ORDER BY name"),
        renkler=sorgula("SELECT color_id, name FROM colors ORDER BY name"),
        markalar=sorgula("SELECT brand_id, name FROM brands ORDER BY name"),
        mevsimler=sorgula("SELECT season_id, name FROM seasons ORDER BY season_id"),
        etkinlikler=sorgula("SELECT occasion_id, name FROM occasions ORDER BY occasion_id"),
    )


@app.route("/parca/<int:parca_id>/foto", methods=["POST"])
@giris_gerekli
def parca_foto(parca_id):
    yol = foto_kaydet(request.files.get("foto"))
    if not yol:
        flash("Geçerli bir fotoğraf seçin (png, jpg, jpeg, webp, gif).", "danger")
    else:
        degistir(
            "UPDATE clothing_items SET image_url = ? WHERE item_id = ? AND user_id = ?",
            (yol, parca_id, uid()),
        )
        flash("Fotoğraf kaydedildi.", "success")
    if request.form.get("geri") == "takilar":
        return redirect(url_for("takilar"))
    return redirect(url_for("dolap"))


@app.route("/yika", methods=["POST"])
@giris_gerekli
def yika():
    sonuc = sorgula("EXEC usp_wash_items @user_id = ?", (uid(),))
    adet = sonuc[0].washed_item_count if sonuc else 0
    flash(f"{adet} parça yıkandı ve temiz olarak işaretlendi.", "success")
    return redirect(url_for("dolap"))


@app.route("/kombinler")
@giris_gerekli
def kombinler():
    liste = sorgula(
        """
        SELECT outfit_id, outfit_name, is_public, items, item_count, times_worn
        FROM v_outfit_details
        WHERE user_id = ?
        ORDER BY outfit_id
        """,
        (uid(),),
    )
    parcalar = kombin_parcalari("o.user_id = ?", (uid(),))
    return render_template(
        "outfits.html",
        kombinler=liste,
        parcalar=parcalar,
        takilar=parca_listesi(True),
    )


@app.route("/kombin-olustur", methods=["GET", "POST"])
@giris_gerekli
def kombin_olustur():
    if request.method == "POST":
        isim = request.form.get("isim", "").strip()
        idler = request.form.getlist("parca")
        if not isim:
            flash("Kombine bir isim ver.", "danger")
        elif not idler:
            flash("Kombine en az bir parça seç.", "danger")
        else:
            try:
                kombin_kaydet(
                    isim,
                    request.form.get("not", "").strip() or None,
                    idler,
                    request.form.get("herkese_acik") == "1",
                )
            except pyodbc.Error as hata:
                flash("Kombin kaydedilemedi: " + str(hata), "danger")
            else:
                flash(f"'{isim}' kombinlerine eklendi.", "success")
                return redirect(url_for("kombinler"))

    tum = parca_listesi(False) + parca_listesi(True)
    gruplar = {}
    for p in tum:
        gruplar.setdefault(p.category, []).append(p)
    return render_template("create_outfit.html", gruplar=gruplar)


@app.route("/kombin/<int:kombin_id>/gorunurluk", methods=["POST"])
@giris_gerekli
def kombin_gorunurluk(kombin_id):
    acik = request.form.get("herkese_acik") == "1"
    sonuc = sorgula(
        "EXEC usp_set_outfit_visibility @outfit_id = ?, @user_id = ?, @is_public = ?",
        (kombin_id, uid(), int(acik)),
    )
    if not sonuc or sonuc[0].updated_count == 0:
        flash("Böyle bir kombin bulunamadı.", "danger")
    elif acik:
        flash("Kombin paylaşıldı. Artık Keşfet sayfasında herkes görebilir.", "success")
    else:
        flash("Kombin gizlendi. Artık sadece sen görebilirsin.", "success")
    return redirect(url_for("kombinler"))


@app.route("/kombin/<int:kombin_id>/taki-ekle", methods=["POST"])
@giris_gerekli
def kombin_taki_ekle(kombin_id):
    if not kombin_benim_mi(kombin_id):
        flash("Böyle bir kombin bulunamadı.", "danger")
        return redirect(url_for("kombinler"))
    taki_id = request.form.get("taki_id", type=int)
    try:
        degistir(
            """
            INSERT INTO outfit_items (outfit_id, item_id)
            SELECT ?, i.item_id
            FROM clothing_items i
            JOIN categories c ON c.category_id = i.category_id
            WHERE i.item_id = ? AND i.user_id = ? AND c.name = ?
              AND NOT EXISTS (SELECT 1 FROM outfit_items
                              WHERE outfit_id = ? AND item_id = i.item_id)
            """,
            (kombin_id, taki_id, uid(), TAKI, kombin_id),
        )
        flash("Takı kombine eklendi.", "success")
    except pyodbc.Error as hata:
        flash("Takı eklenemedi: " + str(hata), "danger")
    return redirect(url_for("kombinler"))


@app.route("/kesfet")
@giris_gerekli
def kesfet():
    liste = sorgula(
        """
        SELECT outfit_id, user_id, username, outfit_name, note, shared_at,
               items, item_count
        FROM v_public_outfits
        ORDER BY shared_at DESC
        """
    )
    parcalar = kombin_parcalari("o.is_public = ?", (1,))
    return render_template("explore.html", kombinler=liste, parcalar=parcalar)


@app.route("/kombin/<int:kombin_id>/giy", methods=["POST"])
@giris_gerekli
def kombin_giy(kombin_id):
    if not kombin_benim_mi(kombin_id):
        flash("Böyle bir kombin bulunamadı.", "danger")
        return redirect(url_for("kombinler"))
    try:
        degistir("EXEC usp_wear_outfit @outfit_id = ?", (kombin_id,))
        flash("Kombin giyildi olarak kaydedildi. Parçalar kirli işaretlendi.", "success")
    except pyodbc.Error as hata:
        if "kirli" in str(hata):
            flash("Bu kombindeki bazı parçalar kirli. Önce yıkama işlemi yapın.", "danger")
        else:
            flash("Bir hata oluştu: " + str(hata), "danger")
    return redirect(url_for("kombinler"))


@app.route("/kombin/<int:kombin_id>/kopyala", methods=["POST"])
@giris_gerekli
def kombin_kopyala(kombin_id):
    if not kombin_benim_mi(kombin_id):
        flash("Böyle bir kombin bulunamadı.", "danger")
        return redirect(url_for("kombinler"))
    yeni_ad = request.form.get("yeni_ad", "").strip()
    if not yeni_ad:
        flash("Lütfen yeni kombin için bir isim yazın.", "danger")
        return redirect(url_for("kombinler"))
    sorgula(
        "EXEC usp_copy_outfit @outfit_id = ?, @new_name = ?",
        (kombin_id, yeni_ad),
    )
    flash(f"'{yeni_ad}' adlı kopya oluşturuldu.", "success")
    return redirect(url_for("kombinler"))


@app.route("/oner", methods=["GET", "POST"])
@giris_gerekli
def oner():
    mevsimler = sorgula("SELECT name FROM seasons ORDER BY season_id")
    etkinlikler = sorgula("SELECT name FROM occasions ORDER BY occasion_id")
    oneri = None
    secili_mevsim = secili_etkinlik = None

    if request.method == "POST":
        secili_mevsim = request.form["mevsim"]
        secili_etkinlik = request.form["etkinlik"]
        oneri = sorgula(
            "EXEC usp_suggest_matching_outfit @user_id = ?, @season = ?, @occasion = ?",
            (uid(), secili_mevsim, secili_etkinlik),
        )

    return render_template(
        "suggest.html",
        mevsimler=mevsimler,
        etkinlikler=etkinlikler,
        oneri=oneri,
        secili_mevsim=secili_mevsim,
        secili_etkinlik=secili_etkinlik,
    )


@app.route("/oner/kaydet", methods=["POST"])
@giris_gerekli
def oner_kaydet():
    idler = request.form.getlist("kiyafet")
    isim = request.form.get("isim", "").strip() or "Önerilen kombin"
    if not idler:
        flash("Kaydedilecek parça yok.", "danger")
        return redirect(url_for("oner"))

    try:
        kombin_kaydet(
            isim,
            "Renk uyumuna göre önerildi",
            idler,
            request.form.get("herkese_acik") == "1",
        )
    except pyodbc.Error as hata:
        flash("Kombin kaydedilemedi: " + str(hata), "danger")
        return redirect(url_for("oner"))

    flash(f"'{isim}' kombinlerine eklendi.", "success")
    return redirect(url_for("kombinler"))


if __name__ == "__main__":
    app.run(debug=False)