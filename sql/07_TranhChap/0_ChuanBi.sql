/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 07_TranhChap/0_ChuanBi.sql: chuẩn bị các kịch bản tranh chấp (mục 5)
   - Bật ALLOW_SNAPSHOT_ISOLATION (mục 5.2, 5.3), tắt READ_COMMITTED_SNAPSHOT
     (để READ COMMITTED vẫn khóa như mặc định, đúng như mục 5.2 mô tả).
   - Đặt tồn biến thể 19 (SP005-M08-L, Bomber Xanh rêu L, giá 890.000đ) = 5.
     Đây là ghi thẳng vào BienThe để dựng tình huống; 9_DonDep.sql tính lại tồn
     của mọi biến thể theo nhập - bán + trả về - đổi ra.

   CÁCH CHẠY: mở 2 cửa sổ query trong SSMS (2 phiên), chạy file _A trước rồi
   trong vòng 1-2 giây chạy file _B (riêng kịch bản 3 chạy _B trước).
   Phiên chạy trước sẽ chờ phiên kia xong rồi in dòng thời gian và bảng Đạt/SAI.
   Thông báo từng bước hiện ngay ở tab Messages của mỗi cửa sổ.

   THỨ TỰ ĐỀ NGHỊ (số liệu ở báo cáo lấy theo thứ tự này)
     0_ChuanBi
     1_LostUpdate_A, _B                        mục 5.1: tồn 5 -> 2 dù đã bán 6
     0_ChuanBi, 1_LostUpdate_FIX_A, _B         @Cach = 1 (UPDLOCK)
     0_ChuanBi, 1_LostUpdate_FIX_A, _B         @Cach = 2 (cập nhật nguyên tử)
     0_ChuanBi, 1_LostUpdate_FIX_A, _B         @Cach = 3 (ROWVERSION)
     0_ChuanBi, 1_LostUpdate_FIX_A, _B         @Cach = 4 (REPEATABLE READ -> deadlock)
     0_ChuanBi, 1_SpBanHang_A, _B              hai phiên cùng gọi sp_BanHang (tạo 1 HĐ)
     0_ChuanBi, 2_DirtyRead_A, _B              @Cach của B = 1, 2, 3 (A ROLLBACK nên không cần chạy lại 0)
     3_Phantom_B, _A                           @Cach của B = 1, 2, 3 (mỗi lần A tạo 1 HĐ)
     9_DonDep                                  trả về dữ liệu mẫu (hóa đơn tiếp theo lại là MaHD 24)
     4_GioHang_ChuanBi, 4_GioHang_KhachA, _KhachB     mục 5.4 (Khách A tạo HĐ 24)
     4_GioHang_15Lan_A, _B                     15 lần thanh toán đồng thời thật sự
     9_DonDep                                  trả về dữ liệu mẫu trước khi chạy file 08
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

-- Mục 5.2 (@Cach = 3) và 5.3 (@Cach = 3): cần SNAPSHOT. Có transaction đang mở ở phiên khác thì lệnh chờ chúng xong.
IF (SELECT snapshot_isolation_state FROM sys.databases WHERE name = N'QLShopThoiTrang') <> 1
    ALTER DATABASE QLShopThoiTrang SET ALLOW_SNAPSHOT_ISOLATION ON;

-- RCSI làm READ COMMITTED đọc theo phiên bản (không bị chặn): tắt để demo đúng hành vi mặc định.
-- ROLLBACK IMMEDIATE hủy transaction đang mở ở các cửa sổ khác.
IF (SELECT is_read_committed_snapshot_on FROM sys.databases WHERE name = N'QLShopThoiTrang') = 1
    ALTER DATABASE QLShopThoiTrang SET READ_COMMITTED_SNAPSHOT OFF WITH ROLLBACK IMMEDIATE;
GO

UPDATE dbo.BienThe SET SoLuongTon = 5 WHERE MaBT = 19;

DECLARE @HomNay DATETIME2(0) = CAST(CAST(SYSDATETIME() AS DATE) AS DATETIME2(0));

SELECT N'ALLOW_SNAPSHOT_ISOLATION' AS [Kiểm tra], N'ON' AS [Mong đợi],
       snapshot_isolation_state_desc AS [Thực tế],
       IIF(snapshot_isolation_state = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM sys.databases WHERE name = N'QLShopThoiTrang'
UNION ALL
SELECT N'READ_COMMITTED_SNAPSHOT', N'OFF',
       IIF(is_read_committed_snapshot_on = 1, N'ON', N'OFF'),
       IIF(is_read_committed_snapshot_on = 0, N'Đạt', N'SAI')
FROM sys.databases WHERE name = N'QLShopThoiTrang'
UNION ALL
SELECT N'Tồn MaBT 19 (SP005-M08-L)', N'5', CAST(SoLuongTon AS NVARCHAR(20)),
       IIF(SoLuongTon = 5, N'Đạt', N'SAI')
FROM dbo.BienThe WHERE MaBT = 19;

-- Thông tin tham khảo: số hóa đơn hôm nay (kịch bản 3 đếm các hóa đơn này)
SELECT COUNT(*) AS SoHoaDonHomNay, ISNULL(SUM(ThanhTien), 0) AS DoanhThuHomNay
FROM dbo.HoaDon
WHERE TrangThai = 'HOANTHANH' AND NgayLap >= @HomNay;
GO
