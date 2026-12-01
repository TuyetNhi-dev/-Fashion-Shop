/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 18: view vw_Web_BanChay cho tab "Bán chạy" và nhãn Best Seller trên website
   Chạy sau file 11 (cần role r_WebApp). Chạy lại được nhiều lần.
   Chỉ tính hóa đơn HOANTHANH; không lộ doanh thu, chỉ số lượng bán theo sản phẩm.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

CREATE OR ALTER VIEW dbo.vw_Web_BanChay
AS
SELECT bt.MaSP, SUM(ct.SoLuong) AS SoLuongBan
FROM dbo.CT_HoaDon AS ct
JOIN dbo.HoaDon    AS hd ON hd.MaHD = ct.MaHD
JOIN dbo.BienThe   AS bt ON bt.MaBT = ct.MaBT
WHERE hd.TrangThai = 'HOANTHANH'
GROUP BY bt.MaSP;
GO

GRANT SELECT ON dbo.vw_Web_BanChay TO r_WebApp;
GO

-- Tự kiểm tra: tổng số lượng của view bằng tổng tính trực tiếp
IF (SELECT SUM(CAST(SoLuongBan AS BIGINT)) FROM dbo.vw_Web_BanChay)
   <> (SELECT SUM(CAST(ct.SoLuong AS BIGINT)) FROM dbo.CT_HoaDon ct
       JOIN dbo.HoaDon hd ON hd.MaHD = ct.MaHD WHERE hd.TrangThai = 'HOANTHANH')
    THROW 50299, N'18: vw_Web_BanChay sai tổng.', 1;
PRINT N'18_Web_BanChay: tự kiểm tra đạt.';
GO
