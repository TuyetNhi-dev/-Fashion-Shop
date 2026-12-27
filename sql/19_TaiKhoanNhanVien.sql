/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 19: tài khoản đăng nhập trang quản trị (/quanly) cho nhân viên
            1 bảng TaiKhoanNhanVien (mật khẩu băm PBKDF2-SHA256, băm ở website)
   Chạy sau file 05 (cần NhanVien mẫu). Chạy lại được nhiều lần.

   Đăng nhập bằng NhanVien.TenDangNhap. Nhân viên đã nghỉ (TrangThai = 0) không
   đăng nhập được (website kiểm tra). Quyền theo NhanVien.MaVaiTro, khớp ma trận file 09.

   MẬT KHẨU NHÂN VIÊN MẪU = TÊN ĐĂNG NHẬP + 123 (ví dụ Admin / Admin123, ThuNgan1 / ThuNgan1123)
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
(1, 'PBKDF2$100000$cQEs0fc7OdMYNuN7ISqRlA==$PCNKeNyRiB7SNRn5yXxw7e3FdRmRW5MZVgDgjmG8K3g='),
(2, 'PBKDF2$100000$wCYQRfvgTJbnEq3rI0rzwA==$y6oI3ncB+frmUV2Oj99A/UOPqWi0fKtYByY/+gSMs6U='),
(3, 'PBKDF2$100000$5+6UENAZUCiI30OzJAxWGQ==$fDab8yfZwc+RpFilTng94qs5NJ2loxN/eowoMrEgPq4='),
(4, 'PBKDF2$100000$wS61p8X4wWSqqvRU085oig==$t/MLhuxykO6Am16F1RvpZOkiPbw7n3BaevxHn9p8axU='),
(5, 'PBKDF2$100000$8qs0pHpWWaeQoxmux13Q5g==$aeiGig+cpqhhUDP8Arnew9xnYhhpZBsUsi5PL1IVp1Q='),
(6, 'PBKDF2$100000$xBL1MCc9RcE39H8qmFbiEA==$ODn4nlfpzckoRx704VO0x4qcrvZHqAVT7gQPGPHsKDY='),
(7, 'PBKDF2$100000$yrwr1Qshzp6BHPKydYdYBQ==$utfku/5Fvcnzqow7ryh7hGIkDXjoK2ZQOMvML+xghUI='),
(8, 'PBKDF2$100000$j/Q3Lt+WBpmyEl8OfcWX0g==$Mtfiyfz+qLw5O0rNhMssy6wmzlbh6BXlXfogUrwb1p0='),
(9, 'PBKDF2$100000$UYmJnQV2ZoyzrRJ6R1Y8Fw==$MChEVyWzDFFlvF8P4aC/HoMd+vyuoiorx9JvZ7plnPo='),
(10, 'PBKDF2$100000$VFhdznL6xedoZGogaVwpzA==$Z10gEFkc9c2xxqSfYx4VBWxHGUGvqy02ZLWiDd5KgNo='),
(11, 'PBKDF2$100000$5+cdyL/mkKuZ+xAtWbwe1A==$x7L3G65Cx1rBwRAqu/yBAjFt4CmAg/AG8PJ/VNQbj1E='),
(12, 'PBKDF2$100000$EDHYOXk8imNBNmv/Z9XYGg==$rvpuqJGyPw6oa6v618D71wAIjgRfvW5j0qv6WmQUnZk=')
) AS v (MaNV, MatKhauHash)
WHERE EXISTS (SELECT 1 FROM dbo.NhanVien nv WHERE nv.MaNV = v.MaNV);
GO

-- Tự kiểm tra: mỗi nhân viên mẫu có đúng một tài khoản
IF (SELECT COUNT(*) FROM dbo.TaiKhoanNhanVien) <> (SELECT COUNT(*) FROM dbo.NhanVien WHERE MaNV BETWEEN 1 AND 12)
    THROW 50299, N'19: số tài khoản nhân viên không khớp.', 1;
PRINT N'19_TaiKhoanNhanVien: tự kiểm tra đạt.';
GO
