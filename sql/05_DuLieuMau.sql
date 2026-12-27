/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 05: Dữ liệu mẫu (mục 3)
   Chạy sau file 04, trên CSDL vừa tạo bằng file 01 (còn trống).
   Muốn nạp lại: chạy lại 01 -> 02 -> 03 -> 04 -> 05.

   Cách nạp
   - Bảng danh mục (vai trò, nhân viên, hạng, danh mục, thương hiệu, màu,
     size, sản phẩm, nhà cung cấp, khuyến mãi): INSERT trực tiếp, ghi rõ khóa
     (IDENTITY_INSERT) để các số tham chiếu cố định. Mỗi màu × size là một sản
     phẩm; 42 sản phẩm thuộc 13 mẫu (cùng TenSP, cùng thương hiệu):
     MaSP 19 = SP005-M08-L (Bomber Xanh rêu L, mục 5.1),
     MaSP 40 = SP012-M02-FREE (Túi tote da Đen, mục 5.4).
     SKU = SP{số mẫu:000}-M{MaMau:00}-{TenKichCo}.
   - Khách hàng, phiếu nhập, hóa đơn, đổi trả, hủy hóa đơn, đổi giá: gọi
     procedure. Tồn kho, TongTien, TongTienHoan, đơn giá dòng giỏ, điểm, hạng,
     lượt khuyến mãi, LichSuGia đều do procedure và trigger tự tính, không ghi tay.
   - Mọi hóa đơn đều có giỏ:
       tại quầy: sp_BanHang với @DanhSach tự tạo giỏ DANGLAP rồi chốt;
       online:   ghi giỏ DANGMUA + dòng giỏ (ngày trong quá khứ) rồi gọi
                 sp_BanHang @MaGH (chính là bước 2-5 của sp_ThanhToanGioHang,
                 procedure đó luôn lấy giờ hiện tại nên không dùng cho đơn cũ).
     Giỏ đang mua thì nạp bằng sp_ThemVaoGioHang (thời điểm hiện tại).
   - LichSuGia.NgayThayDoi mặc định là giờ chạy script; sau mỗi lần đổi giá
     sửa lại về ngày đổi giá trong dòng thời gian mẫu.
   - Toàn bộ nạp trong MỘT transaction: lỗi ở đâu thì ROLLBACK hết, các
     phần kiểm tra phía sau không chạy (SET NOEXEC ON).

   Số dòng (khớp bảng ở mục 3)
     VaiTro 10        NhanVien 12      HangThanhVien 10   KhachHang 12
     DanhMuc 14       ThuongHieu 10    MauSac 12          KichCo 12
     SanPham 42       LichSuGia 11     NhaCungCap 10
     PhieuNhap 13     CT_PhieuNhap 42  KhuyenMai 10
     GioHang 28 (23 đã thành hóa đơn, 2 bỏ dở, 3 đang mua)   CT_GioHang 53
     HoaDon 23 (10 tại quầy, 13 online)   PhieuDoiTra 10   CT_DoiTra 10
   Thanh toán là hai cột của HoaDon (PhuongThuc, MaGiaoDich), không có bảng riêng.
   Dòng hàng của hóa đơn là CT_GioHang của giỏ (không có bảng chi tiết hóa đơn).

   Số liệu được file 06, 07 và báo cáo dùng lại
     HĐ5   2 × 329.000 = 658.000 - FREESHIP30 30.000 - hạng Thân thiết
           0,5% × 628.000 (3.140 -> 3.000) = 625.000đ, khách được 62 điểm
     SP010-M09-S (MaSP 33, Đầm hoa nhí Hồng pastel S): tồn 6 (ca 1, ca 12)
     HE2026 hết hạn 31/08/2026 (ca 2)
     KH3 có 63 điểm (ca 3)
     HĐ23 (24/11/2026, tại quầy) có cả đầm MaSP 33 và túi MaSP 40 (ca 6b)
     HĐ22 có đầm MaSP 33 và sơ mi MaSP 12 (ca 4, ca 6: đổi đầm sang túi)
     HĐ14, HĐ19 đã hủy (ca 7: hủy lại hóa đơn đã hủy)
     KH4, KH6 không có giỏ đang mua (mục 5.4 tự tạo giỏ cho hai khách này)
     VaiTro có N'Quản lý' và N'Admin' (sp_HuyHoaDon)

   Dòng thời gian (shop khai trương 02/05/2026)
     25/04 - 01/05  PN1 - PN11  nhập 11 mẫu đầu tiên
     HĐ1  02/05 quầy  khách lẻ  KHAITRUONG         HĐ13 28/07 online KH8  HE2026
     HĐ2  03/05 quầy  KH1       KHAITRUONG         HĐ14 10/08 quầy   KH9  HE2026  (hủy 11/08)
     HĐ3  04/05 online KH2                          HĐ15 22/08 quầy   khách lẻ BACKTOSCHOOL
     HĐ4  06/05 quầy  KH3                          01/09 Polo -15%, Short kaki -20%
     HĐ5  08/05 online KH1       FREESHIP30         HĐ16 05/09 online  KH8  THU2026
     HĐ6  20/05 online KH4                         20/09 PN12 nhập Bomber
     HĐ7  05/06 quầy  khách lẻ  HE2026             HĐ17 25/09 online  KH10 THU2026
     HĐ8  12/06 online KH5       HE2026             30/09 thu ngân MaNV 7 nghỉ việc (TR8)
     HĐ9  18/06 online KH6      HE2026             05/10 PN13 nhập Áo len
     HĐ10 25/06 online KH2                          HĐ18 10/10 online KH4  THU2026 + 20 điểm
     HĐ11 05/07 quầy  KH7       HE2026             15/10 đổi giá MaSP 12
     HĐ12 15/07 quầy  KH1       50 điểm            HĐ19 20/10 quầy   KH5  THU2026 (hủy 21/10)
                                                   01/11 Áo len +10%
     HĐ20, HĐ21 11/11 online KH2, KH11 FLASH1111 (dùng hết 2 lượt)
     20/11 đổi giá MaSP 40;  HĐ22 20/11 online KH9 FREESHIP30
     HĐ23 24/11 quầy  KH1       FREESHIP30 + 200 điểm
     10 phiếu đổi trả (4 TRA, 6 DOI), mỗi phiếu một dòng, trong vòng 30 ngày.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;   -- bắt buộc khi ghi vào bảng có filtered index
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   0. ĐIỀU KIỆN CHẠY: đủ 8 trigger và CSDL còn trống
   Không đạt thì báo lỗi và bỏ qua phần còn lại của file (SET NOEXEC ON).
   ===================================================================== */
IF (SELECT COUNT(*) FROM sys.triggers WHERE parent_class = 1) < 11
BEGIN
    RAISERROR(N'Chưa có đủ 11 trigger: chạy file 04 trước file 05.', 16, 1);
    SET NOEXEC ON;
END
ELSE IF EXISTS (SELECT 1
                FROM sys.partitions AS p
                JOIN sys.tables     AS t ON t.object_id = p.object_id
                WHERE t.is_ms_shipped = 0 AND p.index_id IN (0, 1) AND p.rows > 0)
BEGIN
    RAISERROR(N'CSDL đã có dữ liệu. Muốn nạp lại dữ liệu mẫu thì chạy lại từ file 01 đến file 05.', 16, 1);
    SET NOEXEC ON;
END
GO

/* =====================================================================
   1-3. NẠP DỮ LIỆU (một transaction)
   ===================================================================== */
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Ds    dbo.KieuDanhSachHang,
        @Nhap  dbo.KieuDanhSachNhap,
        @DT    dbo.KieuDanhSachDoiTra,
        @HD    INT, @PN INT, @PDT INT, @GH INT, @KH INT, @LS INT,
        @Loi   NVARCHAR(2048);

BEGIN TRY
    BEGIN TRANSACTION;

    /* =================================================================
       1. BẢNG DANH MỤC (INSERT trực tiếp)
       ================================================================= */

    -- 1.1 Vai trò (sp_HuyHoaDon cần đúng tên N'Quản lý' và N'Admin')
    SET IDENTITY_INSERT dbo.VaiTro ON;
    INSERT dbo.VaiTro (MaVaiTro, TenVaiTro, MoTa) VALUES
        (1,  N'Admin',               N'Quản trị hệ thống, tài khoản, phân quyền, sao lưu'),
        (2,  N'Quản lý',             N'Quản lý sản phẩm, giá, khuyến mãi; duyệt hủy hóa đơn; xem báo cáo'),
        (3,  N'Thu ngân',            N'Lập hóa đơn, áp mã khuyến mãi, tích/trừ điểm, đổi trả'),
        (4,  N'Thủ kho',             N'Lập phiếu nhập, quản lý nhà cung cấp, theo dõi tồn kho'),
        (5,  N'Kế toán',             N'Đối soát thanh toán, doanh thu'),
        (6,  N'Chăm sóc khách hàng', N'Xử lý đơn online, đổi trả đơn online'),
        (7,  N'Marketing',           N'Lên chương trình khuyến mãi'),
        (8,  N'Nhân viên tư vấn',    N'Tư vấn tại quầy, không thu tiền'),
        (9,  N'Bảo vệ',              N'Trông xe, an ninh cửa hàng'),
        (10, N'Giao hàng',           N'Giao đơn online');
    SET IDENTITY_INSERT dbo.VaiTro OFF;

    -- 1.2 Nhân viên (đủ 18 tuổi lúc vào làm; Email NULL được nhiều dòng nhờ filtered index)
    SET IDENTITY_INSERT dbo.NhanVien ON;
    INSERT dbo.NhanVien (MaNV, HoTen, NgaySinh, GioiTinh, SoDienThoai, Email, TenDangNhap,
                         NgayVaoLam, LuongCoBan, MaVaiTro, TrangThai) VALUES
        (1,  N'Nguyễn Minh Quân', '1988-03-12', N'Nam', '0901234501', 'quan.nm@thoitrang.example',   'Admin',     '2026-03-01', 18000000, 1,  1),
        (2,  N'Trần Thị Thu Hà',  '1990-07-25', N'Nữ',  '0901234502', 'ha.ttt@thoitrang.example',    'QuanLy1',      '2026-03-01', 15000000, 2,  1),
        (3,  N'Lê Hoàng Phúc',    '1992-11-02', N'Nam', '0901234503', 'phuc.lh@thoitrang.example',   'QuanLy2',    '2026-03-15', 12000000, 2,  1),
        (4,  N'Phạm Ngọc Ánh',    '2000-01-19', N'Nữ',  '0901234504', 'anh.pn@thoitrang.example',    'ThuNgan1',    '2026-04-01',  7000000, 3,  1),
        (5,  N'Võ Thanh Tùng',    '1999-05-30', N'Nam', '0901234505', NULL,                          'ThuNgan2',   '2026-04-01',  7000000, 3,  1),
        (6,  N'Đặng Mỹ Linh',     '2001-09-09', N'Nữ',  '0901234506', 'linh.dm@thoitrang.example',   'ThuNgan3',   '2026-04-10',  6500000, 3,  1),
        (7,  N'Bùi Quốc Bảo',     '2003-12-15', N'Nam', '0901234507', NULL,                          'ThuNgan4',    '2026-04-10',  6500000, 3,  1),
        (8,  N'Hoàng Văn Nam',    '1995-02-14', N'Nam', '0901234508', 'nam.hv@thoitrang.example',    'ThuKho1',     '2026-03-20',  8000000, 4,  1),
        (9,  N'Ngô Thị Kim Chi',  '1997-06-06', N'Nữ',  '0901234509', 'chi.ntk@thoitrang.example',   'ThuKho2',     '2026-04-01',  7500000, 4,  1),
        (10, N'Đỗ Thùy Dung',     '1993-08-21', N'Nữ',  '0901234510', 'dung.dt@thoitrang.example',   'KeToan',    '2026-03-01', 10000000, 5,  1),
        (11, N'Huỳnh Gia Hân',    '2002-04-04', N'Nữ',  '0901234511', NULL,                          'CSKH',       '2026-04-15',  6500000, 6,  1),
        (12, N'Trương Đức Anh',   '1998-10-10', N'Nam', '0901234512', 'anh.td@thoitrang.example',    'Marketing',     '2026-05-01',  9000000, 7,  1);
    SET IDENTITY_INSERT dbo.NhanVien OFF;

    -- 1.3 Hạng thành viên (QT11): 10 hạng từ Thường đến VIP; MaHang 1 = Thường là DEFAULT của KhachHang
    SET IDENTITY_INSERT dbo.HangThanhVien ON;
    INSERT dbo.HangThanhVien (MaHang, TenHang, ChiTieuToiThieu, TyLeGiam) VALUES
        (1,  N'Thường',              0, 0.00),
        (2,  N'Thân thiết',    1000000, 0.50),
        (3,  N'Đồng',          3000000, 1.00),
        (4,  N'Bạc',           5000000, 1.50),
        (5,  N'Vàng',         10000000, 2.00),
        (6,  N'Bạch kim',     20000000, 3.00),
        (7,  N'Ruby',         35000000, 4.00),
        (8,  N'Sapphire',     50000000, 5.00),
        (9,  N'Kim cương',    75000000, 6.00),
        (10, N'VIP',         100000000, 8.00);
    SET IDENTITY_INSERT dbo.HangThanhVien OFF;

    -- 1.4 Danh mục: 4 gốc rồi 10 con (khóa ngoại tự tham chiếu, cha phải có trước)
    SET IDENTITY_INSERT dbo.DanhMuc ON;
    INSERT dbo.DanhMuc (MaDM, TenDM, MaDMCha) VALUES
        (1, N'Áo', NULL), (2, N'Quần', NULL), (3, N'Đầm váy', NULL), (4, N'Phụ kiện', NULL);
    INSERT dbo.DanhMuc (MaDM, TenDM, MaDMCha) VALUES
        (5,  N'Áo thun',    1), (6,  N'Áo sơ mi',   1), (7,  N'Áo khoác', 1), (8, N'Áo len', 1),
        (9,  N'Quần jeans', 2), (10, N'Quần short', 2), (11, N'Quần tây', 2),
        (12, N'Đầm liền',   3), (13, N'Chân váy',   3),
        (14, N'Túi xách',   4);
    SET IDENTITY_INSERT dbo.DanhMuc OFF;

    -- 1.5 Thương hiệu (MaTH 10 chưa có sản phẩm)
    SET IDENTITY_INSERT dbo.ThuongHieu ON;
    INSERT dbo.ThuongHieu (MaTH, TenTH, QuocGia) VALUES
        (1, N'Mộc Basic',       N'Việt Nam'),
        (2, N'Saigon Denim',    N'Việt Nam'),
        (3, N'Hà Thành Tailor', N'Việt Nam'),
        (4, N'Lụa Việt',        N'Việt Nam'),
        (5, N'Urban Nomad',     N'Hàn Quốc'),
        (6, N'Bông Studio',     N'Việt Nam'),
        (7, N'North Peak',      N'Mỹ'),
        (8, N'Gạo Lab',         N'Việt Nam'),
        (9, N'Mây Leather',     N'Việt Nam'),
        (10, N'Kite Kids',      N'Thái Lan');
    SET IDENTITY_INSERT dbo.ThuongHieu OFF;

    -- 1.6 Màu sắc (mã màu trong SKU là MaMau 2 chữ số: M08 = Xanh rêu)
    SET IDENTITY_INSERT dbo.MauSac ON;
    INSERT dbo.MauSac (MaMau, TenMau, MaHex) VALUES
        (1,  N'Trắng',        '#FFFFFF'),
        (2,  N'Đen',          '#000000'),
        (3,  N'Xám',          '#808080'),
        (4,  N'Xanh navy',    '#1F2A44'),
        (5,  N'Đỏ đô',        '#7B1E2B'),
        (6,  N'Be',           '#D8C3A5'),
        (7,  N'Xanh dương',   '#2E86C1'),
        (8,  N'Xanh rêu',     '#556B2F'),
        (9,  N'Hồng pastel',  '#F4C2C2'),
        (10, N'Nâu',          '#6F4E37'),
        (11, N'Vàng mù tạt',  '#D4A017'),
        (12, N'Xanh jean',    '#5D7FA3');
    SET IDENTITY_INSERT dbo.MauSac OFF;

    -- 1.7 Kích cỡ: size chữ, size số (quần) và FREE (phụ kiện)
    SET IDENTITY_INSERT dbo.KichCo ON;
    INSERT dbo.KichCo (MaKichCo, TenKichCo, ThuTu) VALUES
        (1, 'XS', 1), (2, 'S', 2), (3, 'M', 3), (4, 'L', 4), (5, 'XL', 5), (6, 'XXL', 6),
        (7, '28', 7), (8, '29', 8), (9, '30', 9), (10, '31', 10), (11, '32', 11),
        (12, 'FREE', 12);
    SET IDENTITY_INSERT dbo.KichCo OFF;

    -- 1.8 Sản phẩm: mỗi màu × size một mã. Thông tin chung của mẫu (tên, danh mục,
    -- thương hiệu, chất liệu, đối tượng, mô tả) ghi một lần ở bảng m rồi chép cho
    -- mọi màu/size của mẫu (phụ thuộc bắc cầu TenSP -> ..., mục 2.4).
    -- Tồn = 0, chỉ tăng qua phiếu nhập (TR2).
    SET IDENTITY_INSERT dbo.SanPham ON;
    INSERT dbo.SanPham (MaSP, SKU, TenSP, MaDM, MaTH, MaMau, MaKichCo, ChatLieu, DoiTuong, MoTa,
                        GiaBan, SoLuongTon, TonToiThieu, TrangThai, NgayTao)
    SELECT sp.MaSP, sp.SKU, m.TenSP, m.MaDM, m.MaTH, sp.MaMau, sp.MaKichCo, m.ChatLieu, m.DoiTuong, m.MoTa,
           sp.GiaBan, 0, sp.TonToiThieu, 1, m.NgayTao
    FROM (VALUES
        -- Mẫu 1 Áo thun cổ tròn Basic
        (1,  1, 1,  2,  'SP001-M01-S',    219000, 5),
        (2,  1, 1,  3,  'SP001-M01-M',    219000, 5),
        (3,  1, 1,  4,  'SP001-M01-L',    219000, 5),
        (4,  1, 2,  2,  'SP001-M02-S',    219000, 5),
        (5,  1, 2,  3,  'SP001-M02-M',    219000, 5),
        (6,  1, 2,  4,  'SP001-M02-L',    219000, 5),
        -- Mẫu 2 Áo polo Pique
        (7,  2, 4,  3,  'SP002-M04-M',    329000, 5),
        (8,  2, 4,  4,  'SP002-M04-L',    329000, 5),
        (9,  2, 1,  3,  'SP002-M01-M',    329000, 5),
        -- Mẫu 3 Áo sơ mi Oxford
        (10, 3, 1,  3,  'SP003-M01-M',    459000, 5),
        (11, 3, 1,  4,  'SP003-M01-L',    459000, 5),
        (12, 3, 7,  3,  'SP003-M07-M',    459000, 5),
        -- Mẫu 4 Áo sơ mi lụa tay phồng
        (13, 4, 1,  2,  'SP004-M01-S',    529000, 3),
        (14, 4, 6,  2,  'SP004-M06-S',    529000, 3),
        (15, 4, 6,  3,  'SP004-M06-M',    529000, 3),
        -- Mẫu 5 Áo khoác Bomber (MaSP 19 = Xanh rêu L, mục 5.1)
        (16, 5, 2,  3,  'SP005-M02-M',    890000, 2),
        (17, 5, 2,  4,  'SP005-M02-L',    890000, 2),
        (18, 5, 8,  3,  'SP005-M08-M',    890000, 2),
        (19, 5, 8,  4,  'SP005-M08-L',    890000, 2),
        -- Mẫu 6 Áo len cổ lọ
        (20, 6, 6,  2,  'SP006-M06-S',    399000, 5),
        (21, 6, 6,  3,  'SP006-M06-M',    399000, 5),
        (22, 6, 10, 3,  'SP006-M10-M',    399000, 5),
        -- Mẫu 7 Quần jeans Slim fit
        (23, 7, 12, 8,  'SP007-M12-29',   599000, 3),
        (24, 7, 12, 9,  'SP007-M12-30',   599000, 3),
        (25, 7, 12, 10, 'SP007-M12-31',   599000, 3),
        (26, 7, 2,  9,  'SP007-M02-30',   599000, 3),
        -- Mẫu 8 Quần jeans ống rộng
        (27, 8, 12, 7,  'SP008-M12-28',   549000, 3),
        (28, 8, 12, 8,  'SP008-M12-29',   549000, 3),
        (29, 8, 2,  7,  'SP008-M02-28',   549000, 3),
        -- Mẫu 9 Quần short kaki
        (30, 9, 6,  3,  'SP009-M06-M',    279000, 5),
        (31, 9, 6,  4,  'SP009-M06-L',    279000, 5),
        (32, 9, 4,  4,  'SP009-M04-L',    279000, 5),
        -- Mẫu 10 Đầm hoa nhí (MaSP 33 = SP010-M09-S, file 06 ca 1, ca 12)
        (33, 10, 9, 2,  'SP010-M09-S',    649000, 5),
        (34, 10, 9, 3,  'SP010-M09-M',    649000, 5),
        (35, 10, 1, 3,  'SP010-M01-M',    649000, 5),
        -- Mẫu 11 Chân váy chữ A
        (36, 11, 2, 2,  'SP011-M02-S',    359000, 5),
        (37, 11, 2, 3,  'SP011-M02-M',    359000, 5),
        (38, 11, 6, 3,  'SP011-M06-M',    359000, 5),
        -- Mẫu 12 Túi tote da (MaSP 40 = Đen, mục 5.4)
        (39, 12, 10, 12, 'SP012-M10-FREE', 790000, 2),
        (40, 12, 2,  12, 'SP012-M02-FREE', 790000, 2),
        -- Mẫu 13 Quần tây âu
        (41, 13, 2,  9,  'SP013-M02-30',   499000, 2),
        (42, 13, 3,  10, 'SP013-M03-31',   499000, 2)
    ) AS sp (MaSP, Mau, MaMau, MaKichCo, SKU, GiaBan, TonToiThieu)
    JOIN (VALUES
        (1,  N'Áo thun cổ tròn Basic',  5,  1, N'Cotton 100%',        N'Unisex', N'Form regular, cổ bo gân',          CAST('2026-04-20T09:00:00' AS DATETIME2(0))),
        (2,  N'Áo polo Pique',          5,  1, N'Cotton cá sấu',      N'Nam',    N'Cổ bẻ, 2 khuy',                    '2026-04-20T09:00:00'),
        (3,  N'Áo sơ mi Oxford',        6,  3, N'Cotton Oxford',      N'Nam',    N'Tay dài, cổ button-down',          '2026-04-20T09:00:00'),
        (4,  N'Áo sơ mi lụa tay phồng', 6,  4, N'Lụa tơ tằm',         N'Nữ',     N'Tay phồng, cổ đức',                '2026-04-20T09:00:00'),
        (5,  N'Áo khoác Bomber',        7,  5, N'Kaki dù',            N'Unisex', N'Lót dù, bo gấu',                   '2026-09-15T09:00:00'),
        (6,  N'Áo len cổ lọ',           8,  6, N'Len lông cừu pha',   N'Nữ',     N'Dệt kim, cổ lọ',                   '2026-10-01T09:00:00'),
        (7,  N'Quần jeans Slim fit',    9,  2, N'Denim co giãn',      N'Nam',    N'Ống côn, wash nhẹ',                '2026-04-20T09:00:00'),
        (8,  N'Quần jeans ống rộng',    9,  2, N'Denim',              N'Nữ',     N'Lưng cao, ống suông rộng',         '2026-04-20T09:00:00'),
        (9,  N'Quần short kaki',        10, 7, N'Kaki cotton',        N'Nam',    N'Dài trên gối',                     '2026-04-20T09:00:00'),
        (10, N'Đầm hoa nhí',            12, 6, N'Voan',               N'Nữ',     N'Dáng xòe, dài qua gối',            '2026-04-20T09:00:00'),
        (11, N'Chân váy chữ A',         13, 8, N'Tuyết mưa',          N'Nữ',     N'Lưng cao, dài ngang gối',          '2026-04-20T09:00:00'),
        (12, N'Túi tote da',            14, 9, N'Da bò thật',         N'Nữ',     N'Quai vai, có ngăn khóa kéo',       '2026-04-20T09:00:00'),
        (13, N'Quần tây âu',            11, 3, N'Polyester pha len',  N'Nam',    N'Ống đứng, ly trước',               '2026-04-20T09:00:00')
    ) AS m (Mau, TenSP, MaDM, MaTH, ChatLieu, DoiTuong, MoTa, NgayTao) ON m.Mau = sp.Mau;
    SET IDENTITY_INSERT dbo.SanPham OFF;

    -- 1.10 Nhà cung cấp
    SET IDENTITY_INSERT dbo.NhaCungCap ON;
    INSERT dbo.NhaCungCap (MaNCC, TenNCC, SoDienThoai, Email, DiaChi, MaSoThue) VALUES
        (1,  N'Công ty TNHH Dệt may Phương Nam',    '02838123401', 'kinhdoanh@phuongnam.example', N'KCN Tân Bình, TP.HCM',      '0301234561'),
        (2,  N'Công ty CP Denim Sài Gòn',           '02838123402', 'sales@denimsg.example',       N'Q. Bình Tân, TP.HCM',       '0301234562'),
        (3,  N'Xưởng may Hà Thành',                 '02438123403', NULL,                          N'Q. Hoàng Mai, Hà Nội',      '0101234563'),
        (4,  N'Công ty TNHH Lụa Bảo Lộc',           '02633123404', 'lua@baoloc.example',          N'TP. Bảo Lộc, Lâm Đồng',     '5801234564'),
        (5,  N'Công ty TNHH Thời trang Hoa Mai',    '02838123405', 'order@hoamai.example',        N'Q. 6, TP.HCM',              '0301234565'),
        (6,  N'Xưởng may Kaki Bình Dương',          '02743123406', NULL,                          N'TP. Thuận An, Bình Dương',  '3701234566'),
        (7,  N'Công ty TNHH Đồ da Mây',             '02838123407', 'mayleather@da.example',       N'Q. 11, TP.HCM',             '0301234567'),
        (8,  N'Công ty CP May Tiến Phát',           '02838123408', 'tienphat@may.example',        N'Q. Gò Vấp, TP.HCM',         '0301234568'),
        (9,  N'Công ty TNHH Urban Nomad Việt Nam',  '02838123409', 'vn@urbannomad.example',       N'Q. 1, TP.HCM',              '0301234569'),
        (10, N'Công ty TNHH Len Đà Lạt',            '02633123410', 'len@dalat.example',           N'TP. Đà Lạt, Lâm Đồng',      '5801234570');
    SET IDENTITY_INSERT dbo.NhaCungCap OFF;

    -- 1.11 Khuyến mãi (NgayKetThuc ghi tới 23:59:59 để cả ngày cuối còn hiệu lực).
    -- SoLuotDaDung = 0: sp_BanHang tự cộng, TR7 tự trả lại khi hủy hóa đơn.
    -- Tại thời điểm 26/11/2026: KHAITRUONG, HE2026, BACKTOSCHOOL, THU2026, FLASH1111 hết hạn;
    -- FLASH1111 còn hết lượt (2/2); BLACKFRIDAY, NOEL2026, TET2027 chưa bắt đầu; THANHVIEN10 đang tắt.
    SET IDENTITY_INSERT dbo.KhuyenMai ON;
    INSERT dbo.KhuyenMai (MaKM, MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa,
                          NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai) VALUES
        (1,  'KHAITRUONG',   N'Khai trương giảm 50.000đ',             'SOTIEN',   50000,  400000,  NULL,   '2026-05-01T00:00:00', '2026-05-31T23:59:59', 300,  0, 1),
        (2,  'FREESHIP30',   N'Giảm 30.000đ (bù phí ship)',           'SOTIEN',   30000,  500000,  NULL,   '2026-05-01T00:00:00', '2026-12-31T23:59:59', 500,  0, 1),
        (3,  'HE2026',       N'Hè 2026 giảm 15%, tối đa 100.000đ',    'PHANTRAM', 15,     300000,  100000, '2026-06-01T00:00:00', '2026-08-31T23:59:59', 200,  0, 1),
        (4,  'BACKTOSCHOOL', N'Tựu trường giảm 10%, tối đa 80.000đ',  'PHANTRAM', 10,     500000,  80000,  '2026-08-15T00:00:00', '2026-09-15T23:59:59', 100,  0, 1),
        (5,  'THU2026',      N'Thu 2026 giảm 12%, tối đa 120.000đ',   'PHANTRAM', 12,     600000,  120000, '2026-09-01T00:00:00', '2026-10-31T23:59:59', 200,  0, 1),
        (6,  'FLASH1111',    N'Flash sale 11/11 giảm 25% (2 suất)',   'PHANTRAM', 25,     500000,  150000, '2026-11-11T00:00:00', '2026-11-11T23:59:59', 2,    0, 1),
        (7,  'BLACKFRIDAY',  N'Black Friday giảm 20%, tối đa 200.000đ','PHANTRAM', 20,    800000,  200000, '2026-11-27T00:00:00', '2026-11-30T23:59:59', 300,  0, 1),
        (8,  'NOEL2026',     N'Giáng sinh giảm 80.000đ',              'SOTIEN',   80000,  700000,  NULL,   '2026-12-15T00:00:00', '2026-12-25T23:59:59', 200,  0, 1),
        (9,  'TET2027',      N'Tết 2027 giảm 100.000đ',               'SOTIEN',   100000, 1000000, NULL,   '2027-01-20T00:00:00', '2027-02-10T23:59:59', 200,  0, 1),
        (10, 'THANHVIEN10',  N'Thành viên giảm 10% (tạm ngưng)',      'PHANTRAM', 10,     0,       50000,  '2026-05-01T00:00:00', '2026-12-31T23:59:59', 1000, 0, 0);
    SET IDENTITY_INSERT dbo.KhuyenMai OFF;

    /* =================================================================
       2. KHÁCH HÀNG: qua sp_ThemKhachHang (TR4 xếp hạng Thường)
       KH12 đăng ký nhưng chưa mua lần nào (vw_KhachHangThanhVien: SoLanMua = 0).
       ================================================================= */
    EXEC dbo.sp_ThemKhachHang N'Nguyễn Thị Mai',   '0938100001', 'mai.nguyen@mail.example',  '1995-03-08', N'Nữ',  N'Q. 1, TP.HCM',          '2026-05-01', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Trần Văn Hùng',    '0938100002', NULL,                       '1988-11-20', N'Nam', N'Q. 3, TP.HCM',          '2026-05-02', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Lê Thu Trang',     '0938100003', 'trang.le@mail.example',    '1999-07-14', N'Nữ',  N'Q. Bình Thạnh, TP.HCM', '2026-05-04', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Phạm Gia Huy',     '0938100004', 'huy.pham@mail.example',    '2001-01-30', N'Nam', N'TP. Thủ Đức, TP.HCM',   '2026-05-15', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Hoàng Minh Châu',  '0938100005', NULL,                       '1993-09-02', N'Nữ',  N'Q. 7, TP.HCM',          '2026-06-01', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Vũ Ngọc Lan',      '0938100006', 'lan.vu@mail.example',      '1997-12-25', N'Nữ',  N'Q. 10, TP.HCM',         '2026-06-10', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Đỗ Quang Vinh',    '0938100007', NULL,                       '1985-04-18', N'Nam', N'Q. Phú Nhuận, TP.HCM',  '2026-07-01', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Bùi Khánh Linh',   '0938100008', 'linh.bui@mail.example',    '2000-06-06', N'Nữ',  N'Q. Gò Vấp, TP.HCM',     '2026-07-20', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Ngô Thanh Tâm',    '0938100009', NULL,                       '1990-10-10', N'Nam', N'Q. Tân Bình, TP.HCM',   '2026-08-05', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Đặng Hải Yến',     '0938100010', 'yen.dang@mail.example',    '1996-02-12', N'Nữ',  N'Q. 5, TP.HCM',          '2026-09-12', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Lý Bảo Ngọc',      '0938100011', 'ngoc.ly@mail.example',     '2002-08-08', N'Nữ',  N'Q. Tân Phú, TP.HCM',    '2026-10-03', @KH OUTPUT;
    EXEC dbo.sp_ThemKhachHang N'Mai Anh Tuấn',     '0938100012', NULL,                       '1992-05-05', N'Nam', N'Q. 12, TP.HCM',         '2026-11-02', @KH OUTPUT;

    /* =================================================================
       3. NGHIỆP VỤ THEO DÒNG THỜI GIAN (qua procedure, trigger tự tính)
       ================================================================= */

    /* ---------- Nhập hàng trước khai trương: PN1 - PN11 (TR2 cộng tồn) ---------- */
    DELETE @Nhap; INSERT @Nhap VALUES (1, 20, 95000), (2, 25, 95000), (3, 20, 95000), (4, 20, 95000), (5, 25, 95000), (6, 20, 95000);
    EXEC dbo.sp_NhapHang 1, 8, @Nhap, N'Áo thun Basic, đợt đầu',          '2026-04-25T09:00:00', @PN OUTPUT;   -- PN1
    DELETE @Nhap; INSERT @Nhap VALUES (7, 15, 150000), (8, 15, 150000), (9, 12, 150000);
    EXEC dbo.sp_NhapHang 1, 8, @Nhap, N'Áo polo, đợt đầu',                '2026-04-25T14:00:00', @PN OUTPUT;   -- PN2
    DELETE @Nhap; INSERT @Nhap VALUES (23, 10, 270000), (24, 12, 270000), (25, 10, 270000), (26, 8, 270000);
    EXEC dbo.sp_NhapHang 2, 8, @Nhap, N'Jeans slim fit',                  '2026-04-26T09:30:00', @PN OUTPUT;   -- PN3
    DELETE @Nhap; INSERT @Nhap VALUES (27, 10, 250000), (28, 10, 250000), (29, 8, 250000);
    EXEC dbo.sp_NhapHang 2, 8, @Nhap, N'Jeans ống rộng',                  '2026-04-26T10:30:00', @PN OUTPUT;   -- PN4
    DELETE @Nhap; INSERT @Nhap VALUES (10, 10, 210000), (11, 10, 210000), (12, 5, 210000);
    EXEC dbo.sp_NhapHang 3, 9, @Nhap, N'Sơ mi Oxford',                    '2026-04-27T09:00:00', @PN OUTPUT;   -- PN5
    DELETE @Nhap; INSERT @Nhap VALUES (13, 2, 240000), (14, 4, 240000), (15, 8, 240000);
    EXEC dbo.sp_NhapHang 4, 9, @Nhap, N'Sơ mi lụa, hàng giới hạn',        '2026-04-28T09:00:00', @PN OUTPUT;   -- PN6
    DELETE @Nhap; INSERT @Nhap VALUES (33, 11, 290000), (34, 10, 290000), (35, 8, 290000);
    EXEC dbo.sp_NhapHang 5, 9, @Nhap, N'Đầm hoa nhí',                     '2026-04-28T15:00:00', @PN OUTPUT;   -- PN7
    DELETE @Nhap; INSERT @Nhap VALUES (36, 10, 160000), (37, 10, 160000), (38, 5, 160000);
    EXEC dbo.sp_NhapHang 4, 9, @Nhap, N'Chân váy chữ A',                  '2026-04-29T09:00:00', @PN OUTPUT;   -- PN8
    DELETE @Nhap; INSERT @Nhap VALUES (30, 15, 120000), (31, 15, 120000), (32, 10, 120000);
    EXEC dbo.sp_NhapHang 6, 8, @Nhap, N'Short kaki mùa hè',               '2026-04-29T14:00:00', @PN OUTPUT;   -- PN9
    DELETE @Nhap; INSERT @Nhap VALUES (39, 3, 380000), (40, 6, 380000);
    EXEC dbo.sp_NhapHang 7, 8, @Nhap, N'Túi tote da',                     '2026-04-30T09:00:00', @PN OUTPUT;   -- PN10
    DELETE @Nhap; INSERT @Nhap VALUES (41, 8, 230000), (42, 2, 230000);
    EXEC dbo.sp_NhapHang 8, 9, @Nhap, N'Quần tây âu',                     '2026-05-01T08:00:00', @PN OUTPUT;   -- PN11

    /* ---------- Tháng 5 ---------- */
    -- HĐ1 khách lẻ: 2 × 219.000 = 438.000 - KHAITRUONG 50.000 = 388.000đ
    DELETE @Ds; INSERT @Ds VALUES (1, 2);
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = NULL, @DanhSach = @Ds, @MaCode = 'KHAITRUONG',
                        @NgayLap = '2026-05-02T10:15:00', @MaHD = @HD OUTPUT;

    -- HĐ2 KH1 (Thường): 529.000 + 649.000 = 1.178.000 - 50.000 = 1.128.000đ, 112 điểm -> Thân thiết
    DELETE @Ds; INSERT @Ds VALUES (13, 1), (33, 1);
    EXEC dbo.sp_BanHang @MaNV = 5, @MaKH = 1, @DanhSach = @Ds, @MaCode = 'KHAITRUONG',
                        @NgayLap = '2026-05-03T14:20:00', @MaHD = @HD OUTPUT;

    -- HĐ3 KH2: 599.000 + 219.000 = 818.000đ, 81 điểm, thẻ
    DELETE @Ds; INSERT @Ds VALUES (2, 1), (23, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (2, '2026-05-04T10:05:00', '2026-05-04T10:05:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-05-04T10:05:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 2, @KenhBan = 'ONLINE', @PhuongThuc = 'THE', @MaGiaoDich = 'VNPAY260504-0001',
                        @NgayLap = '2026-05-04T11:05:00', @MaHD = @HD OUTPUT;

    -- HĐ4 KH3: 359.000 + 279.000 = 638.000đ -> 63 điểm (KH3 không mua thêm: file 06 ca 3)
    DELETE @Ds; INSERT @Ds VALUES (36, 1), (30, 1);
    EXEC dbo.sp_BanHang @MaNV = 6, @MaKH = 3, @DanhSach = @Ds, @PhuongThuc = 'VIDIENTU', @MaGiaoDich = 'MOMO260506-0001',
                        @NgayLap = '2026-05-06T18:40:00', @MaHD = @HD OUTPUT;

    -- PDT1 DOI HĐ3 áo thun Trắng M sang Trắng L
    DELETE @DT; INSERT @DT VALUES (2, 1, 3);
    EXEC dbo.sp_DoiTraHang @MaHD = 3, @MaNV = 5, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                           @LyDo = N'Đổi size lớn hơn', @NgayDoiTra = '2026-05-07T10:00:00', @MaPDT = @PDT OUTPUT;

    -- HĐ5 KH1 (Thân thiết 0,5%, chi tiêu 1.128.000): 2 × 329.000 = 658.000 - FREESHIP30 30.000
    --     - 0,5% × 628.000 = 3.140 -> 3.000  =>  625.000đ, 62 điểm
    DELETE @Ds; INSERT @Ds VALUES (7, 2);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (1, '2026-05-08T14:30:00', '2026-05-08T14:30:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-05-08T14:30:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 1, @KenhBan = 'ONLINE', @MaCode = 'FREESHIP30',
                        @NgayLap = '2026-05-08T15:30:00', @MaHD = @HD OUTPUT;

    -- PDT2 DOI HĐ5 1 polo navy M sang navy L
    DELETE @DT; INSERT @DT VALUES (7, 1, 8);
    EXEC dbo.sp_DoiTraHang @MaHD = 5, @MaNV = 5, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                           @LyDo = N'Mặc chật, đổi size L', @NgayDoiTra = '2026-05-12T09:45:00', @MaPDT = @PDT OUTPUT;

    -- HĐ6 online KH4: 549.000 + 219.000 = 768.000đ, 76 điểm, chuyển khoản
    DELETE @Ds; INSERT @Ds VALUES (3, 1), (27, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (4, '2026-05-19T22:10:00', '2026-05-19T22:10:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem)
    SELECT @GH, MaSP, SoLuong, '2026-05-19T22:10:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 4, @KenhBan = 'ONLINE',
                        @PhuongThuc = 'CHUYENKHOAN', @MaGiaoDich = 'VCB260520-0001',
                        @NgayLap = '2026-05-20T21:05:00', @MaHD = @HD OUTPUT;

    /* ---------- Tháng 6 (HE2026: 15%, tối đa 100.000, đơn từ 300.000) ---------- */
    -- HĐ7 khách lẻ: 2 × 279.000 + 219.000 = 777.000 - 100.000 (trần) = 677.000đ
    DELETE @Ds; INSERT @Ds VALUES (30, 2), (5, 1);
    EXEC dbo.sp_BanHang @MaNV = 7, @MaKH = NULL, @DanhSach = @Ds, @MaCode = 'HE2026',
                        @NgayLap = '2026-06-05T17:10:00', @MaHD = @HD OUTPUT;

    -- HĐ8 KH5: 529.000 + 359.000 = 888.000 - 100.000 = 788.000đ, 78 điểm, thẻ
    DELETE @Ds; INSERT @Ds VALUES (14, 1), (37, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (5, '2026-06-12T09:25:00', '2026-06-12T09:25:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-06-12T09:25:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 5, @KenhBan = 'ONLINE', @MaCode = 'HE2026',
                        @PhuongThuc = 'THE', @MaGiaoDich = 'VNPAY260612-0001',
                        @NgayLap = '2026-06-12T10:25:00', @MaHD = @HD OUTPUT;

    -- HĐ9 online KH6: 649.000 - 15% (97.350 -> 97.000) = 552.000đ, 55 điểm, ví điện tử
    DELETE @Ds; INSERT @Ds VALUES (34, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (6, '2026-06-18T19:50:00', '2026-06-18T19:50:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem)
    SELECT @GH, MaSP, SoLuong, '2026-06-18T19:52:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 6, @MaCode = 'HE2026', @KenhBan = 'ONLINE',
                        @PhuongThuc = 'VIDIENTU', @MaGiaoDich = 'ZLP260618-0001',
                        @NgayLap = '2026-06-18T20:30:00', @MaHD = @HD OUTPUT;

    -- PDT3 TRA HĐ8 chân váy: hoàn ROUND(359.000 × 788.000 / 888.000, -3) = 319.000; KH5 trừ 31 điểm
    DELETE @DT; INSERT @DT VALUES (37, 1, NULL);
    EXEC dbo.sp_DoiTraHang @MaHD = 8, @MaNV = 4, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                           @LyDo = N'Không vừa, khách không muốn đổi', @NgayDoiTra = '2026-06-20T11:00:00', @MaPDT = @PDT OUTPUT;

    -- HĐ10 KH2 (Thường): 599.000 + 279.000 + 2 × 219.000 = 1.316.000đ, 131 điểm -> Thân thiết
    DELETE @Ds; INSERT @Ds VALUES (24, 1), (31, 1), (4, 2);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (2, '2026-06-25T14:00:00', '2026-06-25T14:00:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-06-25T14:00:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 2, @KenhBan = 'ONLINE',
                        @NgayLap = '2026-06-25T15:00:00', @MaHD = @HD OUTPUT;

    -- PDT4 DOI HĐ9 (online, CSKH xử lý): đầm Hồng M sang Hồng S
    DELETE @DT; INSERT @DT VALUES (34, 1, 33);
    EXEC dbo.sp_DoiTraHang @MaHD = 9, @MaNV = 11, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                           @LyDo = N'Đơn online: đổi size nhỏ hơn', @NgayDoiTra = '2026-06-25T16:30:00', @MaPDT = @PDT OUTPUT;

    /* ---------- Tháng 7 ---------- */
    -- PDT5 TRA HĐ10 short kaki: hoàn 279.000 (hóa đơn không giảm giá); KH2 trừ 27 điểm
    DELETE @DT; INSERT @DT VALUES (31, 1, NULL);
    EXEC dbo.sp_DoiTraHang @MaHD = 10, @MaNV = 6, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                           @LyDo = N'Mua trùng', @NgayDoiTra = '2026-07-02T10:10:00', @MaPDT = @PDT OUTPUT;

    -- HĐ11 KH7: 459.000 + 499.000 + 219.000 = 1.177.000 - 100.000 = 1.077.000đ, 107 điểm, thẻ
    DELETE @Ds; INSERT @Ds VALUES (10, 1), (41, 1), (2, 1);
    EXEC dbo.sp_BanHang @MaNV = 5, @MaKH = 7, @DanhSach = @Ds, @MaCode = 'HE2026',
                        @PhuongThuc = 'THE', @MaGiaoDich = 'POS260705-0001',
                        @NgayLap = '2026-07-05T19:15:00', @MaHD = @HD OUTPUT;

    -- HĐ12 KH1 (Thân thiết): 790.000 + 529.000 = 1.319.000 - 0,5% (6.595 -> 6.000) - 50 điểm
    --      = 1.263.000đ, 126 điểm; chi tiêu 3.016.000 -> Đồng. Sơ mi lụa Trắng S (MaSP 13) hết hàng.
    DELETE @Ds; INSERT @Ds VALUES (39, 1), (13, 1);
    EXEC dbo.sp_BanHang @MaNV = 7, @MaKH = 1, @DanhSach = @Ds, @DiemSuDung = 50,
                        @NgayLap = '2026-07-15T16:45:00', @MaHD = @HD OUTPUT;

    -- HĐ13 online KH8: 649.000 + 529.000 = 1.178.000 - 100.000 = 1.078.000đ, 107 điểm
    DELETE @Ds; INSERT @Ds VALUES (35, 1), (15, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (8, '2026-07-26T13:00:00', '2026-07-26T13:00:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem)
    SELECT @GH, MaSP, SoLuong, IIF(MaSP = 35, '2026-07-26T13:00:00', '2026-07-28T21:40:00') FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 8, @MaCode = 'HE2026', @KenhBan = 'ONLINE',
                        @PhuongThuc = 'CHUYENKHOAN', @MaGiaoDich = 'TCB260728-0001',
                        @NgayLap = '2026-07-28T22:00:00', @MaHD = @HD OUTPUT;

    /* ---------- Tháng 8 ---------- */
    -- Giỏ của KH7: bỏ quá 7 ngày (QT-GH5)
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat, TrangThai)
    VALUES (7, '2026-08-01T20:00:00', '2026-08-02T09:30:00', 'DABO');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) VALUES (@GH, 32, 1, '2026-08-02T09:30:00');

    -- PDT6 DOI HĐ13 (online): đầm Trắng M sang Hồng pastel M
    DELETE @DT; INSERT @DT VALUES (35, 1, 34);
    EXEC dbo.sp_DoiTraHang @MaHD = 13, @MaNV = 11, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                           @LyDo = N'Đơn online: đổi màu', @NgayDoiTra = '2026-08-03T14:00:00', @MaPDT = @PDT OUTPUT;

    -- HĐ14 KH9: 549.000 + 219.000 = 768.000 - 100.000 = 668.000đ; khách đổi ý, quản lý hủy hôm sau (TR7)
    DELETE @Ds; INSERT @Ds VALUES (28, 1), (6, 1);
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = 9, @DanhSach = @Ds, @MaCode = 'HE2026',
                        @PhuongThuc = 'VIDIENTU', @MaGiaoDich = 'MOMO260810-0001',
                        @NgayLap = '2026-08-10T12:00:00', @MaHD = @HD OUTPUT;
    EXEC dbo.sp_HuyHoaDon @MaHD = 14, @MaNV = 2;   -- Quản lý

    -- HĐ15 khách lẻ: 329.000 + 279.000 = 608.000 - BACKTOSCHOOL 10% (60.800 -> 60.000) = 548.000đ
    DELETE @Ds; INSERT @Ds VALUES (8, 1), (32, 1);
    EXEC dbo.sp_BanHang @MaNV = 6, @MaKH = NULL, @DanhSach = @Ds, @MaCode = 'BACKTOSCHOOL',
                        @NgayLap = '2026-08-22T09:50:00', @MaHD = @HD OUTPUT;

    /* ---------- Tháng 9 ---------- */
    -- Hết hè: Polo -15% (329.000 -> 280.000), Short kaki -20% (279.000 -> 223.000): 6 dòng LichSuGia (TR3)
    SELECT @LS = ISNULL(MAX(MaLS), 0) FROM dbo.LichSuGia;
    EXEC dbo.sp_CapNhatGiaBan @MaSP = 7,  @PhanTram = -15;   -- mẫu Áo polo (MaSP 7 - 9)
    EXEC dbo.sp_CapNhatGiaBan @MaSP = 30, @PhanTram = -20;   -- mẫu Short kaki (MaSP 30 - 32)
    UPDATE dbo.LichSuGia SET NgayThayDoi = '2026-09-01T07:30:00' WHERE MaLS > @LS;

    -- HĐ16 KH8 (Thân thiết): 459.000 + 359.000 + 219.000 = 1.037.000 - THU2026 120.000 (trần)
    --      - 0,5% × 917.000 (4.585 -> 4.000) = 913.000đ, 91 điểm, thẻ
    DELETE @Ds; INSERT @Ds VALUES (11, 1), (38, 1), (1, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (8, '2026-09-05T17:20:00', '2026-09-05T17:20:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-09-05T17:20:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 8, @KenhBan = 'ONLINE', @MaCode = 'THU2026',
                        @PhuongThuc = 'THE', @MaGiaoDich = 'VNPAY260905-0001',
                        @NgayLap = '2026-09-05T18:20:00', @MaHD = @HD OUTPUT;

    -- PDT7 DOI HĐ16 sơ mi Oxford Trắng L sang Trắng M
    DELETE @DT; INSERT @DT VALUES (11, 1, 10);
    EXEC dbo.sp_DoiTraHang @MaHD = 16, @MaNV = 5, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                           @LyDo = N'Rộng vai, đổi size M', @NgayDoiTra = '2026-09-10T10:30:00', @MaPDT = @PDT OUTPUT;

    -- PN12 Bomber cho mùa thu
    DELETE @Nhap; INSERT @Nhap VALUES (16, 8, 420000), (17, 8, 420000), (18, 6, 420000), (19, 6, 420000);
    EXEC dbo.sp_NhapHang 9, 8, @Nhap, N'Áo khoác Bomber thu đông',      '2026-09-20T09:00:00', @PN OUTPUT;   -- PN12

    -- HĐ17 KH10: 890.000 + 280.000 (polo giá mới) = 1.170.000 - 120.000 = 1.050.000đ, 105 điểm
    DELETE @Ds; INSERT @Ds VALUES (16, 1), (9, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (10, '2026-09-25T19:10:00', '2026-09-25T19:10:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-09-25T19:10:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 10, @KenhBan = 'ONLINE', @MaCode = 'THU2026',
                        @NgayLap = '2026-09-25T20:10:00', @MaHD = @HD OUTPUT;

    -- Thu ngân MaNV 7 nghỉ việc: DELETE -> TR8 chỉ chuyển TrangThai = 0, hóa đơn cũ vẫn giữ MaNV 7
    DELETE dbo.NhanVien WHERE MaNV = 7;

    /* ---------- Tháng 10 ---------- */
    -- PDT8 TRA HĐ17 polo: hoàn ROUND(280.000 × 1.050.000 / 1.170.000, -3) = 251.000;
    --      KH10 chi tiêu 799.000 -> hạ về Thường (TR4), trừ 25 điểm
    DELETE @DT; INSERT @DT VALUES (9, 1, NULL);
    EXEC dbo.sp_DoiTraHang @MaHD = 17, @MaNV = 4, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                           @LyDo = N'Màu trắng dễ bẩn, khách trả', @NgayDoiTra = '2026-10-01T15:00:00', @MaPDT = @PDT OUTPUT;

    -- Giỏ của KH6: bỏ quá 7 ngày
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat, TrangThai)
    VALUES (6, '2026-10-02T21:00:00', '2026-10-03T08:15:00', 'DABO');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) VALUES (@GH, 39, 1, '2026-10-03T08:15:00');

    -- PN13 Áo len cho mùa đông
    DELETE @Nhap; INSERT @Nhap VALUES (20, 10, 180000), (21, 10, 180000), (22, 8, 180000);
    EXEC dbo.sp_NhapHang 10, 9, @Nhap, N'Áo len cổ lọ',                 '2026-10-05T09:00:00', @PN OUTPUT;   -- PN13

    -- HĐ18 online KH4: 399.000 + 599.000 = 998.000 - 12% (119.760 -> 119.000) - 20 điểm
    --      = 859.000đ, 85 điểm; chi tiêu 1.627.000 -> Thân thiết
    DELETE @Ds; INSERT @Ds VALUES (20, 1), (25, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (4, '2026-10-09T23:00:00', '2026-10-09T23:00:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem)
    SELECT @GH, MaSP, SoLuong, '2026-10-09T23:00:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 4, @MaCode = 'THU2026', @DiemSuDung = 20, @KenhBan = 'ONLINE',
                        @PhuongThuc = 'THE', @MaGiaoDich = 'VNPAY261010-0001',
                        @NgayLap = '2026-10-10T11:20:00', @MaHD = @HD OUTPUT;

    -- Đổi giá sơ mi Oxford Xanh dương M: 459.000 -> 429.000 (1 dòng LichSuGia)
    SELECT @LS = ISNULL(MAX(MaLS), 0) FROM dbo.LichSuGia;
    EXEC dbo.sp_CapNhatGiaBan @MaSP = 12, @GiaMoi = 429000;
    UPDATE dbo.LichSuGia SET NgayThayDoi = '2026-10-15T07:30:00' WHERE MaLS > @LS;

    -- HĐ19 KH5: 890.000 + 399.000 = 1.289.000 - 120.000 = 1.169.000đ; Admin hủy hôm sau (TR7)
    DELETE @Ds; INSERT @Ds VALUES (17, 1), (20, 1);
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = 5, @DanhSach = @Ds, @MaCode = 'THU2026',
                        @PhuongThuc = 'CHUYENKHOAN', @MaGiaoDich = 'VCB261020-0001',
                        @NgayLap = '2026-10-20T13:35:00', @MaHD = @HD OUTPUT;
    EXEC dbo.sp_HuyHoaDon @MaHD = 19, @MaNV = 1;   -- Admin

    /* ---------- Tháng 11 ---------- */
    -- Vào đông: Áo len +10% (399.000 -> 439.000): 3 dòng LichSuGia
    SELECT @LS = ISNULL(MAX(MaLS), 0) FROM dbo.LichSuGia;
    EXEC dbo.sp_CapNhatGiaBan @MaSP = 20, @PhanTram = 10;    -- mẫu Áo len (MaSP 20 - 22)
    UPDATE dbo.LichSuGia SET NgayThayDoi = '2026-11-01T07:30:00' WHERE MaLS > @LS;

    -- HĐ20 KH2 (Thân thiết): 599.000 + 499.000 = 1.098.000 - FLASH1111 150.000 (trần)
    --      - 0,5% × 948.000 (4.740 -> 4.000) = 944.000đ, 94 điểm, thẻ
    DELETE @Ds; INSERT @Ds VALUES (26, 1), (42, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (2, '2026-11-11T09:05:00', '2026-11-11T09:05:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-11-11T09:05:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 2, @KenhBan = 'ONLINE', @MaCode = 'FLASH1111',
                        @PhuongThuc = 'THE', @MaGiaoDich = 'VNPAY261111-0001',
                        @NgayLap = '2026-11-11T10:05:00', @MaHD = @HD OUTPUT;

    -- HĐ21 KH11: 890.000 + 439.000 = 1.329.000 - 150.000 = 1.179.000đ, 117 điểm; FLASH1111 hết lượt (2/2)
    DELETE @Ds; INSERT @Ds VALUES (18, 1), (21, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (11, '2026-11-11T09:40:00', '2026-11-11T09:40:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem) SELECT @GH, MaSP, SoLuong, '2026-11-11T09:40:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 11, @KenhBan = 'ONLINE', @MaCode = 'FLASH1111',
                        @NgayLap = '2026-11-11T10:40:00', @MaHD = @HD OUTPUT;

    -- PDT9 DOI HĐ20 jeans Đen 30 sang Xanh jean 30
    DELETE @DT; INSERT @DT VALUES (26, 1, 24);
    EXEC dbo.sp_DoiTraHang @MaHD = 20, @MaNV = 5, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                           @LyDo = N'Đổi màu', @NgayDoiTra = '2026-11-15T17:00:00', @MaPDT = @PDT OUTPUT;

    -- PDT10 TRA HĐ21 áo len: hoàn ROUND(439.000 × 1.179.000 / 1.329.000, -3) = 389.000;
    --      KH11 chi tiêu 790.000 -> hạ về Thường, trừ 38 điểm
    DELETE @DT; INSERT @DT VALUES (21, 1, NULL);
    EXEC dbo.sp_DoiTraHang @MaHD = 21, @MaNV = 6, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                           @LyDo = N'Len gây ngứa', @NgayDoiTra = '2026-11-18T11:30:00', @MaPDT = @PDT OUTPUT;

    -- Đổi giá túi tote da Đen: 790.000 -> 750.000 (1 dòng LichSuGia; tổng 11 dòng)
    SELECT @LS = ISNULL(MAX(MaLS), 0) FROM dbo.LichSuGia;
    EXEC dbo.sp_CapNhatGiaBan @MaSP = 40, @GiaMoi = 750000;
    UPDATE dbo.LichSuGia SET NgayThayDoi = '2026-11-20T07:30:00' WHERE MaLS > @LS;

    -- HĐ22 online KH9: 429.000 + 649.000 = 1.078.000 - FREESHIP30 30.000 = 1.048.000đ, 104 điểm
    DELETE @Ds; INSERT @Ds VALUES (12, 1), (33, 1);
    INSERT dbo.GioHang (MaKH, NgayTao, NgayCapNhat) VALUES (9, '2026-11-20T21:00:00', '2026-11-20T21:00:00');
    SET @GH = SCOPE_IDENTITY();
    INSERT dbo.CT_GioHang (MaGH, MaSP, SoLuong, NgayThem)
    SELECT @GH, MaSP, SoLuong, '2026-11-20T21:00:00' FROM @Ds;
    EXEC dbo.sp_BanHang @MaGH = @GH, @MaKH = 9, @MaCode = 'FREESHIP30', @KenhBan = 'ONLINE',
                        @PhuongThuc = 'VIDIENTU', @MaGiaoDich = 'MOMO261120-0001',
                        @NgayLap = '2026-11-20T21:45:00', @MaHD = @HD OUTPUT;

    -- HĐ23 KH1 (Đồng 1%): 2 × 649.000 + 750.000 + 219.000 = 2.267.000 - FREESHIP30 30.000
    --      - 1% × 2.237.000 (22.370 -> 22.000) - 200 điểm = 2.015.000đ, 201 điểm;
    --      chi tiêu 5.031.000 -> Bạc. Tồn SP010-M09-S còn 6.
    DELETE @Ds; INSERT @Ds VALUES (33, 2), (40, 1), (5, 1);
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = 1, @DanhSach = @Ds, @MaCode = 'FREESHIP30', @DiemSuDung = 200,
                        @PhuongThuc = 'THE', @MaGiaoDich = 'POS261124-0001',
                        @NgayLap = '2026-11-24T19:00:00', @MaHD = @HD OUTPUT;

    /* ---------- Giỏ đang mua (thời điểm chạy script): 3 giỏ của KH1, KH3, KH10 ----------
       Không tạo giỏ đang mua cho KH4, KH6: mục 5.4 cho hai khách này bỏ túi
       MaSP 40 vào giỏ rồi thanh toán; nếu đã có giỏ thì thanh toán cả món khác. */
    EXEC dbo.sp_ThemVaoGioHang @MaKH = 1 , @MaSP = 22, @SoLuong = 1;
    EXEC dbo.sp_ThemVaoGioHang @MaKH = 1 , @MaSP = 29, @SoLuong = 1;
    EXEC dbo.sp_ThemVaoGioHang @MaKH = 3 , @MaSP = 1,  @SoLuong = 2;
    EXEC dbo.sp_ThemVaoGioHang @MaKH = 10, @MaSP = 19, @SoLuong = 1;

    COMMIT TRANSACTION;
    PRINT N'Đã nạp xong dữ liệu mẫu.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @Loi = CONCAT(N'Nạp dữ liệu mẫu lỗi ', ERROR_NUMBER(), N' (', ISNULL(ERROR_PROCEDURE(), N'file 05'),
                      N', dòng ', ERROR_LINE(), N'): ', ERROR_MESSAGE(),
                      N' Đã ROLLBACK toàn bộ; sửa lỗi rồi chạy lại từ file 01.');
    -- RAISERROR mức 16 không dừng batch, nên SET NOEXEC ON phía sau vẫn chạy và chặn phần kiểm tra
    RAISERROR(N'%s', 16, 1, @Loi);
    SET NOEXEC ON;
END CATCH;
GO

/* =====================================================================
   4. TỰ KIỂM TRA DỮ LIỆU MẪU (giống file 02 - 04)
   ===================================================================== */
DECLARE @Ca TABLE (TenCa NVARCHAR(120), ThucTe DECIMAL(14,0), MongDoi DECIMAL(14,0));
DECLARE @SoLoi INT;

/* ---------- 4.1 Số dòng mỗi bảng (mục 3) ---------- */
INSERT @Ca (TenCa, ThucTe, MongDoi)
SELECT CONCAT(N'Số dòng ', k.Bang), ISNULL(SUM(p.rows), 0), k.MongDoi
FROM (VALUES (N'VaiTro', 10), (N'NhanVien', 12), (N'HangThanhVien', 10), (N'KhachHang', 12),
             (N'DanhMuc', 14), (N'ThuongHieu', 10), (N'MauSac', 12), (N'KichCo', 12),
             (N'SanPham', 42), (N'LichSuGia', 11), (N'NhaCungCap', 10),
             (N'PhieuNhap', 13), (N'CT_PhieuNhap', 42), (N'KhuyenMai', 10),
             (N'GioHang', 28), (N'CT_GioHang', 53), (N'HoaDon', 23),
             (N'PhieuDoiTra', 10), (N'CT_DoiTra', 10)) AS k (Bang, MongDoi)
LEFT JOIN sys.partitions AS p ON p.object_id = OBJECT_ID(N'dbo.' + k.Bang) AND p.index_id IN (0, 1)
GROUP BY k.Bang, k.MongDoi;

/* ---------- 4.2 Số liệu được nhắc tới trong báo cáo và file 06, 07 ---------- */
INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
    (N'HĐ5 TongTienHang',                     (SELECT TongTienHang FROM dbo.HoaDon WHERE MaHD = 5), 658000),
    (N'HĐ5 GiamGiaKM (FREESHIP30)',           (SELECT GiamGiaKM FROM dbo.HoaDon AS h JOIN dbo.KhuyenMai AS k ON k.MaKM = h.MaKM
                                               WHERE h.MaHD = 5 AND k.MaCode = 'FREESHIP30'), 30000),
    (N'HĐ5 GiamGiaTV (Thân thiết 0,5%)',      (SELECT GiamGiaTV FROM dbo.HoaDon WHERE MaHD = 5), 3000),
    (N'HĐ5 ThanhTien',                        (SELECT ThanhTien FROM dbo.HoaDon WHERE MaHD = 5), 625000),
    (N'HĐ5 DiemTichDuoc',                     (SELECT DiemTichDuoc FROM dbo.HoaDon WHERE MaHD = 5), 62),
    (N'MaSP 19 là SP005-M08-L',               (SELECT COUNT(*) FROM dbo.SanPham WHERE MaSP = 19 AND SKU = 'SP005-M08-L'), 1),
    (N'MaSP 40 là SP012-M02-FREE',            (SELECT COUNT(*) FROM dbo.SanPham WHERE MaSP = 40 AND SKU = 'SP012-M02-FREE'), 1),
    (N'Số mẫu sản phẩm (TenSP, thương hiệu)', (SELECT COUNT(*) FROM (SELECT DISTINCT TenSP, MaTH FROM dbo.SanPham) AS m), 13),
    (N'Tồn SP010-M09-S (ca 1, ca 12)',        (SELECT SoLuongTon FROM dbo.SanPham WHERE SKU = 'SP010-M09-S'), 6),
    (N'Điểm KH3 (ca 3)',                      (SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = 3), 63),
    (N'Có KH4 và KH6',                        (SELECT COUNT(*) FROM dbo.KhachHang WHERE MaKH IN (4, 6)), 2),
    (N'Giỏ DANGMUA của KH4, KH6 (mục 5.4)',   (SELECT COUNT(*) FROM dbo.GioHang WHERE MaKH IN (4, 6) AND TrangThai = 'DANGMUA'), 0),
    (N'HE2026 đã hết hạn (ca 2)',             (SELECT COUNT(*) FROM dbo.KhuyenMai WHERE MaCode = 'HE2026' AND NgayKetThuc < SYSDATETIME()), 1),
    (N'KM có NgayKetThuc khác 23:59:59',      (SELECT COUNT(*) FROM dbo.KhuyenMai WHERE CAST(NgayKetThuc AS TIME(0)) <> '23:59:59'), 0),
    (N'Vai trò N''Quản lý'' và N''Admin''',   (SELECT COUNT(*) FROM dbo.VaiTro WHERE TenVaiTro IN (N'Quản lý', N'Admin')), 2),
    (N'HĐ23 có đầm MaSP 33 và túi MaSP 40',   (SELECT COUNT(*) FROM dbo.HoaDon AS h JOIN dbo.CT_GioHang AS c ON c.MaGH = h.MaGH
                                               WHERE h.MaHD = 23 AND c.MaSP IN (33, 40)), 2),
    (N'HĐ22 có MaSP 12 SL 1 và đầm MaSP 33',  (SELECT COUNT(*) FROM dbo.HoaDon AS h JOIN dbo.CT_GioHang AS c ON c.MaGH = h.MaGH
                                               WHERE h.MaHD = 22 AND ((c.MaSP = 12 AND c.SoLuong = 1) OR c.MaSP = 33)), 2),
    (N'Hóa đơn đã hủy (HĐ14, HĐ19)',          (SELECT COUNT(*) FROM dbo.HoaDon WHERE TrangThai = 'DAHUY' AND MaHD IN (14, 19)), 2),
    (N'NV7 nghỉ việc vẫn còn, TrangThai = 0', (SELECT CAST(TrangThai AS INT) FROM dbo.NhanVien WHERE MaNV = 7), 0);

/* ---------- 4.3 Hóa đơn, giỏ hàng và thanh toán ---------- */
INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
    (N'Hóa đơn tại quầy',                     (SELECT COUNT(*) FROM dbo.HoaDon WHERE KenhBan = 'TAIQUAY'), 10),
    (N'Hóa đơn online',                       (SELECT COUNT(*) FROM dbo.HoaDon WHERE KenhBan = 'ONLINE'), 13),
    (N'Hóa đơn khách lẻ (giỏ không có khách)',(SELECT COUNT(*) FROM dbo.HoaDon AS h JOIN dbo.GioHang AS g ON g.MaGH = h.MaGH
                                               WHERE g.MaKH IS NULL), 3),
    (N'Hóa đơn 0đ',                           (SELECT COUNT(*) FROM dbo.HoaDon WHERE ThanhTien = 0), 0),
    (N'HĐ sai quy ước mã giao dịch (tiền mặt không có, còn lại phải có)',
                                              (SELECT COUNT(*) FROM dbo.HoaDon
                                               WHERE (PhuongThuc = 'TIENMAT' AND MaGiaoDich IS NOT NULL)
                                                  OR (PhuongThuc <> 'TIENMAT' AND MaGiaoDich IS NULL)), 0),
    (N'Giỏ có hóa đơn <> giỏ DADATHANG',      (SELECT COUNT(*) FROM dbo.GioHang AS g
                                               WHERE IIF(g.TrangThai = 'DADATHANG', 1, 0)
                                                  <> IIF(EXISTS (SELECT 1 FROM dbo.HoaDon AS h WHERE h.MaGH = g.MaGH), 1, 0)), 0),
    (N'Giỏ tại quầy DANGLAP còn sót',         (SELECT COUNT(*) FROM dbo.GioHang WHERE TrangThai = 'DANGLAP'), 0),
    (N'Dòng giỏ đã chốt thiếu DonGia',        (SELECT COUNT(*) FROM dbo.CT_GioHang AS c JOIN dbo.HoaDon AS h ON h.MaGH = c.MaGH
                                               WHERE c.DonGia IS NULL), 0),
    (N'Dòng giỏ chưa chốt mà có DonGia',      (SELECT COUNT(*) FROM dbo.CT_GioHang AS c
                                               WHERE c.DonGia IS NOT NULL
                                                 AND NOT EXISTS (SELECT 1 FROM dbo.HoaDon AS h WHERE h.MaGH = c.MaGH)), 0),
    (N'TongTienHang lệch SUM dòng giỏ',       (SELECT COUNT(*) FROM dbo.HoaDon AS h
                                               WHERE h.TongTienHang <> (SELECT SUM(c.ThanhTien) FROM dbo.CT_GioHang AS c WHERE c.MaGH = h.MaGH)), 0),
    (N'Phiếu đổi trả gắn với giỏ đã thành hóa đơn',
                                              (SELECT COUNT(*) FROM dbo.PhieuDoiTra AS p
                                               JOIN dbo.HoaDon AS h ON h.MaGH = p.MaGH), 10);

/* ---------- 4.4 Dữ liệu dẫn xuất khớp chứng từ (mục 2.4) ---------- */
-- SKU đúng quy ước SP{số mẫu}-M{MaMau}-{size}: đuôi khớp màu/size, mỗi mẫu đúng một tiền tố, mẫu khác nhau khác tiền tố
INSERT @Ca (TenCa, ThucTe, MongDoi)
SELECT N'SKU sai quy ước', COUNT(*), 0
FROM dbo.SanPham AS sp
JOIN dbo.KichCo AS kc ON kc.MaKichCo = sp.MaKichCo
CROSS APPLY (SELECT CONCAT('-M', FORMAT(sp.MaMau, '00'), '-', kc.TenKichCo) AS Duoi,
                    LEFT(sp.SKU, CHARINDEX('-', sp.SKU + '-') - 1)       AS TienTo) AS x
WHERE RIGHT(sp.SKU, LEN(x.Duoi)) <> x.Duoi
   OR EXISTS (SELECT 1 FROM dbo.SanPham AS k
              WHERE IIF(k.TenSP = sp.TenSP AND k.MaTH = sp.MaTH, 1, 0) <> IIF(k.SKU LIKE x.TienTo + '-%', 1, 0));

-- Phụ thuộc bắc cầu TenSP -> MaDM, ChatLieu, DoiTuong, MoTa (mục 2.4): mọi màu/size của một mẫu phải giống nhau
INSERT @Ca (TenCa, ThucTe, MongDoi)
SELECT N'Mẫu có màu/size lệch thông tin chung', COUNT(*), 0
FROM (SELECT TenSP, MaTH
      FROM dbo.SanPham
      GROUP BY TenSP, MaTH
      HAVING COUNT(DISTINCT MaDM) > 1
          OR COUNT(DISTINCT ISNULL(ChatLieu, N'')) > 1
          OR COUNT(DISTINCT ISNULL(DoiTuong, N'')) > 1
          OR COUNT(DISTINCT ISNULL(MoTa, N'')) > 1) AS m;

-- Điểm, chi tiêu, hạng của khách = tính lại từ hóa đơn HOANTHANH và phiếu TRA (khách lấy qua giỏ)
INSERT @Ca (TenCa, ThucTe, MongDoi)
SELECT N'Khách lệch điểm / chi tiêu / hạng', COUNT(*), 0
FROM dbo.KhachHang AS kh
CROSS APPLY (SELECT ISNULL(SUM(h.ThanhTien), 0)                   AS ChiTieu,
                    ISNULL(SUM(h.DiemTichDuoc - h.DiemSuDung), 0)  AS Diem
             FROM dbo.HoaDon AS h JOIN dbo.GioHang AS g ON g.MaGH = h.MaGH
             WHERE g.MaKH = kh.MaKH AND h.TrangThai = 'HOANTHANH') AS b
CROSS APPLY (SELECT ISNULL(SUM(p.TongTienHoan), 0)             AS Hoan,
                    ISNULL(SUM(CAST(FLOOR(p.TongTienHoan / 10000) AS INT)), 0) AS DiemTru
             FROM dbo.PhieuDoiTra AS p JOIN dbo.GioHang AS g ON g.MaGH = p.MaGH
             WHERE g.MaKH = kh.MaKH AND p.LoaiPhieu = 'TRA') AS r
CROSS APPLY (SELECT TOP (1) MaHang FROM dbo.HangThanhVien
             WHERE ChiTieuToiThieu <= kh.TongChiTieu ORDER BY ChiTieuToiThieu DESC) AS hg
WHERE kh.TongChiTieu <> b.ChiTieu - r.Hoan
   OR kh.DiemTichLuy <> b.Diem - r.DiemTru
   OR kh.MaHang      <> hg.MaHang;

-- Lượt khuyến mãi = số hóa đơn HOANTHANH dùng mã
INSERT @Ca (TenCa, ThucTe, MongDoi)
SELECT N'Khuyến mãi lệch số lượt đã dùng', COUNT(*), 0
FROM dbo.KhuyenMai AS km
WHERE km.SoLuotDaDung <> (SELECT COUNT(*) FROM dbo.HoaDon AS h WHERE h.MaKM = km.MaKM AND h.TrangThai = 'HOANTHANH');

-- Tồn kho = nhập - bán + hàng trả về - hàng đổi ra (chi tiết ở truy vấn cuối file)
INSERT @Ca (TenCa, ThucTe, MongDoi)
SELECT N'Sản phẩm lệch tồn kho', COUNT(*), 0
FROM dbo.SanPham AS sp
WHERE sp.SoLuongTon <>
        ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaSP = sp.MaSP), 0)
      - ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_GioHang AS ct
                JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
                WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaSP = sp.MaSP), 0)
      + ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSP = sp.MaSP), 0)
      - ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSPDoi = sp.MaSP), 0);

SELECT TenCa, ThucTe, MongDoi,
       IIF(ISNULL(ThucTe, -1) = ISNULL(MongDoi, -1), N'Đạt', N'SAI') AS KetQua
FROM @Ca;

SELECT @SoLoi = COUNT(*) FROM @Ca WHERE ISNULL(ThucTe, -1) <> ISNULL(MongDoi, -1);
IF @SoLoi > 0
    THROW 50000, N'Dữ liệu mẫu không khớp, xem bảng kết quả kiểm tra.', 1;
GO

/* =====================================================================
   5. TỔNG QUAN SAU KHI NẠP
   ===================================================================== */
-- Hóa đơn (khách lấy qua giỏ)
SELECT hd.MaHD, hd.NgayLap, hd.KenhBan, hd.TrangThai, hd.MaGH,
       ISNULL(kh.HoTen, N'Khách lẻ') AS KhachHang, km.MaCode,
       hd.TongTienHang, hd.GiamGiaKM, hd.GiamGiaTV, hd.DiemSuDung, hd.ThanhTien, hd.DiemTichDuoc,
       hd.PhuongThuc, hd.MaGiaoDich
FROM dbo.HoaDon AS hd
JOIN dbo.GioHang        AS gh ON gh.MaGH = hd.MaGH
LEFT JOIN dbo.KhachHang AS kh ON kh.MaKH = gh.MaKH
LEFT JOIN dbo.KhuyenMai AS km ON km.MaKM = hd.MaKM
ORDER BY hd.MaHD;

-- Khách thành viên
SELECT MaKH, HoTen, TenHang, DiemTichLuy, TongChiTieu, SoLanMua, LanMuaGanNhat
FROM dbo.vw_KhachHangThanhVien
ORDER BY MaKH;

-- Tình trạng tồn kho
SELECT TinhTrang, COUNT(*) AS SoSanPham
FROM dbo.vw_TonKho
GROUP BY TinhTrang;
GO

/* =====================================================================
   6. ĐỐI CHIẾU TỒN KHO (mục 2.4): tồn = nhập - bán + hàng trả về - hàng đổi ra
   Bán = dòng giỏ của hóa đơn HOANTHANH (hóa đơn hủy đã được TR7 hoàn tồn).
   Kết quả mong đợi: 0 dòng.
   ===================================================================== */
SELECT sp.MaSP, sp.SKU, sp.SoLuongTon,
       x.Nhap, x.Ban, x.TraVe, x.DoiRa,
       x.Nhap - x.Ban + x.TraVe - x.DoiRa                 AS TonTinhLai,
       sp.SoLuongTon - (x.Nhap - x.Ban + x.TraVe - x.DoiRa) AS Lech
FROM dbo.SanPham AS sp
CROSS APPLY (SELECT ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_PhieuNhap WHERE MaSP = sp.MaSP), 0) AS Nhap,
                    ISNULL((SELECT SUM(ct.SoLuong) FROM dbo.CT_GioHang AS ct
                            JOIN dbo.HoaDon AS hd ON hd.MaGH = ct.MaGH
                            WHERE hd.TrangThai = 'HOANTHANH' AND ct.MaSP = sp.MaSP), 0) AS Ban,
                    ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSP = sp.MaSP), 0)    AS TraVe,
                    ISNULL((SELECT SUM(SoLuong) FROM dbo.CT_DoiTra WHERE MaSPDoi = sp.MaSP), 0) AS DoiRa) AS x
WHERE sp.SoLuongTon <> x.Nhap - x.Ban + x.TraVe - x.DoiRa
ORDER BY sp.MaSP;
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu phần nạp bị chặn
GO
