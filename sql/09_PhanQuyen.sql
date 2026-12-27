/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 09: phân quyền (mục 7.1)
   Chạy sau file 05 (cần dữ liệu mẫu cho phần kiểm thử). Chạy lại được nhiều lần:
   xóa user, role, login cũ rồi tạo lại. Chạy lại file 03 thì phải chạy lại file này.

   Mô hình: Login (server) -> User (CSDL) -> Role. Quyền chỉ cấp cho role.
       Login/User        Role        Nhân viên trong dữ liệu mẫu
       admin.quan        r_Admin     MaNV 1  (Admin)
       quanly.ha         r_QuanLy    MaNV 2  (Quản lý)
       thungan.anh       r_ThuNgan   MaNV 4  (Thu ngân)
       thukho.nam        r_ThuKho    MaNV 8  (Thủ kho)
       web.shop          r_WebApp    tài khoản của website bán online
   Tên login trùng NhanVien.TenDangNhap, để sau này có thể so với ORIGINAL_LOGIN().

   Ý tưởng chính:
   - Thu ngân, website KHÔNG có quyền ghi vào bảng nào; chỉ ghi qua procedure.
     Procedure, view, function và bảng cùng chủ dbo nên nhờ OWNERSHIP CHAINING
     chỉ cần quyền EXECUTE/SELECT trên procedure/view; SQL Server không kiểm tra
     quyền (kể cả DENY) trên bảng bên dưới. Mọi quy tắc nghiệp vụ luôn được áp dụng.
   - Muốn khai báo biến TVP (DECLARE @Ds dbo.KieuDanhSachHang) thì phải có
     GRANT EXECUTE ON TYPE::...
   - GRANT cho phép; DENY cấm và thắng mọi GRANT (kể cả GRANT đến từ role khác hay
     public); REVOKE xóa một GRANT hoặc DENY đã cấp (về trạng thái "chưa cấp").

   ĐĂNG NHẬP THẬT (không bắt buộc): SQL Express thường cài ở chế độ chỉ Windows
   Authentication. Khi đó login SQL vẫn tạo được nhưng KHÔNG đăng nhập được
   (lỗi 18456). Phần kiểm thử dùng EXECUTE AS USER nên không cần đăng nhập.
   Muốn thử đăng nhập bằng các login trên:
     1. SSMS: chuột phải server DESKTOP-Q39RSO5\SQLEXPRESS > Properties > Security >
        chọn "SQL Server and Windows Authentication mode" > OK.
        (Hoặc T-SQL, cần quyền sysadmin:
         EXEC xp_instance_regwrite N'HKEY_LOCAL_MACHINE',
              N'Software\Microsoft\MSSQLServer\MSSQLServer', N'LoginMode', REG_DWORD, 2;)
     2. Restart dịch vụ: SQL Server Configuration Manager > SQL Server (SQLEXPRESS) > Restart.
     3. Kiểm tra: SELECT SERVERPROPERTY('IsIntegratedSecurityOnly');  -- 0 = Mixed Mode
     4. Connect bằng "SQL Server Authentication", ví dụ thungan.anh / QLShop@ThuNgan26.
   Mật khẩu trong file chỉ dùng cho đồ án; dùng thật thì đổi.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   0. XÓA USER, ROLE, LOGIN CŨ
   Xóa user trước (role phải hết thành viên mới DROP được). Xóa r_ThuKho trước
   r_QuanLy: nếu lần chạy trước dừng giữa chừng, r_QuanLy có thể còn là người cấp
   quyền cho r_ThuKho (ví dụ WITH GRANT OPTION), khi đó không DROP được r_QuanLy.
   ===================================================================== */
REVOKE SELECT ON dbo.CT_PhieuNhap FROM public;  -- phòng lần trước dừng giữa ví dụ DENY thắng GRANT

DROP USER IF EXISTS [admin.quan];
DROP USER IF EXISTS [quanly.ha];
DROP USER IF EXISTS [thungan.anh];
DROP USER IF EXISTS [thukho.nam];
DROP USER IF EXISTS [web.shop];

IF EXISTS (SELECT 1
           FROM sys.database_role_members AS rm
           WHERE rm.role_principal_id   = DATABASE_PRINCIPAL_ID(N'db_owner')
             AND rm.member_principal_id = DATABASE_PRINCIPAL_ID(N'r_Admin'))
    ALTER ROLE db_owner DROP MEMBER r_Admin;

DROP ROLE IF EXISTS r_WebApp;
DROP ROLE IF EXISTS r_ThuKho;
DROP ROLE IF EXISTS r_ThuNgan;
DROP ROLE IF EXISTS r_QuanLy;
DROP ROLE IF EXISTS r_Admin;

-- DROP LOGIN không có IF EXISTS
IF SUSER_ID(N'admin.quan')  IS NOT NULL DROP LOGIN [admin.quan];
IF SUSER_ID(N'quanly.ha')   IS NOT NULL DROP LOGIN [quanly.ha];
IF SUSER_ID(N'thungan.anh') IS NOT NULL DROP LOGIN [thungan.anh];
IF SUSER_ID(N'thukho.nam')  IS NOT NULL DROP LOGIN [thukho.nam];
IF SUSER_ID(N'web.shop')    IS NOT NULL DROP LOGIN [web.shop];
GO

/* =====================================================================
   1. LOGIN (cấp server) -> USER (cấp CSDL)
   CHECK_POLICY = ON: mật khẩu theo chính sách mật khẩu của Windows.
   ===================================================================== */
CREATE LOGIN [admin.quan]  WITH PASSWORD = N'QLShop@Admin26',   DEFAULT_DATABASE = QLShopThoiTrang, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
CREATE LOGIN [quanly.ha]   WITH PASSWORD = N'QLShop@QuanLy26',  DEFAULT_DATABASE = QLShopThoiTrang, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
CREATE LOGIN [thungan.anh] WITH PASSWORD = N'QLShop@ThuNgan26', DEFAULT_DATABASE = QLShopThoiTrang, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
CREATE LOGIN [thukho.nam]  WITH PASSWORD = N'QLShop@ThuKho26',  DEFAULT_DATABASE = QLShopThoiTrang, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
CREATE LOGIN [web.shop]    WITH PASSWORD = N'CHANGE_ME',     DEFAULT_DATABASE = QLShopThoiTrang, CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;

CREATE USER [admin.quan]  FOR LOGIN [admin.quan];
CREATE USER [quanly.ha]   FOR LOGIN [quanly.ha];
CREATE USER [thungan.anh] FOR LOGIN [thungan.anh];
CREATE USER [thukho.nam]  FOR LOGIN [thukho.nam];
CREATE USER [web.shop]    FOR LOGIN [web.shop];
GO

/* =====================================================================
   2. ROLE VÀ THÀNH VIÊN
   ===================================================================== */
CREATE ROLE r_Admin;
CREATE ROLE r_QuanLy;
CREATE ROLE r_ThuNgan;
CREATE ROLE r_ThuKho;
CREATE ROLE r_WebApp;

ALTER ROLE r_Admin   ADD MEMBER [admin.quan];
ALTER ROLE r_QuanLy  ADD MEMBER [quanly.ha];
ALTER ROLE r_ThuNgan ADD MEMBER [thungan.anh];
ALTER ROLE r_ThuKho  ADD MEMBER [thukho.nam];
ALTER ROLE r_WebApp  ADD MEMBER [web.shop];
GO

/* =====================================================================
   3. CẤP QUYỀN THEO MA TRẬN MỤC 7.1
   ===================================================================== */

/* ---------- r_Admin: toàn quyền trong CSDL ---------- */
ALTER ROLE db_owner ADD MEMBER r_Admin;

/* ---------- r_QuanLy ----------
   SELECT + EXECUTE toàn schema dbo (mọi bảng, view, function, procedure, kiểu TVP);
   DENY DELETE toàn schema: không xóa dữ liệu trực tiếp (hủy hóa đơn qua sp_HuyHoaDon).
   KhuyenMai: INSERT, UPDATE. NhanVien: sửa thông tin nhưng DENY UPDATE mức cột LuongCoBan. */
GRANT SELECT, EXECUTE ON SCHEMA::dbo TO r_QuanLy;
DENY  DELETE          ON SCHEMA::dbo TO r_QuanLy;
GRANT INSERT, UPDATE  ON dbo.KhuyenMai TO r_QuanLy;
GRANT UPDATE          ON dbo.NhanVien  TO r_QuanLy;
DENY  UPDATE (LuongCoBan) ON dbo.NhanVien TO r_QuanLy;  -- DENY mức cột thắng GRANT mức bảng

/* ---------- r_ThuNgan ---------- */
-- Ghi dữ liệu chỉ qua procedure (ownership chaining)
GRANT EXECUTE ON dbo.sp_BanHang       TO r_ThuNgan;
GRANT EXECUTE ON dbo.sp_DoiTraHang    TO r_ThuNgan;
GRANT EXECUTE ON dbo.sp_ThemKhachHang TO r_ThuNgan;
GRANT EXECUTE ON TYPE::dbo.KieuDanhSachHang   TO r_ThuNgan;
GRANT EXECUTE ON TYPE::dbo.KieuDanhSachDoiTra TO r_ThuNgan;
-- Hủy hóa đơn: DENY hẳn, vì sp_HuyHoaDon chỉ kiểm tra @MaNV do người gọi truyền vào
DENY  EXECUTE ON dbo.sp_HuyHoaDon     TO r_ThuNgan;

-- Đọc
GRANT SELECT ON dbo.vw_TonKho        TO r_ThuNgan;
GRANT SELECT ON dbo.vw_ChiTietHoaDon TO r_ThuNgan;  -- tra cứu hóa đơn khi đổi trả (view không có Email, địa chỉ)
GRANT SELECT ON dbo.SanPham          TO r_ThuNgan;
GRANT SELECT ON dbo.KhuyenMai        TO r_ThuNgan;
GRANT SELECT ON dbo.HangThanhVien    TO r_ThuNgan;
GRANT SELECT (MaKH, HoTen, SoDienThoai, DiemTichLuy, MaHang) ON dbo.KhachHang TO r_ThuNgan;  -- mức cột

-- Cấm
DENY UPDATE                 ON dbo.SanPham      TO r_ThuNgan;
DENY INSERT, UPDATE, DELETE ON dbo.HoaDon       TO r_ThuNgan;
DENY INSERT, UPDATE, DELETE ON dbo.GioHang      TO r_ThuNgan;  -- giỏ tại quầy chỉ do sp_BanHang tạo
DENY INSERT, UPDATE, DELETE ON dbo.CT_GioHang   TO r_ThuNgan;
DENY SELECT                 ON dbo.PhieuNhap    TO r_ThuNgan;  -- giá nhập là bí mật kinh doanh
DENY SELECT                 ON dbo.CT_PhieuNhap TO r_ThuNgan;
DENY SELECT                 ON dbo.NhanVien     TO r_ThuNgan;  -- có cột lương

/* ---------- r_ThuKho ---------- */
GRANT EXECUTE ON dbo.sp_NhapHang TO r_ThuKho;
GRANT EXECUTE ON TYPE::dbo.KieuDanhSachNhap TO r_ThuKho;

GRANT SELECT ON dbo.PhieuNhap    TO r_ThuKho;
GRANT SELECT ON dbo.CT_PhieuNhap TO r_ThuKho;
GRANT SELECT ON dbo.vw_TonKho    TO r_ThuKho;
GRANT SELECT ON dbo.MauSac       TO r_ThuKho;
GRANT SELECT ON dbo.KichCo       TO r_ThuKho;
GRANT SELECT, INSERT, UPDATE ON dbo.NhaCungCap TO r_ThuKho;  -- "quản lý nhà cung cấp" (mục 1.1)

GRANT SELECT, INSERT ON dbo.SanPham TO r_ThuKho;  -- thêm màu/size mới (mỗi màu × size là một sản phẩm)
GRANT UPDATE (TonToiThieu, TrangThai) ON dbo.SanPham TO r_ThuKho;  -- mức cột: không sửa được GiaBan, SoLuongTon

DENY SELECT ON dbo.HoaDon    TO r_ThuKho;
DENY SELECT ON dbo.GioHang    TO r_ThuKho;  -- dòng giỏ = dòng hàng của hóa đơn
DENY SELECT ON dbo.CT_GioHang TO r_ThuKho;
DENY SELECT ON dbo.KhachHang TO r_ThuKho;

/* ---------- r_WebApp: tài khoản website bán online ---------- */
GRANT EXECUTE ON dbo.sp_ThemVaoGioHang   TO r_WebApp;
GRANT EXECUTE ON dbo.sp_ThanhToanGioHang TO r_WebApp;
GRANT EXECUTE ON dbo.sp_ThemKhachHang    TO r_WebApp;
-- sp_ThanhToanGioHang khai báo biến kiểu này bên trong; cấp để chắc chắn gọi được
GRANT EXECUTE ON TYPE::dbo.KieuDanhSachHang TO r_WebApp;

GRANT SELECT ON dbo.vw_TonKho  TO r_WebApp;  -- view không có giá nhập
GRANT SELECT ON dbo.KhuyenMai  TO r_WebApp;

DENY INSERT, UPDATE, DELETE ON dbo.GioHang    TO r_WebApp;  -- giỏ chỉ sửa qua sp_ThemVaoGioHang
DENY INSERT, UPDATE, DELETE ON dbo.CT_GioHang TO r_WebApp;
DENY SELECT (MaGiaoDich)    ON dbo.HoaDon     TO r_WebApp;  -- mã giao dịch của mọi khách
GO

/* =====================================================================
   4. KIỂM THỬ BẰNG EXECUTE AS USER
   Mỗi dòng là một câu lệnh chạy dưới quyền một user, trong transaction:
     - Dòng thường: chạy xong ROLLBACK (không để lại dữ liệu).
     - Dòng "GiuLai" (các bước GRANT/REVOKE của phần 4.2): COMMIT để bước sau thấy.
   Thực tế:
     Được     câu lệnh chạy xong
     Bị chặn  lỗi quyền: 229 (đối tượng), 230 (cột), 262, 297, 300 (CSDL),
              4613 (không có quyền cấp lại), 15151, 15247
     Lỗi khác lỗi không phải lỗi quyền (ví dụ lỗi nghiệp vụ 500xx): luôn là SAI
   Câu lệnh SELECT gán vào biến để không in bảng kết quả ra màn hình.
   Riêng sp_BaoCaoDoanhThu vẫn in 3 bảng (rỗng) trước bảng kết quả kiểm thử.

   Số liệu từ file 05: MaSP 33 tồn 6; MaSP 19 = SP005-M08-L; HĐ22 chưa hủy và
   chưa có phiếu đổi trả; KH1 có giỏ đang mua (MaSP 22, 29); MaNCC 1 có sẵn.
   ROLLBACK không trả lại số IDENTITY đã cấp, nên cuối phần này đặt lại
   IDENTITY về giá trị trước khi kiểm thử (hóa đơn tiếp theo vẫn là MaHD 24).
   ===================================================================== */
SET NOCOUNT ON;

DECLARE @Ca TABLE (
    STT        INT IDENTITY(1,1) PRIMARY KEY,
    VaiTro     NVARCHAR(30)   NOT NULL,
    NguoiDung  SYSNAME        NULL,       -- NULL = chạy bằng quyền người chạy file (dbo)
    ThaoTac    NVARCHAR(200)  NOT NULL,
    Lenh       NVARCHAR(MAX)  NOT NULL,
    MongDoi    NVARCHAR(10)   NOT NULL,
    GiuLai     BIT            NOT NULL,
    ThucTe     NVARCHAR(10)   NULL,
    ChiTiet    NVARCHAR(2048) NULL
);

/* ---------- 4.1 Ma trận quyền mục 7.1 ---------- */
INSERT @Ca (VaiTro, NguoiDung, ThaoTac, Lenh, MongDoi, GiuLai) VALUES
-- Admin
(N'Admin',    N'admin.quan',  N'SELECT NhanVien.LuongCoBan',
 N'DECLARE @n DECIMAL(12,0); SELECT @n = MAX(LuongCoBan) FROM dbo.NhanVien;', N'Được', 0),
(N'Admin',    N'admin.quan',  N'UPDATE trực tiếp SanPham.GiaBan (db_owner)',
 N'UPDATE dbo.SanPham SET GiaBan = GiaBan + 1000 WHERE MaSP = 19;', N'Được', 0),

-- Quản lý
(N'Quản lý',  N'quanly.ha',   N'Xem báo cáo: SELECT vw_DoanhThuThang',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.vw_DoanhThuThang;', N'Được', 0),
(N'Quản lý',  N'quanly.ha',   N'EXEC sp_BaoCaoDoanhThu (khoảng ngày không có dữ liệu)',
 N'EXEC dbo.sp_BaoCaoDoanhThu @Tu = ''20000101'', @Den = ''20000101'';', N'Được', 0),
(N'Quản lý',  N'quanly.ha',   N'UPDATE KhuyenMai (tắt mã)',
 N'UPDATE dbo.KhuyenMai SET TrangThai = 0 WHERE MaKM = 1;', N'Được', 0),
(N'Quản lý',  N'quanly.ha',   N'DELETE KhuyenMai (DENY DELETE toàn schema)',
 N'DELETE dbo.KhuyenMai WHERE MaKM = 1;', N'Bị chặn', 0),
(N'Quản lý',  N'quanly.ha',   N'UPDATE NhanVien.HoTen',
 N'UPDATE dbo.NhanVien SET HoTen = HoTen WHERE MaNV = 4;', N'Được', 0),
(N'Quản lý',  N'quanly.ha',   N'UPDATE NhanVien.LuongCoBan (DENY mức cột)',
 N'UPDATE dbo.NhanVien SET LuongCoBan = 1 WHERE MaNV = 4;', N'Bị chặn', 0),
(N'Quản lý',  N'quanly.ha',   N'EXEC sp_HuyHoaDon HĐ22',
 N'EXEC dbo.sp_HuyHoaDon @MaHD = 22, @MaNV = 2;', N'Được', 0),

-- Thu ngân
(N'Thu ngân', N'thungan.anh', N'SELECT vw_TonKho',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.vw_TonKho;', N'Được', 0),
(N'Thu ngân', N'thungan.anh', N'SELECT vw_ChiTietHoaDon (tra cứu HĐ22)',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.vw_ChiTietHoaDon WHERE MaHD = 22;', N'Được', 0),
(N'Thu ngân', N'thungan.anh', N'SELECT KhachHang các cột được cấp (MaKH, HoTen, SĐT, điểm, hạng)',
 N'DECLARE @x NVARCHAR(300); SELECT TOP (1) @x = CONCAT(MaKH, HoTen, SoDienThoai, DiemTichLuy, MaHang) FROM dbo.KhachHang;', N'Được', 0),
(N'Thu ngân', N'thungan.anh', N'SELECT KhachHang.Email (không được cấp cột)',
 N'DECLARE @x VARCHAR(100); SELECT TOP (1) @x = Email FROM dbo.KhachHang;', N'Bị chặn', 0),
(N'Thu ngân', N'thungan.anh', N'SELECT CT_PhieuNhap (giá nhập)',
 N'DECLARE @n DECIMAL(12,0); SELECT @n = MAX(DonGiaNhap) FROM dbo.CT_PhieuNhap;', N'Bị chặn', 0),
(N'Thu ngân', N'thungan.anh', N'SELECT NhanVien',
 N'DECLARE @x NVARCHAR(100); SELECT TOP (1) @x = HoTen FROM dbo.NhanVien;', N'Bị chặn', 0),
(N'Thu ngân', N'thungan.anh', N'UPDATE trực tiếp SanPham.SoLuongTon',
 N'UPDATE dbo.SanPham SET SoLuongTon = 999 WHERE MaSP = 19;', N'Bị chặn', 0),
(N'Thu ngân', N'thungan.anh', N'UPDATE trực tiếp HoaDon (tự hủy HĐ22)',
 N'UPDATE dbo.HoaDon SET TrangThai = ''DAHUY'' WHERE MaHD = 22;', N'Bị chặn', 0),
(N'Thu ngân', N'thungan.anh', N'UPDATE trực tiếp CT_GioHang (sửa dòng hàng của hóa đơn)',
 N'UPDATE dbo.CT_GioHang SET SoLuong = 9 WHERE MaGH = 1;', N'Bị chặn', 0),
(N'Thu ngân', N'thungan.anh', N'EXEC sp_BanHang (khách lẻ, 1 × MaSP 33)',
 N'DECLARE @Ds dbo.KieuDanhSachHang; INSERT @Ds VALUES (33, 1); EXEC dbo.sp_BanHang @MaNV = 4, @DanhSach = @Ds;', N'Được', 0),
(N'Thu ngân', N'thungan.anh', N'EXEC sp_ThemKhachHang',
 N'EXEC dbo.sp_ThemKhachHang @HoTen = N''Khách thử phân quyền'', @SoDienThoai = ''0399999999'';', N'Được', 0),
(N'Thu ngân', N'thungan.anh', N'EXEC sp_HuyHoaDon, truyền mã quản lý @MaNV = 2',
 N'EXEC dbo.sp_HuyHoaDon @MaHD = 22, @MaNV = 2;', N'Bị chặn', 0),

-- Thủ kho
(N'Thủ kho',  N'thukho.nam',  N'UPDATE SanPham.TonToiThieu (cấp mức cột)',
 N'UPDATE dbo.SanPham SET TonToiThieu = 3 WHERE MaSP = 19;', N'Được', 0),
(N'Thủ kho',  N'thukho.nam',  N'UPDATE SanPham.GiaBan (không được cấp cột)',
 N'UPDATE dbo.SanPham SET GiaBan = 1000 WHERE MaSP = 19;', N'Bị chặn', 0),
(N'Thủ kho',  N'thukho.nam',  N'SELECT PhieuNhap',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.PhieuNhap;', N'Được', 0),
(N'Thủ kho',  N'thukho.nam',  N'SELECT HoaDon',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.HoaDon;', N'Bị chặn', 0),
(N'Thủ kho',  N'thukho.nam',  N'SELECT KhachHang',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.KhachHang;', N'Bị chặn', 0),
(N'Thủ kho',  N'thukho.nam',  N'EXEC sp_NhapHang (5 × MaSP 19)',
 N'DECLARE @N dbo.KieuDanhSachNhap; INSERT @N VALUES (19, 5, 1000); EXEC dbo.sp_NhapHang @MaNCC = 1, @MaNV = 8, @DanhSach = @N;', N'Được', 0),
(N'Thủ kho',  N'thukho.nam',  N'EXEC sp_HuyHoaDon',
 N'EXEC dbo.sp_HuyHoaDon @MaHD = 22, @MaNV = 2;', N'Bị chặn', 0),

-- Website
(N'WebApp',   N'web.shop',    N'SELECT vw_TonKho',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.vw_TonKho;', N'Được', 0),
(N'WebApp',   N'web.shop',    N'SELECT KhuyenMai',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.KhuyenMai;', N'Được', 0),
(N'WebApp',   N'web.shop',    N'EXEC sp_ThemVaoGioHang rồi sp_ThanhToanGioHang (KH1)',
 N'EXEC dbo.sp_ThemVaoGioHang @MaKH = 1, @MaSP = 22, @SoLuong = 1; EXEC dbo.sp_ThanhToanGioHang @MaKH = 1, @PhuongThuc = ''VIDIENTU'', @MaGiaoDich = ''ZZTEST-WEB-0001'';', N'Được', 0),
(N'WebApp',   N'web.shop',    N'DELETE trực tiếp CT_GioHang',
 N'DELETE dbo.CT_GioHang WHERE MaGH = 1;', N'Bị chặn', 0),
(N'WebApp',   N'web.shop',    N'SELECT HoaDon.MaGiaoDich',
 N'DECLARE @n INT; SELECT @n = COUNT(MaGiaoDich) FROM dbo.HoaDon;', N'Bị chặn', 0),
(N'WebApp',   N'web.shop',    N'SELECT KhachHang',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.KhachHang;', N'Bị chặn', 0);

/* ---------- 4.2 Ví dụ GRANT / DENY / REVOKE / WITH GRANT OPTION / CASCADE ----------
   Các bước của dbo được COMMIT (GiuLai = 1). Kết thúc phần này quyền quay về
   đúng ma trận 4.1 (cái gì GRANT thêm đều đã REVOKE, cái gì gỡ đều đã đặt lại). */
INSERT @Ca (VaiTro, NguoiDung, ThaoTac, Lenh, MongDoi, GiuLai) VALUES
-- a) GRANT rồi REVOKE
(N'(dbo)',    NULL,           N'a1. GRANT SELECT ON HoaDon TO r_ThuNgan',
 N'GRANT SELECT ON dbo.HoaDon TO r_ThuNgan;', N'Được', 1),
(N'Thu ngân', N'thungan.anh', N'a2. SELECT HoaDon sau GRANT',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.HoaDon;', N'Được', 0),
(N'(dbo)',    NULL,           N'a3. REVOKE SELECT ON HoaDon FROM r_ThuNgan',
 N'REVOKE SELECT ON dbo.HoaDon FROM r_ThuNgan;', N'Được', 1),
(N'Thu ngân', N'thungan.anh', N'a4. SELECT HoaDon sau REVOKE',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.HoaDon;', N'Bị chặn', 0),

-- b) DENY thắng GRANT đến từ role khác (public)
(N'(dbo)',    NULL,           N'b1. GRANT SELECT ON CT_PhieuNhap TO public (mọi user)',
 N'GRANT SELECT ON dbo.CT_PhieuNhap TO public;', N'Được', 1),
(N'Thu ngân', N'thungan.anh', N'b2. SELECT CT_PhieuNhap: DENY của r_ThuNgan thắng GRANT của public',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.CT_PhieuNhap;', N'Bị chặn', 0),
(N'WebApp',   N'web.shop',    N'b3. SELECT CT_PhieuNhap: chỉ có GRANT qua public',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.CT_PhieuNhap;', N'Được', 0),
(N'(dbo)',    NULL,           N'b4. REVOKE SELECT ON CT_PhieuNhap FROM public',
 N'REVOKE SELECT ON dbo.CT_PhieuNhap FROM public;', N'Được', 1),
(N'WebApp',   N'web.shop',    N'b5. SELECT CT_PhieuNhap sau REVOKE',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.CT_PhieuNhap;', N'Bị chặn', 0),

-- c) REVOKE một DENY: chỉ gỡ lệnh cấm, không tự sinh ra quyền
(N'(dbo)',    NULL,           N'c1. REVOKE UPDATE ON SanPham FROM r_ThuNgan (gỡ DENY)',
 N'REVOKE UPDATE ON dbo.SanPham FROM r_ThuNgan;', N'Được', 1),
(N'Thu ngân', N'thungan.anh', N'c2. UPDATE SanPham sau khi gỡ DENY: vẫn chặn vì chưa có GRANT',
 N'UPDATE dbo.SanPham SET TonToiThieu = 3 WHERE MaSP = 19;', N'Bị chặn', 0),
(N'(dbo)',    NULL,           N'c3. DENY UPDATE ON SanPham TO r_ThuNgan (đặt lại như ma trận)',
 N'DENY UPDATE ON dbo.SanPham TO r_ThuNgan;', N'Được', 1),

-- d) WITH GRANT OPTION và REVOKE GRANT OPTION FOR ... CASCADE
(N'(dbo)',    NULL,           N'd1. GRANT SELECT ON vw_DoanhThuThang TO r_QuanLy WITH GRANT OPTION',
 N'GRANT SELECT ON dbo.vw_DoanhThuThang TO r_QuanLy WITH GRANT OPTION;', N'Được', 1),
(N'Quản lý',  N'quanly.ha',   N'd2. Quản lý cấp lại: GRANT SELECT ON vw_DoanhThuThang TO r_ThuKho AS r_QuanLy',
 N'GRANT SELECT ON dbo.vw_DoanhThuThang TO r_ThuKho AS r_QuanLy;', N'Được', 1),
(N'Thu ngân', N'thungan.anh', N'd3. Thu ngân thử cấp lại (không có GRANT OPTION)',
 N'GRANT SELECT ON dbo.vw_DoanhThuThang TO r_WebApp AS r_ThuNgan;', N'Bị chặn', 0),
(N'Thủ kho',  N'thukho.nam',  N'd4. SELECT vw_DoanhThuThang (ownership chaining: DENY SELECT HoaDon không áp dụng)',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.vw_DoanhThuThang;', N'Được', 0),
(N'(dbo)',    NULL,           N'd5. REVOKE GRANT OPTION FOR SELECT ON vw_DoanhThuThang FROM r_QuanLy CASCADE',
 N'REVOKE GRANT OPTION FOR SELECT ON dbo.vw_DoanhThuThang FROM r_QuanLy CASCADE;', N'Được', 1),
(N'Thủ kho',  N'thukho.nam',  N'd6. SELECT vw_DoanhThuThang sau CASCADE: quyền quản lý đã cấp bị thu hồi theo',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.vw_DoanhThuThang;', N'Bị chặn', 0),
(N'Quản lý',  N'quanly.ha',   N'd7. SELECT vw_DoanhThuThang: quản lý vẫn xem được (chỉ mất quyền cấp lại)',
 N'DECLARE @n INT; SELECT @n = COUNT(*) FROM dbo.vw_DoanhThuThang;', N'Được', 0);

/* ---------- Chạy từng dòng ---------- */
DECLARE @Ident TABLE (Bang SYSNAME PRIMARY KEY, GiaTri BIGINT NULL);
INSERT @Ident (Bang, GiaTri)
SELECT t.name, CAST(ic.last_value AS BIGINT)
FROM sys.identity_columns AS ic
JOIN sys.tables AS t ON t.object_id = ic.object_id
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo');

DECLARE @i INT = 1, @Max INT, @User SYSNAME, @Lenh NVARCHAR(MAX), @Giu BIT,
        @So INT, @Msg NVARCHAR(2048), @ThucTe NVARCHAR(10), @ToiLa SYSNAME = USER_NAME(),
        @Sql NVARCHAR(MAX), @SoSai INT;
SELECT @Max = MAX(STT) FROM @Ca;

WHILE @i <= @Max
BEGIN
    SELECT @User = NguoiDung, @Lenh = Lenh, @Giu = GiuLai FROM @Ca WHERE STT = @i;
    SET @Msg = NULL;

    BEGIN TRY
        BEGIN TRANSACTION;
        IF @User IS NOT NULL EXECUTE AS USER = @User;
        EXEC sys.sp_executesql @Lenh;
        IF @User IS NOT NULL REVERT;
        IF @Giu = 1 COMMIT TRANSACTION; ELSE ROLLBACK TRANSACTION;
        SET @ThucTe = N'Được';
    END TRY
    BEGIN CATCH
        SELECT @So = ERROR_NUMBER(), @Msg = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
        IF USER_NAME() <> @ToiLa REVERT;   -- lỗi xảy ra khi đang mạo danh
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @ThucTe = IIF(@So IN (229, 230, 262, 297, 300, 4613, 15151, 15247), N'Bị chặn', N'Lỗi khác');
    END CATCH;

    UPDATE @Ca SET ThucTe = @ThucTe, ChiTiet = @Msg WHERE STT = @i;  -- biến bảng không bị ROLLBACK
    SET @i += 1;
END

/* ---------- Đặt lại IDENTITY về giá trị trước khi kiểm thử ---------- */
SELECT @Sql = STRING_AGG(CAST(N'DBCC CHECKIDENT (N''dbo.' + t.name + N''', RESEED, '
                              + CAST(ISNULL(i.GiaTri, 0) AS NVARCHAR(20)) + N') WITH NO_INFOMSGS;' AS NVARCHAR(MAX)), NCHAR(10))
FROM sys.identity_columns AS ic
JOIN sys.tables AS t ON t.object_id = ic.object_id
JOIN @Ident AS i ON i.Bang = t.name
WHERE ISNULL(CAST(ic.last_value AS BIGINT), -1) <> ISNULL(i.GiaTri, -1);
IF @Sql IS NOT NULL EXEC sys.sp_executesql @Sql;

/* ---------- Kết quả ---------- */
SELECT STT,
       VaiTro                                AS [Vai trò],
       ThaoTac                               AS [Thao tác],
       MongDoi                               AS [Mong đợi],
       ThucTe                                AS [Thực tế],
       IIF(ThucTe = MongDoi, N'Đạt', N'SAI') AS [Đạt/SAI],
       ChiTiet                               AS [Lỗi nhận được]
FROM @Ca
ORDER BY STT;

PRINT CASE CAST(SERVERPROPERTY('IsIntegratedSecurityOnly') AS INT)
          WHEN 1 THEN N'Server đang chỉ bật Windows Authentication: các login SQL đã tạo nhưng chưa đăng nhập được (xem đầu file để bật Mixed Mode).'
          ELSE N'Server đang ở Mixed Mode: có thể đăng nhập bằng các login SQL đã tạo.'
      END;

SELECT @SoSai = COUNT(*) FROM @Ca WHERE ISNULL(ThucTe, N'') <> MongDoi;
IF @SoSai > 0
    THROW 50000, N'Có ca phân quyền SAI, xem bảng kết quả kiểm thử.', 1;
GO

/* =====================================================================
   5. MA TRẬN QUYỀN THỰC TẾ (đọc từ catalog, dùng để đối chiếu mục 7.1)
   ===================================================================== */
SELECT r.name AS VaiTro, m.name AS ThanhVien
FROM sys.database_role_members AS rm
JOIN sys.database_principals   AS r ON r.principal_id = rm.role_principal_id
JOIN sys.database_principals   AS m ON m.principal_id = rm.member_principal_id
WHERE r.name LIKE N'r[_]%' OR m.name = N'r_Admin'
ORDER BY r.name, m.name;

SELECT pr.name                                   AS VaiTro,
       pe.state_desc                             AS Loai,      -- GRANT | DENY | GRANT_WITH_GRANT_OPTION
       pe.permission_name                        AS Quyen,
       CASE pe.class
            WHEN 3 THEN N'SCHEMA::' + SCHEMA_NAME(pe.major_id)
            WHEN 6 THEN N'TYPE::'   + TYPE_NAME(pe.major_id)
            ELSE OBJECT_NAME(pe.major_id)
       END                                       AS DoiTuong,
       COL_NAME(pe.major_id, pe.minor_id)        AS Cot        -- NULL = cả bảng
FROM sys.database_permissions AS pe
JOIN sys.database_principals  AS pr ON pr.principal_id = pe.grantee_principal_id
WHERE pr.name LIKE N'r[_]%'
ORDER BY pr.name, DoiTuong, Cot, pe.state_desc, pe.permission_name;
GO
