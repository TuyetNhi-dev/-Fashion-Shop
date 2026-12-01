/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 14: kiểm kê kho, 2 bảng PhieuKiemKe, CT_KiemKe (+ 2 trigger)
   Chạy sau file 05. Chạy lại được nhiều lần (DROP rồi tạo lại).
   Chạy lại file 01 thì phải chạy lại file này. Chỉ thêm bảng: KHÔNG sửa file 01..13.

   Quy trình
     1. Thủ kho lập phiếu (TrangThai DANGKIEM).
     2. Thêm từng dòng: SoLuongHeThong = tồn trên máy LÚC GHI (TR14 kiểm tra),
        SoLuongThucTe = số đếm được. ChenhLech = ThucTe - HeThong (cột tính toán).
        Có chênh lệch thì bắt buộc ghi lý do.
     3. Chốt (DACHOT, ghi NgayChot): TR13 CỘNG ChenhLech vào BienThe.SoLuongTon.
        Cộng chênh lệch chứ không ghi đè bằng số đếm: hàng bán ra giữa lúc đếm
        và lúc chốt vẫn được trừ đúng (ca 2 phần tự kiểm tra).
        Hoặc hủy phiếu (DAHUY): tồn không đổi.
     Phiếu đã chốt/hủy là chứng từ: không đổi trạng thái, không sửa/xóa dòng.

   Lưu ý: sau khi chốt một phiếu CÓ chênh lệch thì công thức đối chiếu
   tồn = nhập - bán + trả - đổi ra (file 05, 06, 07/9_DonDep) phải cộng thêm
   SUM(ChenhLech) của các phiếu đã chốt. Dữ liệu mẫu chỉ chốt phiếu khớp hoàn toàn,
   phiếu có chênh lệch để ở DANGKIEM, nên các file đó vẫn đúng.

   BẢNG MÃ LỖI 504xx
   TR14 trg_CTKiemKe_KhoaPhieu  50401 thêm/sửa/xóa dòng của phiếu không còn DANGKIEM
                                50402 SoLuongHeThong khác tồn hiện tại của biến thể
   TR13 trg_PhieuKiemKe_Chot    50403 phiếu mới không ở DANGKIEM, hoặc bước chuyển
                                      không phải DANGKIEM -> DACHOT / DAHUY
                                50404 chốt phiếu làm tồn âm
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.BienThe WHERE MaBT = 35) OR NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MaNV = 9)
BEGIN
    RAISERROR(N'Chưa có dữ liệu mẫu: chạy file 01 -> 05 trước.', 16, 1);
    SET NOEXEC ON;
END
GO

DROP TABLE IF EXISTS dbo.CT_KiemKe, dbo.PhieuKiemKe;
GO

/* =====================================================================
   1. BẢNG
   ===================================================================== */
CREATE TABLE dbo.PhieuKiemKe (
    MaPKK       INT IDENTITY(1,1) NOT NULL,
    MaNV        INT               NOT NULL,  -- thủ kho lập phiếu
    NgayKiemKe  DATETIME2(0)      NOT NULL CONSTRAINT DF_PhieuKiemKe_NgayKiemKe DEFAULT (SYSDATETIME()),
    TrangThai   VARCHAR(10)       NOT NULL CONSTRAINT DF_PhieuKiemKe_TrangThai DEFAULT ('DANGKIEM'),
    NgayChot    DATETIME2(0)      NULL,
    GhiChu      NVARCHAR(200)     NULL,
    CONSTRAINT PK_PhieuKiemKe PRIMARY KEY (MaPKK),
    CONSTRAINT FK_PhieuKiemKe_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien (MaNV),
    CONSTRAINT CK_PhieuKiemKe_TrangThai CHECK (TrangThai IN ('DANGKIEM', 'DACHOT', 'DAHUY')),
    -- chỉ phiếu đã chốt mới có ngày chốt, và đã chốt thì bắt buộc có
    CONSTRAINT CK_PhieuKiemKe_NgayChot CHECK ((TrangThai = 'DACHOT' AND NgayChot IS NOT NULL)
                                           OR (TrangThai <> 'DACHOT' AND NgayChot IS NULL)),
    CONSTRAINT CK_PhieuKiemKe_ThuTuNgay CHECK (NgayChot >= NgayKiemKe)
);
GO

CREATE TABLE dbo.CT_KiemKe (
    MaPKK           INT           NOT NULL,
    MaBT            INT           NOT NULL,
    SoLuongHeThong  INT           NOT NULL,  -- tồn trên máy lúc ghi dòng (TR14)
    SoLuongThucTe   INT           NOT NULL,  -- số đếm được
    ChenhLech       AS (SoLuongThucTe - SoLuongHeThong) PERSISTED,  -- âm = thiếu, dương = thừa
    LyDo            NVARCHAR(200) NULL,
    CONSTRAINT PK_CT_KiemKe PRIMARY KEY (MaPKK, MaBT),
    CONSTRAINT FK_CT_KiemKe_PhieuKiemKe FOREIGN KEY (MaPKK) REFERENCES dbo.PhieuKiemKe (MaPKK),
    CONSTRAINT FK_CT_KiemKe_BienThe FOREIGN KEY (MaBT) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT CK_CT_KiemKe_SoLuong CHECK (SoLuongHeThong >= 0 AND SoLuongThucTe >= 0),
    CONSTRAINT CK_CT_KiemKe_LyDo CHECK (SoLuongThucTe = SoLuongHeThong OR LyDo IS NOT NULL)
);
GO

/* =====================================================================
   2. TRIGGER
   ===================================================================== */
-- TR14. Dòng kiểm kê chỉ thêm/sửa/xóa khi phiếu còn DANGKIEM; số hệ thống phải là tồn hiện tại
CREATE OR ALTER TRIGGER dbo.trg_CTKiemKe_KhoaPhieu ON dbo.CT_KiemKe
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM (SELECT MaPKK FROM inserted UNION SELECT MaPKK FROM deleted) AS x
               JOIN dbo.PhieuKiemKe AS p ON p.MaPKK = x.MaPKK
               WHERE p.TrangThai <> 'DANGKIEM')
        THROW 50401, N'Phiếu kiểm kê đã chốt hoặc đã hủy: không được thêm, sửa, xóa dòng.', 1;

    -- chỉ kiểm khi thêm dòng hoặc sửa chính cột SoLuongHeThong
    IF EXISTS (SELECT 1 FROM inserted AS i
               JOIN dbo.BienThe AS bt ON bt.MaBT = i.MaBT
               LEFT JOIN deleted AS d ON d.MaPKK = i.MaPKK AND d.MaBT = i.MaBT
               WHERE (d.MaBT IS NULL OR d.SoLuongHeThong <> i.SoLuongHeThong)
                 AND i.SoLuongHeThong <> bt.SoLuongTon)
        THROW 50402, N'SoLuongHeThong phải bằng tồn hiện tại của biến thể (lấy từ BienThe.SoLuongTon).', 1;
END
GO

-- TR13. Trạng thái phiếu; chốt thì cộng chênh lệch vào tồn (xử lý theo tập hợp, gộp theo MaBT)
-- shortcut: kiểm tồn âm rồi mới UPDATE; nếu có bán chen giữa hai bước thì
-- CK_BienThe_SoLuongTon (lỗi 547) vẫn chặn. Muốn báo lỗi 50404 cả lúc đó thì
-- làm như TR1: UPDATE ... WHERE SoLuongTon + Lech >= 0 rồi so số dòng đã cập nhật.
CREATE OR ALTER TRIGGER dbo.trg_PhieuKiemKe_Chot ON dbo.PhieuKiemKe
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (SELECT 1 FROM inserted AS i LEFT JOIN deleted AS d ON d.MaPKK = i.MaPKK
               WHERE (d.MaPKK IS NULL AND i.TrangThai <> 'DANGKIEM')
                  OR (d.TrangThai <> i.TrangThai AND d.TrangThai <> 'DANGKIEM'))
        THROW 50403, N'Phiếu kiểm kê mới phải ở DANGKIEM; chỉ được chuyển DANGKIEM -> DACHOT hoặc DAHUY.', 1;

    DECLARE @Lech TABLE (MaBT INT PRIMARY KEY, Lech INT NOT NULL);
    INSERT @Lech (MaBT, Lech)
    SELECT ct.MaBT, SUM(ct.ChenhLech)
    FROM inserted AS i
    JOIN deleted AS d ON d.MaPKK = i.MaPKK
    JOIN dbo.CT_KiemKe AS ct ON ct.MaPKK = i.MaPKK
    WHERE d.TrangThai = 'DANGKIEM' AND i.TrangThai = 'DACHOT'
    GROUP BY ct.MaBT
    HAVING SUM(ct.ChenhLech) <> 0;

    IF NOT EXISTS (SELECT 1 FROM @Lech) RETURN;

    IF EXISTS (SELECT 1 FROM @Lech AS l JOIN dbo.BienThe AS bt ON bt.MaBT = l.MaBT
               WHERE bt.SoLuongTon + l.Lech < 0)
        THROW 50404, N'Chốt phiếu làm tồn âm: hàng đã bán sau lúc đếm, kiểm lại số thực tế.', 1;

    UPDATE bt SET SoLuongTon = bt.SoLuongTon + l.Lech
    FROM dbo.BienThe AS bt JOIN @Lech AS l ON l.MaBT = bt.MaBT;
END
GO

/* =====================================================================
   3. DỮ LIỆU MẪU (một transaction)
   Phiếu 1 (thukho.nam): kiểm nhóm áo thun MaBT 1-6, khớp hết, đã chốt.
   Phiếu 2 (thukho.chi): kiểm MaBT 33-35, đang kiểm: MaBT 33 thiếu 1,
   MaBT 34 thừa 1, MaBT 35 khớp. Chưa chốt nên tồn chưa đổi.
   SoLuongHeThong lấy tồn lúc chạy file (đúng quy tắc của TR14).
   ===================================================================== */
SET XACT_ABORT ON;
BEGIN TRANSACTION;

    SET IDENTITY_INSERT dbo.PhieuKiemKe ON;
    INSERT dbo.PhieuKiemKe (MaPKK, MaNV, NgayKiemKe, GhiChu) VALUES
        (1, 8, '2026-10-31T08:00:00', N'Kiểm kê cuối tháng 10: nhóm áo thun'),
        (2, 9, '2026-11-30T08:00:00', N'Kiểm kê cuối tháng 11: nhóm đầm');
    SET IDENTITY_INSERT dbo.PhieuKiemKe OFF;

    INSERT dbo.CT_KiemKe (MaPKK, MaBT, SoLuongHeThong, SoLuongThucTe, LyDo)
    SELECT 1, MaBT, SoLuongTon, SoLuongTon, NULL FROM dbo.BienThe WHERE MaBT BETWEEN 1 AND 6
    UNION ALL
    SELECT 2, MaBT, SoLuongTon,
           CASE MaBT WHEN 33 THEN IIF(SoLuongTon > 0, SoLuongTon - 1, 0)
                     WHEN 34 THEN SoLuongTon + 1
                     ELSE SoLuongTon END,
           CASE MaBT WHEN 33 THEN N'Thiếu 1, nghi thất lạc khi trưng bày'
                     WHEN 34 THEN N'Thừa 1, hàng khách thử để nhầm kệ' END
    FROM dbo.BienThe WHERE MaBT BETWEEN 33 AND 35;

    UPDATE dbo.PhieuKiemKe SET TrangThai = 'DACHOT', NgayChot = '2026-10-31T17:00:00' WHERE MaPKK = 1;

COMMIT;
SET XACT_ABORT OFF;
GO

/* =====================================================================
   4. TỰ KIỂM TRA: mỗi ca chạy trong transaction rồi ROLLBACK, không để lại dữ liệu.
   Mong đợi = số lỗi (0 = chạy được; 547 = vi phạm CHECK;
   50499 = lệnh chạy được nhưng kết quả sai)
   ===================================================================== */
DECLARE @Ca TABLE (STT INT IDENTITY PRIMARY KEY, KiemTra NVARCHAR(200), MongDoi INT, Lenh NVARCHAR(MAX), ThucTe INT NULL);
INSERT @Ca (KiemTra, MongDoi, Lenh) VALUES
    (N'TR13: chốt phiếu 2 thì tồn MaBT 33 giảm 1, MaBT 34 tăng 1, MaBT 35 giữ nguyên', 0,
     N'DECLARE @T TABLE (MaBT INT, Ton INT);
       INSERT @T SELECT MaBT, SoLuongTon FROM dbo.BienThe WHERE MaBT BETWEEN 33 AND 35;
       UPDATE dbo.PhieuKiemKe SET TrangThai = ''DACHOT'', NgayChot = ''2026-11-30T17:00:00'' WHERE MaPKK = 2;
       IF EXISTS (SELECT 1 FROM @T AS t JOIN dbo.BienThe AS bt ON bt.MaBT = t.MaBT
                  JOIN dbo.CT_KiemKe AS ct ON ct.MaPKK = 2 AND ct.MaBT = t.MaBT
                  WHERE bt.SoLuongTon <> t.Ton + ct.ChenhLech)
           THROW 50499, N''Tồn sau khi chốt sai'', 1;'),
    (N'TR13: bán 1 cái MaBT 33 sau lúc đếm rồi mới chốt: tồn = đếm được - 1 (cộng chênh lệch, không ghi đè)', 0,
     N'UPDATE dbo.BienThe SET SoLuongTon = SoLuongTon - 1 WHERE MaBT = 33;  -- giả lập một lần bán
       UPDATE dbo.PhieuKiemKe SET TrangThai = ''DACHOT'', NgayChot = ''2026-11-30T17:00:00'' WHERE MaPKK = 2;
       IF (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 33)
          <> (SELECT SoLuongThucTe - 1 FROM dbo.CT_KiemKe WHERE MaPKK = 2 AND MaBT = 33)
           THROW 50499, N''Chốt đã ghi đè tồn bằng số đếm'', 1;'),
    (N'TR13: hủy phiếu 2 thì tồn không đổi', 0,
     N'DECLARE @Tong INT = (SELECT SUM(SoLuongTon) FROM dbo.BienThe);
       UPDATE dbo.PhieuKiemKe SET TrangThai = ''DAHUY'' WHERE MaPKK = 2;
       IF (SELECT SUM(SoLuongTon) FROM dbo.BienThe) <> @Tong THROW 50499, N''Hủy phiếu làm đổi tồn'', 1;'),
    (N'TR13: chốt làm tồn âm (MaBT 33 đã bán hết sau lúc đếm) bị chặn', 50404,
     N'UPDATE dbo.BienThe SET SoLuongTon = 0 WHERE MaBT = 33;
       UPDATE dbo.PhieuKiemKe SET TrangThai = ''DACHOT'', NgayChot = ''2026-11-30T17:00:00'' WHERE MaPKK = 2;'),
    (N'TR13: mở lại phiếu đã chốt (phiếu 1 về DANGKIEM) bị chặn', 50403,
     N'UPDATE dbo.PhieuKiemKe SET TrangThai = ''DANGKIEM'', NgayChot = NULL WHERE MaPKK = 1;'),
    (N'TR13: tạo phiếu mới ở trạng thái DACHOT bị chặn', 50403,
     N'INSERT dbo.PhieuKiemKe (MaNV, NgayKiemKe, TrangThai, NgayChot) VALUES (8, ''2026-12-01'', ''DACHOT'', ''2026-12-01'');'),
    (N'CHECK: chốt mà không ghi ngày chốt bị chặn', 547,
     N'UPDATE dbo.PhieuKiemKe SET TrangThai = ''DACHOT'' WHERE MaPKK = 2;'),
    (N'TR14: sửa số đếm của phiếu đã chốt (phiếu 1) bị chặn', 50401,
     N'UPDATE dbo.CT_KiemKe SET SoLuongThucTe = SoLuongThucTe + 1, LyDo = N''x'' WHERE MaPKK = 1 AND MaBT = 1;'),
    (N'TR14: xóa dòng của phiếu đã chốt bị chặn', 50401,
     N'DELETE dbo.CT_KiemKe WHERE MaPKK = 1 AND MaBT = 1;'),
    (N'TR14: thêm dòng với số hệ thống khác tồn hiện tại bị chặn', 50402,
     N'INSERT dbo.CT_KiemKe (MaPKK, MaBT, SoLuongHeThong, SoLuongThucTe, LyDo)
       SELECT 2, MaBT, SoLuongTon + 5, SoLuongTon + 5, NULL FROM dbo.BienThe WHERE MaBT = 1;'),
    (N'TR14: thêm dòng đúng tồn hiện tại vào phiếu đang kiểm thì được', 0,
     N'INSERT dbo.CT_KiemKe (MaPKK, MaBT, SoLuongHeThong, SoLuongThucTe)
       SELECT 2, MaBT, SoLuongTon, SoLuongTon FROM dbo.BienThe WHERE MaBT = 1;'),
    (N'CHECK: có chênh lệch mà không ghi lý do bị chặn', 547,
     N'UPDATE dbo.CT_KiemKe SET LyDo = NULL WHERE MaPKK = 2 AND MaBT = 33;');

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

SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (
    SELECT STT, KiemTra, CAST(MongDoi AS NVARCHAR(20)), CAST(ThucTe AS NVARCHAR(20)) FROM @Ca
    UNION ALL
    SELECT 100, N'Số dòng PhieuKiemKe / CT_KiemKe', N'2 / 9',
           CONCAT((SELECT COUNT(*) FROM dbo.PhieuKiemKe), N' / ', (SELECT COUNT(*) FROM dbo.CT_KiemKe))
    UNION ALL
    SELECT 101, N'Phiếu 1 đã chốt, 6 dòng đều khớp', N'DACHOT / 6',
           CONCAT((SELECT TrangThai FROM dbo.PhieuKiemKe WHERE MaPKK = 1), N' / ',
                  (SELECT COUNT(*) FROM dbo.CT_KiemKe WHERE MaPKK = 1 AND ChenhLech = 0))
    UNION ALL
    SELECT 102, N'Phiếu 2 đang kiểm: số dòng thiếu / thừa', N'DANGKIEM: 1 / 1',
           CONCAT((SELECT TrangThai FROM dbo.PhieuKiemKe WHERE MaPKK = 2), N': ',
                  (SELECT COUNT(*) FROM dbo.CT_KiemKe WHERE MaPKK = 2 AND ChenhLech < 0), N' / ',
                  (SELECT COUNT(*) FROM dbo.CT_KiemKe WHERE MaPKK = 2 AND ChenhLech > 0))
    UNION ALL
    SELECT 103, N'Số hệ thống của phiếu 2 = tồn hiện tại (tồn chưa bị đổi)', N'3',
           CAST((SELECT COUNT(*) FROM dbo.CT_KiemKe AS ct JOIN dbo.BienThe AS bt ON bt.MaBT = ct.MaBT
                 WHERE ct.MaPKK = 2 AND ct.SoLuongHeThong = bt.SoLuongTon) AS NVARCHAR(20))
) AS v (STT, [Kiểm tra], [Mong đợi], [Thực tế])
ORDER BY STT;
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu điều kiện chạy không đạt
GO
