/* =====================================================================
   Kịch bản 5.4 - KHÁCH B (MaKH 6) bấm "Thanh toán" gần như cùng lúc
   Chạy trong vòng 2 giây SAU 4_GioHang_KhachA.sql. Phiên A in tổng kết.
   sp_BanHang của B xin khóa U trên cùng dòng BienThe 40 và bị chặn. Khi A COMMIT,
   B đọc tồn 0 < 1 nên THROW 50012, ROLLBACK toàn bộ: không hóa đơn, không thanh
   toán, giỏ B vẫn DANGMUA (QT-GH4).
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '4_GioHang', @Msg NVARCHAR(400), @MaHD INT, @t0 DATETIME2(3), @ms INT, @MaGD VARCHAR(50);
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

SET @MaGD = CONCAT('MOMO-TC-B-', FORMAT(SYSDATETIME(), 'yyyyMMddHHmmssfff'));
RAISERROR(N'Khách B: bấm Thanh toán...', 0, 1) WITH NOWAIT;

SET @t0 = SYSDATETIME();
BEGIN TRY
    EXEC dbo.sp_ThanhToanGioHang @MaKH = 6, @PhuongThuc = 'VIDIENTU', @MaGiaoDich = @MaGD, @MaHD = @MaHD OUTPUT;
    SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
    SET @Msg = CONCAT(N'Khách B: THANH TOÁN THÀNH CÔNG, HĐ ', @MaHD, N' sau ', @ms, N' ms');
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', @MaHD, @Msg);
END TRY
BEGIN CATCH
    SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
    SET @Msg = CONCAT(N'Khách B: bị từ chối sau ', @ms, N' ms chờ khóa: ', ERROR_MESSAGE(),
                      N' (lỗi ', ERROR_NUMBER(), N'; đã ROLLBACK, giỏ vẫn còn)');
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('LOI', ERROR_NUMBER(), @Msg);
END CATCH;
INSERT @Log (SuKien, GiaTri) VALUES ('CHO', @ms);
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'B', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'B', 'XONG');
RAISERROR(N'Khách B: xong. Xem tổng kết ở cửa sổ A.', 0, 1) WITH NOWAIT;
GO
