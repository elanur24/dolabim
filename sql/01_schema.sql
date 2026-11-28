USE master;
GO
IF DB_ID('Dolabim') IS NOT NULL
BEGIN
  ALTER DATABASE Dolabim SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
  DROP DATABASE Dolabim;
END
GO

CREATE DATABASE Dolabim COLLATE Turkish_CI_AS;
GO
USE Dolabim;
GO

CREATE TABLE users (
  user_id       INT IDENTITY(1,1) PRIMARY KEY,
  username      NVARCHAR(50)  NOT NULL UNIQUE,
  email         NVARCHAR(100) NOT NULL UNIQUE,
  password_hash NVARCHAR(255) NOT NULL,
  created_at    DATETIME NOT NULL DEFAULT GETDATE()
);

CREATE TABLE categories (
  category_id INT IDENTITY(1,1) PRIMARY KEY,
  name        NVARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE brands (
  brand_id INT IDENTITY(1,1) PRIMARY KEY,
  name     NVARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE colors (
  color_id INT IDENTITY(1,1) PRIMARY KEY,
  name     NVARCHAR(30) NOT NULL UNIQUE,
  hex_code CHAR(7)
);

CREATE TABLE seasons (
  season_id INT IDENTITY(1,1) PRIMARY KEY,
  name      NVARCHAR(20) NOT NULL UNIQUE
);

CREATE TABLE occasions (
  occasion_id INT IDENTITY(1,1) PRIMARY KEY,
  name        NVARCHAR(30) NOT NULL UNIQUE
);

CREATE TABLE clothing_items (
  item_id       INT IDENTITY(1,1) PRIMARY KEY,
  user_id       INT NOT NULL,
  category_id   INT NOT NULL,
  brand_id      INT NULL,
  color_id      INT NOT NULL,
  name          NVARCHAR(100) NOT NULL,
  price         DECIMAL(10,2) CHECK (price >= 0),
  purchase_date DATE,
  size          NVARCHAR(10),
  material      NVARCHAR(50),
  image_url     NVARCHAR(255),
  is_clean      BIT NOT NULL DEFAULT 1,
  wear_count    INT NOT NULL DEFAULT 0 CHECK (wear_count >= 0),
  created_at    DATETIME NOT NULL DEFAULT GETDATE(),
  FOREIGN KEY (user_id)     REFERENCES users(user_id)           ON DELETE CASCADE,
  FOREIGN KEY (category_id) REFERENCES categories(category_id),
  FOREIGN KEY (brand_id)    REFERENCES brands(brand_id)         ON DELETE SET NULL,
  FOREIGN KEY (color_id)    REFERENCES colors(color_id)
);

CREATE TABLE item_seasons (
  item_id   INT NOT NULL,
  season_id INT NOT NULL,
  PRIMARY KEY (item_id, season_id),
  FOREIGN KEY (item_id)   REFERENCES clothing_items(item_id) ON DELETE CASCADE,
  FOREIGN KEY (season_id) REFERENCES seasons(season_id)
);

CREATE TABLE item_occasions (
  item_id     INT NOT NULL,
  occasion_id INT NOT NULL,
  PRIMARY KEY (item_id, occasion_id),
  FOREIGN KEY (item_id)     REFERENCES clothing_items(item_id) ON DELETE CASCADE,
  FOREIGN KEY (occasion_id) REFERENCES occasions(occasion_id)
);

CREATE TABLE outfits (
  outfit_id  INT IDENTITY(1,1) PRIMARY KEY,
  user_id    INT NOT NULL,
  name       NVARCHAR(100) NOT NULL,
  note       NVARCHAR(255),
  created_at DATETIME NOT NULL DEFAULT GETDATE(),
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TABLE outfit_items (
  outfit_id INT NOT NULL,
  item_id   INT NOT NULL,
  PRIMARY KEY (outfit_id, item_id),
  FOREIGN KEY (outfit_id) REFERENCES outfits(outfit_id) ON DELETE CASCADE,
  FOREIGN KEY (item_id)   REFERENCES clothing_items(item_id)
);

CREATE TABLE wear_log (
  log_id    INT IDENTITY(1,1) PRIMARY KEY,
  outfit_id INT NOT NULL,
  worn_date DATE NOT NULL,
  FOREIGN KEY (outfit_id) REFERENCES outfits(outfit_id) ON DELETE CASCADE
);

CREATE INDEX idx_items_user   ON clothing_items(user_id);
CREATE INDEX idx_wearlog_date ON wear_log(worn_date);
GO