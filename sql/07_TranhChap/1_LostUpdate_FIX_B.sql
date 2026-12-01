/* =====================================================================
   Kịch bản 5.1 - KHẮC PHỤC LOST UPDATE - THU NGÂN B
   Chạy trong vòng 1-2 giây SAU 1_LostUpdate_FIX_A.sql, với @Cach GIỐNG file A.
   Phiên A in tổng kết.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

DECLARE @Cach TINYINT = 1;   -- 1 | 2 | 3 | 4  (giống file A)

DECLARE @KB VARCHAR(30) = CONCAT('1_FIX_', @Cach), @Msg NVARCHAR(400), @Ton INT, @PB BINARY(8),
        @t0 DATETIME2(3), @ms INT;
DECLARE @Da  TABLE (MaBT INT);
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

-- Mức cô lập giữ nguyên cho cả cửa sổ sau khi chạy (cách 4 đặt REPEATABLE READ): đặt lại mặc định
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

SET @Msg = CONCAT(N'B: cách ', @Cach);
RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

BEGIN TRY
    IF @Cach = 1
    BEGIN
        BEGIN TRANSACTION;
            SET @t0 = SYSDATETIME();
            SELECT @Ton = SoLuongTon FROM dbo.BienThe WITH (UPDLOCK, ROWLOCK) WHERE MaBT = 19;  -- chờ A COMMIT
            SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
            INSERT @Log (SuKien, GiaTri) VALUES ('CHO', @ms);
            SET @Msg = CONCAT(N'B: chờ khóa U ', @ms, N' ms, đọc tồn = ', @Ton);
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

            IF @Ton >= 3
            BEGIN
                UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3 WHERE MaBT = 19;
                SET @Msg = CONCAT(N'B: bán 3, tồn = ', @Ton - 3);
                INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg);
            END
            ELSE
            BEGIN
                SET @Msg = CONCAT(N'B: tồn ', @Ton, N' < 3, không đủ hàng, từ chối bán');
                INSERT @Log (SuKien, MoTa) VALUES ('TUCHOI', @Msg);
            END
            RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
        COMMIT TRANSACTION;
    END
    ELSE IF @Cach = 2
    BEGIN
        BEGIN TRANSACTION;
            SET @t0 = SYSDATETIME();
            UPDATE dbo.BienThe SET SoLuongTon = SoLuongTon - 3           -- chờ khóa X của A
            OUTPUT inserted.MaBT INTO @Da (MaBT)
            WHERE MaBT = 19 AND SoLuongTon >= 3;
            SET @ms = DATEDIFF(MILLISECOND, @t0, SYSDATETIME());
            INSERT @Log (SuKien, GiaTri) VALUES ('CHO', @ms);

            IF EXISTS (SELECT 1 FROM @Da)
            BEGIN
                SET @Msg = CONCAT(N'B: chờ ', @ms, N' ms, cập nhật 1 dòng, bán 3');
                INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg);
            END
            ELSE
            BEGIN
                SET @Msg = CONCAT(N'B: chờ khóa X ', @ms, N' ms, điều kiện SoLuongTon >= 3 không còn đúng: cập nhật 0 dòng, từ chối bán');
                INSERT @Log (SuKien, MoTa) VALUES ('TUCHOI', @Msg);
            END
            RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
        COMMIT TRANSACTION;
    END
    ELSE IF @Cach = 3
    BEGIN
        SELECT @Ton = SoLuongTon, @PB = PhienBan FROM dbo.BienThe WHERE MaBT = 19;
        SET @Msg = CONCAT(N'B: đọc tồn = ', @Ton, N', PhienBan = ', CONVERT(VARCHAR(18), @PB, 1));
        INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

        WAITFOR DELAY '00:00:02';

        UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3
        OUTPUT inserted.MaBT INTO @Da (MaBT)
        WHERE MaBT = 19 AND PhienBan = @PB;

        IF EXISTS (SELECT 1 FROM @Da)
        BEGIN
            SET @Msg = CONCAT(N'B: PhienBan chưa đổi, bán 3, tồn = ', @Ton - 3, N' (PhienBan tự tăng)');
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg);
        END
        ELSE
        BEGIN
            SET @Msg = N'B: PhienBan đã đổi, cập nhật 0 dòng';
            INSERT @Log (SuKien, MoTa) VALUES ('XUNGDOT', @Msg);
        END
        RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
    END
    ELSE   -- @Cach = 4
    BEGIN
        SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
        BEGIN TRANSACTION;
            SELECT @Ton = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;   -- khóa S tương thích với khóa S của A
            SET @Msg = CONCAT(N'B: REPEATABLE READ, đọc tồn = ', @Ton, N', giữ khóa S');
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('DOC', @Ton, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

            WAITFOR DELAY '00:00:02';

            SET @Msg = N'B: xin khóa X để ghi (A đang giữ khóa S)...';
            RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
            UPDATE dbo.BienThe SET SoLuongTon = @Ton - 3 WHERE MaBT = 19;
            SET @Msg = CONCAT(N'B: bán 3, tồn = ', @Ton - 3, N', COMMIT');
            INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', 3, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
        COMMIT TRANSACTION;
    END
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @Msg = CONCAT(N'B: lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('LOI', ERROR_NUMBER(), @Msg);
    RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
END CATCH;

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'B', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'B', 'XONG');
RAISERROR(N'B: xong. Xem tổng kết ở cửa sổ A.', 0, 1) WITH NOWAIT;
GO
