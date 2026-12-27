/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 15: công nợ nhà cung cấp
            1 bảng ThanhToanNCC (phiếu chi trả tiền phiếu nhập), 2 trigger,
            1 function fn_CongNoPhieuNhap(@Ngay)
   Chạy sau file 05. Chạy lại được nhiều lần. Chạy lại file 01 thì phải chạy lại file này.
   Chỉ thêm đối tượng mới: KHÔNG sửa file 01..14 (TR17 là trigger THỨ HAI trên PhieuNhap,
   TR2 của file 04 vẫn giữ nguyên).

   Công nợ KHÔNG lưu thành cột: còn nợ = PhieuNhap.TongTien - SUM(phiếu chi hợp lệ).
   Lưu thêm cột "ConNo" sẽ là phụ thuộc bắc cầu (vi phạm 3NF) và phải giữ khớp bằng
   trigger; tính bằng function thì luôn đúng và xem được công nợ TẠI MỘT NGÀY bất kỳ.

   Quy tắc
     - Trả theo từng phiếu nhập, trả nhiều lần được; tổng đã trả không vượt TongTien.
     - Hạn trả 30 ngày kể từ ngày nhập (shortcut: hạn cố định cho mọi nhà cung cấp;
       muốn mỗi nhà cung cấp một hạn thì thêm cột/bảng điều khoản thanh toán).
     - Phiếu chi là chứng từ: không sửa, không xóa; chi nhầm thì HỦY (HOPLE -> DAHUY)
       rồi lập phiếu mới. Phiếu đã hủy không tính vào số đã trả.
     - Phiếu nhập bị giảm (QT4) thì TongTien không được thấp hơn số đã trả.

   BẢNG MÃ LỖI 505xx
   TR16 trg_ThanhToanNCC_KiemTra 50501 tổng đã trả vượt tổng tiền phiếu nhập
                                 50502 sửa/xóa phiếu chi, khôi phục phiếu đã hủy,
                                       hoặc lập phiếu chi ở trạng thái DAHUY
                                 50503 ngày chi trước ngày nhập
   TR17 trg_PhieuNhap_CongNo     50504 giảm phiếu nhập xuống dưới số đã trả
                                 50505 TongTien khác tổng chi tiết (chỉ TR2 được tính)
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;   -- bắt buộc cho filtered index
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.PhieuNhap WHERE MaPN = 13) OR NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MaNV = 10)
BEGIN
    RAISERROR(N'Chưa có dữ liệu mẫu: chạy file 01 -> 05 trước.', 16, 1);
    SET NOEXEC ON;
END
GO

DROP TABLE IF EXISTS dbo.ThanhToanNCC;
GO

/* =====================================================================
   1. BẢNG
   ===================================================================== */
CREATE TABLE dbo.ThanhToanNCC (
    MaTTNCC     INT IDENTITY(1,1) NOT NULL,
    MaPN        INT               NOT NULL,
    MaNV        INT               NOT NULL,  -- kế toán lập phiếu chi
    NgayChi     DATETIME2(0)      NOT NULL CONSTRAINT DF_ThanhToanNCC_NgayChi DEFAULT (SYSDATETIME()),
    SoTien      DECIMAL(14,0)     NOT NULL,
    PhuongThuc  VARCHAR(15)       NOT NULL,  -- TIENMAT | CHUYENKHOAN
    MaGiaoDich  VARCHAR(50)       NULL,      -- số ủy nhiệm chi; tiền mặt không có
    TrangThai   VARCHAR(10)       NOT NULL CONSTRAINT DF_ThanhToanNCC_TrangThai DEFAULT ('HOPLE'),
    GhiChu      NVARCHAR(200)     NULL,
    CONSTRAINT PK_ThanhToanNCC PRIMARY KEY (MaTTNCC),
    CONSTRAINT FK_ThanhToanNCC_PhieuNhap FOREIGN KEY (MaPN) REFERENCES dbo.PhieuNhap (MaPN),
    CONSTRAINT FK_ThanhToanNCC_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien (MaNV),
    CONSTRAINT CK_ThanhToanNCC_SoTien CHECK (SoTien > 0),
    CONSTRAINT CK_ThanhToanNCC_PhuongThuc CHECK (PhuongThuc IN ('TIENMAT', 'CHUYENKHOAN')),
    CONSTRAINT CK_ThanhToanNCC_ChuyenKhoanCoMa CHECK (PhuongThuc <> 'CHUYENKHOAN' OR MaGiaoDich IS NOT NULL),
    CONSTRAINT CK_ThanhToanNCC_TrangThai CHECK (TrangThai IN ('HOPLE', 'DAHUY'))
);
GO

-- Số ủy nhiệm chi không trùng khi có
CREATE UNIQUE NONCLUSTERED INDEX UQ_ThanhToanNCC_MaGiaoDich
    ON dbo.ThanhToanNCC (MaGiaoDich) WHERE MaGiaoDich IS NOT NULL;
GO

/* =====================================================================
   2. TRIGGER
   ===================================================================== */
-- TR16. shortcut: hai phiếu chi cho CÙNG một phiếu nhập lập đồng thời có thể cùng qua
-- kiểm tra tổng (hoặc deadlock). Shop chỉ có một kế toán nên chấp nhận; làm chặt thì
-- trả tiền qua procedure, khóa dòng PhieuNhap bằng UPDLOCK trước khi INSERT.
CREATE OR ALTER TRIGGER dbo.trg_ThanhToanNCC_KiemTra ON dbo.ThanhToanNCC
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- chứng từ: không xóa; chỉ được hủy (HOPLE -> DAHUY) và sửa ghi chú; lập mới phải HOPLE
    IF EXISTS (SELECT 1 FROM deleted AS d LEFT JOIN inserted AS i ON i.MaTTNCC = d.MaTTNCC WHERE i.MaTTNCC IS NULL)
       OR EXISTS (SELECT 1 FROM inserted AS i LEFT JOIN deleted AS d ON d.MaTTNCC = i.MaTTNCC
                  WHERE d.MaTTNCC IS NULL AND i.TrangThai <> 'HOPLE')
       OR EXISTS (SELECT 1 FROM inserted AS i JOIN deleted AS d ON d.MaTTNCC = i.MaTTNCC
                  WHERE i.MaPN <> d.MaPN OR i.MaNV <> d.MaNV OR i.NgayChi <> d.NgayChi
                     OR i.SoTien <> d.SoTien OR i.PhuongThuc <> d.PhuongThuc
                     OR ISNULL(i.MaGiaoDich, '') <> ISNULL(d.MaGiaoDich, '')
                     OR (i.TrangThai <> d.TrangThai AND NOT (d.TrangThai = 'HOPLE' AND i.TrangThai = 'DAHUY')))
        THROW 50502, N'Phiếu chi là chứng từ: không sửa, không xóa; chi nhầm thì chuyển sang DAHUY rồi lập phiếu mới.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.PhieuNhap AS pn ON pn.MaPN = i.MaPN
               WHERE i.NgayChi < pn.NgayNhap)
        THROW 50503, N'Ngày chi không được trước ngày nhập hàng.', 1;

    IF EXISTS (SELECT 1 FROM dbo.PhieuNhap AS pn
               WHERE pn.MaPN IN (SELECT MaPN FROM inserted)
                 AND pn.TongTien < (SELECT SUM(t.SoTien) FROM dbo.ThanhToanNCC AS t
                                    WHERE t.MaPN = pn.MaPN AND t.TrangThai = 'HOPLE'))
        THROW 50501, N'Tổng tiền đã trả vượt tổng tiền của phiếu nhập.', 1;
END
GO

-- TR17. Trigger thứ hai trên PhieuNhap. TR2 (file 04) tính lại TongTien khi sửa CT_PhieuNhap;
-- UPDATE đó kích hoạt TR17 (trigger lồng nhau), nên giảm phiếu nhập dưới số đã trả bị rollback.
-- TongTien là thuộc tính tổng hợp: phải luôn bằng SUM(SoLuong × DonGiaNhap); phiếu mới chưa có
-- dòng nên là 0. Sửa tay TongTien (không qua TR2) bị chặn 50505.
CREATE OR ALTER TRIGGER dbo.trg_PhieuNhap_CongNo ON dbo.PhieuNhap
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(TongTien) RETURN;

    IF EXISTS (SELECT 1 FROM inserted AS i
               WHERE i.TongTien <> ISNULL((SELECT SUM(CAST(ct.SoLuong AS DECIMAL(14,0)) * ct.DonGiaNhap)
                                           FROM dbo.CT_PhieuNhap AS ct WHERE ct.MaPN = i.MaPN), 0))
        THROW 50505, N'Tổng tiền phiếu nhập phải bằng tổng chi tiết (do trigger TR2 tính).', 1;

    IF OBJECT_ID(N'dbo.ThanhToanNCC') IS NULL RETURN;

    IF EXISTS (SELECT 1 FROM inserted AS i
               WHERE i.TongTien < (SELECT SUM(t.SoTien) FROM dbo.ThanhToanNCC AS t
                                   WHERE t.MaPN = i.MaPN AND t.TrangThai = 'HOPLE'))
        THROW 50504, N'Không được giảm phiếu nhập xuống dưới số tiền đã trả nhà cung cấp.', 1;
END
GO

/* =====================================================================
   3. F5 fn_CongNoPhieuNhap(@Ngay): công nợ từng phiếu nhập TẠI NGÀY @Ngay
   Chỉ tính phiếu nhập lập trước @Ngay và phiếu chi hợp lệ chi trước @Ngay.
   shortcut: không lưu thời điểm hủy phiếu chi, nên xem công nợ ở một ngày trong
   quá khứ thì phiếu chi đã hủy coi như chưa từng chi.
   Công nợ theo nhà cung cấp: GROUP BY MaNCC trên kết quả (xem phần tự kiểm tra).
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_CongNoPhieuNhap (@Ngay DATETIME2(0))
RETURNS TABLE
AS
RETURN
    SELECT pn.MaPN, pn.MaNCC, ncc.TenNCC, pn.NgayNhap, pn.TongTien,
           ISNULL(tt.DaTra, 0)                               AS DaTra,
           pn.TongTien - ISNULL(tt.DaTra, 0)                 AS ConNo,
           DATEADD(DAY, 30, pn.NgayNhap)                     AS HanTra,
           IIF(pn.TongTien > ISNULL(tt.DaTra, 0) AND @Ngay > DATEADD(DAY, 30, pn.NgayNhap),
               DATEDIFF(DAY, DATEADD(DAY, 30, pn.NgayNhap), @Ngay), 0) AS SoNgayQuaHan
    FROM dbo.PhieuNhap AS pn
    JOIN dbo.NhaCungCap AS ncc ON ncc.MaNCC = pn.MaNCC
    OUTER APPLY (SELECT SUM(t.SoTien) AS DaTra
                 FROM dbo.ThanhToanNCC AS t
                 WHERE t.MaPN = pn.MaPN AND t.TrangThai = 'HOPLE' AND t.NgayChi <= @Ngay) AS tt
    WHERE pn.NgayNhap <= @Ngay;
GO

/* =====================================================================
   4. DỮ LIỆU MẪU (một transaction), kế toán MaNV 10 lập mọi phiếu chi.
   Số tiền lấy từ PhieuNhap.TongTien (do TR2 tính), không ghi tay.
     PN1-PN11 (tháng 4-5): trả đủ sau 14 ngày; PN9, PN10 trả tiền mặt, còn lại chuyển khoản.
       PN3: lần đầu chi nhầm số tiền -> hủy -> chi lại đúng.
       PN6: trả 2 lần, 50% sau 7 ngày, phần còn lại sau 30 ngày.
     PN12 (20/09): trả 50% ngày 20/10, còn nợ -> quá hạn từ 20/10.
     PN13 (05/10): chưa trả đồng nào -> quá hạn từ 04/11.
   ===================================================================== */
SET XACT_ABORT ON;
BEGIN TRANSACTION;

    -- PN3: chi nhầm (thiếu 10%) rồi hủy
    INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc, MaGiaoDich, GhiChu)
    SELECT 3, 10, DATEADD(DAY, 14, NgayNhap), ROUND(TongTien * 0.9, -3), 'CHUYENKHOAN', 'UNC003-01', N'Nhập sai số tiền'
    FROM dbo.PhieuNhap WHERE MaPN = 3;
    UPDATE dbo.ThanhToanNCC SET TrangThai = 'DAHUY', GhiChu = N'Hủy: nhập sai số tiền, đã chi lại' WHERE MaGiaoDich = 'UNC003-01';

    -- PN1-PN11 trả đủ (trừ PN6 trả 2 lần); PN6 lần 1 và PN12 trả 50%
    INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc, MaGiaoDich, GhiChu)
    SELECT MaPN, 10,
           CASE WHEN MaPN = 3 THEN DATEADD(HOUR, 1, DATEADD(DAY, 14, NgayNhap))
                WHEN MaPN = 6 THEN DATEADD(DAY, 7, NgayNhap)
                WHEN MaPN = 12 THEN '2026-10-20T10:00:00'
                ELSE DATEADD(DAY, 14, NgayNhap) END,
           IIF(MaPN IN (6, 12), ROUND(TongTien * 0.5, -3), TongTien),
           IIF(MaPN IN (9, 10), 'TIENMAT', 'CHUYENKHOAN'),
           IIF(MaPN IN (9, 10), NULL, CONCAT('UNC', FORMAT(MaPN, '000'), IIF(MaPN = 3, '-02', '-01'))),
           CASE WHEN MaPN IN (6, 12) THEN N'Trả trước 50%' END
    FROM dbo.PhieuNhap WHERE MaPN BETWEEN 1 AND 12;

    -- PN6 lần 2: phần còn lại
    INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc, MaGiaoDich, GhiChu)
    SELECT 6, 10, DATEADD(DAY, 30, NgayNhap), TongTien - ROUND(TongTien * 0.5, -3), 'CHUYENKHOAN', 'UNC006-02', N'Trả nốt'
    FROM dbo.PhieuNhap WHERE MaPN = 6;

COMMIT;
SET XACT_ABORT OFF;
GO

/* =====================================================================
   5. TỰ KIỂM TRA: mỗi ca chạy trong transaction rồi ROLLBACK, không để lại dữ liệu.
   Mong đợi = số lỗi (0 = chạy được; 547 = vi phạm CHECK;
   50599 = lệnh chạy được nhưng kết quả sai)
   ===================================================================== */
DECLARE @Ca TABLE (STT INT IDENTITY PRIMARY KEY, KiemTra NVARCHAR(200), MongDoi INT, Lenh NVARCHAR(MAX), ThucTe INT NULL);
INSERT @Ca (KiemTra, MongDoi, Lenh) VALUES
    (N'TR16: trả PN13 nhiều hơn tổng tiền phiếu bị chặn', 50501,
     N'INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc)
       SELECT 13, 10, ''2026-12-01'', TongTien + 1000, ''TIENMAT'' FROM dbo.PhieuNhap WHERE MaPN = 13;'),
    (N'TR16: trả nốt phần còn nợ PN12 thì được, công nợ PN12 về 0', 0,
     N'INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc)
       SELECT MaPN, 10, ''2026-12-01'', ConNo, ''TIENMAT'' FROM dbo.fn_CongNoPhieuNhap(''2026-12-01'') WHERE MaPN = 12;
       IF (SELECT ConNo FROM dbo.fn_CongNoPhieuNhap(''2026-12-01'') WHERE MaPN = 12) <> 0
           THROW 50599, N''Công nợ PN12 chưa về 0'', 1;'),
    (N'TR16: trả thêm 1.000đ cho PN1 đã trả đủ bị chặn', 50501,
     N'INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc) VALUES (1, 10, ''2026-12-01'', 1000, ''TIENMAT'');'),
    (N'TR16: sửa số tiền phiếu chi bị chặn', 50502,
     N'UPDATE dbo.ThanhToanNCC SET SoTien = SoTien - 1000 WHERE MaGiaoDich = ''UNC001-01'';'),
    (N'TR16: xóa phiếu chi bị chặn', 50502,
     N'DELETE dbo.ThanhToanNCC WHERE MaGiaoDich = ''UNC001-01'';'),
    (N'TR16: hủy phiếu chi của PN1 thì được, PN1 lại còn nợ đủ tổng tiền', 0,
     N'UPDATE dbo.ThanhToanNCC SET TrangThai = ''DAHUY'' WHERE MaGiaoDich = ''UNC001-01'';
       IF (SELECT ConNo - TongTien FROM dbo.fn_CongNoPhieuNhap(''2026-12-01'') WHERE MaPN = 1) <> 0
           THROW 50599, N''Phiếu chi đã hủy vẫn được tính'', 1;'),
    (N'TR16: khôi phục phiếu chi đã hủy (PN3 lần 1) bị chặn', 50502,
     N'UPDATE dbo.ThanhToanNCC SET TrangThai = ''HOPLE'' WHERE MaGiaoDich = ''UNC003-01'';'),
    (N'TR16: lập phiếu chi ở trạng thái DAHUY bị chặn', 50502,
     N'INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc, TrangThai) VALUES (13, 10, ''2026-12-01'', 1000, ''TIENMAT'', ''DAHUY'');'),
    (N'TR16: ngày chi trước ngày nhập bị chặn', 50503,
     N'INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc) VALUES (13, 10, ''2026-10-01'', 1000, ''TIENMAT'');'),
    (N'CHECK: chuyển khoản không có số ủy nhiệm chi bị chặn', 547,
     N'INSERT dbo.ThanhToanNCC (MaPN, MaNV, NgayChi, SoTien, PhuongThuc) VALUES (13, 10, ''2026-12-01'', 1000, ''CHUYENKHOAN'');'),
    (N'TR17: giảm số lượng nhập của PN1 (đã trả đủ) bị chặn', 50504,
     N'UPDATE ct SET SoLuong = SoLuong - 1
       FROM dbo.CT_PhieuNhap AS ct
       WHERE ct.MaPN = 1
         AND ct.MaSP = (SELECT TOP (1) c.MaSP FROM dbo.CT_PhieuNhap AS c JOIN dbo.SanPham AS sp ON sp.MaSP = c.MaSP
                        WHERE c.MaPN = 1 AND c.SoLuong > 1 ORDER BY sp.SoLuongTon DESC);');

DECLARE @i INT = 1, @Lenh NVARCHAR(MAX), @So INT;
WHILE @i <= (SELECT MAX(STT) FROM @Ca)
BEGIN
    SELECT @Lenh = Lenh FROM @Ca WHERE STT = @i;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC sys.sp_executesql @Lenh;
        SET @So = 0;
    END TRY
    BEGIN CATCH
        SET @So = ERROR_NUMBER();
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK;
    UPDATE @Ca SET ThucTe = @So WHERE STT = @i;
    SET @i += 1;
END

DECLARE @Ngay DATETIME2(0) = '2026-12-01T00:00:00';
SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (
    SELECT STT, KiemTra, CAST(MongDoi AS NVARCHAR(20)), CAST(ThucTe AS NVARCHAR(20)) FROM @Ca
    UNION ALL
    SELECT 100, N'Số phiếu chi (hợp lệ / đã hủy)', N'13 / 1',
           CONCAT((SELECT COUNT(*) FROM dbo.ThanhToanNCC WHERE TrangThai = 'HOPLE'), N' / ',
                  (SELECT COUNT(*) FROM dbo.ThanhToanNCC WHERE TrangThai = 'DAHUY'))
    UNION ALL
    SELECT 101, N'PN1-PN11 đã trả hết (kể cả PN3 có phiếu hủy, PN6 trả 2 lần)', N'11',
           CAST((SELECT COUNT(*) FROM dbo.fn_CongNoPhieuNhap(@Ngay) WHERE MaPN <= 11 AND ConNo = 0) AS NVARCHAR(20))
    UNION ALL
    SELECT 102, N'Tổng còn nợ lúc 01/12/2026 = PN12 (50%) + PN13 (100%)',
           FORMAT((SELECT SUM(IIF(MaPN = 12, TongTien - ROUND(TongTien * 0.5, -3), TongTien))
                   FROM dbo.PhieuNhap WHERE MaPN IN (12, 13)), 'N0'),
           FORMAT((SELECT SUM(ConNo) FROM dbo.fn_CongNoPhieuNhap(@Ngay) WHERE MaPN <= 13), 'N0')
    UNION ALL
    SELECT 103, N'Phiếu quá hạn lúc 01/12/2026 (PN12 quá 42 ngày, PN13 quá 27 ngày)', N'12:42, 13:27',
           (SELECT STRING_AGG(CONCAT(MaPN, ':', SoNgayQuaHan), ', ') WITHIN GROUP (ORDER BY MaPN)
            FROM dbo.fn_CongNoPhieuNhap(@Ngay) WHERE SoNgayQuaHan > 0 AND MaPN <= 13)
    UNION ALL
    SELECT 104, N'Lúc 25/10/2026 chỉ PN12 quá hạn; PN13 hạn 04/11 chưa tới', N'12',
           (SELECT STRING_AGG(CAST(MaPN AS VARCHAR(10)), ', ')
            FROM dbo.fn_CongNoPhieuNhap('2026-10-25') WHERE SoNgayQuaHan > 0 AND MaPN <= 13)
    UNION ALL
    SELECT 105, N'Lúc 10/05/2026 PN6 mới trả lần 1 (50%) nên còn nợ', N'1',
           CAST((SELECT COUNT(*) FROM dbo.fn_CongNoPhieuNhap('2026-05-10') WHERE MaPN = 6 AND ConNo > 0 AND DaTra > 0) AS NVARCHAR(20))
) AS v (STT, [Kiểm tra], [Mong đợi], [Thực tế])
ORDER BY STT;

-- Công nợ theo nhà cung cấp lúc 01/12/2026 (bảng tham khảo, không chấm Đạt/SAI)
SELECT MaNCC, TenNCC, COUNT(*) AS SoPhieu, SUM(TongTien) AS TongNhap, SUM(DaTra) AS DaTra,
       SUM(ConNo) AS ConNo, MAX(SoNgayQuaHan) AS QuaHanLauNhat
FROM dbo.fn_CongNoPhieuNhap('2026-12-01T00:00:00')
GROUP BY MaNCC, TenNCC
ORDER BY ConNo DESC, MaNCC;
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu điều kiện chạy không đạt
GO
