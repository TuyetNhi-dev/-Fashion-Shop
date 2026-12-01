/* =====================================================================
   Kịch bản 5.3 - PHANTOM READ (bóng ma) - QUẢN LÝ B chốt doanh thu hôm nay
   CHẠY FILE NÀY TRƯỚC, trong vòng 1-2 giây chạy 3_Phantom_A.sql.
   B đếm hóa đơn hôm nay hai lần trong cùng một transaction, cách nhau 5 giây;
   giữa hai lần, thu ngân A lập thêm 1 hóa đơn (1 × MaBT 5, 219.000đ).
   @Cach:
     1  REPEATABLE READ: chỉ khóa các dòng đã đọc, không khóa khoảng -> dòng ma chen vào
     2  SERIALIZABLE: khóa khoảng (key-range); INSERT của A phải chờ B COMMIT
        (chưa có index NgayLap thì khóa khoảng trên cả khóa chính, tức gần như cả bảng)
     3  SNAPSHOT: đọc ảnh chụp lúc bắt đầu; hai lần đọc giống nhau và A không bị chặn
   Mỗi lần chạy, A tạo thêm 1 hóa đơn hôm nay; 9_DonDep.sql xóa các hóa đơn này.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

DECLARE @Cach TINYINT = 1;   -- 1 | 2 | 3

DECLARE @KB VARCHAR(30) = '3_Phantom', @Msg NVARCHAR(400), @Cho INT = 0,
        @SoHD INT, @Tong DECIMAL(14,0),
        @HomNay DATETIME2(0) = CAST(CAST(SYSDATETIME() AS DATE) AS DATETIME2(0));   -- cùng kiểu với NgayLap (mục 6)
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());
DELETE ##TC_NhatKy WHERE KichBan = @KB;

IF @Cach = 1      SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
ELSE IF @Cach = 2 SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
ELSE              SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
INSERT @Log (SuKien, GiaTri) VALUES ('CACH', @Cach);

BEGIN TRY
    BEGIN TRANSACTION;
        SELECT @SoHD = COUNT(*), @Tong = ISNULL(SUM(ThanhTien), 0)
        FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' AND NgayLap >= @HomNay;
        SET @Msg = CONCAT(N'B: ', CASE @Cach WHEN 1 THEN N'REPEATABLE READ' WHEN 2 THEN N'SERIALIZABLE' ELSE N'SNAPSHOT' END,
                          N', lần 1 đếm: ', @SoHD, N' HĐ, ', FORMAT(@Tong, 'N0', 'vi-VN'), N'đ');
        INSERT @Log (SuKien, Vong, GiaTri, MoTa) VALUES ('DEM', 1, @SoHD, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

        WAITFOR DELAY '00:00:05';   -- quản lý đang đối chiếu; A lập hóa đơn lúc này

        SELECT @SoHD = COUNT(*), @Tong = ISNULL(SUM(ThanhTien), 0)
        FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' AND NgayLap >= @HomNay;
        SET @Msg = CONCAT(N'B: lần 2 đếm: ', @SoHD, N' HĐ, ', FORMAT(@Tong, 'N0', 'vi-VN'), N'đ');
        INSERT @Log (SuKien, Vong, GiaTri, MoTa) VALUES ('DEM', 2, @SoHD, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @Msg = CONCAT(N'B: lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('LOI', ERROR_NUMBER(), @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
END CATCH;

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;   -- trả cửa sổ về mặc định

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'B', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'B', 'XONG');

/* ---------- Chờ A xong rồi tổng kết ---------- */
WHILE NOT EXISTS (SELECT 1 FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'A' AND SuKien = 'XONG') AND @Cho < 20
BEGIN
    WAITFOR DELAY '00:00:01';
    SET @Cho += 1;
END
IF @Cho >= 20
BEGIN
    RAISERROR(N'Không thấy phiên A: chạy 3_Phantom_A.sql trong vòng 1-2 giây sau B.', 16, 1);
    RETURN;
END

SELECT DATEDIFF(MILLISECOND, MIN(LuuLuc) OVER (), LuuLuc) AS [t (ms)], Phien AS [Phiên], MoTa AS [Sự kiện]
FROM ##TC_NhatKy WHERE KichBan = @KB AND MoTa IS NOT NULL
ORDER BY LuuLuc, STT;

DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(100), ThucTe NVARCHAR(400), Dat BIT);
DECLARE @Dem1 INT, @Dem2 INT, @ACho INT, @ABan INT;
SELECT @Dem1 = MAX(IIF(Phien = 'B' AND SuKien = 'DEM' AND Vong = 1, GiaTri, NULL)),
       @Dem2 = MAX(IIF(Phien = 'B' AND SuKien = 'DEM' AND Vong = 2, GiaTri, NULL)),
       @ACho = MAX(IIF(Phien = 'A' AND SuKien = 'CHO', GiaTri, NULL)),
       @ABan = MAX(IIF(Phien = 'A' AND SuKien = 'BAN', GiaTri, NULL))
FROM ##TC_NhatKy WHERE KichBan = @KB;

INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
    (N'A lập được hóa đơn',
     N'Có', IIF(@ABan IS NOT NULL, CONCAT(N'HĐ ', @ABan), N'Không'), IIF(@ABan IS NOT NULL, 1, 0)),
    (N'Hai lần đếm của B',
     IIF(@Cach = 1, N'Khác nhau (lần 2 có thêm 1 HĐ ma)', N'Giống nhau (nhất quán)'),
     CONCAT(@Dem1, N' và ', @Dem2),
     IIF((@Cach = 1 AND @Dem2 = @Dem1 + 1) OR (@Cach <> 1 AND @Dem2 = @Dem1), 1, 0)),
    (N'A phải chờ B COMMIT',
     IIF(@Cach = 2, N'>= 1000 ms', N'< 1000 ms (không bị chặn)'),
     CONCAT(@ACho, N' ms'),
     IIF((@Cach = 2 AND @ACho >= 1000) OR (@Cach <> 2 AND @ACho < 1000), 1, 0));

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;
GO
