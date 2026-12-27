/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 24: kiểm chứng ràng buộc toàn vẹn (RBTV) của thiết kế hiện tại
   (SanPham = một màu × một size; hóa đơn lập từ giỏ: HoaDon.MaGH 1–1 GioHang;
    giỏ DANGMUA / DANGLAP / DADATHANG / DABO; phiếu đổi trả gắn với giỏ).

   Chạy sau file 01..23. Chạy lại được nhiều lần, không để lại dữ liệu:
   mỗi ca BEGIN TRANSACTION -> câu lệnh vi phạm -> ROLLBACK; cuối file so "vân tay"
   mọi bảng (số dòng + CHECKSUM_AGG) và đặt lại IDENTITY mà các ca đã cấp.

   7 loại RBTV (nội dung, ký hiệu hình thức, bối cảnh, bảng tầm ảnh hưởng: design/RBTV.md)
     1. Miền giá trị                       R1.1 .. R1.5
     2. Liên bộ                            R2.1 .. R2.4
     3. Liên thuộc tính trên 1 quan hệ     R3.1 .. R3.4
     4. Tồn tại (khóa ngoại)               R4.1 .. R4.4
     5. Liên thuộc tính liên quan hệ       R5.1 .. R5.5
     6. Thuộc tính tổng hợp                R6.1 .. R6.5  (thêm truy vấn đối chiếu: 0 dòng lệch)
     7. Do chu trình                       R7.1 .. R7.4

   Một RBTV "Đạt" khi câu lệnh vi phạm bị chặn đúng mã lỗi (và đúng tên ràng buộc với
   lỗi 547 / 2627 / 2601), và với loại 6 thì truy vấn đối chiếu ra 0 dòng lệch.
   "Bỏ qua" khi CSDL không có dữ liệu phù hợp để dựng ca vi phạm.

   Mã lỗi hay gặp: 547 vi phạm CHECK / FOREIGN KEY; 2627 trùng UNIQUE constraint;
   2601 trùng unique index; 229/230 không có quyền; 501xx trigger file 04; 502xx file 12;
   505xx file 15.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;   -- bắt buộc khi ghi vào bảng có filtered index
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;          -- lỗi bất kỳ hủy transaction của ca, CATCH chỉ việc ghi kết quả
GO

USE QLShopThoiTrang;
GO

IF @@TRANCOUNT > 0
BEGIN
    RAISERROR(N'Đang có transaction mở. COMMIT hoặc ROLLBACK trước khi chạy file 24 (mỗi ca tự ROLLBACK).', 16, 1);
    SET NOEXEC ON;
END
GO

DROP TABLE IF EXISTS #RBTV, #VanTay, #Ident;
DROP PROCEDURE IF EXISTS #Ghi;
GO

CREATE TABLE #RBTV (
    Thu      INT IDENTITY(1,1) PRIMARY KEY,
    Ma       VARCHAR(5)     NOT NULL UNIQUE,
    Loai     TINYINT        NOT NULL,
    NoiDung  NVARCHAR(300)  NOT NULL,
    Bang     NVARCHAR(200)  NOT NULL,
    CaiDat   NVARCHAR(400)  NOT NULL,
    Ca       NVARCHAR(400)  NULL,       -- câu lệnh vi phạm đã thử
    MongDoi  NVARCHAR(200)  NULL,
    ThucTe   NVARCHAR(2500) NULL,
    Dat      BIT            NULL        -- NULL = bỏ qua / chưa chạy
);

CREATE TABLE #VanTay (
    Lan      TINYINT  NOT NULL,   -- 1 = trước, 2 = sau
    Bang     SYSNAME  NOT NULL,
    SoDong   BIGINT   NOT NULL,
    KiemTra  INT      NULL,
    PRIMARY KEY (Lan, Bang)
);

CREATE TABLE #Ident (
    Bang    SYSNAME        NOT NULL PRIMARY KEY,
    Cot     SYSNAME        NOT NULL,
    GiaTri  NUMERIC(38,0)  NOT NULL
);

INSERT #RBTV (Ma, Loai, NoiDung, Bang, CaiDat) VALUES
-- (1) MIỀN GIÁ TRỊ
('R1.1', 1, N'Giá bán sản phẩm lớn hơn 0',
            N'SanPham', N'CHECK CK_SanPham_GiaBan; sp_CapNhatGiaBan (50051)'),
('R1.2', 1, N'Tồn kho không âm',
            N'SanPham', N'CHECK CK_SanPham_SoLuongTon; TR1/TR2/TR5 trừ tồn có điều kiện (50101, 50103, 50106)'),
('R1.3', 1, N'Số lượng một dòng giỏ / hóa đơn từ 1 đến 20',
            N'CT_GioHang', N'CHECK CK_CT_GioHang_SoLuong (bổ sung <= 20, file 01); sp_ThemVaoGioHang (50084, bổ sung)'),
('R1.4', 1, N'Khuyến mãi (và đợt sale) bắt đầu trước khi kết thúc',
            N'KhuyenMai, Sale', N'CHECK CK_KhuyenMai_ThoiHan, CK_Sale_ThoiHan'),
('R1.5', 1, N'Trạng thái giỏ thuộc {DANGMUA, DANGLAP, DADATHANG, DABO}',
            N'GioHang', N'CHECK CK_GioHang_TrangThai'),
-- (2) LIÊN BỘ
('R2.1', 2, N'Mã SKU không trùng',
            N'SanPham', N'UNIQUE UQ_SanPham_SKU'),
('R2.2', 2, N'Không có hai sản phẩm cùng tên, thương hiệu, màu, size',
            N'SanPham', N'UNIQUE UQ_SanPham_Ten_TH_Mau_KichCo'),
('R2.3', 2, N'Mỗi khách tối đa một giỏ DANGMUA',
            N'GioHang', N'Filtered unique index UQ_GioHang_MaKH_DangMua (WHERE TrangThai = ''DANGMUA'')'),
('R2.4', 2, N'Mỗi giỏ sinh tối đa một hóa đơn (HoaDon.MaGH không trùng)',
            N'HoaDon', N'UNIQUE UQ_HoaDon_MaGH; TR7 cấm đổi MaGH (50114)'),
-- (3) LIÊN THUỘC TÍNH TRÊN 1 QUAN HỆ
('R3.1', 3, N'ThanhTien = TongTienHang - GiamGiaKM - GiamGiaTV - DiemSuDung*1000 và >= 0',
            N'HoaDon', N'Cột tính toán HoaDon.ThanhTien (PERSISTED); CHECK CK_HoaDon_ThanhTien'),
('R3.2', 3, N'Thanh toán khác tiền mặt thì có mã giao dịch, tiền mặt thì không',
            N'HoaDon', N'CHECK CK_HoaDon_MaGiaoDich; sp_BanHang (50018)'),
('R3.3', 3, N'Hóa đơn tại quầy phải có thu ngân (MaNV)',
            N'HoaDon', N'CHECK CK_HoaDon_TaiQuayCoThuNgan; sp_BanHang (50011)'),
('R3.4', 3, N'Phiếu đổi (DOI) không hoàn tiền',
            N'PhieuDoiTra', N'CHECK CK_PhieuDoiTra_DoiKhongHoan'),
-- (4) TỒN TẠI (KHÓA NGOẠI)
('R4.1', 4, N'Dòng giỏ tham chiếu sản phẩm có thật',
            N'CT_GioHang, SanPham', N'FOREIGN KEY FK_CT_GioHang_SanPham'),
('R4.2', 4, N'Hóa đơn tham chiếu giỏ hàng có thật',
            N'HoaDon, GioHang', N'FOREIGN KEY FK_HoaDon_GioHang'),
('R4.3', 4, N'Phiếu đổi trả tham chiếu giỏ hàng có thật',
            N'PhieuDoiTra, GioHang', N'FOREIGN KEY FK_PhieuDoiTra_GioHang'),
('R4.4', 4, N'Không xóa giỏ còn dòng hàng',
            N'CT_GioHang, GioHang', N'FOREIGN KEY FK_CT_GioHang_GioHang (NO ACTION)'),
-- (5) LIÊN THUỘC TÍNH LIÊN QUAN HỆ
('R5.1', 5, N'Giá nhập thấp hơn giá bán (lúc nhập)',
            N'CT_PhieuNhap, SanPham', N'sp_NhapHang (50024); TR2 trg_CTPhieuNhap_TonKho (50118, bổ sung)'),
('R5.2', 5, N'Giá sale thấp hơn giá bán (lúc lập đợt sale)',
            N'CT_Sale, SanPham', N'TR11 trg_CTSale_KiemTra (50201)'),
('R5.3', 5, N'Ngày đổi trả trong 30 ngày (lịch) kể từ ngày lập hóa đơn của giỏ',
            N'PhieuDoiTra, HoaDon', N'sp_DoiTraHang (50037, 50039); TR19 trg_PhieuDoiTra_KiemTra (50119, bổ sung); TR7 cấm sửa NgayLap (50114, bổ sung)'),
('R5.4', 5, N'Đơn ONLINE phải có khách (GioHang.MaKH)',
            N'HoaDon, GioHang', N'TR1 (50113); TR7 cấm sửa KenhBan, MaGH (50114, bổ sung KenhBan); TR10 (50117); sp_BanHang (50011)'),
('R5.5', 5, N'Khách lẻ (giỏ không có MaKH) không dùng/tích điểm, không giảm giá thành viên',
            N'HoaDon, GioHang', N'TR1 (50113); TR7 cấm sửa điểm, giảm giá (50114, bổ sung); TR10 (50117); sp_BanHang (50016)'),
-- (6) THUỘC TÍNH TỔNG HỢP
('R6.1', 6, N'HoaDon.TongTienHang = SUM(CT_GioHang.ThanhTien) của giỏ',
            N'HoaDon, CT_GioHang', N'TR1 (50112); TR7 cấm sửa TongTienHang, MaGH (50114); TR9 khóa dòng giỏ (50115)'),
('R6.2', 6, N'PhieuNhap.TongTien = SUM(SoLuong * DonGiaNhap)',
            N'PhieuNhap, CT_PhieuNhap', N'TR2 tính lại; TR17 trg_PhieuNhap_CongNo cấm sửa tay (50505, bổ sung)'),
('R6.3', 6, N'SoLuongTon = nhập - bán + trả - đổi ra ± kiểm kê đã chốt',
            N'SanPham, CT_PhieuNhap, CT_GioHang, HoaDon, CT_DoiTra, CT_KiemKe, PhieuKiemKe',
            N'TR1, TR2, TR5, TR7, TR14 cập nhật tồn; TR6, TR9 khóa chứng từ; TR3 sản phẩm mới tồn 0 (50122, bổ sung); quyền cột file 09'),
('R6.4', 6, N'KhachHang.TongChiTieu = SUM(ThanhTien HĐ HOANTHANH) - SUM(tiền hoàn phiếu TRA)',
            N'KhachHang, HoaDon, GioHang, PhieuDoiTra', N'sp_BanHang cộng; TR7 trừ khi hủy, cấm hủy HĐ đã đổi trả (50111); sp_DoiTraHang trừ tiền hoàn; TR10 (50117)'),
('R6.5', 6, N'PhieuDoiTra.TongTienHoan = SUM(SoLuong * DonGiaHoan)',
            N'PhieuDoiTra, CT_DoiTra', N'TR5 tính; TR6 khóa chi tiết (50109); TR19 cấm sửa tay (50121, bổ sung)'),
-- (7) DO CHU TRÌNH
('R7.1', 7, N'Coupon dùng cho hóa đơn phải của đúng khách sở hữu giỏ của hóa đơn',
            N'Coupon, HoaDon, GioHang, KhachHang', N'TR12 trg_Coupon_KiemTra (50203); TR7 cấm đổi MaGH (50114); TR10 cấm đổi khách (50117)'),
('R7.2', 7, N'Hàng trả nằm trong dòng giỏ của giỏ ghi trên phiếu đổi trả',
            N'CT_DoiTra, PhieuDoiTra, GioHang, CT_GioHang', N'TR5 (50104); TR6 (50109); TR19 cấm đổi MaGH (50120, bổ sung); TR9 (50115)'),
('R7.3', 7, N'Dòng giỏ của giỏ đã thành hóa đơn không được thêm/sửa/xóa',
            N'CT_GioHang, GioHang, HoaDon', N'TR9 trg_CTGioHang_KhoaGio (50115); TR7 cấm xóa HĐ, đổi MaGH (50114)'),
('R7.4', 7, N'Phiếu đổi trả chỉ lập cho giỏ đã thành hóa đơn chưa hủy',
            N'PhieuDoiTra, GioHang, HoaDon', N'TR19 (50108, bổ sung); TR5 (50108); TR7 cấm hủy HĐ đã có phiếu (50111); sp_DoiTraHang (50032)');
GO

-- Ghi kết quả một ca. @MongDoi2: mã thay thế (2627/2601, 229/230). @TenRB: tên ràng buộc phải có trong thông báo.
CREATE PROCEDURE #Ghi
    @Ma       VARCHAR(5),
    @Ca       NVARCHAR(400),
    @MongDoi  INT,
    @MongDoi2 INT            = NULL,
    @TenRB    SYSNAME        = NULL,
    @So       INT,
    @Msg      NVARCHAR(2048),
    @Lech     INT            = NULL,   -- loại 6: số dòng lệch của truy vấn đối chiếu
    @BoQua    NVARCHAR(200)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- tham số của proc tạm mang collation tempdb (Latin1), khác CSDL (Vietnamese): ép về một collation
    UPDATE #RBTV
    SET Ca      = @Ca COLLATE Vietnamese_CI_AS,
        MongDoi = CONCAT(@MongDoi, IIF(@MongDoi2 IS NULL, N'', CONCAT(N'/', @MongDoi2)),
                         IIF(@TenRB COLLATE Vietnamese_CI_AS IS NULL, N'', N' ' + @TenRB COLLATE Vietnamese_CI_AS), IIF(Loai = 6, N'; đối chiếu 0 dòng lệch', N'')),
        ThucTe  = COALESCE(N'Bỏ qua: ' + @BoQua COLLATE Vietnamese_CI_AS,
                           CONCAT(IIF(@So IS NULL, N'KHÔNG bị chặn', CONCAT(@So, N': ', @Msg COLLATE Vietnamese_CI_AS)),
                                  IIF(@Lech IS NULL, N'', CONCAT(N' | đối chiếu: ', @Lech, N' dòng lệch')))),
        Dat     = CASE WHEN @BoQua COLLATE Vietnamese_CI_AS IS NOT NULL THEN NULL
                       WHEN @So IN (@MongDoi, ISNULL(@MongDoi2, @MongDoi))
                            AND (@TenRB COLLATE Vietnamese_CI_AS IS NULL OR @Msg COLLATE Vietnamese_CI_AS LIKE N'%' + @TenRB COLLATE Vietnamese_CI_AS + N'%')
                            AND (Loai <> 6 OR @Lech = 0) THEN 1
                       ELSE 0 END
    WHERE Ma = @Ma;
END
GO

-- Vân tay trước khi chạy + IDENTITY đang dùng
DECLARE @Sql NVARCHAR(MAX);
SELECT @Sql = STRING_AGG(CAST(
           N'INSERT #VanTay (Lan, Bang, SoDong, KiemTra) SELECT @Lan, N''' + t.name + N''', COUNT_BIG(*), '
         + N'CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM dbo.' + QUOTENAME(t.name) + N';'
         AS NVARCHAR(MAX)), NCHAR(10))
FROM sys.tables AS t
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo');
EXEC sys.sp_executesql @Sql, N'@Lan TINYINT', @Lan = 1;

INSERT #Ident (Bang, Cot, GiaTri)
SELECT t.name, ic.name, CAST(IDENT_CURRENT(N'dbo.' + t.name) AS NUMERIC(38,0))
FROM sys.identity_columns AS ic
JOIN sys.tables AS t ON t.object_id = ic.object_id
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo') AND ic.last_value IS NOT NULL;
GO

/* =====================================================================
   (1) MIỀN GIÁ TRỊ
   ===================================================================== */
-- R1.1 GiaBan = 0
DECLARE @So INT, @Msg NVARCHAR(2048), @SP INT;
SELECT TOP (1) @SP = MaSP FROM dbo.SanPham ORDER BY MaSP;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.SanPham SET GiaBan = 0 WHERE MaSP = @SP;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
EXEC #Ghi 'R1.1', N'UPDATE SanPham SET GiaBan = 0', 547, NULL, N'CK_SanPham_GiaBan', @So, @Msg;
GO

-- R1.2 SoLuongTon = -1
DECLARE @So INT, @Msg NVARCHAR(2048), @SP INT;
SELECT TOP (1) @SP = MaSP FROM dbo.SanPham ORDER BY MaSP;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.SanPham SET SoLuongTon = -1 WHERE MaSP = @SP;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
EXEC #Ghi 'R1.2', N'UPDATE SanPham SET SoLuongTon = -1', 547, NULL, N'CK_SanPham_SoLuongTon', @So, @Msg;
GO

-- R1.3 thêm 21 cái vào giỏ DANGMUA mới của một khách chưa có giỏ đang mua
DECLARE @So INT, @Msg NVARCHAR(2048), @SP INT, @KH INT, @GH INT;
SELECT TOP (1) @SP = MaSP FROM dbo.SanPham WHERE TrangThai = 1 ORDER BY MaSP;
SELECT TOP (1) @KH = kh.MaKH FROM dbo.KhachHang AS kh
WHERE NOT EXISTS (SELECT 1 FROM dbo.GioHang AS g WHERE g.MaKH = kh.MaKH AND g.TrangThai = 'DANGMUA')
ORDER BY kh.MaKH;
IF @SP IS NULL OR @KH IS NULL
    EXEC #Ghi 'R1.3', N'INSERT CT_GioHang SoLuong = 21', 547, NULL, N'CK_CT_GioHang_SoLuong', NULL, NULL,
         @BoQua = N'không có sản phẩm đang bán hoặc khách chưa có giỏ DANGMUA';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GioHang (MaKH) VALUES (@KH);
        SET @GH = SCOPE_IDENTITY();
        INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong) VALUES (@GH, @SP, 21);
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R1.3', N'Giỏ DANGMUA mới, INSERT CT_GioHang SoLuong = 21', 547, NULL, N'CK_CT_GioHang_SoLuong', @So, @Msg;
END
GO

-- R1.4 KhuyenMai kết thúc đúng lúc bắt đầu
DECLARE @So INT, @Msg NVARCHAR(2048), @KM INT;
SELECT TOP (1) @KM = MaKM FROM dbo.KhuyenMai ORDER BY MaKM;
IF @KM IS NULL
    EXEC #Ghi 'R1.4', N'UPDATE KhuyenMai SET NgayKetThuc = NgayBatDau', 547, NULL, N'CK_KhuyenMai_ThoiHan', NULL, NULL,
         @BoQua = N'không có khuyến mãi';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.KhuyenMai SET NgayKetThuc = NgayBatDau WHERE MaKM = @KM;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R1.4', N'UPDATE KhuyenMai SET NgayKetThuc = NgayBatDau', 547, NULL, N'CK_KhuyenMai_ThoiHan', @So, @Msg;
END
GO

-- R1.5 trạng thái giỏ ngoài miền
DECLARE @So INT, @Msg NVARCHAR(2048), @KH INT, @GH INT;
SELECT TOP (1) @KH = kh.MaKH FROM dbo.KhachHang AS kh
WHERE NOT EXISTS (SELECT 1 FROM dbo.GioHang AS g WHERE g.MaKH = kh.MaKH AND g.TrangThai = 'DANGMUA')
ORDER BY kh.MaKH;
IF @KH IS NULL
    EXEC #Ghi 'R1.5', N'UPDATE GioHang SET TrangThai = ''DAXOA''', 547, NULL, N'CK_GioHang_TrangThai', NULL, NULL,
         @BoQua = N'không có khách chưa có giỏ DANGMUA';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GioHang (MaKH) VALUES (@KH);
        SET @GH = SCOPE_IDENTITY();
        UPDATE dbo.GioHang SET TrangThai = 'DAXOA' WHERE MaGH = @GH;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R1.5', N'Giỏ mới, UPDATE GioHang SET TrangThai = ''DAXOA''', 547, NULL, N'CK_GioHang_TrangThai', @So, @Msg;
END
GO

/* =====================================================================
   (2) LIÊN BỘ
   ===================================================================== */
-- R2.1 SKU trùng sản phẩm khác
DECLARE @So INT, @Msg NVARCHAR(2048), @SP INT, @SKU VARCHAR(30);
SELECT TOP (1) @SP = MaSP FROM dbo.SanPham ORDER BY MaSP;
SELECT TOP (1) @SKU = SKU FROM dbo.SanPham WHERE MaSP <> @SP ORDER BY MaSP;
IF @SKU IS NULL
    EXEC #Ghi 'R2.1', N'UPDATE SanPham SET SKU = SKU của sản phẩm khác', 2627, 2601, N'UQ_SanPham_SKU', NULL, NULL,
         @BoQua = N'cần ít nhất 2 sản phẩm';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.SanPham SET SKU = @SKU WHERE MaSP = @SP;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R2.1', N'UPDATE SanPham SET SKU = SKU của sản phẩm khác', 2627, 2601, N'UQ_SanPham_SKU', @So, @Msg;
END
GO

-- R2.2 đổi size sang size của một sản phẩm cùng tên, thương hiệu, màu
DECLARE @So INT, @Msg NVARCHAR(2048), @SP INT, @KC INT;
SELECT TOP (1) @SP = a.MaSP, @KC = b.MaKichCo
FROM dbo.SanPham AS a
JOIN dbo.SanPham AS b ON b.TenSP = a.TenSP AND b.MaTH = a.MaTH AND b.MaMau = a.MaMau AND b.MaSP <> a.MaSP
ORDER BY a.MaSP, b.MaSP;
IF @SP IS NULL
    EXEC #Ghi 'R2.2', N'UPDATE SanPham SET MaKichCo = size của sản phẩm cùng mẫu, cùng màu', 2627, 2601,
         N'UQ_SanPham_Ten_TH_Mau_KichCo', NULL, NULL, @BoQua = N'không có mẫu nào có 2 size cùng màu';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.SanPham SET MaKichCo = @KC WHERE MaSP = @SP;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R2.2', N'UPDATE SanPham SET MaKichCo = size của sản phẩm cùng mẫu, cùng màu', 2627, 2601,
         N'UQ_SanPham_Ten_TH_Mau_KichCo', @So, @Msg;
END
GO

-- R2.3 giỏ DANGMUA thứ hai cho cùng một khách
DECLARE @So INT, @Msg NVARCHAR(2048), @KH INT, @CoSan BIT = 1;
SELECT TOP (1) @KH = MaKH FROM dbo.GioHang WHERE TrangThai = 'DANGMUA' ORDER BY MaGH;
IF @KH IS NULL
    SELECT TOP (1) @KH = MaKH, @CoSan = 0 FROM dbo.KhachHang ORDER BY MaKH;
IF @KH IS NULL
    EXEC #Ghi 'R2.3', N'INSERT GioHang DANGMUA thứ hai cho một khách', 2601, 2627, N'UQ_GioHang_MaKH_DangMua', NULL, NULL,
         @BoQua = N'không có khách hàng';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        IF @CoSan = 0 INSERT dbo.GioHang (MaKH) VALUES (@KH);   -- giỏ thứ nhất
        INSERT dbo.GioHang (MaKH) VALUES (@KH);                   -- giỏ thứ hai
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R2.3', N'INSERT GioHang DANGMUA thứ hai cho một khách', 2601, 2627, N'UQ_GioHang_MaKH_DangMua', @So, @Msg;
END
GO

-- R2.4 hóa đơn thứ hai cho cùng một giỏ
DECLARE @So INT, @Msg NVARCHAR(2048), @HD INT;
SELECT TOP (1) @HD = MaHD FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' AND KenhBan = 'TAIQUAY' ORDER BY MaHD;
IF @HD IS NULL
    EXEC #Ghi 'R2.4', N'INSERT HoaDon với MaGH của hóa đơn có sẵn', 2627, 2601, N'UQ_HoaDon_MaGH', NULL, NULL,
         @BoQua = N'không có hóa đơn tại quầy';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.HoaDon (NgayLap, MaGH, MaNV, KenhBan, MaKM, TongTienHang, GiamGiaKM, GiamGiaTV,
                           DiemSuDung, DiemTichDuoc, TrangThai, PhuongThuc, MaGiaoDich)
        SELECT NgayLap, MaGH, MaNV, KenhBan, NULL, TongTienHang, 0, 0, 0, 0, 'HOANTHANH', 'TIENMAT', NULL
        FROM dbo.HoaDon WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R2.4', N'INSERT HoaDon với MaGH của hóa đơn có sẵn', 2627, 2601, N'UQ_HoaDon_MaGH', @So, @Msg;
END
GO

/* =====================================================================
   (3) LIÊN THUỘC TÍNH TRÊN 1 QUAN HỆ
   ===================================================================== */
-- R3.1 giảm giá thành viên lớn hơn tổng tiền hàng -> ThanhTien âm
DECLARE @So INT, @Msg NVARCHAR(2048), @HD INT;
SELECT TOP (1) @HD = MaHD FROM dbo.HoaDon ORDER BY MaHD;
IF @HD IS NULL
    EXEC #Ghi 'R3.1', N'UPDATE HoaDon SET GiamGiaTV = TongTienHang + 1', 547, NULL, N'CK_HoaDon_ThanhTien', NULL, NULL,
         @BoQua = N'không có hóa đơn';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.HoaDon SET GiamGiaTV = TongTienHang + 1 WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R3.1', N'UPDATE HoaDon SET GiamGiaTV = TongTienHang + 1 (ThanhTien < 0)', 547, NULL, N'CK_HoaDon_ThanhTien', @So, @Msg;
END
GO

-- R3.2 đổi tiền mặt sang thẻ mà không có mã giao dịch
DECLARE @So INT, @Msg NVARCHAR(2048), @HD INT;
SELECT TOP (1) @HD = MaHD FROM dbo.HoaDon WHERE PhuongThuc = 'TIENMAT' ORDER BY MaHD;
IF @HD IS NULL
    EXEC #Ghi 'R3.2', N'UPDATE HoaDon SET PhuongThuc = ''THE'' (MaGiaoDich NULL)', 547, NULL, N'CK_HoaDon_MaGiaoDich', NULL, NULL,
         @BoQua = N'không có hóa đơn tiền mặt';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.HoaDon SET PhuongThuc = 'THE' WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R3.2', N'UPDATE HoaDon SET PhuongThuc = ''THE'' (MaGiaoDich NULL)', 547, NULL, N'CK_HoaDon_MaGiaoDich', @So, @Msg;
END
GO

-- R3.3 hóa đơn tại quầy bỏ thu ngân
DECLARE @So INT, @Msg NVARCHAR(2048), @HD INT;
SELECT TOP (1) @HD = MaHD FROM dbo.HoaDon WHERE KenhBan = 'TAIQUAY' ORDER BY MaHD;
IF @HD IS NULL
    EXEC #Ghi 'R3.3', N'UPDATE HoaDon SET MaNV = NULL (TAIQUAY)', 547, NULL, N'CK_HoaDon_TaiQuayCoThuNgan', NULL, NULL,
         @BoQua = N'không có hóa đơn tại quầy';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.HoaDon SET MaNV = NULL WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R3.3', N'UPDATE HoaDon SET MaNV = NULL (TAIQUAY)', 547, NULL, N'CK_HoaDon_TaiQuayCoThuNgan', @So, @Msg;
END
GO

-- R3.4 phiếu đổi có tiền hoàn
DECLARE @So INT, @Msg NVARCHAR(2048), @PDT INT;
SELECT TOP (1) @PDT = MaPDT FROM dbo.PhieuDoiTra WHERE LoaiPhieu = 'DOI' ORDER BY MaPDT;
IF @PDT IS NULL
    EXEC #Ghi 'R3.4', N'UPDATE PhieuDoiTra SET TongTienHoan = 1000 (DOI)', 547, NULL, N'CK_PhieuDoiTra_DoiKhongHoan', NULL, NULL,
         @BoQua = N'không có phiếu đổi';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.PhieuDoiTra SET TongTienHoan = 1000 WHERE MaPDT = @PDT;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R3.4', N'UPDATE PhieuDoiTra SET TongTienHoan = 1000 (DOI)', 547, NULL, N'CK_PhieuDoiTra_DoiKhongHoan', @So, @Msg;
END
GO

/* =====================================================================
   (4) TỒN TẠI (KHÓA NGOẠI)
   ===================================================================== */
-- R4.1 dòng giỏ với sản phẩm không có
DECLARE @So INT, @Msg NVARCHAR(2048), @KH INT, @GH INT;
SELECT TOP (1) @KH = kh.MaKH FROM dbo.KhachHang AS kh
WHERE NOT EXISTS (SELECT 1 FROM dbo.GioHang AS g WHERE g.MaKH = kh.MaKH AND g.TrangThai = 'DANGMUA')
ORDER BY kh.MaKH;
IF @KH IS NULL
    EXEC #Ghi 'R4.1', N'INSERT CT_GioHang MaSP = -1', 547, NULL, N'FK_CT_GioHang_SanPham', NULL, NULL,
         @BoQua = N'không có khách chưa có giỏ DANGMUA';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GioHang (MaKH) VALUES (@KH);
        SET @GH = SCOPE_IDENTITY();
        INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong) VALUES (@GH, -1, 1);
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R4.1', N'Giỏ DANGMUA mới, INSERT CT_GioHang MaSP = -1', 547, NULL, N'FK_CT_GioHang_SanPham', @So, @Msg;
END
GO

-- R4.2 hóa đơn với giỏ không có
DECLARE @So INT, @Msg NVARCHAR(2048), @NV INT;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.HoaDon (NgayLap, MaGH, MaNV, KenhBan, TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc,
                       TrangThai, PhuongThuc)
    VALUES (SYSDATETIME(), -1, @NV, 'TAIQUAY', 100000, 0, 0, 0, 0, 'HOANTHANH', 'TIENMAT');
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
EXEC #Ghi 'R4.2', N'INSERT HoaDon MaGH = -1', 547, NULL, N'FK_HoaDon_GioHang', @So, @Msg;
GO

-- R4.3 phiếu đổi trả với giỏ không có
DECLARE @So INT, @Msg NVARCHAR(2048), @NV INT;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.PhieuDoiTra (MaGH, MaNV, LoaiPhieu, LyDo) VALUES (-1, @NV, 'TRA', N'RBTV R4.3');
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
EXEC #Ghi 'R4.3', N'INSERT PhieuDoiTra MaGH = -1', 547, NULL, N'FK_PhieuDoiTra_GioHang', @So, @Msg;
GO

-- R4.4 xóa giỏ còn dòng hàng
DECLARE @So INT, @Msg NVARCHAR(2048), @KH INT, @GH INT, @SP INT;
SELECT TOP (1) @SP = MaSP FROM dbo.SanPham WHERE TrangThai = 1 ORDER BY MaSP;
SELECT TOP (1) @KH = kh.MaKH FROM dbo.KhachHang AS kh
WHERE NOT EXISTS (SELECT 1 FROM dbo.GioHang AS g WHERE g.MaKH = kh.MaKH AND g.TrangThai = 'DANGMUA')
ORDER BY kh.MaKH;
IF @KH IS NULL OR @SP IS NULL
    EXEC #Ghi 'R4.4', N'DELETE GioHang còn dòng hàng', 547, NULL, N'FK_CT_GioHang_GioHang', NULL, NULL,
         @BoQua = N'không có khách chưa có giỏ DANGMUA hoặc sản phẩm đang bán';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GioHang (MaKH) VALUES (@KH);
        SET @GH = SCOPE_IDENTITY();
        INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong) VALUES (@GH, @SP, 1);
        DELETE dbo.GioHang WHERE MaGH = @GH;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R4.4', N'Giỏ mới có 1 dòng, DELETE GioHang', 547, NULL, N'FK_CT_GioHang_GioHang', @So, @Msg;
END
GO

/* =====================================================================
   (5) LIÊN THUỘC TÍNH LIÊN QUAN HỆ
   ===================================================================== */
-- R5.1 dòng nhập với giá nhập = giá bán (INSERT thẳng, không qua sp_NhapHang)
DECLARE @So INT, @Msg NVARCHAR(2048), @PN INT, @SP INT, @Gia DECIMAL(12,0);
SELECT TOP (1) @PN = MaPN FROM dbo.PhieuNhap ORDER BY MaPN;
SELECT TOP (1) @SP = sp.MaSP, @Gia = sp.GiaBan FROM dbo.SanPham AS sp
WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_PhieuNhap AS ct WHERE ct.MaPN = @PN AND ct.MaSP = sp.MaSP)
ORDER BY sp.MaSP;
IF @PN IS NULL OR @SP IS NULL
    EXEC #Ghi 'R5.1', N'INSERT CT_PhieuNhap DonGiaNhap = GiaBan', 50118, NULL, NULL, NULL, NULL,
         @BoQua = N'không có phiếu nhập hoặc sản phẩm ngoài phiếu';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.CT_PhieuNhap (MaPN, MaSP, SoLuong, DonGiaNhap) VALUES (@PN, @SP, 1, @Gia);
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R5.1', N'INSERT CT_PhieuNhap DonGiaNhap = GiaBan', 50118, NULL, NULL, @So, @Msg;
END
GO

-- R5.2 dòng sale với giá sale = giá bán
DECLARE @So INT, @Msg NVARCHAR(2048), @Sale INT, @SP INT, @Gia DECIMAL(12,0);
SELECT TOP (1) @Sale = MaSale FROM dbo.Sale ORDER BY MaSale;
SELECT TOP (1) @SP = sp.MaSP, @Gia = sp.GiaBan FROM dbo.SanPham AS sp
WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_Sale AS c WHERE c.MaSale = @Sale AND c.MaSP = sp.MaSP)
ORDER BY sp.MaSP;
IF @Sale IS NULL OR @SP IS NULL
    EXEC #Ghi 'R5.2', N'INSERT CT_Sale GiaSale = GiaBan', 50201, NULL, NULL, NULL, NULL,
         @BoQua = N'không có đợt sale hoặc sản phẩm ngoài đợt';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.CT_Sale (MaSale, MaSP, GiaSale) VALUES (@Sale, @SP, @Gia);
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R5.2', N'INSERT CT_Sale GiaSale = GiaBan', 50201, NULL, NULL, @So, @Msg;
END
GO

-- R5.3 phiếu đổi trả lập sau ngày mua 31 ngày (INSERT thẳng, không qua sp_DoiTraHang)
DECLARE @So INT, @Msg NVARCHAR(2048), @GH INT, @Ngay DATETIME2(0), @NV INT;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
SELECT TOP (1) @GH = MaGH, @Ngay = DATEADD(DAY, 31, NgayLap) FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' ORDER BY MaHD;
IF @GH IS NULL
    EXEC #Ghi 'R5.3', N'INSERT PhieuDoiTra NgayDoiTra = NgayLap + 31 ngày', 50119, NULL, NULL, NULL, NULL,
         @BoQua = N'không có hóa đơn HOANTHANH';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.PhieuDoiTra (MaGH, MaNV, NgayDoiTra, LoaiPhieu, LyDo) VALUES (@GH, @NV, @Ngay, 'TRA', N'RBTV R5.3');
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R5.3', N'INSERT PhieuDoiTra NgayDoiTra = NgayLap + 31 ngày', 50119, NULL, NULL, @So, @Msg;
END
GO

-- R5.4 hóa đơn ONLINE từ giỏ không có khách
DECLARE @So INT, @Msg NVARCHAR(2048), @GH INT, @SP INT, @Gia DECIMAL(12,0), @NV INT;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
SELECT TOP (1) @SP = MaSP, @Gia = GiaBan FROM dbo.SanPham WHERE TrangThai = 1 AND SoLuongTon > 0 ORDER BY MaSP;
IF @SP IS NULL
    EXEC #Ghi 'R5.4', N'Giỏ DANGLAP khách lẻ, INSERT HoaDon KenhBan = ONLINE', 50113, NULL, NULL, NULL, NULL,
         @BoQua = N'không có sản phẩm còn hàng';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GioHang (MaKH, TrangThai) VALUES (NULL, 'DANGLAP');
        SET @GH = SCOPE_IDENTITY();
        INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, DonGia) VALUES (@GH, @SP, 1, @Gia);
        INSERT dbo.HoaDon (NgayLap, MaGH, MaNV, KenhBan, TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc,
                           TrangThai, PhuongThuc)
        SELECT NgayTao, @GH, @NV, 'ONLINE', @Gia, 0, 0, 0, 0, 'HOANTHANH', 'TIENMAT'
        FROM dbo.GioHang WHERE MaGH = @GH;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R5.4', N'Giỏ DANGLAP khách lẻ, INSERT HoaDon KenhBan = ONLINE', 50113, NULL, NULL, @So, @Msg;
END
GO

-- R5.5 tích điểm cho hóa đơn khách lẻ đã lập
DECLARE @So INT, @Msg NVARCHAR(2048), @HD INT;
SELECT TOP (1) @HD = hd.MaHD
FROM dbo.HoaDon AS hd JOIN dbo.GioHang AS g ON g.MaGH = hd.MaGH
WHERE g.MaKH IS NULL
ORDER BY hd.MaHD;
IF @HD IS NULL
    EXEC #Ghi 'R5.5', N'UPDATE HoaDon SET DiemTichDuoc = 5 (khách lẻ)', 50114, NULL, NULL, NULL, NULL,
         @BoQua = N'không có hóa đơn khách lẻ';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.HoaDon SET DiemTichDuoc = 5 WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R5.5', N'UPDATE HoaDon SET DiemTichDuoc = 5 (khách lẻ)', 50114, NULL, NULL, @So, @Msg;
END
GO

/* =====================================================================
   (6) THUỘC TÍNH TỔNG HỢP: ca vi phạm + truy vấn đối chiếu (đếm dòng lệch)
   ===================================================================== */
-- R6.1 hóa đơn ghi tổng tiền hàng khác tổng dòng giỏ
DECLARE @So INT, @Msg NVARCHAR(2048), @GH INT, @SP INT, @Gia DECIMAL(12,0), @NV INT, @Lech INT;
SELECT @Lech = COUNT(*)
FROM dbo.HoaDon AS hd
LEFT JOIN (SELECT MaGH, SUM(ThanhTien) AS Tong FROM dbo.CT_GioHang GROUP BY MaGH) AS s ON s.MaGH = hd.MaGH
WHERE hd.TongTienHang <> ISNULL(s.Tong, 0);

SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
SELECT TOP (1) @SP = MaSP, @Gia = GiaBan FROM dbo.SanPham WHERE TrangThai = 1 AND SoLuongTon > 0 ORDER BY MaSP;
IF @SP IS NULL
    EXEC #Ghi 'R6.1', N'INSERT HoaDon TongTienHang = tổng dòng + 1000', 50112, NULL, NULL, NULL, NULL,
         @BoQua = N'không có sản phẩm còn hàng';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GioHang (MaKH, TrangThai) VALUES (NULL, 'DANGLAP');
        SET @GH = SCOPE_IDENTITY();
        INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, DonGia) VALUES (@GH, @SP, 1, @Gia);
        INSERT dbo.HoaDon (NgayLap, MaGH, MaNV, KenhBan, TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc,
                           TrangThai, PhuongThuc)
        SELECT NgayTao, @GH, @NV, 'TAIQUAY', @Gia + 1000, 0, 0, 0, 0, 'HOANTHANH', 'TIENMAT'
        FROM dbo.GioHang WHERE MaGH = @GH;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R6.1', N'Giỏ DANGLAP 1 dòng, INSERT HoaDon TongTienHang = tổng dòng + 1000', 50112, NULL, NULL, @So, @Msg, @Lech;
END
GO

-- R6.2 sửa tay tổng tiền phiếu nhập
DECLARE @So INT, @Msg NVARCHAR(2048), @PN INT, @Lech INT;
SELECT @Lech = COUNT(*)
FROM dbo.PhieuNhap AS pn
LEFT JOIN (SELECT MaPN, SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaNhap) AS Tong
           FROM dbo.CT_PhieuNhap GROUP BY MaPN) AS s ON s.MaPN = pn.MaPN
WHERE pn.TongTien <> ISNULL(s.Tong, 0);

SELECT TOP (1) @PN = MaPN FROM dbo.PhieuNhap ORDER BY MaPN;
IF @PN IS NULL
    EXEC #Ghi 'R6.2', N'UPDATE PhieuNhap SET TongTien = TongTien + 1000', 50505, NULL, NULL, NULL, NULL,
         @BoQua = N'không có phiếu nhập';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.PhieuNhap SET TongTien = TongTien + 1000 WHERE MaPN = @PN;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R6.2', N'UPDATE PhieuNhap SET TongTien = TongTien + 1000', 50505, NULL, NULL, @So, @Msg, @Lech;
END
GO

-- R6.3 thêm sản phẩm có tồn đầu 5 (không có phiếu nhập)
DECLARE @So INT, @Msg NVARCHAR(2048), @SP INT, @Lech INT;
WITH BienDong AS (
    SELECT MaSP, SoLuong AS SL FROM dbo.CT_PhieuNhap
    UNION ALL
    SELECT ct.MaSP, -ct.SoLuong FROM dbo.CT_GioHang AS ct JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
    WHERE hd.TrangThai = 'HOANTHANH'
    UNION ALL
    SELECT MaSP, SoLuong FROM dbo.CT_DoiTra
    UNION ALL
    SELECT MaSPDoi, -SoLuong FROM dbo.CT_DoiTra WHERE MaSPDoi IS NOT NULL
    UNION ALL
    SELECT ck.MaSP, ck.ChenhLech FROM dbo.CT_KiemKe AS ck JOIN dbo.PhieuKiemKe AS p ON p.MaPKK = ck.MaPKK
    WHERE p.TrangThai = 'DACHOT'
)
SELECT @Lech = COUNT(*)
FROM dbo.SanPham AS sp
LEFT JOIN (SELECT MaSP, SUM(SL) AS Ton FROM BienDong GROUP BY MaSP) AS x ON x.MaSP = sp.MaSP
WHERE sp.SoLuongTon <> ISNULL(x.Ton, 0);

SELECT TOP (1) @SP = MaSP FROM dbo.SanPham ORDER BY MaSP;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.SanPham (SKU, TenSP, MaDM, MaTH, MaMau, MaKichCo, ChatLieu, DoiTuong, MoTa, GiaBan, SoLuongTon, TonToiThieu, TrangThai)
    SELECT 'RBTV-R6.3', TenSP + N' (RBTV)', MaDM, MaTH, MaMau, MaKichCo, ChatLieu, DoiTuong, MoTa, GiaBan, 5, TonToiThieu, TrangThai
    FROM dbo.SanPham WHERE MaSP = @SP;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
EXEC #Ghi 'R6.3', N'INSERT SanPham SoLuongTon = 5 (không có phiếu nhập)', 50122, NULL, NULL, @So, @Msg, @Lech;
GO

-- R6.4 hủy hóa đơn đã có phiếu đổi trả (chi tiêu sẽ bị trừ hai lần)
DECLARE @So INT, @Msg NVARCHAR(2048), @HD INT, @Lech INT;
SELECT @Lech = COUNT(*)
FROM dbo.KhachHang AS kh
OUTER APPLY (SELECT SUM(hd.ThanhTien) AS Mua
             FROM dbo.HoaDon AS hd JOIN dbo.GioHang AS g ON g.MaGH = hd.MaGH
             WHERE g.MaKH = kh.MaKH AND hd.TrangThai = 'HOANTHANH') AS m
OUTER APPLY (SELECT SUM(p.TongTienHoan) AS Hoan
             FROM dbo.PhieuDoiTra AS p JOIN dbo.GioHang AS g ON g.MaGH = p.MaGH
             WHERE g.MaKH = kh.MaKH AND p.LoaiPhieu = 'TRA') AS h
WHERE kh.TongChiTieu <> ISNULL(m.Mua, 0) - ISNULL(h.Hoan, 0);

SELECT TOP (1) @HD = hd.MaHD FROM dbo.HoaDon AS hd
WHERE hd.TrangThai = 'HOANTHANH' AND EXISTS (SELECT 1 FROM dbo.PhieuDoiTra AS p WHERE p.MaGH = hd.MaGH)
ORDER BY hd.MaHD;
IF @HD IS NULL
    EXEC #Ghi 'R6.4', N'UPDATE HoaDon SET TrangThai = ''DAHUY'' (đã có phiếu đổi trả)', 50111, NULL, NULL, NULL, NULL,
         @BoQua = N'không có hóa đơn đã đổi trả';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.HoaDon SET TrangThai = 'DAHUY' WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R6.4', N'UPDATE HoaDon SET TrangThai = ''DAHUY'' (đã có phiếu đổi trả)', 50111, NULL, NULL, @So, @Msg, @Lech;
END
GO

-- R6.5 sửa tay tiền hoàn của phiếu trả
DECLARE @So INT, @Msg NVARCHAR(2048), @PDT INT, @Lech INT;
SELECT @Lech = COUNT(*)
FROM dbo.PhieuDoiTra AS p
LEFT JOIN (SELECT MaPDT, SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaHoan) AS Tong
           FROM dbo.CT_DoiTra GROUP BY MaPDT) AS s ON s.MaPDT = p.MaPDT
WHERE p.TongTienHoan <> ISNULL(s.Tong, 0);

SELECT TOP (1) @PDT = MaPDT FROM dbo.PhieuDoiTra WHERE LoaiPhieu = 'TRA' ORDER BY MaPDT;
IF @PDT IS NULL
    EXEC #Ghi 'R6.5', N'UPDATE PhieuDoiTra SET TongTienHoan = TongTienHoan + 1000 (TRA)', 50121, NULL, NULL, NULL, NULL,
         @BoQua = N'không có phiếu trả';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.PhieuDoiTra SET TongTienHoan = TongTienHoan + 1000 WHERE MaPDT = @PDT;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R6.5', N'UPDATE PhieuDoiTra SET TongTienHoan = TongTienHoan + 1000 (TRA)', 50121, NULL, NULL, @So, @Msg, @Lech;
END
GO

/* =====================================================================
   (7) DO CHU TRÌNH
   ===================================================================== */
-- R7.1 KhachHang – Coupon – HoaDon – GioHang: gắn coupon của khách A vào hóa đơn không phải của A
DECLARE @So INT, @Msg NVARCHAR(2048), @CP INT, @KH INT, @HD INT;
SELECT TOP (1) @CP = MaCoupon, @KH = MaKH FROM dbo.Coupon WHERE MaHD IS NULL ORDER BY MaCoupon;
SELECT TOP (1) @HD = hd.MaHD
FROM dbo.HoaDon AS hd JOIN dbo.GioHang AS g ON g.MaGH = hd.MaGH
WHERE hd.TrangThai = 'HOANTHANH' AND (g.MaKH IS NULL OR g.MaKH <> @KH)
  AND NOT EXISTS (SELECT 1 FROM dbo.Coupon AS c WHERE c.MaHD = hd.MaHD)
ORDER BY hd.MaHD;
IF @CP IS NULL OR @HD IS NULL
    EXEC #Ghi 'R7.1', N'UPDATE Coupon SET MaHD = hóa đơn của khách khác', 50203, NULL, NULL, NULL, NULL,
         @BoQua = N'không có coupon chưa dùng hoặc hóa đơn của khách khác';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Coupon SET MaHD = @HD, NgaySuDung = SYSDATETIME() WHERE MaCoupon = @CP;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R7.1', N'UPDATE Coupon SET MaHD = hóa đơn của khách khác', 50203, NULL, NULL, @So, @Msg;
END
GO

-- R7.2 PhieuDoiTra – GioHang – CT_GioHang – CT_DoiTra: trả món không có trong giỏ của phiếu
DECLARE @So INT, @Msg NVARCHAR(2048), @GH INT, @Ngay DATETIME2(0), @NV INT, @PDT INT, @SP INT;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
SELECT TOP (1) @GH = MaGH, @Ngay = NgayLap FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' ORDER BY MaHD;
SELECT TOP (1) @SP = sp.MaSP FROM dbo.SanPham AS sp
WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_GioHang AS ct WHERE ct.MaGH = @GH AND ct.MaSP = sp.MaSP)
ORDER BY sp.MaSP;
IF @GH IS NULL OR @SP IS NULL
    EXEC #Ghi 'R7.2', N'INSERT CT_DoiTra MaSP không có trong giỏ của phiếu', 50104, NULL, NULL, NULL, NULL,
         @BoQua = N'không có hóa đơn HOANTHANH';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.PhieuDoiTra (MaGH, MaNV, NgayDoiTra, LoaiPhieu, LyDo) VALUES (@GH, @NV, @Ngay, 'TRA', N'RBTV R7.2');
        SET @PDT = SCOPE_IDENTITY();
        INSERT dbo.CT_DoiTra (MaPDT, MaSP, SoLuong, DonGiaHoan) VALUES (@PDT, @SP, 1, 0);
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R7.2', N'Phiếu trả hợp lệ, INSERT CT_DoiTra MaSP không có trong giỏ của phiếu', 50104, NULL, NULL, @So, @Msg;
END
GO

-- R7.3 GioHang – HoaDon – CT_GioHang: sửa số lượng dòng giỏ đã thành hóa đơn
DECLARE @So INT, @Msg NVARCHAR(2048), @GH INT, @SP INT;
SELECT TOP (1) @GH = ct.MaGH, @SP = ct.MaSP
FROM dbo.CT_GioHang AS ct JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
WHERE ct.SoLuong < 20
ORDER BY ct.MaGH, ct.MaSP;
IF @GH IS NULL
    EXEC #Ghi 'R7.3', N'UPDATE CT_GioHang SET SoLuong = SoLuong + 1 (giỏ đã có hóa đơn)', 50115, NULL, NULL, NULL, NULL,
         @BoQua = N'không có hóa đơn';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.CT_GioHang SET SoLuong = SoLuong + 1 WHERE MaGH = @GH AND MaSP = @SP;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R7.3', N'UPDATE CT_GioHang SET SoLuong = SoLuong + 1 (giỏ đã có hóa đơn)', 50115, NULL, NULL, @So, @Msg;
END
GO

-- R7.4 PhieuDoiTra – GioHang – HoaDon: lập phiếu đổi trả cho giỏ còn đang mua
DECLARE @So INT, @Msg NVARCHAR(2048), @KH INT, @GH INT, @NV INT;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
SELECT TOP (1) @KH = kh.MaKH FROM dbo.KhachHang AS kh
WHERE NOT EXISTS (SELECT 1 FROM dbo.GioHang AS g WHERE g.MaKH = kh.MaKH AND g.TrangThai = 'DANGMUA')
ORDER BY kh.MaKH;
IF @KH IS NULL
    EXEC #Ghi 'R7.4', N'INSERT PhieuDoiTra cho giỏ DANGMUA', 50108, NULL, NULL, NULL, NULL,
         @BoQua = N'không có khách chưa có giỏ DANGMUA';
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GioHang (MaKH) VALUES (@KH);
        SET @GH = SCOPE_IDENTITY();
        INSERT dbo.PhieuDoiTra (MaGH, MaNV, LoaiPhieu, LyDo) VALUES (@GH, @NV, 'TRA', N'RBTV R7.4');
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC #Ghi 'R7.4', N'Giỏ DANGMUA mới, INSERT PhieuDoiTra cho giỏ đó', 50108, NULL, NULL, @So, @Msg;
END
GO

/* =====================================================================
   Z. DỮ LIỆU KHÔNG ĐỔI + ĐẶT LẠI IDENTITY + BẢNG KẾT QUẢ
   ===================================================================== */
DECLARE @Sql NVARCHAR(MAX);
SELECT @Sql = STRING_AGG(CAST(
           N'INSERT #VanTay (Lan, Bang, SoDong, KiemTra) SELECT @Lan, N''' + t.name + N''', COUNT_BIG(*), '
         + N'CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM dbo.' + QUOTENAME(t.name) + N';'
         AS NVARCHAR(MAX)), NCHAR(10))
FROM sys.tables AS t
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo');
EXEC sys.sp_executesql @Sql, N'@Lan TINYINT', @Lan = 2;

DECLARE @Doi NVARCHAR(MAX);
SELECT @Doi = STRING_AGG(CONCAT(CAST(N'' AS NVARCHAR(MAX)), ISNULL(a.Bang, b.Bang), N' (', a.SoDong, N' -> ', b.SoDong, N' dòng)'), N', ')
FROM (SELECT * FROM #VanTay WHERE Lan = 1) AS a
FULL JOIN (SELECT * FROM #VanTay WHERE Lan = 2) AS b ON b.Bang = a.Bang
WHERE a.Bang IS NULL OR b.Bang IS NULL OR a.SoDong <> b.SoDong OR ISNULL(a.KiemTra, 0) <> ISNULL(b.KiemTra, 0);

-- ROLLBACK không trả lại số IDENTITY: đặt lại về giá trị cũ nếu không ai thêm dòng mới trong lúc chạy
DECLARE @Bang SYSNAME, @Cot SYSNAME, @Cu NUMERIC(38,0), @MaxId NUMERIC(38,0), @s NVARCHAR(MAX), @DatLai NVARCHAR(MAX);
DECLARE cId CURSOR LOCAL FAST_FORWARD FOR
    SELECT Bang, Cot, GiaTri FROM #Ident
    WHERE CAST(IDENT_CURRENT(N'dbo.' + Bang) AS NUMERIC(38,0)) > GiaTri;
OPEN cId;
FETCH NEXT FROM cId INTO @Bang, @Cot, @Cu;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @MaxId = NULL;
    SET @s = N'SELECT @m = MAX(' + QUOTENAME(@Cot) + N') FROM dbo.' + QUOTENAME(@Bang) + N';';
    EXEC sys.sp_executesql @s, N'@m NUMERIC(38,0) OUTPUT', @m = @MaxId OUTPUT;
    IF ISNULL(@MaxId, 0) <= @Cu
    BEGIN
        SET @s = N'DBCC CHECKIDENT (N''dbo.' + @Bang + N''', RESEED, ' + CAST(@Cu AS NVARCHAR(40)) + N') WITH NO_INFOMSGS;';
        EXEC (@s);
        SET @DatLai = CONCAT(@DatLai + N', ', @Bang, N' = ', @Cu);
    END
    FETCH NEXT FROM cId INTO @Bang, @Cot, @Cu;
END
CLOSE cId;
DEALLOCATE cId;
IF @DatLai IS NOT NULL
    PRINT N'Đã đặt lại IDENTITY: ' + @DatLai;

SELECT Ma AS [Mã RBTV],
       CASE Loai WHEN 1 THEN N'(1) Miền giá trị' WHEN 2 THEN N'(2) Liên bộ'
                 WHEN 3 THEN N'(3) Liên thuộc tính 1 quan hệ' WHEN 4 THEN N'(4) Tồn tại (khóa ngoại)'
                 WHEN 5 THEN N'(5) Liên thuộc tính liên quan hệ' WHEN 6 THEN N'(6) Thuộc tính tổng hợp'
                 ELSE N'(7) Do chu trình' END AS [Loại],
       NoiDung AS [Nội dung], Bang AS [Bảng liên quan], CaiDat AS [Cài đặt bằng],
       CASE Dat WHEN 1 THEN N'Đạt' WHEN 0 THEN N'SAI' ELSE N'Bỏ qua' END AS [Kết quả]
FROM #RBTV
ORDER BY Thu;

SELECT Ma AS [Mã RBTV], Ca AS [Ca vi phạm (trong transaction, ROLLBACK)], MongDoi AS [Mong đợi], ThucTe AS [Thực tế]
FROM #RBTV
ORDER BY Thu;

SELECT COUNT(*)                     AS [Tổng số RBTV],
       SUM(IIF(Dat = 1, 1, 0))      AS [Đạt],
       SUM(IIF(Dat = 0, 1, 0))      AS [SAI],
       SUM(IIF(Dat IS NULL, 1, 0))  AS [Bỏ qua],
       ISNULL(N'Đổi: ' + @Doi, N'Không bảng nào đổi') AS [Dữ liệu sau khi chạy]
FROM #RBTV;
GO

DROP PROCEDURE IF EXISTS #Ghi;
GO
