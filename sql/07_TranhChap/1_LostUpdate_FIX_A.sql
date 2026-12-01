/* =====================================================================
   Kịch bản 5.1 - KHẮC PHỤC LOST UPDATE - THU NGÂN A
   Chạy 0_ChuanBi.sql, rồi file này, trong vòng 1-2 giây chạy 1_LostUpdate_FIX_B.sql.
   Sửa @Cach GIỐNG NHAU ở cả A và B:
     1  Khóa bi quan UPDLOCK: B chờ A COMMIT rồi đọc tồn 2 -> từ chối (cách sp_BanHang dùng)
     2  Cập nhật nguyên tử: UPDATE ... WHERE SoLuongTon >= 3, B cập nhật 0 dòng -> từ chối
     3  Khóa lạc quan ROWVERSION: B bán trước; A thấy PhienBan đã đổi, đọc lại tồn 2 -> từ chối
     4  REPEATABLE READ: hai phiên cùng giữ khóa S rồi cùng xin khóa X -> deadlock,
        SQL Server hủy một phiên (lỗi 1205), phiên còn lại bán được
   Kết quả đúng của cả 4 cách: chỉ bán được 3, tồn cuối = 2.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

DECLARE @Cach TINYINT = 1;   -- 1 | 2 | 3 | 4  (sửa giống ở file B)

DECLARE @KB VARCHAR(30) = CONCAT('1_FIX_', @Cach), @Msg NVARCHAR(400), @Ton INT, @PB BINARY(8),
        @Lan INT = 1, @Cho INT = 0;
DECLARE @Da  TABLE (MaBT INT);
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());
DELETE ##TC_NhatKy WHERE KichBan = @KB;

IF @Cach NOT BETWEEN 1 AND 4
BEGIN
    RAISERROR(N'@Cach phải là 1, 2, 3 hoặc 4.', 16, 1);
    RETURN;
END
IF (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19) <> 5
BEGIN
    RAISERROR(N'Tồn MaBT 19 đang khác 5: chạy 0_ChuanBi.sql trước rồi chạy lại.', 16, 1);
    RETURN;
END

-- Mức cô lập giữ nguyên cho cả cửa sổ sau khi chạy (cách 4 đặt REPEATABLE READ): đặt lại mặc định
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

SET @Msg = CONCAT(N'A: cách ', @Cach);
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

BEGIN TRY
    IF @Cach = 1
    BEGIN
        BEGIN TRANSACTION;
            -- Khóa U giữ tới hết transaction; hai khóa U không tương thích nên B phải chờ
            SELECT @Ton = SoLuongTon FROM dbo.BienThe WITH (UPDLOCK, ROWLOCK) WHERE MaBT = 19;
            SET @Msg = CONCAT(N'A: đọc tồn = ', @Ton, N' WITH (UPDLOCK), giữ khóa U');
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

            WAITFOR DELAY '00:00:05';

            UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3 WHERE MaBT = 19;
            SET @Msg = CONCAT(N'A: bán 3, tồn = ', @Ton - 3, N', COMMIT');
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
        COMMIT TRANSACTION;
    END
    ELSE IF @Cach = 2
    BEGIN
        BEGIN TRANSACTION;
            -- Đọc và ghi trong cùng một câu lệnh; đếm dòng bằng OUTPUT (UPDATE BienThe còn kích hoạt TR3)
            UPDATE dbo.BienThe SET SoLuongTon = SoLuongTon - 3
            OUTPUT inserted.MaBT INTO @Da (MaBT)
            WHERE MaBT = 19 AND SoLuongTon >= 3;

            IF EXISTS (SELECT 1 FROM @Da)
            BEGIN
                SET @Msg = CONCAT(N'A: UPDATE ... WHERE SoLuongTon >= 3 cập nhật 1 dòng, tồn = ',
                                  (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19), N'; giữ khóa X 5 giây');
                INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg);
            END
            ELSE
            BEGIN
                SET @Msg = N'A: cập nhật 0 dòng, từ chối bán';
                INSERT @Log (SuKien, MoTa) VALUES ('TUCHOI', @Msg);
            END
            RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

            WAITFOR DELAY '00:00:05';
        COMMIT TRANSACTION;
        SET @Msg = N'A: COMMIT';
        INSERT @Log (SuKien, MoTa) VALUES ('COMMIT', @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
    END
    ELSE IF @Cach = 3
    BEGIN
        -- Không transaction, không khóa khi đọc: chỉ ghi được nếu PhienBan chưa đổi
        WHILE @Lan <= 3
        BEGIN
            SELECT @Ton = SoLuongTon, @PB = PhienBan FROM dbo.BienThe WHERE MaBT = 19;
            SET @Msg = CONCAT(N'A: lần ', @Lan, N' đọc tồn = ', @Ton, N', PhienBan = ', CONVERT(VARCHAR(18), @PB, 1));
            INSERT @Log (SuKien, Vong, GiaTri, MoTa) VALUES ('DOC', @Lan, @Ton, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

            IF @Lan = 1 WAITFOR DELAY '00:00:05';   -- đang thao tác; B bán trước

            IF @Ton < 3
            BEGIN
                SET @Msg = CONCAT(N'A: tồn ', @Ton, N' < 3, từ chối bán');
                INSERT @Log (SuKien, MoTa) VALUES ('TUCHOI', @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
                BREAK;
            END

            DELETE @Da;
            UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3
            OUTPUT inserted.MaBT INTO @Da (MaBT)
            WHERE MaBT = 19 AND PhienBan = @PB;

            IF EXISTS (SELECT 1 FROM @Da)
            BEGIN
                SET @Msg = CONCAT(N'A: bán 3, tồn = ', @Ton - 3);
                INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
                BREAK;
            END

            SET @Msg = N'A: UPDATE ... WHERE PhienBan = @PhienBanDaDoc cập nhật 0 dòng: dữ liệu đã bị người khác đổi, đọc lại';
            INSERT @Log (SuKien, MoTa) VALUES ('XUNGDOT', @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
            SET @Lan += 1;
        END
    END
    ELSE   -- @Cach = 4
    BEGIN
        SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
        BEGIN TRANSACTION;
            SELECT @Ton = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;   -- khóa S giữ tới hết transaction
            SET @Msg = CONCAT(N'A: REPEATABLE READ, đọc tồn = ', @Ton, N', giữ khóa S');
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

            WAITFOR DELAY '00:00:05';

            SET @Msg = N'A: xin khóa X để ghi (B đang giữ khóa S)...';
            RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
            UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3 WHERE MaBT = 19;
            SET @Msg = CONCAT(N'A: bán 3, tồn = ', @Ton - 3, N', COMMIT');
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
        COMMIT TRANSACTION;
    END
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @Msg = CONCAT(N'A: lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('LOI', ERROR_NUMBER(), @Msg);
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
END CATCH;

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
    RAISERROR(N'Không thấy phiên B: chạy 1_LostUpdate_FIX_B.sql (cùng @Cach) trong vòng 1-2 giây sau A.', 16, 1);
    RETURN;
END

SELECT DATEDIFF(MILLISECOND, MIN(LuuLuc) OVER (), LuuLuc) AS [t (ms)], Phien AS [Phiên], MoTa AS [Sự kiện]
FROM ##TC_NhatKy WHERE KichBan = @KB AND MoTa IS NOT NULL
ORDER BY LuuLuc, STT;

DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(100), ThucTe NVARCHAR(400), Dat BIT);
DECLARE @BDoc INT, @BCho INT, @BTuChoi INT, @BBan INT, @AXungDot INT, @ADocCuoi INT, @ATuChoi INT,
        @SoDeadlock INT, @TongBan INT, @TonCuoi INT;

SELECT @BDoc       = MAX(IIF(Phien = 'B' AND SuKien = 'DOC',    GiaTri, NULL)),
       @BCho       = MAX(IIF(Phien = 'B' AND SuKien = 'CHO',    GiaTri, NULL)),
       @BTuChoi    = SUM(IIF(Phien = 'B' AND SuKien = 'TUCHOI', 1, 0)),
       @BBan       = SUM(IIF(Phien = 'B' AND SuKien = 'BAN',    1, 0)),
       @AXungDot   = SUM(IIF(Phien = 'A' AND SuKien = 'XUNGDOT', 1, 0)),
       @ADocCuoi   = MAX(IIF(Phien = 'A' AND SuKien = 'DOC' AND Vong = 2, GiaTri, NULL)),
       @ATuChoi    = SUM(IIF(Phien = 'A' AND SuKien = 'TUCHOI', 1, 0)),
       @SoDeadlock = SUM(IIF(SuKien = 'LOI' AND GiaTri = 1205, 1, 0)),
       @TongBan    = ISNULL(SUM(IIF(SuKien = 'BAN', GiaTri, 0)), 0)
FROM ##TC_NhatKy WHERE KichBan = @KB;
SELECT @TonCuoi = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;

IF @Cach = 1
    INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
        (N'B phải chờ khóa U của A',              N'>= 1000 ms', CONCAT(@BCho, N' ms'), IIF(@BCho >= 1000, 1, 0)),
        (N'B đọc tồn sau khi A COMMIT',           N'2',          CAST(@BDoc AS NVARCHAR(20)), IIF(@BDoc = 2, 1, 0)),
        (N'B từ chối bán',                        N'Có',         IIF(@BTuChoi > 0, N'Có', N'Không'), IIF(@BTuChoi > 0, 1, 0));
ELSE IF @Cach = 2
    INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
        (N'B phải chờ khóa X của A',              N'>= 1000 ms', CONCAT(@BCho, N' ms'), IIF(@BCho >= 1000, 1, 0)),
        (N'B cập nhật 0 dòng, từ chối bán',       N'Có',         IIF(@BTuChoi > 0, N'Có', N'Không'), IIF(@BTuChoi > 0, 1, 0));
ELSE IF @Cach = 3
    INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
        (N'B bán trước, không phải chờ',          N'Có',         IIF(@BBan > 0, N'Có', N'Không'), IIF(@BBan > 0, 1, 0)),
        (N'A phát hiện PhienBan đã đổi',          N'Có',         IIF(@AXungDot > 0, N'Có', N'Không'), IIF(@AXungDot > 0, 1, 0)),
        (N'A đọc lại tồn',                        N'2',          CAST(@ADocCuoi AS NVARCHAR(20)), IIF(@ADocCuoi = 2, 1, 0)),
        (N'A từ chối bán',                        N'Có',         IIF(@ATuChoi > 0, N'Có', N'Không'), IIF(@ATuChoi > 0, 1, 0));
ELSE
    INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
        (N'Số phiên bị hủy vì deadlock (lỗi 1205)', N'1',        CAST(@SoDeadlock AS NVARCHAR(20)), IIF(@SoDeadlock = 1, 1, 0));

INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
    (N'Tổng số đã bán',                           N'3',          CAST(@TongBan AS NVARCHAR(20)), IIF(@TongBan = 3, 1, 0)),
    (N'Tồn cuối (không mất cập nhật)',            N'2',          CAST(@TonCuoi AS NVARCHAR(20)), IIF(@TonCuoi = 2, 1, 0));

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;
GO
