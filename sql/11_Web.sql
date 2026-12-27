/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 11_Web.sql: procedure CHỈ ĐỌC cho website bán online (thư mục web/)
   Chạy sau file 09 (cần role r_WebApp, user web.shop) và file 12 (giá sale F7,
   bảng HinhAnh). Chạy lại được nhiều lần.
   Chạy lại file 09 (hoặc 03 rồi 09) thì phải chạy lại file này để cấp lại quyền;
   chạy lại file 12 thì cũng chạy lại file này.

   Vì sao cần: r_WebApp chỉ có EXECUTE 3 procedure ghi (thêm vào giỏ, thanh toán,
   đăng ký) và SELECT vw_TonKho, KhuyenMai (mục 7.1). Website còn phải biết khách
   là ai, giỏ đang có gì, đơn đã đặt, nhưng KHÔNG được SELECT thẳng KhachHang,
   GioHang, HoaDon (sẽ thấy dữ liệu của mọi khách). Các procedure dưới đây chỉ
   trả dữ liệu của MỘT khách và chỉ các cột cần hiển thị. Nhờ ownership chaining
   (procedure, view và bảng cùng chủ dbo), GRANT EXECUTE là đủ.

     W1 sp_Web_TimKhachHang   @SoDienThoai  -> MaKH, họ tên, điểm, hạng
     W2 sp_Web_XemGioHang     @MaKH         -> các món trong giỏ DANGMUA
     W3 sp_Web_DonHangCuaToi  @MaKH         -> các hóa đơn của khách
     W4 sp_Web_ChiTietDonHang @MaKH         -> các dòng hàng của mọi hóa đơn đó
     W5 vw_Web_SanPham                      -> danh sách bán: vw_TonKho + giá hiện tại
                                               (có tính sale) + đường dẫn ảnh
   Giá trong W2 và W5 lấy từ F7 fn_GiaBanHienTai (file 12), cùng quy tắc mà
   sp_BanHang dùng khi lập hóa đơn, nên giá khách thấy = giá khách trả.

   Giới hạn (đồ án): bảng KhachHang không có mật khẩu, nên website "đăng nhập"
   bằng số điện thoại. Ai biết SĐT là xem được giỏ và đơn của khách đó.
   Làm thật thì thêm cột mật khẩu băm (hoặc OTP gửi SĐT) và kiểm tra trong W1.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

IF DATABASE_PRINCIPAL_ID(N'r_WebApp') IS NULL OR DATABASE_PRINCIPAL_ID(N'web.shop') IS NULL
BEGIN
    RAISERROR(N'Chưa có role r_WebApp hoặc user web.shop: chạy file 09 trước.', 16, 1);
    SET NOEXEC ON;
END
ELSE IF OBJECT_ID(N'dbo.fn_GiaBanHienTai') IS NULL OR OBJECT_ID(N'dbo.HinhAnh') IS NULL
BEGIN
    RAISERROR(N'Chưa có fn_GiaBanHienTai hoặc bảng HinhAnh: chạy file 12 (bản mới) trước.', 16, 1);
    SET NOEXEC ON;
END
GO

/* =====================================================================
   W1. sp_Web_TimKhachHang: "đăng nhập" bằng số điện thoại
   Không trả Email, địa chỉ, tổng chi tiêu. Không có khách thì trả 0 dòng.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_TimKhachHang
    @SoDienThoai VARCHAR(15)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT kh.MaKH, kh.HoTen, kh.DiemTichLuy, h.TenHang, h.TyLeGiam
    FROM dbo.KhachHang     AS kh
    JOIN dbo.HangThanhVien AS h ON h.MaHang = kh.MaHang
    WHERE kh.SoDienThoai = @SoDienThoai;
END;
GO

/* =====================================================================
   W2. sp_Web_XemGioHang: các món trong giỏ DANGMUA của khách
   Giá lấy theo GiaBan hiện tại (giỏ không giữ giá, QT-GH2); kèm tồn hiện tại
   để website cảnh báo món đã hết hàng trước khi khách bấm thanh toán.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_XemGioHang
    @MaKH INT
AS
BEGIN
    SET NOCOUNT ON;

    -- GiaBan = giá khách sẽ trả lúc này (có tính sale); GiaGoc = SanPham.GiaBan
    SELECT tk.MaSP, tk.SKU, tk.TenSP, tk.TenMau, tk.TenKichCo, g.GiaHienTai AS GiaBan, g.GiaGoc,
           ct.SoLuong, tk.SoLuongTon, tk.DangKinhDoanh,
           CAST(ct.SoLuong * g.GiaHienTai AS DECIMAL(14,0)) AS ThanhTien
    FROM dbo.GioHang    AS gh
    JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
    JOIN dbo.vw_TonKho  AS tk ON tk.MaSP = ct.MaSP
    JOIN dbo.fn_GiaBanHienTai(SYSDATETIME()) AS g ON g.MaSP = ct.MaSP
    WHERE gh.MaKH = @MaKH AND gh.TrangThai = 'DANGMUA'
    ORDER BY ct.NgayThem, tk.MaSP;
END;
GO

/* =====================================================================
   W3. sp_Web_DonHangCuaToi: hóa đơn của khách (cả tại quầy lẫn online), mới nhất trước
   Không trả MaGiaoDich (r_WebApp bị DENY SELECT cột HoaDon.MaGiaoDich vì là mã giao dịch của mọi khách).
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_DonHangCuaToi
    @MaKH INT
AS
BEGIN
    SET NOCOUNT ON;

    -- khách của hóa đơn nằm ở giỏ sinh ra nó
    SELECT hd.MaHD, hd.NgayLap, hd.KenhBan, hd.TongTienHang, hd.GiamGiaKM, hd.GiamGiaTV,
           hd.DiemSuDung, hd.DiemTichDuoc, hd.ThanhTien, hd.TrangThai
    FROM dbo.GioHang AS gh
    JOIN dbo.HoaDon  AS hd ON hd.MaGH = gh.MaGH
    WHERE gh.MaKH = @MaKH
    ORDER BY hd.NgayLap DESC, hd.MaHD DESC;
END;
GO

/* =====================================================================
   W4. sp_Web_ChiTietDonHang: các dòng hàng của mọi hóa đơn của khách
   Tách khỏi W3 để mỗi procedure trả đúng một bảng kết quả (dễ INSERT ... EXEC).
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_Web_ChiTietDonHang
    @MaKH INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT hd.MaHD, tk.TenSP, tk.TenMau, tk.TenKichCo, ct.SoLuong, ct.DonGia, ct.ThanhTien
    FROM dbo.GioHang    AS gh
    JOIN dbo.HoaDon     AS hd ON hd.MaGH = gh.MaGH
    JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
    JOIN dbo.vw_TonKho  AS tk ON tk.MaSP = ct.MaSP
    WHERE gh.MaKH = @MaKH
    ORDER BY hd.MaHD DESC, tk.TenSP, tk.ThuTuKichCo;
END;
GO

/* =====================================================================
   W5. vw_Web_SanPham: danh sách bán cho trang chủ
   Ảnh: ảnh chính của sản phẩm, không có thì ảnh có ThuTu nhỏ nhất; không có ảnh nào
   thì NULL (website hiện ảnh thay thế).
   MaSPDaiDien = MaSP nhỏ nhất của cùng mẫu (TenSP, thương hiệu): website gom các
   màu/size của một mẫu thành một thẻ sản phẩm theo cột này.
   Không có giá nhập, không có Coupon (mã riêng của từng khách).
   ===================================================================== */
CREATE OR ALTER VIEW dbo.vw_Web_SanPham
AS
SELECT tk.MaSP, tk.SKU, MIN(tk.MaSP) OVER (PARTITION BY tk.TenSP, tk.TenTH) AS MaSPDaiDien, tk.TenSP, tk.TenDM, tk.TenTH, tk.TenMau, tk.TenKichCo, tk.ThuTuKichCo,
       g.GiaGoc AS GiaBan, g.GiaHienTai, g.TenSale,
       tk.SoLuongTon, tk.TinhTrang, tk.DangKinhDoanh,
       anh.DuongDan AS DuongDanAnh
FROM dbo.vw_TonKho AS tk
JOIN dbo.fn_GiaBanHienTai(SYSDATETIME()) AS g ON g.MaSP = tk.MaSP
OUTER APPLY (SELECT TOP (1) ha.DuongDan
             FROM dbo.HinhAnh AS ha
             WHERE ha.MaSP = tk.MaSP
             ORDER BY ha.LaAnhChinh DESC, ha.ThuTu) AS anh;
GO

/* =====================================================================
   QUYỀN: EXECUTE 4 procedure và SELECT view W5; không thêm SELECT bảng nào cho r_WebApp
   (đọc Sale, CT_Sale, HinhAnh qua W5 nhờ ownership chaining)
   ===================================================================== */
GRANT EXECUTE ON dbo.sp_Web_TimKhachHang   TO r_WebApp;
GRANT EXECUTE ON dbo.sp_Web_XemGioHang     TO r_WebApp;
GRANT EXECUTE ON dbo.sp_Web_DonHangCuaToi  TO r_WebApp;
GRANT EXECUTE ON dbo.sp_Web_ChiTietDonHang TO r_WebApp;
GRANT SELECT  ON dbo.vw_Web_SanPham        TO r_WebApp;
GO

/* =====================================================================
   TỰ KIỂM TRA: gọi dưới quyền web.shop (EXECUTE AS USER), so với số đếm trực tiếp.
   Không phụ thuộc dữ liệu cụ thể (trừ KH1 có SĐT 0938100001 của file 05).
   Chỉ đọc, không ghi gì.
   ===================================================================== */
DECLARE @ToiLa SYSNAME = USER_NAME(), @MaKH INT = 1,
        @So INT, @Msg NVARCHAR(2048), @n INT;
DECLARE @KH  TABLE (MaKH INT, HoTen NVARCHAR(100), DiemTichLuy INT, TenHang NVARCHAR(50), TyLeGiam DECIMAL(5,2));
DECLARE @KH0 TABLE (MaKH INT, HoTen NVARCHAR(100), DiemTichLuy INT, TenHang NVARCHAR(50), TyLeGiam DECIMAL(5,2));
DECLARE @GH  TABLE (MaSP INT, SKU VARCHAR(30), TenSP NVARCHAR(150), TenMau NVARCHAR(50), TenKichCo VARCHAR(10),
                    GiaBan DECIMAL(12,0), GiaGoc DECIMAL(12,0), SoLuong INT, SoLuongTon INT, DangKinhDoanh BIT,
                    ThanhTien DECIMAL(14,0));
DECLARE @SP  TABLE (MaSP INT, GiaBan DECIMAL(12,0), GiaHienTai DECIMAL(12,0), DuongDanAnh VARCHAR(300));
DECLARE @SoAnh INT;
DECLARE @HD  TABLE (MaHD INT, NgayLap DATETIME2(0), KenhBan VARCHAR(10), TongTienHang DECIMAL(14,0),
                    GiamGiaKM DECIMAL(14,0), GiamGiaTV DECIMAL(14,0), DiemSuDung INT, DiemTichDuoc INT,
                    ThanhTien DECIMAL(14,0), TrangThai VARCHAR(10));
DECLARE @CT  TABLE (MaHD INT, TenSP NVARCHAR(150), TenMau NVARCHAR(50), TenKichCo VARCHAR(10),
                    SoLuong INT, DonGia DECIMAL(12,0), ThanhTien DECIMAL(14,0));

BEGIN TRY
    EXECUTE AS USER = 'web.shop';
        INSERT @KH  EXEC dbo.sp_Web_TimKhachHang   @SoDienThoai = '0938100001';
        INSERT @KH0 EXEC dbo.sp_Web_TimKhachHang   @SoDienThoai = '0000000000';
        INSERT @GH  EXEC dbo.sp_Web_XemGioHang     @MaKH = @MaKH;
        INSERT @HD  EXEC dbo.sp_Web_DonHangCuaToi  @MaKH = @MaKH;
        INSERT @CT  EXEC dbo.sp_Web_ChiTietDonHang @MaKH = @MaKH;
        INSERT @SP  SELECT MaSP, GiaBan, GiaHienTai, DuongDanAnh FROM dbo.vw_Web_SanPham;
    REVERT;
END TRY
BEGIN CATCH
    IF USER_NAME() <> @ToiLa REVERT;
    SET @Msg = CONCAT(N'Gọi procedure dưới quyền web.shop lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    RAISERROR(N'%s', 16, 1, @Msg);
END CATCH;

-- web.shop vẫn KHÔNG đọc thẳng được bảng KhachHang (quyền mục 7.1 không bị nới)
BEGIN TRY
    EXECUTE AS USER = 'web.shop';
        SELECT @n = COUNT(*) FROM dbo.KhachHang;
    REVERT;
END TRY
BEGIN CATCH
    SET @So = ERROR_NUMBER();
    IF USER_NAME() <> @ToiLa REVERT;
END CATCH;

-- ... và cũng không đọc thẳng được bảng HinhAnh (chỉ qua view W5)
BEGIN TRY
    EXECUTE AS USER = 'web.shop';
        SELECT @n = COUNT(*) FROM dbo.HinhAnh;
    REVERT;
END TRY
BEGIN CATCH
    SET @SoAnh = ERROR_NUMBER();
    IF USER_NAME() <> @ToiLa REVERT;
END CATCH;

SELECT [Kiểm tra], [Mong đợi], [Thực tế], IIF([Mong đợi] = [Thực tế], N'Đạt', N'SAI') AS [Đạt/SAI]
FROM (VALUES
    (N'W1: SĐT 0938100001 ra KH1',               N'1',
        CAST((SELECT MAX(MaKH) FROM @KH) AS NVARCHAR(20))),
    (N'W1: SĐT không tồn tại ra 0 dòng',         N'0',
        CAST((SELECT COUNT(*) FROM @KH0) AS NVARCHAR(20))),
    (N'W2: số món trong giỏ DANGMUA của KH1',
        CAST((SELECT COUNT(*) FROM dbo.GioHang AS gh JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
              WHERE gh.MaKH = @MaKH AND gh.TrangThai = 'DANGMUA') AS NVARCHAR(20)),
        CAST((SELECT COUNT(*) FROM @GH) AS NVARCHAR(20))),
    (N'W3: số hóa đơn của KH1',
        CAST((SELECT COUNT(*) FROM dbo.HoaDon AS hd JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
              WHERE gh.MaKH = @MaKH) AS NVARCHAR(20)),
        CAST((SELECT COUNT(*) FROM @HD) AS NVARCHAR(20))),
    (N'W4: số dòng hàng trong các hóa đơn của KH1',
        CAST((SELECT COUNT(*) FROM dbo.HoaDon AS hd JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH
              JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
              WHERE gh.MaKH = @MaKH) AS NVARCHAR(20)),
        CAST((SELECT COUNT(*) FROM @CT) AS NVARCHAR(20))),
    (N'web.shop SELECT thẳng KhachHang vẫn bị chặn', N'229',
        ISNULL(CAST(@So AS NVARCHAR(20)), N'Không bị chặn')),
    (N'W2: thành tiền giỏ KH1 tính theo giá hiện tại (có sale)',
        CAST((SELECT ISNULL(SUM(ct.SoLuong * g.GiaHienTai), 0)
              FROM dbo.GioHang AS gh JOIN dbo.CT_GioHang AS ct ON ct.MaGH = gh.MaGH
              JOIN dbo.fn_GiaBanHienTai(SYSDATETIME()) AS g ON g.MaSP = ct.MaSP
              WHERE gh.MaKH = @MaKH AND gh.TrangThai = 'DANGMUA') AS NVARCHAR(20)),
        CAST((SELECT ISNULL(SUM(ThanhTien), 0) FROM @GH) AS NVARCHAR(20))),
    (N'W5: web.shop đọc được, đủ mọi sản phẩm',
        CAST((SELECT COUNT(*) FROM dbo.vw_TonKho) AS NVARCHAR(20)),
        CAST((SELECT COUNT(*) FROM @SP) AS NVARCHAR(20))),
    (N'W5: số sản phẩm đang giảm giá = theo F7',
        CAST((SELECT COUNT(*) FROM dbo.fn_GiaBanHienTai(SYSDATETIME()) WHERE GiaHienTai < GiaGoc) AS NVARCHAR(20)),
        CAST((SELECT COUNT(*) FROM @SP WHERE GiaHienTai < GiaBan) AS NVARCHAR(20))),
    (N'W5: sản phẩm nào cũng có ảnh (dữ liệu file 12)',
        CAST((SELECT COUNT(*) FROM @SP) AS NVARCHAR(20)),
        CAST((SELECT COUNT(*) FROM @SP WHERE DuongDanAnh IS NOT NULL) AS NVARCHAR(20))),
    (N'web.shop SELECT thẳng HinhAnh bị chặn', N'229',
        ISNULL(CAST(@SoAnh AS NVARCHAR(20)), N'Không bị chặn'))
) AS v ([Kiểm tra], [Mong đợi], [Thực tế]);
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu điều kiện chạy không đạt
GO
