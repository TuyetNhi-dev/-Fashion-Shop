/* =====================================================================
   Kịch bản 5.4 - GIỎ HÀNG: HAI KHÁCH CÙNG THANH TOÁN MÓN CUỐI CÙNG - CHUẨN BỊ
   Chạy 9_DonDep.sql trước (để hóa đơn tiếp theo là MaHD 24, như báo cáo).
   - Túi tote da Đen (MaBT 40, SP012-M02-FREE) chỉ còn 1 cái (ghi thẳng tồn để
     dựng tình huống; 9_DonDep.sql tính lại sau).
   - Khách A (MaKH 4) và khách B (MaKH 6) cùng bỏ túi vào giỏ bằng sp_ThemVaoGioHang.
     Cả hai đều thành công vì giỏ không trừ tồn, không giữ hàng (QT-GH2).
   Sau đó: 4_GioHang_KhachA.sql, trong vòng 2 giây chạy 4_GioHang_KhachB.sql.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF EXISTS (SELECT 1 FROM dbo.HoaDon WHERE MaHD > 23) OR EXISTS (SELECT 1 FROM dbo.GioHang WHERE MaGH > 10)
BEGIN
    RAISERROR(N'Còn hóa đơn hoặc giỏ hàng của các kịch bản trước: chạy 9_DonDep.sql trước rồi chạy lại.', 16, 1);
    RETURN;
END

UPDATE dbo.BienThe SET SoLuongTon = 1 WHERE MaBT = 40;

EXEC dbo.sp_ThemVaoGioHang @MaKH = 4, @MaBT = 40, @SoLuong = 1;   -- khách A
EXEC dbo.sp_ThemVaoGioHang @MaKH = 6, @MaBT = 40, @SoLuong = 1;   -- khách B

SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (VALUES
    (N'Tồn MaBT 40 (SP012-M02-FREE)', 1, (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 40)),
    (N'Giỏ DANGMUA của KH4 có 1 túi', 1,
        (SELECT SUM(ct.SoLuong) FROM dbo.GioHang AS gh JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
         WHERE gh.MaKH = 4 AND gh.TrangThai = 'DANGMUA' AND ct.MaBT = 40)),
    (N'Giỏ DANGMUA của KH6 có 1 túi', 1,
        (SELECT SUM(ct.SoLuong) FROM dbo.GioHang AS gh JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
         WHERE gh.MaKH = 6 AND gh.TrangThai = 'DANGMUA' AND ct.MaBT = 40)),
    (N'Số món khác trong hai giỏ', 0,
        (SELECT COUNT(*) FROM dbo.GioHang AS gh JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
         WHERE gh.MaKH IN (4, 6) AND gh.TrangThai = 'DANGMUA' AND ct.MaBT <> 40)),
    (N'Hóa đơn tiếp theo', 24, (SELECT CAST(IDENT_CURRENT(N'dbo.HoaDon') AS INT) + 1))
) AS v ([Kiểm tra], [Mong đợi], [Thực tế]);
GO
