/* =====================================================================
   Kịch bản 5.2 - DIRTY READ (đọc dữ liệu chưa commit) - THU NGÂN A
   Chạy 0_ChuanBi.sql (tồn MaBT 19 = 5), rồi file này, trong vòng 1-2 giây
   chạy 2_DirtyRead_B.sql. Chọn mức cô lập ở biến @Cach của file B.
   A: khách định mua cả 5 cái, UPDATE tồn = 0 (chưa COMMIT), 5 giây sau
   khách đổi ý, ROLLBACK -> tồn trở lại 5. A ROLLBACK nên chạy B với @Cach
   khác thì không cần chạy lại 0_ChuanBi.sql.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '2_DirtyRead', @Msg NVARCHAR(400), @Cho INT = 0;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());
DELETE ##TC_NhatKy WHERE KichBan = @KB;

IF (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19) <> 5
BEGIN
    RAISERROR(N'Tồn MaBT 19 đang khác 5: chạy 0_ChuanBi.sql trước rồi chạy lại.', 16, 1);
    RETURN;
END

BEGIN TRANSACTION;
    UPDATE dbo.BienThe SET SoLuongTon = SoLuongTon - 5 WHERE MaBT = 19;
    SET @Msg = N'A: BEGIN, khách mua cả 5 cái: UPDATE tồn = 5 - 5 = 0 (chưa COMMIT, giữ khóa X)';
    INSERT @Log (SuKien, MoTa) VALUES ('GHI', @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

    WAITFOR DELAY '00:00:05';
ROLLBACK TRANSACTION;

SET @Msg = CONCAT(N'A: khách đổi ý, ROLLBACK: tồn trở lại ', (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19));
INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('ROLLBACK', (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19), @Msg);
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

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
    RAISERROR(N'Không thấy phiên B: chạy 2_DirtyRead_B.sql trong vòng 1-2 giây sau A.', 16, 1);
    RETURN;
END

SELECT DATEDIFF(MILLISECOND, MIN(LuuLuc) OVER (), LuuLuc) AS [t (ms)], Phien AS [Phiên], MoTa AS [Sự kiện]
FROM ##TC_NhatKy WHERE KichBan = @KB AND MoTa IS NOT NULL
ORDER BY LuuLuc, STT;

DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(100), ThucTe NVARCHAR(400), Dat BIT);
DECLARE @Cach INT, @BDoc INT, @BCho INT, @TonCuoi INT;
SELECT @Cach = MAX(IIF(Phien = 'B' AND SuKien = 'CACH', GiaTri, NULL)),
       @BDoc = MAX(IIF(Phien = 'B' AND SuKien = 'DOC',  GiaTri, NULL)),
       @BCho = MAX(IIF(Phien = 'B' AND SuKien = 'CHO',  GiaTri, NULL))
FROM ##TC_NhatKy WHERE KichBan = @KB;
SELECT @TonCuoi = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;

INSERT @KL (KiemTra, MongDoi, ThucTe, Dat)
SELECT CONCAT(N'B (', CASE @Cach WHEN 1 THEN N'READ UNCOMMITTED' WHEN 2 THEN N'READ COMMITTED' ELSE N'SNAPSHOT' END,
              N') đọc tồn'),
       IIF(@Cach = 1, N'0 (đọc bẩn)', N'5'),
       CAST(@BDoc AS NVARCHAR(20)),
       IIF(@BDoc = IIF(@Cach = 1, 0, 5), 1, 0)
UNION ALL
SELECT N'B phải chờ khóa X của A',
       IIF(@Cach = 2, N'>= 1000 ms', N'< 1000 ms (không chờ)'),
       CONCAT(@BCho, N' ms'),
       IIF((@Cach = 2 AND @BCho >= 1000) OR (@Cach <> 2 AND @BCho < 1000), 1, 0)
UNION ALL
SELECT N'Tồn sau khi A ROLLBACK', N'5', CAST(@TonCuoi AS NVARCHAR(20)), IIF(@TonCuoi = 5, 1, 0);

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;
GO
