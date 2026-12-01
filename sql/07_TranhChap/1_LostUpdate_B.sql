/* =====================================================================
   Kịch bản 5.1 - LOST UPDATE - THU NGÂN B
   Chạy trong vòng 1-2 giây SAU 1_LostUpdate_A.sql. Phiên A in tổng kết.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

DECLARE @KB VARCHAR(30) = '1_LostUpdate', @Msg NVARCHAR(400), @Ton INT;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    SELECT @Ton = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;   -- A chưa ghi nên không bị chặn
    SET @Msg = CONCAT(N'B: BEGIN, đọc tồn = ', @Ton);
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg);
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

    WAITFOR DELAY '00:00:03';   -- thu ngân B thao tác

    UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3 WHERE MaBT = 19;
    SET @Msg = CONCAT(N'B: bán 3, ghi tồn = ', @Ton, N' - 3 = ', @Ton - 3, N', COMMIT');
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg);
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
COMMIT TRANSACTION;

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'B', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'B', 'XONG');
RAISERROR(N'B: xong. Xem tổng kết ở cửa sổ A.', 0, 1) WITH NOWAIT;
GO
