/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 12: thêm 4 bảng Sale, CT_Sale, Coupon, HinhAnh (+ 3 trigger kiểm tra)
            và function F7 fn_GiaBanHienTai (giá có tính sale tại một thời điểm)
   Chạy sau file 05 (cần dữ liệu mẫu). Chạy lại được nhiều lần (DROP rồi tạo lại).
   Chạy lại file 01 (xóa CSDL) thì phải chạy lại file này.
   Giá sale được dùng ở: sp_BanHang (file 03, đơn giá khi lập hóa đơn) và website
   (file 11: danh sách sản phẩm, giỏ hàng). Ảnh được website dùng qua file 11.
   Coupon chưa được sp_BanHang nhận (vẫn chỉ nhận mã của KhuyenMai).
   Ca tự kiểm tra sp_BanHang cần file 03 bản có giá sale (lỗi 50299 nếu là bản cũ).

   Khác bảng KhuyenMai đã có:
     KhuyenMai  mã giảm trên CẢ hóa đơn, ai biết mã cũng dùng được (giới hạn số lượt).
     Sale       giảm giá theo TỪNG biến thể trong một khoảng thời gian, không cần mã.
                CT_Sale ghi giá sale của từng biến thể (MaSale, MaBT).
     Coupon     mã cấp riêng cho MỘT khách, dùng MỘT lần, giảm theo luật của
                một dòng KhuyenMai (loại giảm, giá trị, đơn tối thiểu, hạn dùng).
                Dùng rồi thì gắn MaHD + NgaySuDung.
     HinhAnh    ảnh sản phẩm, theo màu (các size cùng màu dùng chung ảnh).
                Mỗi sản phẩm tối đa một ảnh chính.

   BẢNG MÃ LỖI 502xx
   TR9  trg_CTSale_KiemTra    50201 giá sale không thấp hơn giá bán hiện tại
                              50202 một biến thể nằm trong hai đợt sale trùng thời gian
   TR10 trg_Coupon_KiemTra    50203 coupon dùng cho hóa đơn của khách khác
                              50204 hóa đơn không dùng khuyến mãi của coupon
                              50205 mã coupon trùng mã của bảng KhuyenMai
   TR11 trg_HinhAnh_KiemTra   50206 sản phẩm không có biến thể mang màu của ảnh
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;   -- bắt buộc cho filtered index
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.BienThe WHERE MaBT = 33) OR NOT EXISTS (SELECT 1 FROM dbo.KhuyenMai WHERE MaKM = 8)
BEGIN
    RAISERROR(N'Chưa có dữ liệu mẫu: chạy file 01 -> 05 trước.', 16, 1);
    SET NOEXEC ON;
END
GO

DROP TABLE IF EXISTS dbo.Coupon, dbo.HinhAnh, dbo.CT_Sale, dbo.Sale;
GO

/* =====================================================================
   1. SALE: Sale, CT_Sale
   ===================================================================== */
CREATE TABLE dbo.Sale (
    MaSale       INT IDENTITY(1,1) NOT NULL,
    TenSale      NVARCHAR(150)     NOT NULL,
    NgayBatDau   DATETIME2(0)      NOT NULL,
    NgayKetThuc  DATETIME2(0)      NOT NULL,
    TrangThai    BIT               NOT NULL CONSTRAINT DF_Sale_TrangThai DEFAULT (1),
    CONSTRAINT PK_Sale PRIMARY KEY (MaSale),
    CONSTRAINT UQ_Sale_TenSale UNIQUE (TenSale),
    CONSTRAINT CK_Sale_ThoiHan CHECK (NgayKetThuc > NgayBatDau)
);
GO

CREATE TABLE dbo.CT_Sale (
    MaSale   INT           NOT NULL,
    MaBT     INT           NOT NULL,
    GiaSale  DECIMAL(12,0) NOT NULL,  -- giá bán trong đợt sale; < BienThe.GiaBan (TR9)
    CONSTRAINT PK_CT_Sale PRIMARY KEY (MaSale, MaBT),
    -- như CT_PhieuNhap (mục 2.3): chi tiết không tồn tại khi không có đợt sale
    CONSTRAINT FK_CT_Sale_Sale FOREIGN KEY (MaSale) REFERENCES dbo.Sale (MaSale) ON DELETE CASCADE,
    CONSTRAINT FK_CT_Sale_BienThe FOREIGN KEY (MaBT) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT CK_CT_Sale_GiaSale CHECK (GiaSale > 0)
);
GO

/* =====================================================================
   2. COUPON: mã riêng cho một khách, dùng một lần
   ===================================================================== */
CREATE TABLE dbo.Coupon (
    MaCoupon    INT IDENTITY(1,1) NOT NULL,
    MaCode      VARCHAR(20)       NOT NULL,
    MaKM        INT               NOT NULL,  -- luật giảm và hạn dùng lấy từ KhuyenMai
    MaKH        INT               NOT NULL,  -- khách được cấp
    NgayPhat    DATETIME2(0)      NOT NULL CONSTRAINT DF_Coupon_NgayPhat DEFAULT (SYSDATETIME()),
    MaHD        INT               NULL,      -- hóa đơn đã dùng; NULL = chưa dùng
    NgaySuDung  DATETIME2(0)      NULL,
    CONSTRAINT PK_Coupon PRIMARY KEY (MaCoupon),
    CONSTRAINT UQ_Coupon_MaCode UNIQUE (MaCode),
    CONSTRAINT FK_Coupon_KhuyenMai FOREIGN KEY (MaKM) REFERENCES dbo.KhuyenMai (MaKM),
    CONSTRAINT FK_Coupon_KhachHang FOREIGN KEY (MaKH) REFERENCES dbo.KhachHang (MaKH),
    CONSTRAINT FK_Coupon_HoaDon FOREIGN KEY (MaHD) REFERENCES dbo.HoaDon (MaHD),
    -- đã dùng thì phải có cả hóa đơn lẫn ngày dùng
    CONSTRAINT CK_Coupon_DaDung CHECK ((MaHD IS NULL AND NgaySuDung IS NULL)
                                    OR (MaHD IS NOT NULL AND NgaySuDung IS NOT NULL))
);
GO

-- Một hóa đơn dùng tối đa một coupon
CREATE UNIQUE NONCLUSTERED INDEX UQ_Coupon_MaHD
    ON dbo.Coupon (MaHD) WHERE MaHD IS NOT NULL;
GO

/* =====================================================================
   3. HÌNH ẢNH SẢN PHẨM
   ===================================================================== */
CREATE TABLE dbo.HinhAnh (
    MaHA        INT IDENTITY(1,1) NOT NULL,
    MaSP        INT               NOT NULL,
    MaMau       INT               NULL,      -- NULL = ảnh chung của sản phẩm
    DuongDan    VARCHAR(300)      NOT NULL,  -- đường dẫn tương đối trong wwwroot hoặc URL
    ThuTu       TINYINT           NOT NULL CONSTRAINT DF_HinhAnh_ThuTu DEFAULT (1),
    LaAnhChinh  BIT               NOT NULL CONSTRAINT DF_HinhAnh_LaAnhChinh DEFAULT (0),
    CONSTRAINT PK_HinhAnh PRIMARY KEY (MaHA),
    CONSTRAINT FK_HinhAnh_SanPham FOREIGN KEY (MaSP) REFERENCES dbo.SanPham (MaSP),  -- sản phẩm chỉ xóa mềm
    CONSTRAINT FK_HinhAnh_MauSac FOREIGN KEY (MaMau) REFERENCES dbo.MauSac (MaMau),
    CONSTRAINT UQ_HinhAnh_DuongDan UNIQUE (DuongDan),
    CONSTRAINT CK_HinhAnh_DuongDan CHECK (LEN(DuongDan) > 0)
);
GO

-- Mỗi sản phẩm tối đa một ảnh chính
CREATE UNIQUE NONCLUSTERED INDEX UQ_HinhAnh_MaSP_AnhChinh
    ON dbo.HinhAnh (MaSP) WHERE LaAnhChinh = 1;
GO

/* =====================================================================
   4. TRIGGER (ràng buộc nhiều bảng, CHECK không làm được)
   ===================================================================== */
-- TR9. shortcut: chỉ kiểm khi thêm/sửa CT_Sale; đổi GiaBan hoặc ngày của Sale sau đó
-- không kiểm lại, nếu cần thì thêm kiểm tra tương tự vào trigger của BienThe và Sale.
CREATE OR ALTER TRIGGER dbo.trg_CTSale_KiemTra ON dbo.CT_Sale
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.BienThe AS bt ON bt.MaBT = i.MaBT
               WHERE i.GiaSale >= bt.GiaBan)
        THROW 50201, N'Giá sale phải thấp hơn giá bán hiện tại của biến thể.', 1;

    -- hai khoảng [a1, a2] và [b1, b2] giao nhau khi a1 < b2 và b1 < a2
    IF EXISTS (SELECT 1
               FROM inserted AS i
               JOIN dbo.Sale    AS s  ON s.MaSale = i.MaSale
               JOIN dbo.CT_Sale AS c  ON c.MaBT = i.MaBT AND c.MaSale <> i.MaSale
               JOIN dbo.Sale    AS s2 ON s2.MaSale = c.MaSale
               WHERE s.NgayBatDau < s2.NgayKetThuc AND s2.NgayBatDau < s.NgayKetThuc)
        THROW 50202, N'Biến thể đã nằm trong một đợt sale khác trùng thời gian.', 1;
END
GO

-- TR10. shortcut: thêm KhuyenMai trùng mã coupon có sẵn, hoặc sửa MaKH/MaKM của
-- HoaDon sau khi gắn coupon thì không bị chặn; cần thì kiểm thêm ở phía KhuyenMai/HoaDon.
CREATE OR ALTER TRIGGER dbo.trg_Coupon_KiemTra ON dbo.Coupon
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- sp_BanHang tìm mã trong KhuyenMai, trùng mã thì không biết là mã nào
    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.KhuyenMai AS km ON km.MaCode = i.MaCode)
        THROW 50205, N'Mã coupon trùng mã của bảng KhuyenMai.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.HoaDon AS hd ON hd.MaHD = i.MaHD
               WHERE hd.MaKH IS NULL OR hd.MaKH <> i.MaKH)
        THROW 50203, N'Coupon chỉ dùng cho hóa đơn của chính khách được cấp.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.HoaDon AS hd ON hd.MaHD = i.MaHD
               WHERE hd.MaKM IS NULL OR hd.MaKM <> i.MaKM)
        THROW 50204, N'Hóa đơn không dùng khuyến mãi của coupon này.', 1;
END
GO

-- TR11. Ảnh theo màu: sản phẩm phải có ít nhất một biến thể màu đó
CREATE OR ALTER TRIGGER dbo.trg_HinhAnh_KiemTra ON dbo.HinhAnh
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted AS i
               WHERE i.MaMau IS NOT NULL
                 AND NOT EXISTS (SELECT 1 FROM dbo.BienThe AS bt WHERE bt.MaSP = i.MaSP AND bt.MaMau = i.MaMau))
        THROW 50206, N'Sản phẩm không có biến thể mang màu của ảnh.', 1;
END
GO

/* =====================================================================
   F7. fn_GiaBanHienTai(@Ngay): giá bán của mọi biến thể tại thời điểm @Ngay
   Có đợt sale đang bật và còn hạn thì lấy giá sale thấp nhất, nhưng không cao hơn
   GiaBan (TR9 không kiểm lại khi GiaBan giảm sau đó). Website dùng hàm này (file 11);
   sp_BanHang (file 03) áp đúng quy tắc này khi lập hóa đơn.
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_GiaBanHienTai (@Ngay DATETIME2(0))
RETURNS TABLE
AS
RETURN
    SELECT bt.MaBT,
           bt.GiaBan                                              AS GiaGoc,
           IIF(x.GiaSale < bt.GiaBan, x.GiaSale, bt.GiaBan)       AS GiaHienTai,
           IIF(x.GiaSale < bt.GiaBan, x.TenSale, NULL)            AS TenSale
    FROM dbo.BienThe AS bt
    OUTER APPLY (SELECT TOP (1) c.GiaSale, s.TenSale
                 FROM dbo.CT_Sale AS c
                 JOIN dbo.Sale AS s ON s.MaSale = c.MaSale
                 WHERE c.MaBT = bt.MaBT AND s.TrangThai = 1
                   AND @Ngay BETWEEN s.NgayBatDau AND s.NgayKetThuc
                 ORDER BY c.GiaSale) AS x;
GO

/* =====================================================================
   5. DỮ LIỆU MẪU (một transaction)
   Giá sale tính từ GiaBan hiện tại, làm tròn nghìn đồng.
   Tại 01/12/2026: Black Friday đã hết, Sale cuối năm đang chạy, Sale Tết chưa bắt đầu.
   ===================================================================== */
SET XACT_ABORT ON;
BEGIN TRANSACTION;

    SET IDENTITY_INSERT dbo.Sale ON;
    INSERT dbo.Sale (MaSale, TenSale, NgayBatDau, NgayKetThuc) VALUES
        (1, N'Black Friday 2026', '2026-11-27T00:00:00', '2026-11-30T23:59:59'),
        (2, N'Sale cuối năm 2026', '2026-12-01T00:00:00', '2026-12-31T23:59:59'),
        (3, N'Sale Tết 2027',      '2027-01-20T00:00:00', '2027-02-10T23:59:59');
    SET IDENTITY_INSERT dbo.Sale OFF;

    -- BF: polo giảm 30%; cuối năm: áo thun giảm 20%, polo giảm 15%; Tết: đầm hoa nhí S hồng giảm 10%
    INSERT dbo.CT_Sale (MaSale, MaBT, GiaSale)
    SELECT 1, MaBT, ROUND(GiaBan * 0.70, -3) FROM dbo.BienThe WHERE MaBT IN (7, 8)
    UNION ALL
    SELECT 2, MaBT, ROUND(GiaBan * 0.80, -3) FROM dbo.BienThe WHERE MaBT BETWEEN 1 AND 6
    UNION ALL
    SELECT 2, MaBT, ROUND(GiaBan * 0.85, -3) FROM dbo.BienThe WHERE MaBT IN (7, 8)
    UNION ALL
    SELECT 3, MaBT, ROUND(GiaBan * 0.90, -3) FROM dbo.BienThe WHERE MaBT = 33;

    -- Coupon Giáng sinh (luật của NOEL2026) cho KH1..KH5, coupon freeship riêng cho KH3; chưa dùng
    INSERT dbo.Coupon (MaCode, MaKM, MaKH, NgayPhat)
    SELECT CONCAT('NOEL26-KH', FORMAT(MaKH, '0000')), 8, MaKH, '2026-12-01T08:00:00'
    FROM dbo.KhachHang WHERE MaKH BETWEEN 1 AND 5
    UNION ALL
    SELECT 'SHIP-KH0003', 2, 3, '2026-12-01T08:00:00';

    -- Một ảnh cho mỗi (sản phẩm, màu) có biến thể; ảnh màu nhỏ nhất là ảnh chính
    INSERT dbo.HinhAnh (MaSP, MaMau, DuongDan, ThuTu, LaAnhChinh)
    SELECT MaSP, MaMau,
           CONCAT('/images/sp', FORMAT(MaSP, '000'), '-m', FORMAT(MaMau, '00'), '.jpg'),
           ROW_NUMBER() OVER (PARTITION BY MaSP ORDER BY MaMau),
           IIF(ROW_NUMBER() OVER (PARTITION BY MaSP ORDER BY MaMau) = 1, 1, 0)
    FROM (SELECT DISTINCT MaSP, MaMau FROM dbo.BienThe) AS x;

COMMIT;
SET XACT_ABORT OFF;
GO

/* =====================================================================
   6. TỰ KIỂM TRA: mỗi ca chạy trong transaction rồi ROLLBACK, không để lại dữ liệu.
   Mong đợi = số lỗi (0 = chạy được; 547 = vi phạm CHECK; 2601 = trùng unique index)
   ===================================================================== */
DECLARE @Ca TABLE (STT INT IDENTITY PRIMARY KEY, KiemTra NVARCHAR(200), MongDoi INT, Lenh NVARCHAR(MAX), ThucTe INT NULL);
INSERT @Ca (KiemTra, MongDoi, Lenh) VALUES
    (N'TR9: giá sale bằng giá bán bị chặn', 50201,
     N'INSERT dbo.CT_Sale (MaSale, MaBT, GiaSale) SELECT 3, MaBT, GiaBan FROM dbo.BienThe WHERE MaBT = 1;'),
    (N'TR9: biến thể trong hai đợt sale trùng ngày bị chặn', 50202,
     N'INSERT dbo.Sale (TenSale, NgayBatDau, NgayKetThuc) VALUES (N''ZZTEST Noel'', ''2026-12-20'', ''2026-12-26'');
       INSERT dbo.CT_Sale (MaSale, MaBT, GiaSale) SELECT SCOPE_IDENTITY(), MaBT, GiaBan - 1000 FROM dbo.BienThe WHERE MaBT = 1;'),
    (N'TR9: cùng biến thể ở hai đợt KHÔNG trùng ngày thì được', 0,
     N'INSERT dbo.CT_Sale (MaSale, MaBT, GiaSale) SELECT 3, MaBT, GiaBan - 1000 FROM dbo.BienThe WHERE MaBT = 1;'),
    (N'TR10: mã coupon trùng mã KhuyenMai bị chặn', 50205,
     N'INSERT dbo.Coupon (MaCode, MaKM, MaKH) VALUES (''NOEL2026'', 8, 1);'),
    (N'CHECK: có MaHD mà thiếu NgaySuDung bị chặn', 547,
     N'UPDATE TOP (1) dbo.Coupon SET MaHD = (SELECT MIN(MaHD) FROM dbo.HoaDon);'),
    (N'TR10: dùng coupon cho hóa đơn của khách khác bị chặn', 50203,
     N'INSERT dbo.Coupon (MaCode, MaKM, MaKH, MaHD, NgaySuDung)
       SELECT TOP (1) ''ZZTEST_CP'', hd.MaKM, kh.MaKH, hd.MaHD, hd.NgayLap
       FROM dbo.HoaDon AS hd JOIN dbo.KhachHang AS kh ON kh.MaKH <> hd.MaKH
       WHERE hd.MaKM IS NOT NULL ORDER BY hd.MaHD;'),
    (N'TR10: hóa đơn dùng khuyến mãi khác coupon bị chặn', 50204,
     N'INSERT dbo.Coupon (MaCode, MaKM, MaKH, MaHD, NgaySuDung)
       SELECT TOP (1) ''ZZTEST_CP'', km.MaKM, hd.MaKH, hd.MaHD, hd.NgayLap
       FROM dbo.HoaDon AS hd JOIN dbo.KhuyenMai AS km ON km.MaKM <> hd.MaKM
       WHERE hd.MaKH IS NOT NULL ORDER BY hd.MaHD;'),
    (N'TR10: coupon đúng khách, đúng khuyến mãi thì được', 0,
     N'INSERT dbo.Coupon (MaCode, MaKM, MaKH, MaHD, NgaySuDung)
       SELECT TOP (1) ''ZZTEST_CP'', MaKM, MaKH, MaHD, NgayLap
       FROM dbo.HoaDon WHERE MaKM IS NOT NULL AND MaKH IS NOT NULL ORDER BY MaHD;'),
    (N'Index: sản phẩm có hai ảnh chính bị chặn', 2601,
     N'INSERT dbo.HinhAnh (MaSP, DuongDan, LaAnhChinh) VALUES (1, ''/images/zztest.jpg'', 1);'),
    (N'TR11: ảnh màu mà sản phẩm không có bị chặn', 50206,
     N'INSERT dbo.HinhAnh (MaSP, MaMau, DuongDan)
       SELECT TOP (1) 1, m.MaMau, ''/images/zztest.jpg'' FROM dbo.MauSac AS m
       WHERE NOT EXISTS (SELECT 1 FROM dbo.BienThe WHERE MaSP = 1 AND MaMau = m.MaMau);'),
    (N'sp_BanHang: MaBT 1 bán ngày 01/12/2026 theo giá sale, ngày 26/11/2026 theo giá gốc', 0,
     N'DECLARE @Ds dbo.KieuDanhSachHang, @HD1 INT, @HD2 INT;
       INSERT @Ds (MaBT, SoLuong) VALUES (1, 1);
       EXEC dbo.sp_BanHang @MaNV = 4, @DanhSach = @Ds, @NgayLap = ''2026-12-01T00:00:00'', @MaHD = @HD1 OUTPUT;
       EXEC dbo.sp_BanHang @MaNV = 4, @DanhSach = @Ds, @NgayLap = ''2026-11-26T10:00:00'', @MaHD = @HD2 OUTPUT;
       IF (SELECT DonGia FROM dbo.CT_HoaDon WHERE MaHD = @HD1) <> (SELECT GiaSale FROM dbo.CT_Sale WHERE MaSale = 2 AND MaBT = 1)
          OR (SELECT DonGia FROM dbo.CT_HoaDon WHERE MaHD = @HD2) <> (SELECT GiaBan FROM dbo.BienThe WHERE MaBT = 1)
           THROW 50299, N''sp_BanHang chưa áp giá sale (chạy lại file 03 bản mới)'', 1;');

DECLARE @i INT = 1, @Lenh NVARCHAR(MAX), @So INT;
WHILE @i <= (SELECT MAX(STT) FROM @Ca)
BEGIN
    SELECT @Lenh = Lenh FROM @Ca WHERE STT = @i;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC sys.sp_executesql @Lenh;
        SET @So = 0;
    END TRY
    BEGIN CATCH
        SET @So = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK;
    UPDATE @Ca SET ThucTe = @So WHERE STT = @i;
    SET @i += 1;
END

SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (
    SELECT STT, KiemTra, CAST(MongDoi AS NVARCHAR(20)), CAST(ThucTe AS NVARCHAR(20)) FROM @Ca
    UNION ALL
    SELECT 100, N'Số dòng Sale / CT_Sale / Coupon', N'3 / 11 / 6',
           CONCAT((SELECT COUNT(*) FROM dbo.Sale), N' / ', (SELECT COUNT(*) FROM dbo.CT_Sale), N' / ',
                  (SELECT COUNT(*) FROM dbo.Coupon))
    UNION ALL
    SELECT 101, N'Số ảnh = số cặp (sản phẩm, màu) có biến thể',
           CAST((SELECT COUNT(*) FROM (SELECT DISTINCT MaSP, MaMau FROM dbo.BienThe) AS x) AS NVARCHAR(20)),
           CAST((SELECT COUNT(*) FROM dbo.HinhAnh) AS NVARCHAR(20))
    UNION ALL
    SELECT 102, N'Mỗi sản phẩm có đúng một ảnh chính',
           CAST((SELECT COUNT(*) FROM dbo.SanPham WHERE MaSP IN (SELECT MaSP FROM dbo.BienThe)) AS NVARCHAR(20)),
           CAST((SELECT COUNT(*) FROM dbo.HinhAnh WHERE LaAnhChinh = 1) AS NVARCHAR(20))
    UNION ALL
    SELECT 103, N'Số biến thể đang sale lúc 15/12/2026', N'8',
           CAST((SELECT COUNT(*) FROM dbo.CT_Sale AS c JOIN dbo.Sale AS s ON s.MaSale = c.MaSale
                 WHERE s.TrangThai = 1 AND '2026-12-15' BETWEEN s.NgayBatDau AND s.NgayKetThuc) AS NVARCHAR(20))
    UNION ALL
    SELECT 104, N'F7: lúc 15/12/2026 có 8 biến thể giá hiện tại thấp hơn giá gốc', N'8',
           CAST((SELECT COUNT(*) FROM dbo.fn_GiaBanHienTai('2026-12-15') WHERE GiaHienTai < GiaGoc) AS NVARCHAR(20))
    UNION ALL
    SELECT 105, N'F7: MaBT 7 lúc 28/11/2026 theo Black Friday (giảm 30%)',
           CONCAT(N'Black Friday 2026: ', (SELECT CAST(ROUND(GiaBan * 0.70, -3) AS DECIMAL(12,0)) FROM dbo.BienThe WHERE MaBT = 7)),
           (SELECT CONCAT(TenSale, N': ', GiaHienTai) FROM dbo.fn_GiaBanHienTai('2026-11-28') WHERE MaBT = 7)
    UNION ALL
    SELECT 106, N'F7: lúc 15/01/2027 (giữa hai đợt) không biến thể nào được giảm', N'0',
           CAST((SELECT COUNT(*) FROM dbo.fn_GiaBanHienTai('2027-01-15') WHERE GiaHienTai < GiaGoc) AS NVARCHAR(20))
) AS v (STT, [Kiểm tra], [Mong đợi], [Thực tế])
ORDER BY STT;
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu điều kiện chạy không đạt
GO
