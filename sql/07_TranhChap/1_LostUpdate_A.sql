/* =====================================================================
   Kịch bản 5.1 - LOST UPDATE (mất cập nhật) - THU NGÂN A
   Chạy file này trước, trong vòng 1-2 giây chạy 1_LostUpdate_B.sql ở cửa sổ khác.
   Cần chạy 0_ChuanBi.sql trước (tồn MaBT 19 = 5).

   Cả hai thu ngân dùng READ COMMITTED: đọc tồn vào biến (khóa S nhả ngay),
   thao tác vài giây, rồi ghi "tồn = giá trị đã đọc - 3". Ghi thẳng BienThe để
   minh họa lỗi của cách viết này (sp_BanHang không viết như vậy).
     t=0  A đọc 5           t=1  B đọc 5
     t=4  B ghi 2, COMMIT   t=5  A ghi 2, COMMIT  -> đã bán 6 nhưng tồn vẫn ghi 2
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

DECLARE @KB VARCHAR(30) = '1_LostUpdate', @Msg NVARCHAR(400), @Ton INT, @Cho INT = 0;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

-- Nhật ký chung của hai phiên. Biến bảng @Log không bị ROLLBACK, chép sang ## khi xong.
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

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRANSACTION;
    SELECT @Ton = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;
    SET @Msg = CONCAT(N'A: BEGIN, đọc tồn = ', @Ton, N' (khóa S nhả ngay sau khi đọc)');
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg);
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

    WAITFOR DELAY '00:00:05';   -- thu ngân A đang thao tác; B chen vào lúc này

    UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3 WHERE MaBT = 19;   -- ghi theo giá trị đã đọc
    SET @Msg = CONCAT(N'A: bán 3, ghi tồn = ', @Ton, N' - 3 = ', @Ton - 3, N', COMMIT');
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg);
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
COMMIT TRANSACTION;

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
    RAISERROR(N'Không thấy phiên B: chạy 1_LostUpdate_B.sql trong vòng 1-2 giây sau A.', 16, 1);
    RETURN;
END

SELECT DATEDIFF(MILLISECOND, MIN(LuuLuc) OVER (), LuuLuc) AS [t (ms)], Phien AS [Phiên], MoTa AS [Sự kiện]
FROM ##TC_NhatKy WHERE KichBan = @KB AND MoTa IS NOT NULL
ORDER BY LuuLuc, STT;

DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(100), ThucTe NVARCHAR(400), Dat BIT);
INSERT @KL (KiemTra, MongDoi, ThucTe, Dat)
SELECT N'A và B cùng đọc được tồn ban đầu', N'5 và 5', CONCAT(a, N' và ', b), IIF(a = 5 AND b = 5, 1, 0)
FROM (SELECT (SELECT MAX(GiaTri) FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'A' AND SuKien = 'DOC') AS a,
             (SELECT MAX(GiaTri) FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'B' AND SuKien = 'DOC') AS b) AS v
UNION ALL
SELECT N'Tổng số đã bán (vượt 5 cái đang có)', N'6', CAST(x AS NVARCHAR(20)), IIF(x = 6, 1, 0)
FROM (SELECT (SELECT SUM(GiaTri) FROM ##TC_NhatKy WHERE KichBan = @KB AND SuKien = 'BAN') AS x) AS v
UNION ALL
SELECT N'Tồn cuối: cập nhật của B bị A ghi đè (lost update)', N'2', CAST(x AS NVARCHAR(20)), IIF(x = 2, 1, 0)
FROM (SELECT (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19) AS x) AS v;

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;
GO
