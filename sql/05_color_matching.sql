USE Dolabim;
GO

-- Hangi renkler birbiriyle uyumlu
CREATE TABLE color_matches (
  color_a INT NOT NULL,
  color_b INT NOT NULL,
  PRIMARY KEY (color_a, color_b),
  FOREIGN KEY (color_a) REFERENCES colors(color_id),
  FOREIGN KEY (color_b) REFERENCES colors(color_id)
);
GO

-- Nötr renkler her renkle uyumlu
INSERT INTO color_matches (color_a, color_b)
SELECT n.color_id, c.color_id
FROM colors n
CROSS JOIN colors c
WHERE n.name IN (N'Beyaz', N'Siyah', N'Gri', N'Bej')
  AND n.color_id <> c.color_id;

-- Diğer uyumlu çiftler
INSERT INTO color_matches (color_a, color_b)
SELECT a.color_id, b.color_id
FROM (VALUES
  (N'Mavi',     N'Kahverengi'),
  (N'Lacivert', N'Pembe'),
  (N'Lacivert', N'Kırmızı'),
  (N'Lacivert', N'Kahverengi'),
  (N'Yeşil',    N'Kahverengi'),
  (N'Yeşil',    N'Lacivert')
) p(x, y)
JOIN colors a ON a.name = p.x
JOIN colors b ON b.name = p.y
WHERE NOT EXISTS (
  SELECT 1 FROM color_matches m
  WHERE (m.color_a = a.color_id AND m.color_b = b.color_id)
     OR (m.color_a = b.color_id AND m.color_b = a.color_id)
);
GO

-- Çiftleri iki yönlü gösteren view (aynı renk de kendisiyle uyumlu sayılır)
CREATE VIEW v_color_pairs AS
SELECT color_a AS color1, color_b AS color2 FROM color_matches
UNION
SELECT color_b, color_a FROM color_matches
UNION
SELECT color_id, color_id FROM colors;
GO

-- Renk uyumlu kombin önerisi: üst, alt, ayakkabı ve (yaz değilse) dış giyim
CREATE PROCEDURE usp_suggest_matching_outfit
    @user_id  INT,
    @season   NVARCHAR(20),
    @occasion NVARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @top INT, @top_color INT,
            @bottom INT, @bottom_color INT,
            @shoe INT, @outer INT;

    -- Temiz, mevsime ve etkinliğe uygun parçalar
    DECLARE @candidates TABLE (item_id INT, category NVARCHAR(50), color_id INT);

    INSERT INTO @candidates (item_id, category, color_id)
    SELECT i.item_id, c.name, i.color_id
    FROM clothing_items i
    JOIN categories c ON c.category_id = i.category_id
    WHERE i.user_id = @user_id
      AND i.is_clean = 1
      AND EXISTS (
          SELECT 1 FROM item_seasons s
          JOIN seasons se ON se.season_id = s.season_id
          WHERE s.item_id = i.item_id AND se.name = @season)
      AND EXISTS (
          SELECT 1 FROM item_occasions o
          JOIN occasions oc ON oc.occasion_id = o.occasion_id
          WHERE o.item_id = i.item_id AND oc.name = @occasion);

    -- 1) Rastgele bir üst giyim
    SELECT TOP 1 @top = item_id, @top_color = color_id
    FROM @candidates
    WHERE category = N'Üst Giyim'
    ORDER BY NEWID();

    -- 2) Üst parçayla renk uyumlu bir alt giyim
    SELECT TOP 1 @bottom = c.item_id, @bottom_color = c.color_id
    FROM @candidates c
    WHERE c.category = N'Alt Giyim'
      AND (@top IS NULL OR EXISTS (
            SELECT 1 FROM v_color_pairs p
            WHERE p.color1 = @top_color AND p.color2 = c.color_id))
    ORDER BY NEWID();

    -- 3) Alt parçayla uyumlu ayakkabı
    SELECT TOP 1 @shoe = c.item_id
    FROM @candidates c
    WHERE c.category = N'Ayakkabı'
      AND (@bottom_color IS NULL OR EXISTS (
            SELECT 1 FROM v_color_pairs p
            WHERE p.color1 = @bottom_color AND p.color2 = c.color_id))
    ORDER BY NEWID();

    -- 4) Yaz dışındaki mevsimlerde, üst ve altla uyumlu dış giyim
    IF @season <> N'Yaz'
    BEGIN
        SELECT TOP 1 @outer = c.item_id
        FROM @candidates c
        WHERE c.category = N'Dış Giyim'
          AND (@top_color IS NULL OR EXISTS (
                SELECT 1 FROM v_color_pairs p
                WHERE p.color1 = @top_color AND p.color2 = c.color_id))
          AND (@bottom_color IS NULL OR EXISTS (
                SELECT 1 FROM v_color_pairs p
                WHERE p.color1 = @bottom_color AND p.color2 = c.color_id))
        ORDER BY NEWID();
    END

    SELECT i.item_id, i.name, c.name AS category, co.name AS color,
           co.hex_code, i.image_url
    FROM clothing_items i
    JOIN categories c ON c.category_id = i.category_id
    JOIN colors co    ON co.color_id   = i.color_id
    WHERE i.item_id IN (@top, @bottom, @shoe, @outer)
    ORDER BY i.category_id;
END;
GO