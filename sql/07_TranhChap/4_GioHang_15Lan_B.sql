/* =====================================================================
   Kịch bản 5.4 - CHẠY ĐỒNG THỜI THẬT SỰ 15 LẦN - KHÁCH B (MaKH 6)
   Chạy trong vòng 10 giây SAU 4_GioHang_15Lan_A.sql. Phiên A dựng tình huống
   mỗi vòng và in tổng kết; B chỉ chờ tới đúng mốc của từng vòng rồi thanh toán.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '4_15Lan', @SoVong INT = 15, @i INT = 1, @Msg NVARCHAR(400),
        @Moc0 DATETIME2(3), @Moc DATETIME2(3), @ms INT, @Delay VARCHAR(12), @MaHD INT;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NOT NULL
    SELECT @Moc0 = CONVERT(DATETIME2(3), MAX(MoTa), 121)
    FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'A' AND SuKien = 'MOC';

IF @Moc0 IS NULL
BEGIN
    RAISERROR(N'Chưa thấy phiên A: chạy 4_GioHang_15Lan_A.sql trước.', 16, 1);
    RETURN;
END
IF SYSDATETIME() > DATEADD(MILLISECOND, -500, @Moc0)
BEGIN
    RAISERROR(N'Chạy B quá trễ (đã qua mốc vòng 1): dừng A rồi chạy lại A, sau đó B trong vòng 10 giây.', 16, 1);
    RETURN;
END

SET @Msg = CONCAT(N'B: vòng 1 lúc ', CONVERT(VARCHAR(23), @Moc0, 121));
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

WHILE @i <= @SoVong
BEGIN
    SET @Moc = DATEADD(SECOND, 3 * (@i - 1), @Moc0);
    SET @ms = DATEDIFF(MILLISECOND, SYSDATETIME(), @Moc);
    IF @ms > 0
    BEGIN
        SET @Delay = CAST(DATEADD(MILLISECOND, @ms, CAST('00:00:00' AS TIME(3))) AS VARCHAR(12));
        WAITFOR DELAY @Delay;
    END

    BEGIN TRY
        SET @MaHD = NULL;
        EXEC dbo.sp_ThanhToanGioHang @MaKH = 6, @PhuongThuc = 'TIENMAT', @MaHD = @MaHD OUTPUT;
        INSERT @Log (SuKien, Vong, GiaTri, MoTa) VALUES ('OK', @i, @MaHD, CONCAT(N'HĐ ', @MaHD));
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT @Log (SuKien, Vong, GiaTri, MoTa) VALUES ('LOI', @i, ERROR_NUMBER(), ERROR_MESSAGE());
    END CATCH;

    SET @Msg = CONCAT(N'B: vòng ', @i, N' xong');
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
    SET @i += 1;
END

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'B', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'B', 'XONG');
RAISERROR(N'B: xong. Xem tổng kết ở cửa sổ A.', 0, 1) WITH NOWAIT;
GO
