/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 19: tài khoản đăng nhập trang quản trị (/quanly) cho nhân viên
            1 bảng TaiKhoanNhanVien (mật khẩu băm PBKDF2-SHA256, băm ở website)
   Chạy sau file 05 (cần NhanVien mẫu). Chạy lại được nhiều lần.

   Đăng nhập bằng NhanVien.TenDangNhap. Nhân viên đã nghỉ (TrangThai = 0) không
   đăng nhập được (website kiểm tra). Quyền theo NhanVien.MaVaiTro, khớp ma trận file 09.

   MẬT KHẨU MẶC ĐỊNH CỦA MỌI NHÂN VIÊN MẪU: NhanVien@2026
   (chỉ để chấm đồ án; đăng nhập xong đổi qua API /api/admin/doimatkhau hoặc nút
    "Đổi mật khẩu" trên trang quản trị). Chuỗi dưới đây là chuỗi băm, không phải mật khẩu.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE QLShopThoiTrang;
GO

DROP TABLE IF EXISTS dbo.TaiKhoanNhanVien;
GO

CREATE TABLE dbo.TaiKhoanNhanVien (
    MaNV         INT          NOT NULL,
    MatKhauHash  VARCHAR(200) NOT NULL,  -- dạng PBKDF2$<số vòng>$<salt base64>$<băm base64>
    NgayDoiMK    DATETIME2(0) NOT NULL CONSTRAINT DF_TaiKhoanNhanVien_NgayDoiMK DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_TaiKhoanNhanVien PRIMARY KEY (MaNV),
    CONSTRAINT FK_TaiKhoanNhanVien_NhanVien FOREIGN KEY (MaNV) REFERENCES dbo.NhanVien (MaNV),
    CONSTRAINT CK_TaiKhoanNhanVien_MatKhauHash CHECK (MatKhauHash LIKE 'PBKDF2$%')
);
GO

-- Chỉ tạo tài khoản cho nhân viên mẫu đang có
INSERT dbo.TaiKhoanNhanVien (MaNV, MatKhauHash)
SELECT v.MaNV, v.MatKhauHash
FROM (VALUES
(1, 'PBKDF2$100000$CDGAAe7/XUI6KYeJ6FZw3A==$qO+eEQ6Taz5e0lsIbr3Q6fXnKtK4o2JkT/f1n8edr+A='),
(2, 'PBKDF2$100000$bzhX1XRKRSK2S1iCeyhA3A==$09lbBTZvS8KatRcVbNoJEvYqoaqPrxDgnjGYEPLT6cg='),
(3, 'PBKDF2$100000$tniJdrzWONumKVmI+t5brw==$+Amk5/3F63p8ayF8vCdyjn8xt+BAgPRDUphSJnSA0Ig='),
(4, 'PBKDF2$100000$UvRWghdMfCFHw7EtGNLPKg==$Si1GOCsSTLec5ZzaKEwbabgPYGiLaUFJXeml1+QWyYM='),
(5, 'PBKDF2$100000$U0R6MM7c3zZL4CsAY6lzWg==$W94O1C5xeG4CA6NIB9DRXw4OcPK6WhSKbbA5O5MuCpo='),
(6, 'PBKDF2$100000$6dopwQVIsEtZnzWk7dE2JA==$xp6Rk89xsZg9b2Y9XBger2/E2EA8ZUVdmKP3sQ5ZJi8='),
(7, 'PBKDF2$100000$NpuMmRxEvAjZpUhmo5uEJw==$yHAw5N/cE2dXegMMUB4VpvdhXAy+ammBNV47NAbbeKc='),
(8, 'PBKDF2$100000$c8cyYvLuIOKZnUvonpVvag==$iFh+6n327hCTPyifQH3yogZaEOKyLkToeM1Ye09lPLk='),
(9, 'PBKDF2$100000$1RlfK0EpGVIRMw+kwQwjbg==$yXbg6ou7PCNxBBPOXEMcUtaxciDY6nRjdwfJos4AYzk='),
(10, 'PBKDF2$100000$Ocn4TUBsM0wYlP7afD/XWA==$UcppSXkYUOKnLdLfyonQjUzgwpN3EMeZLP1k7ZXI3A8='),
(11, 'PBKDF2$100000$dY5Oyu/FevfQ6/2eanIe3g==$qziU6bxS8vJZIat0AuMsRYjlFoKLqMpUYLYBGcqB4lo='),
(12, 'PBKDF2$100000$KWskdQ0SIpqBgNbKU/1lKg==$XMGMqyMKG0EVxDVsgsu+pLloAeRyFxQ/VtccxuyEN2I=')
) AS v (MaNV, MatKhauHash)
WHERE EXISTS (SELECT 1 FROM dbo.NhanVien nv WHERE nv.MaNV = v.MaNV);
GO

-- Tự kiểm tra: mỗi nhân viên mẫu có đúng một tài khoản
IF (SELECT COUNT(*) FROM dbo.TaiKhoanNhanVien) <> (SELECT COUNT(*) FROM dbo.NhanVien WHERE MaNV BETWEEN 1 AND 12)
    THROW 50299, N'19: số tài khoản nhân viên không khớp.', 1;
PRINT N'19_TaiKhoanNhanVien: tự kiểm tra đạt.';
GO
