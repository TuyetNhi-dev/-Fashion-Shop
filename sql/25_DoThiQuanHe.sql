/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 25: các con đường truy xuất trên ĐỒ THỊ QUAN HỆ (15 bảng lõi)

   Chỉ có SELECT, chạy lại được nhiều lần, không ghi dữ liệu. Chạy sau file 05
   (kết quả mẫu trong design/DoThiQuanHe.md lấy từ dữ liệu file 05).
   Cách dựng đồ thị (7 bước) và hình: design/DoThiQuanHe.md, hinh/dothi_quanhe.png.

   Nút của đồ thị (sau bước mịn hóa B6):
     1 SanPham      2 DanhMuc      3 MauSac       4 KichCo       5 KhachHang
     6 GioHang      7 CT_GioHang   8 HoaDon       9 KhuyenMai   10 NhanVien
    11 PhieuNhap   12 CT_PhieuNhap 13 NhaCungCap  14 PhieuDoiTra 15 CT_DoiTra
   Cung có hướng (nút có khóa ngoại -> nút được tham chiếu):
     1->2, 1->3, 1->4, 2->2 (MaDMCha), 6->5, 7->6, 7->1, 8->6, 8->9, 8->10,
     11->13, 11->10, 12->11, 12->1, 14->6, 14->10, 15->14, 15->1 (MaSP, MaSPDoi)
   Nút vào (không có cung đến): 7, 8, 12, 15.

   Ký hiệu con đường: "a—b" đi theo cung a->b. Hai con đường gặp nhau ở cùng một
   nút thì nối lại bằng dấu "+", ví dụ "8—6 + 7—6—5": hóa đơn và dòng giỏ cùng
   đến nút 6 GioHang.
   ===================================================================== */
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

/* ---------------------------------------------------------------------
   CĐ1. 7—6—5 + 7—1—2   (CT_GioHang → GioHang → KhachHang; CT_GioHang → SanPham → DanhMuc)
   Ý nghĩa: khách hàng X đã mua (giỏ DADATHANG) và đang để trong giỏ (DANGMUA)
   những sản phẩm nào, thuộc danh mục gì. Phục vụ: chăm sóc khách, gợi ý sản phẩm.
   --------------------------------------------------------------------- */
SELECT kh.HoTen, g.MaGH, g.TrangThai AS TrangThaiGio, sp.SKU, sp.TenSP, dm.TenDM,
       ct.SoLuong, ct.DonGia
FROM dbo.CT_GioHang AS ct
JOIN dbo.GioHang    AS g  ON g.MaGH  = ct.MaGH     -- 7—6
JOIN dbo.KhachHang  AS kh ON kh.MaKH = g.MaKH      -- 6—5
JOIN dbo.SanPham    AS sp ON sp.MaSP = ct.MaSP     -- 7—1
JOIN dbo.DanhMuc    AS dm ON dm.MaDM = sp.MaDM     -- 1—2
WHERE kh.MaKH = 1
ORDER BY g.MaGH, sp.SKU;
GO

/* ---------------------------------------------------------------------
   CĐ2. 8—6 + 7—6 + 7—1—2, 7—1—3, 7—1—4
        (HoaDon → GioHang ← CT_GioHang → SanPham → DanhMuc, MauSac, KichCo)
   Ý nghĩa: hóa đơn X gồm những sản phẩm nào, danh mục, màu, size, số lượng,
   đơn giá đã chốt. Phục vụ: in lại hóa đơn, tra cứu khi khách đổi trả.
   --------------------------------------------------------------------- */
SELECT hd.MaHD, hd.NgayLap, sp.SKU, sp.TenSP, dm.TenDM, ms.TenMau, kc.TenKichCo,
       ct.SoLuong, ct.DonGia, ct.ThanhTien
FROM dbo.HoaDon     AS hd
JOIN dbo.GioHang    AS g  ON g.MaGH      = hd.MaGH      -- 8—6
JOIN dbo.CT_GioHang AS ct ON ct.MaGH     = g.MaGH       -- 7—6
JOIN dbo.SanPham    AS sp ON sp.MaSP     = ct.MaSP      -- 7—1
JOIN dbo.DanhMuc    AS dm ON dm.MaDM     = sp.MaDM      -- 1—2
JOIN dbo.MauSac     AS ms ON ms.MaMau    = sp.MaMau     -- 1—3
JOIN dbo.KichCo     AS kc ON kc.MaKichCo = sp.MaKichCo  -- 1—4
WHERE hd.MaHD = 23
ORDER BY sp.SKU;
GO

/* ---------------------------------------------------------------------
   CĐ3. 8—9 + 8—10 + 8—6—5   (HoaDon → KhuyenMai; HoaDon → NhanVien; HoaDon → GioHang → KhachHang)
   Ý nghĩa: các hóa đơn dùng mã khuyến mãi HE2026: của khách nào, thu ngân nào
   lập (đơn online không có thu ngân), được giảm bao nhiêu. Phục vụ: đối soát khuyến mãi.
   --------------------------------------------------------------------- */
SELECT hd.MaHD, hd.NgayLap, hd.KenhBan, km.MaCode,
       ISNULL(kh.HoTen, N'(khách lẻ)')   AS KhachHang,
       ISNULL(nv.HoTen, N'(đơn online)') AS ThuNgan,
       hd.TongTienHang, hd.GiamGiaKM, hd.ThanhTien, hd.TrangThai
FROM dbo.HoaDon         AS hd
JOIN dbo.KhuyenMai      AS km ON km.MaKM = hd.MaKM     -- 8—9
LEFT JOIN dbo.NhanVien  AS nv ON nv.MaNV = hd.MaNV     -- 8—10
JOIN dbo.GioHang        AS g  ON g.MaGH  = hd.MaGH     -- 8—6
LEFT JOIN dbo.KhachHang AS kh ON kh.MaKH = g.MaKH      -- 6—5
WHERE km.MaCode = 'HE2026'
ORDER BY hd.NgayLap;
GO

/* ---------------------------------------------------------------------
   CĐ4. 8—9   (HoaDon → KhuyenMai)
   Ý nghĩa: hiệu quả từng chương trình khuyến mãi: số hóa đơn hoàn thành đã dùng,
   tổng tiền đã giảm, doanh thu mang lại. Phục vụ: quản lý đánh giá khuyến mãi.
   --------------------------------------------------------------------- */
SELECT km.MaCode, km.TenKM, COUNT(hd.MaHD) AS SoHoaDon,
       ISNULL(SUM(hd.GiamGiaKM), 0) AS TongGiam, ISNULL(SUM(hd.ThanhTien), 0) AS DoanhThu
FROM dbo.KhuyenMai   AS km
LEFT JOIN dbo.HoaDon AS hd ON hd.MaKM = km.MaKM AND hd.TrangThai = 'HOANTHANH'   -- 8—9
GROUP BY km.MaKM, km.MaCode, km.TenKM
ORDER BY SoHoaDon DESC, km.MaKM;
GO

/* ---------------------------------------------------------------------
   CĐ5. 12—11—13 + 12—1—2—2   (CT_PhieuNhap → PhieuNhap → NhaCungCap; CT_PhieuNhap → SanPham → DanhMuc → DanhMuc cha)
   Ý nghĩa: mỗi nhà cung cấp đã cung cấp bao nhiêu hàng của nhóm danh mục nào
   (Áo, Quần, Đầm váy, Phụ kiện), tổng tiền nhập. Phục vụ: chọn nhà cung cấp, đàm phán giá.
   --------------------------------------------------------------------- */
SELECT ncc.TenNCC, ISNULL(cha.TenDM, dm.TenDM) AS NhomDanhMuc,
       SUM(ct.SoLuong) AS SoLuongNhap,
       SUM(CAST(ct.SoLuong AS DECIMAL(14,0)) * ct.DonGiaNhap) AS TienNhap
FROM dbo.CT_PhieuNhap AS ct
JOIN dbo.PhieuNhap    AS pn  ON pn.MaPN   = ct.MaPN      -- 12—11
JOIN dbo.NhaCungCap   AS ncc ON ncc.MaNCC = pn.MaNCC     -- 11—13
JOIN dbo.SanPham      AS sp  ON sp.MaSP   = ct.MaSP      -- 12—1
JOIN dbo.DanhMuc      AS dm  ON dm.MaDM   = sp.MaDM      -- 1—2
LEFT JOIN dbo.DanhMuc AS cha ON cha.MaDM  = dm.MaDMCha   -- 2—2 (cung khuyên)
GROUP BY ncc.TenNCC, ISNULL(cha.TenDM, dm.TenDM)
ORDER BY ncc.TenNCC, NhomDanhMuc;
GO

/* ---------------------------------------------------------------------
   CĐ6. 12—11—13 + 12—11—10 + 12—1   (CT_PhieuNhap → PhieuNhap → NhaCungCap, NhanVien; CT_PhieuNhap → SanPham)
   Ý nghĩa: lịch sử nhập của một mẫu sản phẩm: phiếu nào, ngày nào, nhà cung cấp,
   thủ kho nhập, giá nhập so với giá bán hiện tại (lãi gộp mỗi cái).
   Phục vụ: kiểm tra giá vốn, truy vết lô hàng.
   --------------------------------------------------------------------- */
SELECT pn.MaPN, pn.NgayNhap, ncc.TenNCC, nv.HoTen AS ThuKho, sp.SKU,
       ct.SoLuong, ct.DonGiaNhap, sp.GiaBan, sp.GiaBan - ct.DonGiaNhap AS LaiGopMoiCai
FROM dbo.CT_PhieuNhap AS ct
JOIN dbo.PhieuNhap    AS pn  ON pn.MaPN   = ct.MaPN      -- 12—11
JOIN dbo.NhaCungCap   AS ncc ON ncc.MaNCC = pn.MaNCC     -- 11—13
JOIN dbo.NhanVien     AS nv  ON nv.MaNV   = pn.MaNV      -- 11—10
JOIN dbo.SanPham      AS sp  ON sp.MaSP   = ct.MaSP      -- 12—1
WHERE sp.TenSP = N'Áo thun cổ tròn Basic'
ORDER BY pn.NgayNhap, sp.SKU;
GO

/* ---------------------------------------------------------------------
   CĐ7. 15—14—6—5 + 15—14—10 + 15—1
        (CT_DoiTra → PhieuDoiTra → GioHang → KhachHang; PhieuDoiTra → NhanVien; CT_DoiTra → SanPham)
   Ý nghĩa: các phiếu TRẢ hàng: khách nào trả món gì, nhân viên nào xử lý,
   hoàn bao nhiêu tiền. Phục vụ: theo dõi hàng bị trả, chất lượng sản phẩm.
   --------------------------------------------------------------------- */
SELECT p.MaPDT, p.NgayDoiTra, ISNULL(kh.HoTen, N'(khách lẻ)') AS KhachHang,
       nv.HoTen AS NhanVienXuLy, sp.SKU, sp.TenSP, d.SoLuong, d.DonGiaHoan, p.LyDo
FROM dbo.CT_DoiTra      AS d
JOIN dbo.PhieuDoiTra    AS p  ON p.MaPDT = d.MaPDT     -- 15—14
JOIN dbo.GioHang        AS g  ON g.MaGH  = p.MaGH      -- 14—6
LEFT JOIN dbo.KhachHang AS kh ON kh.MaKH = g.MaKH      -- 6—5
JOIN dbo.NhanVien       AS nv ON nv.MaNV = p.MaNV      -- 14—10
JOIN dbo.SanPham        AS sp ON sp.MaSP = d.MaSP      -- 15—1
WHERE p.LoaiPhieu = 'TRA'
ORDER BY p.MaPDT;
GO

/* ---------------------------------------------------------------------
   CĐ8. 15—1—3, 15—1—4 (qua MaSP) + 15—1—3, 15—1—4 (qua MaSPDoi) + 15—14—6—5
   Ý nghĩa: các phiếu ĐỔI hàng: khách đổi từ màu/size nào sang màu/size nào
   của cùng mẫu. Phục vụ: biết size nào hay bị đổi để điều chỉnh nhập hàng, bảng size.
   --------------------------------------------------------------------- */
SELECT p.MaPDT, ISNULL(kh.HoTen, N'(khách lẻ)') AS KhachHang, sp.TenSP,
       m1.TenMau AS MauCu, k1.TenKichCo AS SizeCu,
       m2.TenMau AS MauMoi, k2.TenKichCo AS SizeMoi, d.SoLuong
FROM dbo.CT_DoiTra      AS d
JOIN dbo.PhieuDoiTra    AS p   ON p.MaPDT     = d.MaPDT      -- 15—14
JOIN dbo.GioHang        AS g   ON g.MaGH      = p.MaGH       -- 14—6
LEFT JOIN dbo.KhachHang AS kh  ON kh.MaKH     = g.MaKH       -- 6—5
JOIN dbo.SanPham        AS sp  ON sp.MaSP     = d.MaSP       -- 15—1 (hàng khách mang lại)
JOIN dbo.MauSac         AS m1  ON m1.MaMau    = sp.MaMau     -- 1—3
JOIN dbo.KichCo         AS k1  ON k1.MaKichCo = sp.MaKichCo  -- 1—4
JOIN dbo.SanPham        AS sp2 ON sp2.MaSP    = d.MaSPDoi    -- 15—1 (hàng đổi sang)
JOIN dbo.MauSac         AS m2  ON m2.MaMau    = sp2.MaMau    -- 1—3
JOIN dbo.KichCo         AS k2  ON k2.MaKichCo = sp2.MaKichCo -- 1—4
WHERE p.LoaiPhieu = 'DOI'
ORDER BY p.MaPDT;
GO

/* ---------------------------------------------------------------------
   CĐ9. 14—6 + 8—6   (PhieuDoiTra → GioHang ← HoaDon)
   Ý nghĩa: mỗi phiếu đổi trả thuộc hóa đơn nào, kênh bán nào, lập sau ngày mua
   bao nhiêu ngày, còn trong hạn 30 ngày không. Phục vụ: kiểm tra quy định đổi trả (QT14).
   --------------------------------------------------------------------- */
SELECT p.MaPDT, p.LoaiPhieu, hd.MaHD, hd.KenhBan, hd.NgayLap, p.NgayDoiTra,
       DATEDIFF(DAY, hd.NgayLap, p.NgayDoiTra) AS SoNgaySauKhiMua,
       IIF(DATEDIFF(DAY, hd.NgayLap, p.NgayDoiTra) <= 30, N'Trong hạn', N'Quá hạn') AS HanDoiTra
FROM dbo.PhieuDoiTra AS p
JOIN dbo.GioHang     AS g  ON g.MaGH  = p.MaGH    -- 14—6
JOIN dbo.HoaDon      AS hd ON hd.MaGH = g.MaGH    -- 8—6
ORDER BY p.MaPDT;
GO

/* ---------------------------------------------------------------------
   CĐ10. 12—1 + 7—1 (+ 7—6 + 8—6) + 15—1   (ba con đường cùng đến nút 1 SanPham)
   Ý nghĩa: thẻ kho của các sản phẩm từng bị đổi trả: tổng nhập, tổng bán
   (hóa đơn HOANTHANH), hàng trả về, hàng đổi ra, tồn theo chứng từ so với tồn hiện tại.
   Phục vụ: kiểm tra tồn kho (RBTV R6.3). Phần chênh lệch kiểm kê (bảng CT_KiemKe, file 14)
   nằm ngoài 15 bảng lõi nên không tính ở đây.
   --------------------------------------------------------------------- */
WITH Nhap AS (
    SELECT MaSP, SUM(SoLuong) AS SL FROM dbo.CT_PhieuNhap GROUP BY MaSP                -- 12—1
), Ban AS (
    SELECT ct.MaSP, SUM(ct.SoLuong) AS SL
    FROM dbo.CT_GioHang AS ct
    JOIN dbo.GioHang    AS g  ON g.MaGH  = ct.MaGH                                      -- 7—6
    JOIN dbo.HoaDon     AS hd ON hd.MaGH = g.MaGH AND hd.TrangThai = 'HOANTHANH'        -- 8—6
    GROUP BY ct.MaSP                                                                    -- 7—1
), Tra AS (
    SELECT MaSP, SUM(SoLuong) AS SL FROM dbo.CT_DoiTra GROUP BY MaSP                   -- 15—1
), DoiRa AS (
    SELECT MaSPDoi AS MaSP, SUM(SoLuong) AS SL FROM dbo.CT_DoiTra
    WHERE MaSPDoi IS NOT NULL GROUP BY MaSPDoi                                          -- 15—1 (MaSPDoi)
)
SELECT sp.SKU, sp.TenSP,
       ISNULL(n.SL, 0) AS Nhap, ISNULL(b.SL, 0) AS Ban, ISNULL(t.SL, 0) AS TraVe, ISNULL(d.SL, 0) AS DoiRa,
       ISNULL(n.SL, 0) - ISNULL(b.SL, 0) + ISNULL(t.SL, 0) - ISNULL(d.SL, 0) AS TonTheoChungTu,
       sp.SoLuongTon AS TonHienTai
FROM dbo.SanPham AS sp
LEFT JOIN Nhap  AS n ON n.MaSP = sp.MaSP
LEFT JOIN Ban   AS b ON b.MaSP = sp.MaSP
LEFT JOIN Tra   AS t ON t.MaSP = sp.MaSP
LEFT JOIN DoiRa AS d ON d.MaSP = sp.MaSP
WHERE t.MaSP IS NOT NULL OR d.MaSP IS NOT NULL
ORDER BY sp.SKU;
GO

/* ---------------------------------------------------------------------
   CĐ11. 8—10 + 11—10 + 14—10   (HoaDon, PhieuNhap, PhieuDoiTra cùng đến nút 10 NhanVien)
   Ý nghĩa: khối lượng công việc của từng nhân viên: số hóa đơn đã lập (doanh thu),
   số phiếu nhập, số phiếu đổi trả đã xử lý. Phục vụ: đánh giá, tính thưởng nhân viên.
   --------------------------------------------------------------------- */
SELECT nv.MaNV, nv.HoTen,
       ISNULL(h.SoHD, 0) AS SoHoaDon, ISNULL(h.DoanhThu, 0) AS DoanhThu,
       ISNULL(n.SoPN, 0) AS SoPhieuNhap, ISNULL(d.SoPDT, 0) AS SoPhieuDoiTra
FROM dbo.NhanVien AS nv
LEFT JOIN (SELECT MaNV, COUNT(*) AS SoHD, SUM(ThanhTien) AS DoanhThu
           FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' GROUP BY MaNV) AS h ON h.MaNV = nv.MaNV   -- 8—10
LEFT JOIN (SELECT MaNV, COUNT(*) AS SoPN FROM dbo.PhieuNhap GROUP BY MaNV) AS n ON n.MaNV = nv.MaNV -- 11—10
LEFT JOIN (SELECT MaNV, COUNT(*) AS SoPDT FROM dbo.PhieuDoiTra GROUP BY MaNV) AS d ON d.MaNV = nv.MaNV -- 14—10
WHERE h.MaNV IS NOT NULL OR n.MaNV IS NOT NULL OR d.MaNV IS NOT NULL
ORDER BY nv.MaNV;
GO
