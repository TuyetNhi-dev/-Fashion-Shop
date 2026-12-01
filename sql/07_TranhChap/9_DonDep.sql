/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 07_TranhChap/9_DonDep.sql: trả CSDL về dữ liệu mẫu sau các kịch bản tranh chấp
   - Xóa hóa đơn demo (MaHD > 23) cùng chi tiết, thanh toán; đảo phần điểm,
     chi tiêu và lượt khuyến mãi các hóa đơn đó đã cộng (giống TR7).
   - Xóa giỏ hàng demo (MaGH > 10) cùng chi tiết.
   - Tính lại tồn MỌI biến thể = nhập - bán (HOANTHANH) + hàng trả về - hàng đổi ra
     (sửa luôn các lần ghi thẳng tồn của 0_ChuanBi, kịch bản 1, 2, 4).
   - Đặt lại IDENTITY về MAX: hóa đơn tiếp theo là MaHD 24.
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
        @MaGHCuoi INT = 10,   -- giỏ hàng cuối của file 05
        @Loi NVARCHAR(2048), @m INT;

BEGIN TRY
    IF EXISTS (SELECT 1 FROM dbo.PhieuDoiTra WHERE MaHD > @MaHDCuoi)
        THROW 50000, N'Có phiếu đổi trả trên hóa đơn demo (chi tiết đổi trả không xóa được, TR6): chạy lại từ file 01 đến 05.', 1;
    -- Sau file 08: xóa MaHD > 23 sẽ xóa cả 200.000 hóa đơn thử nhưng còn phiếu nhập bù và khách thử tải
    IF EXISTS (SELECT 1 FROM dbo.PhieuNhap WHERE GhiChu = N'Phiếu nhập bù cho dữ liệu thử tải (file 08)')
        THROW 50000, N'CSDL đang có dữ liệu thử tải của file 08, 9_DonDep không trả về dữ liệu mẫu được: chạy lại từ file 01 đến 05.', 1;

    BEGIN TRANSACTION;

    -- 1. Giỏ demo (phải xóa trước hóa đơn vì GioHang.MaHD tham chiếu HoaDon)
    DELETE dbo.CT_GioHang WHERE MaGH > @MaGHCuoi;
    DELETE dbo.GioHang    WHERE MaGH > @MaGHCuoi;

    -- 2. Đảo phần hóa đơn demo HOANTHANH đã cộng cho khách (hóa đơn DAHUY thì TR7 đã đảo rồi)
    UPDATE kh
    SET DiemTichLuy = IIF(kh.DiemTichLuy + c.DiemHoan > 0, kh.DiemTichLuy + c.DiemHoan, 0),
        TongChiTieu = IIF(kh.TongChiTieu > c.ChiTieu, kh.TongChiTieu - c.ChiTieu, 0)
    FROM dbo.KhachHang AS kh
    JOIN (SELECT MaKH, SUM(DiemSuDung - DiemTichDuoc) AS DiemHoan, SUM(ThanhTien) AS ChiTieu
          FROM dbo.HoaDon
          WHERE MaHD > @MaHDCuoi AND TrangThai = 'HOANTHANH' AND MaKH IS NOT NULL
          GROUP BY MaKH) AS c ON c.MaKH = kh.MaKH;            -- TR4 xét lại hạng

    UPDATE km
    SET SoLuotDaDung = IIF(km.SoLuotDaDung > c.SoLan, km.SoLuotDaDung - c.SoLan, 0)
    FROM dbo.KhuyenMai AS km
    JOIN (SELECT MaKM, COUNT(*) AS SoLan
          FROM dbo.HoaDon
          WHERE MaHD > @MaHDCuoi AND TrangThai = 'HOANTHANH' AND MaKM IS NOT NULL
          GROUP BY MaKM) AS c ON c.MaKM = km.MaKM;

    -- 3. Xóa hóa đơn demo. Tắt TR1 trong lúc xóa chi tiết: TR1 chặn sửa chi tiết hóa đơn đã hủy,
    --    và tồn kho được tính lại toàn bộ ở bước 4. DISABLE/ENABLE nằm trong transaction.
    DELETE dbo.ThanhToan WHERE MaHD > @MaHDCuoi;
    DISABLE TRIGGER dbo.trg_CTHoaDon_TonKho ON dbo.CT_HoaDon;
    DELETE dbo.CT_HoaDon WHERE MaHD > @MaHDCuoi;
    ENABLE TRIGGER dbo.trg_CTHoaDon_TonKho ON dbo.CT_HoaDon;
    DELETE dbo.HoaDon WHERE MaHD > @MaHDCuoi;

    -- 4. Tồn kho = nhập - bán + hàng trả về - hàng đổi ra (truy vấn đối chiếu mục 2.4)
    UPDATE bt
    SET SoLuongTon = x.TonDung
    FROM dbo.BienThe AS bt
    CROSS APPLY (SELECT
                   ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaBT = bt.MaBT), 0)
                 - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_HoaDon AS ct
                           JOIN dbo.HoaDon AS hd ON hd.MaHD = ct.MaHD
                           WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaBT = bt.MaBT), 0)
                 + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaBT = bt.MaBT), 0)
                 - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaBTDoi = bt.MaBT), 0) AS TonDung) AS x
    WHERE bt.SoLuongTon <> x.TonDung;

    COMMIT TRANSACTION;

    -- 5. IDENTITY về MAX (mã tiếp theo = MAX + 1)
    SELECT @m = ISNULL(MAX(MaHD), 0) FROM dbo.HoaDon;
    DBCC CHECKIDENT (N'dbo.HoaDon', RESEED, @m) WITH NO_INFOMSGS;
    SELECT @m = ISNULL(MAX(MaTT), 0) FROM dbo.ThanhToan;
    DBCC CHECKIDENT (N'dbo.ThanhToan', RESEED, @m) WITH NO_INFOMSGS;
    SELECT @m = ISNULL(MAX(MaGH), 0) FROM dbo.GioHang;
    DBCC CHECKIDENT (N'dbo.GioHang', RESEED, @m) WITH NO_INFOMSGS;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @Loi = CONCAT(N'Dọn dữ liệu lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    THROW 50000, @Loi, 1;
END CATCH;

/* ---------- Tự kiểm tra: khớp số liệu sau file 05 ---------- */
SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (VALUES
    (N'Số hóa đơn',           23, (SELECT COUNT(*) FROM dbo.HoaDon)),
    (N'Số dòng CT_HoaDon',    47, (SELECT COUNT(*) FROM dbo.CT_HoaDon)),
    (N'Số dòng ThanhToan',    23, (SELECT COUNT(*) FROM dbo.ThanhToan)),
    (N'Số giỏ hàng',          10, (SELECT COUNT(*) FROM dbo.GioHang)),
    (N'Số dòng CT_GioHang',   15, (SELECT COUNT(*) FROM dbo.CT_GioHang)),
    (N'Hóa đơn tiếp theo',    24, (SELECT CAST(IDENT_CURRENT(N'dbo.HoaDon') AS INT) + 1)),
    (N'KH4, KH6 có giỏ đang mua', 0, (SELECT COUNT(*) FROM dbo.GioHang WHERE MaKH IN (4, 6) AND TrangThai = 'DANGMUA')),
    (N'Số biến thể lệch tồn (nhập - bán + trả về - đổi ra)', 0,
        (SELECT COUNT(*) FROM dbo.BienThe AS bt
         WHERE bt.SoLuongTon <>
                 ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaBT = bt.MaBT), 0)
               - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_HoaDon AS ct
                         JOIN dbo.HoaDon AS hd ON hd.MaHD = ct.MaHD
                         WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaBT = bt.MaBT), 0)
               + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaBT = bt.MaBT), 0)
               - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaBTDoi = bt.MaBT), 0)))
) AS v ([Kiểm tra], [Mong đợi], [Thực tế]);
GO
