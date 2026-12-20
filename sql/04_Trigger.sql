/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 04: 8 trigger (mục 4.3)
   Chạy sau file 03. Chạy lại được nhiều lần (CREATE OR ALTER).

   Nguyên tắc chung:
   - Xử lý theo TẬP HỢP: JOIN inserted/deleted, gộp theo MaBT trước khi UPDATE
     (UPDATE ... FROM có nhiều dòng nguồn cho một dòng đích chỉ áp một dòng).
   - Trừ/cộng tồn bằng cập nhật nguyên tử (mục 5.1 cách 2):
       UPDATE BienThe SET SoLuongTon = SoLuongTon - x WHERE SoLuongTon >= x
     rồi so số dòng đã cập nhật (OUTPUT INTO) với số dòng cần cập nhật.
     Không dùng @@ROWCOUNT vì UPDATE BienThe còn kích hoạt TR3.
   - Lỗi: THROW 501xx. Trong trigger XACT_ABORT mặc định ON nên THROW hủy cả
     transaction của câu lệnh gọi; procedure nhận đúng số lỗi trong CATCH.
   - Trigger lồng nhau (nested triggers, mặc định bật): TR1, TR7 sửa HoaDon /
     BienThe / KhachHang sẽ kích hoạt TR7 / TR3 / TR4; các trigger đó tự RETURN
     khi cột chúng quan tâm không đổi.

   BẢNG MÃ LỖI 501xx
   TR1 trg_CTHoaDon_TonKho      50101 không đủ tồn (QT6)
                                50102 sửa chi tiết của hóa đơn đã hủy
   TR2 trg_CTPhieuNhap_TonKho   50103 giảm/xóa phiếu nhập làm tồn âm (QT4)
   TR5 trg_CTDoiTra_XuLy        50104 hàng trả không có trong hóa đơn gốc (QT14)
                                50105 tổng số lượng đổi trả vượt số đã mua (QT14)
                                50106 hàng đổi sang không đủ tồn (QT15)
                                50107 sai loại phiếu: DOI thiếu MaBTDoi hoặc khác sản phẩm, TRA có MaBTDoi (QT15)
                                50108 hóa đơn gốc đã hủy
   TR6 trg_CTDoiTra_KhongSuaXoa 50109 chứng từ đổi trả không được sửa/xóa
   TR7 trg_HoaDon_Huy           50110 khôi phục hóa đơn đã hủy
                                50111 hủy hóa đơn đã có phiếu đổi trả (QT9)
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   TR1. trg_CTHoaDon_TonKho: CT_HoaDon AFTER INSERT, UPDATE, DELETE
   QT6  Trừ tồn theo lượng thay đổi ròng (inserted - deleted) của từng MaBT;
        không đủ tồn thì báo 50101 (lớp bảo vệ thứ 2 sau UPDLOCK trong sp_BanHang,
        lớp thứ 3 là CK_BienThe_SoLuongTon).
   QT9  Không sửa chi tiết của hóa đơn đã hủy (tồn đã được TR7 hoàn lại).
   Tính lại HoaDon.TongTienHang = SUM(CT_HoaDon.ThanhTien) (phi chuẩn có kiểm soát, mục 2.4).
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_CTHoaDon_TonKho
ON dbo.CT_HoaDon
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @Loi NVARCHAR(2048), @MaHDLoi INT, @SKULoi VARCHAR(30), @TonLoi INT, @CanLoi INT;
    DECLARE @Thay  TABLE (MaBT INT NOT NULL PRIMARY KEY, SoLuongGiam INT NOT NULL);
    DECLARE @DaTru TABLE (MaBT INT NOT NULL PRIMARY KEY);

    SELECT TOP (1) @MaHDLoi = hd.MaHD
    FROM dbo.HoaDon AS hd
    WHERE hd.TrangThai = 'DAHUY'
      AND hd.MaHD IN (SELECT MaHD FROM inserted UNION SELECT MaHD FROM deleted)
    ORDER BY hd.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N' đã hủy, không được sửa chi tiết.');
        THROW 50102, @Loi, 1;
    END

    INSERT @Thay (MaBT, SoLuongGiam)
    SELECT MaBT, SUM(SoLuong)
    FROM (SELECT MaBT, SoLuong FROM inserted
          UNION ALL
          SELECT MaBT, -SoLuong FROM deleted) AS x
    GROUP BY MaBT
    HAVING SUM(SoLuong) <> 0;

    -- SoLuongGiam âm (xóa dòng, giảm số lượng) là cộng lại tồn, điều kiện luôn đúng
    UPDATE bt
    SET SoLuongTon = bt.SoLuongTon - t.SoLuongGiam
    OUTPUT inserted.MaBT INTO @DaTru (MaBT)
    FROM dbo.BienThe AS bt
    JOIN @Thay AS t ON t.MaBT = bt.MaBT
    WHERE bt.SoLuongTon >= t.SoLuongGiam;

    IF (SELECT COUNT(*) FROM @DaTru) < (SELECT COUNT(*) FROM @Thay)
    BEGIN
        SELECT TOP (1) @SKULoi = bt.SKU, @TonLoi = bt.SoLuongTon, @CanLoi = t.SoLuongGiam
        FROM @Thay AS t
        JOIN dbo.BienThe AS bt ON bt.MaBT = t.MaBT
        WHERE NOT EXISTS (SELECT 1 FROM @DaTru AS d WHERE d.MaBT = t.MaBT)
        ORDER BY t.MaBT;

        SET @Loi = CONCAT(N'Không đủ hàng cho ', @SKULoi, N': tồn ', @TonLoi, N', cần ', @CanLoi);
        THROW 50101, @Loi, 1;
    END

    -- Chỉ ghi khi khác (sp_BanHang đã ghi đúng sẵn), đỡ kích hoạt TR7 vô ích
    UPDATE hd
    SET TongTienHang = ISNULL(s.Tong, 0)
    FROM dbo.HoaDon AS hd
    OUTER APPLY (SELECT SUM(ct.ThanhTien) AS Tong FROM dbo.CT_HoaDon AS ct WHERE ct.MaHD = hd.MaHD) AS s
    WHERE hd.MaHD IN (SELECT MaHD FROM inserted UNION SELECT MaHD FROM deleted)
      AND hd.TongTienHang <> ISNULL(s.Tong, 0);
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
    DECLARE @Thay    TABLE (MaBT INT NOT NULL PRIMARY KEY, SoLuongTang INT NOT NULL);
    DECLARE @DaCong  TABLE (MaBT INT NOT NULL PRIMARY KEY);

    INSERT @Thay (MaBT, SoLuongTang)
    SELECT MaBT, SUM(SoLuong)
    FROM (SELECT MaBT, SoLuong FROM inserted
          UNION ALL
          SELECT MaBT, -SoLuong FROM deleted) AS x
    GROUP BY MaBT
    HAVING SUM(SoLuong) <> 0;

    UPDATE bt
    SET SoLuongTon = bt.SoLuongTon + t.SoLuongTang
    OUTPUT inserted.MaBT INTO @DaCong (MaBT)
    FROM dbo.BienThe AS bt
    JOIN @Thay AS t ON t.MaBT = bt.MaBT
    WHERE bt.SoLuongTon + t.SoLuongTang >= 0;

    IF (SELECT COUNT(*) FROM @DaCong) < (SELECT COUNT(*) FROM @Thay)
    BEGIN
        SELECT TOP (1) @SKULoi = bt.SKU, @TonLoi = bt.SoLuongTon, @CanLoi = -t.SoLuongTang
        FROM @Thay AS t
        JOIN dbo.BienThe AS bt ON bt.MaBT = t.MaBT
        WHERE NOT EXISTS (SELECT 1 FROM @DaCong AS d WHERE d.MaBT = t.MaBT)
        ORDER BY t.MaBT;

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
   TR3. trg_BienThe_LichSuGia: BienThe AFTER UPDATE
   QT2  Mỗi lần GiaBan thật sự đổi thì ghi một dòng LichSuGia
        (NgayThayDoi, NguoiThayDoi lấy DEFAULT: SYSDATETIME(), SUSER_SNAME()).
   UPDATE chỉ đổi tồn kho (TR1, TR2, TR5, TR7) thì RETURN ngay.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_BienThe_LichSuGia
ON dbo.BienThe
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(GiaBan) RETURN;

    -- MaBT là IDENTITY nên không bị UPDATE, JOIN inserted-deleted theo MaBT là đúng
    INSERT dbo.LichSuGia (MaBT, GiaCu, GiaMoi)
    SELECT i.MaBT, d.GiaBan, i.GiaBan
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaBT = i.MaBT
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
   Kiểm tra (chốt chặn ở mức dữ liệu, kể cả khi không đi qua sp_DoiTraHang):
     - hóa đơn gốc (GioHang.MaHD của phiếu) chưa hủy                (50108)
     - QT14 hàng trả có trong hóa đơn gốc                          (50104)
     - QT15 phiếu DOI có MaBTDoi cùng sản phẩm, phiếu TRA không có (50107)
     - QT14 tổng số lượng đổi trả của (hóa đơn, biến thể) qua MỌI phiếu,
       kể cả dòng vừa thêm, không vượt số đã mua                   (50105)
   Xử lý:
     - nhập lại kho hàng khách trả (MaBT +SoLuong)
     - xuất kho hàng đổi sang (MaBTDoi -SoLuong), không đủ tồn thì báo 50106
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

    DECLARE @Loi NVARCHAR(2048), @MaHDLoi INT, @MaBTLoi INT, @SKULoi VARCHAR(30),
            @DaMua INT, @TongDoiTra INT, @TonLoi INT, @CanLoi INT;
    DECLARE @Thay    TABLE (MaBT INT NOT NULL PRIMARY KEY, SoLuongTang INT NOT NULL);
    DECLARE @DaDoi   TABLE (MaBT INT NOT NULL PRIMARY KEY);

    -- Hóa đơn gốc đã hủy
    SELECT TOP (1) @MaHDLoi = hd.MaHD
    FROM inserted AS i
    JOIN dbo.PhieuDoiTra AS p  ON p.MaPDT = i.MaPDT
    JOIN dbo.GioHang     AS g  ON g.MaGH  = p.MaGH
    JOIN dbo.HoaDon      AS hd ON hd.MaHD = g.MaHD
    WHERE hd.TrangThai = 'DAHUY'
    ORDER BY hd.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N' đã hủy, không đổi trả được.');
        THROW 50108, @Loi, 1;
    END

    -- QT14: hàng trả phải có trong hóa đơn gốc
    SELECT TOP (1) @MaBTLoi = i.MaBT, @MaHDLoi = g.MaHD
    FROM inserted AS i
    JOIN dbo.PhieuDoiTra AS p ON p.MaPDT = i.MaPDT
    JOIN dbo.GioHang     AS g ON g.MaGH  = p.MaGH
    WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_HoaDon AS ct WHERE ct.MaHD = g.MaHD AND ct.MaBT = i.MaBT)
    ORDER BY i.MaPDT, i.MaBT;
    IF @MaBTLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Biến thể MaBT = ', @MaBTLoi, N' không có trong hóa đơn ', @MaHDLoi, N'.');
        THROW 50104, @Loi, 1;
    END

    -- QT15: đúng loại phiếu; đổi thì cùng sản phẩm (FK bảo đảm MaBTDoi tồn tại)
    SELECT TOP (1) @MaBTLoi = i.MaBT
    FROM inserted AS i
    JOIN dbo.PhieuDoiTra AS p   ON p.MaPDT  = i.MaPDT
    JOIN dbo.BienThe     AS tra ON tra.MaBT = i.MaBT
    LEFT JOIN dbo.BienThe AS doi ON doi.MaBT = i.MaBTDoi
    WHERE (p.LoaiPhieu = 'TRA' AND i.MaBTDoi IS NOT NULL)
       OR (p.LoaiPhieu = 'DOI' AND (i.MaBTDoi IS NULL OR doi.MaSP <> tra.MaSP))
    ORDER BY i.MaPDT, i.MaBT;
    IF @MaBTLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Dòng đổi trả MaBT = ', @MaBTLoi,
                          N' sai loại phiếu: phiếu DOI phải đổi sang biến thể khác của cùng sản phẩm, phiếu TRA không có hàng đổi sang.');
        THROW 50107, @Loi, 1;
    END

    -- QT14: tổng đã đổi trả (mọi phiếu của hóa đơn) <= số đã mua
    SELECT TOP (1) @SKULoi = bt.SKU, @MaHDLoi = c.MaHD, @DaMua = ct.SoLuong, @TongDoiTra = k.TongDoiTra
    FROM (SELECT DISTINCT g.MaHD, i.MaBT
          FROM inserted AS i
          JOIN dbo.PhieuDoiTra AS p ON p.MaPDT = i.MaPDT
          JOIN dbo.GioHang     AS g ON g.MaGH  = p.MaGH) AS c
    JOIN dbo.CT_HoaDon AS ct ON ct.MaHD = c.MaHD AND ct.MaBT = c.MaBT
    JOIN dbo.BienThe   AS bt ON bt.MaBT = c.MaBT
    CROSS APPLY (SELECT SUM(dt.SoLuong) AS TongDoiTra
                 FROM dbo.CT_DoiTra   AS dt
                 JOIN dbo.PhieuDoiTra AS p2 ON p2.MaPDT = dt.MaPDT
                 JOIN dbo.GioHang     AS g2 ON g2.MaGH  = p2.MaGH
                 WHERE g2.MaHD = c.MaHD AND dt.MaBT = c.MaBT) AS k
    WHERE k.TongDoiTra > ct.SoLuong
    ORDER BY c.MaHD, c.MaBT;
    IF @SKULoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Số lượng đổi trả của ', @SKULoi, N' trên hóa đơn ', @MaHDLoi,
                          N' vượt số đã mua: đã mua ', @DaMua, N', tổng đổi trả ', @TongDoiTra, N'.');
        THROW 50105, @Loi, 1;
    END

    -- Tồn kho: hàng trả +, hàng đổi sang -
    INSERT @Thay (MaBT, SoLuongTang)
    SELECT MaBT, SUM(SoLuong)
    FROM (SELECT MaBT, SoLuong FROM inserted
          UNION ALL
          SELECT MaBTDoi, -SoLuong FROM inserted WHERE MaBTDoi IS NOT NULL) AS x
    GROUP BY MaBT
    HAVING SUM(SoLuong) <> 0;

    UPDATE bt
    SET SoLuongTon = bt.SoLuongTon + t.SoLuongTang
    OUTPUT inserted.MaBT INTO @DaDoi (MaBT)
    FROM dbo.BienThe AS bt
    JOIN @Thay AS t ON t.MaBT = bt.MaBT
    WHERE bt.SoLuongTon + t.SoLuongTang >= 0;

    IF (SELECT COUNT(*) FROM @DaDoi) < (SELECT COUNT(*) FROM @Thay)
    BEGIN
        SELECT TOP (1) @SKULoi = bt.SKU, @TonLoi = bt.SoLuongTon, @CanLoi = -t.SoLuongTang
        FROM @Thay AS t
        JOIN dbo.BienThe AS bt ON bt.MaBT = t.MaBT
        WHERE NOT EXISTS (SELECT 1 FROM @DaDoi AS d WHERE d.MaBT = t.MaBT)
        ORDER BY t.MaBT;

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
   TR7. trg_HoaDon_Huy: HoaDon AFTER UPDATE
   QT9  Khi TrangThai chuyển HOANTHANH -> DAHUY:
          - hoàn tồn kho theo CT_HoaDon
          - khách: + điểm đã dùng, - điểm đã tích, - chi tiêu (không để âm nếu
            khách đã tiêu điểm của hóa đơn này); TR4 xét lại hạng
          - khoản thanh toán trên hóa đơn coi như đã hoàn (không có cột riêng)
          - KhuyenMai: trả lại lượt dùng
        Hóa đơn đã có phiếu đổi trả thì không hủy được (50111), kể cả khi
        UPDATE trực tiếp không qua sp_HuyHoaDon.
        Chặn DAHUY -> HOANTHANH (50110).
   Số liệu hoàn lấy từ deleted (giá trị lúc bán).
   UPDATE HoaDon của TR1 (tính lại TongTienHang) không đổi TrangThai -> RETURN ngay.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_HoaDon_Huy
ON dbo.HoaDon
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(TrangThai) RETURN;

    DECLARE @Loi NVARCHAR(2048), @MaHDLoi INT;
    DECLARE @Huy TABLE (
        MaHD          INT           NOT NULL PRIMARY KEY,
        MaKH          INT           NULL,
        MaKM          INT           NULL,
        DiemSuDung    INT           NOT NULL,
        DiemTichDuoc  INT           NOT NULL,
        ThanhTien     DECIMAL(14,0) NOT NULL
    );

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

    INSERT @Huy (MaHD, MaKH, MaKM, DiemSuDung, DiemTichDuoc, ThanhTien)
    SELECT d.MaHD, d.MaKH, d.MaKM, d.DiemSuDung, d.DiemTichDuoc, d.ThanhTien
    FROM deleted AS d
    JOIN inserted AS i ON i.MaHD = d.MaHD
    WHERE d.TrangThai = 'HOANTHANH' AND i.TrangThai = 'DAHUY';

    IF NOT EXISTS (SELECT 1 FROM @Huy) RETURN;

    SELECT TOP (1) @MaHDLoi = h.MaHD
    FROM @Huy AS h
    WHERE EXISTS (SELECT 1 FROM dbo.PhieuDoiTra AS p JOIN dbo.GioHang AS g ON g.MaGH = p.MaGH WHERE g.MaHD = h.MaHD)
    ORDER BY h.MaHD;
    IF @MaHDLoi IS NOT NULL
    BEGIN
        SET @Loi = CONCAT(N'Hóa đơn ', @MaHDLoi, N' đã có phiếu đổi trả, không hủy được.');
        THROW 50111, @Loi, 1;
    END

    -- Hoàn tồn kho (thứ tự khóa BienThe -> KhachHang -> KhuyenMai như các procedure)
    UPDATE bt
    SET SoLuongTon = bt.SoLuongTon + c.SoLuong
    FROM dbo.BienThe AS bt
    JOIN (SELECT ct.MaBT, SUM(ct.SoLuong) AS SoLuong
          FROM dbo.CT_HoaDon AS ct
          JOIN @Huy AS h ON h.MaHD = ct.MaHD
          GROUP BY ct.MaBT) AS c ON c.MaBT = bt.MaBT;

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
   TỰ KIỂM TRA TRIGGER QUA PROCEDURE (giống file 02, 03)
   Chỉ chạy khi CSDL còn trống hoàn toàn (lần chạy đầu, trước file 05):
   chạy một chuỗi nghiệp vụ trong transaction, so số liệu, ROLLBACK, RESEED.
   Chỉ kiểm tra đường đi thành công; các lỗi mong đợi (50105...) ở file 06,
   vì THROW trong trigger hủy luôn transaction của bài tự kiểm tra.

   Biến thể M và L cùng sản phẩm, giá 329.000. Hạng: Thường 0đ/0%, Thân thiết 1.000.000đ/0,5%.
     Nhập M 10, L 5 giá 150.000            -> TongTien 2.250.000; tồn M 10, L 5      (TR2)
     HĐ1: M×2 = 658.000, hạng Thường       -> 658.000đ, 65 điểm; tồn M 8             (TR1)
     HĐ2: M×1 + L×1 = 658.000 - KM 30.000 - 10 điểm
                                           -> 618.000đ, 61 điểm; tồn M 7, L 4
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
            @SP INT, @M INT, @L INT, @NCC INT, @PN INT, @HD1 INT, @HD2 INT, @PDT1 INT, @PDT2 INT,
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
        INSERT dbo.SanPham (TenSP, MaDM, MaTH) VALUES (N'ZZ Thử', @DM, @TH); SET @SP  = SCOPE_IDENTITY();
        INSERT dbo.BienThe (MaSP, MaMau, MaKichCo, SKU, GiaBan) VALUES (@SP, @Mau, @KC1, 'ZZTEST-M', 329000);
        SET @M = SCOPE_IDENTITY();
        INSERT dbo.BienThe (MaSP, MaMau, MaKichCo, SKU, GiaBan) VALUES (@SP, @Mau, @KC2, 'ZZTEST-L', 329000);
        SET @L = SCOPE_IDENTITY();

        INSERT dbo.NhaCungCap (TenNCC, MaSoThue) VALUES (N'ZZ Thử', '0000000000');
        SET @NCC = SCOPE_IDENTITY();
        INSERT dbo.KhuyenMai (MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa,
                              NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai)
        VALUES ('ZZTEST_KM', N'Thử: giảm 30.000', 'SOTIEN', 30000, 0, NULL, '2026-01-01', '2026-12-31', 100, 0, 1);

        /* ---------- TR2: nhập hàng ---------- */
        INSERT @Nhap (MaBT, SoLuong, DonGiaNhap) VALUES (@M, 10, 150000), (@L, 5, 150000);
        EXEC dbo.sp_NhapHang @MaNCC = @NCC, @MaNV = @NV, @DanhSach = @Nhap,
                             @NgayNhap = '2026-06-01T09:00:00', @MaPN = @PN OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR2 PhieuNhap.TongTien 15 × 150.000', (SELECT TongTien FROM dbo.PhieuNhap WHERE MaPN = @PN), 2250000),
            (N'TR2 tồn M sau nhập',                  (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @M), 10),
            (N'TR2 tồn L sau nhập',                  (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @L), 5);

        /* ---------- TR1, TR4: bán hàng ---------- */
        INSERT @Ban (MaBT, SoLuong) VALUES (@M, 2);
        -- HĐ1 là đơn online có giỏ: phiếu đổi trả bên dưới phải thuộc một giỏ hàng
        EXEC dbo.sp_BanHang @MaKH = @KH, @DanhSach = @Ban, @KenhBan = 'ONLINE',
                            @NgayLap = '2026-06-15T10:00:00', @MaHD = @HD1 OUTPUT;
        INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat, TrangThai, MaHD)
        VALUES (@KH, '2026-06-15T09:50:00', '2026-06-15T10:00:00', 'DADATHANG', @HD1);
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR1 tồn M sau HĐ1 (bán 2)',           (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @M), 8),
            (N'HĐ1 ThanhTien (hạng Thường 0%)',      (SELECT ThanhTien FROM dbo.HoaDon WHERE MaHD = @HD1), 658000);

        DELETE @Ban;
        INSERT @Ban (MaBT, SoLuong) VALUES (@M, 1), (@L, 1);
        EXEC dbo.sp_BanHang @MaNV = @NV, @MaKH = @KH, @DanhSach = @Ban, @MaCode = 'ZZTEST_KM', @DiemSuDung = 10,
                            @PhuongThuc = 'THE', @MaGiaoDich = 'ZZTEST-GD2',
                            @NgayLap = '2026-06-16T10:00:00', @MaHD = @HD2 OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR1 tồn M sau HĐ2',                   (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @M), 7),
            (N'TR1 tồn L sau HĐ2',                   (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @L), 4),
            (N'TR1 HĐ2 TongTienHang = SUM chi tiết', (SELECT TongTienHang FROM dbo.HoaDon WHERE MaHD = @HD2), 658000),
            (N'HĐ2 ThanhTien (KM 30.000, 10 điểm)',  (SELECT ThanhTien FROM dbo.HoaDon WHERE MaHD = @HD2), 618000),
            (N'TR4 lên hạng Thân thiết (MaHang)',    (SELECT MaHang FROM dbo.KhachHang WHERE MaKH = @KH), @H2),
            (N'Điểm sau HĐ2: 65 - 10 + 61',          (SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = @KH), 116),
            (N'KM SoLuotDaDung sau HĐ2',             (SELECT SoLuotDaDung FROM dbo.KhuyenMai WHERE MaCode = 'ZZTEST_KM'), 1);

        /* ---------- TR3: đổi giá ---------- */
        EXEC dbo.sp_CapNhatGiaBan @MaBT = @M, @GiaMoi = 359000;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR3 số dòng LichSuGia của M',         (SELECT COUNT(*) FROM dbo.LichSuGia WHERE MaBT = @M), 1),
            (N'TR3 GiaCu',                           (SELECT MAX(GiaCu) FROM dbo.LichSuGia WHERE MaBT = @M), 329000),
            (N'QT7 HĐ1 giữ DonGia cũ',               (SELECT DonGia FROM dbo.CT_HoaDon WHERE MaHD = @HD1 AND MaBT = @M), 329000);

        /* ---------- TR5: trả hàng ---------- */
        INSERT @DT (MaBT, SoLuong, MaBTDoi) VALUES (@M, 1, NULL);
        EXEC dbo.sp_DoiTraHang @MaHD = @HD1, @MaNV = @NV, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                               @NgayDoiTra = '2026-06-20T10:00:00', @MaPDT = @PDT1 OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR5 TongTienHoan phiếu TRA',          (SELECT TongTienHoan FROM dbo.PhieuDoiTra WHERE MaPDT = @PDT1), 329000),
            (N'TR5 tồn M sau trả',                   (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @M), 8),
            (N'TR4 hạ về hạng Thường (MaHang)',      (SELECT MaHang FROM dbo.KhachHang WHERE MaKH = @KH), @H1),
            (N'Điểm sau trả: 116 - 32',              (SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = @KH), 84);

        /* ---------- TR5: đổi hàng ---------- */
        DELETE @DT;
        INSERT @DT (MaBT, SoLuong, MaBTDoi) VALUES (@M, 1, @L);
        EXEC dbo.sp_DoiTraHang @MaHD = @HD1, @MaNV = @NV, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                               @NgayDoiTra = '2026-06-21T10:00:00', @MaPDT = @PDT2 OUTPUT;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR5 tồn M sau đổi (nhập lại)',        (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @M), 9),
            (N'TR5 tồn L sau đổi (xuất ra)',         (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @L), 3),
            (N'TR5 TongTienHoan phiếu DOI',          (SELECT TongTienHoan FROM dbo.PhieuDoiTra WHERE MaPDT = @PDT2), 0);

        /* ---------- TR7: hủy hóa đơn ---------- */
        EXEC dbo.sp_HuyHoaDon @MaHD = @HD2, @MaNV = @NV;
        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'TR7 tồn M sau hủy HĐ2',               (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @M), 10),
            (N'TR7 tồn L sau hủy HĐ2',               (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = @L), 4),
            (N'TR7 điểm: 84 + 10 - 61',              (SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = @KH), 33),
            (N'TR7 chi tiêu: 947.000 - 618.000',     (SELECT TongChiTieu FROM dbo.KhachHang WHERE MaKH = @KH), 329000),
            (N'TR7 trả lại lượt KM',                 (SELECT SoLuotDaDung FROM dbo.KhuyenMai WHERE MaCode = 'ZZTEST_KM'), 0),
            (N'TR7 HĐ2 chuyển DAHUY',                (SELECT COUNT(*) FROM dbo.HoaDon WHERE MaHD = @HD2 AND TrangThai = 'DAHUY'), 1);

        /* ---------- Đối chiếu tồn kho (mục 2.4) ---------- */
        INSERT @Ca (TenCa, ThucTe, MongDoi)
        SELECT N'Số biến thể lệch: tồn <> nhập - bán + trả về - đổi ra', COUNT(*), 0
        FROM dbo.BienThe AS bt
        WHERE bt.SoLuongTon <>
                ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaBT = bt.MaBT), 0)
              - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_HoaDon AS ct
                        JOIN dbo.HoaDon AS hd ON hd.MaHD = ct.MaHD
                        WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaBT = bt.MaBT), 0)
              + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaBT = bt.MaBT), 0)
              - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaBTDoi = bt.MaBT), 0);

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
   KIỂM TRA SAU KHI TẠO: phải đủ 8 trigger
   ===================================================================== */
IF (SELECT COUNT(*) FROM sys.triggers
    WHERE name IN (N'trg_CTHoaDon_TonKho', N'trg_CTPhieuNhap_TonKho', N'trg_BienThe_LichSuGia',
                   N'trg_KhachHang_XetHang', N'trg_CTDoiTra_XuLy', N'trg_CTDoiTra_KhongSuaXoa',
                   N'trg_HoaDon_Huy', N'trg_NhanVien_XoaMem')) <> 8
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
