/* =====================================================================
   Kịch bản 5.4 - CHẠY ĐỒNG THỜI THẬT SỰ 15 LẦN - KHÁCH A (MaKH 4), PHIÊN ĐIỀU PHỐI
   Chạy file này trước, trong vòng 10 giây chạy 4_GioHang_15Lan_B.sql.
   Không có WAITFOR giữ khóa: hai phiên hẹn giờ và cùng gọi sp_ThanhToanGioHang
   tại một mốc thời gian chung (mốc vòng i = mốc 0 + 3 giây × (i - 1)).
   Trước mỗi mốc 1,5 giây, A dựng lại tình huống: tồn MaBT 40 = 1, giỏ của
   KH4 và KH6 đều có 1 túi. Phiên nào lấy được khóa trước thì thắng.
   Mong đợi: vòng nào cũng đúng 1 người thành công, 1 người nhận 50012,
   tồn sau mỗi vòng = 0, không lần nào bán ra 2 cái.
   Mỗi vòng tạo 1 hóa đơn và 1 giỏ mới: chạy 9_DonDep.sql sau khi xong.
   Thanh toán bằng TIENMAT (nhận hàng trả tiền) để không cần mã giao dịch riêng.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '4_15Lan', @SoVong INT = 15, @i INT = 1, @Msg NVARCHAR(400),
        @Moc0 DATETIME2(3), @Moc DATETIME2(3), @ms INT, @Delay VARCHAR(12), @MaHD INT, @Cho INT = 0;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());
DELETE ##TC_NhatKy WHERE KichBan = @KB;

-- Mốc 0 cho B đọc: 10 giây nữa
SET @Moc0 = DATEADD(SECOND, 10, SYSDATETIME());
INSERT ##TC_NhatKy (KichBan, Phien, SuKien, MoTa) VALUES (@KB, 'A', 'MOC', CONVERT(VARCHAR(23), @Moc0, 121));
SET @Msg = CONCAT(N'A: vòng 1 bắt đầu lúc ', CONVERT(VARCHAR(23), @Moc0, 121), N'. Chạy 4_GioHang_15Lan_B.sql ngay.');
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

WHILE @i <= @SoVong
BEGIN
    SET @Moc = DATEADD(SECOND, 3 * (@i - 1), @Moc0);

    /* ---- Dựng lại tình huống trước mốc 1,5 giây ---- */
    SET @ms = DATEDIFF(MILLISECOND, SYSDATETIME(), DATEADD(MILLISECOND, -1500, @Moc));
    IF @ms > 0
    BEGIN
        SET @Delay = CAST(DATEADD(MILLISECOND, @ms, CAST('00:00:00' AS TIME(3))) AS VARCHAR(12));
        WAITFOR DELAY @Delay;
    END

    IF @i > 1   -- tồn sau vòng trước, đọc trước khi dựng lại
        INSERT @Log (SuKien, Vong, GiaTri) SELECT 'TON', @i - 1, SoLuongTon FROM dbo.BienThe WHERE MaBT = 40;

    UPDATE dbo.BienThe SET SoLuongTon = 1 WHERE MaBT = 40;
    EXEC dbo.sp_ThemVaoGioHang @MaKH = 4, @MaBT = 40, @SoLuong = 1;   -- giỏ đã đặt hàng ở vòng trước thì tạo giỏ mới
    EXEC dbo.sp_ThemVaoGioHang @MaKH = 6, @MaBT = 40, @SoLuong = 1;

    /* ---- Chờ tới mốc rồi thanh toán ---- */
    SET @ms = DATEDIFF(MILLISECOND, SYSDATETIME(), @Moc);
    IF @ms > 0
    BEGIN
        SET @Delay = CAST(DATEADD(MILLISECOND, @ms, CAST('00:00:00' AS TIME(3))) AS VARCHAR(12));
        WAITFOR DELAY @Delay;
    END

    BEGIN TRY
        SET @MaHD = NULL;
        EXEC dbo.sp_ThanhToanGioHang @MaKH = 4, @PhuongThuc = 'TIENMAT', @MaHD = @MaHD OUTPUT;
        INSERT @Log (SuKien, Vong, GiaTri, MoTa) VALUES ('OK', @i, @MaHD, CONCAT(N'HĐ ', @MaHD));
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT @Log (SuKien, Vong, GiaTri, MoTa) VALUES ('LOI', @i, ERROR_NUMBER(), ERROR_MESSAGE());
    END CATCH;

    SET @Msg = CONCAT(N'A: vòng ', @i, N' xong');
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
    SET @i += 1;
END

WAITFOR DELAY '00:00:01';   -- để B xong vòng cuối
INSERT @Log (SuKien, Vong, GiaTri) SELECT 'TON', @SoVong, SoLuongTon FROM dbo.BienThe WHERE MaBT = 40;

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'A', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'A', 'XONG');

/* ---------- Chờ B xong rồi tổng kết ---------- */
WHILE NOT EXISTS (SELECT 1 FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'B' AND SuKien = 'XONG') AND @Cho < 20
BEGIN
    WAITFOR DELAY '00:00:01';
    SET @Cho += 1;
END
IF @Cho >= 20
BEGIN
    RAISERROR(N'Không thấy phiên B: chạy 4_GioHang_15Lan_B.sql trong vòng 10 giây sau A.', 16, 1);
    RETURN;
END

-- Từng vòng
SELECT v.Vong AS [Vòng],
       ISNULL(a.MoTa, N'(không có)') AS [Khách A (KH4)],
       ISNULL(b.MoTa, N'(không có)') AS [Khách B (KH6)],
       CASE WHEN a.SuKien = 'OK' AND b.SuKien = 'OK' THEN N'CẢ HAI (bán vượt!)'
            WHEN a.SuKien = 'OK' THEN N'A'
            WHEN b.SuKien = 'OK' THEN N'B'
            ELSE N'Không ai' END AS [Người thắng],
       t.GiaTri AS [Tồn sau vòng]
FROM (SELECT DISTINCT Vong FROM ##TC_NhatKy WHERE KichBan = @KB AND Vong IS NOT NULL) AS v
LEFT JOIN ##TC_NhatKy AS a ON a.KichBan = @KB AND a.Phien = 'A' AND a.Vong = v.Vong AND a.SuKien IN ('OK', 'LOI')
LEFT JOIN ##TC_NhatKy AS b ON b.KichBan = @KB AND b.Phien = 'B' AND b.Vong = v.Vong AND b.SuKien IN ('OK', 'LOI')
LEFT JOIN ##TC_NhatKy AS t ON t.KichBan = @KB AND t.Phien = 'A' AND t.Vong = v.Vong AND t.SuKien = 'TON'
ORDER BY v.Vong;

-- Tổng kết
DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(100), ThucTe NVARCHAR(400), Dat BIT);
DECLARE @VongDung1 INT, @VongBan2 INT, @LoiKhac INT, @TonKhac0 INT, @AThang INT, @BThang INT;

SELECT @VongDung1 = SUM(IIF(SoOK = 1 AND SoLoi12 = 1, 1, 0)),
       @VongBan2  = SUM(IIF(SoOK > 1, 1, 0))
FROM (SELECT Vong, SUM(IIF(SuKien = 'OK', 1, 0)) AS SoOK, SUM(IIF(SuKien = 'LOI' AND GiaTri = 50012, 1, 0)) AS SoLoi12
      FROM ##TC_NhatKy WHERE KichBan = @KB AND SuKien IN ('OK', 'LOI') GROUP BY Vong) AS x;
SELECT @LoiKhac  = COUNT(*) FROM ##TC_NhatKy WHERE KichBan = @KB AND SuKien = 'LOI' AND GiaTri <> 50012;
SELECT @TonKhac0 = COUNT(*) FROM ##TC_NhatKy WHERE KichBan = @KB AND SuKien = 'TON' AND GiaTri <> 0;
SELECT @AThang   = COUNT(*) FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'A' AND SuKien = 'OK';
SELECT @BThang   = COUNT(*) FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'B' AND SuKien = 'OK';

INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
    (N'Số vòng đúng 1 người thành công, 1 người nhận 50012', CAST(@SoVong AS NVARCHAR(20)),
     CAST(ISNULL(@VongDung1, 0) AS NVARCHAR(20)), IIF(@VongDung1 = @SoVong, 1, 0)),
    (N'Số vòng bán ra 2 cái',                  N'0', CAST(ISNULL(@VongBan2, 0) AS NVARCHAR(20)), IIF(ISNULL(@VongBan2, 0) = 0, 1, 0)),
    (N'Số lỗi khác 50012 (ví dụ deadlock)',    N'0', CAST(@LoiKhac AS NVARCHAR(20)), IIF(@LoiKhac = 0, 1, 0)),
    (N'Số vòng tồn sau vòng khác 0',           N'0', CAST(@TonKhac0 AS NVARCHAR(20)), IIF(@TonKhac0 = 0, 1, 0)),
    (N'Số lần A thắng / B thắng (tùy phiên lấy khóa trước)', N'(tham khảo)',
     CONCAT(@AThang, N' / ', @BThang), 1);

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;

RAISERROR(N'Xong 15 vòng. Chạy 9_DonDep.sql để xóa các hóa đơn, giỏ hàng vừa tạo.', 0, 1) WITH NOWAIT;
GO
