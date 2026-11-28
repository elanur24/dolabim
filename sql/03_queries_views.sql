USE Dolabim;
GO

/* ============ BÖLÜM 1: SORGULAR ============ */

-- 1) Kategoriye göre parça sayısı (JOIN + GROUP BY)
SELECT c.name AS category, COUNT(*) AS item_count
FROM clothing_items i
JOIN categories c ON c.category_id = i.category_id
GROUP BY c.name
ORDER BY item_count DESC;

-- 2) Toplam harcaması 2000 TL'yi geçen markalar (GROUP BY + HAVING)
SELECT b.name AS brand, COUNT(*) AS item_count, SUM(i.price) AS total_spent
FROM clothing_items i
JOIN brands b ON b.brand_id = i.brand_id
GROUP BY b.name
HAVING SUM(i.price) > 2000
ORDER BY total_spent DESC;

-- 3) En çok giyilen renkler
SELECT co.name AS color, SUM(i.wear_count) AS total_wears
FROM clothing_items i
JOIN colors co ON co.color_id = i.color_id
GROUP BY co.name
ORDER BY total_wears DESC;

-- 4) Son 30 gündür hiç giyilmemiş parçalar (alt sorgu)
SELECT i.name, i.price
FROM clothing_items i
WHERE i.item_id NOT IN (
    SELECT oi.item_id
    FROM outfit_items oi
    JOIN wear_log w ON w.outfit_id = oi.outfit_id
    WHERE w.worn_date >= DATEADD(DAY, -30, CAST(GETDATE() AS DATE))
);

-- 5) Her kategoride giyilme sayısına göre sıralama (window function)
SELECT c.name AS category,
       i.name AS item,
       i.wear_count,
       RANK() OVER (PARTITION BY c.name ORDER BY i.wear_count DESC) AS rank_in_category
FROM clothing_items i
JOIN categories c ON c.category_id = i.category_id
ORDER BY c.name, rank_in_category;

-- 6) Her kombinin içindeki parçalar (çok tablolu JOIN + STRING_AGG)
SELECT o.name AS outfit, STRING_AGG(i.name, N', ') AS items
FROM outfits o
JOIN outfit_items oi ON oi.outfit_id = o.outfit_id
JOIN clothing_items i ON i.item_id = oi.item_id
GROUP BY o.name;

-- 7) Sonbahar mevsimine uygun, temiz ve "Okul" etkinliğine uygun parçalar
SELECT DISTINCT i.name
FROM clothing_items i
JOIN item_seasons s   ON s.item_id = i.item_id
JOIN seasons se       ON se.season_id = s.season_id
JOIN item_occasions o ON o.item_id = i.item_id
JOIN occasions oc     ON oc.occasion_id = o.occasion_id
WHERE se.name = N'Sonbahar'
  AND oc.name = N'Okul'
  AND i.is_clean = 1;
GO

/* ============ BÖLÜM 2: VIEW'LAR ============ */

-- View 1: En az giyilenler ve son giyilme tarihi
CREATE VIEW v_least_worn_items AS
SELECT i.item_id, i.user_id, i.name AS item_name, c.name AS category,
       i.wear_count, MAX(w.worn_date) AS last_worn
FROM clothing_items i
JOIN categories c ON c.category_id = i.category_id
LEFT JOIN outfit_items oi ON oi.item_id = i.item_id
LEFT JOIN wear_log w ON w.outfit_id = oi.outfit_id
GROUP BY i.item_id, i.user_id, i.name, c.name, i.wear_count;
GO

-- View 2: Giyim başına maliyet
CREATE VIEW v_cost_per_wear AS
SELECT i.item_id, i.user_id, i.name AS item_name, i.price, i.wear_count,
       CASE WHEN i.wear_count = 0 THEN NULL
            ELSE CAST(i.price / i.wear_count AS DECIMAL(10,2))
       END AS cost_per_wear
FROM clothing_items i;
GO

-- View 3: Kombin özeti
CREATE VIEW v_outfit_details AS
SELECT o.outfit_id, o.user_id, o.name AS outfit_name,
       STRING_AGG(i.name, N', ') AS items,
       COUNT(*) AS item_count,
       (SELECT COUNT(*) FROM wear_log w WHERE w.outfit_id = o.outfit_id) AS times_worn
FROM outfits o
JOIN outfit_items oi ON oi.outfit_id = o.outfit_id
JOIN clothing_items i ON i.item_id = oi.item_id
GROUP BY o.outfit_id, o.user_id, o.name;
GO