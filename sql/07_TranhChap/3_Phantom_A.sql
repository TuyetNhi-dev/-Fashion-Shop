/* =====================================================================
   Kịch bản 5.3 - PHANTOM READ - THU NGÂN A lập thêm một hóa đơn
   Chạy trong vòng 1-2 giây SAU 3_Phantom_B.sql. Phiên B in tổng kết.
   A gọi sp_BanHang: 1 × MaBT 5 (Áo thun Basic M, 219.000đ), khách lẻ, thu ngân MaNV 4.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '3_Phantom', @Msg NVARCHAR(400), @MaHD INT, @t0 DATETIME2(3), @ms INT;
DECLARE @Ds dbo.KieuDanhSachHang;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

INSERT @Ds (MaBT, SoLuong) VALUES (5, 1);
RAISERROR(N'A: gọi sp_BanHang 1 × MaBT 5 (219.000đ)...', 0, 1) WITH NOWAIT;

SET @t0 = SYSDATETIME();
BEGIN TRY
    EXEC dbo.sp_BanHang @MaNV = 4, @DanhSach = @Ds, @MaHD = @MaHD OUTPUT;
    SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
    SET @Msg = CONCAT(N'A: lập HĐ ', @MaHD, N' xong sau ', @ms, N' ms', IIF(@ms >= 1000, N' (bị khóa khoảng của B chặn)', N' (không bị chặn)'));
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', @MaHD, @Msg);
END TRY
BEGIN CATCH
    SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
    SET @Msg = CONCAT(N'A: lỗi ', ERROR_NUMBER(), N' sau ', @ms, N' ms: ', ERROR_MESSAGE());
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('LOI', ERROR_NUMBER(), @Msg);
END CATCH;
INSERT @Log (SuKien, GiaTri) VALUES ('CHO', @ms);
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'A', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'A', 'XONG');
RAISERROR(N'A: xong. Xem tổng kết ở cửa sổ B.', 0, 1) WITH NOWAIT;
GO
