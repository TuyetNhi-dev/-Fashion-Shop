/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 16: thu chi và quỹ
            3 bảng QuyTien, DanhMucThuChi, PhieuThuChi, 1 trigger,
            view V5 vw_SoQuy, function F6 fn_SoDuQuy(@Ngay)
   Chạy sau file 15 (sổ quỹ đọc cả ThanhToanNCC). Chạy lại được nhiều lần.
   Chạy lại file 01 thì phải chạy lại 12 -> 16; chạy lại file 15 thì chạy lại file này
   (vw_SoQuy đọc ThanhToanNCC). Chỉ thêm đối tượng mới: KHÔNG sửa file 01..15.

   Ý tưởng
     - PhieuThuChi chỉ ghi các khoản NGOÀI bán hàng và nhập hàng: thuê mặt bằng,
       lương, điện nước, quảng cáo, thanh lý, chuyển tiền giữa các quỹ...
     - Tiền bán hàng, tiền hoàn cho khách và tiền trả nhà cung cấp ĐÃ có ở
       HoaDon, PhieuDoiTra, ThanhToanNCC. Không ghi lại lần hai (sẽ dư thừa và
       dễ lệch); view vw_SoQuy gộp 4 nguồn thành một sổ quỹ.
     - Tiền tự động vào QUỸ CHÍNH theo phương thức: TIENMAT -> quỹ tiền mặt chính,
       THE / CHUYENKHOAN / VIDIENTU -> tài khoản ngân hàng chính (LaQuyChinh = 1,
       mỗi loại quỹ đúng một quỹ chính).
     - Số dư KHÔNG lưu thành cột: số dư = SoDuDauKy + tổng thu - tổng chi
       (fn_SoDuQuy), xem được số dư tại một ngày bất kỳ.

   Quy ước của sổ quỹ (shortcut, ghi trong báo cáo)
     - Hóa đơn DAHUY không tính: hệ thống không lưu lúc hoàn tiền,
       nên coi như tiền chưa từng vào quỹ.
     - Tiền hoàn của phiếu TRA chi từ quỹ tiền mặt chính (PhieuDoiTra không có
       phương thức hoàn).

   BẢNG MÃ LỖI 506xx
   TR18 trg_PhieuThuChi_KiemTra 50601 sửa/xóa phiếu, khôi phục phiếu đã hủy, lập phiếu ở DAHUY
                                50602 số dư quỹ (cuối sổ) bị âm sau khi lập hoặc hủy phiếu
                                50603 ngày lập trước ngày mở quỹ
                                50604 lập phiếu vào quỹ đã ngừng dùng
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;   -- bắt buộc cho filtered index
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF OBJECT_ID(N'dbo.ThanhToanNCC') IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MaNV = 10)
BEGIN
    RAISERROR(N'Chưa có dữ liệu mẫu hoặc bảng ThanhToanNCC: chạy file 01 -> 05 và file 15 trước.', 16, 1);
    SET NOEXEC ON;
END
GO

DROP TABLE IF EXISTS dbo.PhieuThuChi, dbo.DanhMucThuChi, dbo.QuyTien;
GO

/* =====================================================================
   1. BẢNG
   ===================================================================== */
CREATE TABLE dbo.QuyTien (
    MaQuy       INT IDENTITY(1,1) NOT NULL,
    TenQuy      NVARCHAR(100)     NOT NULL,
    LoaiQuy     VARCHAR(10)       NOT NULL,  -- TIENMAT | NGANHANG
    SoTaiKhoan  VARCHAR(30)       NULL,      -- chỉ quỹ ngân hàng
    SoDuDauKy   DECIMAL(14,0)     NOT NULL CONSTRAINT DF_QuyTien_SoDuDauKy DEFAULT (0),
    NgayMo      DATETIME2(0)      NOT NULL,  -- số dư đầu kỳ tính tại ngày này
    LaQuyChinh  BIT               NOT NULL CONSTRAINT DF_QuyTien_LaQuyChinh DEFAULT (0),  -- nhận tiền bán hàng tự động
    TrangThai   BIT               NOT NULL CONSTRAINT DF_QuyTien_TrangThai DEFAULT (1),   -- 0 = ngừng dùng
    CONSTRAINT PK_QuyTien PRIMARY KEY (MaQuy),
    CONSTRAINT UQ_QuyTien_TenQuy UNIQUE (TenQuy),
    CONSTRAINT CK_QuyTien_LoaiQuy CHECK (LoaiQuy IN ('TIENMAT', 'NGANHANG')),
    CONSTRAINT CK_QuyTien_SoTaiKhoan CHECK ((LoaiQuy = 'NGANHANG' AND SoTaiKhoan IS NOT NULL)
                                         OR (LoaiQuy = 'TIENMAT' AND SoTaiKhoan IS NULL)),
    CONSTRAINT CK_QuyTien_SoDuDauKy CHECK (SoDuDauKy >= 0),
    CONSTRAINT CK_QuyTien_QuyChinhDangDung CHECK (LaQuyChinh = 0 OR TrangThai = 1)
);
GO

-- Mỗi loại quỹ đúng một quỹ chính (tiền bán hàng biết đi vào đâu)
CREATE UNIQUE NONCLUSTERED INDEX UQ_QuyTien_LoaiQuy_QuyChinh
    ON dbo.QuyTien (LoaiQuy) WHERE LaQuyChinh = 1;
GO

CREATE TABLE dbo.DanhMucThuChi (
    MaDMTC   INT IDENTITY(1,1) NOT NULL,
    TenDMTC  NVARCHAR(100)     NOT NULL,
    Loai     VARCHAR(4)        NOT NULL,  -- THU | CHI
    CONSTRAINT PK_DanhMucThuChi PRIMARY KEY (MaDMTC),
    CONSTRAINT UQ_DanhMucThuChi_TenDMTC UNIQUE (TenDMTC),
    CONSTRAINT CK_DanhMucThuChi_Loai CHECK (Loai IN ('THU', 'CHI'))
);
GO

-- Thu hay chi lấy theo danh mục (MaDMTC -> Loai), không lưu lại trong phiếu (3NF)
CREATE TABLE dbo.PhieuThuChi (
    MaPTC      INT IDENTITY(1,1) NOT NULL,
    MaQuy      INT               NOT NULL,
    MaDMTC     INT               NOT NULL,
    MaNV       INT               NOT NULL,
    NgayLap    DATETIME2(0)      NOT NULL CONSTRAINT DF_PhieuThuChi_NgayLap DEFAULT (SYSDATETIME()),
    SoTien     DECIMAL(14,0)     NOT NULL,
    NoiDung    NVARCHAR(200)     NOT NULL,
    TrangThai  VARCHAR(10)       NOT NULL CONSTRAINT DF_PhieuThuChi_TrangThai DEFAULT ('HOPLE'),
    CONSTRAINT PK_PhieuThuChi PRIMARY KEY (MaPTC),
    CONSTRAINT FK_PhieuThuChi_QuyTien FOREIGN KEY (MaQuy) REFERENCES dbo.QuyTien (MaQuy),
    CONSTRAINT FK_PhieuThuChi_DanhMucThuChi FOREIGN KEY (MaDMTC) REFERENCES dbo.DanhMucThuChi (MaDMTC),
    CONSTRAINT FK_PhieuThuChi_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien (MaNV),
    CONSTRAINT CK_PhieuThuChi_SoTien CHECK (SoTien > 0),
    CONSTRAINT CK_PhieuThuChi_TrangThai CHECK (TrangThai IN ('HOPLE', 'DAHUY'))
);
GO

/* =====================================================================
   2. V5 vw_SoQuy: mọi dòng tiền vào/ra của từng quỹ, từ 4 nguồn
   ===================================================================== */
CREATE OR ALTER VIEW dbo.vw_SoQuy
AS
    -- 1. Phiếu thu chi nhập tay
    SELECT p.MaQuy, p.NgayLap AS NgayGhiSo, 'THUCHI' AS Nguon, CONCAT('PTC', p.MaPTC) AS MaChungTu,
           CONCAT(dm.TenDMTC, N': ', p.NoiDung) AS DienGiai,
           IIF(dm.Loai = 'THU', p.SoTien, 0) AS Thu, IIF(dm.Loai = 'CHI', p.SoTien, 0) AS Chi
    FROM dbo.PhieuThuChi AS p
    JOIN dbo.DanhMucThuChi AS dm ON dm.MaDMTC = p.MaDMTC
    WHERE p.TrangThai = 'HOPLE'
    UNION ALL
    -- 2. Tiền khách trả (hóa đơn đã hủy không tính; hóa đơn 0đ không có khoản thu)
    SELECT q.MaQuy, hd.NgayLap, 'BANHANG', CONCAT('HD', hd.MaHD),
           CONCAT(N'Thu tiền hóa đơn ', hd.MaHD, N' (', hd.PhuongThuc, N')'), hd.ThanhTien, 0
    FROM dbo.HoaDon AS hd
    JOIN dbo.QuyTien AS q ON q.LaQuyChinh = 1 AND q.LoaiQuy = IIF(hd.PhuongThuc = 'TIENMAT', 'TIENMAT', 'NGANHANG')
    WHERE hd.TrangThai = 'HOANTHANH' AND hd.ThanhTien > 0
    UNION ALL
    -- 3. Hoàn tiền phiếu trả hàng: chi từ quỹ tiền mặt chính
    SELECT q.MaQuy, p.NgayDoiTra, 'HOANTIEN', CONCAT('PDT', p.MaPDT),
           CONCAT(N'Hoàn tiền trả hàng, hóa đơn ', hd.MaHD), 0, p.TongTienHoan
    FROM dbo.PhieuDoiTra AS p
    JOIN dbo.HoaDon AS hd ON hd.MaGH = p.MaGH  -- hóa đơn gốc = hóa đơn của cùng giỏ
    JOIN dbo.QuyTien AS q ON q.LaQuyChinh = 1 AND q.LoaiQuy = 'TIENMAT'
    WHERE p.TongTienHoan > 0
    UNION ALL
    -- 4. Trả tiền nhà cung cấp (file 15)
    SELECT q.MaQuy, t.NgayChi, 'TRANCC', CONCAT('TTNCC', t.MaTTNCC),
           CONCAT(N'Trả nhà cung cấp, phiếu nhập ', t.MaPN), 0, t.SoTien
    FROM dbo.ThanhToanNCC AS t
    JOIN dbo.QuyTien AS q ON q.LaQuyChinh = 1 AND q.LoaiQuy = IIF(t.PhuongThuc = 'TIENMAT', 'TIENMAT', 'NGANHANG')
    WHERE t.TrangThai = 'HOPLE';
GO

/* =====================================================================
   3. F6 fn_SoDuQuy(@Ngay): số dư từng quỹ tại ngày @Ngay
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_SoDuQuy (@Ngay DATETIME2(0))
RETURNS TABLE
AS
RETURN
    SELECT q.MaQuy, q.TenQuy, q.LoaiQuy, q.SoDuDauKy,
           ISNULL(SUM(s.Thu), 0) AS TongThu,
           ISNULL(SUM(s.Chi), 0) AS TongChi,
           q.SoDuDauKy + ISNULL(SUM(s.Thu), 0) - ISNULL(SUM(s.Chi), 0) AS SoDu
    FROM dbo.QuyTien AS q
    LEFT JOIN dbo.vw_SoQuy AS s ON s.MaQuy = q.MaQuy AND s.NgayGhiSo <= @Ngay
    WHERE q.NgayMo <= @Ngay
    GROUP BY q.MaQuy, q.TenQuy, q.LoaiQuy, q.SoDuDauKy;
GO

/* =====================================================================
   4. TR18: phiếu thu chi là chứng từ; không để quỹ âm
   shortcut: chỉ kiểm số dư CUỐI SỔ của quỹ có phiếu thay đổi, và chỉ khi lập/hủy
   PhieuThuChi; tiền bán hàng, hoàn tiền, trả nhà cung cấp không đi qua trigger này.
   Lập phiếu lùi ngày có thể làm âm một ngày trong quá khứ mà cuối sổ vẫn dương.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_PhieuThuChi_KiemTra ON dbo.PhieuThuChi
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM deleted AS d LEFT JOIN inserted AS i ON i.MaPTC = d.MaPTC WHERE i.MaPTC IS NULL)
       OR EXISTS (SELECT 1 FROM inserted AS i LEFT JOIN deleted AS d ON d.MaPTC = i.MaPTC
                  WHERE d.MaPTC IS NULL AND i.TrangThai <> 'HOPLE')
       OR EXISTS (SELECT 1 FROM inserted AS i JOIN deleted AS d ON d.MaPTC = i.MaPTC
                  WHERE i.MaQuy <> d.MaQuy OR i.MaDMTC <> d.MaDMTC OR i.MaNV <> d.MaNV
                     OR i.NgayLap <> d.NgayLap OR i.SoTien <> d.SoTien
                     OR (i.TrangThai <> d.TrangThai AND NOT (d.TrangThai = 'HOPLE' AND i.TrangThai = 'DAHUY')))
        THROW 50601, N'Phiếu thu chi là chứng từ: không sửa, không xóa; lập nhầm thì chuyển sang DAHUY rồi lập phiếu mới.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i LEFT JOIN deleted AS d ON d.MaPTC = i.MaPTC
               JOIN dbo.QuyTien AS q ON q.MaQuy = i.MaQuy
               WHERE d.MaPTC IS NULL AND q.TrangThai = 0)
        THROW 50604, N'Quỹ đã ngừng dùng, không lập phiếu được.', 1;

    IF EXISTS (SELECT 1 FROM inserted AS i JOIN dbo.QuyTien AS q ON q.MaQuy = i.MaQuy
               WHERE i.NgayLap < q.NgayMo)
        THROW 50603, N'Ngày lập phiếu trước ngày mở quỹ.', 1;

    IF EXISTS (SELECT 1 FROM dbo.fn_SoDuQuy('9999-12-31T23:59:59') AS sd
               WHERE sd.SoDu < 0 AND sd.MaQuy IN (SELECT MaQuy FROM inserted))
        THROW 50602, N'Số dư quỹ không đủ.', 1;
END
GO

/* =====================================================================
   5. DỮ LIỆU MẪU (một transaction), kế toán MaNV 10 lập mọi phiếu.
   Số dư đầu kỳ ngày 01/04/2026 (vốn chủ shop, trước phiếu nhập đầu tiên 25/04).
   Lương tháng = tổng LuongCoBan của nhân viên đang làm (không ghi tay).
   ===================================================================== */
SET XACT_ABORT ON;
BEGIN TRANSACTION;

    SET IDENTITY_INSERT dbo.QuyTien ON;
    INSERT dbo.QuyTien (MaQuy, TenQuy, LoaiQuy, SoTaiKhoan, SoDuDauKy, NgayMo, LaQuyChinh) VALUES
        (1, N'Quỹ tiền mặt tại quầy',  'TIENMAT',  NULL,            50000000,  '2026-04-01T00:00:00', 1),
        (2, N'Tài khoản Vietcombank',  'NGANHANG', '0071000123456', 500000000, '2026-04-01T00:00:00', 1),
        (3, N'Két dự phòng',           'TIENMAT',  NULL,            10000000,  '2026-04-01T00:00:00', 0);
    SET IDENTITY_INSERT dbo.QuyTien OFF;

    SET IDENTITY_INSERT dbo.DanhMucThuChi ON;
    INSERT dbo.DanhMucThuChi (MaDMTC, TenDMTC, Loai) VALUES
        (1, N'Thuê mặt bằng',        'CHI'),
        (2, N'Lương nhân viên',      'CHI'),
        (3, N'Điện, nước, internet', 'CHI'),
        (4, N'Quảng cáo, marketing', 'CHI'),
        (5, N'Chuyển quỹ đi',        'CHI'),
        (6, N'Chi khác',             'CHI'),
        (7, N'Nhận chuyển quỹ',      'THU'),
        (8, N'Thanh lý tài sản',     'THU'),
        (9, N'Thu khác',             'THU');
    SET IDENTITY_INSERT dbo.DanhMucThuChi OFF;

    DECLARE @Luong DECIMAL(14,0) = (SELECT SUM(LuongCoBan) FROM dbo.NhanVien WHERE TrangThai = 1);

    INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung) VALUES
        (2, 1, 10, '2026-09-05T09:00:00', 15000000, N'Tiền thuê tháng 9/2026'),
        (2, 1, 10, '2026-10-05T09:00:00', 15000000, N'Tiền thuê tháng 10/2026'),
        (2, 1, 10, '2026-11-05T09:00:00', 15000000, N'Tiền thuê tháng 11/2026'),
        (2, 2, 10, '2026-09-30T16:00:00', @Luong,   N'Lương tháng 9/2026'),
        (2, 2, 10, '2026-10-31T16:00:00', @Luong,   N'Lương tháng 10/2026'),
        (1, 3, 10, '2026-09-10T10:00:00', 2400000,  N'Điện nước tháng 8/2026'),
        (1, 3, 10, '2026-10-10T10:00:00', 2650000,  N'Điện nước tháng 9/2026'),
        (1, 3, 10, '2026-11-10T10:00:00', 2500000,  N'Điện nước tháng 10/2026'),
        (1, 8, 10, '2026-10-20T15:00:00', 1500000,  N'Bán thanh lý 3 ma-nơ-canh cũ'),
        (2, 4, 10, '2026-11-20T11:00:00', 8000000,  N'Quảng cáo Facebook dịp Black Friday'),
        -- Nộp tiền mặt vào tài khoản: một phiếu chi ở quỹ 1, một phiếu thu ở quỹ 2
        (1, 5, 10, '2026-11-15T17:00:00', 20000000, N'Nộp tiền mặt vào tài khoản Vietcombank'),
        (2, 7, 10, '2026-11-15T17:00:00', 20000000, N'Nhận tiền mặt nộp từ quầy'),
        (1, 6, 10, '2026-11-25T10:00:00', 500000,   N'Mua văn phòng phẩm');

    -- Phiếu cuối lập nhầm (đã mua bằng tiền két dự phòng) -> hủy
    UPDATE dbo.PhieuThuChi SET TrangThai = 'DAHUY', NoiDung = N'Hủy: lập nhầm quỹ (mua văn phòng phẩm)'
    WHERE MaQuy = 1 AND MaDMTC = 6 AND NgayLap = '2026-11-25T10:00:00';

COMMIT;
SET XACT_ABORT OFF;
GO

/* =====================================================================
   6. TỰ KIỂM TRA: mỗi ca chạy trong transaction rồi ROLLBACK, không để lại dữ liệu.
   Mong đợi = số lỗi (0 = chạy được; 547 = vi phạm CHECK; 2601 = trùng unique index;
   50699 = lệnh chạy được nhưng kết quả sai)
   ===================================================================== */
DECLARE @Ca TABLE (STT INT IDENTITY PRIMARY KEY, KiemTra NVARCHAR(200), MongDoi INT, Lenh NVARCHAR(MAX), ThucTe INT NULL);
INSERT @Ca (KiemTra, MongDoi, Lenh) VALUES
    (N'TR18: chi 11 triệu từ két dự phòng (có 10 triệu) bị chặn', 50602,
     N'INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung) VALUES (3, 6, 10, ''2026-12-01'', 11000000, N''x'');'),
    (N'TR18: chi 4 triệu từ két dự phòng thì được, số dư còn 6 triệu', 0,
     N'INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung) VALUES (3, 6, 10, ''2026-12-01'', 4000000, N''x'');
       IF (SELECT SoDu FROM dbo.fn_SoDuQuy(''2026-12-02'') WHERE MaQuy = 3) <> 6000000
           THROW 50699, N''Số dư két dự phòng sai'', 1;'),
    (N'TR18: thu 5 triệu, chi 14 triệu, rồi hủy phiếu thu (làm âm quỹ) bị chặn', 50602,
     N'INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung) VALUES (3, 9, 10, ''2026-12-01'', 5000000, N''thu'');
       INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung) VALUES (3, 6, 10, ''2026-12-01'', 14000000, N''chi'');
       UPDATE dbo.PhieuThuChi SET TrangThai = ''DAHUY'' WHERE MaQuy = 3 AND MaDMTC = 9;'),
    (N'TR18: sửa số tiền phiếu bị chặn', 50601,
     N'UPDATE dbo.PhieuThuChi SET SoTien = SoTien + 1 WHERE NoiDung = N''Tiền thuê tháng 9/2026'';'),
    (N'TR18: xóa phiếu bị chặn', 50601,
     N'DELETE dbo.PhieuThuChi WHERE NoiDung = N''Tiền thuê tháng 9/2026'';'),
    (N'TR18: hủy phiếu thu thanh lý thì được, quỹ tiền mặt giảm 1,5 triệu', 0,
     N'DECLARE @Truoc DECIMAL(14,0) = (SELECT SoDu FROM dbo.fn_SoDuQuy(''2026-12-01'') WHERE MaQuy = 1);
       UPDATE dbo.PhieuThuChi SET TrangThai = ''DAHUY'' WHERE MaDMTC = 8;
       IF (SELECT SoDu FROM dbo.fn_SoDuQuy(''2026-12-01'') WHERE MaQuy = 1) <> @Truoc - 1500000
           THROW 50699, N''Hủy phiếu thu không trừ số dư'', 1;'),
    (N'TR18: khôi phục phiếu đã hủy bị chặn', 50601,
     N'UPDATE dbo.PhieuThuChi SET TrangThai = ''HOPLE'' WHERE TrangThai = ''DAHUY'';'),
    (N'TR18: lập phiếu ở trạng thái DAHUY bị chặn', 50601,
     N'INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung, TrangThai) VALUES (3, 9, 10, ''2026-12-01'', 1000, N''x'', ''DAHUY'');'),
    (N'TR18: ngày lập trước ngày mở quỹ bị chặn', 50603,
     N'INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung) VALUES (3, 9, 10, ''2026-03-01'', 1000, N''x'');'),
    (N'TR18: lập phiếu vào quỹ đã ngừng dùng bị chặn', 50604,
     N'UPDATE dbo.QuyTien SET TrangThai = 0 WHERE MaQuy = 3;
       INSERT dbo.PhieuThuChi (MaQuy, MaDMTC, MaNV, NgayLap, SoTien, NoiDung) VALUES (3, 9, 10, ''2026-12-01'', 1000, N''x'');'),
    (N'Index: hai tài khoản ngân hàng cùng là quỹ chính bị chặn', 2601,
     N'INSERT dbo.QuyTien (TenQuy, LoaiQuy, SoTaiKhoan, NgayMo, LaQuyChinh) VALUES (N''TK thử'', ''NGANHANG'', ''123'', ''2026-12-01'', 1);'),
    (N'CHECK: quỹ ngân hàng không có số tài khoản bị chặn', 547,
     N'INSERT dbo.QuyTien (TenQuy, LoaiQuy, NgayMo) VALUES (N''TK thử'', ''NGANHANG'', ''2026-12-01'');'),
    (N'V5: bán 1 hóa đơn chuyển khoản thì tiền tự vào tài khoản ngân hàng chính', 0,
     N'DECLARE @Truoc DECIMAL(14,0) = (SELECT SoDu FROM dbo.fn_SoDuQuy(''9999-12-31'') WHERE MaQuy = 2);
       UPDATE dbo.HoaDon SET PhuongThuc = ''CHUYENKHOAN'', MaGiaoDich = ''ZZTEST-QUY'' WHERE MaHD = 1;
       IF (SELECT SoDu FROM dbo.fn_SoDuQuy(''9999-12-31'') WHERE MaQuy = 2) <> @Truoc + (SELECT ThanhTien FROM dbo.HoaDon WHERE MaHD = 1)
           THROW 50699, N''Tiền bán hàng không vào quỹ ngân hàng chính'', 1;');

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

DECLARE @Cuoi DATETIME2(0) = '9999-12-31T23:59:59';
SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (
    SELECT STT, KiemTra, CAST(MongDoi AS NVARCHAR(20)), CAST(ThucTe AS NVARCHAR(20)) FROM @Ca
    UNION ALL
    SELECT 100, N'Số dòng QuyTien / DanhMucThuChi / PhieuThuChi (hợp lệ + hủy)', N'3 / 9 / 12 + 1',
           CONCAT((SELECT COUNT(*) FROM dbo.QuyTien), N' / ', (SELECT COUNT(*) FROM dbo.DanhMucThuChi), N' / ',
                  (SELECT COUNT(*) FROM dbo.PhieuThuChi WHERE TrangThai = 'HOPLE'), N' + ',
                  (SELECT COUNT(*) FROM dbo.PhieuThuChi WHERE TrangThai = 'DAHUY'))
    UNION ALL
    -- mỗi dòng nguồn vào sổ quỹ đúng một lần (không mất, không nhân đôi khi JOIN quỹ chính)
    SELECT 101, N'Số dòng sổ quỹ = số dòng của 4 nguồn',
           CAST((SELECT COUNT(*) FROM dbo.PhieuThuChi WHERE TrangThai = 'HOPLE')
              + (SELECT COUNT(*) FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' AND ThanhTien > 0)
              + (SELECT COUNT(*) FROM dbo.PhieuDoiTra WHERE TongTienHoan > 0)
              + (SELECT COUNT(*) FROM dbo.ThanhToanNCC WHERE TrangThai = 'HOPLE') AS NVARCHAR(20)),
           CAST((SELECT COUNT(*) FROM dbo.vw_SoQuy) AS NVARCHAR(20))
    UNION ALL
    SELECT 102, N'Tổng thu bán hàng trong sổ quỹ = tổng ThanhTien hóa đơn hoàn thành',
           FORMAT((SELECT SUM(ThanhTien) FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH'), 'N0'),
           FORMAT((SELECT SUM(Thu) FROM dbo.vw_SoQuy WHERE Nguon = 'BANHANG'), 'N0')
    UNION ALL
    SELECT 103, N'Tổng số dư các quỹ = đầu kỳ + thu - chi (tính thẳng từ nguồn)',
           FORMAT((SELECT SUM(SoDuDauKy) FROM dbo.QuyTien)
                + (SELECT ISNULL(SUM(ThanhTien), 0) FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH')
                - (SELECT ISNULL(SUM(TongTienHoan), 0) FROM dbo.PhieuDoiTra)
                - (SELECT ISNULL(SUM(SoTien), 0) FROM dbo.ThanhToanNCC WHERE TrangThai = 'HOPLE')
                + (SELECT ISNULL(SUM(IIF(dm.Loai = 'THU', p.SoTien, -p.SoTien)), 0)
                   FROM dbo.PhieuThuChi AS p JOIN dbo.DanhMucThuChi AS dm ON dm.MaDMTC = p.MaDMTC
                   WHERE p.TrangThai = 'HOPLE'), 'N0'),
           FORMAT((SELECT SUM(SoDu) FROM dbo.fn_SoDuQuy(@Cuoi)), 'N0')
    UNION ALL
    SELECT 104, N'Chuyển quỹ không làm đổi tổng tiền của shop (chi quỹ 1 = thu quỹ 2)', N'0',
           CAST((SELECT SUM(IIF(dm.Loai = 'THU', p.SoTien, -p.SoTien))
                 FROM dbo.PhieuThuChi AS p JOIN dbo.DanhMucThuChi AS dm ON dm.MaDMTC = p.MaDMTC
                 WHERE p.MaDMTC IN (5, 7) AND p.TrangThai = 'HOPLE') AS NVARCHAR(20))
    UNION ALL
    SELECT 105, N'Không quỹ nào âm lúc 01/12/2026 và cuối sổ', N'3 / 3',
           CONCAT((SELECT COUNT(*) FROM dbo.fn_SoDuQuy('2026-12-01') WHERE SoDu >= 0), N' / ',
                  (SELECT COUNT(*) FROM dbo.fn_SoDuQuy(@Cuoi) WHERE SoDu >= 0))
) AS v (STT, [Kiểm tra], [Mong đợi], [Thực tế])
ORDER BY STT;

-- Tham khảo (không chấm Đạt/SAI): số dư các quỹ và chi phí theo tháng, danh mục
SELECT * FROM dbo.fn_SoDuQuy('2026-12-01T00:00:00') ORDER BY MaQuy;

SELECT FORMAT(p.NgayLap, 'yyyy-MM') AS Thang, dm.TenDMTC, SUM(p.SoTien) AS SoTien
FROM dbo.PhieuThuChi AS p JOIN dbo.DanhMucThuChi AS dm ON dm.MaDMTC = p.MaDMTC
WHERE p.TrangThai = 'HOPLE' AND dm.Loai = 'CHI' AND dm.MaDMTC <> 5   -- chuyển quỹ không phải chi phí
GROUP BY FORMAT(p.NgayLap, 'yyyy-MM'), dm.TenDMTC
ORDER BY Thang, dm.TenDMTC;
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu điều kiện chạy không đạt
GO
