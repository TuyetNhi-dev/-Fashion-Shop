/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 22: nhúng AI vào CSDL - dự báo số lượng bán và gợi ý sản phẩm mua cùng
   Chạy sau file 18 (cần vw_Web_BanChay và role r_WebApp, r_ThuKho của file 09).
   Chạy lại được nhiều lần (bảng chỉ tạo khi chưa có, mỗi lần chạy thêm một lần huấn luyện).

   1. DỰ BÁO SỐ LƯỢNG BÁN THÁNG TỚI (F8 fn_AI_DuBaoBanHang, sp_AI_DuBaoNhapHang)
      Mô hình: hồi quy tuyến tính bình phương nhỏ nhất y = a + b·t trên chuỗi số lượng
      bán theo tháng của từng sản phẩm (t = 1..n, tháng chưa bán được thì y = 0).
          b = (n·Σty − Σt·Σy) / (n·Σt² − (Σt)²)      a = (Σy − b·Σt) / n
          Dự báo tháng tới = max(0, a + b·(N + 1))   (N = số tháng của khung dữ liệu)
      Chuỗi của sản phẩm bắt đầu từ tháng đầu tiên nó bán được (sản phẩm mới không bị
      kéo xu hướng bởi các tháng 0 trước khi ra mắt). Chỉ tính hóa đơn HOANTHANH.
      Đề xuất nhập = max(0, ⌈Dự báo × hệ số an toàn⌉ − tồn hiện tại).
      Đánh giá mô hình (backtest): dự báo một tháng đã qua rồi so với số bán thật
      (cột ThucTe), sai số MAPE = trung bình |dự báo − thực tế| / thực tế.

   2. GỢI Ý "THƯỜNG ĐƯỢC MUA CÙNG" (luật kết hợp, market basket analysis)
      Mỗi hóa đơn là một giỏ = tập sản phẩm. Với hai sản phẩm A, B:
          support(A→B)    = số HĐ có cả A và B / tổng số HĐ
          confidence(A→B) = số HĐ có cả A và B / số HĐ có A      (P(B | A))
          lift(A→B)       = confidence(A→B) / P(B)               (> 1: mua A làm tăng khả năng mua B)
      Huấn luyện (sp_AI_HuanLuyenGoiY) tính sẵn mọi luật đủ số HĐ tối thiểu vào bảng
      AI_LuatMuaCung, ghi một dòng AI_LanHuanLuyen cho mỗi lần. Website chỉ đọc luật của
      lần mới nhất (sp_Web_GoiYMuaCung) nên trả lời nhanh, không quét 200.000 hóa đơn.
      Giỏ của khách = giỏ DANGMUA; giỏ trống thì lấy 5 hóa đơn gần nhất; chưa mua gì
      thì gợi ý sản phẩm bán chạy. Chỉ gợi ý sản phẩm đang bán và còn hàng.

   SẢN PHẨM Ở ĐÂY LÀ MẪU: mọi màu/size cùng TenSP và thương hiệu gộp thành một, mã của
   mẫu là MaSP nhỏ nhất của nhóm (bảng ánh xạ "mau": MaSPCT = mã từng dòng, MaSP = mã mẫu;
   giống vw_Web_SanPham.MaSPDaiDien, F4 và vw_Web_BanChay). Dự báo, luật mua cùng và gợi ý
   đều lưu/trả mã mẫu này.

   BẢNG MÃ LỖI 508xx
     50801 số ngày dữ liệu huấn luyện ngoài 7..1095   50802 số HĐ tối thiểu < 1
     50803 chưa có hóa đơn để huấn luyện              50804 số tháng dự báo ngoài 2..36
     50805 hệ số an toàn ngoài 1..3                   50806 số gợi ý ngoài 1..20
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   BẢNG: lần huấn luyện và các luật mua cùng của lần đó
   Luật của mỗi lần chỉ INSERT một lần, không sửa: DoTinCay, DoNang là kết quả của
   mô hình tại thời điểm huấn luyện (không tính lại được từ dữ liệu hiện tại).
   ===================================================================== */
IF OBJECT_ID(N'dbo.AI_LanHuanLuyen', N'U') IS NULL
CREATE TABLE dbo.AI_LanHuanLuyen
(
    MaLan          INT IDENTITY(1,1) NOT NULL,
    NgayHuanLuyen  DATETIME2(0)      NOT NULL CONSTRAINT DF_AI_LanHuanLuyen_Ngay DEFAULT (SYSDATETIME()),
    TuNgay         DATETIME2(0)      NOT NULL,  -- khung hóa đơn dùng để học: (TuNgay, DenNgay]
    DenNgay        DATETIME2(0)      NOT NULL,
    SoHoaDon       INT               NOT NULL,  -- tổng số giỏ (mẫu số của support)
    SoHDToiThieu   INT               NOT NULL,  -- luật phải xuất hiện trong ít nhất chừng này HĐ
    CONSTRAINT PK_AI_LanHuanLuyen PRIMARY KEY (MaLan),
    CONSTRAINT CK_AI_LanHuanLuyen_Khung CHECK (TuNgay < DenNgay),
    CONSTRAINT CK_AI_LanHuanLuyen_So CHECK (SoHoaDon > 0 AND SoHDToiThieu >= 1)
);
GO

IF OBJECT_ID(N'dbo.AI_LuatMuaCung', N'U') IS NULL
CREATE TABLE dbo.AI_LuatMuaCung
(
    MaLan     INT           NOT NULL,
    MaSPA     INT           NOT NULL,  -- vế trái: sản phẩm khách đã chọn
    MaSPB     INT           NOT NULL,  -- vế phải: sản phẩm được gợi ý
    SoHDCung  INT           NOT NULL,  -- số HĐ có cả A và B
    DoTinCay  DECIMAL(9,6)  NOT NULL,  -- confidence(A→B)
    DoNang    DECIMAL(12,4) NOT NULL,  -- lift(A→B)
    CONSTRAINT PK_AI_LuatMuaCung PRIMARY KEY (MaLan, MaSPA, MaSPB),
    CONSTRAINT FK_AI_LuatMuaCung_Lan FOREIGN KEY (MaLan) REFERENCES dbo.AI_LanHuanLuyen (MaLan),
    CONSTRAINT FK_AI_LuatMuaCung_SPA FOREIGN KEY (MaSPA) REFERENCES dbo.SanPham (MaSP),
    CONSTRAINT FK_AI_LuatMuaCung_SPB FOREIGN KEY (MaSPB) REFERENCES dbo.SanPham (MaSP),
    CONSTRAINT CK_AI_LuatMuaCung_KhacNhau CHECK (MaSPA <> MaSPB),
    CONSTRAINT CK_AI_LuatMuaCung_SoHD CHECK (SoHDCung > 0),
    CONSTRAINT CK_AI_LuatMuaCung_ChiSo CHECK (DoTinCay > 0 AND DoTinCay <= 1 AND DoNang > 0)
);
GO

/* =====================================================================
   F8. fn_AI_DuBaoBanHang: dự báo số lượng bán của từng sản phẩm trong tháng chứa
   @ThangDuBao, học từ @SoThang tháng liền trước (2..36; không lùi quá tháng đầu có dữ liệu).
   Một dòng cho mỗi sản phẩm có bán trong khung.
   ===================================================================== */
CREATE OR ALTER FUNCTION dbo.fn_AI_DuBaoBanHang (@ThangDuBao DATE, @SoThang INT)
RETURNS TABLE
AS
RETURN
WITH Moc AS (
    SELECT DATEFROMPARTS(YEAR(@ThangDuBao), MONTH(@ThangDuBao), 1) AS DauThang,
           IIF(@SoThang > 36, 36, IIF(@SoThang < 2, 2, @SoThang))   AS SoThang,
           (SELECT DATEFROMPARTS(YEAR(MIN(NgayLap)), MONTH(MIN(NgayLap)), 1)
            FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH')           AS DauDuLieu
),
Khung AS (
    SELECT m.DauThang, x.TuThang, DATEDIFF(MONTH, x.TuThang, m.DauThang) AS N
    FROM Moc AS m
    CROSS APPLY (SELECT IIF(m.DauDuLieu > DATEADD(MONTH, -m.SoThang, m.DauThang),
                            m.DauDuLieu, DATEADD(MONTH, -m.SoThang, m.DauThang)) AS TuThang) AS x
),
Thang AS (   -- t = 1..N
    SELECT s.t
    FROM Khung AS k
    JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13),(14),(15),(16),(17),(18),
                 (19),(20),(21),(22),(23),(24),(25),(26),(27),(28),(29),(30),(31),(32),(33),(34),(35),(36)) AS s (t)
      ON s.t <= k.N
),
Ban AS (     -- số lượng bán theo sản phẩm, tháng
    SELECT mau.MaSP, DATEDIFF(MONTH, k.TuThang, hd.NgayLap) + 1 AS t, SUM(ct.SoLuong) AS y
    FROM Khung AS k
    JOIN dbo.HoaDon     AS hd ON hd.NgayLap >= k.TuThang AND hd.NgayLap < k.DauThang AND hd.TrangThai = 'HOANTHANH'
    JOIN dbo.CT_GioHang AS ct ON ct.MaGH = hd.MaGH
    JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) AS mau ON mau.MaSPCT = ct.MaSP
    GROUP BY mau.MaSP, DATEDIFF(MONTH, k.TuThang, hd.NgayLap) + 1
),
Chuoi AS (   -- chuỗi đủ tháng (tháng không bán = 0), bắt đầu từ tháng bán đầu tiên của sản phẩm
    SELECT d.MaSP, CAST(th.t AS FLOAT) AS t, CAST(ISNULL(b.y, 0) AS FLOAT) AS y
    FROM (SELECT MaSP, MIN(t) AS t0 FROM Ban GROUP BY MaSP) AS d
    JOIN Thang   AS th ON th.t >= d.t0
    LEFT JOIN Ban AS b ON b.MaSP = d.MaSP AND b.t = th.t
),
TongHop AS (
    SELECT c.MaSP, CAST(COUNT(*) AS FLOAT) AS n, SUM(c.t) AS St, SUM(c.y) AS Sy,
           SUM(c.t * c.t) AS Stt, SUM(c.t * c.y) AS Sty,
           AVG(IIF(c.t > k.N - 3, c.y, NULL)) AS TB3
    FROM Chuoi AS c CROSS JOIN Khung AS k
    GROUP BY c.MaSP
)
SELECT h.MaSP,
       k.DauThang                                          AS ThangDuBao,
       CAST(h.n AS INT)                                    AS SoThang,
       CAST(h.Sy AS INT)                                   AS TongBan,
       CAST(ROUND(h.Sy / h.n, 1) AS DECIMAL(12,1))         AS TrungBinhThang,
       CAST(ROUND(h.TB3, 1) AS DECIMAL(12,1))              AS TrungBinh3Thang,
       CAST(ROUND(hs.b, 2) AS DECIMAL(12,2))               AS XuHuongThang,   -- tăng (+) / giảm (−) mỗi tháng
       CAST(IIF(du.GiaTri < 0, 0, ROUND(du.GiaTri, 0)) AS INT) AS DuBao
FROM TongHop AS h
CROSS JOIN Khung AS k
-- n = 1 (mới bán được một tháng): mẫu số = 0, không có xu hướng, dự báo bằng trung bình
CROSS APPLY (SELECT IIF(h.n * h.Stt - h.St * h.St = 0, 0,
                        (h.n * h.Sty - h.St * h.Sy) / (h.n * h.Stt - h.St * h.St)) AS b) AS hs
CROSS APPLY (SELECT (h.Sy - hs.b * h.St) / h.n + hs.b * (k.N + 1) AS GiaTri) AS du;
GO

/* =====================================================================
   sp_AI_DuBaoNhapHang: bảng dự báo cho trang quản trị (quản lý, thủ kho)
   @ThangDuBao NULL = tháng hiện tại. ThucTe chỉ có khi tháng dự báo đã kết thúc
   (dùng để đánh giá mô hình). Thủ kho bị DENY SELECT HoaDon (file 09) nhưng vẫn gọi
   được nhờ ownership chaining, và chỉ thấy số lượng, không thấy doanh thu.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_AI_DuBaoNhapHang
    @ThangDuBao  DATE         = NULL,
    @SoThang     INT          = 6,
    @HeSoAnToan  DECIMAL(4,2) = 1.20
AS
BEGIN
    SET NOCOUNT ON;
    IF @SoThang IS NULL OR @SoThang NOT BETWEEN 2 AND 36
        THROW 50804, N'Số tháng dữ liệu để dự báo phải từ 2 đến 36.', 1;
    IF @HeSoAnToan IS NULL OR @HeSoAnToan NOT BETWEEN 1 AND 3
        THROW 50805, N'Hệ số an toàn phải từ 1 đến 3.', 1;

    SET @ThangDuBao = ISNULL(@ThangDuBao, CAST(SYSDATETIME() AS DATE));
    SET @ThangDuBao = DATEFROMPARTS(YEAR(@ThangDuBao), MONTH(@ThangDuBao), 1);
    DECLARE @HetThang BIT = IIF(DATEADD(MONTH, 1, @ThangDuBao) <= CAST(SYSDATETIME() AS DATE), 1, 0);

    WITH ThucTe AS (
        SELECT mau.MaSP, SUM(ct.SoLuong) AS SoLuong
        FROM dbo.HoaDon     AS hd
        JOIN dbo.CT_GioHang AS ct ON ct.MaGH = hd.MaGH
        JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) AS mau ON mau.MaSPCT = ct.MaSP
        WHERE @HetThang = 1 AND hd.TrangThai = 'HOANTHANH'
          AND hd.NgayLap >= @ThangDuBao AND hd.NgayLap < DATEADD(MONTH, 1, @ThangDuBao)
        GROUP BY mau.MaSP
    ),
    Ton AS (     -- tồn của các màu/size còn kinh doanh; ConBan = 0 khi cả mẫu đã ngừng bán
        SELECT mau.MaSP, SUM(IIF(sp.TrangThai = 1, sp.SoLuongTon, 0)) AS TonHienTai,
               MAX(CAST(sp.TrangThai AS INT)) AS ConBan
        FROM dbo.SanPham AS sp
        JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) AS mau ON mau.MaSPCT = sp.MaSP
        GROUP BY mau.MaSP
    )
    SELECT f.MaSP, sp.TenSP, dm.TenDM, f.ThangDuBao, f.SoThang, f.TrungBinhThang, f.TrungBinh3Thang,
           f.XuHuongThang, f.DuBao,
           IIF(@HetThang = 1, ISNULL(tt.SoLuong, 0), NULL) AS ThucTe,
           ISNULL(ton.TonHienTai, 0)                       AS TonHienTai,
           IIF(ISNULL(ton.ConBan, 0) = 0, 0,
               IIF(CEILING(f.DuBao * @HeSoAnToan) > ISNULL(ton.TonHienTai, 0),
                   CAST(CEILING(f.DuBao * @HeSoAnToan) AS INT) - ISNULL(ton.TonHienTai, 0), 0)) AS DeXuatNhap
    FROM dbo.fn_AI_DuBaoBanHang(@ThangDuBao, @SoThang) AS f
    JOIN dbo.SanPham  AS sp ON sp.MaSP = f.MaSP
    JOIN dbo.DanhMuc  AS dm ON dm.MaDM = sp.MaDM
    LEFT JOIN ThucTe  AS tt ON tt.MaSP = f.MaSP
    LEFT JOIN Ton     AS ton ON ton.MaSP = f.MaSP
    ORDER BY f.DuBao DESC, f.MaSP;
END
GO

/* =====================================================================
   sp_AI_HuanLuyenGoiY: học luật mua cùng từ @SoNgay ngày hóa đơn gần nhất
   (tính lùi từ hóa đơn mới nhất, không phải từ hôm nay). Mỗi lần gọi thêm một lần
   huấn luyện mới; website luôn dùng lần mới nhất.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_AI_HuanLuyenGoiY
    @SoNgay        INT = 180,
    @SoHDToiThieu  INT = 20,
    @MaLan         INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF @SoNgay IS NULL OR @SoNgay NOT BETWEEN 7 AND 1095
            THROW 50801, N'Số ngày dữ liệu huấn luyện phải từ 7 đến 1095.', 1;
        IF @SoHDToiThieu IS NULL OR @SoHDToiThieu < 1
            THROW 50802, N'Số hóa đơn tối thiểu của một luật phải từ 1 trở lên.', 1;

        DECLARE @Den DATETIME2(0) = (SELECT MAX(NgayLap) FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH');
        IF @Den IS NULL THROW 50803, N'Chưa có hóa đơn nào để huấn luyện.', 1;
        DECLARE @Tu DATETIME2(0) = DATEADD(DAY, -@SoNgay, @Den);

        -- Giỏ = tập mẫu sản phẩm của mỗi hóa đơn (hai màu/size của cùng một áo tính là một)
        SELECT DISTINCT hd.MaHD, mau.MaSP
        INTO #Gio
        FROM dbo.HoaDon     AS hd
        JOIN dbo.CT_GioHang AS ct ON ct.MaGH = hd.MaGH
        JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) AS mau ON mau.MaSPCT = ct.MaSP
        WHERE hd.TrangThai = 'HOANTHANH' AND hd.NgayLap > @Tu AND hd.NgayLap <= @Den;
        CREATE CLUSTERED INDEX IX_Gio ON #Gio (MaHD, MaSP);

        DECLARE @N INT = (SELECT COUNT(DISTINCT MaHD) FROM #Gio);

        SELECT MaSP, COUNT(*) AS SoHD INTO #DemSP FROM #Gio GROUP BY MaSP;

        SELECT a.MaSP AS MaSPA, b.MaSP AS MaSPB, COUNT(*) AS SoHDCung
        INTO #Cap
        FROM #Gio AS a
        JOIN #Gio AS b ON b.MaHD = a.MaHD AND b.MaSP <> a.MaSP
        GROUP BY a.MaSP, b.MaSP
        HAVING COUNT(*) >= @SoHDToiThieu;

        BEGIN TRANSACTION;
            INSERT dbo.AI_LanHuanLuyen (TuNgay, DenNgay, SoHoaDon, SoHDToiThieu)
            VALUES (@Tu, @Den, @N, @SoHDToiThieu);
            SET @MaLan = SCOPE_IDENTITY();

            INSERT dbo.AI_LuatMuaCung (MaLan, MaSPA, MaSPB, SoHDCung, DoTinCay, DoNang)
            SELECT @MaLan, c.MaSPA, c.MaSPB, c.SoHDCung,
                   CAST(c.SoHDCung AS FLOAT) / da.SoHD,
                   CAST(c.SoHDCung AS FLOAT) * @N / (CAST(da.SoHD AS FLOAT) * db.SoHD)
            FROM #Cap AS c
            JOIN #DemSP AS da ON da.MaSP = c.MaSPA
            JOIN #DemSP AS db ON db.MaSP = c.MaSPB;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* =====================================================================
   sp_Web_GoiYMuaCung: tối đa @Top sản phẩm gợi ý cho khách @MaKH (website, giỏ hàng)
   Trả MaSP, DoTinCay, DoNang, LyDo. Chỉ dùng luật có lift > 1 của lần huấn luyện mới nhất;
   mỗi sản phẩm gợi ý lấy luật mạnh nhất. Thiếu thì bù bằng sản phẩm bán chạy.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_GoiYMuaCung
    @MaKH  INT,
    @Top   INT = 4
AS
BEGIN
    SET NOCOUNT ON;
    IF @Top IS NULL OR @Top NOT BETWEEN 1 AND 20
        THROW 50806, N'Số sản phẩm gợi ý phải từ 1 đến 20.', 1;

    DECLARE @MaLan INT = (SELECT MAX(MaLan) FROM dbo.AI_LanHuanLuyen);
    DECLARE @Gio TABLE (MaSP INT PRIMARY KEY);

    INSERT @Gio (MaSP)
    SELECT DISTINCT mau.MaSP
    FROM dbo.GioHang    AS gh
    JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
    JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) AS mau ON mau.MaSPCT = ct.MaSP
    WHERE gh.MaKH = @MaKH AND gh.TrangThai = 'DANGMUA';

    IF NOT EXISTS (SELECT 1 FROM @Gio)
        INSERT @Gio (MaSP)
        SELECT DISTINCT mau.MaSP
        FROM (SELECT TOP (5) hd.MaGH
              FROM dbo.GioHang AS gh
              JOIN dbo.HoaDon  AS hd ON hd.MaGH = gh.MaGH
              WHERE gh.MaKH = @MaKH AND hd.TrangThai = 'HOANTHANH'
              ORDER BY hd.NgayLap DESC) AS h
        JOIN dbo.CT_GioHang AS ct ON ct.MaGH = h.MaGH
        JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) AS mau ON mau.MaSPCT = ct.MaSP;

    WITH ConHang AS (
        SELECT mau.MaSP
        FROM dbo.SanPham AS sp
        JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) AS mau ON mau.MaSPCT = sp.MaSP
        WHERE sp.TrangThai = 1 AND sp.SoLuongTon > 0
        GROUP BY mau.MaSP
    ),
    Luat AS (
        SELECT l.MaSPB AS MaSP, l.MaSPA, l.DoTinCay, l.DoNang,
               ROW_NUMBER() OVER (PARTITION BY l.MaSPB ORDER BY l.DoTinCay DESC, l.DoNang DESC) AS Hang
        FROM dbo.AI_LuatMuaCung AS l
        WHERE l.MaLan = @MaLan AND l.DoNang > 1
          AND l.MaSPA IN (SELECT MaSP FROM @Gio)
          AND l.MaSPB NOT IN (SELECT MaSP FROM @Gio)
    ),
    UngVien AS (
        SELECT l.MaSP, 1 AS Nhom, l.DoTinCay, l.DoNang, CAST(NULL AS INT) AS SoLuongBan,
               CAST(N'Thường được mua cùng ' + sp.TenSP AS NVARCHAR(200)) AS LyDo
        FROM Luat AS l
        JOIN dbo.SanPham AS sp ON sp.MaSP = l.MaSPA
        WHERE l.Hang = 1
        UNION ALL
        SELECT b.MaSP, 2, NULL, NULL, b.SoLuongBan, N'Bán chạy'
        FROM dbo.vw_Web_BanChay AS b
        WHERE b.MaSP NOT IN (SELECT MaSP FROM @Gio)
          AND b.MaSP NOT IN (SELECT MaSP FROM Luat)
    )
    SELECT TOP (@Top) u.MaSP, u.DoTinCay, u.DoNang, u.LyDo
    FROM UngVien AS u
    JOIN ConHang AS c ON c.MaSP = u.MaSP
    ORDER BY u.Nhom, u.DoTinCay DESC, u.DoNang DESC, u.SoLuongBan DESC, u.MaSP;
END
GO

/* =====================================================================
   QUYỀN (role của file 09; r_QuanLy đã có EXECUTE, SELECT toàn schema)
   ===================================================================== */
GRANT EXECUTE ON dbo.sp_Web_GoiYMuaCung  TO r_WebApp;
GRANT EXECUTE ON dbo.sp_AI_DuBaoNhapHang TO r_ThuKho;
GO

/* =====================================================================
   HUẤN LUYỆN LẦN ĐẦU (365 ngày, luật có ít nhất 20 hóa đơn) - để website có luật để dùng
   ===================================================================== */
DECLARE @MaLan INT, @SoLuat INT;
EXEC dbo.sp_AI_HuanLuyenGoiY @SoNgay = 365, @SoHDToiThieu = 20, @MaLan = @MaLan OUTPUT;
SET @SoLuat = (SELECT COUNT(*) FROM dbo.AI_LuatMuaCung WHERE MaLan = @MaLan);
PRINT CONCAT(N'22: đã huấn luyện lần ', @MaLan, N', ', @SoLuat, N' luật.');
GO

/* =====================================================================
   TỰ KIỂM TRA (chỉ đọc, trừ lần huấn luyện ở trên)
   ===================================================================== */
DROP TABLE IF EXISTS #Ban, #Chuoi, #DB;  -- chạy lại trong cùng cửa sổ SSMS
DECLARE @KQ TABLE (STT INT, KiemTra NVARCHAR(200), KetQua NVARCHAR(10));

-- KT1: tổng số lượng trong khung của F8 = tổng tính thẳng từ hóa đơn (khung 6 tháng trước 11/2026)
DECLARE @Thang DATE = '2026-11-01', @Tu DATE;
SELECT @Tu = DATEFROMPARTS(YEAR(MIN(NgayLap)), MONTH(MIN(NgayLap)), 1) FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH';
IF @Tu < DATEADD(MONTH, -6, @Thang) SET @Tu = DATEADD(MONTH, -6, @Thang);
INSERT @KQ VALUES (1, N'F8: tổng TongBan = tổng số lượng bán thật trong khung',
    IIF((SELECT ISNULL(SUM(CAST(TongBan AS BIGINT)), 0) FROM dbo.fn_AI_DuBaoBanHang(@Thang, 6))
      = (SELECT ISNULL(SUM(CAST(ct.SoLuong AS BIGINT)), 0)
         FROM dbo.HoaDon hd JOIN dbo.CT_GioHang ct ON ct.MaGH = hd.MaGH
         WHERE hd.TrangThai = 'HOANTHANH' AND hd.NgayLap >= @Tu AND hd.NgayLap < @Thang), N'Đạt', N'SAI'));

-- KT2: tính lại hệ số b bằng công thức thứ hai Σ(t−t̄)(y−ȳ) / Σ(t−t̄)², dự báo phải khớp F8 (lệch ≤ 1)
SELECT mau.MaSP, DATEDIFF(MONTH, @Tu, hd.NgayLap) + 1 AS t, SUM(ct.SoLuong) AS y
INTO #Ban
FROM dbo.HoaDon hd JOIN dbo.CT_GioHang ct ON ct.MaGH = hd.MaGH
JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) mau ON mau.MaSPCT = ct.MaSP
WHERE hd.TrangThai = 'HOANTHANH' AND hd.NgayLap >= @Tu AND hd.NgayLap < @Thang
GROUP BY mau.MaSP, DATEDIFF(MONTH, @Tu, hd.NgayLap) + 1;
DECLARE @N INT = DATEDIFF(MONTH, @Tu, @Thang);
SELECT d.MaSP, CAST(s.t AS FLOAT) AS t, CAST(ISNULL(b.y, 0) AS FLOAT) AS y
INTO #Chuoi
FROM (SELECT MaSP, MIN(t) AS t0 FROM #Ban GROUP BY MaSP) d
JOIN (VALUES (1),(2),(3),(4),(5),(6)) s (t) ON s.t >= d.t0 AND s.t <= @N
LEFT JOIN #Ban b ON b.MaSP = d.MaSP AND b.t = s.t;
WITH TB AS (SELECT MaSP, AVG(t) AS tTB, AVG(y) AS yTB FROM #Chuoi GROUP BY MaSP),
     HS AS (SELECT c.MaSP, tb.tTB, tb.yTB,
                   SUM((c.t - tb.tTB) * (c.y - tb.yTB)) / NULLIF(SUM((c.t - tb.tTB) * (c.t - tb.tTB)), 0) AS b
            FROM #Chuoi c JOIN TB tb ON tb.MaSP = c.MaSP GROUP BY c.MaSP, tb.tTB, tb.yTB)
SELECT MaSP, yTB + ISNULL(b, 0) * (@N + 1 - tTB) AS GiaTri INTO #DB FROM HS;
INSERT @KQ VALUES (2, N'F8: hồi quy khớp công thức hiệp phương sai cho mọi sản phẩm',
    IIF(NOT EXISTS (SELECT 1 FROM #DB d JOIN dbo.fn_AI_DuBaoBanHang(@Thang, 6) f ON f.MaSP = d.MaSP
                    WHERE ABS(f.DuBao - IIF(d.GiaTri < 0, 0, d.GiaTri)) > 1)
        AND (SELECT COUNT(*) FROM #DB) = (SELECT COUNT(*) FROM dbo.fn_AI_DuBaoBanHang(@Thang, 6)), N'Đạt', N'SAI'));

-- KT3: dự báo không âm, số tháng trong 1..6
INSERT @KQ VALUES (3, N'F8: dự báo >= 0 và số tháng học trong 1..6',
    IIF(NOT EXISTS (SELECT 1 FROM dbo.fn_AI_DuBaoBanHang(@Thang, 6) WHERE DuBao < 0 OR SoThang NOT BETWEEN 1 AND 6), N'Đạt', N'SAI'));

-- KT4: tham số sai bị chặn
BEGIN TRY EXEC dbo.sp_AI_DuBaoNhapHang @SoThang = 1; INSERT @KQ VALUES (4, N'sp_AI_DuBaoNhapHang chặn @SoThang = 1', N'SAI'); END TRY
BEGIN CATCH INSERT @KQ VALUES (4, N'sp_AI_DuBaoNhapHang chặn @SoThang = 1', IIF(ERROR_NUMBER() = 50804, N'Đạt', N'SAI')); END CATCH;
BEGIN TRY EXEC dbo.sp_AI_HuanLuyenGoiY @SoNgay = 3; INSERT @KQ VALUES (5, N'sp_AI_HuanLuyenGoiY chặn @SoNgay = 3', N'SAI'); END TRY
BEGIN CATCH INSERT @KQ VALUES (5, N'sp_AI_HuanLuyenGoiY chặn @SoNgay = 3', IIF(ERROR_NUMBER() = 50801, N'Đạt', N'SAI')); END CATCH;

-- KT6: luật của lần mới nhất đối xứng: SoHDCung(A,B) = SoHDCung(B,A) và lift(A,B) = lift(B,A)
DECLARE @MaLan INT = (SELECT MAX(MaLan) FROM dbo.AI_LanHuanLuyen);
INSERT @KQ VALUES (6, N'Luật mua cùng: có luật, số HĐ chung và lift đối xứng',
    IIF(EXISTS (SELECT 1 FROM dbo.AI_LuatMuaCung WHERE MaLan = @MaLan)
        AND NOT EXISTS (SELECT 1 FROM dbo.AI_LuatMuaCung x
                        LEFT JOIN dbo.AI_LuatMuaCung y ON y.MaLan = x.MaLan AND y.MaSPA = x.MaSPB AND y.MaSPB = x.MaSPA
                        WHERE x.MaLan = @MaLan AND (y.MaLan IS NULL OR y.SoHDCung <> x.SoHDCung OR ABS(y.DoNang - x.DoNang) > 0.001)),
        N'Đạt', N'SAI'));

-- KT7: gợi ý cho KH3 (giỏ đang mua của file 05): 1..4 dòng, không gợi ý lại mẫu đã có trong giỏ
DECLARE @GY TABLE (MaSP INT, DoTinCay DECIMAL(9,6), DoNang DECIMAL(12,4), LyDo NVARCHAR(200));
INSERT @GY EXEC dbo.sp_Web_GoiYMuaCung @MaKH = 3, @Top = 4;
INSERT @KQ VALUES (7, N'Gợi ý KH3: 1..4 sản phẩm, không trùng giỏ đang mua',
    IIF((SELECT COUNT(*) FROM @GY) BETWEEN 1 AND 4
        AND NOT EXISTS (SELECT 1 FROM @GY g JOIN (SELECT MaSP AS MaSPCT, MIN(MaSP) OVER (PARTITION BY TenSP, MaTH) AS MaSP FROM dbo.SanPham) mau ON mau.MaSP = g.MaSP
                        JOIN dbo.CT_GioHang ct ON ct.MaSP = mau.MaSPCT
                        JOIN dbo.GioHang gh ON gh.MaGH = ct.MaGH AND gh.MaKH = 3 AND gh.TrangThai = 'DANGMUA'), N'Đạt', N'SAI'));

-- KT8: khách không tồn tại (chưa mua gì) -> chỉ gợi ý bán chạy
DELETE @GY;
INSERT @GY EXEC dbo.sp_Web_GoiYMuaCung @MaKH = -1, @Top = 3;
INSERT @KQ VALUES (8, N'Khách chưa mua gì: 1..3 sản phẩm bán chạy',
    IIF((SELECT COUNT(*) FROM @GY) BETWEEN 1 AND 3 AND NOT EXISTS (SELECT 1 FROM @GY WHERE LyDo <> N'Bán chạy'), N'Đạt', N'SAI'));

SELECT STT, KiemTra, KetQua FROM @KQ ORDER BY STT;
IF EXISTS (SELECT 1 FROM @KQ WHERE KetQua <> N'Đạt') THROW 50899, N'22: có ca tự kiểm tra SAI.', 1;
PRINT N'22_AI_DuBao_GoiY: tự kiểm tra đạt.';

-- Đánh giá mô hình (backtest): dự báo tháng 10 và 11/2026 rồi so với số bán thật
-- (dữ liệu thử của file 08 dừng ở 24/11 nên tháng 11 thực tế thấp hơn dự báo)
DECLARE @BT TABLE (MaSP INT, TenSP NVARCHAR(200), TenDM NVARCHAR(100), ThangDuBao DATE, SoThang INT,
                   TrungBinhThang DECIMAL(12,1), TrungBinh3Thang DECIMAL(12,1), XuHuongThang DECIMAL(12,2),
                   DuBao INT, ThucTe INT, TonHienTai INT, DeXuatNhap INT);
INSERT @BT EXEC dbo.sp_AI_DuBaoNhapHang @ThangDuBao = '2026-10-01', @SoThang = 6;
INSERT @BT EXEC dbo.sp_AI_DuBaoNhapHang @ThangDuBao = '2026-11-01', @SoThang = 6;
SELECT ThangDuBao, COUNT(*) AS SoSanPham, SUM(DuBao) AS TongDuBao, SUM(ThucTe) AS TongThucTe,
       CAST(AVG(ABS(DuBao - ThucTe) * 100.0 / ThucTe) AS DECIMAL(6,2)) AS MAPE_PhanTram
FROM @BT WHERE ThucTe > 0
GROUP BY ThangDuBao ORDER BY ThangDuBao;

-- 5 luật mạnh nhất của lần huấn luyện mới nhất
SELECT TOP (5) a.TenSP AS NeuMua, b.TenSP AS ThiThuongMua, l.SoHDCung, l.DoTinCay, l.DoNang
FROM dbo.AI_LuatMuaCung l
JOIN dbo.SanPham a ON a.MaSP = l.MaSPA
JOIN dbo.SanPham b ON b.MaSP = l.MaSPB
WHERE l.MaLan = @MaLan
ORDER BY l.DoNang DESC, l.DoTinCay DESC;
GO
