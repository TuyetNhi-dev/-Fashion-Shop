/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 18: view vw_Web_BanChay cho tab "Bán chạy" và nhãn Best Seller trên website
   Chạy sau file 11 (cần role r_WebApp). Chạy lại được nhiều lần.
   Chỉ tính hóa đơn HOANTHANH; không lộ doanh thu, chỉ số lượng bán theo mẫu sản phẩm.
   Mẫu = các màu/size cùng TenSP và thương hiệu; MaSP của view là mã nhỏ nhất của mẫu
   (= vw_Web_SanPham.MaSPDaiDien, F4, file 22).
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

CREATE OR ALTER VIEW dbo.vw_Web_BanChay
AS
SELECT m.MaSPDaiDien AS MaSP, SUM(ct.SoLuong) AS SoLuongBan
FROM dbo.HoaDon     AS hd
JOIN dbo.CT_GioHang AS ct ON ct.MaGH = hd.MaGH
JOIN dbo.SanPham    AS sp ON sp.MaSP = ct.MaSP
JOIN (SELECT TenSP, MaTH, MIN(MaSP) AS MaSPDaiDien FROM dbo.SanPham GROUP BY TenSP, MaTH) AS m
  ON m.TenSP = sp.TenSP AND m.MaTH = sp.MaTH
WHERE hd.TrangThai = 'HOANTHANH'
GROUP BY m.MaSPDaiDien;
GO

GRANT SELECT ON dbo.vw_Web_BanChay TO r_WebApp;
GO

-- Tự kiểm tra: tổng số lượng của view bằng tổng tính trực tiếp
IF (SELECT SUM(CAST(SoLuongBan AS BIGINT)) FROM dbo.vw_Web_BanChay)
   <> (SELECT SUM(CAST(ct.SoLuong AS BIGINT)) FROM dbo.CT_GioHang ct
       JOIN dbo.HoaDon hd ON hd.MaGH = ct.MaGH WHERE hd.TrangThai = 'HOANTHANH')
    THROW 50299, N'18: vw_Web_BanChay sai tổng.', 1;
PRINT N'18_Web_BanChay: tự kiểm tra đạt.';
GO
