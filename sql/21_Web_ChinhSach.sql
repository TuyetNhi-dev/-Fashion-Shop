/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 21: quyền đọc cho trang "Chính sách khách hàng" của website (/ChinhSach)
   Trang hiển thị bảng hạng thành viên và đơn vị vận chuyển lấy thẳng từ CSDL,
   nên r_WebApp cần đọc đúng các cột công khai (mức cột, như file 09).
   Chạy sau file 11 và 13. Chạy lại được nhiều lần.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

GRANT SELECT (TenHang, ChiTieuToiThieu, TyLeGiam) ON dbo.HangThanhVien  TO r_WebApp;
GRANT SELECT (TenDVVC, TrangThai)                 ON dbo.DonViVanChuyen TO r_WebApp;  -- không lộ SĐT đối tác
GO

-- Tự kiểm tra dưới quyền web.shop: đọc được cột công khai, không đọc được cột khác
DECLARE @n INT;
EXECUTE AS USER = 'web.shop';
SELECT @n = COUNT(*) FROM dbo.HangThanhVien WHERE TyLeGiam >= 0;
SELECT @n = COUNT(*) FROM dbo.DonViVanChuyen WHERE TrangThai = 1;
REVERT;
BEGIN TRY
    EXECUTE AS USER = 'web.shop';
    SELECT @n = COUNT(SoDienThoai) FROM dbo.DonViVanChuyen;
    REVERT;
    THROW 50799, N'21 sai: web.shop đọc được SĐT đơn vị vận chuyển.', 1;
END TRY
BEGIN CATCH
    IF USER_NAME() = 'web.shop' REVERT;
    IF ERROR_NUMBER() <> 230 THROW;  -- 230 = bị chặn quyền mức cột
    PRINT N'21_Web_ChinhSach: tự kiểm tra đạt (đọc được cột công khai, cột khác bị chặn).';
END CATCH
GO
