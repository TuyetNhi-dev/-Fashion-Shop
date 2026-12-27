/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 08: index và so sánh execution plan (mục 6)
   Chạy SAU CÙNG (sau 07_TranhChap/9_DonDep.sql). Chạy lại được: phần sinh dữ liệu
   chỉ chạy một lần, phần đo luôn xóa index rồi đo lại từ đầu.
   Muốn quay về dữ liệu mẫu: chạy lại từ file 01 đến file 05.

   1. SINH DỮ LIỆU THỬ TẢI (một transaction, khoảng 1 phút)
      - 2.000 khách "Khách thử tải i" (SĐT 070xxxxxxx)
      - 200.000 hóa đơn từ 02/05 đến 24/11/2026, 8:00 - 22:00; 30% khách lẻ,
        10% online; thu ngân MaNV 4, 5, 6. MaHD tăng theo NgayLap (từ 24).
      - mỗi hóa đơn một giỏ (DADATHANG, MaGH từ 29) với 2 dòng hàng là 2 sản phẩm
        khác nhau, DonGia = GiaBan hiện tại: 200.000 giỏ, 400.000 dòng CT_GioHang
      - mỗi hóa đơn trả TIENMAT (PhuongThuc mặc định, không có mã giao dịch)
      - 1 phiếu nhập bù đúng bằng số hàng đã bán ra trong dữ liệu thử, để tồn kho
        vẫn khớp công thức nhập - bán + trả về - đổi ra (tồn hiện tại không đổi)
      Giá trị "ngẫu nhiên" tính bằng công thức theo số thứ tự (không dùng NEWID),
      nên lần chạy nào cũng sinh đúng cùng một bộ dữ liệu.
      Ghi thẳng vào bảng, trong lúc nạp tắt 3 trigger rồi bật lại:
        TR1 trg_HoaDon_ChotGio      không trừ tồn (tồn đã được bù sẵn)
        TR2 trg_CTPhieuNhap_TonKho  không cộng tồn cho phiếu nhập bù
        TR10 trg_GioHang_TrangThai  giỏ được ghi thẳng ở DADATHANG trước khi có hóa đơn
      TongTienHang, ThanhTien, điểm, tổng chi tiêu tự tính đúng quy tắc.
      Bỏ giảm giá khuyến mãi và giảm giá hạng cho dữ liệu thử.

   2. ĐO 3 TRUY VẤN TRƯỚC VÀ SAU KHI TẠO INDEX
      Q1 lịch sử mua của 1 khách, mới nhất trước (GioHang.MaKH -> HoaDon)
      Q2 doanh thu từng ngày trong tháng 10/2026
      Q3 các dòng hàng đã bán của sản phẩm 19
      Mỗi truy vấn chạy 2 lần (lần 1 nạp cache), đo lần 2. Logical reads, thời gian
      và plan đọc từ plan cache (sys.dm_exec_query_stats, sys.dm_exec_query_plan),
      nên in được bảng so sánh tự động. Tab Messages vẫn có STATISTICS IO, TIME.
      Muốn xem plan dạng đồ họa: bật Include Actual Execution Plan (Ctrl+M) rồi chạy
      phần 2, hoặc chép từng truy vấn ra chạy riêng.
      Các truy vấn gán kết quả vào biến để không in hàng nghìn dòng; plan vẫn giống
      truy vấn SELECT thường (cùng cách đọc bảng, cùng toán tử Sort).

   3. INDEX ĐANG DÙNG / KHÔNG DÙNG (sys.dm_db_index_usage_stats)
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ARITHABORT ON;       -- bắt buộc khi tạo index có cột tính toán (HoaDon.ThanhTien)
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   1. SINH DỮ LIỆU THỬ TẢI
   ===================================================================== */
DECLARE @DanhDau NVARCHAR(200) = N'Phiếu nhập bù cho dữ liệu thử tải (file 08)',
        @SoHD INT = 200000, @SoKhach INT = 2000,
        @Dau DATE = '2026-05-02', @SoNgay INT = DATEDIFF(DAY, '2026-05-02', '2026-11-24') + 1,
        @HDGoc INT, @GHGoc INT, @PN INT, @Loi NVARCHAR(2048);

IF EXISTS (SELECT 1 FROM dbo.PhieuNhap WHERE GhiChu = @DanhDau)
BEGIN
    RAISERROR(N'Đã có dữ liệu thử tải, bỏ qua phần sinh dữ liệu.', 0, 1) WITH NOWAIT;
    RETURN;
END
IF (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1) < 10
   OR (SELECT COUNT(*) FROM dbo.SanPham WHERE MaSP BETWEEN 1 AND 42) <> 42
BEGIN
    RAISERROR(N'Chưa có trigger hoặc dữ liệu mẫu: chạy từ file 01 đến 05 trước.', 16, 1);
    SET NOEXEC ON;
    RETURN;
END
IF EXISTS (SELECT 1 FROM dbo.HoaDon WHERE MaHD > 23) OR EXISTS (SELECT 1 FROM dbo.GioHang WHERE MaGH > 28)
BEGIN
    RAISERROR(N'Còn hóa đơn/giỏ của kịch bản tranh chấp: chạy 07_TranhChap/9_DonDep.sql trước.', 16, 1);
    SET NOEXEC ON;
    RETURN;
END

RAISERROR(N'Đang sinh dữ liệu thử tải...', 0, 1) WITH NOWAIT;

-- Bảng số 1..200.000
DROP TABLE IF EXISTS #So, #Khach, #HD, #CT;
SELECT TOP (@SoHD) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS INT) AS i
INTO #So
FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b;

BEGIN TRY
    BEGIN TRANSACTION;

    /* ---- 2.000 khách (TR4 xếp hạng Thường) ---- */
    INSERT dbo.KhachHang (HoTen, SoDienThoai, NgayDangKy)
    SELECT CONCAT(N'Khách thử tải ', i), CONCAT('070', RIGHT(CONCAT('0000000', i), 7)), '2026-05-01'
    FROM #So WHERE i <= @SoKhach;

    SELECT ROW_NUMBER() OVER (ORDER BY MaKH) - 1 AS k, MaKH
    INTO #Khach
    FROM dbo.KhachHang
    WHERE SoDienThoai LIKE '070%' AND HoTen LIKE N'Khách thử tải %';

    /* ---- Đầu hóa đơn: MaHD và MaGH đánh theo thứ tự NgayLap ---- */
    SELECT @HDGoc = ISNULL(MAX(MaHD), 0) FROM dbo.HoaDon;
    SELECT @GHGoc = ISNULL(MAX(MaGH), 0) FROM dbo.GioHang;

    SELECT d.i, d.NgayLap, d.MaKH, d.KenhBan, d.MaNV,
           @HDGoc + CAST(ROW_NUMBER() OVER (ORDER BY d.NgayLap, d.i) AS INT) AS MaHD,
           @GHGoc + CAST(ROW_NUMBER() OVER (ORDER BY d.NgayLap, d.i) AS INT) AS MaGH
    INTO #HD
    FROM (SELECT s.i,
                 DATEADD(SECOND, 28800 + CAST((CAST(s.i AS BIGINT) * 104729) % 50400 AS INT),
                         CAST(DATEADD(DAY, (s.i * 7919) % @SoNgay, @Dau) AS DATETIME2(0))) AS NgayLap,
                 IIF(s.i % 10 < 3, NULL, k.MaKH)          AS MaKH,      -- 30% khách lẻ
                 IIF(s.i % 10 = 9, 'ONLINE', 'TAIQUAY')    AS KenhBan,   -- 10% online (luôn có khách)
                 IIF(s.i % 10 = 9, NULL, 4 + s.i % 3)      AS MaNV
          FROM #So AS s
          JOIN #Khach AS k ON k.k = (s.i * 37) % @SoKhach) AS d;

    /* ---- Dòng giỏ: 2 sản phẩm khác nhau mỗi hóa đơn (11 không chia hết cho 42) ---- */
    SELECT h.MaGH, h.NgayLap, c.MaSP, c.SoLuong, sp.GiaBan AS DonGia
    INTO #CT
    FROM #HD AS h
    CROSS APPLY (VALUES (1 + (h.i * 31) % 42,      1 + h.i % 3),
                        (1 + (h.i * 31 + 11) % 42, 1 + (h.i / 3) % 2)) AS c (MaSP, SoLuong)
    JOIN dbo.SanPham AS sp ON sp.MaSP = c.MaSP;

    DISABLE TRIGGER dbo.trg_GioHang_TrangThai  ON dbo.GioHang;       -- giỏ ghi thẳng ở DADATHANG
    DISABLE TRIGGER dbo.trg_HoaDon_ChotGio     ON dbo.HoaDon;        -- tồn đã được bù bằng phiếu nhập
    DISABLE TRIGGER dbo.trg_CTPhieuNhap_TonKho ON dbo.CT_PhieuNhap;  -- không cộng tồn: bù đúng phần đã bán

    RAISERROR(N'  - ghi GioHang, CT_GioHang', 0, 1) WITH NOWAIT;
    SET IDENTITY_INSERT dbo.GioHang ON;
    INSERT dbo.GioHang (MaGH, MaKH, NgayTao, NgayCapNhat, TrangThai)
    SELECT MaGH, MaKH, NgayLap, NgayLap, 'DADATHANG' FROM #HD ORDER BY MaGH;
    SET IDENTITY_INSERT dbo.GioHang OFF;

    -- Chưa có hóa đơn nên TR9 (khóa giỏ đã thành hóa đơn) cho ghi
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, DonGia, NgayThem)
    SELECT MaGH, MaSP, SoLuong, DonGia, NgayLap FROM #CT ORDER BY MaGH, MaSP;

    RAISERROR(N'  - ghi HoaDon', 0, 1) WITH NOWAIT;
    SET IDENTITY_INSERT dbo.HoaDon ON;
    INSERT dbo.HoaDon (MaHD, NgayLap, MaGH, MaNV, KenhBan, MaKM, TongTienHang, GiamGiaKM, GiamGiaTV,
                       DiemSuDung, DiemTichDuoc, TrangThai)
    SELECT h.MaHD, h.NgayLap, h.MaGH, h.MaNV, h.KenhBan, NULL, t.Tong, 0, 0,
           0, IIF(h.MaKH IS NULL, 0, CAST(FLOOR(t.Tong / 10000) AS INT)), 'HOANTHANH'   -- QT10
    FROM #HD AS h
    JOIN (SELECT MaGH, SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGia) AS Tong FROM #CT GROUP BY MaGH) AS t
      ON t.MaGH = h.MaGH
    ORDER BY h.MaHD;
    SET IDENTITY_INSERT dbo.HoaDon OFF;

    /* ---- Điểm và tổng chi tiêu của khách thử tải (TR4 xét lại hạng) ---- */
    UPDATE kh
    SET TongChiTieu = kh.TongChiTieu + c.ChiTieu,
        DiemTichLuy = kh.DiemTichLuy + c.Diem
    FROM dbo.KhachHang AS kh
    JOIN (SELECT gh.MaKH, SUM(hd.ThanhTien) AS ChiTieu, SUM(hd.DiemTichDuoc) AS Diem
          FROM dbo.HoaDon AS hd
          JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
          WHERE hd.MaHD > @HDGoc AND gh.MaKH IS NOT NULL
          GROUP BY gh.MaKH) AS c ON c.MaKH = kh.MaKH;

    /* ---- Phiếu nhập bù: giá nhập lấy giá thấp nhất từng nhập (luôn < giá bán) ---- */
    INSERT dbo.PhieuNhap (MaNCC, MaNV, NgayNhap, TongTien, GhiChu)
    VALUES (1, 8, '2026-05-01T07:00:00', 0, @DanhDau);
    SET @PN = SCOPE_IDENTITY();

    INSERT dbo.CT_PhieuNhap (MaPN, MaSP, SoLuong, DonGiaNhap)
    SELECT @PN, c.MaSP, SUM(c.SoLuong),
           ISNULL((SELECT MIN(p.DonGiaNhap) FROM dbo.CT_PhieuNhap AS p WHERE p.MaSP = c.MaSP),
                  (SELECT ROUND(GiaBan / 2, -3) FROM dbo.SanPham WHERE MaSP = c.MaSP))
    FROM #CT AS c
    GROUP BY c.MaSP;

    ENABLE TRIGGER dbo.trg_CTPhieuNhap_TonKho ON dbo.CT_PhieuNhap;
    ENABLE TRIGGER dbo.trg_HoaDon_ChotGio     ON dbo.HoaDon;
    ENABLE TRIGGER dbo.trg_GioHang_TrangThai  ON dbo.GioHang;

    UPDATE dbo.PhieuNhap
    SET TongTien = (SELECT SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaNhap) FROM dbo.CT_PhieuNhap WHERE MaPN = @PN)
    WHERE MaPN = @PN;

    COMMIT TRANSACTION;

    -- Thống kê mới cho bảng vừa nạp lớn, để plan ở phần 2 ổn định
    UPDATE STATISTICS dbo.HoaDon WITH FULLSCAN;
    UPDATE STATISTICS dbo.GioHang WITH FULLSCAN;
    UPDATE STATISTICS dbo.CT_GioHang WITH FULLSCAN;
    RAISERROR(N'Đã sinh xong dữ liệu thử tải.', 0, 1) WITH NOWAIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;   -- trả cả DISABLE TRIGGER về như cũ
    SET IDENTITY_INSERT dbo.GioHang OFF;
    SET IDENTITY_INSERT dbo.HoaDon OFF;
    SET @Loi = CONCAT(N'Sinh dữ liệu thử tải lỗi ', ERROR_NUMBER(), N' (dòng ', ERROR_LINE(), N'): ', ERROR_MESSAGE(),
                      N' Đã ROLLBACK.');
    RAISERROR(N'%s', 16, 1, @Loi);
    SET NOEXEC ON;
END CATCH;
GO

/* ---------- Tự kiểm tra dữ liệu thử tải ---------- */
DECLARE @PN INT = (SELECT MAX(MaPN) FROM dbo.PhieuNhap WHERE GhiChu = N'Phiếu nhập bù cho dữ liệu thử tải (file 08)');

SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (VALUES
    (N'Số hóa đơn (23 mẫu + 200.000)',                 CAST(200023 AS BIGINT), (SELECT COUNT_BIG(*) FROM dbo.HoaDon)),
    (N'Số giỏ (28 mẫu + 200.000)',                     200028, (SELECT COUNT_BIG(*) FROM dbo.GioHang)),
    (N'Số dòng CT_GioHang (53 mẫu + 400.000)',         400053, (SELECT COUNT_BIG(*) FROM dbo.CT_GioHang)),
    (N'Số khách thử tải',                              2000,   (SELECT COUNT_BIG(*) FROM dbo.KhachHang WHERE HoTen LIKE N'Khách thử tải %')),
    (N'Hóa đơn có TongTienHang khác SUM dòng giỏ',     0,
        (SELECT COUNT_BIG(*) FROM dbo.HoaDon AS hd
         WHERE hd.TongTienHang <> (SELECT SUM(ct.ThanhTien) FROM dbo.CT_GioHang AS ct WHERE ct.MaGH = hd.MaGH))),
    (N'Giỏ có hóa đơn mà không ở DADATHANG',           0,
        (SELECT COUNT_BIG(*) FROM dbo.HoaDon AS hd JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
         WHERE gh.TrangThai <> 'DADATHANG')),
    (N'Khách thử tải có TongChiTieu khác lịch sử',     0,
        (SELECT COUNT_BIG(*) FROM dbo.KhachHang AS kh
         WHERE kh.HoTen LIKE N'Khách thử tải %'
           AND kh.TongChiTieu <> ISNULL((SELECT SUM(hd.ThanhTien) FROM dbo.HoaDon AS hd
                                         JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
                                         WHERE gh.MaKH = kh.MaKH AND hd.TrangThai = 'HOANTHANH'), 0))),
    (N'Phiếu nhập bù: TongTien = SUM chi tiết',        0,
        (SELECT COUNT_BIG(*) FROM dbo.PhieuNhap AS pn
         WHERE pn.MaPN = @PN
           AND pn.TongTien <> (SELECT SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaNhap) FROM dbo.CT_PhieuNhap WHERE MaPN = @PN))),
    (N'Số sản phẩm lệch tồn (nhập - bán + trả về - đổi ra)', 0,
        (SELECT COUNT_BIG(*) FROM dbo.SanPham AS sp
         WHERE sp.SoLuongTon <>
                 ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaSP = sp.MaSP), 0)
               - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_GioHang AS ct
                         JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
                         WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaSP = sp.MaSP), 0)
               + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSP = sp.MaSP), 0)
               - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSPDoi = sp.MaSP), 0))),
    (N'Trigger TR1, TR2, TR10 đã bật lại',             0,
        (SELECT COUNT_BIG(*) FROM sys.triggers
         WHERE name IN (N'trg_HoaDon_ChotGio', N'trg_CTPhieuNhap_TonKho', N'trg_GioHang_TrangThai') AND is_disabled = 1))
) AS v ([Kiểm tra], [Mong đợi], [Thực tế]);
GO

/* =====================================================================
   2. ĐO TRƯỚC VÀ SAU KHI TẠO INDEX
   ===================================================================== */
DECLARE @MaKH INT, @MaSP INT = 19,
        @Tu  DATETIME2(0) = '2026-10-01',   -- tham số đúng kiểu cột NgayLap (DATETIME2(0)):
        @Den DATETIME2(0) = '2026-11-01',   -- seek thẳng theo khoảng, không phải đổi kiểu
        @Lan VARCHAR(6) = FORMAT(SYSDATETIME(), 'HHmmss'),
        @ThamSo NVARCHAR(200) = N'@MaKH INT, @Tu DATETIME2(0), @Den DATETIME2(0), @MaSP INT',
        @Pha INT = 1, @GiaiDoan VARCHAR(5), @Ma VARCHAR(2), @Sql NVARCHAR(MAX), @Tag NVARCHAR(60),
        @Reads BIGINT, @Us BIGINT, @PH VARBINARY(64), @KeHoach NVARCHAR(MAX), @Msg NVARCHAR(400);

-- Khách thử tải đầu tiên CÓ hóa đơn (100 hóa đơn). Khách đầu tiên (k = 0) chỉ được gán các
-- hóa đơn có i chia hết cho 2000, mà các hóa đơn đó đều là khách lẻ, nên không có hóa đơn nào.
SELECT @MaKH = MIN(kh.MaKH) FROM dbo.KhachHang AS kh
WHERE kh.HoTen LIKE N'Khách thử tải %' AND EXISTS (SELECT 1 FROM dbo.GioHang AS gh WHERE gh.MaKH = kh.MaKH);

DECLARE @Q TABLE (Ma VARCHAR(2) PRIMARY KEY, MoTa NVARCHAR(200), Than NVARCHAR(MAX));
INSERT @Q (Ma, MoTa, Than) VALUES
(N'Q1', N'Lịch sử mua của 1 khách, mới nhất trước',
 N'DECLARE @a INT, @b DATETIME2(0), @c DECIMAL(14,0), @d VARCHAR(10);
SELECT @a = hd.MaHD, @b = hd.NgayLap, @c = hd.ThanhTien, @d = hd.TrangThai
FROM dbo.GioHang AS gh
JOIN dbo.HoaDon AS hd ON hd.MaGH = gh.MaGH
WHERE gh.MaKH = @MaKH
ORDER BY hd.NgayLap DESC;'),
(N'Q2', N'Doanh thu từng ngày trong tháng 10/2026',
 N'DECLARE @a DATE, @b INT, @c DECIMAL(14,0);
SELECT @a = CAST(NgayLap AS DATE), @b = COUNT(*), @c = SUM(ThanhTien)
FROM dbo.HoaDon
WHERE TrangThai = ''HOANTHANH'' AND NgayLap >= @Tu AND NgayLap < @Den
GROUP BY CAST(NgayLap AS DATE);'),
(N'Q3', N'Các dòng hàng đã bán của sản phẩm 19',
 N'DECLARE @a INT, @b INT, @c DECIMAL(12,0);
SELECT @a = MaGH, @b = SoLuong, @c = DonGia
FROM dbo.CT_GioHang
WHERE MaSP = @MaSP;');

DECLARE @DoDac TABLE (Ma VARCHAR(2), GiaiDoan VARCHAR(5), Reads BIGINT, ThoiGianMs DECIMAL(10,1), KeHoach NVARCHAR(MAX));

WHILE @Pha <= 2
BEGIN
    IF @Pha = 1
    BEGIN
        SET @GiaiDoan = 'TRUOC';
        -- Xóa index (nếu lần trước đã tạo) để đo lại từ đầu
        DROP INDEX IF EXISTS IX_GioHang_MaKH               ON dbo.GioHang;
        DROP INDEX IF EXISTS IX_HoaDon_MaGH_Phu            ON dbo.HoaDon;
        DROP INDEX IF EXISTS IX_HoaDon_NgayLap             ON dbo.HoaDon;
        DROP INDEX IF EXISTS IX_CTGioHang_MaSP             ON dbo.CT_GioHang;
        DROP INDEX IF EXISTS IX_SanPham_MaDM               ON dbo.SanPham;
        DROP INDEX IF EXISTS IX_CTPhieuNhap_MaSP           ON dbo.CT_PhieuNhap;
        DROP INDEX IF EXISTS IX_PhieuDoiTra_MaGH           ON dbo.PhieuDoiTra;
        DROP INDEX IF EXISTS IX_LichSuGia_MaSP_NgayThayDoi ON dbo.LichSuGia;
    END
    ELSE
    BEGIN
        SET @GiaiDoan = 'SAU';
        RAISERROR(N'==== Tạo index ====', 0, 1) WITH NOWAIT;

        -- Q1: khách nằm ở GioHang, ngày lập nằm ở HoaDon. Seek giỏ theo khách, rồi seek
        -- hóa đơn theo MaGH; INCLUDE để khỏi Key Lookup. Lọc và sắp xếp ở hai bảng khác
        -- nhau nên vẫn còn Sort (vài chục dòng): cái giá của việc bỏ HoaDon.MaKH.
        CREATE INDEX IX_GioHang_MaKH    ON dbo.GioHang (MaKH);
        CREATE INDEX IX_HoaDon_MaGH_Phu ON dbo.HoaDon (MaGH) INCLUDE (NgayLap, ThanhTien, TrangThai);
        -- Q2 và báo cáo theo ngày (F3, V3, sp_BaoCaoDoanhThu); khóa khoảng hẹp ở mục 5.3
        CREATE INDEX IX_HoaDon_NgayLap  ON dbo.HoaDon (NgayLap) INCLUDE (TrangThai, ThanhTien, MaNV);
        -- Q3: MaSP là cột thứ 2 của PK_CT_GioHang nên không seek được trên PK
        CREATE INDEX IX_CTGioHang_MaSP  ON dbo.CT_GioHang (MaSP) INCLUDE (SoLuong, DonGia);

        -- Khóa ngoại hay JOIN (SQL Server không tự tạo index cho khóa ngoại)
        CREATE INDEX IX_SanPham_MaDM               ON dbo.SanPham (MaDM);
        CREATE INDEX IX_CTPhieuNhap_MaSP           ON dbo.CT_PhieuNhap (MaSP);
        CREATE INDEX IX_PhieuDoiTra_MaGH           ON dbo.PhieuDoiTra (MaGH);
        CREATE INDEX IX_LichSuGia_MaSP_NgayThayDoi ON dbo.LichSuGia (MaSP, NgayThayDoi DESC);
    END

    SET @Ma = (SELECT MIN(Ma) FROM @Q);
    WHILE @Ma IS NOT NULL
    BEGIN
        -- Nhãn riêng cho từng lần đo để tìm đúng dòng trong plan cache
        SET @Tag = CONCAT(N'/*', @Ma, N'_', @GiaiDoan, N'_', @Lan, N'*/');
        SET @Sql = CONCAT(@Tag, NCHAR(10), (SELECT Than FROM @Q WHERE Ma = @Ma));

        SET @Msg = CONCAT(N'==== ', @Ma, N' ', @GiaiDoan, N' (lần 2 là lần đo) ====');
        RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

        SET STATISTICS IO, TIME ON;
        EXEC sys.sp_executesql @Sql, @ThamSo, @MaKH = @MaKH, @Tu = @Tu, @Den = @Den, @MaSP = @MaSP;
        EXEC sys.sp_executesql @Sql, @ThamSo, @MaKH = @MaKH, @Tu = @Tu, @Den = @Den, @MaSP = @MaSP;
        SET STATISTICS IO, TIME OFF;

        SELECT TOP (1) @Reads = qs.last_logical_reads, @Us = qs.last_elapsed_time, @PH = qs.plan_handle
        FROM sys.dm_exec_query_stats AS qs
        CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
        WHERE st.text LIKE N'%' + @Tag + N'%'
          AND st.text NOT LIKE N'%dm_exec_query_stats%'
        ORDER BY qs.last_logical_reads DESC;

        -- Các toán tử của plan từ trên xuống (NodeId), bỏ Compute Scalar cho gọn
        SET @KeHoach = NULL;
        WITH XMLNAMESPACES (DEFAULT N'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
        SELECT @KeHoach = STRING_AGG(CAST(CONCAT(r.value(N'@PhysicalOp', N'NVARCHAR(60)'),
                                                 ISNULL(N' ' + r.value(N'(IndexScan/Object/@Index)[1]', N'NVARCHAR(128)'), N''))
                                          AS NVARCHAR(MAX)), N' ← ')
                          WITHIN GROUP (ORDER BY r.value(N'@NodeId', N'INT'))
        FROM sys.dm_exec_query_plan(@PH) AS qp
        CROSS APPLY qp.query_plan.nodes(N'//RelOp') AS n (r)
        WHERE r.value(N'@PhysicalOp', N'NVARCHAR(60)') <> N'Compute Scalar';

        INSERT @DoDac (Ma, GiaiDoan, Reads, ThoiGianMs, KeHoach)
        VALUES (@Ma, @GiaiDoan, @Reads, @Us / 1000.0, @KeHoach);

        SET @Ma = (SELECT MIN(Ma) FROM @Q WHERE Ma > @Ma);
    END

    IF @Pha = 1
        -- SQL Server tự ghi nhận index còn thiếu khi biên dịch các truy vấn trên
        SELECT OBJECT_NAME(mid.object_id)                    AS [Bảng],
               mid.equality_columns                          AS [Cột so sánh bằng],
               mid.inequality_columns                        AS [Cột so sánh khoảng],
               mid.included_columns                          AS [Cột nên INCLUDE],
               CAST(migs.avg_user_impact AS DECIMAL(5,1))    AS [% chi phí giảm ước tính]
        FROM sys.dm_db_missing_index_details     AS mid
        JOIN sys.dm_db_missing_index_groups      AS mig  ON mig.index_handle = mid.index_handle
        JOIN sys.dm_db_missing_index_group_stats AS migs ON migs.group_handle = mig.index_group_handle
        WHERE mid.database_id = DB_ID()
          AND OBJECT_NAME(mid.object_id) IN (N'HoaDon', N'GioHang', N'CT_GioHang')
        ORDER BY migs.avg_user_impact DESC;

    SET @Pha += 1;
END

/* ---------- Bảng so sánh (mục 6, "Kết quả đo") ---------- */
SELECT q.Ma                                        AS [Truy vấn],
       q.MoTa                                      AS [Nội dung],
       t.KeHoach                                   AS [Plan TRƯỚC],
       t.Reads                                     AS [Logical reads TRƯỚC],
       s.KeHoach                                   AS [Plan SAU],
       s.Reads                                     AS [Logical reads SAU],
       CONCAT(t.ThoiGianMs, N' ms → ', s.ThoiGianMs, N' ms') AS [Thời gian]
FROM @Q AS q
JOIN @DoDac AS t ON t.Ma = q.Ma AND t.GiaiDoan = 'TRUOC'
JOIN @DoDac AS s ON s.Ma = q.Ma AND s.GiaiDoan = 'SAU'
ORDER BY q.Ma;

/* ---------- Tự kiểm tra ---------- */
DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(200), ThucTe NVARCHAR(MAX), Dat BIT);
INSERT @KL (KiemTra, MongDoi, ThucTe, Dat)
SELECT N'Q1 trước: phải quét cả bảng GioHang để tìm giỏ của khách', N'Clustered Index Scan PK_GioHang', KeHoach,
       IIF(KeHoach LIKE N'%Clustered Index Scan%PK_GioHang%', 1, 0)
FROM @DoDac WHERE Ma = 'Q1' AND GiaiDoan = 'TRUOC'
UNION ALL
SELECT N'Q1 sau: seek giỏ theo khách, seek hóa đơn theo giỏ', N'Index Seek IX_GioHang_MaKH + Index Seek IX_HoaDon_MaGH_Phu', KeHoach,
       IIF(KeHoach LIKE N'%Index Seek%IX_GioHang_MaKH%' AND KeHoach LIKE N'%Index Seek%IX_HoaDon_MaGH_Phu%', 1, 0)
FROM @DoDac WHERE Ma = 'Q1' AND GiaiDoan = 'SAU'
UNION ALL
SELECT N'Q2 trước: quét cả bảng', N'Clustered Index Scan PK_HoaDon', KeHoach,
       IIF(KeHoach LIKE N'%Clustered Index Scan%PK_HoaDon%', 1, 0)
FROM @DoDac WHERE Ma = 'Q2' AND GiaiDoan = 'TRUOC'
UNION ALL
SELECT N'Q2 sau: seek theo khoảng NgayLap', N'Index Seek IX_HoaDon_NgayLap', KeHoach,
       IIF(KeHoach LIKE N'%Index Seek%IX_HoaDon_NgayLap%', 1, 0)
FROM @DoDac WHERE Ma = 'Q2' AND GiaiDoan = 'SAU'
UNION ALL
SELECT N'Q3 trước: MaSP là cột thứ 2 của khóa nên phải quét', N'Clustered Index Scan PK_CT_GioHang', KeHoach,
       IIF(KeHoach LIKE N'%Clustered Index Scan%PK_CT_GioHang%', 1, 0)
FROM @DoDac WHERE Ma = 'Q3' AND GiaiDoan = 'TRUOC'
UNION ALL
SELECT N'Q3 sau: seek', N'Index Seek IX_CTGioHang_MaSP', KeHoach,
       IIF(KeHoach LIKE N'%Index Seek%IX_CTGioHang_MaSP%', 1, 0)
FROM @DoDac WHERE Ma = 'Q3' AND GiaiDoan = 'SAU'
UNION ALL
-- Q1 nối hai bảng: mỗi hóa đơn của khách là một lần seek vào HoaDon (khoảng 3 trang), nên
-- 100 hóa đơn tốn khoảng 300 trang dù đã có index; mốc của Q1 là 5 lần, Q2 và Q3 là 10 lần.
SELECT CONCAT(t.Ma, N': logical reads giảm ít nhất ', IIF(t.Ma = 'Q1', 5, 10), N' lần'),
       CONCAT(N'SAU × ', IIF(t.Ma = 'Q1', 5, 10), N' <= TRƯỚC'),
       CONCAT(t.Reads, N' → ', s.Reads), IIF(s.Reads * IIF(t.Ma = 'Q1', 5, 10) <= t.Reads, 1, 0)
FROM @DoDac AS t JOIN @DoDac AS s ON s.Ma = t.Ma AND s.GiaiDoan = 'SAU'
WHERE t.GiaiDoan = 'TRUOC'
UNION ALL
SELECT N'Không Key Lookup sau khi có index (INCLUDE đủ cột)', N'0 truy vấn có Key Lookup',
       CAST(COUNT(*) AS NVARCHAR(20)), IIF(COUNT(*) = 0, 1, 0)
FROM @DoDac WHERE GiaiDoan = 'SAU' AND KeHoach LIKE N'%Key Lookup%';

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;

/* ---------- Đánh đổi: dung lượng của từng index ---------- */
SELECT OBJECT_NAME(ps.object_id)                       AS [Bảng],
       i.name                                          AS [Index],
       i.type_desc                                     AS [Loại],
       SUM(ps.row_count)                               AS [Số dòng],
       SUM(ps.used_page_count)                         AS [Số trang 8 KB],
       CAST(SUM(ps.used_page_count) * 8 / 1024.0 AS DECIMAL(10,1)) AS [MB]
FROM sys.dm_db_partition_stats AS ps
JOIN sys.indexes AS i ON i.object_id = ps.object_id AND i.index_id = ps.index_id
WHERE OBJECT_NAME(ps.object_id) IN (N'HoaDon', N'GioHang', N'CT_GioHang')
GROUP BY ps.object_id, i.name, i.type_desc, i.index_id
ORDER BY [Bảng], i.index_id;
GO

/* =====================================================================
   3. THEO DÕI INDEX ĐANG DÙNG / KHÔNG DÙNG
   Số liệu tính từ lần khởi động SQL Server gần nhất. Index có user_updates
   lớn mà user_seeks + user_scans + user_lookups = 0 là ứng viên để xóa:
   chỉ làm chậm INSERT/UPDATE và tốn dung lượng.
   ===================================================================== */
SELECT OBJECT_NAME(i.object_id)          AS [Bảng],
       i.name                            AS [Index],
       ISNULL(us.user_seeks, 0)          AS [Seek],
       ISNULL(us.user_scans, 0)          AS [Scan],
       ISNULL(us.user_lookups, 0)        AS [Lookup],
       ISNULL(us.user_updates, 0)        AS [Lần phải cập nhật],
       IIF(ISNULL(us.user_seeks, 0) + ISNULL(us.user_scans, 0) + ISNULL(us.user_lookups, 0) = 0,
           N'Chưa được đọc lần nào', N'')  AS [Ghi chú]
FROM sys.indexes AS i
LEFT JOIN sys.dm_db_index_usage_stats AS us
       ON us.database_id = DB_ID() AND us.object_id = i.object_id AND us.index_id = i.index_id
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
  AND i.name LIKE N'IX[_]%'
ORDER BY [Bảng], [Index];
GO

SET NOEXEC OFF;   -- phòng phần 1 lỗi đã bật NOEXEC
GO
