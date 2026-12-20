/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 06: 12 ca kiểm thử (mục 4.5)
   Chạy sau file 05. Chạy lại được nhiều lần.

   Cách làm
   - Mỗi ca: BEGIN TRANSACTION -> thao tác -> bắt lỗi -> ROLLBACK, nên dữ liệu
     mẫu không đổi. Procedure gặp lỗi tự ROLLBACK luôn transaction ngoài rồi
     THROW lại lỗi gốc; CATCH của ca ghi lại số lỗi và thông báo.
   - ROLLBACK không trả lại số IDENTITY đã cấp (ca 4 cấp MaPDT, ca 11 cấp MaHD).
     Cuối file đặt lại IDENTITY về MAX hiện có, nên hóa đơn tiếp theo
     vẫn là MaHD 24 (mục 5.4).
   - Ngày lập hóa đơn và ngày đổi trả đều CỐ ĐỊNH (không dùng ngày hiện tại),
     nên kết quả không phụ thuộc ngày chạy, miễn là đồng hồ máy chủ đã qua
     25/11/2026 (procedure chặn ngày ở tương lai).
   - Trước khi chạy: chụp "vân tay" mọi bảng (số dòng, CHECKSUM_AGG,
     IDENT_CURRENT). Sau khi chạy: chụp lại và so sánh (dòng cuối bảng tổng hợp).

   Số liệu mẫu dùng (file 05)
     MaBT 33 = SP010-M09-S tồn 6   KH3 có 63 điểm   HE2026 hết hạn 31/08/2026
     HĐ22 (20/11) có MaBT 12 SL 1  HĐ23 (24/11) có đầm MaBT 33 và túi MaBT 40
     HĐ3 (04/05) có MaBT 23        HĐ14, HĐ19 đã hủy
     MaNV 4 = Thu ngân, MaNV 2 = Quản lý, MaNV 12 = Marketing (đang làm)
     KH12 không có giỏ hàng nào

   Ca | Thao tác                                        | Mong đợi
   1  | Bán 100 cái SP010-M09-S (tồn 6)                 | 50012 "Không đủ hàng cho SP010-M09-S: tồn 6, cần 100"; tồn vẫn 6
   2  | Dùng mã HE2026 ngày 25/11/2026                  | 50017
   3  | KH3 dùng 9999 điểm                              | 50015 "Khách chỉ có 63 điểm."
   4  | Trả 5 cái MaBT 12 của HĐ22 (chỉ mua 1)          | 50105 (trigger TR5)
   5  | Trả hàng HĐ3 ngày 15/06/2026 (sau 42 ngày)      | 50037
   6  | Đổi đầm MaBT 33 sang túi MaBT 40 (HĐ22)         | 50034
   6b | Đổi trả HĐ23 (đơn tại quầy, không có giỏ hàng)  | 50032
   7a | Thu ngân MaNV 4 hủy HĐ22                        | 50040
   7b | Quản lý MaNV 2 hủy lại HĐ14 (đã hủy)            | 50042
   8  | Đăng ký trùng SĐT 0938100001                    | 50060
   9  | UPDATE BienThe SET GiaBan = -1                  | Lỗi 547, CK_BienThe_GiaBan
   10 | DELETE NhanVien MaNV 12                         | TR8: còn dòng, TrangThai = 0
   11 | KH3 mua 1 đầm, dùng 10 điểm, rồi ROLLBACK       | 639.000đ, 63 điểm; trong giao dịch KH3 có 116 điểm,
      |                                                 | tồn 5; sau ROLLBACK 63 điểm, tồn 6, không còn hóa đơn
   12a| KH12 thanh toán khi không có giỏ               | 50090 "Khách không có giỏ hàng đang mua."
   12b| KH12 thêm 15 cái MaBT 33 vào giỏ (tồn 6)        | 50083 "Chỉ còn 6 sản phẩm trong kho."
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;   -- bắt buộc khi ghi vào bảng có filtered index
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;          -- lỗi bất kỳ hủy transaction của ca, CATCH chỉ việc ghi kết quả
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   0. ĐIỀU KIỆN CHẠY: không nằm trong transaction khác, có đủ dữ liệu mẫu
   ===================================================================== */
IF @@TRANCOUNT > 0
BEGIN
    RAISERROR(N'Đang có transaction mở. COMMIT hoặc ROLLBACK trước khi chạy file 06 (mỗi ca tự ROLLBACK).', 16, 1);
    SET NOEXEC ON;
END
ELSE IF (SELECT COUNT(*) FROM (VALUES
            (IIF((SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 33 AND SKU = 'SP010-M09-S') = 6, 1, 0)),
            (IIF((SELECT DiemTichLuy FROM dbo.KhachHang WHERE MaKH = 3) = 63, 1, 0)),
            (IIF((SELECT SoLuong FROM dbo.CT_HoaDon WHERE MaHD = 22 AND MaBT = 12) = 1, 1, 0)),
            (IIF((SELECT COUNT(*) FROM dbo.CT_HoaDon WHERE MaHD = 23 AND MaBT IN (33, 40)) = 2, 1, 0)),
            (IIF((SELECT COUNT(*) FROM dbo.CT_HoaDon WHERE MaHD = 3 AND MaBT = 23) = 1, 1, 0)),
            (IIF((SELECT COUNT(*) FROM dbo.HoaDon WHERE MaHD IN (14, 19) AND TrangThai = 'DAHUY') = 2, 1, 0)),
            (IIF((SELECT TrangThai FROM dbo.NhanVien WHERE MaNV = 12) = 1, 1, 0)),
            (IIF(NOT EXISTS (SELECT 1 FROM dbo.GioHang WHERE MaKH = 12), 1, 0))
         ) AS d (Dung) WHERE Dung = 0) > 0
BEGIN
    RAISERROR(N'Không thấy đúng dữ liệu mẫu của file 05. Chạy lại từ file 01 đến file 05 rồi mới chạy file 06.', 16, 1);
    SET NOEXEC ON;
END
GO

/* =====================================================================
   BẢNG KẾT QUẢ VÀ VÂN TAY DỮ LIỆU TRƯỚC KHI CHẠY
   ===================================================================== */
DROP TABLE IF EXISTS #KetQua;
DROP TABLE IF EXISTS #VanTay;

CREATE TABLE #KetQua (
    Thu      INT IDENTITY(1,1) PRIMARY KEY,
    Ca       NVARCHAR(80)   NOT NULL,
    MongDoi  NVARCHAR(400)  NOT NULL,
    ThucTe   NVARCHAR(2500) NOT NULL,
    Dat      BIT            NOT NULL
);

CREATE TABLE #VanTay (
    Lan       TINYINT        NOT NULL,   -- 1 = trước, 2 = sau
    Bang      SYSNAME        NOT NULL,
    SoDong    INT            NOT NULL,
    KiemTra   INT            NULL,       -- CHECKSUM_AGG(BINARY_CHECKSUM(*)): đổi giá trị bất kỳ cột nào là đổi
    Ident     NUMERIC(38,0)  NULL,       -- IDENT_CURRENT; NULL với bảng không có IDENTITY
    PRIMARY KEY (Lan, Bang)
);

DECLARE @Sql NVARCHAR(MAX);
SELECT @Sql = STRING_AGG(CAST(
           N'INSERT #VanTay (Lan, Bang, SoDong, KiemTra, Ident) SELECT @Lan, N''' + t.name + N''', COUNT(*), '
         + N'CHECKSUM_AGG(BINARY_CHECKSUM(*)), IDENT_CURRENT(N''dbo.' + t.name + N''') FROM dbo.' + QUOTENAME(t.name) + N';'
         AS NVARCHAR(MAX)), NCHAR(10))
FROM sys.tables AS t
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo');
EXEC sys.sp_executesql @Sql, N'@Lan TINYINT', @Lan = 1;
GO

/* =====================================================================
   CA 1. Bán vượt tồn (QT6): 100 cái SP010-M09-S, kho còn 6
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @Ton INT, @Ds dbo.KieuDanhSachHang, @HD INT;
INSERT @Ds (MaBT, SoLuong) VALUES (33, 100);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = NULL, @DanhSach = @Ds,
                        @NgayLap = '2026-11-25T10:00:00', @MaHD = @HD OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

SELECT @Ton = SoLuongTon FROM dbo.BienThe WHERE MaBT = 33;
INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'1. Bán 100 cái SP010-M09-S (tồn 6)',
        N'50012: Không đủ hàng cho SP010-M09-S: tồn 6, cần 100; tồn vẫn 6',
        CONCAT(IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)), N'; tồn ', @Ton),
        IIF(@So = 50012 AND @Msg = N'Không đủ hàng cho SP010-M09-S: tồn 6, cần 100' AND @Ton = 6, 1, 0));
GO

/* =====================================================================
   CA 2. Mã khuyến mãi hết hạn (QT13): HE2026 kết thúc 31/08/2026
   Đơn 649.000 đạt DonToiThieu 300.000 và mã còn lượt, chỉ sai thời hạn.
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @Ds dbo.KieuDanhSachHang, @HD INT;
INSERT @Ds (MaBT, SoLuong) VALUES (33, 1);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = 3, @DanhSach = @Ds, @MaCode = 'HE2026',
                        @NgayLap = '2026-11-25T10:00:00', @MaHD = @HD OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'2. Dùng mã HE2026 đã hết hạn',
        N'50017',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50017, 1, 0));
GO

/* =====================================================================
   CA 3. Dùng điểm vượt số đang có: KH3 có 63 điểm, dùng 9999
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @Ds dbo.KieuDanhSachHang, @HD INT;
INSERT @Ds (MaBT, SoLuong) VALUES (1, 1);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = 3, @DanhSach = @Ds, @DiemSuDung = 9999,
                        @NgayLap = '2026-11-25T10:00:00', @MaHD = @HD OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'3. KH3 dùng 9999 điểm',
        N'50015: Khách chỉ có 63 điểm.',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50015 AND @Msg = N'Khách chỉ có 63 điểm.', 1, 0));
GO

/* =====================================================================
   CA 4. Trả vượt số đã mua (QT14): HĐ22 mua 1 cái MaBT 12, trả 5
   sp_DoiTraHang không tự đếm, để trigger TR5 chặn ở mức dữ liệu.
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @DT dbo.KieuDanhSachDoiTra, @PDT INT;
INSERT @DT (MaBT, SoLuong, MaBTDoi) VALUES (12, 5, NULL);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_DoiTraHang @MaHD = 22, @MaNV = 4, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                           @LyDo = N'Kiểm thử ca 4', @NgayDoiTra = '2026-11-25T10:00:00', @MaPDT = @PDT OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'4. Trả 5 cái trong khi chỉ mua 1 (HĐ22)',
        N'50105 (trigger TR5)',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50105, 1, 0));
GO

/* =====================================================================
   CA 5. Đổi trả quá 30 ngày (QT14): HĐ3 mua 04/05/2026, trả 15/06/2026
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @DT dbo.KieuDanhSachDoiTra, @PDT INT;
INSERT @DT (MaBT, SoLuong, MaBTDoi) VALUES (23, 1, NULL);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_DoiTraHang @MaHD = 3, @MaNV = 4, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                           @LyDo = N'Kiểm thử ca 5', @NgayDoiTra = '2026-06-15T10:00:00', @MaPDT = @PDT OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'5. Trả hàng HĐ3 sau 42 ngày',
        N'50037',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50037, 1, 0));
GO

/* =====================================================================
   CA 6. Đổi sang sản phẩm khác (QT15): HĐ22 (online, có giỏ) đổi đầm MaBT 33 sang túi MaBT 40
   Túi còn bán và còn hàng, chỉ sai ở chỗ khác sản phẩm.
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @DT dbo.KieuDanhSachDoiTra, @PDT INT;
INSERT @DT (MaBT, SoLuong, MaBTDoi) VALUES (33, 1, 40);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_DoiTraHang @MaHD = 22, @MaNV = 4, @LoaiPhieu = 'DOI', @DanhSach = @DT,
                           @LyDo = N'Kiểm thử ca 6', @NgayDoiTra = '2026-11-25T10:00:00', @MaPDT = @PDT OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'6. Đổi đầm sang túi (HĐ22)',
        N'50034',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50034, 1, 0));
GO

/* =====================================================================
   CA 6b. Đổi trả đơn tại quầy: HĐ23 không có giỏ hàng nên không lập được phiếu
   (PhieuDoiTra.MaGH bắt buộc)
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @DT dbo.KieuDanhSachDoiTra, @PDT INT;
INSERT @DT (MaBT, SoLuong, MaBTDoi) VALUES (33, 1, NULL);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_DoiTraHang @MaHD = 23, @MaNV = 4, @LoaiPhieu = 'TRA', @DanhSach = @DT,
                           @LyDo = N'Kiểm thử ca 6b', @NgayDoiTra = '2026-11-25T10:00:00', @MaPDT = @PDT OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'6b. Đổi trả HĐ23 (đơn tại quầy, không có giỏ)',
        N'50032',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50032, 1, 0));
GO

/* =====================================================================
   CA 7. Hủy hóa đơn (QT9)
   7a: thu ngân MaNV 4 hủy HĐ22 -> 50040
   7b: quản lý MaNV 2 hủy lại HĐ14 đã hủy -> 50042
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_HuyHoaDon @MaHD = 22, @MaNV = 4;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'7a. Thu ngân hủy HĐ22',
        N'50040',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50040, 1, 0));

SELECT @So = NULL, @Msg = NULL;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_HuyHoaDon @MaHD = 14, @MaNV = 2;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'7b. Quản lý hủy lại HĐ14 đã hủy',
        N'50042',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50042, 1, 0));
GO

/* =====================================================================
   CA 8. Đăng ký trùng số điện thoại (QT10): 0938100001 là của KH1
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @KH INT;

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_ThemKhachHang @HoTen = N'Khách kiểm thử ca 8', @SoDienThoai = '0938100001', @MaKH = @KH OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'8. Đăng ký trùng SĐT 0938100001',
        N'50060',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50060, 1, 0));
GO

/* =====================================================================
   CA 9. Ràng buộc CHECK (QT2): UPDATE GiaBan = -1 trực tiếp, không qua procedure
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048);

BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.BienThe SET GiaBan = -1 WHERE MaBT = 1;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'9. UPDATE BienThe SET GiaBan = -1',
        N'547, vi phạm CK_BienThe_GiaBan',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 547 AND CHARINDEX(N'CK_BienThe_GiaBan', @Msg) > 0, 1, 0));
GO

/* =====================================================================
   CA 10. Xóa mềm nhân viên (TR8 INSTEAD OF DELETE): DELETE MaNV 12
   Kiểm tra ngay trong transaction rồi ROLLBACK (MaNV 12 trở lại TrangThai = 1).
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @SoDong INT, @TrangThai INT, @SauRollback INT;

BEGIN TRY
    BEGIN TRANSACTION;
    DELETE dbo.NhanVien WHERE MaNV = 12;
    SELECT @SoDong = COUNT(*), @TrangThai = MAX(CAST(TrangThai AS INT))
    FROM dbo.NhanVien WHERE MaNV = 12;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

SELECT @SauRollback = CAST(TrangThai AS INT) FROM dbo.NhanVien WHERE MaNV = 12;
INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'10. DELETE NhanVien MaNV 12',
        N'Không lỗi; vẫn còn 1 dòng, TrangThai = 0 (sau ROLLBACK trở lại 1)',
        CONCAT(IIF(@So IS NULL, N'Không lỗi', CONCAT(@So, N': ', @Msg)),
               N'; còn ', @SoDong, N' dòng, TrangThai = ', @TrangThai, N' (sau ROLLBACK ', @SauRollback, N')'),
        IIF(@So IS NULL AND @SoDong = 1 AND @TrangThai = 0 AND @SauRollback = 1, 1, 0));
GO

/* =====================================================================
   CA 11. Bán hợp lệ trong transaction ngoài rồi ROLLBACK (mục 4.1)
   KH3 (Thường 0%, 63 điểm) mua 1 đầm MaBT 33 giá 649.000, dùng 10 điểm:
     ThanhTien = 649.000 - 10.000 = 639.000đ, DiemTichDuoc = 63
     Trong giao dịch: KH3 có 63 - 10 + 63 = 116 điểm, tồn MaBT 33 còn 5
     Sau ROLLBACK:    KH3 về 63 điểm, tồn 6, hóa đơn vừa lập không còn
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @Ds dbo.KieuDanhSachHang, @HD INT,
        @ThanhTien DECIMAL(14,0), @DiemTich INT, @DiemTrong INT, @TonTrong INT,
        @DiemSau INT, @TonSau INT, @ConHD INT;
INSERT @Ds (MaBT, SoLuong) VALUES (33, 1);

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_BanHang @MaNV = 4, @MaKH = 3, @DanhSach = @Ds, @DiemSuDung = 10,
                        @NgayLap = '2026-11-25T10:00:00', @MaHD = @HD OUTPUT;

    SELECT @ThanhTien = ThanhTien, @DiemTich = DiemTichDuoc FROM dbo.HoaDon WHERE MaHD = @HD;
    SELECT @DiemTrong = DiemTichLuy FROM dbo.KhachHang WHERE MaKH = 3;
    SELECT @TonTrong  = SoLuongTon  FROM dbo.BienThe   WHERE MaBT = 33;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

SELECT @DiemSau = DiemTichLuy FROM dbo.KhachHang WHERE MaKH = 3;
SELECT @TonSau  = SoLuongTon  FROM dbo.BienThe   WHERE MaBT = 33;
SELECT @ConHD   = COUNT(*)    FROM dbo.HoaDon    WHERE MaHD = @HD;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'11. Bán hợp lệ rồi ROLLBACK (KH3, 10 điểm)',
        N'639.000đ, 63 điểm; trong GD: 116 điểm, tồn 5; sau ROLLBACK: 63 điểm, tồn 6, 0 hóa đơn',
        IIF(@So IS NOT NULL, CONCAT(N'Lỗi ', @So, N': ', @Msg),
            CONCAT(FORMAT(@ThanhTien, N'#,0', 'vi-VN'), N'đ, ', @DiemTich, N' điểm; trong GD: ', @DiemTrong,
                   N' điểm, tồn ', @TonTrong, N'; sau ROLLBACK: ', @DiemSau, N' điểm, tồn ', @TonSau,
                   N', ', @ConHD, N' hóa đơn')),
        IIF(@So IS NULL AND @ThanhTien = 639000 AND @DiemTich = 63 AND @DiemTrong = 116 AND @TonTrong = 5
            AND @DiemSau = 63 AND @TonSau = 6 AND @ConHD = 0, 1, 0));
GO

/* =====================================================================
   CA 12. Giỏ hàng (QT-GH2, QT-GH3)
   12a: KH12 không có giỏ đang mua mà bấm thanh toán -> 50090
   12b: KH12 thêm 15 cái MaBT 33 vào giỏ khi kho còn 6 -> 50083
   ===================================================================== */
DECLARE @So INT, @Msg NVARCHAR(2048), @HD INT;

BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_ThanhToanGioHang @MaKH = 12, @PhuongThuc = 'TIENMAT', @MaHD = @HD OUTPUT;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'12a. KH12 thanh toán khi không có giỏ',
        N'50090: Khách không có giỏ hàng đang mua.',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50090 AND @Msg = N'Khách không có giỏ hàng đang mua.', 1, 0));

SELECT @So = NULL, @Msg = NULL;
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_ThemVaoGioHang @MaKH = 12, @MaBT = 33, @SoLuong = 15;
END TRY
BEGIN CATCH
    SELECT @So = ERROR_NUMBER(), @Msg = ERROR_MESSAGE();
END CATCH;
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'12b. KH12 thêm 15 cái MaBT 33 vào giỏ (tồn 6)',
        N'50083: Chỉ còn 6 sản phẩm trong kho.',
        IIF(@So IS NULL, N'Không có lỗi', CONCAT(@So, N': ', @Msg)),
        IIF(@So = 50083 AND @Msg = N'Chỉ còn 6 sản phẩm trong kho.', 1, 0));
GO

/* =====================================================================
   DỌN IDENTITY VÀ SO VÂN TAY
   ROLLBACK giữ nguyên số IDENTITY đã cấp. Đặt lại về giá trị trước khi chạy
   file 06 (lấy từ vân tay lần 1, không thấp hơn MAX đang có), chỉ khi đang
   lớn hơn. Ngay sau file 05 giá trị đó bằng MAX, nên hóa đơn tiếp theo là MaHD 24.
   ===================================================================== */
DECLARE @Sql NVARCHAR(MAX);

SELECT @Sql = N'DECLARE @m INT;' + NCHAR(10) + STRING_AGG(CAST(
           N'SELECT @m = ISNULL(MAX(' + QUOTENAME(c.name) + N'), 0) FROM dbo.' + QUOTENAME(t.name) + N'; '
         + N'SELECT @m = IIF(Ident > @m, CAST(Ident AS INT), @m) FROM #VanTay WHERE Lan = 1 AND Bang = N''' + t.name + N'''; '
         + N'IF IDENT_CURRENT(N''dbo.' + t.name + N''') > @m '
         + N'DBCC CHECKIDENT (N''dbo.' + t.name + N''', RESEED, @m) WITH NO_INFOMSGS;'
         AS NVARCHAR(MAX)), NCHAR(10))
FROM sys.identity_columns AS c
JOIN sys.tables AS t ON t.object_id = c.object_id
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo');
EXEC sys.sp_executesql @Sql;

SELECT @Sql = STRING_AGG(CAST(
           N'INSERT #VanTay (Lan, Bang, SoDong, KiemTra, Ident) SELECT @Lan, N''' + t.name + N''', COUNT(*), '
         + N'CHECKSUM_AGG(BINARY_CHECKSUM(*)), IDENT_CURRENT(N''dbo.' + t.name + N''') FROM dbo.' + QUOTENAME(t.name) + N';'
         AS NVARCHAR(MAX)), NCHAR(10))
FROM sys.tables AS t
WHERE t.is_ms_shipped = 0 AND t.schema_id = SCHEMA_ID(N'dbo');
EXEC sys.sp_executesql @Sql, N'@Lan TINYINT', @Lan = 2;

DECLARE @BangDoi NVARCHAR(2000);
SELECT @BangDoi = STRING_AGG(CAST(COALESCE(a.Bang, b.Bang) AS NVARCHAR(MAX)), N', ')
FROM (SELECT * FROM #VanTay WHERE Lan = 1) AS a
FULL JOIN (SELECT * FROM #VanTay WHERE Lan = 2) AS b ON b.Bang = a.Bang
WHERE a.Bang IS NULL OR b.Bang IS NULL
   OR a.SoDong <> b.SoDong
   OR ISNULL(a.KiemTra, 0) <> ISNULL(b.KiemTra, 0)
   OR ISNULL(a.Ident, -1)  <> ISNULL(b.Ident, -1);

INSERT #KetQua (Ca, MongDoi, ThucTe, Dat)
VALUES (N'Dữ liệu mẫu không đổi sau 12 ca',
        N'21 bảng giữ nguyên số dòng, nội dung và IDENTITY',
        ISNULL(N'Bảng bị đổi: ' + @BangDoi,
               CONCAT((SELECT COUNT(*) FROM #VanTay WHERE Lan = 2), N' bảng giữ nguyên; hóa đơn tiếp theo là MaHD ',
                      IDENT_CURRENT(N'dbo.HoaDon') + 1)),
        IIF(@BangDoi IS NULL, 1, 0));
GO

/* =====================================================================
   BẢNG TỔNG HỢP
   ===================================================================== */
SELECT Ca                                AS [Ca],
       MongDoi                           AS [Mong đợi],
       ThucTe                            AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI')      AS [Đạt/SAI]
FROM #KetQua
ORDER BY Thu;

DECLARE @SoSai INT = (SELECT COUNT(*) FROM #KetQua WHERE Dat = 0),
        @Tong  INT = (SELECT COUNT(*) FROM #KetQua);
PRINT CONCAT(N'Kết quả: ', @Tong - @SoSai, N'/', @Tong, N' Đạt.');
IF @SoSai > 0
    THROW 50000, N'Có ca kiểm thử SAI, xem bảng tổng hợp.', 1;
GO

SET NOEXEC OFF;   -- trả lại bình thường cho phiên nếu điều kiện chạy không đạt
GO
