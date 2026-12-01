/* =====================================================================
   Kịch bản 5.2 - DIRTY READ - THU NGÂN B (kiểm tra tồn cho khách khác)
   Chạy trong vòng 1-2 giây SAU 2_DirtyRead_A.sql. Phiên A in tổng kết.
   @Cach:
     1  READ UNCOMMITTED: đọc ngay được 0 (dữ liệu không bao giờ tồn tại), báo nhầm "hết hàng"
     2  READ COMMITTED (mặc định): bị khóa X của A chặn, chờ tới khi A ROLLBACK rồi đọc 5
     3  SNAPSHOT: đọc ngay được 5 (bản đã commit gần nhất trong version store của tempdb)
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

DECLARE @Cach TINYINT = 1;   -- 1 | 2 | 3

DECLARE @KB VARCHAR(30) = '2_DirtyRead', @Msg NVARCHAR(400), @Ton INT, @t0 DATETIME2(3), @ms INT;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF @Cach = 1      SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
ELSE IF @Cach = 2 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
ELSE              SET TRANSACTION ISOLATION LEVEL SNAPSHOT;   -- cần ALLOW_SNAPSHOT_ISOLATION ON (0_ChuanBi)
INSERT @Log (SuKien, GiaTri) VALUES ('CACH', @Cach);

SET @Msg = CONCAT(N'B: ', CASE @Cach WHEN 1 THEN N'READ UNCOMMITTED' WHEN 2 THEN N'READ COMMITTED' ELSE N'SNAPSHOT' END,
                  N', đọc tồn MaBT 19...');
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

SET @t0 = SYSDATETIME();
SELECT @Ton = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;
SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());

SET @Msg = CONCAT(N'B: đọc được tồn = ', @Ton, N' sau ', @ms, N' ms',
                  IIF(@Ton = 0, N' -> báo khách "hết hàng" (sai: A sẽ ROLLBACK)', N''));
INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg);
INSERT @Log (SuKien, GiaTri) VALUES ('CHO', @ms);
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;   -- trả cửa sổ về mặc định

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'B', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'B', 'XONG');
RAISERROR(N'B: xong. Xem tổng kết ở cửa sổ A.', 0, 1) WITH NOWAIT;
GO
