/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 10_SaoLuu_TheoLich.sql: một lần sao lưu theo lịch (mục 7.2)
   Thay cho bước T-SQL của job SQL Agent (bản Express không có Agent).

   KHÔNG mở chạy trực tiếp bằng SSMS: file dùng biến sqlcmd $(Loai), $(Thu).
   File 10_SaoLuu_TheoLich.bat gọi:
       sqlcmd -S DESKTOP-Q39RSO5\SQLEXPRESS -E -b -f 65001 -v Loai=FULL Thu="D:\Backup\QLShop" -i 10_SaoLuu_TheoLich.sql
   (Muốn thử trong SSMS: menu Query > SQLCMD Mode, rồi thêm ở đầu file
    :setvar Loai FULL
    :setvar Thu "D:\Backup\QLShop")

   Loai = FULL -> QLShop_FULL_<thời điểm>.bak
          DIFF -> QLShop_DIFF_<thời điểm>.dif
          LOG  -> QLShop_LOG_<thời điểm>.trn
   Mỗi loại một đuôi riêng để file .bat xóa file cũ đúng thời hạn từng loại.
   Không dùng COMPRESSION (Express không hỗ trợ).
   Lỗi thì THROW, sqlcmd -b trả mã lỗi 1 cho file .bat ghi nhật ký.
   ===================================================================== */
SET NOCOUNT ON;

DECLARE @Loai VARCHAR(4)    = UPPER('$(Loai)'),
        @Thu  NVARCHAR(260) = N'$(Thu)',
        @File NVARCHAR(400),
        @Ten  NVARCHAR(128);

IF RIGHT(@Thu, 1) <> N'\' SET @Thu += N'\';

IF @Loai NOT IN ('FULL', 'DIFF', 'LOG')
    THROW 50000, N'Loai phải là FULL, DIFF hoặc LOG.', 1;

SET @File = CONCAT(@Thu, N'QLShop_', @Loai, N'_', FORMAT(SYSDATETIME(), 'yyyyMMdd_HHmmss'),
                   CASE @Loai WHEN 'FULL' THEN N'.bak' WHEN 'DIFF' THEN N'.dif' ELSE N'.trn' END);
SET @Ten  = CONCAT(N'QLShopThoiTrang ', @Loai, N' (Task Scheduler)');

-- DIFF và LOG cần đã có ít nhất một bản FULL (lỗi 3035 / 4214 nếu chưa có)
IF @Loai = 'FULL'
    BACKUP DATABASE QLShopThoiTrang TO DISK = @File WITH CHECKSUM, INIT, NAME = @Ten;
ELSE IF @Loai = 'DIFF'
    BACKUP DATABASE QLShopThoiTrang TO DISK = @File WITH DIFFERENTIAL, CHECKSUM, INIT, NAME = @Ten;
ELSE
    BACKUP LOG QLShopThoiTrang TO DISK = @File WITH CHECKSUM, INIT, NAME = @Ten;

RESTORE VERIFYONLY FROM DISK = @File WITH CHECKSUM;

PRINT CONCAT(CONVERT(CHAR(19), SYSDATETIME(), 120), N'  ', @Loai, N'  OK  ', @File);
