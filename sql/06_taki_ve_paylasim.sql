USE Dolabim;
GO

/* =====================================================================
   06 – Takı bölümü ve herkese açık kombinler (Keşfet)
   Mevcut verileri silmez, sadece yeni sütun, kural ve view ekler.
   01-05 çalıştırıldıktan sonra bir kez çalıştırılır.
   ===================================================================== */

/* ============ 1) YENİ SÜTUNLAR ============ */

-- Kategori yıkanabilir mi? Takı gibi parçalar giyilince kirli sayılmaz.
IF COL_LENGTH('categories', 'is_washable') IS NULL
    ALTER TABLE categories
    ADD is_washable BIT NOT NULL CONSTRAINT df_categories_is_washable DEFAULT 1;
GO

-- Kombin herkese açık mı? Varsayılan: gizli (sadece sahibi görür).
IF COL_LENGTH('outfits', 'is_public') IS NULL
    ALTER TABLE outfits
    ADD is_public BIT NOT NULL CONSTRAINT df_outfits_is_public DEFAULT 0,
        shared_at DATETIME NULL;
GO

/* ============ 2) TAKI KATEGORİSİ ============ */

IF NOT EXISTS (SELECT 1 FROM categories WHERE name = N'Takı')
    INSERT INTO categories (name, is_washable) VALUES (N'Takı', 0);
ELSE
    UPDATE categories SET is_washable = 0 WHERE name = N'Takı';
GO

/* ============ 3) TRIGGER GÜNCELLEMESİ ============ */
-- Kombin giyilince giyilme sayısı tüm parçalarda artar,
-- ama sadece yıkanabilir kategorideki parçalar kirli olur.
CREATE OR ALTER TRIGGER trg_wear_log_after_insert
ON wear_log
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE i
    SET i.wear_count = i.wear_count + x.cnt,
        i.is_clean   = CASE WHEN c.is_washable = 1 THEN 0 ELSE i.is_clean END
    FROM clothing_items i
    JOIN categories c ON c.category_id = i.category_id
    JOIN (
        SELECT oi.item_id, COUNT(*) AS cnt
        FROM inserted ins
        JOIN outfit_items oi ON oi.outfit_id = ins.outfit_id
        GROUP BY oi.item_id
    ) x ON x.item_id = i.item_id;
END;
GO

/* ============ 4) YENİ TRIGGER: Kombine sadece kendi parçan ============ */
-- Bir kullanıcı, başka bir kullanıcının parçasını kendi kombinine ekleyemez.
-- Kural uygulama kodunda da var, ama asıl güvence veri tabanında.
CREATE OR ALTER TRIGGER trg_outfit_items_same_owner
ON outfit_items
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted ins
        JOIN outfits o        ON o.outfit_id = ins.outfit_id
        JOIN clothing_items i ON i.item_id   = ins.item_id
        WHERE o.user_id <> i.user_id
    )
    BEGIN
        THROW 50002, N'Kombine yalnızca kendi dolabındaki parçaları ekleyebilirsin.', 1;
    END
END;
GO

/* ============ 5) PROCEDURE: Kombini paylaş / gizle ============ */
CREATE OR ALTER PROCEDURE usp_set_outfit_visibility
    @outfit_id INT,
    @user_id   INT,
    @is_public BIT
AS
BEGIN
    SET NOCOUNT ON;

    -- Sadece kombinin sahibi değiştirebilir
    UPDATE outfits
    SET is_public = @is_public,
        shared_at = CASE WHEN @is_public = 1 THEN GETDATE() ELSE NULL END
    WHERE outfit_id = @outfit_id AND user_id = @user_id;

    SELECT @@ROWCOUNT AS updated_count;
END;
GO

/* ============ 6) VIEW'LAR ============ */

-- Kombin özeti: görünürlük bilgisi eklendi
CREATE OR ALTER VIEW v_outfit_details AS
SELECT o.outfit_id, o.user_id, o.name AS outfit_name, o.is_public,
       STRING_AGG(i.name, N', ') AS items,
       COUNT(*) AS item_count,
       (SELECT COUNT(*) FROM wear_log w WHERE w.outfit_id = o.outfit_id) AS times_worn
FROM outfits o
JOIN outfit_items oi ON oi.outfit_id = o.outfit_id
JOIN clothing_items i ON i.item_id = oi.item_id
GROUP BY o.outfit_id, o.user_id, o.name, o.is_public;
GO

-- Keşfet: tüm kullanıcıların herkese açık kombinleri.
-- E-posta, fiyat gibi kişisel bilgiler bilerek dışarıda bırakıldı.
CREATE OR ALTER VIEW v_public_outfits AS
SELECT o.outfit_id, o.user_id, u.username, o.name AS outfit_name, o.note,
       o.shared_at,
       STRING_AGG(i.name, N', ') AS items,
       COUNT(*) AS item_count
FROM outfits o
JOIN users u          ON u.user_id   = o.user_id
JOIN outfit_items oi  ON oi.outfit_id = o.outfit_id
JOIN clothing_items i ON i.item_id   = oi.item_id
WHERE o.is_public = 1
GROUP BY o.outfit_id, o.user_id, u.username, o.name, o.note, o.shared_at;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'idx_outfits_public')
    CREATE INDEX idx_outfits_public ON outfits(is_public, shared_at);
GO
