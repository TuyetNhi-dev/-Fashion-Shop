/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 01: Tạo CSDL QLShopThoiTrang và 22 bảng
            (PK, FK, CHECK, UNIQUE, DEFAULT, filtered unique index)
   Chạy lại được nhiều lần: nếu CSDL đã có thì DROP rồi tạo lại.
   Quy ước tên ràng buộc: PK_, FK_, CK_, UQ_, DF_ (+ IX_ ở file 08).
   ===================================================================== */
USE master;
GO

IF DB_ID(N'QLShopThoiTrang') IS NOT NULL
BEGIN
    -- Ngắt mọi kết nối đang mở (kể cả cửa sổ demo tranh chấp) rồi xóa
    ALTER DATABASE QLShopThoiTrang SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE QLShopThoiTrang;
END
GO

CREATE DATABASE QLShopThoiTrang COLLATE Vietnamese_CI_AS;
GO

-- Mục 7.2: recovery model FULL để sao lưu log và khôi phục về một thời điểm
ALTER DATABASE QLShopThoiTrang SET RECOVERY FULL;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   1. NHÂN SỰ: VaiTro, NhanVien
   ===================================================================== */
CREATE TABLE dbo.VaiTro (
    MaVaiTro    INT IDENTITY(1,1) NOT NULL,
    TenVaiTro   NVARCHAR(50)      NOT NULL,
    MoTa        NVARCHAR(200)     NULL,
    CONSTRAINT PK_VaiTro PRIMARY KEY (MaVaiTro),
    CONSTRAINT UQ_VaiTro_TenVaiTro UNIQUE (TenVaiTro)
);
GO

CREATE TABLE dbo.NhanVien (
    MaNV         INT IDENTITY(1,1) NOT NULL,
    HoTen        NVARCHAR(100)     NOT NULL,
    NgaySinh     DATE              NOT NULL,
    GioiTinh     NVARCHAR(5)       NULL,
    SoDienThoai  VARCHAR(15)       NOT NULL,
    Email        VARCHAR(100)      NULL,
    TenDangNhap  VARCHAR(50)       NOT NULL,
    NgayVaoLam   DATE              NOT NULL CONSTRAINT DF_NhanVien_NgayVaoLam DEFAULT (CAST(SYSDATETIME() AS DATE)),
    LuongCoBan   DECIMAL(12,0)     NOT NULL,
    MaVaiTro     INT               NOT NULL,
    TrangThai    BIT               NOT NULL CONSTRAINT DF_NhanVien_TrangThai DEFAULT (1),  -- mục g: 0 = đã nghỉ (xóa mềm)
    CONSTRAINT PK_NhanVien PRIMARY KEY (MaNV),
    CONSTRAINT FK_NhanVien_VaiTro FOREIGN KEY (MaVaiTro) REFERENCES dbo.VaiTro (MaVaiTro),
    CONSTRAINT UQ_NhanVien_SoDienThoai UNIQUE (SoDienThoai),
    CONSTRAINT UQ_NhanVien_TenDangNhap UNIQUE (TenDangNhap),
    CONSTRAINT CK_NhanVien_GioiTinh CHECK (GioiTinh IN (N'Nam', N'Nữ')),
    CONSTRAINT CK_NhanVien_SoDienThoai CHECK (LEN(SoDienThoai) BETWEEN 10 AND 11 AND SoDienThoai NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_NhanVien_LuongCoBan CHECK (LuongCoBan >= 0),
    -- CHECK nhiều cột: nhân viên đủ 18 tuổi lúc vào làm
    CONSTRAINT CK_NhanVien_Du18Tuoi CHECK (DATEADD(YEAR, 18, NgaySinh) <= NgayVaoLam)
);
GO

-- Email không bắt buộc nhưng nếu có thì không trùng: filtered unique index cho phép nhiều NULL
CREATE UNIQUE NONCLUSTERED INDEX UQ_NhanVien_Email
    ON dbo.NhanVien (Email) WHERE Email IS NOT NULL;
GO

/* =====================================================================
   2. KHÁCH HÀNG: HangThanhVien, KhachHang
   ===================================================================== */
CREATE TABLE dbo.HangThanhVien (
    MaHang           INT IDENTITY(1,1) NOT NULL,
    TenHang          NVARCHAR(50)      NOT NULL,
    ChiTieuToiThieu  DECIMAL(14,0)     NOT NULL,
    TyLeGiam         DECIMAL(5,2)      NOT NULL,  -- đơn vị %, ví dụ 0.50 = giảm 0,5%
    CONSTRAINT PK_HangThanhVien PRIMARY KEY (MaHang),
    CONSTRAINT UQ_HangThanhVien_TenHang UNIQUE (TenHang),
    CONSTRAINT UQ_HangThanhVien_ChiTieuToiThieu UNIQUE (ChiTieuToiThieu),  -- QT11: mỗi ngưỡng chi tiêu ứng với đúng một hạng
    CONSTRAINT CK_HangThanhVien_ChiTieuToiThieu CHECK (ChiTieuToiThieu >= 0),
    CONSTRAINT CK_HangThanhVien_TyLeGiam CHECK (TyLeGiam BETWEEN 0 AND 100)
);
GO

CREATE TABLE dbo.KhachHang (
    MaKH         INT IDENTITY(1,1) NOT NULL,
    HoTen        NVARCHAR(100)     NOT NULL,
    SoDienThoai  VARCHAR(15)       NOT NULL,
    Email        VARCHAR(100)      NULL,
    NgaySinh     DATE              NULL,
    GioiTinh     NVARCHAR(5)       NULL,
    DiaChi       NVARCHAR(200)     NULL,
    DiemTichLuy  INT               NOT NULL CONSTRAINT DF_KhachHang_DiemTichLuy DEFAULT (0),
    TongChiTieu  DECIMAL(14,0)     NOT NULL CONSTRAINT DF_KhachHang_TongChiTieu DEFAULT (0),
    MaHang       INT               NOT NULL CONSTRAINT DF_KhachHang_MaHang DEFAULT (1),  -- hạng 1 = Thường
    NgayDangKy   DATE              NOT NULL CONSTRAINT DF_KhachHang_NgayDangKy DEFAULT (CAST(SYSDATETIME() AS DATE)),
    CONSTRAINT PK_KhachHang PRIMARY KEY (MaKH),
    CONSTRAINT FK_KhachHang_HangThanhVien FOREIGN KEY (MaHang) REFERENCES dbo.HangThanhVien (MaHang),
    CONSTRAINT UQ_KhachHang_SoDienThoai UNIQUE (SoDienThoai),  -- QT10: thành viên định danh bằng SĐT
    CONSTRAINT CK_KhachHang_SoDienThoai CHECK (LEN(SoDienThoai) BETWEEN 10 AND 11 AND SoDienThoai NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_KhachHang_GioiTinh CHECK (GioiTinh IN (N'Nam', N'Nữ')),
    CONSTRAINT CK_KhachHang_DiemTichLuy CHECK (DiemTichLuy >= 0),
    CONSTRAINT CK_KhachHang_TongChiTieu CHECK (TongChiTieu >= 0)
);
GO

/* =====================================================================
   3. DANH MỤC HÀNG HÓA: DanhMuc, ThuongHieu, MauSac, KichCo
   ===================================================================== */
CREATE TABLE dbo.DanhMuc (
    MaDM     INT IDENTITY(1,1) NOT NULL,
    TenDM    NVARCHAR(100)     NOT NULL,
    MaDMCha  INT               NULL,  -- NULL = danh mục gốc
    CONSTRAINT PK_DanhMuc PRIMARY KEY (MaDM),
    CONSTRAINT UQ_DanhMuc_TenDM UNIQUE (TenDM),
    -- Khóa ngoại tự tham chiếu tạo cây danh mục (Áo -> Áo thun)
    CONSTRAINT FK_DanhMuc_DanhMucCha FOREIGN KEY (MaDMCha) REFERENCES dbo.DanhMuc (MaDM),
    CONSTRAINT CK_DanhMuc_KhongTuLamCha CHECK (MaDMCha <> MaDM)
);
GO

CREATE TABLE dbo.ThuongHieu (
    MaTH     INT IDENTITY(1,1) NOT NULL,
    TenTH    NVARCHAR(100)     NOT NULL,
    QuocGia  NVARCHAR(50)      NULL,
    CONSTRAINT PK_ThuongHieu PRIMARY KEY (MaTH),
    CONSTRAINT UQ_ThuongHieu_TenTH UNIQUE (TenTH)
);
GO

CREATE TABLE dbo.MauSac (
    MaMau   INT IDENTITY(1,1) NOT NULL,
    TenMau  NVARCHAR(50)      NOT NULL,
    MaHex   CHAR(7)           NOT NULL,
    CONSTRAINT PK_MauSac PRIMARY KEY (MaMau),
    CONSTRAINT UQ_MauSac_TenMau UNIQUE (TenMau),
    CONSTRAINT CK_MauSac_MaHex CHECK (MaHex LIKE '#[0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F]')
);
GO

CREATE TABLE dbo.KichCo (
    MaKichCo   INT IDENTITY(1,1) NOT NULL,
    TenKichCo  VARCHAR(10)       NOT NULL,
    ThuTu      TINYINT           NOT NULL,  -- thứ tự hiển thị S < M < L ...
    CONSTRAINT PK_KichCo PRIMARY KEY (MaKichCo),
    CONSTRAINT UQ_KichCo_TenKichCo UNIQUE (TenKichCo)
);
GO

/* =====================================================================
   4. SẢN PHẨM VÀ BIẾN THỂ: SanPham, BienThe, LichSuGia
   ===================================================================== */
CREATE TABLE dbo.SanPham (
    MaSP       INT IDENTITY(1,1) NOT NULL,
    TenSP      NVARCHAR(150)     NOT NULL,
    MaDM       INT               NOT NULL,
    MaTH       INT               NOT NULL,
    ChatLieu   NVARCHAR(100)     NULL,
    DoiTuong   NVARCHAR(10)      NULL,
    MoTa       NVARCHAR(500)     NULL,
    TrangThai  BIT               NOT NULL CONSTRAINT DF_SanPham_TrangThai DEFAULT (1),
    NgayTao    DATETIME2(0)      NOT NULL CONSTRAINT DF_SanPham_NgayTao DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_SanPham PRIMARY KEY (MaSP),
    CONSTRAINT FK_SanPham_DanhMuc FOREIGN KEY (MaDM) REFERENCES dbo.DanhMuc (MaDM),
    CONSTRAINT FK_SanPham_ThuongHieu FOREIGN KEY (MaTH) REFERENCES dbo.ThuongHieu (MaTH),
    CONSTRAINT UQ_SanPham_TenSP_MaTH UNIQUE (TenSP, MaTH),
    CONSTRAINT CK_SanPham_DoiTuong CHECK (DoiTuong IN (N'Nam', N'Nữ', N'Unisex', N'Trẻ em'))
);
GO

-- Biến thể = sản phẩm × màu × size: đơn vị bán, đơn vị tồn kho, đơn vị mang giá
CREATE TABLE dbo.BienThe (
    MaBT         INT IDENTITY(1,1) NOT NULL,
    MaSP         INT               NOT NULL,
    MaMau        INT               NOT NULL,
    MaKichCo     INT               NOT NULL,
    SKU          VARCHAR(30)       NOT NULL,
    GiaBan       DECIMAL(12,0)     NOT NULL,
    SoLuongTon   INT               NOT NULL CONSTRAINT DF_BienThe_SoLuongTon DEFAULT (0),
    TonToiThieu  INT               NOT NULL CONSTRAINT DF_BienThe_TonToiThieu DEFAULT (5),
    TrangThai    BIT               NOT NULL CONSTRAINT DF_BienThe_TrangThai DEFAULT (1),
    PhienBan     ROWVERSION        NOT NULL,  -- mục 5.1: khóa lạc quan
    CONSTRAINT PK_BienThe PRIMARY KEY (MaBT),
    CONSTRAINT FK_BienThe_SanPham FOREIGN KEY (MaSP) REFERENCES dbo.SanPham (MaSP),
    CONSTRAINT FK_BienThe_MauSac FOREIGN KEY (MaMau) REFERENCES dbo.MauSac (MaMau),
    CONSTRAINT FK_BienThe_KichCo FOREIGN KEY (MaKichCo) REFERENCES dbo.KichCo (MaKichCo),
    -- QT1: mỗi bộ (sản phẩm, màu, size) chỉ có một biến thể, mỗi biến thể một SKU
    CONSTRAINT UQ_BienThe_SKU UNIQUE (SKU),
    CONSTRAINT UQ_BienThe_SP_Mau_KichCo UNIQUE (MaSP, MaMau, MaKichCo),
    -- QT2: giá bán > 0, tồn không âm (chốt chặn cuối của QT6, mục 5.4)
    CONSTRAINT CK_BienThe_GiaBan CHECK (GiaBan > 0),
    CONSTRAINT CK_BienThe_SoLuongTon CHECK (SoLuongTon >= 0),
    CONSTRAINT CK_BienThe_TonToiThieu CHECK (TonToiThieu >= 0)
);
GO

-- QT2: mọi lần đổi giá được ghi lại (trigger TR3 ghi vào bảng này)
CREATE TABLE dbo.LichSuGia (
    MaLS          INT IDENTITY(1,1) NOT NULL,
    MaBT          INT               NOT NULL,
    GiaCu         DECIMAL(12,0)     NOT NULL,
    GiaMoi        DECIMAL(12,0)     NOT NULL,
    NgayThayDoi   DATETIME2(0)      NOT NULL CONSTRAINT DF_LichSuGia_NgayThayDoi DEFAULT (SYSDATETIME()),
    NguoiThayDoi  SYSNAME           NOT NULL CONSTRAINT DF_LichSuGia_NguoiThayDoi DEFAULT (SUSER_SNAME()),
    CONSTRAINT PK_LichSuGia PRIMARY KEY (MaLS),
    CONSTRAINT FK_LichSuGia_BienThe FOREIGN KEY (MaBT) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT CK_LichSuGia_GiaCu CHECK (GiaCu > 0),
    CONSTRAINT CK_LichSuGia_GiaMoi CHECK (GiaMoi > 0)
);
GO

/* =====================================================================
   5. NHẬP HÀNG: NhaCungCap, PhieuNhap, CT_PhieuNhap
   ===================================================================== */
CREATE TABLE dbo.NhaCungCap (
    MaNCC        INT IDENTITY(1,1) NOT NULL,
    TenNCC       NVARCHAR(150)     NOT NULL,
    SoDienThoai  VARCHAR(15)       NULL,
    Email        VARCHAR(100)      NULL,
    DiaChi       NVARCHAR(200)     NULL,
    MaSoThue     VARCHAR(15)       NOT NULL,
    CONSTRAINT PK_NhaCungCap PRIMARY KEY (MaNCC),
    CONSTRAINT UQ_NhaCungCap_TenNCC UNIQUE (TenNCC),
    CONSTRAINT UQ_NhaCungCap_MaSoThue UNIQUE (MaSoThue),
    CONSTRAINT CK_NhaCungCap_SoDienThoai CHECK (LEN(SoDienThoai) BETWEEN 10 AND 11 AND SoDienThoai NOT LIKE '%[^0-9]%')
);
GO

CREATE TABLE dbo.PhieuNhap (
    MaPN      INT IDENTITY(1,1) NOT NULL,
    MaNCC     INT               NOT NULL,
    MaNV      INT               NOT NULL,
    NgayNhap  DATETIME2(0)      NOT NULL CONSTRAINT DF_PhieuNhap_NgayNhap DEFAULT (SYSDATETIME()),
    TongTien  DECIMAL(14,0)     NOT NULL CONSTRAINT DF_PhieuNhap_TongTien DEFAULT (0),  -- trigger TR2 tự tính lại
    GhiChu    NVARCHAR(200)     NULL,
    CONSTRAINT PK_PhieuNhap PRIMARY KEY (MaPN),
    CONSTRAINT FK_PhieuNhap_NhaCungCap FOREIGN KEY (MaNCC) REFERENCES dbo.NhaCungCap (MaNCC),
    CONSTRAINT FK_PhieuNhap_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien (MaNV),
    CONSTRAINT CK_PhieuNhap_TongTien CHECK (TongTien >= 0)
);
GO

CREATE TABLE dbo.CT_PhieuNhap (
    MaPN        INT           NOT NULL,
    MaBT        INT           NOT NULL,
    SoLuong     INT           NOT NULL,
    DonGiaNhap  DECIMAL(12,0) NOT NULL,  -- QT5 (giá nhập < giá bán) kiểm tra trong sp_NhapHang
    CONSTRAINT PK_CT_PhieuNhap PRIMARY KEY (MaPN, MaBT),
    -- Mục 2.3: chỉ bảng này CASCADE vì chi tiết không tồn tại khi không có phiếu
    CONSTRAINT FK_CT_PhieuNhap_PhieuNhap FOREIGN KEY (MaPN) REFERENCES dbo.PhieuNhap (MaPN) ON DELETE CASCADE,
    CONSTRAINT FK_CT_PhieuNhap_BienThe FOREIGN KEY (MaBT) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT CK_CT_PhieuNhap_SoLuong CHECK (SoLuong > 0),
    CONSTRAINT CK_CT_PhieuNhap_DonGiaNhap CHECK (DonGiaNhap > 0)
);
GO

/* =====================================================================
   6. KHUYẾN MÃI
   ===================================================================== */
CREATE TABLE dbo.KhuyenMai (
    MaKM          INT IDENTITY(1,1) NOT NULL,
    MaCode        VARCHAR(20)       NOT NULL,
    TenKM         NVARCHAR(150)     NOT NULL,
    LoaiGiam      VARCHAR(10)       NOT NULL,  -- PHANTRAM | SOTIEN
    GiaTriGiam    DECIMAL(12,0)     NOT NULL,
    DonToiThieu   DECIMAL(12,0)     NOT NULL CONSTRAINT DF_KhuyenMai_DonToiThieu DEFAULT (0),
    GiamToiDa     DECIMAL(12,0)     NULL,      -- trần cho loại %; NULL = không giới hạn
    NgayBatDau    DATETIME2(0)      NOT NULL,
    NgayKetThuc   DATETIME2(0)      NOT NULL,
    SoLuotToiDa   INT               NOT NULL,
    SoLuotDaDung  INT               NOT NULL CONSTRAINT DF_KhuyenMai_SoLuotDaDung DEFAULT (0),
    TrangThai     BIT               NOT NULL CONSTRAINT DF_KhuyenMai_TrangThai DEFAULT (1),
    CONSTRAINT PK_KhuyenMai PRIMARY KEY (MaKM),
    CONSTRAINT UQ_KhuyenMai_MaCode UNIQUE (MaCode),
    CONSTRAINT CK_KhuyenMai_LoaiGiam CHECK (LoaiGiam IN ('PHANTRAM', 'SOTIEN')),
    CONSTRAINT CK_KhuyenMai_GiaTriGiam CHECK (GiaTriGiam > 0),
    CONSTRAINT CK_KhuyenMai_PhanTramToiDa100 CHECK (LoaiGiam <> 'PHANTRAM' OR GiaTriGiam <= 100),
    CONSTRAINT CK_KhuyenMai_DonToiThieu CHECK (DonToiThieu >= 0),
    CONSTRAINT CK_KhuyenMai_GiamToiDa CHECK (GiamToiDa > 0),
    CONSTRAINT CK_KhuyenMai_ThoiHan CHECK (NgayKetThuc > NgayBatDau),
    CONSTRAINT CK_KhuyenMai_SoLuotToiDa CHECK (SoLuotToiDa > 0),
    -- QT13: không dùng quá số lượt
    CONSTRAINT CK_KhuyenMai_SoLuot CHECK (SoLuotDaDung >= 0 AND SoLuotDaDung <= SoLuotToiDa)
);
GO

/* =====================================================================
   7. BÁN HÀNG: HoaDon, CT_HoaDon, ThanhToan
   ===================================================================== */
CREATE TABLE dbo.HoaDon (
    MaHD          INT IDENTITY(1,1) NOT NULL,
    NgayLap       DATETIME2(0)      NOT NULL CONSTRAINT DF_HoaDon_NgayLap DEFAULT (SYSDATETIME()),
    MaKH          INT               NULL,  -- QT12: NULL = khách lẻ
    MaNV          INT               NULL,  -- NULL với đơn online
    KenhBan       VARCHAR(10)       NOT NULL CONSTRAINT DF_HoaDon_KenhBan DEFAULT ('TAIQUAY'),
    MaKM          INT               NULL,  -- QT13: tối đa một mã mỗi hóa đơn
    TongTienHang  DECIMAL(14,0)     NOT NULL CONSTRAINT DF_HoaDon_TongTienHang DEFAULT (0),  -- trigger TR1 tự tính lại
    GiamGiaKM     DECIMAL(14,0)     NOT NULL CONSTRAINT DF_HoaDon_GiamGiaKM DEFAULT (0),
    GiamGiaTV     DECIMAL(14,0)     NOT NULL CONSTRAINT DF_HoaDon_GiamGiaTV DEFAULT (0),
    DiemSuDung    INT               NOT NULL CONSTRAINT DF_HoaDon_DiemSuDung DEFAULT (0),
    DiemTichDuoc  INT               NOT NULL CONSTRAINT DF_HoaDon_DiemTichDuoc DEFAULT (0),
    -- QT8: Tổng tiền hàng - giảm KM - giảm hạng - điểm (1 điểm = 1.000đ)
    ThanhTien     AS CAST(TongTienHang - GiamGiaKM - GiamGiaTV - DiemSuDung * CAST(1000 AS DECIMAL(14,0)) AS DECIMAL(14,0)) PERSISTED,
    TrangThai     VARCHAR(10)       NOT NULL CONSTRAINT DF_HoaDon_TrangThai DEFAULT ('HOANTHANH'),
    CONSTRAINT PK_HoaDon PRIMARY KEY (MaHD),
    CONSTRAINT FK_HoaDon_KhachHang FOREIGN KEY (MaKH) REFERENCES dbo.KhachHang (MaKH),
    CONSTRAINT FK_HoaDon_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien (MaNV),
    CONSTRAINT FK_HoaDon_KhuyenMai FOREIGN KEY (MaKM) REFERENCES dbo.KhuyenMai (MaKM),
    CONSTRAINT CK_HoaDon_KenhBan CHECK (KenhBan IN ('TAIQUAY', 'ONLINE')),
    CONSTRAINT CK_HoaDon_TrangThai CHECK (TrangThai IN ('HOANTHANH', 'DAHUY')),
    -- Mục 2.3: đơn tại quầy phải có thu ngân, đơn online phải có khách
    CONSTRAINT CK_HoaDon_TaiQuayCoThuNgan CHECK (KenhBan <> 'TAIQUAY' OR MaNV IS NOT NULL),
    CONSTRAINT CK_HoaDon_OnlineCoKhach CHECK (KenhBan <> 'ONLINE' OR MaKH IS NOT NULL),
    CONSTRAINT CK_HoaDon_SoTienKhongAm CHECK (TongTienHang >= 0 AND GiamGiaKM >= 0 AND GiamGiaTV >= 0
                                              AND DiemSuDung >= 0 AND DiemTichDuoc >= 0),
    -- Có giảm giá KM thì phải có mã KM
    CONSTRAINT CK_HoaDon_GiamKMCoMa CHECK (MaKM IS NOT NULL OR GiamGiaKM = 0),
    -- QT12: khách lẻ không tích điểm, không dùng điểm, không giảm giá thành viên
    CONSTRAINT CK_HoaDon_KhachLe CHECK (MaKH IS NOT NULL OR (DiemSuDung = 0 AND DiemTichDuoc = 0 AND GiamGiaTV = 0)),
    -- Thành tiền không âm (viết lại biểu thức của cột tính toán)
    CONSTRAINT CK_HoaDon_ThanhTien CHECK (TongTienHang - GiamGiaKM - GiamGiaTV - DiemSuDung * CAST(1000 AS DECIMAL(14,0)) >= 0)
);
GO

CREATE TABLE dbo.CT_HoaDon (
    MaHD       INT           NOT NULL,
    MaBT       INT           NOT NULL,
    SoLuong    INT           NOT NULL,
    DonGia     DECIMAL(12,0) NOT NULL,  -- QT7: giá tại thời điểm bán, không đổi theo BienThe.GiaBan
    ThanhTien  AS CAST(SoLuong * DonGia AS DECIMAL(14,0)) PERSISTED,
    CONSTRAINT PK_CT_HoaDon PRIMARY KEY (MaHD, MaBT),
    CONSTRAINT FK_CT_HoaDon_HoaDon FOREIGN KEY (MaHD) REFERENCES dbo.HoaDon (MaHD),
    CONSTRAINT FK_CT_HoaDon_BienThe FOREIGN KEY (MaBT) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT CK_CT_HoaDon_SoLuong CHECK (SoLuong > 0),
    CONSTRAINT CK_CT_HoaDon_DonGia CHECK (DonGia > 0)
);
GO

-- Mục 1.2 "Thanh toán lưu ở đâu?": 1 hóa đơn có thể có nhiều dòng thanh toán (1NF, mục 2.4)
CREATE TABLE dbo.ThanhToan (
    MaTT           INT IDENTITY(1,1) NOT NULL,
    MaHD           INT               NOT NULL,
    PhuongThuc     VARCHAR(15)       NOT NULL,  -- TIENMAT | THE | CHUYENKHOAN | VIDIENTU
    SoTien         DECIMAL(14,0)     NOT NULL,
    MaGiaoDich     VARCHAR(50)       NULL,      -- mã của ngân hàng/ví; tiền mặt không có
    NgayThanhToan  DATETIME2(0)      NOT NULL CONSTRAINT DF_ThanhToan_NgayThanhToan DEFAULT (SYSDATETIME()),
    TrangThai      VARCHAR(10)       NOT NULL CONSTRAINT DF_ThanhToan_TrangThai DEFAULT ('THANHCONG'),
    CONSTRAINT PK_ThanhToan PRIMARY KEY (MaTT),
    CONSTRAINT FK_ThanhToan_HoaDon FOREIGN KEY (MaHD) REFERENCES dbo.HoaDon (MaHD),
    CONSTRAINT CK_ThanhToan_PhuongThuc CHECK (PhuongThuc IN ('TIENMAT', 'THE', 'CHUYENKHOAN', 'VIDIENTU')),
    CONSTRAINT CK_ThanhToan_SoTien CHECK (SoTien > 0),
    CONSTRAINT CK_ThanhToan_TrangThai CHECK (TrangThai IN ('THANHCONG', 'DAHOAN'))
);
GO

-- Mã giao dịch duy nhất khi có; nhiều dòng tiền mặt được để NULL
CREATE UNIQUE NONCLUSTERED INDEX UQ_ThanhToan_MaGiaoDich
    ON dbo.ThanhToan (MaGiaoDich) WHERE MaGiaoDich IS NOT NULL;
GO

/* =====================================================================
   8. GIỎ HÀNG ONLINE: GioHang, CT_GioHang
   ===================================================================== */
CREATE TABLE dbo.GioHang (
    MaGH         INT IDENTITY(1,1) NOT NULL,
    MaKH         INT               NOT NULL,  -- mua online phải có tài khoản thành viên
    NgayTao      DATETIME2(0)      NOT NULL CONSTRAINT DF_GioHang_NgayTao DEFAULT (SYSDATETIME()),
    NgayCapNhat  DATETIME2(0)      NOT NULL CONSTRAINT DF_GioHang_NgayCapNhat DEFAULT (SYSDATETIME()),
    TrangThai    VARCHAR(10)       NOT NULL CONSTRAINT DF_GioHang_TrangThai DEFAULT ('DANGMUA'),
    MaHD         INT               NULL,      -- gắn khi thanh toán xong (QT-GH3 bước 5)
    CONSTRAINT PK_GioHang PRIMARY KEY (MaGH),
    CONSTRAINT FK_GioHang_KhachHang FOREIGN KEY (MaKH) REFERENCES dbo.KhachHang (MaKH),
    CONSTRAINT FK_GioHang_HoaDon FOREIGN KEY (MaHD) REFERENCES dbo.HoaDon (MaHD),
    -- QT-GH5: DABO = giỏ bỏ quá 7 ngày
    CONSTRAINT CK_GioHang_TrangThai CHECK (TrangThai IN ('DANGMUA', 'DADATHANG', 'DABO')),
    -- QT-GH3 bước 5: chỉ giỏ đã đặt hàng mới có MaHD, và giỏ đã đặt hàng thì bắt buộc có MaHD
    CONSTRAINT CK_GioHang_MaHD CHECK ((TrangThai = 'DADATHANG' AND MaHD IS NOT NULL)
                                   OR (TrangThai <> 'DADATHANG' AND MaHD IS NULL)),
    CONSTRAINT CK_GioHang_NgayCapNhat CHECK (NgayCapNhat >= NgayTao)
);
GO

-- QT-GH1: mỗi khách tối đa một giỏ đang mua
CREATE UNIQUE NONCLUSTERED INDEX UQ_GioHang_MaKH_DangMua
    ON dbo.GioHang (MaKH) WHERE TrangThai = 'DANGMUA';
GO

-- Mục 2.3: một hóa đơn sinh ra từ tối đa một giỏ
CREATE UNIQUE NONCLUSTERED INDEX UQ_GioHang_MaHD
    ON dbo.GioHang (MaHD) WHERE MaHD IS NOT NULL;
GO

-- QT-GH2: bỏ vào giỏ không trừ tồn, không giữ hàng
CREATE TABLE dbo.CT_GioHang (
    MaGH      INT          NOT NULL,
    MaBT      INT          NOT NULL,
    SoLuong   INT          NOT NULL,
    NgayThem  DATETIME2(0) NOT NULL CONSTRAINT DF_CT_GioHang_NgayThem DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_CT_GioHang PRIMARY KEY (MaGH, MaBT),
    CONSTRAINT FK_CT_GioHang_GioHang FOREIGN KEY (MaGH) REFERENCES dbo.GioHang (MaGH),
    CONSTRAINT FK_CT_GioHang_BienThe FOREIGN KEY (MaBT) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT CK_CT_GioHang_SoLuong CHECK (SoLuong > 0)  -- số lượng 0 = xóa dòng (sp_ThemVaoGioHang)
);
GO

/* =====================================================================
   9. ĐỔI TRẢ: PhieuDoiTra, CT_DoiTra
   ===================================================================== */
CREATE TABLE dbo.PhieuDoiTra (
    MaPDT         INT IDENTITY(1,1) NOT NULL,
    MaHD          INT               NOT NULL,
    MaNV          INT               NOT NULL,
    NgayDoiTra    DATETIME2(0)      NOT NULL CONSTRAINT DF_PhieuDoiTra_NgayDoiTra DEFAULT (SYSDATETIME()),
    LoaiPhieu     VARCHAR(3)        NOT NULL,  -- QT15: DOI | QT16: TRA
    LyDo          NVARCHAR(200)     NULL,
    TongTienHoan  DECIMAL(14,0)     NOT NULL CONSTRAINT DF_PhieuDoiTra_TongTienHoan DEFAULT (0),  -- trigger TR5 tự tính
    CONSTRAINT PK_PhieuDoiTra PRIMARY KEY (MaPDT),
    CONSTRAINT FK_PhieuDoiTra_HoaDon FOREIGN KEY (MaHD) REFERENCES dbo.HoaDon (MaHD),
    CONSTRAINT FK_PhieuDoiTra_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien (MaNV),
    CONSTRAINT CK_PhieuDoiTra_LoaiPhieu CHECK (LoaiPhieu IN ('DOI', 'TRA')),
    CONSTRAINT CK_PhieuDoiTra_TongTienHoan CHECK (TongTienHoan >= 0),
    -- QT15: phiếu đổi không hoàn tiền
    CONSTRAINT CK_PhieuDoiTra_DoiKhongHoan CHECK (LoaiPhieu <> 'DOI' OR TongTienHoan = 0)
);
GO

-- Hai khóa ngoại tới BienThe: hàng khách trả (MaBT) và hàng đổi sang (MaBTDoi)
CREATE TABLE dbo.CT_DoiTra (
    MaPDT       INT           NOT NULL,
    MaBT        INT           NOT NULL,
    SoLuong     INT           NOT NULL,
    DonGiaHoan  DECIMAL(12,0) NOT NULL CONSTRAINT DF_CT_DoiTra_DonGiaHoan DEFAULT (0),  -- QT16; phiếu đổi = 0
    MaBTDoi     INT           NULL,      -- chỉ có ở phiếu DOI (TR5 kiểm tra cùng sản phẩm)
    CONSTRAINT PK_CT_DoiTra PRIMARY KEY (MaPDT, MaBT),
    CONSTRAINT FK_CT_DoiTra_PhieuDoiTra FOREIGN KEY (MaPDT) REFERENCES dbo.PhieuDoiTra (MaPDT),
    CONSTRAINT FK_CT_DoiTra_BienThe FOREIGN KEY (MaBT) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT FK_CT_DoiTra_BienTheDoi FOREIGN KEY (MaBTDoi) REFERENCES dbo.BienThe (MaBT),
    CONSTRAINT CK_CT_DoiTra_SoLuong CHECK (SoLuong > 0),
    CONSTRAINT CK_CT_DoiTra_DonGiaHoan CHECK (DonGiaHoan >= 0),
    CONSTRAINT CK_CT_DoiTra_MaBTDoi CHECK (MaBTDoi <> MaBT)  -- đổi sang phải là biến thể khác
);
GO

/* =====================================================================
   KIỂM TRA SAU KHI TẠO: phải đủ 22 bảng
   ===================================================================== */
IF (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0) <> 22
    THROW 50000, N'Số bảng tạo ra khác 22, kiểm tra lại script.', 1;

SELECT t.name AS TenBang,
       (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id) AS SoCot,
       (SELECT COUNT(*) FROM sys.foreign_keys f WHERE f.parent_object_id = t.object_id) AS SoFK,
       (SELECT COUNT(*) FROM sys.check_constraints k WHERE k.parent_object_id = t.object_id) AS SoCheck
FROM sys.tables t
ORDER BY t.name;

SELECT name, collation_name, recovery_model_desc
FROM sys.databases WHERE name = N'QLShopThoiTrang';
GO
