/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 04: 11 trigger (mục 4.3)
   Chạy sau file 03. Chạy lại được nhiều lần (CREATE OR ALTER).

   Nguyên tắc chung:
   - Xử lý theo TẬP HỢP: JOIN inserted/deleted, gộp theo MaSP trước khi UPDATE
     (UPDATE ... FROM có nhiều dòng nguồn cho một dòng đích chỉ áp một dòng).
   - Trừ/cộng tồn bằng cập nhật nguyên tử (mục 5.1 cách 2):
       UPDATE SanPham SET SoLuongTon = SoLuongTon - x WHERE SoLuongTon >= x
     rồi so số dòng đã cập nhật (OUTPUT INTO) với số dòng cần cập nhật.
     Không dùng @@ROWCOUNT vì UPDATE SanPham còn kích hoạt TR3.
   - Lỗi: THROW 501xx. Trong trigger XACT_ABORT mặc định ON nên THROW hủy cả
     transaction của câu lệnh gọi; procedure nhận đúng số lỗi trong CATCH.
   - Trigger lồng nhau (nested triggers, mặc định bật): TR1, TR7 sửa SanPham /
     GioHang / KhachHang sẽ kích hoạt TR3 / TR10 / TR4; các trigger đó tự RETURN
     khi cột chúng quan tâm không đổi.
   - Các ràng buộc cần dữ liệu của bảng khác (CHECK không làm được) nằm ở đây:
     đơn online phải có khách, khách lẻ không điểm (cần GioHang.MaKH), giỏ đã
     chốt không sửa được.

   BẢNG MÃ LỖI 501xx
   TR1  trg_HoaDon_ChotGio        50101 không đủ tồn (QT6)
                                  50102 giỏ không ở trạng thái đang mua/đang lập, giỏ trống,
                                        hoặc ngày lập trước ngày tạo giỏ
                                  50112 dòng giỏ chưa chốt DonGia hoặc TongTienHang lệch SUM dòng giỏ
                                  50113 đơn online không có khách; khách lẻ có điểm/giảm thành viên (QT12)
   TR2  trg_CTPhieuNhap_TonKho    50103 giảm/xóa phiếu nhập làm tồn âm (QT4)
                                  50118 giá nhập không thấp hơn giá bán (QT5)
   TR3  trg_SanPham_LichSuGia     50122 thêm sản phẩm có tồn khác 0 (tồn chỉ tăng qua phiếu nhập)
   TR5  trg_CTDoiTra_XuLy         50104 hàng trả không có trong hóa đơn gốc (QT14)
                                  50105 tổng số lượng đổi trả vượt số đã mua (QT14)
                                  50106 hàng đổi sang không đủ tồn (QT15)
                                  50107 sai loại phiếu: DOI thiếu MaSPDoi hoặc khác tên/thương hiệu,
                                        TRA có MaSPDoi (QT15)
                                  50108 hóa đơn gốc không tồn tại hoặc đã hủy
   TR6  trg_CTDoiTra_KhongSuaXoa  50109 chứng từ đổi trả không được sửa/xóa
   TR7  trg_HoaDon_Huy            50110 khôi phục hóa đơn đã hủy
                                  50111 hủy hóa đơn đã có phiếu đổi trả (QT9)
                                  50114 xóa hóa đơn (trừ khi phiên bật cờ ChoPhepXoaHoaDon), đổi giỏ,
                                        ngày lập, kênh bán, khuyến mãi, tiền giảm, điểm hoặc tổng tiền hàng
   TR9  trg_CTGioHang_KhoaGio     50115 thêm/sửa/xóa dòng của giỏ đã thành hóa đơn
   TR10 trg_GioHang_TrangThai     50116 giỏ rời DADATHANG, hoặc DADATHANG mà không có hóa đơn
                                  50117 đổi khách của giỏ đã thành hóa đơn
   TR19 trg_PhieuDoiTra_KiemTra   50108 giỏ của phiếu chưa thành hóa đơn hoặc hóa đơn đã hủy
                                  50119 ngày đổi trả ngoài [ngày lập hóa đơn, ngày lập + 30 ngày] (QT14)
                                  50120 đổi giỏ hoặc loại phiếu của phiếu đã lập
                                  50121 TongTienHoan khác tổng chi tiết (chỉ TR5 được tính)
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   TR1. trg_HoaDon_ChotGio: HoaDon AFTER INSERT
   Hóa đơn chỉ lập được từ một giỏ đang mua (online) hoặc đang lập (tại quầy):
     - giỏ có ít nhất một dòng, ngày lập không trước ngày tạo giỏ      (50102)
     - QT7 mọi dòng đã chốt DonGia; TongTienHang = SUM(ThanhTien dòng) (50112)
     - đơn online phải có khách; khách lẻ không dùng/tích điểm, không
       giảm giá thành viên (QT12)                                       (50113)
   Xử lý:
     - QT6 trừ tồn theo dòng giỏ; không đủ thì báo 50101 (lớp bảo vệ thứ 2 sau
       UPDLOCK trong sp_BanHang, lớp thứ 3 là CK_SanPham_SoLuongTon)
     - chuyển giỏ sang DADATHANG, NgayCapNhat = NgayLap
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_HoaDon_ChotGio
ON dbo.HoaDon
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @Loi NVARCHAR(2048), @MaHDLoi INT, @MaGHLoi INT, @SKULoi VARCHAR(30), @TonLoi INT, @CanLoi INT;
    DECLARE @Thay  TABLE (MaSP INT NOT NULL PRIMARY KEY, SoLuongGiam INT NOT NULL);
    DECLARE @DaTru TABLE (MaSP INT NOT NULL PRIMARY KEY);

    SELECT TOP (1) @MaHDLoi = i.MaHD, @MaGHLoi = i.MaGH
    FROM inserted AS i
    JOIN dbo.GioHang AS g ON g.MaGH = i.MaGH
    WHERE g.TrangThai NOT IN ('DANGMUA', 'DANGLAP')
       OR i.NgayLap < g.NgayTao
       OR NOT EXISTS (SELECT 1 FROM dbo.CT_GioHang AS c WHERE c.MaGH = i.MaGH)
    ORDER BY i.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N': giỏ hàng ', @MaGHLoi,
                          N' không ở trạng thái đang mua/đang lập, đang trống hoặc tạo sau ngày lập hóa đơn.');
        THROW 50102, @Loi, 1;
    END

    SELECT TOP (1) @MaHDLoi = i.MaHD
    FROM inserted AS i
    CROSS APPLY (SELECT COUNT(*) - COUNT(c.DonGia) AS ChuaChot, SUM(c.ThanhTien) AS Tong
                 FROM dbo.CT_GioHang AS c WHERE c.MaGH = i.MaGH) AS s
    WHERE s.ChuaChot > 0 OR i.TongTienHang <> s.Tong
    ORDER BY i.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N': dòng giỏ chưa chốt đơn giá hoặc tổng tiền hàng khác tổng các dòng giỏ.');
        THROW 50112, @Loi, 1;
    END

    SELECT TOP (1) @MaHDLoi = i.MaHD
    FROM inserted AS i
    JOIN dbo.GioHang AS g ON g.MaGH = i.MaGH
    WHERE g.MaKH IS NULL
      AND (i.KenhBan = 'ONLINE' OR i.DiemSuDung <> 0 OR i.DiemTichDuoc <> 0 OR i.GiamGiaTV <> 0)
    ORDER BY i.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N': đơn online phải có khách; khách lẻ không dùng, không tích điểm và không giảm giá thành viên.');
        THROW 50113, @Loi, 1;
    END

    -- QT6: trừ tồn (UQ_HoaDon_MaGH bảo đảm mỗi giỏ chỉ tính một lần)
    INSERT @Thay (MaSP, SoLuongGiam)
    SELECT c.MaSP, SUM(c.SoLuong)
    FROM inserted AS i
    JOIN dbo.CT_GioHang AS c ON c.MaGH = i.MaGH
    GROUP BY c.MaSP;

    UPDATE sp
    SET SoLuongTon = sp.SoLuongTon - t.SoLuongGiam
    OUTPUT inserted.MaSP INTO @DaTru (MaSP)
    FROM dbo.SanPham AS sp
    JOIN @Thay AS t ON t.MaSP = sp.MaSP
    WHERE sp.SoLuongTon >= t.SoLuongGiam;

    IF (SELECT COUNT(*) FROM @DaTru) < (SELECT COUNT(*) FROM @Thay)
    BEGIN
        SELECT TOP (1) @SKULoi = sp.SKU, @TonLoi = sp.SoLuongTon, @CanLoi = t.SoLuongGiam
        FROM @Thay AS t
        JOIN dbo.SanPham AS sp ON sp.MaSP = t.MaSP
        WHERE NOT EXISTS (SELECT 1 FROM @DaTru AS d WHERE d.MaSP = t.MaSP)
        ORDER BY t.MaSP;

        SET @Loi = CONCAT(N'Không đủ hàng cho ', @SKULoi, N': tồn ', @TonLoi, N', cần ', @CanLoi);
        THROW 50101, @Loi, 1;
    END

    -- Chốt giỏ (TR10 thấy hóa đơn đã có nên cho qua)
    UPDATE g
    SET TrangThai   = 'DADATHANG',
        NgayCapNhat = i.NgayLap
    FROM dbo.GioHang AS g
    JOIN inserted AS i ON i.MaGH = g.MaGH;
END;
GO

/* =====================================================================
   TR2. trg_CTPhieuNhap_TonKho: CT_PhieuNhap AFTER INSERT, UPDATE, DELETE
   QT4  Cộng tồn theo lượng thay đổi ròng. Giảm số lượng / xóa dòng / xóa phiếu
        (ON DELETE CASCADE) chỉ được khi hàng của phiếu chưa bán: tồn không âm,
        nếu không thì báo 50103.
   Tính lại PhieuNhap.TongTien = SUM(SoLuong × DonGiaNhap).
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_CTPhieuNhap_TonKho
ON dbo.CT_PhieuNhap
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @Loi NVARCHAR(2048), @SKULoi VARCHAR(30), @TonLoi INT, @CanLoi INT;
    DECLARE @Thay    TABLE (MaSP INT NOT NULL PRIMARY KEY, SoLuongTang INT NOT NULL);
    DECLARE @DaCong  TABLE (MaSP INT NOT NULL PRIMARY KEY);

    -- QT5: giá nhập thấp hơn giá bán lúc nhập. Dòng cũ chỉ sửa số lượng thì không xét lại
    -- (giá bán có thể đã giảm sau ngày nhập).
    SELECT TOP (1) @SKULoi = sp.SKU
    FROM inserted AS i
    JOIN dbo.SanPham AS sp ON sp.MaSP = i.MaSP
    LEFT JOIN deleted AS d ON d.MaPN = i.MaPN AND d.MaSP = i.MaSP
    WHERE i.DonGiaNhap >= sp.GiaBan
      AND (d.MaPN IS NULL OR d.DonGiaNhap <> i.DonGiaNhap)
    ORDER BY i.MaPN, i.MaSP;
    IF @SKULoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Giá nhập của ', @SKULoi, N' phải thấp hơn giá bán hiện tại.');
        THROW 50118, @Loi, 1;
    END

    INSERT @Thay (MaSP, SoLuongTang)
    SELECT MaSP, SUM(SoLuong)
    FROM (SELECT MaSP, SoLuong FROM inserted
          UNION ALL
          SELECT MaSP, -SoLuong FROM deleted) AS x
    GROUP BY MaSP
    HAVING SUM(SoLuong) <> 0;

    UPDATE sp
    SET SoLuongTon = sp.SoLuongTon + t.SoLuongTang
    OUTPUT inserted.MaSP INTO @DaCong (MaSP)
    FROM dbo.SanPham AS sp
    JOIN @Thay AS t ON t.MaSP = sp.MaSP
    WHERE sp.SoLuongTon + t.SoLuongTang >= 0;

    IF (SELECT COUNT(*) FROM @DaCong) < (SELECT COUNT(*) FROM @Thay)
    BEGIN
        SELECT TOP (1) @SKULoi = sp.SKU, @TonLoi = sp.SoLuongTon, @CanLoi = -t.SoLuongTang
        FROM @Thay AS t
        JOIN dbo.SanPham AS sp ON sp.MaSP = t.MaSP
        WHERE NOT EXISTS (SELECT 1 FROM @DaCong AS d WHERE d.MaSP = t.MaSP)
        ORDER BY t.MaSP;

        SET @Loi = CONCAT(N'Không giảm hoặc xóa phiếu nhập được vì hàng ', @SKULoi,
                          N' đã bán: tồn ', @TonLoi, N', cần trừ ', @CanLoi, N'.');
        THROW 50103, @Loi, 1;
    END

    -- Phiếu bị xóa (cascade) thì không còn dòng để cập nhật, câu lệnh không làm gì
    UPDATE pn
    SET TongTien = ISNULL(s.Tong, 0)
    FROM dbo.PhieuNhap AS pn
    OUTER APPLY (SELECT SUM(CAST(ct.SoLuong AS DECIMAL(14,0)) * ct.DonGiaNhap) AS Tong
                 FROM dbo.CT_PhieuNhap AS ct WHERE ct.MaPN = pn.MaPN) AS s
    WHERE pn.MaPN IN (SELECT MaPN FROM inserted UNION SELECT MaPN FROM deleted)
      AND pn.TongTien <> ISNULL(s.Tong, 0);
END;
GO

/* =====================================================================
   TR3. trg_SanPham_LichSuGia: SanPham AFTER INSERT, UPDATE
   QT2  Mỗi lần GiaBan thật sự đổi thì ghi một dòng LichSuGia
        (NgayThayDoi, NguoiThayDoi lấy DEFAULT: SYSDATETIME(), SUSER_SNAME()).
   Sản phẩm mới phải có tồn 0: tồn là thuộc tính tổng hợp của chứng từ (nhập - bán
   + trả - đổi ra ± kiểm kê), không có chứng từ thì không có tồn (50122).
   UPDATE chỉ đổi tồn kho (TR1, TR2, TR5, TR7) thì RETURN ngay.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_SanPham_LichSuGia
ON dbo.SanPham
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF EXISTS (SELECT 1 FROM inserted WHERE SoLuongTon <> 0)
            THROW 50122, N'Sản phẩm mới phải có tồn 0; tồn chỉ tăng qua phiếu nhập.', 1;
        RETURN;
    END
    IF NOT UPDATE(GiaBan) RETURN;

    -- MaSP là IDENTITY nên không bị UPDATE, JOIN inserted-deleted theo MaSP là đúng
    INSERT dbo.LichSuGia (MaSP, GiaCu, GiaMoi)
    SELECT i.MaSP, d.GiaBan, i.GiaBan
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaSP = i.MaSP
    WHERE i.GiaBan <> d.GiaBan;
END;
GO

/* =====================================================================
   TR4. trg_KhachHang_XetHang: KhachHang AFTER INSERT, UPDATE
   QT11 Hạng = hạng có ChiTieuToiThieu lớn nhất mà <= TongChiTieu.
        Xét cả hai chiều: tăng hạng khi mua, hạ hạng khi trả hàng / hủy hóa đơn.
        Sửa tay MaHang cũng bị xét lại theo TongChiTieu.
   UPDATE bên dưới không kích hoạt lại chính trigger này (RECURSIVE_TRIGGERS
   mặc định OFF); nếu có bật thì lần sau cũng không còn dòng nào khác hạng.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_KhachHang_XetHang
ON dbo.KhachHang
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT (UPDATE(TongChiTieu) OR UPDATE(MaHang)) RETURN;

    UPDATE kh
    SET MaHang = h.MaHang
    FROM dbo.KhachHang AS kh
    JOIN inserted AS i ON i.MaKH = kh.MaKH
    CROSS APPLY (SELECT TOP (1) ht.MaHang
                 FROM dbo.HangThanhVien AS ht
                 WHERE ht.ChiTieuToiThieu <= kh.TongChiTieu
                 ORDER BY ht.ChiTieuToiThieu DESC) AS h
    WHERE kh.MaHang <> h.MaHang;
END;
GO

/* =====================================================================
   TR5. trg_CTDoiTra_XuLy: CT_DoiTra AFTER INSERT
   Hóa đơn gốc của phiếu = HoaDon có MaGH = PhieuDoiTra.MaGH; hàng đã mua =
   CT_GioHang của giỏ đó.
   Kiểm tra (chốt chặn ở mức dữ liệu, kể cả khi không đi qua sp_DoiTraHang):
     - hóa đơn gốc tồn tại và chưa hủy                              (50108)
     - QT14 hàng trả có trong dòng giỏ của hóa đơn gốc              (50104)
     - QT15 phiếu DOI có MaSPDoi cùng TenSP, cùng thương hiệu (khác
       MaSP nên khác màu hoặc size); phiếu TRA không có MaSPDoi     (50107)
     - QT14 tổng số lượng đổi trả của (giỏ, sản phẩm) qua MỌI phiếu,
       kể cả dòng vừa thêm, không vượt số đã mua                    (50105)
   Xử lý:
     - nhập lại kho hàng khách trả (MaSP +SoLuong)
     - xuất kho hàng đổi sang (MaSPDoi -SoLuong), không đủ tồn thì báo 50106
     - tính PhieuDoiTra.TongTienHoan = SUM(SoLuong × DonGiaHoan)
       (phiếu DOI có DonGiaHoan khác 0 sẽ bị CK_PhieuDoiTra_DoiKhongHoan chặn)
   Trừ điểm và chi tiêu của khách là việc của sp_DoiTraHang (mục 2.4).
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_CTDoiTra_XuLy
ON dbo.CT_DoiTra
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @Loi NVARCHAR(2048), @MaGHLoi INT, @MaHDLoi INT, @MaSPLoi INT, @SKULoi VARCHAR(30),
            @DaMua INT, @TongDoiTra INT, @TonLoi INT, @CanLoi INT;
    DECLARE @Thay    TABLE (MaSP INT NOT NULL PRIMARY KEY, SoLuongTang INT NOT NULL);
    DECLARE @DaDoi   TABLE (MaSP INT NOT NULL PRIMARY KEY);

    -- Giỏ chưa thành hóa đơn, hoặc hóa đơn gốc đã hủy
    SELECT TOP (1) @MaGHLoi = p.MaGH, @MaHDLoi = hd.MaHD
    FROM inserted AS i
    JOIN dbo.PhieuDoiTra AS p ON p.MaPDT = i.MaPDT
    LEFT JOIN dbo.HoaDon AS hd ON hd.MaGH = p.MaGH
    WHERE hd.MaHD IS NULL OR hd.TrangThai = 'DAHUY'
    ORDER BY p.MaGH;
    IF @MaGHLoi IS NOT NULL
    BEGIN
        SET @Loi = IIF(@MaHDLoi IS NULL,
                       CONCAT(N'Giỏ hàng ', @MaGHLoi, N' chưa thành hóa đơn, không đổi trả được.'),
                       CONCAT(N'Hóa đơn ', @MaHDLoi, N' đã hủy, không đổi trả được.'));
        THROW 50108, @Loi, 1;
    END

    -- QT14: hàng trả phải có trong dòng giỏ của hóa đơn gốc
    SELECT TOP (1) @MaSPLoi = i.MaSP, @MaHDLoi = hd.MaHD
    FROM inserted AS i
    JOIN dbo.PhieuDoiTra AS p  ON p.MaPDT = i.MaPDT
    JOIN dbo.HoaDon      AS hd ON hd.MaGH = p.MaGH
    WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_GioHang AS ct WHERE ct.MaGH = p.MaGH AND ct.MaSP = i.MaSP)
    ORDER BY i.MaPDT, i.MaSP;
    IF @MaSPLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Sản phẩm MaSP = ', @MaSPLoi, N' không có trong hóa đơn ', @MaHDLoi, N'.');
        THROW 50104, @Loi, 1;
    END

    -- QT15: đúng loại phiếu; đổi thì cùng tên, cùng thương hiệu (FK bảo đảm MaSPDoi tồn tại)
    SELECT TOP (1) @MaSPLoi = i.MaSP
    FROM inserted AS i
    JOIN dbo.PhieuDoiTra AS p   ON p.MaPDT  = i.MaPDT
    JOIN dbo.SanPham     AS tra ON tra.MaSP = i.MaSP
    LEFT JOIN dbo.SanPham AS doi ON doi.MaSP = i.MaSPDoi
    WHERE (p.LoaiPhieu = 'TRA' AND i.MaSPDoi IS NOT NULL)
       OR (p.LoaiPhieu = 'DOI' AND (i.MaSPDoi IS NULL OR doi.TenSP <> tra.TenSP OR doi.MaTH <> tra.MaTH))
    ORDER BY i.MaPDT, i.MaSP;
    IF @MaSPLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Dòng đổi trả MaSP = ', @MaSPLoi,
                          N' sai loại phiếu: phiếu DOI phải đổi sang màu/size khác của cùng sản phẩm, phiếu TRA không có hàng đổi sang.');
        THROW 50107, @Loi, 1;
    END

    -- QT14: tổng đã đổi trả (mọi phiếu của giỏ) <= số đã mua
    SELECT TOP (1) @SKULoi = sp.SKU, @MaHDLoi = hd.MaHD, @DaMua = ct.SoLuong, @TongDoiTra = k.TongDoiTra
    FROM (SELECT DISTINCT p.MaGH, i.MaSP
          FROM inserted AS i
          JOIN dbo.PhieuDoiTra AS p ON p.MaPDT = i.MaPDT) AS c
    JOIN dbo.CT_GioHang AS ct ON ct.MaGH = c.MaGH AND ct.MaSP = c.MaSP
    JOIN dbo.HoaDon     AS hd ON hd.MaGH = c.MaGH
    JOIN dbo.SanPham    AS sp ON sp.MaSP = c.MaSP
    CROSS APPLY (SELECT SUM(dt.SoLuong) AS TongDoiTra
                 FROM dbo.CT_DoiTra   AS dt
                 JOIN dbo.PhieuDoiTra AS p2 ON p2.MaPDT = dt.MaPDT
                 WHERE p2.MaGH = c.MaGH AND dt.MaSP = c.MaSP) AS k
    WHERE k.TongDoiTra > ct.SoLuong
    ORDER BY c.MaGH, c.MaSP;
    IF @SKULoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Số lượng đổi trả của ', @SKULoi, N' trên hóa đơn ', @MaHDLoi,
                          N' vượt số đã mua: đã mua ', @DaMua, N', tổng đổi trả ', @TongDoiTra, N'.');
        THROW 50105, @Loi, 1;
    END

    -- Tồn kho: hàng trả +, hàng đổi sang -
    INSERT @Thay (MaSP, SoLuongTang)
    SELECT MaSP, SUM(SoLuong)
    FROM (SELECT MaSP, SoLuong FROM inserted
          UNION ALL
          SELECT MaSPDoi, -SoLuong FROM inserted WHERE MaSPDoi IS NOT NULL) AS x
    GROUP BY MaSP
    HAVING SUM(SoLuong) <> 0;

    UPDATE sp
    SET SoLuongTon = sp.SoLuongTon + t.SoLuongTang
    OUTPUT inserted.MaSP INTO @DaDoi (MaSP)
    FROM dbo.SanPham AS sp
    JOIN @Thay AS t ON t.MaSP = sp.MaSP
    WHERE sp.SoLuongTon + t.SoLuongTang >= 0;

    IF (SELECT COUNT(*) FROM @DaDoi) < (SELECT COUNT(*) FROM @Thay)
    BEGIN
        SELECT TOP (1) @SKULoi = sp.SKU, @TonLoi = sp.SoLuongTon, @CanLoi = -t.SoLuongTang
        FROM @Thay AS t
        JOIN dbo.SanPham AS sp ON sp.MaSP = t.MaSP
        WHERE NOT EXISTS (SELECT 1 FROM @DaDoi AS d WHERE d.MaSP = t.MaSP)
        ORDER BY t.MaSP;

        SET @Loi = CONCAT(N'Không đủ hàng để đổi sang ', @SKULoi, N': tồn ', @TonLoi, N', cần ', @CanLoi);
        THROW 50106, @Loi, 1;
    END

    UPDATE p
    SET TongTienHoan = s.Tong
    FROM dbo.PhieuDoiTra AS p
    CROSS APPLY (SELECT ISNULL(SUM(CAST(dt.SoLuong AS DECIMAL(14,0)) * dt.DonGiaHoan), 0) AS Tong
                 FROM dbo.CT_DoiTra AS dt WHERE dt.MaPDT = p.MaPDT) AS s
    WHERE p.MaPDT IN (SELECT MaPDT FROM inserted);
END;
GO

/* =====================================================================
   TR6. trg_CTDoiTra_KhongSuaXoa: CT_DoiTra AFTER UPDATE, DELETE
   Chứng từ đổi trả đã lập (đã nhập/xuất kho, đã hoàn tiền) không được sửa
   hoặc xóa. Câu lệnh không tác động dòng nào thì cho qua.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_CTDoiTra_KhongSuaXoa
ON dbo.CT_DoiTra
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    THROW 50109, N'Chi tiết phiếu đổi trả là chứng từ đã lập, không được sửa hoặc xóa.', 1;
END;
GO

/* =====================================================================
   TR7. trg_HoaDon_Huy: HoaDon AFTER UPDATE, DELETE
   Hóa đơn là chứng từ: không xóa; không đổi giỏ, ngày lập, kênh bán, khuyến mãi,
   tiền giảm, điểm, tổng tiền hàng (dòng hàng nằm ở giỏ đã khóa, TR9) -> 50114.
   Được sửa: TrangThai (hủy), PhuongThuc/MaGiaoDich, MaNV. Muốn bỏ thì hủy (QT9).
   Ngoại lệ: script dọn dữ liệu bật SESSION_CONTEXT ChoPhepXoaHoaDon = 1 thì được xóa.
   QT9  Khi TrangThai chuyển HOANTHANH -> DAHUY:
          - hoàn tồn kho theo dòng giỏ của hóa đơn
          - khách (GioHang.MaKH): + điểm đã dùng, - điểm đã tích, - chi tiêu
            (không để âm nếu khách đã tiêu điểm của hóa đơn này); TR4 xét lại hạng
          - khoản thanh toán trên hóa đơn coi như đã hoàn (không có cột riêng)
          - KhuyenMai: trả lại lượt dùng
        Hóa đơn đã có phiếu đổi trả thì không hủy được (50111), kể cả khi
        UPDATE trực tiếp không qua sp_HuyHoaDon.
        Chặn DAHUY -> HOANTHANH (50110).
   Số liệu hoàn lấy từ deleted (giá trị lúc bán).
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_HoaDon_Huy
ON dbo.HoaDon
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @Loi NVARCHAR(2048), @MaHDLoi INT;
    DECLARE @Huy TABLE (
        MaHD          INT           NOT NULL PRIMARY KEY,
        MaGH          INT           NOT NULL,
        MaKH          INT           NULL,
        MaKM          INT           NULL,
        DiemSuDung    INT           NOT NULL,
        DiemTichDuoc  INT           NOT NULL,
        ThanhTien     DECIMAL(14,0) NOT NULL
    );

    -- Chỉ script dọn dữ liệu (07_TranhChap/9_DonDep, 08) được xóa, bằng cờ của phiên:
    --   EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', 1;
    -- Script đó tự lo hoàn tồn/điểm (xóa cả giỏ, dòng giỏ) và tắt cờ khi xong.
    IF NOT EXISTS (SELECT 1 FROM inserted)
    BEGIN
        IF CAST(SESSION_CONTEXT(N'ChoPhepXoaHoaDon') AS INT) = 1 RETURN;
        THROW 50114, N'Hóa đơn là chứng từ, không được xóa. Dùng sp_HuyHoaDon để hủy.', 1;
    END

    IF UPDATE(MaGH) OR UPDATE(TongTienHang) OR UPDATE(NgayLap) OR UPDATE(KenhBan) OR UPDATE(MaKM)
       OR UPDATE(GiamGiaKM) OR UPDATE(GiamGiaTV) OR UPDATE(DiemSuDung) OR UPDATE(DiemTichDuoc)
    BEGIN
        SELECT TOP (1) @MaHDLoi = d.MaHD
        FROM deleted AS d
        JOIN inserted AS i ON i.MaHD = d.MaHD
        WHERE i.MaGH <> d.MaGH OR i.TongTienHang <> d.TongTienHang OR i.NgayLap <> d.NgayLap
           OR i.KenhBan <> d.KenhBan OR ISNULL(i.MaKM, -1) <> ISNULL(d.MaKM, -1)
           OR i.GiamGiaKM <> d.GiamGiaKM OR i.GiamGiaTV <> d.GiamGiaTV
           OR i.DiemSuDung <> d.DiemSuDung OR i.DiemTichDuoc <> d.DiemTichDuoc
        ORDER BY d.MaHD;
        IF @MaHDLoi IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N' đã lập, không được đổi giỏ hàng, ngày lập, kênh bán, khuyến mãi, tiền giảm, điểm hoặc tổng tiền hàng.');
            THROW 50114, @Loi, 1;
        END
    END

    IF NOT UPDATE(TrangThai) RETURN;

    SELECT TOP (1) @MaHDLoi = d.MaHD
    FROM deleted AS d
    JOIN inserted AS i ON i.MaHD = d.MaHD
    WHERE d.TrangThai = 'DAHUY' AND i.TrangThai <> 'DAHUY'
    ORDER BY d.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N' đã hủy, không được khôi phục. Bán lại thì lập hóa đơn mới.');
        THROW 50110, @Loi, 1;
    END

    INSERT @Huy (MaHD, MaGH, MaKH, MaKM, DiemSuDung, DiemTichDuoc, ThanhTien)
    SELECT d.MaHD, d.MaGH, g.MaKH, d.MaKM, d.DiemSuDung, d.DiemTichDuoc, d.ThanhTien
    FROM deleted AS d
    JOIN inserted AS i ON i.MaHD = d.MaHD
    JOIN dbo.GioHang AS g ON g.MaGH = d.MaGH
    WHERE d.TrangThai = 'HOANTHANH' AND i.TrangThai = 'DAHUY';

    IF NOT EXISTS (SELECT 1 FROM @Huy) RETURN;

    SELECT TOP (1) @MaHDLoi = h.MaHD
    FROM @Huy AS h
    WHERE EXISTS (SELECT 1 FROM dbo.PhieuDoiTra AS p WHERE p.MaGH = h.MaGH)
    ORDER BY h.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N' đã có phiếu đổi trả, không hủy được.');
        THROW 50111, @Loi, 1;
    END

    -- Hoàn tồn kho (thứ tự khóa SanPham -> KhachHang -> KhuyenMai như các procedure)
    UPDATE sp
    SET SoLuongTon = sp.SoLuongTon + c.SoLuong
    FROM dbo.SanPham AS sp
    JOIN (SELECT ct.MaSP, SUM(ct.SoLuong) AS SoLuong
          FROM dbo.CT_GioHang AS ct
          JOIN @Huy AS h ON h.MaGH = ct.MaGH
          GROUP BY ct.MaSP) AS c ON c.MaSP = sp.MaSP;

    -- Hoàn điểm và chi tiêu
    UPDATE kh
    SET DiemTichLuy = IIF(kh.DiemTichLuy + c.DiemHoan > 0, kh.DiemTichLuy + c.DiemHoan, 0),
        TongChiTieu = IIF(kh.TongChiTieu > c.ChiTieu, kh.TongChiTieu - c.ChiTieu, 0)
    FROM dbo.KhachHang AS kh
    JOIN (SELECT MaKH,
                 SUM(DiemSuDung - DiemTichDuoc) AS DiemHoan,
                 SUM(ThanhTien)                 AS ChiTieu
          FROM @Huy
          WHERE MaKH IS NOT NULL
          GROUP BY MaKH) AS c ON c.MaKH = kh.MaKH;

    -- Trả lại lượt khuyến mãi
    UPDATE km
    SET SoLuotDaDung = IIF(km.SoLuotDaDung > c.SoLan, km.SoLuotDaDung - c.SoLan, 0)
    FROM dbo.KhuyenMai AS km
    JOIN (SELECT MaKM, COUNT(*) AS SoLan
          FROM @Huy
          WHERE MaKM IS NOT NULL
          GROUP BY MaKM) AS c ON c.MaKM = km.MaKM;
END;
GO

/* =====================================================================
   TR8. trg_NhanVien_XoaMem: NhanVien INSTEAD OF DELETE
   Mục 1.2 g: nhân viên nghỉ việc không xóa cứng (còn hóa đơn, phiếu nhập,
   phiếu đổi trả tham chiếu tới), chỉ chuyển TrangThai = 0.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_NhanVien_XoaMem
ON dbo.NhanVien
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE nv
    SET TrangThai = 0
    FROM dbo.NhanVien AS nv
    JOIN deleted AS d ON d.MaNV = nv.MaNV
    WHERE nv.TrangThai = 1;
END;
GO

/* =====================================================================
   TR9. trg_CTGioHang_KhoaGio: CT_GioHang AFTER INSERT, UPDATE, DELETE
   Dòng giỏ của giỏ đã thành hóa đơn chính là dòng hàng của hóa đơn (QT7):
   không thêm, sửa (số lượng, đơn giá) hay xóa được nữa -> 50115.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_CTGioHang_KhoaGio
ON dbo.CT_GioHang
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Loi NVARCHAR(2048), @MaHDLoi INT;

    SELECT TOP (1) @MaHDLoi = hd.MaHD
    FROM (SELECT MaGH FROM inserted UNION SELECT MaGH FROM deleted) AS x
    JOIN dbo.HoaDon AS hd ON hd.MaGH = x.MaGH
    ORDER BY hd.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Giỏ hàng đã thành hóa đơn ', @MaHDLoi, N', không được thêm, sửa hoặc xóa dòng hàng.');
        THROW 50115, @Loi, 1;
    END
END;
GO

/* =====================================================================
   TR10. trg_GioHang_TrangThai: GioHang AFTER INSERT, UPDATE
   DADATHANG nghĩa là đã có hóa đơn (chỉ TR1 chuyển sang trạng thái này):
     - không chuyển sang DADATHANG khi chưa có hóa đơn, không tạo giỏ DADATHANG (50116)
     - giỏ DADATHANG không quay lại trạng thái khác                         (50116)
     - không đổi khách của giỏ đã thành hóa đơn (khách của hóa đơn)          (50117)
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_GioHang_TrangThai
ON dbo.GioHang
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT (UPDATE(TrangThai) OR UPDATE(MaKH)) RETURN;

    DECLARE @Loi NVARCHAR(2048), @MaGHLoi INT;

    SELECT TOP (1) @MaGHLoi = i.MaGH
    FROM inserted AS i
    LEFT JOIN deleted AS d ON d.MaGH = i.MaGH
    WHERE (i.TrangThai = 'DADATHANG' AND NOT EXISTS (SELECT 1 FROM dbo.HoaDon AS hd WHERE hd.MaGH = i.MaGH))
       OR (d.TrangThai = 'DADATHANG' AND i.TrangThai <> 'DADATHANG')
    ORDER BY i.MaGH;
    IF @MaGHLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Giỏ hàng ', @MaGHLoi,
                          N': trạng thái DADATHANG chỉ có khi đã lập hóa đơn và không đổi sang trạng thái khác.');
        THROW 50116, @Loi, 1;
    END

    SELECT TOP (1) @MaGHLoi = i.MaGH
    FROM inserted AS i
    JOIN deleted AS d ON d.MaGH = i.MaGH
    WHERE d.TrangThai = 'DADATHANG' AND ISNULL(i.MaKH, -1) <> ISNULL(d.MaKH, -1)
    ORDER BY i.MaGH;
    IF @MaGHLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Giỏ hàng ', @MaGHLoi, N' đã thành hóa đơn, không được đổi khách hàng.');
        THROW 50117, @Loi, 1;
    END
END;
GO

/* =====================================================================
   TR19. trg_PhieuDoiTra_KiemTra: PhieuDoiTra AFTER INSERT, UPDATE
   Chốt chặn ở mức dữ liệu cho phần đầu phiếu (TR5 lo phần chi tiết):
     - phiếu mới phải ghi giỏ đã thành hóa đơn chưa hủy             (50108)
     - QT14 ngày lập hóa đơn <= NgayDoiTra, cách ngày lập <= 30 ngày lịch (50119)
     - không đổi giỏ, loại phiếu của phiếu đã lập                     (50120)
     - TongTienHoan = SUM(SoLuong × DonGiaHoan) của CT_DoiTra          (50121)
       (phiếu mới chưa có dòng nên phải là 0; TR5 tính lại khi thêm dòng)
   Hủy hóa đơn đã có phiếu đã bị TR7 chặn (50111), nên hóa đơn của phiếu không đổi.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_PhieuDoiTra_KiemTra
ON dbo.PhieuDoiTra
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @Loi NVARCHAR(2048), @MaPDTLoi INT;

    SELECT TOP (1) @MaPDTLoi = i.MaPDT
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaPDT = i.MaPDT
    WHERE i.MaGH <> d.MaGH OR i.LoaiPhieu <> d.LoaiPhieu
    ORDER BY i.MaPDT;
    IF @MaPDTLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Phiếu đổi trả ', @MaPDTLoi, N' đã lập, không được đổi giỏ hàng hoặc loại phiếu.');
        THROW 50120, @Loi, 1;
    END

    SELECT TOP (1) @MaPDTLoi = i.MaPDT
    FROM inserted AS i
    LEFT JOIN deleted AS d  ON d.MaPDT = i.MaPDT
    LEFT JOIN dbo.HoaDon AS hd ON hd.MaGH = i.MaGH
    WHERE d.MaPDT IS NULL AND (hd.MaHD IS NULL OR hd.TrangThai = 'DAHUY')
    ORDER BY i.MaPDT;
    IF @MaPDTLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Phiếu đổi trả ', @MaPDTLoi, N': giỏ hàng chưa thành hóa đơn hoặc hóa đơn đã hủy.');
        THROW 50108, @Loi, 1;
    END

    SELECT TOP (1) @MaPDTLoi = i.MaPDT
    FROM inserted AS i
    JOIN dbo.HoaDon AS hd ON hd.MaGH = i.MaGH
    WHERE i.NgayDoiTra < hd.NgayLap OR DATEDIFF(DAY, hd.NgayLap, i.NgayDoiTra) > 30   -- ngày lịch, như sp_DoiTraHang
    ORDER BY i.MaPDT;
    IF @MaPDTLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Phiếu đổi trả ', @MaPDTLoi, N': ngày đổi trả phải trong 30 ngày kể từ ngày lập hóa đơn.');
        THROW 50119, @Loi, 1;
    END

    IF UPDATE(TongTienHoan)
    BEGIN
        SELECT TOP (1) @MaPDTLoi = i.MaPDT
        FROM inserted AS i
        CROSS APPLY (SELECT ISNULL(SUM(CAST(dt.SoLuong AS DECIMAL(14,0)) * dt.DonGiaHoan), 0) AS Tong
                     FROM dbo.CT_DoiTra AS dt WHERE dt.MaPDT = i.MaPDT) AS s
        WHERE i.TongTienHoan <> s.Tong
        ORDER BY i.MaPDT;
        IF @MaPDTLoi IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Phiếu đổi trả ', @MaPDTLoi, N': tiền hoàn phải bằng tổng chi tiết.');
            THROW 50121, @Loi, 1;
        END
    END
END;
GO

/* =====================================================================
   TỰ KIỂM TRA TRIGGER QUA PROCEDURE (giống file 02, 03)
   Chỉ chạy khi CSDL còn trống hoàn toàn (lần chạy đầu, trước file 05):
   chạy một chuỗi nghiệp vụ trong transaction, so số liệu, ROLLBACK, RESEED.
   Chỉ kiểm tra đường đi thành công; các lỗi mong đợi (50105, 50115...) ở
   file 06, vì THROW trong trigger hủy luôn transaction của bài tự kiểm tra.

   Hai sản phẩm M và L cùng tên, cùng thương hiệu, khác size, giá 329.000.
   Hạng: Thường 0đ/0%, Thân thiết 1.000.000đ/0,5%.
     Nhập M 10, L 5 giá 150.000            -> TongTien 2.250.000; tồn M 10, L 5      (TR2)
     HĐ1 online từ giỏ: M×2 = 658.000      -> 658.000đ, 65 điểm; tồn M 8;
                                              giỏ DADATHANG                          (TR1)
     HĐ2 tại quầy: M×1 + L×1 = 658.000 - KM 30.000 - 10 điểm
                                           -> 618.000đ, 61 điểm; tồn M 7, L 4;
                                              giỏ tại quầy DADATHANG                 (TR1)
          chi tiêu 1.276.000 -> Thân thiết; điểm 65 - 10 + 61 = 116                (TR4)
     Đổi giá M -> 359.000                  -> 1 dòng LichSuGia, HĐ1 giữ DonGia 329.000 (TR3)
     TRA HĐ1 M×1: hoàn 329.000             -> tồn M 8; chi tiêu 947.000 -> Thường;
                                              điểm 116 - 32 = 84                   (TR5, TR4)
     DOI HĐ1 M×1 sang L                    -> tồn M 9, L 3; TongTienHoan 0           (TR5)
     Hủy HĐ2                               -> tồn M 10, L 4; điểm 84 + 10 - 61 = 33;
                                              chi tiêu 329.000; KM còn 0 lượt; HĐ2 DAHUY (TR7)
     Đối chiếu tồn = nhập - bán + hàng trả về - hàng đổi ra: 0 dòng lệch
     DELETE nhân viên                      -> vẫn còn, TrangThai = 0                 (TR8)
   ===================================================================== */
IF NOT EXISTS (SELECT 1
               FROM sys.partitions AS p
               JOIN sys.tables     AS t ON t.object_id = p.object_id
               WHERE t.is_ms_shipped = 0 AND p.index_id IN (0, 1) AND p.rows > 0)
BEGIN
    DECLARE @Ca TABLE (TenCa NVARCHAR(100), ThucTe DECIMAL(14,0), MongDoi DECIMAL(14,0));
    DECLARE @Nhap dbo.KieuDanhSachNhap, @Ban dbo.KieuDanhSachHang, @DT dbo.KieuDanhSachDoiTra;
    DECLARE @VT INT, @NV INT, @H1 INT, @H2 INT, @KH INT, @DM INT, @TH INT, @Mau INT, @KC1 INT, @KC2 INT,
            @M INT, @L INT, @NCC INT, @PN INT, @GH1 INT, @HD1 INT, @HD2 INT, @PDT1 INT, @PDT2 INT,
            @Loi NVARCHAR(2048), @SoLoi INT, @Sql NVARCHAR(MAX);

    BEGIN TRY
        BEGIN TRANSACTION;

        /* ---------- Dữ liệu thử ---------- */
        INSERT dbo.VaiTro (TenVaiTro) VALUES (N'Quản lý');  -- sp_HuyHoaDon cần vai trò này
        SET @VT = SCOPE_IDENTITY();
        INSERT dbo.NhanVien (HoTen, NgaySinh, SoDienThoai, TenDangNhap, LuongCoBan, MaVaiTro)
        VALUES (N'ZZ Thử', '1990-01-01', '0900000001', 'zztest', 0, @VT);
        SET @NV = SCOPE_IDENTITY();

        INSERT dbo.HangThanhVien (TenHang, ChiTieuToiThieu, TyLeGiam) VALUES (N'ZZ Thường', 0, 0);
        SET @H1 = SCOPE_IDENTITY();
        INSERT dbo.HangThanhVien (TenHang, ChiTieuToiThieu, TyLeGiam) VALUES (N'ZZ Thân thiết', 1000000, 0.5);
        SET @H2 = SCOPE_IDENTITY();
        INSERT dbo.KhachHang (HoTen, SoDienThoai, MaHang) VALUES (N'ZZ Thử', '0900000002', @H1);
        SET @KH = SCOPE_IDENTITY();

        INSERT dbo.DanhMuc (TenDM) VALUES (N'ZZ Thử');                       SET @DM  = SCOPE_IDENTITY();
        INSERT dbo.ThuongHieu (TenTH) VALUES (N'ZZ Thử');                    SET @TH  = SCOPE_IDENTITY();
        INSERT dbo.MauSac (TenMau, MaHex) VALUES (N'ZZ Thử', '#000000');     SET @Mau = SCOPE_IDENTITY();
        INSERT dbo.KichCo (TenKichCo, ThuTu) VALUES ('ZZM', 1);              SET @KC1 = SCOPE_IDENTITY();
        INSERT dbo.KichCo (TenKichCo, ThuTu) VALUES ('ZZL', 2);              SET @KC2 = SCOPE_IDENTITY();
        INSERT dbo.SanPham (SKU, TenSP, MaDM, MaTH, MaMau, MaKichCo, GiaBan)
        VALUES ('ZZTEST-M', N'ZZ Thử', @DM, @TH, @Mau, @KC1, 329000);
        SET @M = SCOPE_IDENTITY();
        INSERT dbo.SanPham (SKU, TenSP, MaDM, MaTH, MaMau, MaKichCo, GiaBan)
        VALUES ('ZZTEST-L', N'ZZ Thử', @DM, @TH, @Mau, @KC2, 329000);
        SET @L = SCOPE_IDENTITY();

        INSERT dbo.NhaCungCap (TenNCC, MaSoThue) VALUES (N'ZZ Thử', '0000000000');
        SET @NCC = SCOPE_IDENTITY();
        INSERT dbo.KhuyenMai (MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa,
                              NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai)
        VALUES ('ZZTEST_KM', N'Thử: giảm 30.000', 'SOTIEN', 30000, 0, NULL, '2026-01-01', '2026-12-31', 100, 0, 1);

        /* ---------- TR2: nhập hàng ---------- */
        INSERT @Nhap (MaSP, SoLuong, DonGiaNhap) VALUES (@M, 10, 150000), (@L, 5, 150000);
        EXEC dbo.sp_NhapHang @MaNCC = @NCC, @MaNV = @NV, @DanhSach = @Nhap,
                             @NgayNhap = '2026-06-01T09:00:00', @MaPN = @PN OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR2 PhieuNhap.TongTien 15 × 150.000', (SELECT TongTien FROM dbo.PhieuNhap WHERE MaPN = @PN), 2250000),
            (N'TR2 tồn M sau nhập',                  (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @M), 10),
            (N'TR2 tồn L sau nhập',                  (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @L), 5);

        /* ---------- TR1, TR4: bán hàng ---------- */
        -- HĐ1 là đơn online: khách bỏ hàng vào giỏ rồi thanh toán giỏ đó
        INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (@KH, '2026-06-15T09:50:00', '2026-06-15T09:50:00');
        SET @GH1 = SCOPE_IDENTITY();
        INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) VALUES (@GH1, @M, 2, '2026-06-15T09:50:00');
        EXEC dbo.sp_BanHang @MaKH = @KH, @MaGH = @GH1, @KenhBan = 'ONLINE',
                            @NgayLap = '2026-06-15T10:00:00', @MaHD = @HD1 OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR1 tồn M sau HĐ1 (bán 2)',           (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @M), 8),
            (N'TR1 giỏ HĐ1 chuyển DADATHANG',        (SELECT COUNT(*) FROM dbo.GioHang WHERE MaGH = @GH1 AND TrangThai = 'DADATHANG'), 1),
            (N'HĐ1 ThanhTien (hạng Thường 0%)',      (SELECT ThanhTien FROM dbo.HoaDon WHERE MaHD = @HD1), 658000);

        INSERT @Ban (MaSP, SoLuong) VALUES (@M, 1), (@L, 1);
        EXEC dbo.sp_BanHang @MaNV = @NV, @MaKH = @KH, @DanhSach = @Ban, @MaCode = 'ZZTEST_KM', @DiemSuDung = 10,
                            @PhuongThuc = 'THE', @MaGiaoDich = 'ZZTEST-GD2',
                            @NgayLap = '2026-06-16T10:00:00', @MaHD = @HD2 OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR1 tồn M sau HĐ2',                   (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @M), 7),
            (N'TR1 tồn L sau HĐ2',                   (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @L), 4),
            (N'TR1 giỏ tại quầy HĐ2 DADATHANG, có khách',
                                                     (SELECT COUNT(*) FROM dbo.HoaDon AS h JOIN dbo.GioHang AS g ON g.MaGH = h.MaGH
                                                      WHERE h.MaHD = @HD2 AND g.TrangThai = 'DADATHANG' AND g.MaKH = @KH), 1),
            (N'HĐ2 TongTienHang = SUM dòng giỏ',     (SELECT SUM(c.ThanhTien) FROM dbo.HoaDon AS h JOIN dbo.CT_GioHang AS c ON c.MaGH = h.MaGH
                                                      WHERE h.MaHD = @HD2), 658000),
            (N'HĐ2 ThanhTien (KM 30.000, 10 điểm)',  (SELECT ThanhTien FROM dbo.HoaDon WHERE MaHD = @HD2), 618000),
            (N'TR4 lên hạng Thân thiết (MaHang)',    (SELECT MaHang FROM dbo.KhachHang WHERE MaKH = @KH), @H2),
            (N'Điểm sau HĐ2: 65 - 10 + 61',          (SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = @KH), 116),
            (N'KM SoLuotDaDung sau HĐ2',             (SELECT SoLuotDaDung FROM dbo.KhuyenMai WHERE MaCode = 'ZZTEST_KM'), 1),
            (N'Không còn giỏ DANGLAP',               (SELECT COUNT(*) FROM dbo.GioHang WHERE TrangThai = 'DANGLAP'), 0);

        /* ---------- TR3: đổi giá ---------- */
        EXEC dbo.sp_CapNhatGiaBan @MaSP = @M, @GiaMoi = 359000;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR3 số dòng LichSuGia của M',         (SELECT COUNT(*) FROM dbo.LichSuGia WHERE MaSP = @M), 1),
            (N'TR3 GiaCu',                           (SELECT MAX(GiaCu) FROM dbo.LichSuGia WHERE MaSP = @M), 329000),
            (N'QT7 HĐ1 giữ DonGia cũ',               (SELECT DonGia FROM dbo.CT_GioHang WHERE MaGH = @GH1 AND MaSP = @M), 329000);

        /* ---------- TR5: trả hàng ---------- */
        INSERT @DT (MaSP, SoLuong, MaSPDoi) VALUES (@M, 1, NULL);
        EXEC dbo.sp_DoiTraHang @MaHD = @HD1, @MaNV = @NV, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                               @NgayDoiTra = '2026-06-20T10:00:00', @MaPDT = @PDT1 OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR5 TongTienHoan phiếu TRA',          (SELECT TongTienHoan FROM dbo.PhieuDoiTra WHERE MaPDT = @PDT1), 329000),
            (N'TR5 tồn M sau trả',                   (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @M), 8),
            (N'TR4 hạ về hạng Thường (MaHang)',      (SELECT MaHang FROM dbo.KhachHang WHERE MaKH = @KH), @H1),
            (N'Điểm sau trả: 116 - 32',              (SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = @KH), 84);

        /* ---------- TR5: đổi hàng (cùng tên, cùng thương hiệu, khác size) ---------- */
        DELETE @DT;
        INSERT @DT (MaSP, SoLuong, MaSPDoi) VALUES (@M, 1, @L);
        EXEC dbo.sp_DoiTraHang @MaHD = @HD1, @MaNV = @NV, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                               @NgayDoiTra = '2026-06-21T10:00:00', @MaPDT = @PDT2 OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR5 tồn M sau đổi (nhập lại)',        (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @M), 9),
            (N'TR5 tồn L sau đổi (xuất ra)',         (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @L), 3),
            (N'TR5 TongTienHoan phiếu DOI',          (SELECT TongTienHoan FROM dbo.PhieuDoiTra WHERE MaPDT = @PDT2), 0);

        /* ---------- TR7: hủy hóa đơn ---------- */
        EXEC dbo.sp_HuyHoaDon @MaHD = @HD2, @MaNV = @NV;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR7 tồn M sau hủy HĐ2',               (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @M), 10),
            (N'TR7 tồn L sau hủy HĐ2',               (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = @L), 4),
            (N'TR7 điểm: 84 + 10 - 61',              (SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = @KH), 33),
            (N'TR7 chi tiêu: 947.000 - 618.000',     (SELECT TongChiTieu FROM dbo.KhachHang WHERE MaKH = @KH), 329000),
            (N'TR7 trả lại lượt KM',                 (SELECT SoLuotDaDung FROM dbo.KhuyenMai WHERE MaCode = 'ZZTEST_KM'), 0),
            (N'TR7 HĐ2 chuyển DAHUY',                (SELECT COUNT(*) FROM dbo.HoaDon WHERE MaHD = @HD2 AND TrangThai = 'DAHUY'), 1);

        /* ---------- Đối chiếu tồn kho (mục 2.4) ---------- */
        INSERT @Ca (TenCa, ThucTe, MongDoi)
        SELECT N'Số sản phẩm lệch: tồn <> nhập - bán + trả về - đổi ra', COUNT(*), 0
        FROM dbo.SanPham AS sp
        WHERE sp.SoLuongTon <>
                ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaSP = sp.MaSP), 0)
              - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_GioHang AS ct
                        JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
                        WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaSP = sp.MaSP), 0)
              + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSP = sp.MaSP), 0)
              - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSPDoi = sp.MaSP), 0);

        /* ---------- TR8: xóa mềm nhân viên ---------- */
        DELETE dbo.NhanVien WHERE MaNV = @NV;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR8 nhân viên còn, TrangThai = 0',    (SELECT CAST(TrangThai AS INT) FROM dbo.NhanVien WHERE MaNV = @NV), 0);

        ROLLBACK TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @Loi = CONCAT(N'Tự kiểm tra trigger lỗi ', ERROR_NUMBER(), N' (', ERROR_PROCEDURE(), N'): ', ERROR_MESSAGE());
    END CATCH;

    -- Giống file 03: chỉ RESEED bảng đã từng cấp IDENTITY
    SELECT @Sql = STRING_AGG(CAST(N'DBCC CHECKIDENT (''' + QUOTENAME(SCHEMA_NAME(t.schema_id)) + N'.'
                                  + QUOTENAME(t.name) + N''', RESEED, 0) WITH NO_INFOMSGS;' AS NVARCHAR(MAX)), NCHAR(10))
    FROM sys.identity_columns AS ic
    JOIN sys.tables AS t ON t.object_id = ic.object_id
    WHERE t.is_ms_shipped = 0 AND ic.last_value IS NOT NULL;
    IF @Sql IS NOT NULL EXEC sys.sp_executesql @Sql;

    IF @Loi IS NOT NULL
        THROW 50000, @Loi, 1;

    SELECT TenCa, ThucTe, MongDoi,
           IIF(ISNULL(ThucTe, -1) = ISNULL(MongDoi, -1), N'Đạt', N'SAI') AS KetQua
    FROM @Ca;

    SELECT @SoLoi = COUNT(*) FROM @Ca WHERE ISNULL(ThucTe, -1) <> ISNULL(MongDoi, -1);
    IF @SoLoi > 0
        THROW 50000, N'Trigger xử lý sai, xem bảng kết quả kiểm tra.', 1;
END
GO

/* =====================================================================
   KIỂM TRA SAU KHI TẠO: phải đủ 11 trigger
   ===================================================================== */
IF (SELECT COUNT(*) FROM sys.triggers
    WHERE name IN (N'trg_HoaDon_ChotGio', N'trg_CTPhieuNhap_TonKho', N'trg_SanPham_LichSuGia',
                   N'trg_KhachHang_XetHang', N'trg_CTDoiTra_XuLy', N'trg_CTDoiTra_KhongSuaXoa',
                   N'trg_HoaDon_Huy', N'trg_NhanVien_XoaMem', N'trg_CTGioHang_KhoaGio',
                   N'trg_GioHang_TrangThai', N'trg_PhieuDoiTra_KiemTra')) <> 11
    THROW 50000, N'Thiếu trigger, kiểm tra lại script.', 1;

SELECT tr.name                       AS TenTrigger,
       OBJECT_NAME(tr.parent_id)     AS Bang,
       IIF(tr.is_instead_of_trigger = 1, 'INSTEAD OF', 'AFTER') AS Kieu,
       STRING_AGG(te.type_desc, ', ') AS SuKien
FROM sys.triggers AS tr
JOIN sys.trigger_events AS te ON te.object_id = tr.object_id
WHERE tr.parent_class = 1
GROUP BY tr.name, tr.parent_id, tr.is_instead_of_trigger
ORDER BY Bang, TenTrigger;
GO
