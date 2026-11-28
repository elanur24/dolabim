USE Dolabim;
GO

INSERT INTO users (username, email, password_hash) VALUES
(N'ela', N'ela@example.com', N'ornek_hash_123');

INSERT INTO categories (name) VALUES
(N'Üst Giyim'), (N'Alt Giyim'), (N'Ayakkabı'), (N'Dış Giyim'), (N'Aksesuar');

INSERT INTO brands (name) VALUES
(N'Zara'), (N'Mango'), (N'H&M'), (N'LC Waikiki'),
(N'Nike'), (N'Adidas'), (N'Koton'), (N'DeFacto');

INSERT INTO colors (name, hex_code) VALUES
(N'Beyaz', '#FFFFFF'), (N'Siyah', '#000000'), (N'Mavi', '#1E6FD9'),
(N'Lacivert', '#1B2A49'), (N'Kırmızı', '#D62828'), (N'Yeşil', '#2E8B57'),
(N'Bej', '#D8C3A5'), (N'Gri', '#808080'), (N'Pembe', '#F4A6C1'),
(N'Kahverengi', '#6F4E37');

INSERT INTO seasons (name) VALUES (N'İlkbahar'), (N'Yaz'), (N'Sonbahar'), (N'Kış');
INSERT INTO occasions (name) VALUES (N'Günlük'), (N'Okul'), (N'İş'), (N'Spor'), (N'Davet');

INSERT INTO clothing_items (user_id, category_id, brand_id, color_id, name, price, purchase_date, size, material) VALUES
(1,1,1,1,  N'Beyaz oversize gömlek',  799, '2026-03-10', 'M', N'Pamuk'),
(1,1,3,2,  N'Siyah basic tişört',     199, '2026-02-14', 'S', N'Pamuk'),
(1,1,2,3,  N'Mavi çizgili gömlek',    649, '2026-04-02', 'M', N'Pamuk'),
(1,1,5,8,  N'Gri sweatshirt',         899, '2026-09-20', 'M', N'Polyester'),
(1,1,7,9,  N'Pembe crop tişört',      249, '2026-05-18', 'S', N'Pamuk'),
(1,1,1,7,  N'Bej triko kazak',       1099, '2026-10-05', 'M', N'Yün'),
(1,2,2,3,  N'Mavi mom jean',          899, '2026-01-25', '38', N'Denim'),
(1,2,1,2,  N'Siyah kumaş pantolon',  1099, '2026-08-12', '38', N'Viskon'),
(1,2,6,8,  N'Gri eşofman altı',       799, '2026-09-01', 'M', N'Pamuk'),
(1,2,4,7,  N'Bej etek',               399, '2026-04-20', 'S', N'Keten'),
(1,4,1,2,  N'Siyah deri ceket',      2499, '2025-10-30', 'M', N'Suni deri'),
(1,4,2,4,  N'Lacivert trençkot',     2999, '2025-11-15', 'M', N'Gabardin'),
(1,4,3,7,  N'Bej kaban',             1999, '2025-12-01', 'M', N'Yün'),
(1,3,5,1,  N'Beyaz spor ayakkabı',   2799, '2026-06-08', '38', N'Deri'),
(1,3,1,2,  N'Siyah bot',             2199, '2025-11-20', '38', N'Deri'),
(1,3,2,10, N'Kahverengi loafer',     1899, '2026-03-22', '38', N'Deri'),
(1,5,4,5,  N'Kırmızı eşarp',          249, '2025-12-20', NULL, N'Yün'),
(1,5,2,2,  N'Siyah çanta',            899, '2026-02-02', NULL, N'Suni deri');

INSERT INTO item_seasons (item_id, season_id) VALUES
(1,1),(1,2),(2,1),(2,2),(2,3),(3,1),(3,3),(4,3),(4,4),(5,2),
(6,3),(6,4),(7,1),(7,2),(7,3),(7,4),(8,1),(8,3),(8,4),
(9,1),(9,3),(9,4),(10,1),(10,2),(11,1),(11,3),(12,1),(12,3),(13,4),
(14,1),(14,2),(14,3),(15,3),(15,4),(16,1),(16,3),(17,3),(17,4),
(18,1),(18,2),(18,3),(18,4);

INSERT INTO item_occasions (item_id, occasion_id) VALUES
(1,1),(1,2),(1,3),(2,1),(2,2),(3,2),(3,3),(4,1),(4,2),(5,1),
(6,1),(6,2),(6,3),(7,1),(7,2),(8,3),(8,5),(9,1),(9,4),
(10,1),(10,5),(11,1),(11,5),(12,3),(13,1),(13,2),
(14,1),(14,2),(14,4),(15,1),(15,5),(16,3),(16,5),(17,1),
(18,1),(18,2),(18,3),(18,5);

INSERT INTO outfits (user_id, name, note) VALUES
(1, N'Okul kombini',        N'Rahat ve sıcak'),
(1, N'İş kombini',          N'Sunum günleri için'),
(1, N'Hafta sonu',          N'Gezmelik'),
(1, N'Spor günü',           N'Salon ve yürüyüş'),
(1, N'Davet kombini',       N'Akşam yemeği'),
(1, N'Sonbahar yürüyüşü',   N'Kat kat giyim');

INSERT INTO outfit_items (outfit_id, item_id) VALUES
(1,4),(1,7),(1,14),
(2,1),(2,8),(2,16),(2,18),
(3,2),(3,7),(3,14),(3,11),
(4,4),(4,9),(4,14),
(5,6),(5,10),(5,15),(5,18),
(6,6),(6,7),(6,12),(6,15);

INSERT INTO wear_log (outfit_id, worn_date) VALUES
(1,'2026-11-02'),(2,'2026-11-03'),(1,'2026-11-05'),(3,'2026-11-07'),
(4,'2026-11-09'),(2,'2026-11-10'),(1,'2026-11-12'),(6,'2026-11-14'),
(3,'2026-11-16'),(2,'2026-11-18'),(1,'2026-11-19'),(5,'2026-11-21'),
(6,'2026-11-23'),(4,'2026-11-24'),(3,'2026-11-25');

UPDATE i
SET i.wear_count = x.cnt
FROM clothing_items i
JOIN (
  SELECT oi.item_id, COUNT(*) AS cnt
  FROM wear_log w
  JOIN outfit_items oi ON oi.outfit_id = w.outfit_id
  GROUP BY oi.item_id
) x ON x.item_id = i.item_id;
GO