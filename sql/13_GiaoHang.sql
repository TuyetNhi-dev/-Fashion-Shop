/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 13: giao hàng và trạng thái đơn online
            3 bảng DonViVanChuyen, GiaoHang, LichSuGiaoHang (+ 1 trigger)
   Chạy sau file 05 (cần 5 đơn online mẫu HĐ6, 9, 13, 18, 22). Chạy lại được
   nhiều lần (DROP rồi tạo lại). Chạy lại file 01 thì phải chạy lại file này.
   Chỉ thêm bảng: KHÔNG sửa file 01..12. sp_ThanhToanGioHang chưa tự tạo dòng
   GiaoHang cho đơn online mới (đơn mới thì INSERT GiaoHang sau khi thanh toán).

   GiaoHang quan hệ 1-1 với HoaDon ONLINE (MaHD vừa là PK vừa là FK).
   HoaDon.TrangThai giữ nguyên nghĩa cũ (HOANTHANH / DAHUY: đã bán / đã hủy);
   tiến trình giao nằm ở GiaoHang.TrangThai, mỗi lần đổi ghi một dòng LichSuGiaoHang.

   Trạng thái giao và các bước được phép (chỉ đi tới, không quay lui):
     CHOXACNHAN  -> DAXACNHAN, DAHUY
     DAXACNHAN   -> DANGGIAO,  DAHUY
     DANGGIAO    -> DAGIAO,    GIAOTHATBAI
     GIAOTHATBAI -> DANGGIAO (giao lại), DAHUY
     DAGIAO, DAHUY: trạng thái cuối
   Chuyển sang DAHUY thì hóa đơn bị hủy theo (TR7 hoàn tồn, điểm, chi tiêu,
   lượt khuyến mãi, chuyển ThanhToan sang DAHOAN).

   PhiShip là tiền shop trả cho đơn vị vận chuyển, KHÔNG cộng vào HoaDon.ThanhTien
   (giữ nguyên số liệu hóa đơn của các file trước).

   BẢNG MÃ LỖI 503xx
   TR12 trg_GiaoHang_TrangThai  50301 giao hàng cho hóa đơn không phải ONLINE
                                50302 dòng giao hàng mới không ở trạng thái CHOXACNHAN
                                50303 bước chuyển trạng thái không được phép
                                50304 hóa đơn đã hủy mà giao hàng chuyển sang trạng thái khác DAHUY
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;   -- bắt buộc cho filtered index
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF (SELECT COUNT(*) FROM dbo.HoaDon WHERE MaHD IN (6, 9, 13, 18, 22) AND KenhBan = 'ONLINE' AND TrangThai = 'HOANTHANH') <> 5
BEGIN
    RAISERROR(N'Chưa có 5 đơn online mẫu (HĐ6, 9, 13, 18, 22): chạy file 01 -> 05 trước.', 16, 1);
    SET NOEXEC ON;
END
GO

DROP TABLE IF EXISTS dbo.LichSuGiaoHang, dbo.GiaoHang, dbo.DonViVanChuyen;
GO

/* =====================================================================
   1. BẢNG
   ===================================================================== */
CREATE TABLE dbo.DonViVanChuyen (
    MaDVVC       INT IDENTITY(1,1) NOT NULL,
    TenDVVC      NVARCHAR(100)     NOT NULL,
    SoDienThoai  VARCHAR(15)       NULL,
    TrangThai    BIT               NOT NULL CONSTRAINT DF_DonViVanChuyen_TrangThai DEFAULT (1),  -- 0 = ngừng hợp tác
    CONSTRAINT PK_DonViVanChuyen PRIMARY KEY (MaDVVC),
    CONSTRAINT UQ_DonViVanChuyen_TenDVVC UNIQUE (TenDVVC),
    CONSTRAINT CK_DonViVanChuyen_SoDienThoai CHECK (LEN(SoDienThoai) BETWEEN 10 AND 11 AND SoDienThoai NOT LIKE '%[^0-9]%')
);
GO

CREATE TABLE dbo.GiaoHang (
    MaHD             INT               NOT NULL,  -- 1-1 với HoaDon ONLINE (TR12 kiểm tra kênh)
    TenNguoiNhan     NVARCHAR(100)     NOT NULL,  -- có thể khác chủ tài khoản (mua tặng)
    SoDienThoaiNhan  VARCHAR(15)       NOT NULL,
    DiaChiNhan       NVARCHAR(200)     NOT NULL,
    PhiShip          DECIMAL(12,0)     NOT NULL CONSTRAINT DF_GiaoHang_PhiShip DEFAULT (0),
    MaDVVC           INT               NULL,      -- gán khi bàn giao cho đơn vị vận chuyển
    MaVanDon         VARCHAR(30)       NULL,
    TrangThai        VARCHAR(12)       NOT NULL CONSTRAINT DF_GiaoHang_TrangThai DEFAULT ('CHOXACNHAN'),
    GhiChu           NVARCHAR(200)     NULL,      -- ghi chú của lần đổi trạng thái gần nhất (TR12 chép vào lịch sử)
    CONSTRAINT PK_GiaoHang PRIMARY KEY (MaHD),
    CONSTRAINT FK_GiaoHang_HoaDon FOREIGN KEY (MaHD) REFERENCES dbo.HoaDon (MaHD),
    CONSTRAINT FK_GiaoHang_DonViVanChuyen FOREIGN KEY (MaDVVC) REFERENCES dbo.DonViVanChuyen (MaDVVC),
    CONSTRAINT CK_GiaoHang_SoDienThoaiNhan CHECK (LEN(SoDienThoaiNhan) BETWEEN 10 AND 11 AND SoDienThoaiNhan NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_GiaoHang_PhiShip CHECK (PhiShip >= 0),
    CONSTRAINT CK_GiaoHang_TrangThai CHECK (TrangThai IN ('CHOXACNHAN', 'DAXACNHAN', 'DANGGIAO', 'DAGIAO', 'GIAOTHATBAI', 'DAHUY')),
    -- đã bàn giao cho đơn vị vận chuyển thì phải có đơn vị và mã vận đơn
    CONSTRAINT CK_GiaoHang_CoVanDon CHECK (TrangThai IN ('CHOXACNHAN', 'DAXACNHAN', 'DAHUY')
                                        OR (MaDVVC IS NOT NULL AND MaVanDon IS NOT NULL)),
    CONSTRAINT CK_GiaoHang_VanDonCoDonVi CHECK (MaVanDon IS NULL OR MaDVVC IS NOT NULL)
);
GO

-- Mã vận đơn không trùng trong cùng một đơn vị vận chuyển
CREATE UNIQUE NONCLUSTERED INDEX UQ_GiaoHang_DVVC_MaVanDon
    ON dbo.GiaoHang (MaDVVC, MaVanDon) WHERE MaVanDon IS NOT NULL;
GO

-- Ghi bởi TR12, giống LichSuGia ghi bởi TR3
CREATE TABLE dbo.LichSuGiaoHang (
    MaLSGH        INT IDENTITY(1,1) NOT NULL,
    MaHD          INT               NOT NULL,
    TrangThaiCu   VARCHAR(12)       NULL,      -- NULL = dòng đầu tiên lúc tạo
    TrangThaiMoi  VARCHAR(12)       NOT NULL,
    ThoiGian      DATETIME2(0)      NOT NULL CONSTRAINT DF_LichSuGiaoHang_ThoiGian DEFAULT (SYSDATETIME()),
    NguoiCapNhat  SYSNAME           NOT NULL CONSTRAINT DF_LichSuGiaoHang_NguoiCapNhat DEFAULT (SUSER_SNAME()),
    GhiChu        NVARCHAR(200)     NULL,
    CONSTRAINT PK_LichSuGiaoHang PRIMARY KEY (MaLSGH),
    CONSTRAINT FK_LichSuGiaoHang_GiaoHang FOREIGN KEY (MaHD) REFERENCES dbo.GiaoHang (MaHD),
    CONSTRAINT CK_LichSuGiaoHang_DoiTrangThai CHECK (TrangThaiCu IS NULL OR TrangThaiCu <> TrangThaiMoi)
);
GO

/* =====================================================================
   2. TRIGGER TR12: kênh bán, bước chuyển trạng thái, hủy theo hóa đơn, ghi lịch sử
   shortcut: hủy hóa đơn bằng sp_HuyHoaDon không tự chuyển GiaoHang sang DAHUY
   (TR7 ở file 04 không biết bảng này); sau khi hủy thì cập nhật GiaoHang sang DAHUY.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_GiaoHang_TrangThai ON dbo.GiaoHang
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (SELECT 1 FROM inserted AS i LEFT JOIN deleted AS d ON d.MaHD = i.MaHD
               WHERE d.MaHD IS NULL AND i.TrangThai <> 'CHOXACNHAN')
        THROW 50302, N'Đơn giao hàng mới phải ở trạng thái CHOXACNHAN.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.HoaDon AS hd ON hd.MaHD = i.MaHD
               WHERE hd.KenhBan <> 'ONLINE')
        THROW 50301, N'Chỉ hóa đơn ONLINE mới có giao hàng.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.HoaDon AS hd ON hd.MaHD = i.MaHD
               WHERE hd.TrangThai = 'DAHUY' AND i.TrangThai <> 'DAHUY')
        THROW 50304, N'Hóa đơn đã hủy: giao hàng chỉ được chuyển sang DAHUY.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN deleted AS d ON d.MaHD = i.MaHD
               WHERE i.TrangThai <> d.TrangThai
                 AND NOT EXISTS (SELECT 1 FROM (VALUES
                         ('CHOXACNHAN', 'DAXACNHAN'), ('CHOXACNHAN', 'DAHUY'),
                         ('DAXACNHAN', 'DANGGIAO'),   ('DAXACNHAN', 'DAHUY'),
                         ('DANGGIAO', 'DAGIAO'),      ('DANGGIAO', 'GIAOTHATBAI'),
                         ('GIAOTHATBAI', 'DANGGIAO'), ('GIAOTHATBAI', 'DAHUY')) AS b (Tu, Den)
                     WHERE b.Tu = d.TrangThai AND b.Den = i.TrangThai))
        THROW 50303, N'Bước chuyển trạng thái giao hàng không được phép (chỉ đi tới, xem đầu file 13).', 1;

    -- Hủy giao thì hủy hóa đơn: TR7 hoàn tồn, điểm, chi tiêu, lượt KM và ThanhToan
    UPDATE hd SET TrangThai = 'DAHUY'
    FROM dbo.HoaDon AS hd
    JOIN inserted AS i ON i.MaHD = hd.MaHD
    WHERE i.TrangThai = 'DAHUY' AND hd.TrangThai = 'HOANTHANH';

    INSERT dbo.LichSuGiaoHang (MaHD, TrangThaiCu, TrangThaiMoi, GhiChu)
    SELECT i.MaHD, d.TrangThai, i.TrangThai, i.GhiChu
    FROM inserted AS i LEFT JOIN deleted AS d ON d.MaHD = i.MaHD
    WHERE d.MaHD IS NULL OR i.TrangThai <> d.TrangThai;
END
GO

/* =====================================================================
   3. DỮ LIỆU MẪU (một transaction)
   Đi qua từng bước bằng UPDATE để TR12 tự ghi lịch sử, rồi đặt lại
   LichSuGiaoHang.ThoiGian theo dòng thời gian mẫu (cách 12 giờ một bước
   kể từ lúc lập hóa đơn), giống cách file 05 sửa LichSuGia.NgayThayDoi.
   Kết quả: HĐ6, 9, 18 đã giao; HĐ13 giao thất bại một lần rồi giao lại
   thành công; HĐ22 đang giao. HĐ18 giao cho người nhận khác chủ tài khoản.
   ===================================================================== */
SET XACT_ABORT ON;
BEGIN TRANSACTION;

    SET IDENTITY_INSERT dbo.DonViVanChuyen ON;
    INSERT dbo.DonViVanChuyen (MaDVVC, TenDVVC, SoDienThoai) VALUES
        (1, N'Giao Hàng Nhanh',     '0281000001'),
        (2, N'Giao Hàng Tiết Kiệm', '0281000002'),
        (3, N'Viettel Post',        '0281000003');
    SET IDENTITY_INSERT dbo.DonViVanChuyen OFF;

    -- Người nhận mặc định là chủ tài khoản; HĐ18 KH4 mua tặng
    INSERT dbo.GiaoHang (MaHD, TenNguoiNhan, SoDienThoaiNhan, DiaChiNhan, PhiShip)
    SELECT hd.MaHD,
           IIF(hd.MaHD = 18, N'Phạm Thu Hà', kh.HoTen),
           IIF(hd.MaHD = 18, '0909555018', kh.SoDienThoai),
           IIF(hd.MaHD = 18, N'Q. Hải Châu, TP. Đà Nẵng', kh.DiaChi),
           IIF(hd.MaHD = 18, 45000, 30000)
    FROM dbo.HoaDon AS hd JOIN dbo.KhachHang AS kh ON kh.MaKH = hd.MaKH
    WHERE hd.MaHD IN (6, 9, 13, 18, 22);

    UPDATE dbo.GiaoHang SET TrangThai = 'DAXACNHAN', GhiChu = N'Shop đã xác nhận và đóng gói';

    UPDATE g SET TrangThai = 'DANGGIAO', MaDVVC = v.MaDVVC, MaVanDon = v.MaVanDon, GhiChu = N'Bàn giao cho đơn vị vận chuyển'
    FROM dbo.GiaoHang AS g
    JOIN (VALUES (6, 1, 'GHN260521A01'), (9, 2, 'GHTK260619B07'), (13, 1, 'GHN260729C15'),
                 (18, 3, 'VTP261011D22'), (22, 2, 'GHTK261121E09')) AS v (MaHD, MaDVVC, MaVanDon)
      ON v.MaHD = g.MaHD;

    UPDATE dbo.GiaoHang SET TrangThai = 'GIAOTHATBAI', GhiChu = N'Khách không nghe máy' WHERE MaHD = 13;
    UPDATE dbo.GiaoHang SET TrangThai = 'DANGGIAO',    GhiChu = N'Giao lại lần 2'       WHERE MaHD = 13;
    UPDATE dbo.GiaoHang SET TrangThai = 'DAGIAO',      GhiChu = N'Khách đã nhận hàng'   WHERE MaHD IN (6, 9, 13, 18);

    UPDATE ls SET ThoiGian = DATEADD(HOUR, 12 * (x.Buoc - 1), hd.NgayLap)
    FROM dbo.LichSuGiaoHang AS ls
    JOIN (SELECT MaLSGH, ROW_NUMBER() OVER (PARTITION BY MaHD ORDER BY MaLSGH) AS Buoc
          FROM dbo.LichSuGiaoHang) AS x ON x.MaLSGH = ls.MaLSGH
    JOIN dbo.HoaDon AS hd ON hd.MaHD = ls.MaHD;

COMMIT;
SET XACT_ABORT OFF;
GO

/* =====================================================================
   4. TỰ KIỂM TRA: mỗi ca chạy trong transaction rồi ROLLBACK, không để lại dữ liệu.
   Mong đợi = số lỗi (0 = chạy được; 547 = vi phạm CHECK; 2601 = trùng unique index;
   50399 = lệnh chạy được nhưng kết quả sai)
   ===================================================================== */
DECLARE @Ca TABLE (STT INT IDENTITY PRIMARY KEY, KiemTra NVARCHAR(200), MongDoi INT, Lenh NVARCHAR(MAX), ThucTe INT NULL);
INSERT @Ca (KiemTra, MongDoi, Lenh) VALUES
    (N'TR12: giao hàng cho hóa đơn tại quầy (HĐ1) bị chặn', 50301,
     N'INSERT dbo.GiaoHang (MaHD, TenNguoiNhan, SoDienThoaiNhan, DiaChiNhan) VALUES (1, N''A'', ''0909000001'', N''B'');'),
    (N'TR12: dòng giao hàng mới không ở CHOXACNHAN bị chặn', 50302,
     N'INSERT dbo.GiaoHang (MaHD, TenNguoiNhan, SoDienThoaiNhan, DiaChiNhan, TrangThai) VALUES (1, N''A'', ''0909000001'', N''B'', ''DAXACNHAN'');'),
    (N'TR12: lùi trạng thái DAGIAO -> DANGGIAO (HĐ6) bị chặn', 50303,
     N'UPDATE dbo.GiaoHang SET TrangThai = ''DANGGIAO'' WHERE MaHD = 6;'),
    (N'TR12: hủy đơn đã giao DAGIAO -> DAHUY (HĐ6) bị chặn', 50303,
     N'UPDATE dbo.GiaoHang SET TrangThai = ''DAHUY'' WHERE MaHD = 6;'),
    (N'TR12: DANGGIAO -> DAGIAO (HĐ22) thì được, ghi thêm 1 dòng lịch sử', 0,
     N'DECLARE @n INT = (SELECT COUNT(*) FROM dbo.LichSuGiaoHang WHERE MaHD = 22);
       UPDATE dbo.GiaoHang SET TrangThai = ''DAGIAO'' WHERE MaHD = 22;
       IF (SELECT COUNT(*) FROM dbo.LichSuGiaoHang WHERE MaHD = 22) <> @n + 1 THROW 50399, N''Không ghi lịch sử'', 1;'),
    (N'CHECK: đang giao mà không có mã vận đơn bị chặn', 547,
     N'UPDATE dbo.GiaoHang SET MaVanDon = NULL WHERE MaHD = 22;'),
    (N'Index: trùng mã vận đơn trong cùng đơn vị bị chặn', 2601,
     N'UPDATE g SET MaDVVC = x.MaDVVC, MaVanDon = x.MaVanDon
       FROM dbo.GiaoHang AS g CROSS JOIN (SELECT MaDVVC, MaVanDon FROM dbo.GiaoHang WHERE MaHD = 6) AS x
       WHERE g.MaHD = 22;'),
    (N'TR12: giao thất bại rồi hủy (HĐ22) thì hóa đơn bị hủy, tồn MaBT 12 +1, ThanhToan DAHOAN', 0,
     N'DECLARE @Ton INT = (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 12);
       UPDATE dbo.GiaoHang SET TrangThai = ''GIAOTHATBAI'', GhiChu = N''Sai địa chỉ'' WHERE MaHD = 22;
       UPDATE dbo.GiaoHang SET TrangThai = ''DAHUY'',       GhiChu = N''Hoàn về shop'' WHERE MaHD = 22;
       IF (SELECT TrangThai FROM dbo.HoaDon WHERE MaHD = 22) <> ''DAHUY''
          OR (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 12) <> @Ton + 1
          OR EXISTS (SELECT 1 FROM dbo.ThanhToan WHERE MaHD = 22 AND TrangThai <> ''DAHOAN'')
           THROW 50399, N''Hủy giao hàng không hủy hóa đơn'', 1;'),
    (N'TR12: hóa đơn đã hủy thì giao hàng không đi tiếp được', 50304,
     N'UPDATE dbo.HoaDon SET TrangThai = ''DAHUY'' WHERE MaHD = 22;
       UPDATE dbo.GiaoHang SET TrangThai = ''GIAOTHATBAI'' WHERE MaHD = 22;');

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
    SELECT 100, N'Số dòng DonViVanChuyen / GiaoHang / LichSuGiaoHang', N'3 / 5 / 21',
           CONCAT((SELECT COUNT(*) FROM dbo.DonViVanChuyen), N' / ', (SELECT COUNT(*) FROM dbo.GiaoHang), N' / ',
                  (SELECT COUNT(*) FROM dbo.LichSuGiaoHang))
    UNION ALL
    SELECT 101, N'Trạng thái: đã giao / đang giao', N'4 / 1',
           CONCAT((SELECT COUNT(*) FROM dbo.GiaoHang WHERE TrangThai = 'DAGIAO'), N' / ',
                  (SELECT COUNT(*) FROM dbo.GiaoHang WHERE TrangThai = 'DANGGIAO'))
    UNION ALL
    SELECT 102, N'Trạng thái hiện tại = dòng lịch sử mới nhất', N'5',
           CAST((SELECT COUNT(*) FROM dbo.GiaoHang AS g
                 WHERE g.TrangThai = (SELECT TOP (1) TrangThaiMoi FROM dbo.LichSuGiaoHang AS ls
                                      WHERE ls.MaHD = g.MaHD ORDER BY ls.MaLSGH DESC)) AS NVARCHAR(20))
    UNION ALL
    SELECT 103, N'Hóa đơn 6, 9, 13, 18, 22 vẫn HOANTHANH (dữ liệu mẫu không đổi)', N'5',
           CAST((SELECT COUNT(*) FROM dbo.HoaDon WHERE MaHD IN (6, 9, 13, 18, 22) AND TrangThai = 'HOANTHANH') AS NVARCHAR(20))
) AS v (STT, [Kiểm tra], [Mong đợi], [Thực tế])
ORDER BY STT;
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu điều kiện chạy không đạt
GO
