/* =====================================================================
   Kịch bản 5.1 - HAI THU NGÂN CÙNG GỌI sp_BanHang - THU NGÂN B (MaNV 5)
   Chạy trong vòng 1-2 giây SAU 1_SpBanHang_A.sql. Phiên A in tổng kết.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '1_SpBanHang', @Msg NVARCHAR(400), @MaHD INT, @t0 DATETIME2(3), @ms INT;
DECLARE @Ds dbo.KieuDanhSachHang;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

INSERT @Ds (MaBT, SoLuong) VALUES (19, 3);
RAISERROR(N'B: gọi sp_BanHang 3 × MaBT 19...', 0, 1) WITH NOWAIT;

SET @t0 = SYSDATETIME();
BEGIN TRY
    EXEC dbo.sp_BanHang @MaNV = 5, @DanhSach = @Ds, @MaHD = @MaHD OUTPUT;
    SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
    SET @Msg = CONCAT(N'B: bán được, HĐ ', @MaHD, N' sau ', @ms, N' ms');
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', @MaHD, @Msg);
END TRY
BEGIN CATCH
    SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
    SET @Msg = CONCAT(N'B: bị từ chối sau ', @ms, N' ms chờ khóa, lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('LOI', ERROR_NUMBER(), @Msg);
END CATCH;
INSERT @Log (SuKien, GiaTri) VALUES ('CHO', @ms);
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'B', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'B', 'XONG');
RAISERROR(N'B: xong. Xem tổng kết ở cửa sổ A.', 0, 1) WITH NOWAIT;
GO
