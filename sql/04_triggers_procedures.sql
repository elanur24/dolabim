USE Dolabim;
GO

/* ============ TRIGGER ============ */
-- Bir kombin giyildi olarak kaydedilince, içindeki parçaların
-- giyilme sayısı artar ve parçalar kirli olarak işaretlenir.
CREATE TRIGGER trg_wear_log_after_insert
ON wear_log
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE i
    SET i.wear_count = i.wear_count + x.cnt,
        i.is_clean   = 0
    FROM clothing_items i
    JOIN (
        SELECT oi.item_id, COUNT(*) AS cnt
        FROM inserted ins
        JOIN outfit_items oi ON oi.outfit_id = ins.outfit_id
        GROUP BY oi.item_id
    ) x ON x.item_id = i.item_id;
END;
GO

/* ============ PROCEDURE 1: Kombini giy ============ */
CREATE PROCEDURE usp_wear_outfit
    @outfit_id INT,
    @worn_date DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @worn_date IS NULL
        SET @worn_date = CAST(GETDATE() AS DATE);

    -- Kirli parça varsa kombin giyilemez
    IF EXISTS (
        SELECT 1
        FROM outfit_items oi
        JOIN clothing_items i ON i.item_id = oi.item_id
        WHERE oi.outfit_id = @outfit_id AND i.is_clean = 0
    )
    BEGIN
        THROW 50001, N'Bu kombindeki bazı parçalar kirli. Önce yıkama işlemi yapın.', 1;
    END

    INSERT INTO wear_log (outfit_id, worn_date)
    VALUES (@outfit_id, @worn_date);
    -- wear_count ve is_clean güncellemesini trigger yapar
END;
GO

/* ============ PROCEDURE 2: Yıkama ============ */
CREATE PROCEDURE usp_wash_items
    @user_id INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE clothing_items
    SET is_clean = 1
    WHERE user_id = @user_id AND is_clean = 0;

    SELECT @@ROWCOUNT AS washed_item_count;
END;
GO

/* ============ PROCEDURE 3: Beni Giydir (kombin önerisi) ============ */
CREATE PROCEDURE usp_suggest_outfit
    @user_id  INT,
    @season   NVARCHAR(20),
    @occasion NVARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;

    WITH candidates AS (
        SELECT i.item_id,
               i.name,
               c.name  AS category,
               co.name AS color,
               ROW_NUMBER() OVER (PARTITION BY i.category_id ORDER BY NEWID()) AS rn
        FROM clothing_items i
        JOIN categories c ON c.category_id = i.category_id
        JOIN colors co    ON co.color_id   = i.color_id
        WHERE i.user_id = @user_id
          AND i.is_clean = 1
          AND EXISTS (
              SELECT 1
              FROM item_seasons s
              JOIN seasons se ON se.season_id = s.season_id
              WHERE s.item_id = i.item_id AND se.name = @season)
          AND EXISTS (
              SELECT 1
              FROM item_occasions o
              JOIN occasions oc ON oc.occasion_id = o.occasion_id
              WHERE o.item_id = i.item_id AND oc.name = @occasion)
    )
    SELECT item_id, name, category, color
    FROM candidates
    WHERE rn = 1;
END;
GO

/* ============ PROCEDURE 4: Kombini kopyala (transaction) ============ */
CREATE PROCEDURE usp_copy_outfit
    @outfit_id INT,
    @new_name  NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @new_id INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO outfits (user_id, name, note)
        SELECT user_id, @new_name, note
        FROM outfits
        WHERE outfit_id = @outfit_id;

        SET @new_id = SCOPE_IDENTITY();

        INSERT INTO outfit_items (outfit_id, item_id)
        SELECT @new_id, item_id
        FROM outfit_items
        WHERE outfit_id = @outfit_id;

        COMMIT TRANSACTION;

        SELECT @new_id AS new_outfit_id;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO
