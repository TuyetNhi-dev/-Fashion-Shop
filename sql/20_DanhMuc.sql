/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 20: thêm danh mục sản phẩm (trang quản trị /quanly/ -> Danh mục)
            sp_ThemDanhMuc  thêm tay một danh mục
            sp_NhapDanhMuc  nhập nhiều danh mục từ file CSV (website đổi CSV -> JSON)
   Chạy sau file 05. Chạy lại được nhiều lần (CREATE OR ALTER).
   Không xóa danh mục: sản phẩm và báo cáo cũ còn tham chiếu (FK_SanPham_DanhMuc).

   Quy tắc nhập file (sp_NhapDanhMuc)
     - Mỗi dòng: tên danh mục, tên danh mục cha (bỏ trống = danh mục gốc).
     - Danh mục cha là danh mục đã có HOẶC một dòng khác trong cùng file
       (thứ tự dòng không quan trọng: thêm cha trước, con sau).
     - Tên đã có trong CSDL thì bỏ qua (KetQua = DACO), không đổi danh mục cha của nó.
     - Tất cả hoặc không: một dòng lỗi thì không thêm dòng nào.

   BẢNG MÃ LỖI 507xx
     50701 tên danh mục rỗng            50702 không tìm thấy danh mục cha
     50703 tên danh mục đã có (thêm tay) 50704 dữ liệu nhập rỗng / sai định dạng
     50705 tên trùng nhau trong file    50706 tên dài quá 100 ký tự
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   sp_ThemDanhMuc: thêm tay một danh mục
   UPDLOCK + HOLDLOCK khi kiểm tra trùng tên (như sp_ThemKhachHang): hai người
   thêm cùng tên một lúc thì người sau nhận lỗi 50703 thay vì lỗi 2627.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_ThemDanhMuc
    @TenDM    NVARCHAR(200),
    @MaDMCha  INT = NULL,      -- NULL = danh mục gốc
    @MaDM     INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Loi NVARCHAR(2048);
    BEGIN TRY
        SET @TenDM = TRIM(@TenDM);
        IF @TenDM IS NULL OR @TenDM = N''
            THROW 50701, N'Tên danh mục không được để trống.', 1;
        IF LEN(@TenDM) > 100
            THROW 50706, N'Tên danh mục dài tối đa 100 ký tự.', 1;

        BEGIN TRANSACTION;

        IF @MaDMCha IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.DanhMuc WHERE MaDM = @MaDMCha)
            THROW 50702, N'Danh mục cha không tồn tại.', 1;

        IF EXISTS (SELECT 1 FROM dbo.DanhMuc WITH (UPDLOCK, HOLDLOCK) WHERE TenDM = @TenDM)
        BEGIN
            SET @Loi = CONCAT(N'Danh mục "', @TenDM, N'" đã có.');
            THROW 50703, @Loi, 1;
        END

        INSERT dbo.DanhMuc (TenDM, MaDMCha) VALUES (@TenDM, @MaDMCha);
        SET @MaDM = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   sp_NhapDanhMuc: nhập nhiều danh mục một lần
   @DuLieu: mảng JSON [{"tenDM": "...", "tenDMCha": "..."}, ...] (OPENJSON, SQL Server 2016+)
   Trả về từng dòng: Dong, TenDM, TenDMCha, MaDM, KetQua (THEM = vừa thêm, DACO = đã có)
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_NhapDanhMuc
    @DuLieu NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Loi NVARCHAR(2048);
    DECLARE @Ds TABLE (
        Dong      INT PRIMARY KEY,
        TenDM     NVARCHAR(4000) NULL,
        TenDMCha  NVARCHAR(4000) NULL,
        MaDM      INT NULL,
        KetQua    VARCHAR(4) NULL
    );

    BEGIN TRY
        IF @DuLieu IS NULL OR ISJSON(@DuLieu) = 0
            THROW 50704, N'Dữ liệu nhập không đúng định dạng.', 1;

        INSERT @Ds (Dong, TenDM, TenDMCha)
        SELECT CAST([key] AS INT) + 1,
               NULLIF(TRIM(JSON_VALUE(value, '$.tenDM')), N''),
               NULLIF(TRIM(JSON_VALUE(value, '$.tenDMCha')), N'')
        FROM OPENJSON(@DuLieu);

        IF NOT EXISTS (SELECT 1 FROM @Ds)
            THROW 50704, N'File không có dòng dữ liệu nào.', 1;

        -- Kiểm tra từng dòng trước khi ghi (báo đủ các dòng lỗi một lần)
        SELECT @Loi = LEFT(STRING_AGG(CAST(Dong AS NVARCHAR(MAX)), N', '), 1500) FROM @Ds WHERE TenDM IS NULL;
        IF @Loi IS NOT NULL
        BEGIN
            SET @Loi = N'Thiếu tên danh mục ở dòng ' + @Loi + N'.';
            THROW 50701, @Loi, 1;
        END

        SELECT @Loi = LEFT(STRING_AGG(CAST(Dong AS NVARCHAR(MAX)), N', '), 1500) FROM @Ds WHERE LEN(TenDM) > 100 OR LEN(TenDMCha) > 100;
        IF @Loi IS NOT NULL
        BEGIN
            SET @Loi = N'Tên danh mục dài quá 100 ký tự ở dòng ' + @Loi + N'.';
            THROW 50706, @Loi, 1;
        END

        SELECT @Loi = LEFT(STRING_AGG(CAST(N'"' + TenDM + N'"' AS NVARCHAR(MAX)), N', '), 1500)
        FROM (SELECT TenDM FROM @Ds GROUP BY TenDM HAVING COUNT(*) > 1) AS t;
        IF @Loi IS NOT NULL
        BEGIN
            SET @Loi = N'Tên bị trùng trong file: ' + @Loi + N'.';
            THROW 50705, @Loi, 1;
        END

        BEGIN TRANSACTION;

        -- Đã có trong CSDL: bỏ qua
        UPDATE d SET MaDM = dm.MaDM, KetQua = 'DACO'
        FROM @Ds d JOIN dbo.DanhMuc dm WITH (UPDLOCK, HOLDLOCK) ON dm.TenDM = d.TenDM;

        -- Thêm theo từng lớp: mỗi vòng thêm các dòng mà danh mục cha đã có (cha trong file được thêm ở vòng trước)
        WHILE 1 = 1
        BEGIN
            INSERT dbo.DanhMuc (TenDM, MaDMCha)
            SELECT d.TenDM, cha.MaDM
            FROM @Ds d
            LEFT JOIN dbo.DanhMuc cha ON cha.TenDM = d.TenDMCha
            WHERE d.KetQua IS NULL AND (d.TenDMCha IS NULL OR cha.MaDM IS NOT NULL);

            IF @@ROWCOUNT = 0 BREAK;

            UPDATE d SET MaDM = dm.MaDM, KetQua = 'THEM'
            FROM @Ds d JOIN dbo.DanhMuc dm ON dm.TenDM = d.TenDM
            WHERE d.KetQua IS NULL;
        END

        -- Còn dòng chưa thêm được: cha không có trong CSDL lẫn trong file (hoặc cha - con vòng tròn)
        SELECT @Loi = LEFT(STRING_AGG(CAST(CONCAT(N'dòng ', Dong, N' "', TenDM, N'" (cha "', TenDMCha, N'")') AS NVARCHAR(MAX)), N', '), 1500)
        FROM @Ds WHERE KetQua IS NULL;
        IF @Loi IS NOT NULL
        BEGIN
            SET @Loi = N'Không tìm thấy danh mục cha: ' + @Loi + N'.';
            THROW 50702, @Loi, 1;
        END

        COMMIT TRANSACTION;

        SELECT Dong, TenDM, TenDMCha, MaDM, KetQua FROM @Ds ORDER BY Dong;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   TỰ KIỂM TRA (trong transaction, ROLLBACK: không để lại dữ liệu)
   ===================================================================== */
BEGIN TRANSACTION;
BEGIN TRY
    DECLARE @Ma INT, @SoDM INT = (SELECT COUNT(*) FROM dbo.DanhMuc);
    DECLARE @Kq TABLE (Dong INT, TenDM NVARCHAR(4000), TenDMCha NVARCHAR(4000), MaDM INT, KetQua VARCHAR(4));

    -- 1. Thêm tay danh mục con của "Áo"
    DECLARE @MaAo INT = (SELECT MaDM FROM dbo.DanhMuc WHERE TenDM = N'Áo');
    EXEC dbo.sp_ThemDanhMuc N'  Áo kiểm thử  ', @MaAo, @Ma OUTPUT;
    IF NOT EXISTS (SELECT 1 FROM dbo.DanhMuc WHERE MaDM = @Ma AND TenDM = N'Áo kiểm thử' AND MaDMCha = @MaAo)
        THROW 50799, N'KT1 sai: thêm tay.', 1;

    -- 2. Nhập file: con đứng TRƯỚC cha trong file, một dòng đã có
    INSERT @Kq EXEC dbo.sp_NhapDanhMuc N'[{"tenDM":"Đồ bộ kiểm thử mặc nhà","tenDMCha":"Đồ bộ kiểm thử"},
                                          {"tenDM":"Đồ bộ kiểm thử","tenDMCha":""},
                                          {"tenDM":"Áo","tenDMCha":null}]';
    IF (SELECT COUNT(*) FROM @Kq WHERE KetQua = 'THEM') <> 2 OR (SELECT KetQua FROM @Kq WHERE Dong = 3) <> 'DACO'
        THROW 50799, N'KT2 sai: số dòng thêm / đã có.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.DanhMuc con JOIN dbo.DanhMuc cha ON cha.MaDM = con.MaDMCha
                   WHERE con.TenDM = N'Đồ bộ kiểm thử mặc nhà' AND cha.TenDM = N'Đồ bộ kiểm thử')
        THROW 50799, N'KT2 sai: danh mục cha trong cùng file.', 1;

    ROLLBACK TRANSACTION;
    IF (SELECT COUNT(*) FROM dbo.DanhMuc) <> @SoDM THROW 50799, N'Tự kiểm tra để lại dữ liệu.', 1;
    PRINT N'20_DanhMuc: tự kiểm tra 1, 2 đạt.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH
GO

-- KT3: một dòng lỗi (cha không tồn tại) thì không thêm dòng nào
DECLARE @SoDM INT = (SELECT COUNT(*) FROM dbo.DanhMuc);
BEGIN TRY
    EXEC dbo.sp_NhapDanhMuc N'[{"tenDM":"KT3 hợp lệ"},{"tenDM":"KT3 mồ côi","tenDMCha":"Không có cha này"}]';
    THROW 50799, N'KT3 sai: không báo lỗi cha không tồn tại.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50702 THROW;
    IF (SELECT COUNT(*) FROM dbo.DanhMuc) <> @SoDM THROW 50799, N'KT3 sai: đã thêm một phần.', 1;
    PRINT N'20_DanhMuc: tự kiểm tra 3 đạt (lỗi một dòng thì không thêm dòng nào).';
END CATCH
GO

-- KT4: tên trùng trong file, thêm tay tên đã có
BEGIN TRY
    EXEC dbo.sp_NhapDanhMuc N'[{"tenDM":"KT4"},{"tenDM":"kt4"}]';
    THROW 50799, N'KT4 sai: không báo trùng trong file.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50705 THROW;
END CATCH
BEGIN TRY
    EXEC dbo.sp_ThemDanhMuc N'Áo';
    THROW 50799, N'KT4 sai: thêm tay tên đã có không báo lỗi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 50703 THROW;
    PRINT N'20_DanhMuc: tự kiểm tra 4 đạt (trùng tên bị chặn).';
END CATCH
GO
