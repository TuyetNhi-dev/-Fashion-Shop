/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 17: tài khoản đăng nhập website (mật khẩu)
            1 bảng TaiKhoanWeb, 2 procedure sp_Web_DangKy, sp_Web_LayMatKhau
   Chạy sau file 11 (cần role r_WebApp). Chạy lại được nhiều lần.
   Chạy lại file 01 thì phải chạy lại file này. Chỉ thêm đối tượng mới: KHÔNG sửa file 01..16.

   Ý tưởng
     - CSDL chỉ lưu CHUỖI BĂM của mật khẩu (PBKDF2-SHA256 + salt ngẫu nhiên, băm ở
       website), không bao giờ lưu hay nhận mật khẩu gốc.
     - Độ mạnh mật khẩu kiểm tra ở website (CSDL không thấy mật khẩu gốc).
     - Tách bảng riêng (1-1 với KhachHang) thay vì thêm cột: khách mua tại quầy
       không có tài khoản web, và không phải sửa file 01.
   Mã lỗi
     50200 số điện thoại đã có tài khoản web
     50201 chuỗi băm rỗng
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

IF DATABASE_PRINCIPAL_ID(N'r_WebApp') IS NULL
BEGIN
    RAISERROR(N'Chưa có role r_WebApp: chạy file 09 và 11 trước.', 16, 1);
    SET NOEXEC ON;
END
GO

DROP PROCEDURE IF EXISTS dbo.sp_Web_DangKy;
DROP PROCEDURE IF EXISTS dbo.sp_Web_LayMatKhau;
DROP TABLE IF EXISTS dbo.TaiKhoanWeb;
GO

CREATE TABLE dbo.TaiKhoanWeb (
    MaKH         INT          NOT NULL,
    MatKhauHash  VARCHAR(200) NOT NULL,  -- dạng PBKDF2$<số vòng>$<salt base64>$<băm base64>
    NgayTao      DATETIME2(0) NOT NULL CONSTRAINT DF_TaiKhoanWeb_NgayTao DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_TaiKhoanWeb PRIMARY KEY (MaKH),
    CONSTRAINT FK_TaiKhoanWeb_KhachHang FOREIGN KEY (MaKH) REFERENCES dbo.KhachHang (MaKH),
    CONSTRAINT CK_TaiKhoanWeb_MatKhauHash CHECK (MatKhauHash LIKE 'PBKDF2$%')
);
GO

/* =====================================================================
   sp_Web_DangKy: tạo tài khoản web (một transaction)
   - SĐT chưa là thành viên: gọi sp_ThemKhachHang rồi lưu mật khẩu.
   - SĐT đã là thành viên (đăng ký tại quầy) nhưng chưa có tài khoản web:
     chỉ lưu mật khẩu, giữ nguyên điểm và lịch sử mua.
     shortcut: không xác minh chủ SĐT; làm thật thì gửi OTP trước khi gắn tài khoản.
   - SĐT đã có tài khoản web: lỗi 50200.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_DangKy
    @HoTen        NVARCHAR(100),
    @SoDienThoai  VARCHAR(15),
    @Email        VARCHAR(100) = NULL,
    @MatKhauHash  VARCHAR(200),
    @MaKH         INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        SET @SoDienThoai = TRIM(@SoDienThoai);
        IF @MatKhauHash IS NULL OR @MatKhauHash = ''
            THROW 50201, N'Thiếu mật khẩu.', 1;

        BEGIN TRANSACTION;

        SET @MaKH = NULL;
        SELECT @MaKH = MaKH
        FROM dbo.KhachHang WITH (UPDLOCK, HOLDLOCK)
        WHERE SoDienThoai = @SoDienThoai;

        IF @MaKH IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.TaiKhoanWeb WITH (UPDLOCK, HOLDLOCK) WHERE MaKH = @MaKH)
            THROW 50200, N'Số điện thoại này đã có tài khoản. Vui lòng đăng nhập.', 1;

        IF @MaKH IS NULL
            EXEC dbo.sp_ThemKhachHang @HoTen = @HoTen, @SoDienThoai = @SoDienThoai,
                                      @Email = @Email, @MaKH = @MaKH OUTPUT;

        INSERT dbo.TaiKhoanWeb (MaKH, MatKhauHash) VALUES (@MaKH, @MatKhauHash);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   sp_Web_LayMatKhau: website lấy chuỗi băm để tự so mật khẩu.
   Không có tài khoản web thì trả 0 dòng.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_LayMatKhau
    @SoDienThoai VARCHAR(15)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT kh.MaKH, kh.HoTen, tk.MatKhauHash
    FROM dbo.KhachHang   AS kh
    JOIN dbo.TaiKhoanWeb AS tk ON tk.MaKH = kh.MaKH
    WHERE kh.SoDienThoai = TRIM(@SoDienThoai);
END;
GO

GRANT EXECUTE ON dbo.sp_Web_DangKy     TO r_WebApp;
GRANT EXECUTE ON dbo.sp_Web_LayMatKhau TO r_WebApp;
GO

/* =====================================================================
   TỰ KIỂM TRA (rollback, không để lại dữ liệu)
   ===================================================================== */
BEGIN TRANSACTION;
BEGIN TRY
    DECLARE @Ma1 INT, @Ma2 INT, @SoDong INT, @Bat INT = 0;

    -- 1. SĐT mới: tạo khách + tài khoản
    EXEC dbo.sp_Web_DangKy N'Khách thử', '0999999901', NULL, 'PBKDF2$1$a$b', @Ma1 OUTPUT;
    IF NOT EXISTS (SELECT 1 FROM dbo.TaiKhoanWeb WHERE MaKH = @Ma1)
        THROW 50299, N'KT1 sai: chưa tạo tài khoản.', 1;

    -- (KT2 đăng ký trùng ở khối riêng bên dưới)
    -- 3. Khách tại quầy chưa có tài khoản: gắn tài khoản, không tạo khách mới
    DECLARE @MaQuay INT = (SELECT TOP (1) kh.MaKH FROM dbo.KhachHang kh
                           WHERE NOT EXISTS (SELECT 1 FROM dbo.TaiKhoanWeb t WHERE t.MaKH = kh.MaKH) AND kh.MaKH <> @Ma1);
    DECLARE @SdtQuay VARCHAR(15) = (SELECT SoDienThoai FROM dbo.KhachHang WHERE MaKH = @MaQuay);
    EXEC dbo.sp_Web_DangKy N'Tên bất kỳ', @SdtQuay, NULL, 'PBKDF2$1$a$b', @Ma2 OUTPUT;
    IF @Ma2 <> @MaQuay
        THROW 50299, N'KT3 sai: phải gắn vào khách sẵn có.', 1;

    -- 4. Lấy mật khẩu
    DECLARE @Kq TABLE (MaKH INT, HoTen NVARCHAR(100), MatKhauHash VARCHAR(200));
    INSERT @Kq EXEC dbo.sp_Web_LayMatKhau '0999999901';
    IF (SELECT COUNT(*) FROM @Kq) <> 1 THROW 50299, N'KT4 sai.', 1;

    ROLLBACK TRANSACTION;
    PRINT N'17_TaiKhoanWeb: tự kiểm tra 1, 3, 4 đạt.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH
GO

-- KT2: đăng ký trùng phải lỗi 50200 (chạy riêng vì lỗi rollback cả transaction)
BEGIN TRANSACTION;
DECLARE @M INT;
EXEC dbo.sp_Web_DangKy N'Khách thử', '0999999902', NULL, 'PBKDF2$1$a$b', @M OUTPUT;
BEGIN TRY
    EXEC dbo.sp_Web_DangKy N'Khách thử', '0999999902', NULL, 'PBKDF2$1$a$b', @M OUTPUT;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW 50299, N'KT2 sai: đăng ký trùng không báo lỗi.', 1;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 50200 THROW;
    PRINT N'17_TaiKhoanWeb: tự kiểm tra 2 đạt (đăng ký trùng bị chặn).';
END CATCH
GO
