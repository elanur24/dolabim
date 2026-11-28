import pyodbc

print("Yüklü sürücüler:", pyodbc.drivers())

conn = pyodbc.connect(
    "DRIVER={ODBC Driver 18 for SQL Server};"
    "SERVER=localhost\\SQLEXPRESS;"
    "DATABASE=Dolabim;"
    "Trusted_Connection=yes;"
    "TrustServerCertificate=yes;"
)

cursor = conn.cursor()
cursor.execute("SELECT COUNT(*) FROM clothing_items")
print("Dolaptaki parça sayısı:", cursor.fetchone()[0])

cursor.execute("SELECT TOP 3 name, price FROM clothing_items ORDER BY price DESC")
for satir in cursor.fetchall():
    print(satir.name, "-", satir.price, "TL")

conn.close()