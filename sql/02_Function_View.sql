/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 02: 4 function (F1-F4) và 4 view (V1-V4)
   Chạy sau file 01. Chạy lại được nhiều lần (CREATE OR ALTER).
   Quy ước doanh thu: chỉ tính hóa đơn HOANTHANH; tiền hoàn tính theo
   ngày lập phiếu trả (PhieuDoiTra.NgayDoiTra), không theo ngày mua.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   F1. fn_TinhGiamGiaKM: số tiền giảm của mã khuyến mãi (QT8, QT13)
   - Trả về NULL nếu mã không áp dụng được: không tồn tại, đang tắt,
     ngoài thời hạn, đơn chưa đạt DonToiThieu, hoặc đã hết lượt.
     sp_BanHang dựa vào NULL để báo lỗi 50017.
   - PHANTRAM: @TongTien × % rồi chặn trần GiamToiDa; SOTIEN: số tiền cố định.
   - Không giảm quá tiền hàng; làm tròn XUỐNG tới hàng nghìn.
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_TinhGiamGiaKM
(
    @MaKM     INT,
    @TongTien DECIMAL(14,0),
    @Ngay     DATETIME2(0)
)
RETURNS DECIMAL(14,0)
AS
BEGIN
    DECLARE @Giam DECIMAL(14,0);

    -- FLOOR nằm ngay trong biểu thức: gán decimal lẻ vào DECIMAL(14,0) sẽ làm tròn
    -- GẦN NHẤT (999,6 -> 1.000) trước khi kịp FLOOR, sai quy tắc làm tròn xuống
    SELECT @Giam = FLOOR(
               (SELECT MIN(v)  -- MIN bỏ qua NULL: không có trần thì không chặn
                FROM (VALUES (CASE km.LoaiGiam WHEN 'PHANTRAM' THEN @TongTien * km.GiaTriGiam / 100
                                               ELSE km.GiaTriGiam END),
                             (CASE km.LoaiGiam WHEN 'PHANTRAM' THEN km.GiamToiDa END),
                             (@TongTien)) AS t(v)
               ) / 1000) * 1000
    FROM dbo.KhuyenMai AS km
    WHERE km.MaKM = @MaKM
      AND km.TrangThai = 1
      AND @Ngay BETWEEN km.NgayBatDau AND km.NgayKetThuc
      AND @TongTien >= km.DonToiThieu
      AND km.SoLuotDaDung < km.SoLuotToiDa;

    RETURN @Giam;
END;
GO

/* =====================================================================
   F2. fn_TongTonKhoSanPham: tổng tồn của mọi màu/size cùng mẫu với @MaSP
   (cùng TenSP và cùng thương hiệu). Mã không tồn tại trả về 0.
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_TongTonKhoSanPham (@MaSP INT)
RETURNS INT
AS
BEGIN
    RETURN (SELECT ISNULL(SUM(cung.SoLuongTon), 0)
            FROM dbo.SanPham AS sp
            JOIN dbo.SanPham AS cung ON cung.TenSP = sp.TenSP AND cung.MaTH = sp.MaTH
            WHERE sp.MaSP = @MaSP);
END;
GO

/* =====================================================================
   F3. fn_DoanhThuTheoNgay: doanh thu, giảm giá và tiền hoàn theo ngày
   Inline TVF. Ngày chỉ có phiếu trả (không có bán) vẫn hiện ra nhờ FULL JOIN,
   nên DoanhThuThuan của một ngày có thể âm.
   CAST(datetime2 AS DATE) vẫn seek được index trên NgayLap (mục 6).
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_DoanhThuTheoNgay (@Tu DATE, @Den DATE)
RETURNS TABLE
AS
RETURN
WITH Ban AS (
    SELECT CAST(NgayLap AS DATE)                          AS Ngay,
           COUNT(*)                                       AS SoHoaDon,
           SUM(TongTienHang)                              AS TongTienHang,
           SUM(GiamGiaKM)                                 AS GiamGiaKM,
           SUM(GiamGiaTV)                                 AS GiamGiaTV,
           CAST(SUM(DiemSuDung) AS DECIMAL(14,0)) * 1000  AS GiamDiem,  -- 1 điểm = 1.000đ
           SUM(ThanhTien)                                 AS DoanhThuBan
    FROM dbo.HoaDon
    WHERE TrangThai = 'HOANTHANH'
      AND CAST(NgayLap AS DATE) BETWEEN @Tu AND @Den
    GROUP BY CAST(NgayLap AS DATE)
),
Hoan AS (
    SELECT CAST(NgayDoiTra AS DATE) AS Ngay,
           SUM(TongTienHoan)        AS TienHoan
    FROM dbo.PhieuDoiTra
    WHERE LoaiPhieu = 'TRA'
      AND CAST(NgayDoiTra AS DATE) BETWEEN @Tu AND @Den
    GROUP BY CAST(NgayDoiTra AS DATE)
)
SELECT COALESCE(b.Ngay, h.Ngay)                          AS Ngay,
       ISNULL(b.SoHoaDon, 0)                             AS SoHoaDon,
       ISNULL(b.TongTienHang, 0)                         AS TongTienHang,
       ISNULL(b.GiamGiaKM, 0)                            AS GiamGiaKM,
       ISNULL(b.GiamGiaTV, 0)                            AS GiamGiaTV,
       ISNULL(b.GiamDiem, 0)                             AS GiamDiem,
       ISNULL(b.DoanhThuBan, 0)                          AS DoanhThuBan,
       ISNULL(h.TienHoan, 0)                             AS TienHoan,
       ISNULL(b.DoanhThuBan, 0) - ISNULL(h.TienHoan, 0)  AS DoanhThuThuan
FROM Ban AS b
FULL JOIN Hoan AS h ON h.Ngay = b.Ngay;
GO

/* =====================================================================
   F4. fn_TopSanPhamBanChay: top @Top mẫu sản phẩm theo số lượng bán
   Gộp mọi màu/size cùng TenSP và thương hiệu thành một dòng; MaSP là mã nhỏ
   nhất của mẫu (đại diện). Dòng hàng của hóa đơn = CT_GioHang của giỏ.
   TienHangBan = SUM(CT_GioHang.ThanhTien), tức giá trước giảm giá cấp hóa đơn.
   Người gọi tự ORDER BY SoLuongBan DESC (TOP trong TVF không bảo đảm thứ tự trả về).
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_TopSanPhamBanChay (@Top INT, @Tu DATE, @Den DATE)
RETURNS TABLE
AS
RETURN
SELECT TOP (@Top)
       m.MaSPDaiDien           AS MaSP,
       sp.TenSP,
       th.TenTH,
       SUM(ct.SoLuong)         AS SoLuongBan,
       COUNT(DISTINCT hd.MaHD) AS SoHoaDon,
       SUM(ct.ThanhTien)       AS TienHangBan
FROM dbo.HoaDon     AS hd
JOIN dbo.CT_GioHang AS ct ON ct.MaGH = hd.MaGH
JOIN dbo.SanPham    AS sp ON sp.MaSP = ct.MaSP
JOIN dbo.ThuongHieu AS th ON th.MaTH = sp.MaTH
-- mã đại diện lấy trên cả mẫu, không chỉ các màu/size đã bán (khớp file 18, 22 và website)
JOIN (SELECT TenSP, MaTH, MIN(MaSP) AS MaSPDaiDien FROM dbo.SanPham GROUP BY TenSP, MaTH) AS m
  ON m.TenSP = sp.TenSP AND m.MaTH = sp.MaTH
WHERE hd.TrangThai = 'HOANTHANH'
  AND CAST(hd.NgayLap AS DATE) BETWEEN @Tu AND @Den
GROUP BY sp.TenSP, sp.MaTH, th.TenTH, m.MaSPDaiDien
ORDER BY SoLuongBan DESC, TienHangBan DESC, m.MaSPDaiDien;  -- MaSP để kết quả hòa nhau luôn ổn định
GO

/* =====================================================================
   V1. vw_TonKho: tồn kho theo sản phẩm (mỗi màu × size) và tình trạng (QT3)
   Website (r_WebApp) được SELECT view này, nên không đưa giá nhập vào.
   ===================================================================== */
CREATE OR ALTER VIEW dbo.vw_TonKho
AS
SELECT sp.MaSP,
       sp.SKU,
       sp.TenSP,
       dm.TenDM,
       th.TenTH,
       ms.TenMau,
       kc.TenKichCo,
       kc.ThuTu       AS ThuTuKichCo,
       sp.GiaBan,
       sp.SoLuongTon,
       sp.TonToiThieu,
       CASE WHEN sp.SoLuongTon = 0               THEN N'Hết hàng'
            WHEN sp.SoLuongTon <= sp.TonToiThieu THEN N'Sắp hết'
            ELSE N'Còn hàng' END  AS TinhTrang,
       sp.TrangThai               AS DangKinhDoanh
FROM dbo.SanPham    AS sp
JOIN dbo.DanhMuc    AS dm ON dm.MaDM     = sp.MaDM
JOIN dbo.ThuongHieu AS th ON th.MaTH     = sp.MaTH
JOIN dbo.MauSac     AS ms ON ms.MaMau    = sp.MaMau
JOIN dbo.KichCo     AS kc ON kc.MaKichCo = sp.MaKichCo;
GO

/* =====================================================================
   V2. vw_ChiTietHoaDon: mỗi dòng hàng kèm thông tin đầu hóa đơn (in / tra cứu)
   Dòng hàng = CT_GioHang của giỏ đã chốt; khách = GioHang.MaKH.
   Không lấy Email/địa chỉ khách: thu ngân chỉ được xem vài cột KhachHang (mục 7.1).
   ===================================================================== */
CREATE OR ALTER VIEW dbo.vw_ChiTietHoaDon
AS
SELECT hd.MaHD,
       hd.NgayLap,
       hd.KenhBan,
       hd.TrangThai,
       hd.MaGH,
       gh.MaKH,
       ISNULL(kh.HoTen, N'Khách lẻ') AS TenKhachHang,
       kh.SoDienThoai                AS SoDienThoaiKH,
       hd.MaNV,
       nv.HoTen                      AS ThuNgan,
       km.MaCode,
       ct.MaSP,
       sp.SKU,
       sp.TenSP,
       ms.TenMau,
       kc.TenKichCo,
       ct.SoLuong,
       ct.DonGia,
       ct.ThanhTien                  AS ThanhTienDong,
       hd.TongTienHang,
       hd.GiamGiaKM,
       hd.GiamGiaTV,
       hd.DiemSuDung,
       hd.DiemTichDuoc,
       hd.ThanhTien
FROM dbo.HoaDon          AS hd
JOIN dbo.GioHang         AS gh ON gh.MaGH     = hd.MaGH
JOIN dbo.CT_GioHang      AS ct ON ct.MaGH     = hd.MaGH
JOIN dbo.SanPham         AS sp ON sp.MaSP     = ct.MaSP
JOIN dbo.MauSac          AS ms ON ms.MaMau    = sp.MaMau
JOIN dbo.KichCo          AS kc ON kc.MaKichCo = sp.MaKichCo
LEFT JOIN dbo.KhachHang  AS kh ON kh.MaKH     = gh.MaKH
LEFT JOIN dbo.NhanVien   AS nv ON nv.MaNV     = hd.MaNV
LEFT JOIN dbo.KhuyenMai  AS km ON km.MaKM     = hd.MaKM;
GO

/* =====================================================================
   V3. vw_DoanhThuThang: doanh thu bán, tiền hoàn, doanh thu thuần theo tháng
   Cộng dồn từ F3 nên tổng các ngày luôn khớp tổng tháng.
   ===================================================================== */
CREATE OR ALTER VIEW dbo.vw_DoanhThuThang
AS
SELECT YEAR(Ngay)          AS Nam,
       MONTH(Ngay)         AS Thang,
       SUM(SoHoaDon)       AS SoHoaDon,
       SUM(TongTienHang)   AS TongTienHang,
       SUM(GiamGiaKM)      AS GiamGiaKM,
       SUM(GiamGiaTV)      AS GiamGiaTV,
       SUM(GiamDiem)       AS GiamDiem,
       SUM(DoanhThuBan)    AS DoanhThuBan,
       SUM(TienHoan)       AS TienHoan,
       SUM(DoanhThuThuan)  AS DoanhThuThuan
FROM dbo.fn_DoanhThuTheoNgay('00010101', '99991231')
GROUP BY YEAR(Ngay), MONTH(Ngay);
GO

/* =====================================================================
   V4. vw_KhachHangThanhVien: khách, hạng, điểm, số lần mua, lần mua gần nhất
   Chỉ đếm hóa đơn HOANTHANH; khách chưa mua lần nào có SoLanMua = 0.
   ===================================================================== */
CREATE OR ALTER VIEW dbo.vw_KhachHangThanhVien
AS
SELECT kh.MaKH,
       kh.HoTen,
       kh.SoDienThoai,
       kh.MaHang,
       h.TenHang,
       h.TyLeGiam,
       kh.DiemTichLuy,
       kh.TongChiTieu,
       kh.NgayDangKy,
       ISNULL(m.SoLanMua, 0) AS SoLanMua,
       m.LanMuaGanNhat
FROM dbo.KhachHang      AS kh
JOIN dbo.HangThanhVien  AS h ON h.MaHang = kh.MaHang
LEFT JOIN (SELECT gh.MaKH, COUNT(*) AS SoLanMua, MAX(hd.NgayLap) AS LanMuaGanNhat
           FROM dbo.HoaDon AS hd
           JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
           WHERE hd.TrangThai = 'HOANTHANH' AND gh.MaKH IS NOT NULL
           GROUP BY gh.MaKH) AS m ON m.MaKH = kh.MaKH;
GO

/* =====================================================================
   TỰ KIỂM TRA F1 (tiền nên phải có ca kiểm thử)
   Chỉ chạy khi KhuyenMai còn trống (lần chạy đầu, trước file 05):
   chèn mã thử trong transaction, so kết quả, ROLLBACK.
   ROLLBACK không trả lại giá trị IDENTITY đã cấp, nên RESEED về 0 để
   dữ liệu mẫu ở file 05 vẫn bắt đầu từ MaKM = 1.
   ===================================================================== */
IF NOT EXISTS (SELECT 1 FROM dbo.KhuyenMai)
BEGIN
    DECLARE @Ngay DATETIME2(0) = '2026-06-15T10:00:00';
    DECLARE @Ca TABLE (TenCa NVARCHAR(100), ThucTe DECIMAL(14,0), MongDoi DECIMAL(14,0));
    DECLARE @A INT, @B INT, @C INT, @D INT, @E INT, @SoLoi INT;

    BEGIN TRANSACTION;

    INSERT dbo.KhuyenMai (MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa,
                          NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai)
    VALUES ('ZZTEST_A', N'Thử: giảm 30.000',        'SOTIEN',   30000, 0,      NULL,  '2026-01-01', '2026-12-31', 100, 0, 1),
           ('ZZTEST_B', N'Thử: 15%, trần 50.000',   'PHANTRAM', 15,    100000, 50000, '2026-01-01', '2026-12-31', 100, 0, 1),
           ('ZZTEST_C', N'Thử: hết hạn',            'SOTIEN',   30000, 0,      NULL,  '2025-01-01', '2025-12-31', 100, 0, 1),
           ('ZZTEST_D', N'Thử: hết lượt',           'SOTIEN',   30000, 0,      NULL,  '2026-01-01', '2026-12-31', 5,   5, 1),
           ('ZZTEST_E', N'Thử: đang tắt',           'SOTIEN',   30000, 0,      NULL,  '2026-01-01', '2026-12-31', 100, 0, 0);

    SELECT @A = MAX(IIF(MaCode = 'ZZTEST_A', MaKM, NULL)),
           @B = MAX(IIF(MaCode = 'ZZTEST_B', MaKM, NULL)),
           @C = MAX(IIF(MaCode = 'ZZTEST_C', MaKM, NULL)),
           @D = MAX(IIF(MaCode = 'ZZTEST_D', MaKM, NULL)),
           @E = MAX(IIF(MaCode = 'ZZTEST_E', MaKM, NULL))
    FROM dbo.KhuyenMai;

    INSERT @Ca VALUES
        (N'SOTIEN 30.000 trên đơn 658.000 (như HĐ5)',   dbo.fn_TinhGiamGiaKM(@A, 658000,  @Ngay), 30000),
        (N'SOTIEN không vượt tiền hàng, làm tròn xuống', dbo.fn_TinhGiamGiaKM(@A, 25500,   @Ngay), 25000),
        (N'15% × 123.456 = 18.518,4 -> 18.000',          dbo.fn_TinhGiamGiaKM(@B, 123456,  @Ngay), 18000),
        (N'15% × 1.000.000 bị chặn trần 50.000',         dbo.fn_TinhGiamGiaKM(@B, 1000000, @Ngay), 50000),
        (N'Đơn 99.000 chưa đạt tối thiểu 100.000',       dbo.fn_TinhGiamGiaKM(@B, 99000,   @Ngay), NULL),
        (N'Mã hết hạn',                                  dbo.fn_TinhGiamGiaKM(@C, 658000,  @Ngay), NULL),
        (N'Mã hết lượt',                                 dbo.fn_TinhGiamGiaKM(@D, 658000,  @Ngay), NULL),
        (N'Mã đang tắt',                                 dbo.fn_TinhGiamGiaKM(@E, 658000,  @Ngay), NULL),
        (N'Mã không tồn tại',                            dbo.fn_TinhGiamGiaKM(-1, 658000,  @Ngay), NULL);

    ROLLBACK TRANSACTION;
    DBCC CHECKIDENT ('dbo.KhuyenMai', RESEED, 0) WITH NO_INFOMSGS;

    SELECT TenCa, ThucTe, MongDoi,
           IIF(ISNULL(ThucTe, -1) = ISNULL(MongDoi, -1), N'Đạt', N'SAI') AS KetQua
    FROM @Ca;

    SELECT @SoLoi = COUNT(*) FROM @Ca WHERE ISNULL(ThucTe, -1) <> ISNULL(MongDoi, -1);
    IF @SoLoi > 0
        THROW 50000, N'fn_TinhGiamGiaKM trả sai, xem bảng kết quả kiểm tra.', 1;
END
GO

/* =====================================================================
   KIỂM TRA SAU KHI TẠO: phải đủ 4 function và 4 view
   ===================================================================== */
IF (SELECT COUNT(*) FROM sys.objects
    WHERE name IN (N'fn_TinhGiamGiaKM', N'fn_TongTonKhoSanPham', N'fn_DoanhThuTheoNgay', N'fn_TopSanPhamBanChay',
                   N'vw_TonKho', N'vw_ChiTietHoaDon', N'vw_DoanhThuThang', N'vw_KhachHangThanhVien')) <> 8
    THROW 50000, N'Thiếu function hoặc view, kiểm tra lại script.', 1;

SELECT name AS TenDoiTuong, type_desc AS Loai
FROM sys.objects
WHERE type IN ('FN', 'IF', 'V') AND is_ms_shipped = 0
ORDER BY type, name;
GO
