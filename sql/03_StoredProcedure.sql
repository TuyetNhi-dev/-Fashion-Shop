/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 03: 3 kiểu bảng (TVP) và 9 stored procedure (mục 4.2)
   Chạy sau file 02, trước file 04.

   Lưu ý phụ thuộc file 04 (trigger):
   - Procedure KHÔNG tự cộng/trừ tồn kho, không tự tính TongTien phiếu nhập,
     TongTienHoan, không tự hoàn tồn/điểm khi hủy. Các việc đó do trigger
     TR1, TR2, TR5, TR7 làm (mục 4.3). Chưa chạy file 04 thì tồn kho chưa đổi.
   - sp_BanHang tự ghi TongTienHang vào đầu hóa đơn (để tính khuyến mãi);
     TR1 tính lại đúng giá trị đó từ CT_HoaDon.

   Chạy lại được: CREATE TYPE không có OR ALTER, nên đầu file xóa 4 procedure
   dùng TVP rồi xóa 3 kiểu, tạo lại. Chạy lại file này thì chạy lại cả file 09
   (quyền EXECUTE trên procedure và TYPE bị mất khi xóa).

   Mẫu xử lý lỗi dùng chung (mục 4.1): SET XACT_ABORT ON; TRY/CATCH;
   kiểm tra tham số -> BEGIN TRAN -> khóa UPDLOCK -> kiểm tra -> ghi -> COMMIT;
   CATCH: ROLLBACK nếu còn transaction rồi THROW lại lỗi gốc.

   Thứ tự khóa chung để giảm deadlock (mục 5.5):
       (GioHang) -> BienThe -> KhachHang -> HoaDon -> KhuyenMai

   BẢNG MÃ LỖI 500xx (501xx là của trigger, file 04)
   sp_BanHang          50010 danh sách hàng rỗng
                       50011 kênh bán / ngày lập không hợp lệ, tại quầy thiếu thu ngân, online thiếu khách
                       50012 không đủ hàng (QT6)
                       50013 nhân viên không tồn tại hoặc đã nghỉ
                       50014 khách hàng không tồn tại
                       50015 khách không đủ điểm
                       50016 điểm sử dụng không hợp lệ (âm, khách lẻ, vượt số tiền còn phải trả)
                       50017 mã khuyến mãi không tồn tại hoặc không áp dụng được (QT13)
                       50018 phương thức thanh toán / mã giao dịch không hợp lệ
                       50019 biến thể không tồn tại hoặc ngừng kinh doanh
   sp_NhapHang         50020 danh sách rỗng       50021 nhà cung cấp không tồn tại
                       50022 nhân viên không hợp lệ 50023 biến thể không tồn tại
                       50024 giá nhập >= giá bán (QT5)   50025 ngày nhập ở tương lai
   sp_DoiTraHang       50030 danh sách rỗng       50031 loại phiếu không phải DOI/TRA
                       50032 hóa đơn không tồn tại, đã hủy hoặc không có giỏ hàng (đơn tại quầy)
                       50033 nhân viên không hợp lệ
                       50034 đổi sang sản phẩm khác (QT15)
                       50035 MaBTDoi thiếu (phiếu DOI) hoặc thừa (phiếu TRA)
                       50036 hàng trả không có trong hóa đơn gốc (QT14)
                       50037 quá 30 ngày kể từ ngày mua (QT14)
                       50038 hàng đổi sang không tồn tại, ngừng bán hoặc không đủ tồn
                       50039 ngày đổi trả trước ngày mua hoặc ở tương lai
                       (số lượng trả vượt số đã mua: trigger TR5 báo 50105)
   sp_HuyHoaDon        50040 không phải Quản lý/Admin đang làm việc (QT9)
                       50041 hóa đơn không tồn tại   50042 hóa đơn đã hủy
                       50043 hóa đơn đã có phiếu đổi trả (QT9)
   sp_CapNhatGiaBan    50050 tham số sai cách gọi   50051 giá mới / % không hợp lệ
                       50052 không tìm thấy biến thể / sản phẩm
   sp_ThemKhachHang    50060 trùng SĐT (QT10)   50061 SĐT sai định dạng
                       50062 họ tên rỗng        50063 ngày đăng ký ở tương lai
   sp_BaoCaoDoanhThu   50070 khoảng ngày không hợp lệ
   sp_ThemVaoGioHang   50080 khách không tồn tại   50081 biến thể không tồn tại / ngừng bán
                       50082 số lượng âm           50083 vượt tồn hiện tại (QT-GH2)
   sp_ThanhToanGioHang 50090 không có giỏ đang mua   50091 giỏ trống
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   0. XÓA ĐỐI TƯỢNG CŨ ĐỂ TẠO LẠI KIỂU BẢNG
   Kiểu bảng đang được procedure dùng thì không DROP TYPE được.
   ===================================================================== */
DROP PROCEDURE IF EXISTS dbo.sp_ThanhToanGioHang;
DROP PROCEDURE IF EXISTS dbo.sp_BanHang;
DROP PROCEDURE IF EXISTS dbo.sp_NhapHang;
DROP PROCEDURE IF EXISTS dbo.sp_DoiTraHang;
DROP TYPE IF EXISTS dbo.KieuDanhSachHang;
DROP TYPE IF EXISTS dbo.KieuDanhSachNhap;
DROP TYPE IF EXISTS dbo.KieuDanhSachDoiTra;
GO

/* =====================================================================
   1. KIỂU BẢNG (TABLE-VALUED PARAMETER)
   PRIMARY KEY (MaBT): mỗi biến thể một dòng (giống PK của bảng chi tiết)
   và giúp procedure đọc danh sách theo thứ tự MaBT, nên các phiên luôn
   khóa BienThe theo cùng một thứ tự.
   ===================================================================== */

-- Hàng bán: sp_BanHang, sp_ThanhToanGioHang
CREATE TYPE dbo.KieuDanhSachHang AS TABLE (
    MaBT     INT NOT NULL PRIMARY KEY,
    SoLuong  INT NOT NULL CHECK (SoLuong > 0)
);
GO

-- Hàng nhập: sp_NhapHang
CREATE TYPE dbo.KieuDanhSachNhap AS TABLE (
    MaBT        INT           NOT NULL PRIMARY KEY,
    SoLuong     INT           NOT NULL CHECK (SoLuong > 0),
    DonGiaNhap  DECIMAL(12,0) NOT NULL CHECK (DonGiaNhap > 0)
);
GO

-- Hàng đổi trả: sp_DoiTraHang. MaBT = hàng khách trả, MaBTDoi = hàng đổi sang (chỉ phiếu DOI)
CREATE TYPE dbo.KieuDanhSachDoiTra AS TABLE (
    MaBT     INT NOT NULL PRIMARY KEY,
    SoLuong  INT NOT NULL CHECK (SoLuong > 0),
    MaBTDoi  INT NULL,
    CHECK (MaBTDoi <> MaBT)
);
GO

/* =====================================================================
   P1. sp_BanHang: lập hóa đơn hoàn chỉnh (tại quầy hoặc online)
   QT6  không bán vượt tồn: khóa BienThe bằng UPDLOCK, ROWLOCK rồi mới kiểm tra
        (mục 5.1 cách 1); TR1 trừ tồn khi INSERT CT_HoaDon.
   QT7  DonGia = GiaBan đọc được trong lúc giữ khóa; nếu tại @NgayLap biến thể
        đang trong một đợt sale (bảng Sale/CT_Sale của file 12) thì DonGia = giá sale.
   QT8  Tổng tiền hàng -> trừ KM -> trừ hạng (% phần còn lại) -> trừ điểm.
        GiamGiaKM, GiamGiaTV làm tròn XUỐNG hàng nghìn.
   QT10 DiemTichDuoc = FLOOR(ThanhTien / 10000); TongChiTieu += ThanhTien.
   QT12 Khách lẻ: không điểm, không giảm giá thành viên.
   QT13 Mã KM qua fn_TinhGiamGiaKM; NULL = không áp dụng được -> 50017.
   Thanh toán ghi ngay trên hóa đơn (PhuongThuc, MaGiaoDich); số tiền = ThanhTien.
   Một hóa đơn chỉ trả bằng một phương thức (ví dụ không chia một phần tiền mặt,
   một phần thẻ); muốn chia thì phải tách lại bảng thanh toán riêng.
   @NgayLap: để NULL = bây giờ; truyền ngày quá khứ để nạp dữ liệu mẫu.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_BanHang
    @MaNV        INT          = NULL,       -- thu ngân; NULL với đơn ONLINE
    @MaKH        INT          = NULL,       -- NULL = khách lẻ
    @DanhSach    dbo.KieuDanhSachHang READONLY,
    @MaCode      VARCHAR(20)  = NULL,       -- mã khuyến mãi, tối đa 1 mã
    @DiemSuDung  INT          = 0,          -- 1 điểm = 1.000đ
    @KenhBan     VARCHAR(10)  = 'TAIQUAY',  -- TAIQUAY | ONLINE
    @PhuongThuc  VARCHAR(15)  = 'TIENMAT',  -- TIENMAT | THE | CHUYENKHOAN | VIDIENTU
    @MaGiaoDich  VARCHAR(50)  = NULL,       -- bắt buộc khi không phải tiền mặt
    @NgayLap     DATETIME2(0) = NULL,
    @MaHD        INT          = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Ngay          DATETIME2(0)  = ISNULL(@NgayLap, SYSDATETIME()),
            @Loi           NVARCHAR(2048),
            @MaBTLoi       INT,
            @SKULoi        VARCHAR(30),
            @TonLoi        INT,
            @CanLoi        INT,
            @DiemHienCo    INT,
            @TyLeGiam      DECIMAL(5,2)  = 0,
            @MaKM          INT,
            @TongTienHang  DECIMAL(14,0),
            @GiamGiaKM     DECIMAL(14,0) = 0,
            @GiamGiaTV     DECIMAL(14,0) = 0,
            @ConPhaiTra    DECIMAL(14,0),
            @ThanhTien     DECIMAL(14,0),
            @DiemTichDuoc  INT           = 0;

    -- Hàng đã khóa: chép giá và tồn tại thời điểm khóa
    DECLARE @Hang TABLE (
        MaBT        INT           NOT NULL PRIMARY KEY,
        SKU         VARCHAR(30)   NOT NULL,
        GiaBan      DECIMAL(12,0) NOT NULL,
        SoLuongTon  INT           NOT NULL,
        DangBan     BIT           NOT NULL,
        SoLuong     INT           NOT NULL
    );

    BEGIN TRY
        /* ---------- Kiểm tra tham số (chưa khóa gì) ---------- */
        SET @DiemSuDung = ISNULL(@DiemSuDung, 0);
        SET @MaCode     = NULLIF(TRIM(@MaCode), '');
        SET @MaGiaoDich = NULLIF(TRIM(@MaGiaoDich), '');

        IF NOT EXISTS (SELECT 1 FROM @DanhSach)
            THROW 50010, N'Hóa đơn phải có ít nhất một mặt hàng.', 1;

        IF @KenhBan IS NULL OR @KenhBan NOT IN ('TAIQUAY', 'ONLINE')
            THROW 50011, N'Kênh bán phải là TAIQUAY hoặc ONLINE.', 1;
        IF @KenhBan = 'TAIQUAY' AND @MaNV IS NULL
            THROW 50011, N'Hóa đơn tại quầy phải có thu ngân (@MaNV).', 1;
        IF @KenhBan = 'ONLINE' AND @MaKH IS NULL
            THROW 50011, N'Đơn online phải có tài khoản thành viên (@MaKH).', 1;
        -- Cho phép lệch 1 giây vì DATETIME2(0) làm tròn giây lên
        IF @NgayLap > DATEADD(SECOND, 1, SYSDATETIME())
            THROW 50011, N'Ngày lập hóa đơn không được ở tương lai.', 1;

        IF @MaNV IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MaNV = @MaNV AND TrangThai = 1)
            THROW 50013, N'Nhân viên không tồn tại hoặc đã nghỉ việc.', 1;

        IF @DiemSuDung < 0
            THROW 50016, N'Số điểm sử dụng không được âm.', 1;
        IF @DiemSuDung > 0 AND @MaKH IS NULL
            THROW 50016, N'Khách lẻ không được dùng điểm (QT12).', 1;

        IF @PhuongThuc IS NULL OR @PhuongThuc NOT IN ('TIENMAT', 'THE', 'CHUYENKHOAN', 'VIDIENTU')
            THROW 50018, N'Phương thức thanh toán phải là TIENMAT, THE, CHUYENKHOAN hoặc VIDIENTU.', 1;
        IF @PhuongThuc <> 'TIENMAT' AND @MaGiaoDich IS NULL
            THROW 50018, N'Thanh toán thẻ, chuyển khoản hoặc ví điện tử phải có mã giao dịch.', 1;
        IF @PhuongThuc = 'TIENMAT' AND @MaGiaoDich IS NOT NULL
            THROW 50018, N'Thanh toán tiền mặt không có mã giao dịch.', 1;

        BEGIN TRANSACTION;

        /* ---------- Bước 1: khóa BienThe (QT6, mục 5.1 và 5.4) ----------
           UPDLOCK: hai phiên không cùng "đọc để ghi" một dòng tồn kho;
           phiên sau chờ phiên trước COMMIT rồi đọc tồn đã trừ.
           Khóa U giữ tới hết transaction, kể cả ở READ COMMITTED. */
        INSERT @Hang (MaBT, SKU, GiaBan, SoLuongTon, DangBan, SoLuong)
        SELECT bt.MaBT, bt.SKU, bt.GiaBan, bt.SoLuongTon,
               IIF(bt.TrangThai = 1 AND sp.TrangThai = 1, 1, 0),
               d.SoLuong
        FROM @DanhSach AS d
        JOIN dbo.BienThe AS bt WITH (UPDLOCK, ROWLOCK) ON bt.MaBT = d.MaBT
        JOIN dbo.SanPham AS sp ON sp.MaSP = bt.MaSP;

        SELECT TOP (1) @MaBTLoi = d.MaBT
        FROM @DanhSach AS d
        WHERE NOT EXISTS (SELECT 1 FROM @Hang AS h WHERE h.MaBT = d.MaBT AND h.DangBan = 1)
        ORDER BY d.MaBT;
        IF @MaBTLoi IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Biến thể MaBT = ', @MaBTLoi, N' không tồn tại hoặc đã ngừng kinh doanh.');
            THROW 50019, @Loi, 1;
        END

        SELECT TOP (1) @SKULoi = SKU, @TonLoi = SoLuongTon, @CanLoi = SoLuong
        FROM @Hang
        WHERE SoLuongTon < SoLuong
        ORDER BY MaBT;
        IF @SKULoi IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Không đủ hàng cho ', @SKULoi, N': tồn ', @TonLoi, N', cần ', @CanLoi);
            THROW 50012, @Loi, 1;
        END

        /* Giá sale (file 12): cùng quy tắc với F7 fn_GiaBanHienTai. Bảng Sale chỉ có sau
           file 12 (file 05 nạp dữ liệu mẫu trước đó) nên kiểm OBJECT_ID trước; câu UPDATE
           chỉ được biên dịch khi chạy tới (deferred name resolution), nên thiếu bảng không lỗi. */
        IF OBJECT_ID(N'dbo.CT_Sale') IS NOT NULL
            UPDATE h SET GiaBan = x.GiaSale
            FROM @Hang AS h
            CROSS APPLY (SELECT MIN(c.GiaSale) AS GiaSale
                         FROM dbo.CT_Sale AS c
                         JOIN dbo.Sale AS s ON s.MaSale = c.MaSale
                         WHERE c.MaBT = h.MaBT AND s.TrangThai = 1
                           AND @Ngay BETWEEN s.NgayBatDau AND s.NgayKetThuc) AS x
            WHERE x.GiaSale < h.GiaBan;

        SELECT @TongTienHang = SUM(CAST(SoLuong AS DECIMAL(14,0)) * GiaBan) FROM @Hang;

        /* ---------- Bước 2: khóa KhachHang (điểm, hạng) ---------- */
        IF @MaKH IS NOT NULL
        BEGIN
            SELECT @DiemHienCo = kh.DiemTichLuy,
                   @TyLeGiam   = h.TyLeGiam
            FROM dbo.KhachHang AS kh WITH (UPDLOCK, ROWLOCK)
            JOIN dbo.HangThanhVien AS h ON h.MaHang = kh.MaHang
            WHERE kh.MaKH = @MaKH;

            IF @DiemHienCo IS NULL
                THROW 50014, N'Khách hàng không tồn tại.', 1;
            IF @DiemSuDung > @DiemHienCo
            BEGIN
                SET @Loi = CONCAT(N'Khách chỉ có ', @DiemHienCo, N' điểm.');
                THROW 50015, @Loi, 1;
            END
        END

        /* ---------- Bước 3: khóa KhuyenMai và tính giảm giá (QT13) ----------
           Khóa theo khóa chính để chắc chắn khóa dòng dữ liệu (không chỉ khóa
           index MaCode); hai đơn cùng dùng mã có lượt cuối thì đơn sau chờ. */
        IF @MaCode IS NOT NULL
        BEGIN
            SELECT @MaKM = MaKM FROM dbo.KhuyenMai WHERE MaCode = @MaCode;
            IF @MaKM IS NULL
            BEGIN
                SET @Loi = CONCAT(N'Mã khuyến mãi ', @MaCode, N' không tồn tại.');
                THROW 50017, @Loi, 1;
            END

            SELECT @MaKM = MaKM FROM dbo.KhuyenMai WITH (UPDLOCK, ROWLOCK) WHERE MaKM = @MaKM;

            SET @GiamGiaKM = dbo.fn_TinhGiamGiaKM(@MaKM, @TongTienHang, @Ngay);
            IF @GiamGiaKM IS NULL
            BEGIN
                SET @Loi = CONCAT(N'Mã khuyến mãi ', @MaCode,
                                  N' không áp dụng được: đang tắt, ngoài thời hạn, đã hết lượt hoặc đơn chưa đạt giá trị tối thiểu.');
                THROW 50017, @Loi, 1;
            END
        END

        /* ---------- Tính tiền theo QT8 ---------- */
        -- Giảm theo hạng trên phần còn lại sau KM, làm tròn xuống hàng nghìn
        SET @GiamGiaTV  = FLOOR((@TongTienHang - @GiamGiaKM) * @TyLeGiam / 100000) * 1000;
        SET @ConPhaiTra = @TongTienHang - @GiamGiaKM - @GiamGiaTV;

        IF CAST(@DiemSuDung AS DECIMAL(14,0)) * 1000 > @ConPhaiTra
        BEGIN
            SET @Loi = CONCAT(N'Dùng ', @DiemSuDung, N' điểm vượt số tiền còn phải trả (', @ConPhaiTra,
                              N'đ). Tối đa ', FLOOR(@ConPhaiTra / 1000), N' điểm.');
            THROW 50016, @Loi, 1;
        END

        SET @ThanhTien = @ConPhaiTra - CAST(@DiemSuDung AS DECIMAL(14,0)) * 1000;
        IF @MaKH IS NOT NULL
            SET @DiemTichDuoc = CAST(FLOOR(@ThanhTien / 10000) AS INT);  -- QT10

        /* ---------- Ghi hóa đơn ---------- */
        INSERT dbo.HoaDon (NgayLap, MaKH, MaNV, KenhBan, MaKM,
                           TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc, TrangThai,
                           PhuongThuc, MaGiaoDich)
        VALUES (@Ngay, @MaKH, @MaNV, @KenhBan, @MaKM,
                @TongTienHang, @GiamGiaKM, @GiamGiaTV, @DiemSuDung, @DiemTichDuoc, 'HOANTHANH',
                @PhuongThuc, @MaGiaoDich);
        SET @MaHD = SCOPE_IDENTITY();

        -- QT7: chép giá tại thời điểm bán. TR1 trừ tồn và tính lại TongTienHang.
        INSERT dbo.CT_HoaDon (MaHD, MaBT, SoLuong, DonGia)
        SELECT @MaHD, MaBT, SoLuong, GiaBan
        FROM @Hang;

        -- QT10, QT11: trừ điểm đã dùng, cộng điểm mới, cộng chi tiêu; TR4 xét lại hạng
        IF @MaKH IS NOT NULL
            UPDATE dbo.KhachHang
            SET DiemTichLuy = DiemTichLuy - @DiemSuDung + @DiemTichDuoc,
                TongChiTieu = TongChiTieu + @ThanhTien
            WHERE MaKH = @MaKH;

        -- QT13: dùng thêm một lượt (CK_KhuyenMai_SoLuot chặn vượt SoLuotToiDa)
        IF @MaKM IS NOT NULL
            UPDATE dbo.KhuyenMai
            SET SoLuotDaDung = SoLuotDaDung + 1
            WHERE MaKM = @MaKM;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P2. sp_NhapHang: lập phiếu nhập nhiều dòng
   QT4  TR2 cộng tồn và tính PhieuNhap.TongTien khi INSERT CT_PhieuNhap.
   QT5  Giá nhập < giá bán hiện hành (đọc trong lúc khóa BienThe, nên không
        bị đổi giá chen vào giữa lúc kiểm tra và lúc ghi).
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_NhapHang
    @MaNCC     INT,
    @MaNV      INT,
    @DanhSach  dbo.KieuDanhSachNhap READONLY,
    @GhiChu    NVARCHAR(200) = NULL,
    @NgayNhap  DATETIME2(0)  = NULL,
    @MaPN      INT           = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Ngay     DATETIME2(0) = ISNULL(@NgayNhap, SYSDATETIME()),
            @Loi      NVARCHAR(2048),
            @MaBTLoi  INT,
            @SKULoi   VARCHAR(30),
            @GiaNhap  DECIMAL(12,0),
            @GiaBan   DECIMAL(12,0);

    DECLARE @Hang TABLE (
        MaBT        INT           NOT NULL PRIMARY KEY,
        SKU         VARCHAR(30)   NOT NULL,
        GiaBan      DECIMAL(12,0) NOT NULL,
        DonGiaNhap  DECIMAL(12,0) NOT NULL
    );

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM @DanhSach)
            THROW 50020, N'Phiếu nhập phải có ít nhất một mặt hàng.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.NhaCungCap WHERE MaNCC = @MaNCC)
            THROW 50021, N'Nhà cung cấp không tồn tại.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MaNV = @MaNV AND TrangThai = 1)
            THROW 50022, N'Nhân viên không tồn tại hoặc đã nghỉ việc.', 1;
        IF @NgayNhap > DATEADD(SECOND, 1, SYSDATETIME())
            THROW 50025, N'Ngày nhập không được ở tương lai.', 1;

        BEGIN TRANSACTION;

        INSERT @Hang (MaBT, SKU, GiaBan, DonGiaNhap)
        SELECT bt.MaBT, bt.SKU, bt.GiaBan, d.DonGiaNhap
        FROM @DanhSach AS d
        JOIN dbo.BienThe AS bt WITH (UPDLOCK, ROWLOCK) ON bt.MaBT = d.MaBT;

        SELECT TOP (1) @MaBTLoi = d.MaBT
        FROM @DanhSach AS d
        WHERE NOT EXISTS (SELECT 1 FROM @Hang AS h WHERE h.MaBT = d.MaBT)
        ORDER BY d.MaBT;
        IF @MaBTLoi IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Biến thể MaBT = ', @MaBTLoi, N' không tồn tại.');
            THROW 50023, @Loi, 1;
        END

        -- QT5
        SELECT TOP (1) @SKULoi = SKU, @GiaNhap = DonGiaNhap, @GiaBan = GiaBan
        FROM @Hang
        WHERE DonGiaNhap >= GiaBan
        ORDER BY MaBT;
        IF @SKULoi IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Giá nhập của ', @SKULoi, N' (', @GiaNhap, N'đ) phải nhỏ hơn giá bán (', @GiaBan, N'đ).');
            THROW 50024, @Loi, 1;
        END

        -- TongTien để mặc định 0, TR2 tính lại từ chi tiết
        INSERT dbo.PhieuNhap (MaNCC, MaNV, NgayNhap, GhiChu)
        VALUES (@MaNCC, @MaNV, @Ngay, @GhiChu);
        SET @MaPN = SCOPE_IDENTITY();

        INSERT dbo.CT_PhieuNhap (MaPN, MaBT, SoLuong, DonGiaNhap)
        SELECT @MaPN, MaBT, SoLuong, DonGiaNhap
        FROM @DanhSach;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P3. sp_DoiTraHang: đổi size/màu (DOI) hoặc trả hàng hoàn tiền (TRA)
   QT14 Trong 30 ngày kể từ ngày mua; hàng trả phải có trong hóa đơn gốc.
        Tổng số lượng đổi trả (cộng cả các phiếu trước) không vượt số đã mua:
        để trigger TR5 kiểm tra (lỗi 50105), procedure không kiểm tra lại.
   QT15 DOI: cùng sản phẩm, không hoàn tiền (DonGiaHoan = 0, TongTienHoan = 0).
        Hàng đổi sang phải còn bán và đủ tồn. TR5 nhập lại hàng trả, xuất hàng đổi.
   QT16 TRA: DonGiaHoan = ROUND(DonGia × ThanhTien / TongTienHang, -3);
        trừ TongChiTieu và điểm FLOOR(tiền hoàn / 10000) của khách; TR4 xét lại hạng.
   Khóa: BienThe (hàng trả + hàng đổi) -> KhachHang -> HoaDon gốc (UPDLOCK),
   nên không chạy song song được với sp_HuyHoaDon trên cùng hóa đơn.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_DoiTraHang
    @MaHD        INT,
    @MaNV        INT,
    @LoaiPhieu   VARCHAR(3),                -- DOI | TRA
    @DanhSach    dbo.KieuDanhSachDoiTra READONLY,
    @LyDo        NVARCHAR(200) = NULL,
    @NgayDoiTra  DATETIME2(0)  = NULL,
    @MaPDT       INT           = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Ngay          DATETIME2(0) = ISNULL(@NgayDoiTra, SYSDATETIME()),
            @Loi           NVARCHAR(2048),
            @MaKH          INT,
            @MaGH          INT,
            @NgayLap       DATETIME2(0),
            @TrangThaiHD   VARCHAR(10),
            @TongTienHang  DECIMAL(14,0),
            @ThanhTienHD   DECIMAL(14,0),
            @DiemHienCo    INT,
            @MaBTLoi       INT,
            @SKULoi        NVARCHAR(100),   -- có lúc chứa "SKU trả sang SKU đổi"
            @TonLoi        INT,
            @CanLoi        INT,
            @TienHoan      DECIMAL(14,0),
            @DiemTru       INT;

    DECLARE @BienThe TABLE (
        MaBT        INT         NOT NULL PRIMARY KEY,
        MaSP        INT         NOT NULL,
        SKU         VARCHAR(30) NOT NULL,
        SoLuongTon  INT         NOT NULL,
        DangBan     BIT         NOT NULL
    );

    BEGIN TRY
        /* ---------- Kiểm tra tham số ---------- */
        IF @LoaiPhieu IS NULL OR @LoaiPhieu NOT IN ('DOI', 'TRA')
            THROW 50031, N'Loại phiếu phải là DOI (đổi hàng) hoặc TRA (trả hàng).', 1;
        IF NOT EXISTS (SELECT 1 FROM @DanhSach)
            THROW 50030, N'Phiếu đổi trả phải có ít nhất một mặt hàng.', 1;
        IF @LoaiPhieu = 'DOI' AND EXISTS (SELECT 1 FROM @DanhSach WHERE MaBTDoi IS NULL)
            THROW 50035, N'Phiếu đổi phải ghi biến thể đổi sang (MaBTDoi) cho mọi dòng.', 1;
        IF @LoaiPhieu = 'TRA' AND EXISTS (SELECT 1 FROM @DanhSach WHERE MaBTDoi IS NOT NULL)
            THROW 50035, N'Phiếu trả không có hàng đổi sang (MaBTDoi phải để trống).', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.NhanVien WHERE MaNV = @MaNV AND TrangThai = 1)
            THROW 50033, N'Nhân viên không tồn tại hoặc đã nghỉ việc.', 1;
        IF @NgayDoiTra > DATEADD(SECOND, 1, SYSDATETIME())
            THROW 50039, N'Ngày đổi trả không được ở tương lai.', 1;

        -- MaKH của hóa đơn không bao giờ đổi, đọc trước để biết khóa dòng khách nào
        SELECT @MaKH = MaKH FROM dbo.HoaDon WHERE MaHD = @MaHD;
        IF @@ROWCOUNT = 0
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHD, N' không tồn tại.');
            THROW 50032, @Loi, 1;
        END

        -- Phiếu đổi trả thuộc giỏ hàng: chỉ đơn có giỏ (đơn online) mới đổi trả được
        SELECT @MaGH = MaGH FROM dbo.GioHang WHERE MaHD = @MaHD;
        IF @MaGH IS NULL
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHD, N' không có giỏ hàng (đơn tại quầy), không lập phiếu đổi trả được.');
            THROW 50032, @Loi, 1;
        END

        BEGIN TRANSACTION;

        /* ---------- Khóa theo thứ tự BienThe -> KhachHang -> HoaDon ---------- */
        INSERT @BienThe (MaBT, MaSP, SKU, SoLuongTon, DangBan)
        SELECT bt.MaBT, bt.MaSP, bt.SKU, bt.SoLuongTon,
               IIF(bt.TrangThai = 1 AND sp.TrangThai = 1, 1, 0)
        FROM (SELECT MaBT FROM @DanhSach
              UNION
              SELECT MaBTDoi FROM @DanhSach WHERE MaBTDoi IS NOT NULL) AS c
        JOIN dbo.BienThe AS bt WITH (UPDLOCK, ROWLOCK) ON bt.MaBT = c.MaBT
        JOIN dbo.SanPham AS sp ON sp.MaSP = bt.MaSP;

        IF @MaKH IS NOT NULL
            SELECT @DiemHienCo = DiemTichLuy
            FROM dbo.KhachHang WITH (UPDLOCK, ROWLOCK)
            WHERE MaKH = @MaKH;

        SELECT @NgayLap      = NgayLap,
               @TrangThaiHD  = TrangThai,
               @TongTienHang = TongTienHang,
               @ThanhTienHD  = ThanhTien
        FROM dbo.HoaDon WITH (UPDLOCK, ROWLOCK)
        WHERE MaHD = @MaHD;

        /* ---------- Kiểm tra nghiệp vụ ---------- */
        IF @TrangThaiHD = 'DAHUY'
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHD, N' đã hủy, không đổi trả được.');
            THROW 50032, @Loi, 1;
        END

        IF @Ngay < @NgayLap
            THROW 50039, N'Ngày đổi trả không được trước ngày mua.', 1;

        -- QT14: 30 ngày tính theo ngày lịch
        IF DATEDIFF(DAY, @NgayLap, @Ngay) > 30
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHD, N' mua ngày ', CONVERT(CHAR(10), @NgayLap, 103),
                              N', đã quá 30 ngày nên không nhận đổi trả.');
            THROW 50037, @Loi, 1;
        END

        -- QT14: hàng trả phải có trong hóa đơn gốc
        SELECT TOP (1) @MaBTLoi = d.MaBT
        FROM @DanhSach AS d
        WHERE NOT EXISTS (SELECT 1 FROM dbo.CT_HoaDon AS ct WHERE ct.MaHD = @MaHD AND ct.MaBT = d.MaBT)
        ORDER BY d.MaBT;
        IF @MaBTLoi IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Biến thể MaBT = ', @MaBTLoi, N' không có trong hóa đơn ', @MaHD, N'.');
            THROW 50036, @Loi, 1;
        END

        IF @LoaiPhieu = 'DOI'
        BEGIN
            -- Hàng đổi sang phải tồn tại và đang bán
            SELECT TOP (1) @MaBTLoi = d.MaBTDoi
            FROM @DanhSach AS d
            LEFT JOIN @BienThe AS doi ON doi.MaBT = d.MaBTDoi
            WHERE doi.MaBT IS NULL OR doi.DangBan = 0
            ORDER BY d.MaBT;
            IF @MaBTLoi IS NOT NULL
            BEGIN
                SET @Loi = CONCAT(N'Biến thể đổi sang MaBT = ', @MaBTLoi, N' không tồn tại hoặc đã ngừng kinh doanh.');
                THROW 50038, @Loi, 1;
            END

            -- QT15: chỉ đổi size/màu của cùng sản phẩm
            SELECT TOP (1) @SKULoi = CONCAT(tra.SKU, N' sang ', doi.SKU)
            FROM @DanhSach AS d
            JOIN @BienThe AS tra ON tra.MaBT = d.MaBT
            JOIN @BienThe AS doi ON doi.MaBT = d.MaBTDoi
            WHERE doi.MaSP <> tra.MaSP
            ORDER BY d.MaBT;
            IF @SKULoi IS NOT NULL
            BEGIN
                SET @Loi = CONCAT(N'Chỉ được đổi sang size hoặc màu khác của cùng sản phẩm, không đổi ', @SKULoi, N'.');
                THROW 50034, @Loi, 1;
            END

            -- Hàng đổi sang phải đủ tồn (nhiều dòng có thể cùng đổi sang một biến thể)
            SELECT TOP (1) @SKULoi = doi.SKU, @TonLoi = doi.SoLuongTon, @CanLoi = c.SoLuong
            FROM (SELECT MaBTDoi, SUM(SoLuong) AS SoLuong FROM @DanhSach GROUP BY MaBTDoi) AS c
            JOIN @BienThe AS doi ON doi.MaBT = c.MaBTDoi
            WHERE doi.SoLuongTon < c.SoLuong
            ORDER BY doi.MaBT;
            IF @TonLoi IS NOT NULL
            BEGIN
                SET @Loi = CONCAT(N'Không đủ hàng để đổi sang ', @SKULoi, N': tồn ', @TonLoi, N', cần ', @CanLoi);
                THROW 50038, @Loi, 1;
            END
        END

        /* ---------- Ghi phiếu ---------- */
        -- TongTienHoan để mặc định 0, TR5 tính lại từ chi tiết
        INSERT dbo.PhieuDoiTra (MaGH, MaNV, NgayDoiTra, LoaiPhieu, LyDo)
        VALUES (@MaGH, @MaNV, @Ngay, @LoaiPhieu, @LyDo);
        SET @MaPDT = SCOPE_IDENTITY();

        -- QT16: hoàn theo giá khách đã thực trả; QT15: phiếu đổi không hoàn
        INSERT dbo.CT_DoiTra (MaPDT, MaBT, SoLuong, DonGiaHoan, MaBTDoi)
        SELECT @MaPDT, d.MaBT, d.SoLuong,
               IIF(@LoaiPhieu = 'TRA', ROUND(ct.DonGia * @ThanhTienHD / @TongTienHang, -3), 0),
               d.MaBTDoi
        FROM @DanhSach AS d
        JOIN dbo.CT_HoaDon AS ct ON ct.MaHD = @MaHD AND ct.MaBT = d.MaBT;

        -- QT16: trừ chi tiêu và điểm của khách (không để âm nếu khách đã tiêu điểm)
        IF @LoaiPhieu = 'TRA' AND @MaKH IS NOT NULL
        BEGIN
            SELECT @TienHoan = SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaHoan)
            FROM dbo.CT_DoiTra
            WHERE MaPDT = @MaPDT;

            SET @DiemTru = CAST(FLOOR(@TienHoan / 10000) AS INT);

            UPDATE dbo.KhachHang
            SET TongChiTieu = IIF(TongChiTieu > @TienHoan, TongChiTieu - @TienHoan, 0),
                DiemTichLuy = IIF(DiemTichLuy > @DiemTru, DiemTichLuy - @DiemTru, 0)
            WHERE MaKH = @MaKH;
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P4. sp_HuyHoaDon: hủy hóa đơn (QT9)
   Chỉ Quản lý hoặc Admin đang làm việc. Hóa đơn đã có phiếu đổi trả thì không hủy.
   Procedure chỉ đổi TrangThai sang DAHUY; TR7 hoàn tồn, điểm, chi tiêu,
   lượt khuyến mãi; khoản thanh toán trên hóa đơn coi như đã hoàn.
   Khóa trước BienThe và KhachHang mà TR7 sẽ sửa, để giữ đúng thứ tự khóa
   BienThe -> KhachHang -> HoaDon như sp_BanHang, sp_DoiTraHang.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_HuyHoaDon
    @MaHD  INT,
    @MaNV  INT   -- người hủy
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Loi        NVARCHAR(2048),
            @MaKH       INT,
            @TrangThai  VARCHAR(10),
            @Dem        INT;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1
                       FROM dbo.NhanVien AS nv
                       JOIN dbo.VaiTro   AS vt ON vt.MaVaiTro = nv.MaVaiTro
                       WHERE nv.MaNV = @MaNV
                         AND nv.TrangThai = 1
                         AND vt.TenVaiTro IN (N'Quản lý', N'Admin'))
            THROW 50040, N'Chỉ Quản lý hoặc Admin đang làm việc mới được hủy hóa đơn.', 1;

        SELECT @MaKH = MaKH FROM dbo.HoaDon WHERE MaHD = @MaHD;
        IF @@ROWCOUNT = 0
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHD, N' không tồn tại.');
            THROW 50041, @Loi, 1;
        END

        BEGIN TRANSACTION;

        -- Đọc một cột của BienThe: nếu chỉ COUNT(*) thì optimizer có thể bỏ JOIN
        -- (khóa ngoại tin cậy) và không khóa dòng nào
        SELECT @Dem = COUNT(bt.SoLuongTon)
        FROM dbo.CT_HoaDon AS ct
        JOIN dbo.BienThe AS bt WITH (UPDLOCK, ROWLOCK) ON bt.MaBT = ct.MaBT
        WHERE ct.MaHD = @MaHD;

        IF @MaKH IS NOT NULL
            SELECT @Dem = DiemTichLuy
            FROM dbo.KhachHang WITH (UPDLOCK, ROWLOCK)
            WHERE MaKH = @MaKH;

        SELECT @TrangThai = TrangThai
        FROM dbo.HoaDon WITH (UPDLOCK, ROWLOCK)
        WHERE MaHD = @MaHD;

        IF @TrangThai = 'DAHUY'
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHD, N' đã bị hủy trước đó.');
            THROW 50042, @Loi, 1;
        END

        IF EXISTS (SELECT 1 FROM dbo.PhieuDoiTra AS p JOIN dbo.GioHang AS g ON g.MaGH = p.MaGH WHERE g.MaHD = @MaHD)
        BEGIN
            SET @Loi = CONCAT(N'Hóa đơn ', @MaHD, N' đã có phiếu đổi trả, không hủy được.');
            THROW 50043, @Loi, 1;
        END

        UPDATE dbo.HoaDon SET TrangThai = 'DAHUY' WHERE MaHD = @MaHD;  -- TR7 làm phần hoàn lại

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P5. sp_CapNhatGiaBan: đổi giá (QT2, TR3 ghi LichSuGia)
   Cách 1: @MaBT + @GiaMoi       -> đổi giá một biến thể.
   Cách 2: @MaSP + @PhanTram     -> mọi biến thể của sản phẩm tăng/giảm %,
           giá mới làm tròn tới hàng nghìn (ví dụ +10% của 219.000 = 241.000).
   Hóa đơn cũ không bị ảnh hưởng vì CT_HoaDon lưu DonGia riêng (QT7).
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_CapNhatGiaBan
    @MaBT      INT           = NULL,
    @GiaMoi    DECIMAL(12,0) = NULL,
    @MaSP      INT           = NULL,
    @PhanTram  DECIMAL(5,2)  = NULL    -- +10 = tăng 10%, -20 = giảm 20%
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF NOT (   (@MaBT IS NOT NULL AND @GiaMoi IS NOT NULL AND @MaSP IS NULL AND @PhanTram IS NULL)
                OR (@MaBT IS NULL AND @GiaMoi IS NULL AND @MaSP IS NOT NULL AND @PhanTram IS NOT NULL))
            THROW 50050, N'Truyền (@MaBT, @GiaMoi) để đổi giá một biến thể, hoặc (@MaSP, @PhanTram) để đổi theo % cả sản phẩm.', 1;
        IF @GiaMoi <= 0
            THROW 50051, N'Giá bán mới phải lớn hơn 0 (QT2).', 1;
        IF @PhanTram <= -100
            THROW 50051, N'Phần trăm giảm phải nhỏ hơn 100%.', 1;

        IF @MaBT IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.BienThe WHERE MaBT = @MaBT)
            THROW 50052, N'Biến thể không tồn tại.', 1;
        IF @MaSP IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.BienThe WHERE MaSP = @MaSP)
            THROW 50052, N'Sản phẩm không tồn tại hoặc chưa có biến thể.', 1;

        BEGIN TRANSACTION;

        IF @MaBT IS NOT NULL
            UPDATE dbo.BienThe
            SET GiaBan = @GiaMoi
            WHERE MaBT = @MaBT;
        ELSE
            -- Giá quá nhỏ có thể tròn về 0: CK_BienThe_GiaBan chặn (lỗi 547)
            UPDATE dbo.BienThe
            SET GiaBan = ROUND(GiaBan * (100 + @PhanTram) / 100, -3)
            WHERE MaSP = @MaSP;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P6. sp_ThemKhachHang: đăng ký thành viên (QT10)
   UPDLOCK + HOLDLOCK khi kiểm tra trùng SĐT: khóa khoảng khóa SĐT đó trên
   UQ_KhachHang_SoDienThoai. Hai thu ngân đăng ký cùng số một lúc thì người
   sau phải chờ, rồi thấy số đã có và nhận lỗi 50060 (thay vì lỗi 2627).
   Hạng mặc định 1 (Thường); TR4 xét hạng.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_ThemKhachHang
    @HoTen        NVARCHAR(100),
    @SoDienThoai  VARCHAR(15),
    @Email        VARCHAR(100)  = NULL,
    @NgaySinh     DATE          = NULL,
    @GioiTinh     NVARCHAR(5)   = NULL,   -- N'Nam' | N'Nữ'
    @DiaChi       NVARCHAR(200) = NULL,
    @NgayDangKy   DATE          = NULL,   -- NULL = hôm nay; truyền ngày cũ để nạp dữ liệu mẫu
    @MaKH         INT           = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Loi NVARCHAR(2048), @MaKHCu INT;

    BEGIN TRY
        SET @HoTen       = TRIM(@HoTen);
        SET @SoDienThoai = TRIM(@SoDienThoai);
        SET @Email       = NULLIF(TRIM(@Email), '');
        SET @DiaChi      = NULLIF(TRIM(@DiaChi), N'');

        IF @HoTen IS NULL OR @HoTen = N''
            THROW 50062, N'Họ tên khách hàng không được để trống.', 1;
        IF @SoDienThoai IS NULL OR LEN(@SoDienThoai) NOT BETWEEN 10 AND 11 OR @SoDienThoai LIKE '%[^0-9]%'
            THROW 50061, N'Số điện thoại phải gồm 10 đến 11 chữ số.', 1;
        IF @NgayDangKy > CAST(SYSDATETIME() AS DATE)
            THROW 50063, N'Ngày đăng ký không được ở tương lai.', 1;

        BEGIN TRANSACTION;

        SELECT @MaKHCu = MaKH
        FROM dbo.KhachHang WITH (UPDLOCK, HOLDLOCK)
        WHERE SoDienThoai = @SoDienThoai;

        IF @MaKHCu IS NOT NULL
        BEGIN
            SET @Loi = CONCAT(N'Số điện thoại ', @SoDienThoai, N' đã đăng ký thành viên (MaKH = ', @MaKHCu, N').');
            THROW 50060, @Loi, 1;
        END

        INSERT dbo.KhachHang (HoTen, SoDienThoai, Email, NgaySinh, GioiTinh, DiaChi, NgayDangKy)
        VALUES (@HoTen, @SoDienThoai, @Email, @NgaySinh, @GioiTinh, @DiaChi,
                ISNULL(@NgayDangKy, CAST(SYSDATETIME() AS DATE)));
        SET @MaKH = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P7. sp_BaoCaoDoanhThu: báo cáo theo khoảng ngày (mục 1.2 h), trả 3 bảng
     1) Doanh thu theo ngày, đã trừ tiền hoàn (F3)
     2) Top 5 sản phẩm bán chạy (F4)
     3) Doanh thu theo thu ngân (đơn online gom thành một dòng)
   Mục 5.5: nếu CSDL đã bật ALLOW_SNAPSHOT_ISOLATION (file 07) và không nằm
   trong transaction của người gọi, ba bảng được đọc trong một transaction
   SNAPSHOT: số liệu nhất quán với nhau và không chặn thu ngân đang bán.
   Chưa bật thì chạy READ COMMITTED như thường.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_BaoCaoDoanhThu
    @Tu   DATE,
    @Den  DATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF @Tu IS NULL OR @Den IS NULL OR @Tu > @Den
            THROW 50070, N'Khoảng ngày không hợp lệ: cần có @Tu và @Den, với @Tu <= @Den.', 1;

        -- Mức cô lập đặt trong procedure tự trở lại như cũ khi procedure kết thúc
        IF @@TRANCOUNT = 0
           AND EXISTS (SELECT 1 FROM sys.databases WHERE database_id = DB_ID() AND snapshot_isolation_state = 1)
            SET TRANSACTION ISOLATION LEVEL SNAPSHOT;

        BEGIN TRANSACTION;

        -- 1) Theo ngày
        SELECT Ngay, SoHoaDon, TongTienHang, GiamGiaKM, GiamGiaTV, GiamDiem,
               DoanhThuBan, TienHoan, DoanhThuThuan
        FROM dbo.fn_DoanhThuTheoNgay(@Tu, @Den)
        ORDER BY Ngay;

        -- 2) Top 5 sản phẩm
        SELECT MaSP, TenSP, TenTH, SoLuongBan, SoHoaDon, TienHangBan
        FROM dbo.fn_TopSanPhamBanChay(5, @Tu, @Den)
        ORDER BY SoLuongBan DESC, TienHangBan DESC, MaSP;

        -- 3) Theo thu ngân: doanh thu bán (tiền hoàn tính cho người lập phiếu trả nên không trừ ở đây)
        SELECT hd.MaNV,
               ISNULL(nv.HoTen, N'(Bán online)')   AS ThuNgan,
               COUNT(*)                            AS SoHoaDon,
               SUM(hd.TongTienHang)                AS TongTienHang,
               SUM(hd.GiamGiaKM + hd.GiamGiaTV)    AS GiamGia,
               SUM(hd.ThanhTien)                   AS DoanhThuBan
        FROM dbo.HoaDon AS hd
        LEFT JOIN dbo.NhanVien AS nv ON nv.MaNV = hd.MaNV
        WHERE hd.TrangThai = 'HOANTHANH'
          AND CAST(hd.NgayLap AS DATE) BETWEEN @Tu AND @Den
        GROUP BY hd.MaNV, nv.HoTen
        ORDER BY DoanhThuBan DESC, hd.MaNV;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P8. sp_ThemVaoGioHang: thêm, sửa số lượng hoặc bỏ một món (QT-GH1, QT-GH2)
   @SoLuong là số lượng MỚI của món đó trong giỏ (không cộng dồn); 0 = bỏ khỏi giỏ.
   QT-GH2: chỉ kiểm tra @SoLuong <= tồn hiện tại; KHÔNG khóa BienThe, KHÔNG trừ tồn.
   QT-GH1: tìm giỏ DANGMUA bằng UPDLOCK + HOLDLOCK. Chưa có thì tạo. Hai yêu cầu
           cùng lúc của một khách thì yêu cầu sau chờ và dùng lại giỏ vừa tạo,
           không sinh 2 giỏ (UQ_GioHang_MaKH_DangMua là chốt chặn cuối).
   QT-GH5: giỏ không cập nhật quá 7 ngày được chuyển sang DABO khi khách thao tác lại.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_ThemVaoGioHang
    @MaKH     INT,
    @MaBT     INT,
    @SoLuong  INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Loi NVARCHAR(2048), @MaGH INT, @Ton INT, @DangBan BIT;

    BEGIN TRY
        IF @SoLuong IS NULL OR @SoLuong < 0
            THROW 50082, N'Số lượng phải từ 0 trở lên (0 = bỏ món khỏi giỏ).', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.KhachHang WHERE MaKH = @MaKH)
            THROW 50080, N'Khách hàng không tồn tại. Mua online phải có tài khoản thành viên.', 1;

        IF @SoLuong > 0
        BEGIN
            SELECT @Ton     = bt.SoLuongTon,
                   @DangBan = IIF(bt.TrangThai = 1 AND sp.TrangThai = 1, 1, 0)
            FROM dbo.BienThe AS bt
            JOIN dbo.SanPham AS sp ON sp.MaSP = bt.MaSP
            WHERE bt.MaBT = @MaBT;

            IF @DangBan IS NULL OR @DangBan = 0
                THROW 50081, N'Sản phẩm không tồn tại hoặc đã ngừng kinh doanh.', 1;
            IF @SoLuong > @Ton
            BEGIN
                SET @Loi = CONCAT(N'Chỉ còn ', @Ton, N' sản phẩm trong kho.');
                THROW 50083, @Loi, 1;
            END
        END

        -- QT-GH5 (ghi ngay, không phụ thuộc phần sau thành công hay không)
        UPDATE dbo.GioHang
        SET TrangThai = 'DABO'
        WHERE MaKH = @MaKH
          AND TrangThai = 'DANGMUA'
          AND NgayCapNhat < DATEADD(DAY, -7, SYSDATETIME());

        BEGIN TRANSACTION;

        SELECT @MaGH = MaGH
        FROM dbo.GioHang WITH (UPDLOCK, HOLDLOCK)
        WHERE MaKH = @MaKH AND TrangThai = 'DANGMUA';

        IF @MaGH IS NULL AND @SoLuong > 0
        BEGIN
            INSERT dbo.GioHang (MaKH) VALUES (@MaKH);
            SET @MaGH = SCOPE_IDENTITY();
        END

        IF @MaGH IS NOT NULL
        BEGIN
            IF @SoLuong = 0
                DELETE dbo.CT_GioHang WHERE MaGH = @MaGH AND MaBT = @MaBT;
            ELSE
            BEGIN
                UPDATE dbo.CT_GioHang
                SET SoLuong = @SoLuong
                WHERE MaGH = @MaGH AND MaBT = @MaBT;

                IF @@ROWCOUNT = 0
                    INSERT dbo.CT_GioHang (MaGH, MaBT, SoLuong) VALUES (@MaGH, @MaBT, @SoLuong);
            END

            UPDATE dbo.GioHang SET NgayCapNhat = SYSDATETIME() WHERE MaGH = @MaGH;
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   P9. sp_ThanhToanGioHang: biến giỏ thành hóa đơn ONLINE (QT-GH3, QT-GH4)
   Một transaction duy nhất:
     Bước 1  khóa giỏ DANGMUA của khách (UPDLOCK): khách không sửa giỏ được
             trong lúc đang thanh toán.
     Bước 2-4 gọi sp_BanHang (transaction lồng): khóa BienThe UPDLOCK, kiểm tra
             tồn, tạo HoaDon (kèm phương thức thanh toán) + CT_HoaDon (TR1 trừ tồn).
     Bước 5  chuyển giỏ sang DADATHANG, gắn MaHD.
   QT-GH4: lỗi ở bất kỳ bước nào (ví dụ 50012 hết hàng) thì sp_BanHang ROLLBACK
   toàn bộ: không hóa đơn, không thanh toán, giỏ vẫn DANGMUA để khách sửa.
   ===================================================================== */
CREATE OR ALTER PROCEDURE dbo.sp_ThanhToanGioHang
    @MaKH        INT,
    @PhuongThuc  VARCHAR(15),          -- TIENMAT (khi nhận hàng) | THE | CHUYENKHOAN | VIDIENTU
    @MaGiaoDich  VARCHAR(50) = NULL,
    @MaCode      VARCHAR(20) = NULL,
    @DiemSuDung  INT         = 0,
    @MaHD        INT         = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @MaGH INT, @DanhSach dbo.KieuDanhSachHang;

    BEGIN TRY
        -- QT-GH5: giỏ bỏ quá 7 ngày không còn được thanh toán
        UPDATE dbo.GioHang
        SET TrangThai = 'DABO'
        WHERE MaKH = @MaKH
          AND TrangThai = 'DANGMUA'
          AND NgayCapNhat < DATEADD(DAY, -7, SYSDATETIME());

        BEGIN TRANSACTION;

        -- Bước 1
        SELECT @MaGH = MaGH
        FROM dbo.GioHang WITH (UPDLOCK, ROWLOCK)
        WHERE MaKH = @MaKH AND TrangThai = 'DANGMUA';

        IF @MaGH IS NULL
            THROW 50090, N'Khách không có giỏ hàng đang mua.', 1;

        INSERT @DanhSach (MaBT, SoLuong)
        SELECT MaBT, SoLuong FROM dbo.CT_GioHang WHERE MaGH = @MaGH;

        IF @@ROWCOUNT = 0
            THROW 50091, N'Giỏ hàng đang trống.', 1;

        -- Bước 2, 3, 4
        SET @MaHD = NULL;
        EXEC dbo.sp_BanHang
             @MaNV       = NULL,
             @MaKH       = @MaKH,
             @DanhSach   = @DanhSach,
             @MaCode     = @MaCode,
             @DiemSuDung = @DiemSuDung,
             @KenhBan    = 'ONLINE',
             @PhuongThuc = @PhuongThuc,
             @MaGiaoDich = @MaGiaoDich,
             @MaHD       = @MaHD OUTPUT;

        -- Bước 5
        UPDATE dbo.GioHang
        SET TrangThai   = 'DADATHANG',
            MaHD        = @MaHD,
            NgayCapNhat = SYSDATETIME()
        WHERE MaGH = @MaGH;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   TỰ KIỂM TRA sp_BanHang (tiền nên phải có ca kiểm thử, giống file 02)
   Chỉ chạy khi CSDL còn trống hoàn toàn (lần chạy đầu, trước file 05):
   chèn dữ liệu thử trong transaction, bán 2 hóa đơn, so số liệu, ROLLBACK,
   rồi RESEED các bảng đã cấp IDENTITY để file 05 vẫn bắt đầu từ 1.
     HĐ thử 1 (như HĐ5): 2 × 329.000 = 658.000 - KM 30.000
                         - 0,5% × 628.000 = 3.140 -> 3.000  => 625.000đ, 62 điểm
     HĐ thử 2: 329.000 - 0,5% × 329.000 = 1.645 -> 1.000 - 10 điểm => 318.000đ, 31 điểm
     Khách: điểm 0 + 62 - 10 + 31 = 83; chi tiêu 1.000.000 + 625.000 + 318.000 = 1.943.000
   (Trigger chưa có ở lần chạy đầu nên ca này chỉ kiểm tra tiền, không kiểm tra tồn.)
   ===================================================================== */
IF NOT EXISTS (SELECT 1
               FROM sys.partitions AS p
               JOIN sys.tables     AS t ON t.object_id = p.object_id
               WHERE t.is_ms_shipped = 0 AND p.index_id IN (0, 1) AND p.rows > 0)
BEGIN
    DECLARE @Ca TABLE (TenCa NVARCHAR(100), ThucTe DECIMAL(14,0), MongDoi DECIMAL(14,0));
    DECLARE @Ds dbo.KieuDanhSachHang;
    DECLARE @VT INT, @NV INT, @Hang INT, @KH INT, @DM INT, @TH INT, @Mau INT, @KC INT,
            @SP INT, @BT INT, @HD1 INT, @HD2 INT, @Loi NVARCHAR(2048), @SoLoi INT, @Sql NVARCHAR(MAX);

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT dbo.VaiTro (TenVaiTro) VALUES (N'ZZ Thử');
        SET @VT = SCOPE_IDENTITY();
        INSERT dbo.NhanVien (HoTen, NgaySinh, SoDienThoai, TenDangNhap, LuongCoBan, MaVaiTro)
        VALUES (N'ZZ Thử', '1990-01-01', '0900000001', 'zztest', 0, @VT);
        SET @NV = SCOPE_IDENTITY();

        INSERT dbo.HangThanhVien (TenHang, ChiTieuToiThieu, TyLeGiam) VALUES (N'ZZ Thường', 0, 0);
        INSERT dbo.HangThanhVien (TenHang, ChiTieuToiThieu, TyLeGiam) VALUES (N'ZZ Thân thiết', 1000000, 0.5);
        SET @Hang = SCOPE_IDENTITY();
        -- TongChiTieu khớp hạng, để nếu TR4 đã có thì hạng vẫn là Thân thiết
        INSERT dbo.KhachHang (HoTen, SoDienThoai, TongChiTieu, MaHang)
        VALUES (N'ZZ Thử', '0900000002', 1000000, @Hang);
        SET @KH = SCOPE_IDENTITY();

        INSERT dbo.DanhMuc (TenDM) VALUES (N'ZZ Thử');                       SET @DM  = SCOPE_IDENTITY();
        INSERT dbo.ThuongHieu (TenTH) VALUES (N'ZZ Thử');                    SET @TH  = SCOPE_IDENTITY();
        INSERT dbo.MauSac (TenMau, MaHex) VALUES (N'ZZ Thử', '#000000');     SET @Mau = SCOPE_IDENTITY();
        INSERT dbo.KichCo (TenKichCo, ThuTu) VALUES ('ZZ', 1);               SET @KC  = SCOPE_IDENTITY();
        INSERT dbo.SanPham (TenSP, MaDM, MaTH) VALUES (N'ZZ Thử', @DM, @TH); SET @SP  = SCOPE_IDENTITY();
        INSERT dbo.BienThe (MaSP, MaMau, MaKichCo, SKU, GiaBan, SoLuongTon)
        VALUES (@SP, @Mau, @KC, 'ZZTEST-1', 329000, 10);
        SET @BT = SCOPE_IDENTITY();

        INSERT dbo.KhuyenMai (MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa,
                              NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai)
        VALUES ('ZZTEST_KM', N'Thử: giảm 30.000', 'SOTIEN', 30000, 0, NULL, '2026-01-01', '2026-12-31', 100, 0, 1);

        INSERT @Ds (MaBT, SoLuong) VALUES (@BT, 2);
        EXEC dbo.sp_BanHang @MaNV = @NV, @MaKH = @KH, @DanhSach = @Ds, @MaCode = 'ZZTEST_KM',
                            @NgayLap = '2026-06-15T10:00:00', @MaHD = @HD1 OUTPUT;

        DELETE @Ds;
        INSERT @Ds (MaBT, SoLuong) VALUES (@BT, 1);
        EXEC dbo.sp_BanHang @MaNV = @NV, @MaKH = @KH, @DanhSach = @Ds, @DiemSuDung = 10,
                            @PhuongThuc = 'THE', @MaGiaoDich = 'ZZTEST-GD1',
                            @NgayLap = '2026-06-16T10:00:00', @MaHD = @HD2 OUTPUT;

        INSERT @Ca (TenCa, ThucTe, MongDoi) VALUES
            (N'HĐ1 TongTienHang 2 × 329.000',           (SELECT TongTienHang FROM dbo.HoaDon WHERE MaHD = @HD1), 658000),
            (N'HĐ1 GiamGiaKM (SOTIEN 30.000)',          (SELECT GiamGiaKM    FROM dbo.HoaDon WHERE MaHD = @HD1), 30000),
            (N'HĐ1 GiamGiaTV 0,5% × 628.000 -> 3.000',  (SELECT GiamGiaTV    FROM dbo.HoaDon WHERE MaHD = @HD1), 3000),
            (N'HĐ1 ThanhTien',                          (SELECT ThanhTien    FROM dbo.HoaDon WHERE MaHD = @HD1), 625000),
            (N'HĐ1 DiemTichDuoc',                       (SELECT DiemTichDuoc FROM dbo.HoaDon WHERE MaHD = @HD1), 62),
            (N'HĐ1 PhuongThuc mặc định TIENMAT',         (SELECT COUNT(*)     FROM dbo.HoaDon WHERE MaHD = @HD1 AND PhuongThuc = 'TIENMAT' AND MaGiaoDich IS NULL), 1),
            (N'KM SoLuotDaDung sau HĐ1',                (SELECT SoLuotDaDung FROM dbo.KhuyenMai WHERE MaCode = 'ZZTEST_KM'), 1),
            (N'HĐ2 GiamGiaTV 0,5% × 329.000 -> 1.000',  (SELECT GiamGiaTV    FROM dbo.HoaDon WHERE MaHD = @HD2), 1000),
            (N'HĐ2 ThanhTien (trừ 10 điểm)',            (SELECT ThanhTien    FROM dbo.HoaDon WHERE MaHD = @HD2), 318000),
            (N'HĐ2 DiemTichDuoc',                       (SELECT DiemTichDuoc FROM dbo.HoaDon WHERE MaHD = @HD2), 31),
            (N'Khách DiemTichLuy 62 - 10 + 31',         (SELECT DiemTichLuy  FROM dbo.KhachHang WHERE MaKH = @KH), 83),
            (N'Khách TongChiTieu',                      (SELECT TongChiTieu  FROM dbo.KhachHang WHERE MaKH = @KH), 1943000);

        ROLLBACK TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @Loi = CONCAT(N'Tự kiểm tra sp_BanHang lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;

    -- ROLLBACK không trả lại IDENTITY đã cấp. Chỉ RESEED bảng đã từng cấp
    -- (last_value khác NULL); bảng chưa từng cấp mà RESEED 0 thì dòng đầu sẽ nhận số 0.
    SELECT @Sql = STRING_AGG(CAST(N'DBCC CHECKIDENT (''' + QUOTENAME(SCHEMA_NAME(t.schema_id)) + N'.'
                                  + QUOTENAME(t.name) + N''', RESEED, 0) WITH NO_INFOMSGS;' AS NVARCHAR(MAX)), NCHAR(10))
    FROM sys.identity_columns AS ic
    JOIN sys.tables AS t ON t.object_id = ic.object_id
    WHERE t.is_ms_shipped = 0 AND ic.last_value IS NOT NULL;
    IF @Sql IS NOT NULL EXEC sys.sp_executesql @Sql;

    IF @Loi IS NOT NULL
        THROW 50000, @Loi, 1;

    SELECT TenCa, ThucTe, MongDoi,
           IIF(ISNULL(ThucTe, -1) = ISNULL(MongDoi, -1), N'Đạt', N'SAI') AS KetQua
    FROM @Ca;

    SELECT @SoLoi = COUNT(*) FROM @Ca WHERE ISNULL(ThucTe, -1) <> ISNULL(MongDoi, -1);
    IF @SoLoi > 0
        THROW 50000, N'sp_BanHang tính tiền sai, xem bảng kết quả kiểm tra.', 1;
END
GO

/* =====================================================================
   KIỂM TRA SAU KHI TẠO: phải đủ 3 kiểu bảng và 9 procedure
   ===================================================================== */
IF (SELECT COUNT(*) FROM sys.table_types
    WHERE name IN (N'KieuDanhSachHang', N'KieuDanhSachNhap', N'KieuDanhSachDoiTra')) <> 3
   OR
   (SELECT COUNT(*) FROM sys.procedures
    WHERE name IN (N'sp_BanHang', N'sp_NhapHang', N'sp_DoiTraHang', N'sp_HuyHoaDon', N'sp_CapNhatGiaBan',
                   N'sp_ThemKhachHang', N'sp_BaoCaoDoanhThu', N'sp_ThemVaoGioHang', N'sp_ThanhToanGioHang')) <> 9
    THROW 50000, N'Thiếu kiểu bảng hoặc procedure, kiểm tra lại script.', 1;

SELECT name AS TenDoiTuong, N'TYPE (TVP)' AS Loai FROM sys.table_types WHERE is_user_defined = 1
UNION ALL
SELECT name, type_desc FROM sys.procedures WHERE is_ms_shipped = 0
ORDER BY Loai DESC, TenDoiTuong;
GO
