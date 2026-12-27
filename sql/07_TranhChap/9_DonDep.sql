/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 07_TranhChap/9_DonDep.sql: trả CSDL về dữ liệu mẫu sau các kịch bản tranh chấp
   - Đảo phần điểm, chi tiêu và lượt khuyến mãi các hóa đơn demo (MaHD > 23)
     đã cộng (giống TR7).
   - Xóa hóa đơn demo, rồi dòng giỏ và giỏ demo (MaGH > 28). Hóa đơn là chứng từ,
     TR7 chặn DELETE (50114); script này bật cờ của phiên
         EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', 1;
     để TR7 cho xóa, xóa xong tắt cờ ngay. Phải xóa hóa đơn trước dòng giỏ:
     TR9 chặn sửa/xóa dòng của giỏ đã thành hóa đơn.
   - Tính lại tồn MỌI sản phẩm = nhập - bán (HOANTHANH) + hàng trả về - hàng đổi ra
     (sửa luôn các lần ghi thẳng tồn của 0_ChuanBi, kịch bản 1, 2, 4; TR7 không hoàn
     tồn khi xóa bằng cờ).
   - Đặt lại IDENTITY về MAX: hóa đơn tiếp theo là MaHD 24, giỏ tiếp theo là MaGH 29.
   Giữ nguyên ALLOW_SNAPSHOT_ISOLATION ON (không ảnh hưởng các file khác).
   Chạy lại được nhiều lần. Đóng các cửa sổ kịch bản đang chạy dở trước khi chạy.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET XACT_ABORT ON;

DECLARE @MaHDCuoi INT = 23,   -- hóa đơn cuối của file 05
        @MaGHCuoi INT = 28,   -- giỏ hàng cuối của file 05
        @Loi NVARCHAR(2048), @m INT;

BEGIN TRY
    IF EXISTS (SELECT 1 FROM dbo.PhieuDoiTra WHERE MaGH > @MaGHCuoi)
        THROW 50000, N'Có phiếu đổi trả trên hóa đơn demo (chi tiết đổi trả không xóa được, TR6): chạy lại từ file 01 đến 05.', 1;
    -- Sau file 08: xóa MaHD > 23 sẽ xóa cả 200.000 hóa đơn thử nhưng còn phiếu nhập bù và khách thử tải
    IF EXISTS (SELECT 1 FROM dbo.PhieuNhap WHERE GhiChu = N'Phiếu nhập bù cho dữ liệu thử tải (file 08)')
        THROW 50000, N'CSDL đang có dữ liệu thử tải của file 08, 9_DonDep không trả về dữ liệu mẫu được: chạy lại từ file 01 đến 05.', 1;
    -- Hóa đơn demo phải nằm trên giỏ demo, nếu không xóa giỏ sẽ bỏ sót
    IF EXISTS (SELECT 1 FROM dbo.HoaDon WHERE MaHD > @MaHDCuoi AND MaGH <= @MaGHCuoi)
        THROW 50000, N'Có hóa đơn demo lập từ giỏ của dữ liệu mẫu: chạy lại từ file 01 đến 05.', 1;

    BEGIN TRANSACTION;

    -- 1. Đảo phần hóa đơn demo HOANTHANH đã cộng cho khách (hóa đơn DAHUY thì TR7 đã đảo rồi)
    UPDATE kh
    SET DiemTichLuy = IIF(kh.DiemTichLuy + c.DiemHoan > 0, kh.DiemTichLuy + c.DiemHoan, 0),
        TongChiTieu = IIF(kh.TongChiTieu > c.ChiTieu, kh.TongChiTieu - c.ChiTieu, 0)
    FROM dbo.KhachHang AS kh
    JOIN (SELECT gh.MaKH, SUM(hd.DiemSuDung - hd.DiemTichDuoc) AS DiemHoan, SUM(hd.ThanhTien) AS ChiTieu
          FROM dbo.HoaDon AS hd
          JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
          WHERE hd.MaHD > @MaHDCuoi AND hd.TrangThai = 'HOANTHANH' AND gh.MaKH IS NOT NULL
          GROUP BY gh.MaKH) AS c ON c.MaKH = kh.MaKH;            -- TR4 xét lại hạng

    UPDATE km
    SET SoLuotDaDung = IIF(km.SoLuotDaDung > c.SoLan, km.SoLuotDaDung - c.SoLan, 0)
    FROM dbo.KhuyenMai AS km
    JOIN (SELECT MaKM, COUNT(*) AS SoLan
          FROM dbo.HoaDon
          WHERE MaHD > @MaHDCuoi AND TrangThai = 'HOANTHANH' AND MaKM IS NOT NULL
          GROUP BY MaKM) AS c ON c.MaKM = km.MaKM;

    -- 2. Xóa hóa đơn demo (bật cờ cho TR7), rồi dòng giỏ (TR9 cho xóa vì giỏ hết hóa đơn), rồi giỏ
    EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', 1;
    DELETE dbo.HoaDon WHERE MaHD > @MaHDCuoi;
    EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', NULL;

    DELETE dbo.CT_GioHang WHERE MaGH > @MaGHCuoi;
    DELETE dbo.GioHang    WHERE MaGH > @MaGHCuoi;

    -- 3. Tồn kho = nhập - bán + hàng trả về - hàng đổi ra (truy vấn đối chiếu mục 2.4)
    UPDATE sp
    SET SoLuongTon = x.TonDung
    FROM dbo.SanPham AS sp
    CROSS APPLY (SELECT
                   ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaSP = sp.MaSP), 0)
                 - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_GioHang AS ct
                           JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
                           WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaSP = sp.MaSP), 0)
                 + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSP = sp.MaSP), 0)
                 - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSPDoi = sp.MaSP), 0) AS TonDung) AS x
    WHERE sp.SoLuongTon <> x.TonDung;

    COMMIT TRANSACTION;

    -- 4. IDENTITY về MAX (mã tiếp theo = MAX + 1)
    SELECT @m = ISNULL(MAX(MaHD), 0) FROM dbo.HoaDon;
    DBCC CHECKIDENT (N'dbo.HoaDon', RESEED, @m) WITH NO_INFOMSGS;
    SELECT @m = ISNULL(MAX(MaGH), 0) FROM dbo.GioHang;
    DBCC CHECKIDENT (N'dbo.GioHang', RESEED, @m) WITH NO_INFOMSGS;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', NULL;   -- lỗi giữa chừng cũng không để cờ bật
    SET @Loi = CONCAT(N'Dọn dữ liệu lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    THROW 50000, @Loi, 1;
END CATCH;

/* ---------- Tự kiểm tra: khớp số liệu sau file 05 ---------- */
SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (VALUES
    (N'Số hóa đơn',           23, (SELECT COUNT(*) FROM dbo.HoaDon)),
    (N'Số giỏ hàng',          28, (SELECT COUNT(*) FROM dbo.GioHang)),
    (N'Số dòng CT_GioHang',   53, (SELECT COUNT(*) FROM dbo.CT_GioHang)),
    (N'Hóa đơn tiếp theo',    24, (SELECT CAST(IDENT_CURRENT(N'dbo.HoaDon') AS INT) + 1)),
    (N'Giỏ tiếp theo',        29, (SELECT CAST(IDENT_CURRENT(N'dbo.GioHang') AS INT) + 1)),
    (N'Cờ ChoPhepXoaHoaDon đã tắt', 0, (SELECT COUNT(*) WHERE SESSION_CONTEXT(N'ChoPhepXoaHoaDon') IS NOT NULL)),
    (N'KH4, KH6 có giỏ đang mua', 0, (SELECT COUNT(*) FROM dbo.GioHang WHERE MaKH IN (4, 6) AND TrangThai = 'DANGMUA')),
    (N'Số sản phẩm lệch tồn (nhập - bán + trả về - đổi ra)', 0,
        (SELECT COUNT(*) FROM dbo.SanPham AS sp
         WHERE sp.SoLuongTon <>
                 ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaSP = sp.MaSP), 0)
               - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_GioHang AS ct
                         JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
                         WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaSP = sp.MaSP), 0)
               + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSP = sp.MaSP), 0)
               - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSPDoi = sp.MaSP), 0)))
) AS v ([Kiểm tra], [Mong đợi], [Thực tế]);
GO
