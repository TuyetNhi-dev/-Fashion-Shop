/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 26: chatbot tư vấn "Quýt" - tìm sản phẩm theo điều kiện AI rút ra và nhật ký câu hỏi
   Chạy sau file 22. Chạy lại được nhiều lần (bảng nhật ký giữ dữ liệu cũ).
   Chạy lại file 09 hoặc 11 thì phải chạy lại file này để cấp lại quyền.

   AI KHÔNG viết SQL và KHÔNG nối vào CSDL: nó chỉ trả điều kiện lọc (danh mục, màu, size, giá...),
   backend kiểm tra rồi truyền vào sp_Web_TimSanPhamAI dưới dạng tham số.
   Role r_WebApp chỉ có EXECUTE hai procedure và SELECT view tên danh mục, màu, size; không đọc được
   bảng nhật ký.

   BẢNG MÃ LỖI 509xx
     50901 số kết quả ngoài 1..10     50902 khoảng giá sai (âm, hoặc giá từ > giá đến)
     50903 câu hỏi trống
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF DATABASE_PRINCIPAL_ID(N'r_WebApp') IS NULL OR OBJECT_ID(N'dbo.vw_Web_SanPham') IS NULL
BEGIN
    RAISERROR(N'Chưa có role r_WebApp hoặc view vw_Web_SanPham: chạy file 09 và 11 trước.', 16, 1);
    SET NOEXEC ON;
END
GO

/* =====================================================================
   BẢNG AI_NhatKyChat: mỗi câu hỏi một dòng. Không lưu MaKH: báo cáo nhu cầu không cần biết ai hỏi.
   SoKetQua = số mẫu khớp ĐÚNG mọi điều kiện (trước khi nới điều kiện); NULL khi không phải câu tìm hàng.
   ===================================================================== */
IF OBJECT_ID(N'dbo.AI_NhatKyChat', N'U') IS NULL
CREATE TABLE dbo.AI_NhatKyChat
(
    MaNK        INT IDENTITY(1,1) NOT NULL,
    ThoiDiem    DATETIME2(0)      NOT NULL CONSTRAINT DF_AI_NhatKyChat_ThoiDiem DEFAULT (SYSDATETIME()),
    CauHoi      NVARCHAR(300)     NOT NULL,
    YDinh       VARCHAR(12)       NOT NULL,
    DanhMuc     NVARCHAR(100)     NULL,
    TuKhoa      NVARCHAR(100)     NULL,
    Mau         NVARCHAR(50)      NULL,
    KichCo      VARCHAR(10)       NULL,
    DoiTuong    NVARCHAR(10)      NULL,
    GiaTu       DECIMAL(12,0)     NULL,
    GiaDen      DECIMAL(12,0)     NULL,
    SoKetQua    INT               NULL,
    DuPhong     BIT               NOT NULL CONSTRAINT DF_AI_NhatKyChat_DuPhong DEFAULT (0),  -- 1 = AI lỗi, đã dùng tìm kiếm thường
    ThoiGianMs  INT               NOT NULL,
    CONSTRAINT PK_AI_NhatKyChat PRIMARY KEY (MaNK),
    CONSTRAINT CK_AI_NhatKyChat_YDinh CHECK (YDinh IN ('TIMHANG', 'CHINHSACH', 'KHAC')),
    CONSTRAINT CK_AI_NhatKyChat_So CHECK (ThoiGianMs >= 0 AND (SoKetQua IS NULL OR SoKetQua >= 0))
);
GO

/* =====================================================================
   sp_Web_TimSanPhamAI: tối đa @Top MẪU đang bán, còn hàng, khớp mọi điều kiện khác NULL
   Mỗi mẫu một dòng = màu/size rẻ nhất khớp điều kiện. @DanhMuc nhận cả danh mục cha
   (N'Áo' gồm áo thun, sơ mi, khoác, len) nhờ CTE đệ quy trên cây DanhMuc.
   @DoiTuong 'Nam'/'Nữ' lấy cả hàng Unisex. Giá là giá khách trả (đã tính sale).
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_TimSanPhamAI
    @DanhMuc   NVARCHAR(100) = NULL,
    @TuKhoa    NVARCHAR(100) = NULL,
    @Mau       NVARCHAR(50)  = NULL,
    @KichCo    VARCHAR(10)   = NULL,
    @DoiTuong  NVARCHAR(10)  = NULL,
    @GiaTu     DECIMAL(12,0) = NULL,
    @GiaDen    DECIMAL(12,0) = NULL,
    @ChiSale   BIT           = 0,
    @Top       INT           = 4
AS
BEGIN
    SET NOCOUNT ON;
    IF @Top IS NULL OR @Top NOT BETWEEN 1 AND 10
        THROW 50901, N'Số kết quả phải từ 1 đến 10.', 1;
    IF @GiaTu < 0 OR @GiaDen < 0 OR @GiaTu > @GiaDen
        THROW 50902, N'Khoảng giá không hợp lệ.', 1;

    WITH Cay AS (
        SELECT MaDM FROM dbo.DanhMuc WHERE TenDM = @DanhMuc
        UNION ALL
        SELECT con.MaDM FROM dbo.DanhMuc AS con JOIN Cay ON con.MaDMCha = Cay.MaDM
    ),
    Khop AS (
        SELECT v.MaSPDaiDien, v.MaSP, v.TenSP, v.TenDM, v.TenTH, v.TenMau, v.TenKichCo,
               v.GiaBan, v.GiaHienTai, v.TenSale, v.SoLuongTon, v.DuongDanAnh,
               ROW_NUMBER() OVER (PARTITION BY v.MaSPDaiDien ORDER BY v.GiaHienTai, v.ThuTuKichCo, v.MaSP) AS Hang
        FROM dbo.vw_Web_SanPham AS v
        JOIN dbo.SanPham        AS sp ON sp.MaSP = v.MaSP
        WHERE v.DangKinhDoanh = 1 AND v.SoLuongTon > 0
          AND (@DanhMuc  IS NULL OR sp.MaDM IN (SELECT MaDM FROM Cay))
          AND (@TuKhoa   IS NULL OR CHARINDEX(@TuKhoa, CONCAT(v.TenSP, N' ', v.TenTH, N' ', sp.ChatLieu, N' ', sp.MoTa)) > 0)
          AND (@Mau      IS NULL OR v.TenMau = @Mau)
          AND (@KichCo   IS NULL OR v.TenKichCo = @KichCo)
          AND (@DoiTuong IS NULL OR sp.DoiTuong IN (@DoiTuong, N'Unisex'))
          AND (@GiaTu    IS NULL OR v.GiaHienTai >= @GiaTu)
          AND (@GiaDen   IS NULL OR v.GiaHienTai <= @GiaDen)
          AND (ISNULL(@ChiSale, 0) = 0 OR v.GiaHienTai < v.GiaBan)
    )
    SELECT TOP (@Top) MaSPDaiDien, MaSP, TenSP, TenDM, TenTH, TenMau, TenKichCo,
           GiaBan, GiaHienTai, TenSale, SoLuongTon, DuongDanAnh
    FROM Khop
    WHERE Hang = 1
    ORDER BY GiaHienTai, MaSPDaiDien
    OPTION (RECOMPILE);   -- mỗi lần gọi một bộ điều kiện khác nhau, không dùng lại plan cũ
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Web_GhiNhatKyChat
    @CauHoi NVARCHAR(300), @YDinh VARCHAR(12),
    @DanhMuc NVARCHAR(100) = NULL, @TuKhoa NVARCHAR(100) = NULL, @Mau NVARCHAR(50) = NULL,
    @KichCo VARCHAR(10) = NULL, @DoiTuong NVARCHAR(10) = NULL,
    @GiaTu DECIMAL(12,0) = NULL, @GiaDen DECIMAL(12,0) = NULL,
    @SoKetQua INT = NULL, @DuPhong BIT = 0, @ThoiGianMs INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NULLIF(LTRIM(RTRIM(@CauHoi)), N'') IS NULL
        THROW 50903, N'Câu hỏi không được trống.', 1;
    INSERT dbo.AI_NhatKyChat (CauHoi, YDinh, DanhMuc, TuKhoa, Mau, KichCo, DoiTuong, GiaTu, GiaDen, SoKetQua, DuPhong, ThoiGianMs)
    VALUES (@CauHoi, @YDinh, @DanhMuc, @TuKhoa, @Mau, @KichCo, @DoiTuong, @GiaTu, @GiaDen, @SoKetQua, @DuPhong, @ThoiGianMs);
END
GO

/* vw_AI_NhuCauChuaCo: khách tìm mà shop không có món nào khớp, gộp theo điều kiện (trang quản trị) */
CREATE OR ALTER VIEW dbo.vw_AI_NhuCauChuaCo
AS
SELECT DanhMuc, TuKhoa, Mau, KichCo, GiaDen, COUNT(*) AS SoLuotHoi, MAX(ThoiDiem) AS LanCuoi
FROM dbo.AI_NhatKyChat
WHERE YDinh = 'TIMHANG' AND SoKetQua = 0 AND DuPhong = 0
GROUP BY DanhMuc, TuKhoa, Mau, KichCo, GiaDen;
GO

/* vw_Web_DieuKienLoc: tên danh mục (cả cha lẫn con), màu, size để AI chọn đúng tên có trong CSDL */
CREATE OR ALTER VIEW dbo.vw_Web_DieuKienLoc
AS
SELECT 'DANHMUC' AS Loai, TenDM AS Ten FROM dbo.DanhMuc
UNION ALL SELECT 'MAU', TenMau FROM dbo.MauSac
UNION ALL SELECT 'SIZE', CAST(TenKichCo AS NVARCHAR(100)) FROM dbo.KichCo;
GO

GRANT EXECUTE ON dbo.sp_Web_TimSanPhamAI  TO r_WebApp;
GRANT EXECUTE ON dbo.sp_Web_GhiNhatKyChat TO r_WebApp;
GRANT SELECT  ON dbo.vw_Web_DieuKienLoc   TO r_WebApp;
GO

/* =====================================================================
   TỰ KIỂM TRA: không để lại dòng nhật ký nào (ROLLBACK)
   ===================================================================== */
DECLARE @KQ TABLE (STT INT, KiemTra NVARCHAR(200), KetQua NVARCHAR(10));
DECLARE @T TABLE (MaSPDaiDien INT, MaSP INT, TenSP NVARCHAR(150), TenDM NVARCHAR(100), TenTH NVARCHAR(100), TenMau NVARCHAR(50),
                  TenKichCo VARCHAR(10), GiaBan DECIMAL(12,0), GiaHienTai DECIMAL(12,0), TenSale NVARCHAR(150), SoLuongTon INT, DuongDanAnh NVARCHAR(400));
DECLARE @Dung INT, @n INT;

-- KT1: danh mục cha + size + giá: mọi dòng đúng điều kiện, đủ số mẫu so với đếm trực tiếp
INSERT @T EXEC dbo.sp_Web_TimSanPhamAI @DanhMuc = N'Áo', @KichCo = 'M', @GiaDen = 400000, @Top = 10;
SELECT @Dung = COUNT(DISTINCT v.MaSPDaiDien)
FROM dbo.vw_Web_SanPham v JOIN dbo.DanhMuc d ON d.TenDM = v.TenDM
LEFT JOIN dbo.DanhMuc cha ON cha.MaDM = d.MaDMCha
WHERE v.DangKinhDoanh = 1 AND v.SoLuongTon > 0 AND v.TenKichCo = 'M' AND v.GiaHienTai <= 400000 AND N'Áo' IN (d.TenDM, cha.TenDM);
INSERT @KQ VALUES (1, N'Danh mục cha, size, giá: đúng điều kiện và đủ mẫu',
    IIF((SELECT COUNT(*) FROM @T) = IIF(@Dung > 10, 10, @Dung)
        AND NOT EXISTS (SELECT 1 FROM @T WHERE TenKichCo <> 'M' OR GiaHienTai > 400000 OR SoLuongTon <= 0)
        AND NOT EXISTS (SELECT 1 FROM @T GROUP BY MaSPDaiDien HAVING COUNT(*) > 1), N'Đạt', N'SAI'));

-- KT2: chuỗi kiểu SQL injection chỉ là dữ liệu: 0 dòng, bảng còn nguyên
DELETE @T;
INSERT @T EXEC dbo.sp_Web_TimSanPhamAI @TuKhoa = N'''; DROP TABLE dbo.SanPham; --';
INSERT @KQ VALUES (2, N'Chuỗi injection không chạy, trả 0 dòng',
    IIF(NOT EXISTS (SELECT 1 FROM @T) AND OBJECT_ID(N'dbo.SanPham') IS NOT NULL, N'Đạt', N'SAI'));

-- KT3, KT4: tham số sai bị chặn
BEGIN TRY EXEC dbo.sp_Web_TimSanPhamAI @Top = 0; INSERT @KQ VALUES (3, N'Chặn @Top = 0', N'SAI'); END TRY
BEGIN CATCH INSERT @KQ VALUES (3, N'Chặn @Top = 0', IIF(ERROR_NUMBER() = 50901, N'Đạt', N'SAI')); END CATCH;
BEGIN TRY EXEC dbo.sp_Web_TimSanPhamAI @GiaTu = 500000, @GiaDen = 100000; INSERT @KQ VALUES (4, N'Chặn giá từ > giá đến', N'SAI'); END TRY
BEGIN CATCH INSERT @KQ VALUES (4, N'Chặn giá từ > giá đến', IIF(ERROR_NUMBER() = 50902, N'Đạt', N'SAI')); END CATCH;

-- KT5, KT6: web.shop đọc được view, chạy được procedure, ghi được nhật ký qua procedure nhưng không đọc được bảng
BEGIN TRY
    BEGIN TRANSACTION;
    EXECUTE AS USER = 'web.shop';
    SELECT @n = COUNT(*) FROM dbo.vw_Web_DieuKienLoc;
    INSERT @T EXEC dbo.sp_Web_TimSanPhamAI @Top = 1;
    EXEC dbo.sp_Web_GhiNhatKyChat @CauHoi = N'ZZTEST', @YDinh = 'TIMHANG', @Mau = N'Tím', @SoKetQua = 0, @ThoiGianMs = 1;
    REVERT;
    SELECT @n = COUNT(*) FROM dbo.vw_AI_NhuCauChuaCo WHERE Mau = N'Tím';
    ROLLBACK;
    INSERT @KQ VALUES (5, N'web.shop đọc view lọc, tìm hàng, ghi nhật ký qua procedure', IIF(@n >= 1, N'Đạt', N'SAI'));
END TRY
BEGIN CATCH
    IF USER_NAME() = 'web.shop' REVERT;
    IF @@TRANCOUNT > 0 ROLLBACK;
    INSERT @KQ VALUES (5, N'web.shop đọc view lọc, tìm hàng, ghi nhật ký qua procedure', N'SAI');
END CATCH;
BEGIN TRY
    EXECUTE AS USER = 'web.shop';
    SELECT @n = COUNT(*) FROM dbo.AI_NhatKyChat;
    REVERT;
    INSERT @KQ VALUES (6, N'web.shop không đọc được bảng nhật ký', N'SAI');
END TRY
BEGIN CATCH
    IF USER_NAME() = 'web.shop' REVERT;
    INSERT @KQ VALUES (6, N'web.shop không đọc được bảng nhật ký', IIF(ERROR_NUMBER() = 229, N'Đạt', N'SAI'));
END CATCH;

SELECT STT, KiemTra, KetQua FROM @KQ ORDER BY STT;
IF EXISTS (SELECT 1 FROM @KQ WHERE KetQua <> N'Đạt') THROW 50999, N'26: có ca tự kiểm tra SAI.', 1;
PRINT N'26_AI_ChatTuVan: tự kiểm tra đạt.';
GO
SET NOEXEC OFF;
GO
