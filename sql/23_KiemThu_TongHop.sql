/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 23: kiểm thử tổng hợp sau khi chạy đủ 01..22
   Chạy lại được nhiều lần. Không phụ thuộc số liệu mẫu cụ thể: mọi ca tự
   chọn dòng để thử, nên chạy được cả trước lẫn sau file 08 (200.000 HĐ thử tải)
   và sau khi đã mua hàng thật trên web.

   Năm phần (bảng kết quả cuối file: Phần | Ca | Mong đợi | Thực tế | Đạt/SAI)
     A. Cấu trúc   : đủ 36 bảng, 7 view, 8 hàm, 20 procedure, 19 trigger, 3 kiểu
                     bảng, 16 index, 5 role, 5 user; trigger không bị tắt; khóa
                     ngoại/CHECK không bị tắt hay "không tin cậy"; mọi module biên
                     dịch lại được (sp_refreshsqlmodule trong transaction rồi ROLLBACK).
     B. Toàn vẹn   : chỉ đọc. Tồn kho khớp chứng từ, tổng tiền hóa đơn/phiếu nhập/
                     phiếu đổi trả khớp chi tiết, hạng khớp chi tiêu, thanh toán khớp
                     thành tiền, giao hàng, coupon, quỹ, công nợ.
     C. Chạy được  : mọi view và hàm trả kết quả không lỗi.
     D. Nghiệp vụ  : mỗi ca BEGIN TRANSACTION -> thao tác -> ROLLBACK, kiểm tra
                     procedure và trigger chặn đúng mã lỗi / ghi đúng dữ liệu.
     E. Phân quyền : EXECUTE AS USER từng user của file 09, so quyền với ma trận 4.1.

   Cuối file: so "vân tay" mọi bảng trước/sau (số dòng + CHECKSUM_AGG) để chắc
   chắn file không để lại thay đổi; đặt lại IDENTITY đã bị các ca ROLLBACK cấp.
   Nếu web đang chạy và có người thao tác thì vân tay có thể lệch: tắt web rồi chạy lại.

   Dòng "Đạt/SAI" = "Bỏ qua" khi CSDL không có dữ liệu phù hợp cho ca đó.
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
    RAISERROR(N'Đang có transaction mở. COMMIT hoặc ROLLBACK trước khi chạy file 23 (mỗi ca tự ROLLBACK).', 16, 1);
    SET NOEXEC ON;
END
GO

DROP TABLE IF EXISTS #KetQua, #VanTay, #Ident, #Lech;

CREATE TABLE #KetQua (
    Thu      INT IDENTITY(1,1) PRIMARY KEY,
    Phan     NCHAR(1)       NOT NULL,
    Ca       NVARCHAR(150)  NOT NULL,
    MongDoi  NVARCHAR(400)  NOT NULL,
    ThucTe   NVARCHAR(2500) NOT NULL,
    Dat      BIT            NULL        -- NULL = bỏ qua (không có dữ liệu để thử)
);

CREATE TABLE #VanTay (
    Lan      TINYINT  NOT NULL,   -- 1 = trước, 2 = sau
    Bang     SYSNAME  NOT NULL,
    SoDong   BIGINT   NOT NULL,
    KiemTra  INT      NULL,       -- CHECKSUM_AGG(BINARY_CHECKSUM(*))
    PRIMARY KEY (Lan, Bang)
);

CREATE TABLE #Ident (
    Bang    SYSNAME        NOT NULL PRIMARY KEY,
    Cot     SYSNAME        NOT NULL,
    GiaTri  NUMERIC(38,0)  NOT NULL
);

CREATE TABLE #Lech (
    Ma       VARCHAR(5)     NOT NULL,
    ChiTiet  NVARCHAR(300)  NOT NULL
);

DECLARE @Sql NVARCHAR(MAX);
SELECT @Sql = STRING_AGG(CAST(
           N'INSERT #VanTay (Lan, Bang, SoDong, KiemTra) SELECT @Lan, N''' + t.name + N''', COUNT_BIG(*), '
         + N'CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM dbo.' + QUOTENAME(t.name) + N';'
         AS NVARCHAR(MAX)), NCHAR(10))
FROM sys.tables AS t
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo');
EXEC sys.sp_executesql @Sql, N'@Lan TINYINT', @Lan = 1;

-- IDENTITY đang dùng (bảng chưa từng có dòng thì last_value NULL, bỏ qua)
INSERT #Ident (Bang, Cot, GiaTri)
SELECT t.name, ic.name, CAST(IDENT_CURRENT(N'dbo.' + t.name) AS NUMERIC(38,0))
FROM sys.identity_columns AS ic
JOIN sys.tables AS t ON t.object_id = ic.object_id
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo') AND ic.last_value IS NOT NULL;
GO

/* =====================================================================
   A. CẤU TRÚC
   ===================================================================== */
WITH Ds AS (
    SELECT v.Nhom, v.Ten,
           CASE v.Nhom
               WHEN N'kiểu bảng' THEN TYPE_ID(N'dbo.' + v.Ten)
               WHEN N'index'     THEN (SELECT TOP (1) i.object_id FROM sys.indexes AS i WHERE i.name = v.Ten)
               WHEN N'role'      THEN (SELECT principal_id FROM sys.database_principals WHERE name = v.Ten AND type = 'R')
               WHEN N'user'      THEN (SELECT principal_id FROM sys.database_principals WHERE name = v.Ten AND type IN ('S', 'U'))
               ELSE OBJECT_ID(N'dbo.' + v.Ten)
           END AS Id
    FROM (VALUES
        -- 36 bảng: 19 (file 01) + 4 (12) + 3 (13) + 2 (14) + 1 (15) + 3 (16) + 1 (17) + 1 (19) + 2 (22)
        (N'bảng', N'VaiTro'), (N'bảng', N'NhanVien'), (N'bảng', N'HangThanhVien'), (N'bảng', N'KhachHang'),
        (N'bảng', N'DanhMuc'), (N'bảng', N'ThuongHieu'), (N'bảng', N'MauSac'), (N'bảng', N'KichCo'),
        (N'bảng', N'SanPham'), (N'bảng', N'LichSuGia'), (N'bảng', N'NhaCungCap'),
        (N'bảng', N'PhieuNhap'), (N'bảng', N'CT_PhieuNhap'), (N'bảng', N'KhuyenMai'), (N'bảng', N'HoaDon'),
        (N'bảng', N'GioHang'), (N'bảng', N'CT_GioHang'),
        (N'bảng', N'PhieuDoiTra'), (N'bảng', N'CT_DoiTra'),
        (N'bảng', N'Sale'), (N'bảng', N'CT_Sale'), (N'bảng', N'Coupon'), (N'bảng', N'HinhAnh'),
        (N'bảng', N'DonViVanChuyen'), (N'bảng', N'GiaoHang'), (N'bảng', N'LichSuGiaoHang'),
        (N'bảng', N'PhieuKiemKe'), (N'bảng', N'CT_KiemKe'), (N'bảng', N'ThanhToanNCC'),
        (N'bảng', N'QuyTien'), (N'bảng', N'DanhMucThuChi'), (N'bảng', N'PhieuThuChi'),
        (N'bảng', N'TaiKhoanWeb'), (N'bảng', N'TaiKhoanNhanVien'),
        (N'bảng', N'AI_LanHuanLuyen'), (N'bảng', N'AI_LuatMuaCung'),
        -- 7 view
        (N'view', N'vw_TonKho'), (N'view', N'vw_ChiTietHoaDon'), (N'view', N'vw_DoanhThuThang'),
        (N'view', N'vw_KhachHangThanhVien'), (N'view', N'vw_SoQuy'), (N'view', N'vw_Web_SanPham'),
        (N'view', N'vw_Web_BanChay'),
        -- 8 hàm
        (N'hàm', N'fn_TinhGiamGiaKM'), (N'hàm', N'fn_TongTonKhoSanPham'), (N'hàm', N'fn_DoanhThuTheoNgay'),
        (N'hàm', N'fn_TopSanPhamBanChay'), (N'hàm', N'fn_GiaBanHienTai'), (N'hàm', N'fn_CongNoPhieuNhap'),
        (N'hàm', N'fn_SoDuQuy'), (N'hàm', N'fn_AI_DuBaoBanHang'),
        -- 20 procedure
        (N'procedure', N'sp_BanHang'), (N'procedure', N'sp_ThanhToanGioHang'), (N'procedure', N'sp_ThemVaoGioHang'),
        (N'procedure', N'sp_NhapHang'), (N'procedure', N'sp_DoiTraHang'), (N'procedure', N'sp_HuyHoaDon'),
        (N'procedure', N'sp_CapNhatGiaBan'), (N'procedure', N'sp_ThemKhachHang'), (N'procedure', N'sp_BaoCaoDoanhThu'),
        (N'procedure', N'sp_ThemDanhMuc'), (N'procedure', N'sp_NhapDanhMuc'),
        (N'procedure', N'sp_Web_TimKhachHang'), (N'procedure', N'sp_Web_XemGioHang'), (N'procedure', N'sp_Web_DonHangCuaToi'),
        (N'procedure', N'sp_Web_ChiTietDonHang'), (N'procedure', N'sp_Web_DangKy'), (N'procedure', N'sp_Web_LayMatKhau'),
        (N'procedure', N'sp_Web_GoiYMuaCung'), (N'procedure', N'sp_AI_DuBaoNhapHang'), (N'procedure', N'sp_AI_HuanLuyenGoiY'),
        -- 19 trigger: 11 (file 04) + 2 (12) + 1 (13) + 2 (14) + 2 (15) + 1 (16)
        (N'trigger', N'trg_HoaDon_ChotGio'), (N'trigger', N'trg_CTPhieuNhap_TonKho'), (N'trigger', N'trg_SanPham_LichSuGia'),
        (N'trigger', N'trg_KhachHang_XetHang'), (N'trigger', N'trg_CTDoiTra_XuLy'), (N'trigger', N'trg_CTDoiTra_KhongSuaXoa'),
        (N'trigger', N'trg_HoaDon_Huy'), (N'trigger', N'trg_NhanVien_XoaMem'),
        (N'trigger', N'trg_CTGioHang_KhoaGio'), (N'trigger', N'trg_GioHang_TrangThai'), (N'trigger', N'trg_PhieuDoiTra_KiemTra'),
        (N'trigger', N'trg_CTSale_KiemTra'), (N'trigger', N'trg_Coupon_KiemTra'),
        (N'trigger', N'trg_GiaoHang_TrangThai'), (N'trigger', N'trg_PhieuKiemKe_Chot'), (N'trigger', N'trg_CTKiemKe_KhoaPhieu'),
        (N'trigger', N'trg_ThanhToanNCC_KiemTra'), (N'trigger', N'trg_PhieuNhap_CongNo'), (N'trigger', N'trg_PhieuThuChi_KiemTra'),
        -- 3 kiểu bảng (file 03)
        (N'kiểu bảng', N'KieuDanhSachHang'), (N'kiểu bảng', N'KieuDanhSachNhap'), (N'kiểu bảng', N'KieuDanhSachDoiTra'),
        -- 16 index: 8 IX_ (file 08) + 8 filtered unique
        (N'index', N'IX_GioHang_MaKH'), (N'index', N'IX_HoaDon_MaGH_Phu'), (N'index', N'IX_HoaDon_NgayLap'),
        (N'index', N'IX_CTGioHang_MaSP'), (N'index', N'IX_SanPham_MaDM'), (N'index', N'IX_CTPhieuNhap_MaSP'),
        (N'index', N'IX_PhieuDoiTra_MaGH'), (N'index', N'IX_LichSuGia_MaSP_NgayThayDoi'),
        (N'index', N'UQ_NhanVien_Email'), (N'index', N'UQ_HoaDon_MaGiaoDich'), (N'index', N'UQ_GioHang_MaKH_DangMua'),
        (N'index', N'UQ_Coupon_MaHD'), (N'index', N'UQ_HinhAnh_MaSP_AnhChinh'),
        (N'index', N'UQ_GiaoHang_DVVC_MaVanDon'), (N'index', N'UQ_ThanhToanNCC_MaGiaoDich'), (N'index', N'UQ_QuyTien_LoaiQuy_QuyChinh'),
        -- 5 role, 5 user (file 09)
        (N'role', N'r_Admin'), (N'role', N'r_QuanLy'), (N'role', N'r_ThuNgan'), (N'role', N'r_ThuKho'), (N'role', N'r_WebApp'),
        (N'user', N'admin.quan'), (N'user', N'quanly.ha'), (N'user', N'thungan.anh'), (N'user', N'thukho.nam'), (N'user', N'web.shop')
    ) AS v (Nhom, Ten)
)
INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
SELECT N'A', CONCAT(N'Có đủ ', COUNT(*), N' ', Nhom), N'Không thiếu',
       ISNULL(N'Thiếu: ' + STRING_AGG(IIF(Id IS NULL, Ten, NULL), N', '), N'Đủ'),
       IIF(COUNT(Id) = COUNT(*), 1, 0)
FROM Ds
GROUP BY Nhom
ORDER BY MIN(CASE Nhom WHEN N'bảng' THEN 1 WHEN N'view' THEN 2 WHEN N'hàm' THEN 3 WHEN N'procedure' THEN 4
                       WHEN N'trigger' THEN 5 WHEN N'kiểu bảng' THEN 6 WHEN N'index' THEN 7 WHEN N'role' THEN 8 ELSE 9 END);

-- User nằm đúng role
DECLARE @Sai NVARCHAR(MAX);
SELECT @Sai = STRING_AGG(CONCAT(v.U, N' ∉ ', v.R), N', ')
FROM (VALUES (N'admin.quan', N'r_Admin'), (N'quanly.ha', N'r_QuanLy'), (N'thungan.anh', N'r_ThuNgan'),
             (N'thukho.nam', N'r_ThuKho'), (N'web.shop', N'r_WebApp')) AS v (U, R)
WHERE ISNULL(IS_ROLEMEMBER(v.R, v.U), 0) = 0;
INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'A', N'Mỗi user thuộc đúng role (file 09)', N'5/5', ISNULL(@Sai, N'5/5'), IIF(@Sai IS NULL, 1, 0));

-- Trigger không bị tắt (file 07/08 có DISABLE TRIGGER, phải ENABLE lại)
SET @Sai = NULL;
SELECT @Sai = STRING_AGG(name, N', ') FROM sys.triggers WHERE parent_class = 1 AND is_disabled = 1;
INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'A', N'Không trigger nào bị DISABLE', N'Không có', LEFT(ISNULL(N'Đang tắt: ' + @Sai, N'Không có'), 2500), IIF(@Sai IS NULL, 1, 0));

-- Khóa ngoại / CHECK đang bật và được tin cậy (không NOCHECK)
SET @Sai = NULL;
SELECT @Sai = STRING_AGG(CAST(name AS NVARCHAR(MAX)), N', ')
FROM (SELECT name FROM sys.foreign_keys   WHERE is_disabled = 1 OR is_not_trusted = 1
      UNION ALL
      SELECT name FROM sys.check_constraints WHERE is_disabled = 1 OR is_not_trusted = 1) AS x;
INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'A', N'Khóa ngoại và CHECK đều bật, được tin cậy', N'Không có ràng buộc tắt/không tin cậy',
        LEFT(ISNULL(@Sai, N'Không có'), 2500), IIF(@Sai IS NULL, 1, 0));
GO

-- Mọi module biên dịch lại được với cấu trúc bảng hiện tại (tên cột sai, bảng bị đổi...)
DECLARE @Loi TABLE (Ten NVARCHAR(300) NOT NULL);
DECLARE @Ten NVARCHAR(300), @Dem INT = 0, @Msg NVARCHAR(2048);
DECLARE cMod CURSOR LOCAL FAST_FORWARD FOR
    SELECT QUOTENAME(SCHEMA_NAME(o.schema_id)) + N'.' + QUOTENAME(o.name)
    FROM sys.objects AS o
    JOIN sys.sql_modules AS m ON m.object_id = o.object_id
    WHERE o.is_ms_shipped = 0 AND m.is_schema_bound = 0
      AND o.type IN ('P', 'V', 'FN', 'IF', 'TF', 'TR')
    ORDER BY o.name;
OPEN cMod;
FETCH NEXT FROM cMod INTO @Ten;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @Dem += 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC sys.sp_refreshsqlmodule @name = @Ten;
        ROLLBACK TRANSACTION;          -- chỉ thử, không giữ lại metadata
    END TRY
    BEGIN CATCH
        SET @Msg = ERROR_MESSAGE();
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT @Loi (Ten) VALUES (LEFT(CONCAT(@Ten, N' (', @Msg, N')'), 300));
    END CATCH;
    FETCH NEXT FROM cMod INTO @Ten;
END
CLOSE cMod;
DEALLOCATE cMod;

INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
SELECT N'A', CONCAT(N'Biên dịch lại ', @Dem, N' module (sp_refreshsqlmodule)'), N'Không lỗi',
       LEFT(ISNULL(STRING_AGG(CAST(Ten AS NVARCHAR(MAX)), N'; '), N'Không lỗi'), 2500), IIF(COUNT(*) = 0, 1, 0)
FROM @Loi;
GO

/* =====================================================================
   B. TOÀN VẸN DỮ LIỆU (chỉ đọc). Mỗi vi phạm ghi một dòng vào #Lech.
   ===================================================================== */

-- B1. Tồn = nhập - bán (HĐ HOANTHANH) + hàng trả về - hàng đổi ra + chênh lệch kiểm kê đã chốt (file 14)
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
INSERT #Lech (Ma, ChiTiet)
SELECT 'B1', CONCAT(N'MaSP ', sp.MaSP, N': tồn ', sp.SoLuongTon, N', theo chứng từ ', ISNULL(x.Ton, 0))
FROM dbo.SanPham AS sp
LEFT JOIN (SELECT MaSP, SUM(SL) AS Ton FROM BienDong GROUP BY MaSP) AS x ON x.MaSP = sp.MaSP
WHERE sp.SoLuongTon <> ISNULL(x.Ton, 0);

-- B2. HoaDon.TongTienHang = SUM(CT_GioHang.ThanhTien) của giỏ sinh ra hóa đơn (TR1)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B2', CONCAT(N'HĐ ', hd.MaHD, N': ', hd.TongTienHang, N' ≠ ', ISNULL(s.Tong, 0))
FROM dbo.HoaDon AS hd
LEFT JOIN (SELECT MaGH, SUM(ThanhTien) AS Tong FROM dbo.CT_GioHang GROUP BY MaGH) AS s ON s.MaGH = hd.MaGH
WHERE ISNULL(hd.TongTienHang, -1) <> ISNULL(s.Tong, 0);

-- B3. Hóa đơn nào cũng có dòng hàng, và dòng nào cũng đã chốt đơn giá
INSERT #Lech (Ma, ChiTiet)
SELECT 'B3', CONCAT(N'HĐ ', hd.MaHD, IIF(EXISTS (SELECT 1 FROM dbo.CT_GioHang AS ct WHERE ct.MaGH = hd.MaGH),
                                        N': có dòng chưa chốt DonGia', N': giỏ trống'))
FROM dbo.HoaDon AS hd
WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_GioHang AS ct WHERE ct.MaGH = hd.MaGH)
   OR EXISTS (SELECT 1 FROM dbo.CT_GioHang AS ct WHERE ct.MaGH = hd.MaGH AND ct.DonGia IS NULL);

-- B4. PhieuNhap.TongTien = SUM(SoLuong × DonGiaNhap) (TR2)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B4', CONCAT(N'PN ', pn.MaPN, N': ', pn.TongTien, N' ≠ ', ISNULL(s.Tong, 0))
FROM dbo.PhieuNhap AS pn
LEFT JOIN (SELECT MaPN, SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaNhap) AS Tong
           FROM dbo.CT_PhieuNhap GROUP BY MaPN) AS s ON s.MaPN = pn.MaPN
WHERE pn.TongTien <> ISNULL(s.Tong, 0);

-- B5. PhieuDoiTra.TongTienHoan = SUM(SoLuong × DonGiaHoan) (TR5)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B5', CONCAT(N'PDT ', p.MaPDT, N': ', p.TongTienHoan, N' ≠ ', ISNULL(s.Tong, 0))
FROM dbo.PhieuDoiTra AS p
LEFT JOIN (SELECT MaPDT, SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaHoan) AS Tong
           FROM dbo.CT_DoiTra GROUP BY MaPDT) AS s ON s.MaPDT = p.MaPDT
WHERE p.TongTienHoan <> ISNULL(s.Tong, 0);

-- B6. Hạng thành viên đúng theo tổng chi tiêu (TR4, QT11)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B6', CONCAT(N'KH ', kh.MaKH, N': hạng ', kh.MaHang, N', đúng là ', h.MaHang)
FROM dbo.KhachHang AS kh
CROSS APPLY (SELECT TOP (1) ht.MaHang FROM dbo.HangThanhVien AS ht
             WHERE ht.ChiTieuToiThieu <= kh.TongChiTieu ORDER BY ht.ChiTieuToiThieu DESC) AS h
WHERE kh.MaHang <> h.MaHang;

-- B7. Phiếu đổi trả thuộc giỏ hàng đã đặt (DADATHANG), có hóa đơn gốc
INSERT #Lech (Ma, ChiTiet)
SELECT 'B7', CONCAT(N'PDT ', p.MaPDT, N': giỏ ', p.MaGH, N' ', g.TrangThai)
FROM dbo.PhieuDoiTra AS p
JOIN dbo.GioHang AS g ON g.MaGH = p.MaGH
WHERE g.TrangThai <> 'DADATHANG' OR NOT EXISTS (SELECT 1 FROM dbo.HoaDon AS hd WHERE hd.MaGH = p.MaGH);

-- B8. Giao hàng chỉ gắn với HĐ ONLINE (TR13)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B8', CONCAT(N'HĐ ', gh.MaHD, N' kênh ', hd.KenhBan)
FROM dbo.GiaoHang AS gh
JOIN dbo.HoaDon AS hd ON hd.MaHD = gh.MaHD
WHERE hd.KenhBan <> 'ONLINE';

-- B9. Trạng thái giao hàng = trạng thái mới nhất trong LichSuGiaoHang (TR13 ghi lịch sử)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B9', CONCAT(N'HĐ ', gh.MaHD, N': ', gh.TrangThai, N', lịch sử ', ISNULL(ls.TrangThaiMoi, N'(trống)'))
FROM dbo.GiaoHang AS gh
OUTER APPLY (SELECT TOP (1) l.TrangThaiMoi FROM dbo.LichSuGiaoHang AS l
             WHERE l.MaHD = gh.MaHD ORDER BY l.MaLSGH DESC) AS ls
WHERE ls.TrangThaiMoi IS NULL OR ls.TrangThaiMoi <> gh.TrangThai;

-- B10. Giỏ có hóa đơn <=> giỏ DADATHANG; không còn giỏ DANGLAP (chỉ sống trong sp_BanHang) (TR1, TR10)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B10', CONCAT(N'Giỏ ', g.MaGH, N' ', g.TrangThai, IIF(hd.MaHD IS NULL, N', không có hóa đơn', CONCAT(N', HĐ ', hd.MaHD)))
FROM dbo.GioHang AS g
LEFT JOIN dbo.HoaDon AS hd ON hd.MaGH = g.MaGH
WHERE g.TrangThai = 'DANGLAP'
   OR (g.TrangThai = 'DADATHANG' AND hd.MaHD IS NULL)
   OR (g.TrangThai <> 'DADATHANG' AND hd.MaHD IS NOT NULL);

-- B11. Coupon đã dùng: đúng khách, đúng khuyến mãi (TR12)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B11', CONCAT(N'Coupon ', c.MaCode, N' -> HĐ ', c.MaHD)
FROM dbo.Coupon AS c
JOIN dbo.HoaDon  AS hd ON hd.MaHD = c.MaHD
JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
WHERE ISNULL(gh.MaKH, -1) <> c.MaKH OR ISNULL(hd.MaKM, -1) <> c.MaKM;

-- B12. Không quỹ nào âm cuối sổ (TR18, F6)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B12', CONCAT(N'Quỹ ', MaQuy, N' ', TenQuy, N': ', SoDu)
FROM dbo.fn_SoDuQuy('9999-12-31T23:59:59')
WHERE SoDu < 0;

-- B13. Không phiếu nhập nào trả NCC vượt tổng tiền (TR16, F5)
INSERT #Lech (Ma, ChiTiet)
SELECT 'B13', CONCAT(N'PN ', MaPN, N': tổng ', TongTien, N', đã trả ', DaTra)
FROM dbo.fn_CongNoPhieuNhap('9999-12-31T23:59:59')
WHERE ConNo < 0;

INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
SELECT N'B', c.Ten, N'0 dòng vi phạm',
       IIF(COUNT(l.ChiTiet) = 0, N'0',
           CONCAT(COUNT(l.ChiTiet), N' dòng, ví dụ: ', STRING_AGG(IIF(l.rn <= 5, l.ChiTiet, NULL), N'; '))),
       IIF(COUNT(l.ChiTiet) = 0, 1, 0)
FROM (VALUES (1, 'B1',  N'B1. Tồn kho khớp chứng từ (nhập - bán + trả - đổi ra + kiểm kê đã chốt)'),
             (2, 'B2',  N'B2. Tổng tiền hàng hóa đơn = tổng dòng giỏ (TR1)'),
             (3, 'B3',  N'B3. Hóa đơn nào cũng có dòng hàng đã chốt giá'),
             (4, 'B4',  N'B4. Tổng tiền phiếu nhập = tổng chi tiết (TR2)'),
             (5, 'B5',  N'B5. Tiền hoàn phiếu đổi trả = tổng chi tiết (TR5)'),
             (6, 'B6',  N'B6. Hạng thành viên khớp tổng chi tiêu (TR4)'),
             (7, 'B7',  N'B7. Phiếu đổi trả thuộc giỏ hàng đã đặt'),
             (8, 'B8',  N'B8. Giao hàng chỉ cho HĐ ONLINE'),
             (9, 'B9',  N'B9. Trạng thái giao hàng khớp lịch sử mới nhất'),
             (10, 'B10', N'B10. Giỏ có hóa đơn đúng khi DADATHANG, không còn giỏ DANGLAP'),
             (11, 'B11', N'B11. Coupon đã dùng đúng khách, đúng khuyến mãi'),
             (12, 'B12', N'B12. Không quỹ nào âm cuối sổ'),
             (13, 'B13', N'B13. Không phiếu nhập nào trả NCC vượt')) AS c (Thu, Ma, Ten)
LEFT JOIN (SELECT Ma, ChiTiet, ROW_NUMBER() OVER (PARTITION BY Ma ORDER BY ChiTiet) AS rn FROM #Lech) AS l
       ON l.Ma = c.Ma
GROUP BY c.Thu, c.Ten
ORDER BY c.Thu;
GO

/* =====================================================================
   C. VIEW VÀ HÀM CHẠY ĐƯỢC (đếm số dòng trả về)
   ===================================================================== */
DECLARE @Ds TABLE (Thu INT IDENTITY(1,1), Ten NVARCHAR(100), Lenh NVARCHAR(400));
INSERT @Ds (Ten, Lenh) VALUES
    (N'vw_TonKho',             N'SELECT @n = COUNT_BIG(*) FROM dbo.vw_TonKho'),
    (N'vw_ChiTietHoaDon',      N'SELECT @n = COUNT_BIG(*) FROM dbo.vw_ChiTietHoaDon'),
    (N'vw_DoanhThuThang',      N'SELECT @n = COUNT_BIG(*) FROM dbo.vw_DoanhThuThang'),
    (N'vw_KhachHangThanhVien', N'SELECT @n = COUNT_BIG(*) FROM dbo.vw_KhachHangThanhVien'),
    (N'vw_SoQuy',              N'SELECT @n = COUNT_BIG(*) FROM dbo.vw_SoQuy'),
    (N'vw_Web_SanPham',        N'SELECT @n = COUNT_BIG(*) FROM dbo.vw_Web_SanPham'),
    (N'vw_Web_BanChay',        N'SELECT @n = COUNT_BIG(*) FROM dbo.vw_Web_BanChay'),
    (N'fn_DoanhThuTheoNgay',   N'SELECT @n = COUNT_BIG(*) FROM dbo.fn_DoanhThuTheoNgay(''2000-01-01'', ''2100-12-31'')'),
    (N'fn_TopSanPhamBanChay',  N'SELECT @n = COUNT_BIG(*) FROM dbo.fn_TopSanPhamBanChay(5, ''2000-01-01'', ''2100-12-31'')'),
    (N'fn_GiaBanHienTai',      N'SELECT @n = COUNT_BIG(*) FROM dbo.fn_GiaBanHienTai(SYSDATETIME())'),
    (N'fn_CongNoPhieuNhap',    N'SELECT @n = COUNT_BIG(*) FROM dbo.fn_CongNoPhieuNhap(SYSDATETIME())'),
    (N'fn_SoDuQuy',            N'SELECT @n = COUNT_BIG(*) FROM dbo.fn_SoDuQuy(SYSDATETIME())'),
    (N'fn_AI_DuBaoBanHang',    N'SELECT @n = COUNT_BIG(*) FROM dbo.fn_AI_DuBaoBanHang(CAST(SYSDATETIME() AS DATE), 6)'),
    (N'fn_TongTonKhoSanPham',  N'SELECT @n = COUNT_BIG(*) FROM (SELECT dbo.fn_TongTonKhoSanPham(MaSP) AS v FROM dbo.SanPham) AS x'),
    (N'fn_TinhGiamGiaKM',      N'SELECT @n = COUNT_BIG(*) FROM (SELECT dbo.fn_TinhGiamGiaKM(MaKM, 1000000, SYSDATETIME()) AS v FROM dbo.KhuyenMai) AS x');

DECLARE @Thu INT = 1, @Max INT = (SELECT MAX(Thu) FROM @Ds), @Ten NVARCHAR(100), @Lenh NVARCHAR(400),
        @n BIGINT, @Msg NVARCHAR(2048);
WHILE @Thu <= @Max
BEGIN
    SELECT @Ten = Ten, @Lenh = Lenh, @n = NULL, @Msg = NULL FROM @Ds WHERE Thu = @Thu;
    BEGIN TRY
        EXEC sys.sp_executesql @Lenh, N'@n BIGINT OUTPUT', @n = @n OUTPUT;
    END TRY
    BEGIN CATCH
        SELECT @Msg = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'C', CONCAT(N'Chạy ', @Ten), N'Không lỗi',
            ISNULL(@Msg, CONCAT(@n, N' dòng')), IIF(@Msg IS NULL, 1, 0));
    SET @Thu += 1;
END
GO

/* =====================================================================
   D. NGHIỆP VỤ: mỗi ca BEGIN TRANSACTION -> thao tác -> ROLLBACK
   Sản phẩm thử = sản phẩm đang bán có tồn lớn nhất; nhân viên = người đang làm.
   ===================================================================== */

-- D1. Bán vượt tồn (QT6) -> 50012, tồn không đổi
DECLARE @So INT, @Msg NVARCHAR(2048), @Ds dbo.KieuDanhSachHang, @HD INT,
        @SP INT, @Ton INT, @TonSau INT, @NV INT;
SELECT TOP (1) @SP = sp.MaSP, @Ton = sp.SoLuongTon
FROM dbo.SanPham AS sp
WHERE sp.TrangThai = 1
ORDER BY sp.SoLuongTon DESC, sp.MaSP;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;

IF @SP IS NULL OR @NV IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D1. Bán vượt tồn', N'50012', N'Không có sản phẩm đang bán hoặc nhân viên đang làm', NULL);
ELSE
BEGIN
    INSERT @Ds (MaSP, SoLuong) VALUES (@SP, @Ton + 1);
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC dbo.sp_BanHang @MaNV = @NV, @DanhSach = @Ds, @MaHD = @HD OUTPUT;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    SELECT @TonSau = SoLuongTon FROM dbo.SanPham WHERE MaSP = @SP;
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D1. Bán ', @Ton + 1, N' cái MaSP ', @SP, N' (tồn ', @Ton, N')'),
            CONCAT(N'50012; tồn vẫn ', @Ton),
            CONCAT(IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)), N'; tồn ', @TonSau),
            IIF(@So = 50012 AND @TonSau = @Ton, 1, 0));
END
GO

-- D2. Bán 1 cái (khách lẻ, tiền mặt) rồi Quản lý hủy, cùng một transaction, cuối cùng ROLLBACK
--     TR1 trừ tồn + tính TongTienHang; sp_BanHang ghi phương thức thanh toán trên hóa đơn; TR7 trả tồn + DAHUY
DECLARE @So INT, @Msg NVARCHAR(2048), @Ds dbo.KieuDanhSachHang, @HD INT,
        @SP INT, @Ton INT, @NV INT, @QL INT, @Gia DECIMAL(12,0),
        @Ngay DATETIME2(0) = DATEADD(SECOND, -5, SYSDATETIME()),
        @TonBan INT, @TongTien DECIMAL(14,0), @PT VARCHAR(15), @ThanhTien DECIMAL(14,0),
        @TonHuy INT, @TTHuy VARCHAR(10), @TonCuoi INT, @ConHD INT;
SELECT TOP (1) @SP = sp.MaSP, @Ton = sp.SoLuongTon
FROM dbo.SanPham AS sp
WHERE sp.TrangThai = 1 AND sp.SoLuongTon > 0
ORDER BY sp.SoLuongTon DESC, sp.MaSP;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
SELECT TOP (1) @QL = nv.MaNV
FROM dbo.NhanVien AS nv JOIN dbo.VaiTro AS vt ON vt.MaVaiTro = nv.MaVaiTro
WHERE nv.TrangThai = 1 AND vt.TenVaiTro IN (N'Quản lý', N'Admin')
ORDER BY nv.MaNV;
SELECT @Gia = GiaHienTai FROM dbo.fn_GiaBanHienTai(@Ngay) WHERE MaSP = @SP;

IF @SP IS NULL OR @NV IS NULL OR @QL IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D2. Bán rồi hủy hóa đơn', N'Bán, hủy, ROLLBACK đều đúng',
            N'Không có sản phẩm còn hàng, nhân viên, hoặc Quản lý/Admin đang làm', NULL);
ELSE
BEGIN
    INSERT @Ds (MaSP, SoLuong) VALUES (@SP, 1);
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC dbo.sp_BanHang @MaNV = @NV, @DanhSach = @Ds, @NgayLap = @Ngay, @MaHD = @HD OUTPUT;

        SELECT @TonBan = SoLuongTon FROM dbo.SanPham WHERE MaSP = @SP;
        SELECT @TongTien = TongTienHang, @ThanhTien = ThanhTien FROM dbo.HoaDon WHERE MaHD = @HD;
        SELECT @PT = PhuongThuc FROM dbo.HoaDon WHERE MaHD = @HD;

        EXEC dbo.sp_HuyHoaDon @MaHD = @HD, @MaNV = @QL;

        SELECT @TonHuy = SoLuongTon FROM dbo.SanPham WHERE MaSP = @SP;
        SELECT @TTHuy = TrangThai FROM dbo.HoaDon WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    SELECT @TonCuoi = SoLuongTon FROM dbo.SanPham WHERE MaSP = @SP;
    SELECT @ConHD = COUNT(*) FROM dbo.HoaDon WHERE MaHD = @HD;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D2a. Bán 1 cái MaSP ', @SP, N' (tồn ', @Ton, N', giá hiện tại ', @Gia, N')'),
            CONCAT(N'Không lỗi; tồn ', @Ton - 1, N'; tổng tiền hàng ', @Gia, N'; thanh toán TIENMAT'),
            CONCAT(IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
                   N'; tồn ', @TonBan, N'; tổng tiền hàng ', @TongTien, N'; thanh toán ', @PT),
            IIF(@So IS NULL AND @TonBan = @Ton - 1 AND @TongTien = @Gia AND @PT = 'TIENMAT', 1, 0)),
           (N'D', N'D2b. Quản lý hủy hóa đơn vừa bán (TR7)',
            CONCAT(N'DAHUY; tồn về ', @Ton),
            CONCAT(N'Trạng thái ', ISNULL(@TTHuy, N'?'), N'; tồn ', @TonHuy),
            IIF(@So IS NULL AND @TTHuy = 'DAHUY' AND @TonHuy = @Ton, 1, 0)),
           (N'D', N'D2c. Sau ROLLBACK',
            CONCAT(N'Không còn hóa đơn; tồn ', @Ton),
            CONCAT(N'Số hóa đơn còn ', @ConHD, N'; tồn ', @TonCuoi),
            IIF(@ConHD = 0 AND @TonCuoi = @Ton, 1, 0));
END
GO

-- D3. CHECK giá bán > 0 và tồn >= 0 -> lỗi 547
DECLARE @SP INT = (SELECT MIN(MaSP) FROM dbo.SanPham), @So1 INT, @So2 INT, @Msg1 NVARCHAR(2048), @Msg2 NVARCHAR(2048);
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.SanPham SET GiaBan = -1 WHERE MaSP = @SP;
END TRY
BEGIN CATCH
    SELECT @So1 = ERROR_NUMBER(), @Msg1 = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.SanPham SET SoLuongTon = -1 WHERE MaSP = @SP;
END TRY
BEGIN CATCH
    SELECT @So2 = ERROR_NUMBER(), @Msg2 = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'D', CONCAT(N'D3a. UPDATE GiaBan = -1 (MaSP ', @SP, N')'), N'547, CK_SanPham_GiaBan',
        IIF(@So1 IS NULL, N'Không lỗi', CONCAT(@So1, N': ', LEFT(@Msg1, 200))),
        IIF(@So1 = 547 AND @Msg1 LIKE N'%CK_SanPham_GiaBan%', 1, 0)),
       (N'D', CONCAT(N'D3b. UPDATE SoLuongTon = -1 (MaSP ', @SP, N')'), N'547, CK_SanPham_SoLuongTon',
        IIF(@So2 IS NULL, N'Không lỗi', CONCAT(@So2, N': ', LEFT(@Msg2, 200))),
        IIF(@So2 = 547 AND @Msg2 LIKE N'%CK_SanPham_SoLuongTon%', 1, 0));
GO

-- D4. Đổi giá -> TR3 ghi LichSuGia (giá cũ, giá mới)
DECLARE @SP INT, @Gia DECIMAL(12,0), @So INT, @Msg NVARCHAR(2048), @Dem INT, @Cu DECIMAL(12,0), @Moi DECIMAL(12,0);
SELECT TOP (1) @SP = MaSP, @Gia = GiaBan FROM dbo.SanPham ORDER BY MaSP;
SET @Moi = @Gia + 1000;   -- tham số EXEC không nhận biểu thức
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_CapNhatGiaBan @MaSP = @SP, @GiaMoi = @Moi;
    SELECT @Dem = COUNT(*) FROM dbo.LichSuGia WHERE MaSP = @SP AND GiaCu = @Gia AND GiaMoi = @Gia + 1000;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'D', CONCAT(N'D4. Đổi giá MaSP ', @SP, N' ', @Gia, N' -> ', @Gia + 1000, N' (TR3)'),
        N'Không lỗi; có dòng LichSuGia đúng giá cũ/mới',
        CONCAT(IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)), N'; số dòng lịch sử khớp ', ISNULL(@Dem, 0)),
        IIF(@So IS NULL AND @Dem >= 1, 1, 0));
GO

-- D5. Thêm vào giỏ vượt tồn (QT-GH2) -> 50083
DECLARE @SP INT, @Ton INT, @Can INT, @KH INT = (SELECT MIN(MaKH) FROM dbo.KhachHang), @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @SP = sp.MaSP, @Ton = sp.SoLuongTon
FROM dbo.SanPham AS sp
WHERE sp.TrangThai = 1
ORDER BY sp.SoLuongTon DESC, sp.MaSP;

IF @SP IS NULL OR @KH IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D5. Thêm vào giỏ vượt tồn', N'50083', N'Không có sản phẩm đang bán hoặc khách hàng', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        SET @Can = @Ton + 1;
        EXEC dbo.sp_ThemVaoGioHang @MaKH = @KH, @MaSP = @SP, @SoLuong = @Can;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D5. KH ', @KH, N' thêm ', @Ton + 1, N' cái MaSP ', @SP, N' vào giỏ'),
            CONCAT(N'50083: Chỉ còn ', @Ton, N' sản phẩm trong kho.'),
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50083, 1, 0));
END
GO

-- D6. Trả vượt số đã mua (QT14) -> TR5 báo 50105
DECLARE @HD INT, @GH INT, @SP INT, @SL INT, @Gia DECIMAL(12,0), @NV INT, @PDT INT, @So INT, @Msg NVARCHAR(2048),
        @NgayLap DATETIME2(0);
SELECT TOP (1) @HD = hd.MaHD, @GH = hd.MaGH, @SP = ct.MaSP, @SL = ct.SoLuong, @Gia = ct.DonGia, @NgayLap = hd.NgayLap
FROM dbo.HoaDon AS hd JOIN dbo.CT_GioHang AS ct ON ct.MaGH = hd.MaGH   -- phiếu đổi trả ghi giỏ của hóa đơn
WHERE hd.TrangThai = 'HOANTHANH'
ORDER BY hd.MaHD, ct.MaSP;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;

IF @HD IS NULL OR @NV IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D6. Trả vượt số đã mua', N'50105', N'Không có hóa đơn HOANTHANH hoặc nhân viên', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        -- ngày đổi trả = ngày mua để qua được TR19 (trong 30 ngày), lỗi còn lại là của TR5
        INSERT dbo.PhieuDoiTra (MaGH, MaNV, NgayDoiTra, LoaiPhieu, LyDo) VALUES (@GH, @NV, @NgayLap, 'TRA', N'Kiểm thử file 23');
        SET @PDT = SCOPE_IDENTITY();
        INSERT dbo.CT_DoiTra (MaPDT, MaSP, SoLuong, DonGiaHoan) VALUES (@PDT, @SP, @SL + 1, @Gia);
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D6. Trả ', @SL + 1, N' cái MaSP ', @SP, N' của HĐ ', @HD, N' (mua ', @SL, N')'),
            N'50105 (TR5)',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50105, 1, 0));
END
GO

-- D7. Khôi phục hóa đơn đã hủy -> TR7 báo 50110
DECLARE @HD INT = (SELECT MIN(MaHD) FROM dbo.HoaDon WHERE TrangThai = 'DAHUY'), @So INT, @Msg NVARCHAR(2048);
IF @HD IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D7. Khôi phục hóa đơn đã hủy', N'50110', N'Không có hóa đơn DAHUY', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.HoaDon SET TrangThai = 'HOANTHANH' WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D7. UPDATE HĐ ', @HD, N' (DAHUY) về HOANTHANH'), N'50110 (TR7)',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50110, 1, 0));
END
GO

-- D8. Sửa chứng từ đổi trả -> TR6 báo 50109
DECLARE @PDT INT, @SP INT, @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @PDT = MaPDT, @SP = MaSP FROM dbo.CT_DoiTra ORDER BY MaPDT, MaSP;
IF @PDT IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D8. Sửa chi tiết đổi trả', N'50109', N'Không có phiếu đổi trả', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.CT_DoiTra SET SoLuong = SoLuong WHERE MaPDT = @PDT AND MaSP = @SP;  -- ghi lại đúng giá trị cũ vẫn bị chặn
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D8. UPDATE chi tiết phiếu đổi trả ', @PDT), N'50109 (TR6)',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50109, 1, 0));
END
GO

-- D9. Xóa nhân viên -> TR8 xóa mềm (còn dòng, TrangThai = 0)
DECLARE @NV INT = (SELECT MAX(MaNV) FROM dbo.NhanVien WHERE TrangThai = 1), @So INT, @Msg NVARCHAR(2048),
        @Con INT, @TT INT;
IF @NV IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D9. Xóa nhân viên', N'Xóa mềm', N'Không có nhân viên đang làm', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        DELETE dbo.NhanVien WHERE MaNV = @NV;
        SELECT @Con = COUNT(*), @TT = MAX(CAST(TrangThai AS INT)) FROM dbo.NhanVien WHERE MaNV = @NV;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D9. DELETE nhân viên MaNV ', @NV, N' (TR8)'), N'Còn 1 dòng, TrangThai = 0',
            CONCAT(IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)), N'; còn ', @Con, N' dòng, TrangThai ', @TT),
            IIF(@So IS NULL AND @Con = 1 AND @TT = 0, 1, 0));
END
GO

-- D10. Tăng chi tiêu lên ngưỡng hạng cao nhất -> TR4 nâng hạng
DECLARE @KH INT = (SELECT MIN(MaKH) FROM dbo.KhachHang), @HangCao INT, @NguongCao DECIMAL(14,0),
        @Hang INT, @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @HangCao = MaHang, @NguongCao = ChiTieuToiThieu FROM dbo.HangThanhVien ORDER BY ChiTieuToiThieu DESC;
IF @KH IS NULL OR @HangCao IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D10. Xét hạng', N'Lên hạng cao nhất', N'Không có khách hàng hoặc hạng', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.KhachHang SET TongChiTieu = IIF(TongChiTieu > @NguongCao, TongChiTieu, @NguongCao) WHERE MaKH = @KH;
        SELECT @Hang = MaHang FROM dbo.KhachHang WHERE MaKH = @KH;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D10. KH ', @KH, N' chi tiêu >= ', @NguongCao, N' (TR4)'), CONCAT(N'MaHang ', @HangCao),
            CONCAT(IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)), N'; MaHang ', @Hang),
            IIF(@So IS NULL AND @Hang = @HangCao, 1, 0));
END
GO

-- D11. Giá sale không thấp hơn giá bán -> TR11 báo 50201
DECLARE @SP INT, @Gia DECIMAL(12,0), @MaSale INT, @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @SP = sp.MaSP, @Gia = sp.GiaBan
FROM dbo.SanPham AS sp
WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_Sale AS c WHERE c.MaSP = sp.MaSP)
ORDER BY sp.MaSP;
IF @SP IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D11. Giá sale >= giá bán', N'50201', N'Mọi sản phẩm đều đã có trong đợt sale', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.Sale (TenSale, NgayBatDau, NgayKetThuc)
        VALUES (N'ZZ kiểm thử file 23', SYSDATETIME(), DATEADD(DAY, 1, SYSDATETIME()));
        SET @MaSale = SCOPE_IDENTITY();
        INSERT dbo.CT_Sale (MaSale, MaSP, GiaSale) VALUES (@MaSale, @SP, @Gia);
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D11. Sale MaSP ', @SP, N' giá ', @Gia, N' = giá bán (TR11)'), N'50201',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50201, 1, 0));
END
GO

-- D12. Giao hàng cho hóa đơn tại quầy -> TR13 báo 50301
DECLARE @HD INT, @So INT, @Msg NVARCHAR(2048);
SELECT @HD = MIN(hd.MaHD) FROM dbo.HoaDon AS hd
WHERE hd.KenhBan = 'TAIQUAY' AND hd.TrangThai = 'HOANTHANH' AND NOT EXISTS (SELECT 1 FROM dbo.GiaoHang AS g WHERE g.MaHD = hd.MaHD);
IF @HD IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D12. Giao hàng cho HĐ tại quầy', N'50301', N'Không có hóa đơn tại quầy', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.GiaoHang (MaHD, TenNguoiNhan, SoDienThoaiNhan, DiaChiNhan)
        VALUES (@HD, N'Kiểm thử file 23', '0900000000', N'Không có');
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D12. Giao hàng cho HĐ ', @HD, N' (TAIQUAY)'), N'50301 (TR13)',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50301, 1, 0));
END
GO

-- D13. Kiểm kê ghi sai tồn hệ thống -> TR15 báo 50402
DECLARE @SP INT, @Ton INT, @NV INT, @PKK INT, @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @SP = MaSP, @Ton = SoLuongTon FROM dbo.SanPham ORDER BY MaSP;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT dbo.PhieuKiemKe (MaNV, GhiChu) VALUES (@NV, N'Kiểm thử file 23');
    SET @PKK = SCOPE_IDENTITY();
    INSERT dbo.CT_KiemKe (MaPKK, MaSP, SoLuongHeThong, SoLuongThucTe) VALUES (@PKK, @SP, @Ton + 1, @Ton + 1);
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'D', CONCAT(N'D13. Kiểm kê MaSP ', @SP, N' ghi tồn hệ thống ', @Ton + 1, N' (thật ', @Ton, N')'), N'50402 (TR15)',
        IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50402, 1, 0));
GO

-- D14. Trả nhà cung cấp vượt công nợ -> TR16 báo 50501
DECLARE @PN INT, @ConNo DECIMAL(14,0), @NV INT, @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @PN = MaPN, @ConNo = ConNo FROM dbo.fn_CongNoPhieuNhap(SYSDATETIME()) ORDER BY MaPN;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
IF @PN IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D14. Trả NCC vượt công nợ', N'50501', N'Không có phiếu nhập', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.ThanhToanNCC (MaPN, MaNV, SoTien, PhuongThuc, GhiChu)
        VALUES (@PN, @NV, IIF(@ConNo > 0, @ConNo, 0) + 1, 'TIENMAT', N'Kiểm thử file 23');
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D14. Trả PN ', @PN, N' số tiền ', IIF(@ConNo > 0, @ConNo, 0) + 1, N' (còn nợ ', @ConNo, N')'),
            N'50501 (TR16)',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50501, 1, 0));
END
GO

-- D15. Chi quỹ vượt số dư -> TR18 báo 50602
DECLARE @Quy INT, @SoDu DECIMAL(14,0), @DM INT, @NV INT, @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @Quy = sd.MaQuy, @SoDu = sd.SoDu
FROM dbo.fn_SoDuQuy('9999-12-31T23:59:59') AS sd
JOIN dbo.QuyTien AS q ON q.MaQuy = sd.MaQuy
WHERE q.TrangThai = 1 AND q.NgayMo <= SYSDATETIME()
ORDER BY sd.MaQuy;
SELECT TOP (1) @DM = MaDMTC FROM dbo.DanhMucThuChi WHERE Loai = 'CHI' ORDER BY MaDMTC;
SELECT TOP (1) @NV = MaNV FROM dbo.NhanVien WHERE TrangThai = 1 ORDER BY MaNV;
IF @Quy IS NULL OR @DM IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D15. Chi quỹ vượt số dư', N'50602', N'Không có quỹ đang dùng hoặc danh mục chi', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, SoTien, NoiDung)
        VALUES (@Quy, @DM, @NV, IIF(@SoDu > 0, @SoDu, 0) + 1, N'Kiểm thử file 23');
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D15. Chi quỹ ', @Quy, N' số tiền ', IIF(@SoDu > 0, @SoDu, 0) + 1, N' (số dư ', @SoDu, N')'),
            N'50602 (TR18)',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50602, 1, 0));
END
GO

-- D16. Đăng ký web bằng SĐT đã có tài khoản -> 50200
DECLARE @SDT VARCHAR(15), @MaKH INT, @So INT, @Msg NVARCHAR(2048);
SELECT TOP (1) @SDT = kh.SoDienThoai
FROM dbo.TaiKhoanWeb AS tk JOIN dbo.KhachHang AS kh ON kh.MaKH = tk.MaKH
ORDER BY tk.MaKH;
IF @SDT IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D16. Đăng ký web trùng SĐT', N'50200', N'Chưa có tài khoản web nào', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC dbo.sp_Web_DangKy @HoTen = N'Kiểm thử file 23', @SoDienThoai = @SDT,
                               @MatKhauHash = 'PBKDF2$1$AA==$AA==', @MaKH = @MaKH OUTPUT;
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D16. Đăng ký web bằng SĐT đã có tài khoản', N'50200',
            IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
            IIF(@So = 50200, 1, 0));
END
GO

-- D17. Gợi ý AI với số gợi ý ngoài 1..20 -> 50806
DECLARE @KH INT = (SELECT MIN(MaKH) FROM dbo.KhachHang), @So INT, @Msg NVARCHAR(2048);
BEGIN TRY
    EXEC dbo.sp_Web_GoiYMuaCung @MaKH = @KH, @Top = 0;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'D', N'D17. sp_Web_GoiYMuaCung @Top = 0', N'50806',
        IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50806, 1, 0));
GO

-- D18. Sửa dòng giỏ của hóa đơn đã lập -> TR9 báo 50115 (dòng hàng của hóa đơn là chứng từ)
-- D19. Xóa hóa đơn khi chưa bật cờ ChoPhepXoaHoaDon -> TR7 báo 50114
DECLARE @HD INT, @GH INT, @SP INT, @So1 INT, @Msg1 NVARCHAR(2048), @So2 INT, @Msg2 NVARCHAR(2048);
SELECT TOP (1) @HD = hd.MaHD, @GH = hd.MaGH, @SP = ct.MaSP
FROM dbo.HoaDon AS hd JOIN dbo.CT_GioHang AS ct ON ct.MaGH = hd.MaGH
ORDER BY hd.MaHD DESC, ct.MaSP;
IF @HD IS NULL
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', N'D18-19. Khóa giỏ đã thành hóa đơn, chặn xóa hóa đơn', N'50115, 50114', N'Không có hóa đơn', NULL);
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.CT_GioHang SET SoLuong = SoLuong + 1 WHERE MaGH = @GH AND MaSP = @SP;
    END TRY
    BEGIN CATCH
        SELECT @So1 = ERROR_NUMBER(), @Msg1 = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', NULL;
    BEGIN TRY
        BEGIN TRANSACTION;
        DELETE dbo.HoaDon WHERE MaHD = @HD;
    END TRY
    BEGIN CATCH
        SELECT @So2 = ERROR_NUMBER(), @Msg2 = ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'D', CONCAT(N'D18. Sửa số lượng dòng giỏ ', @GH, N' (đã thành HĐ ', @HD, N')'), N'50115 (TR9)',
            IIF(@So1 IS NULL, N'Không lỗi', CONCAT(@So1, N': ', @Msg1)), IIF(@So1 = 50115, 1, 0)),
           (N'D', CONCAT(N'D19. DELETE HĐ ', @HD, N' khi chưa bật cờ'), N'50114 (TR7)',
            IIF(@So2 IS NULL, N'Không lỗi', CONCAT(@So2, N': ', @Msg2)), IIF(@So2 = 50114, 1, 0));
END
GO

/* =====================================================================
   E. PHÂN QUYỀN (ma trận 4.1, file 09 + GRANT của 11, 17, 18, 21, 22)
   HAS_PERMS_BY_NAME trong ngữ cảnh EXECUTE AS USER: 1 = được, 0 = không.
   ===================================================================== */
DECLARE @Q TABLE (Thu INT IDENTITY(1,1), NguoiDung SYSNAME, DoiTuong NVARCHAR(200), Quyen NVARCHAR(30),
                  Cot SYSNAME NULL, MongDoi BIT);
INSERT @Q (NguoiDung, DoiTuong, Quyen, Cot, MongDoi) VALUES
    (N'web.shop',    N'dbo.sp_Web_TimKhachHang',   N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_Web_XemGioHang',     N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_Web_DonHangCuaToi',  N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_Web_ChiTietDonHang', N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_Web_DangKy',         N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_Web_LayMatKhau',     N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_Web_GoiYMuaCung',    N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_ThemVaoGioHang',     N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.sp_ThanhToanGioHang',   N'EXECUTE', NULL, 1),
    (N'web.shop',    N'dbo.vw_Web_SanPham',        N'SELECT',  NULL, 1),
    (N'web.shop',    N'dbo.vw_Web_BanChay',        N'SELECT',  NULL, 1),
    (N'web.shop',    N'dbo.HangThanhVien',         N'SELECT',  N'TenHang', 1),
    (N'web.shop',    N'dbo.HoaDon',                N'SELECT',  N'MaGiaoDich', 0),
    (N'web.shop',    N'dbo.GioHang',               N'DELETE',  NULL, 0),
    (N'web.shop',    N'dbo.sp_HuyHoaDon',          N'EXECUTE', NULL, 0),
    (N'thungan.anh', N'dbo.sp_BanHang',            N'EXECUTE', NULL, 1),
    (N'thungan.anh', N'dbo.sp_HuyHoaDon',          N'EXECUTE', NULL, 0),
    (N'thungan.anh', N'dbo.PhieuNhap',             N'SELECT',  NULL, 0),
    (N'thungan.anh', N'dbo.SanPham',               N'UPDATE',  NULL, 0),
    (N'thukho.nam',  N'dbo.sp_NhapHang',           N'EXECUTE', NULL, 1),
    (N'thukho.nam',  N'dbo.sp_AI_DuBaoNhapHang',   N'EXECUTE', NULL, 1),
    (N'thukho.nam',  N'dbo.HoaDon',                N'SELECT',  NULL, 0),
    (N'thukho.nam',  N'dbo.SanPham',               N'UPDATE',  N'GiaBan', 0),
    (N'quanly.ha',   N'dbo.KhuyenMai',             N'UPDATE',  NULL, 1),
    (N'quanly.ha',   N'dbo.KhuyenMai',             N'DELETE',  NULL, 0),
    (N'quanly.ha',   N'dbo.NhanVien',              N'UPDATE',  N'LuongCoBan', 0),
    (N'admin.quan',  N'dbo.HoaDon',                N'DELETE',  NULL, 1);

DECLARE @Thu INT = 1, @Max INT = (SELECT MAX(Thu) FROM @Q), @U SYSNAME, @Dt NVARCHAR(200), @Qu NVARCHAR(30),
        @Cot SYSNAME, @Mong BIT, @Co INT, @Msg NVARCHAR(2048),
        @Lenh NVARCHAR(MAX) = N'EXECUTE AS USER = @U;
SET @Co = IIF(@Cot IS NULL, HAS_PERMS_BY_NAME(@Dt, N''OBJECT'', @Qu),
                            HAS_PERMS_BY_NAME(@Dt, N''OBJECT'', @Qu, @Cot, N''COLUMN''));
REVERT;';
WHILE @Thu <= @Max
BEGIN
    SELECT @U = NguoiDung, @Dt = DoiTuong, @Qu = Quyen, @Cot = Cot, @Mong = MongDoi, @Co = NULL, @Msg = NULL
    FROM @Q WHERE Thu = @Thu;
    BEGIN TRY
        EXEC sys.sp_executesql @Lenh,
             N'@U SYSNAME, @Dt NVARCHAR(200), @Qu NVARCHAR(30), @Cot SYSNAME, @Co INT OUTPUT',
             @U = @U, @Dt = @Dt, @Qu = @Qu, @Cot = @Cot, @Co = @Co OUTPUT;
    END TRY
    BEGIN CATCH
        SET @Msg = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
    INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
    VALUES (N'E', CONCAT(@U, N': ', @Qu, N' ', @Dt, IIF(@Cot IS NULL, N'', CONCAT(N' (', @Cot, N')'))),
            IIF(@Mong = 1, N'Được', N'Không được'),
            ISNULL(@Msg, CASE @Co WHEN 1 THEN N'Được' WHEN 0 THEN N'Không được' ELSE N'NULL (sai tên đối tượng/quyền)' END),
            IIF(@Msg IS NULL AND @Co = @Mong, 1, 0));
    SET @Thu += 1;
END
GO

/* =====================================================================
   Z. DỮ LIỆU KHÔNG ĐỔI + ĐẶT LẠI IDENTITY + KẾT QUẢ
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

INSERT #KetQua (Phan, Ca, MongDoi, ThucTe, Dat)
VALUES (N'Z', N'Mọi bảng giống hệt trước khi chạy (số dòng + checksum)', N'Không bảng nào đổi',
        LEFT(ISNULL(N'Đổi: ' + @Doi + N' (web đang chạy?)', N'Không bảng nào đổi'), 2500), IIF(@Doi IS NULL, 1, 0));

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

SELECT Phan AS [Phần], Ca, MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       CASE Dat WHEN 1 THEN N'Đạt' WHEN 0 THEN N'SAI' ELSE N'Bỏ qua' END AS [Đạt/SAI]
FROM #KetQua
ORDER BY Thu;

SELECT COUNT(*)                                 AS [Tổng số ca],
       SUM(IIF(Dat = 1, 1, 0))                  AS [Đạt],
       SUM(IIF(Dat = 0, 1, 0))                  AS [SAI],
       SUM(IIF(Dat IS NULL, 1, 0))              AS [Bỏ qua]
FROM #KetQua;
GO
