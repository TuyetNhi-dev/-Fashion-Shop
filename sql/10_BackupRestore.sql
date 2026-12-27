/* =====================================================================
   ĐỒ ÁN CSDL NÂNG CAO - QUẢN LÝ BÁN HÀNG SHOP THỜI TRANG
   File 10: sao lưu và phục hồi (mục 7.2)
   Chạy sau file 09, trước file 07 và 08. Chạy lại được nhiều lần.
   Cần chạy bằng tài khoản sysadmin (BACKUP, RESTORE sang CSDL mới).

   Môi trường: SQL Server 2022 Express
   - Không có SQL Agent: 3 lịch sao lưu chạy bằng Task Scheduler gọi file
     10_SaoLuu_TheoLich.bat (đăng ký bằng 10_DangKyLich.bat).
   - Express không hỗ trợ BACKUP ... WITH COMPRESSION, nên bỏ COMPRESSION.
   - Thư mục sao lưu: biến @Thu ở bước 1 (mặc định D:\Backup\QLShop\).
     Tài khoản dịch vụ NT Service\MSSQL$SQLEXPRESS phải có quyền ghi vào đó.

   KẾ HOẠCH SAO LƯU
     Loại          Lịch                     Lưu giữ   File                         Mục đích
     Full          Chủ nhật 23:00           4 tuần    QLShop_FULL_<thời điểm>.bak   điểm gốc để phục hồi
     Differential  Thứ 2 - Thứ 7, 23:00     2 tuần    QLShop_DIFF_<thời điểm>.dif   chuỗi phục hồi chỉ cần Full + 1 Diff
     Log           mỗi 15 phút              2 tuần    QLShop_LOG_<thời điểm>.trn    về một thời điểm; RPO <= 15 phút
     Bản sao ra ngoài máy chủ: hằng ngày, giữ 1 tháng (nguyên tắc 3-2-1), ví dụ:
         robocopy D:\Backup\QLShop E:\BanSao\QLShop *.bak *.dif *.trn /MIR
     Thử restore: hằng tháng (chính là phần demo của file này).
   - Recovery model FULL (đặt ở file 01). Mọi bản sao lưu dùng CHECKSUM và được
     kiểm tra bằng RESTORE VERIFYONLY.
   - Mục tiêu: RPO <= 15 phút, RTO < 1 giờ.
   - Mỗi loại một đuôi file riêng để file .bat xóa file cũ theo đúng thời hạn từng loại.

   DEMO KHÔI PHỤC VỀ MỘT THỜI ĐIỂM (point-in-time)
     1. Kiểm tra điều kiện, tạo thư mục
     2. Full -> thêm khách 1 -> Diff -> thêm khách 2 -> Log1 -> thêm khách 3
        -> ghi @ThoiDiemAnToan
     3. SỰ CỐ: UPDATE BienThe SET GiaBan = 1000 quên WHERE (hỏng giá mọi biến thể)
        -> Log2 (chứa cả sự cố)
     4. Restore sang CSDL mới QLShopThoiTrang_KhoiPhuc:
        FULL (NORECOVERY) -> DIFF (NORECOVERY) -> LOG1 (NORECOVERY)
        -> LOG2 WITH STOPAT = @ThoiDiemAnToan, RECOVERY
     5. Kiểm tra bản khôi phục: giá đúng, có đủ 3 khách; chép giá về CSDL chính
     6. Lưới an toàn + dọn dữ liệu demo, in kết quả Đạt/SAI và lịch sử sao lưu
   Bước nào lỗi thì SET NOEXEC ON để bỏ qua các bước sau, nhưng bước 6 vẫn chạy:
   nếu giá trong CSDL chính còn sai (sự cố đã xảy ra mà khôi phục thất bại) thì
   lưới an toàn trả giá về từ bản chụp lấy ngay trước sự cố.

   Dọn dữ liệu demo (@DonDuLieuDemo = 1, mặc định): xóa 3 khách demo và các dòng
   LichSuGia do sự cố + sửa giá sinh ra, đặt lại IDENTITY. Dữ liệu mẫu giữ nguyên
   cho file 07, 08 (KhachHang 12, LichSuGia 11). CSDL QLShopThoiTrang_KhoiPhuc
   được giữ lại để xem; xóa bằng: DROP DATABASE QLShopThoiTrang_KhoiPhuc;
   Các bản sao lưu của demo là bản sao lưu thật, nằm trong chuỗi sao lưu.

   KHI CSDL CHÍNH HỎNG HẲN (không chạy trong demo; thay tên file cho đúng)
     -- 1. Sao lưu phần log cuối (tail-log), kể cả khi file dữ liệu đã hỏng
     BACKUP LOG QLShopThoiTrang TO DISK = N'D:\Backup\QLShop\QLShop_TAIL.trn'
         WITH NO_TRUNCATE, NORECOVERY, CHECKSUM;
     -- 2. Restore đè theo chuỗi: Full gần nhất -> Diff gần nhất sau Full đó
     --    -> mọi Log sau Diff theo thứ tự -> tail-log
     RESTORE DATABASE QLShopThoiTrang FROM DISK = N'...\QLShop_FULL_....bak' WITH NORECOVERY, REPLACE, CHECKSUM;
     RESTORE DATABASE QLShopThoiTrang FROM DISK = N'...\QLShop_DIFF_....dif' WITH NORECOVERY, CHECKSUM;
     RESTORE LOG      QLShopThoiTrang FROM DISK = N'...\QLShop_LOG_....trn'  WITH NORECOVERY, CHECKSUM;  -- lặp cho từng file log
     RESTORE LOG      QLShopThoiTrang FROM DISK = N'D:\Backup\QLShop\QLShop_TAIL.trn' WITH RECOVERY, CHECKSUM;
     -- Tìm đúng chuỗi file: truy vấn lịch sử sao lưu ở cuối file này (msdb.dbo.backupset).
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

/* =====================================================================
   BƯỚC 1. THAM SỐ, ĐIỀU KIỆN, THƯ MỤC
   ===================================================================== */
DECLARE @Thu            NVARCHAR(260) = N'D:\Backup\QLShop\',  -- SỬA nếu muốn để chỗ khác
        @DonDuLieuDemo  BIT           = 1;

-- Bảng tạm sống qua các batch trong cùng cửa sổ query
DROP TABLE IF EXISTS #ThamSo, #GiaTruoc, #GiaKhoiPhuc, #KhachKhoiPhuc, #KetQua;
CREATE TABLE #ThamSo (
    Thu             NVARCHAR(260) NOT NULL,
    FileFull        NVARCHAR(400) NOT NULL,
    FileDiff        NVARCHAR(400) NOT NULL,
    FileLog1        NVARCHAR(400) NOT NULL,
    FileLog2        NVARCHAR(400) NOT NULL,
    DonDuLieuDemo   BIT           NOT NULL,
    SoKhachTruoc    INT           NULL,
    SoLSTruoc       INT           NULL,
    IdentKH         BIGINT        NULL,   -- IDENTITY trước demo, để đặt lại khi dọn
    IdentLS         BIGINT        NULL,
    ThoiDiemAnToan  DATETIME      NULL
);
CREATE TABLE #GiaTruoc      (MaBT INT PRIMARY KEY, GiaBan DECIMAL(12,0) NOT NULL);
CREATE TABLE #GiaKhoiPhuc   (MaBT INT PRIMARY KEY, GiaBan DECIMAL(12,0) NOT NULL);
CREATE TABLE #KhachKhoiPhuc (MaKH INT PRIMARY KEY, SoDienThoai VARCHAR(15) NOT NULL);
CREATE TABLE #KetQua (
    STT      INT IDENTITY(1,1) PRIMARY KEY,
    KiemTra  NVARCHAR(200)  NOT NULL,
    MongDoi  NVARCHAR(200)  NOT NULL,
    ThucTe   NVARCHAR(2048) NULL
);

DECLARE @Nhan NVARCHAR(20) = FORMAT(SYSDATETIME(), 'yyyyMMdd_HHmmss'), @Loi NVARCHAR(2048);
IF RIGHT(@Thu, 1) <> N'\' SET @Thu += N'\';

BEGIN TRY
    IF IS_SRVROLEMEMBER('sysadmin') <> 1
        THROW 50000, N'Cần chạy file 10 bằng tài khoản sysadmin.', 1;
    IF (SELECT recovery_model_desc FROM sys.databases WHERE name = N'QLShopThoiTrang') <> N'FULL'
        THROW 50000, N'CSDL phải ở recovery model FULL (file 01) thì mới sao lưu log được.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.BienThe)
        THROW 50000, N'Chưa có dữ liệu mẫu: chạy file 05 trước file 10.', 1;

    -- Tạo thư mục bằng tài khoản dịch vụ SQL Server (đã có thì không làm gì)
    EXEC master.sys.xp_create_subdir @Thu;

    -- Lần chạy trước dừng giữa chừng có thể còn khách demo: xóa trước khi đếm
    DELETE kh
    FROM dbo.KhachHang AS kh
    WHERE kh.SoDienThoai IN ('0388000001', '0388000002', '0388000003')
      AND NOT EXISTS (SELECT 1 FROM dbo.HoaDon  AS hd WHERE hd.MaKH = kh.MaKH)
      AND NOT EXISTS (SELECT 1 FROM dbo.GioHang AS gh WHERE gh.MaKH = kh.MaKH);

    INSERT #ThamSo (Thu, FileFull, FileDiff, FileLog1, FileLog2, DonDuLieuDemo,
                    SoKhachTruoc, SoLSTruoc, IdentKH, IdentLS)
    SELECT @Thu,
           CONCAT(@Thu, N'QLShop_FULL_', @Nhan, N'.bak'),
           CONCAT(@Thu, N'QLShop_DIFF_', @Nhan, N'.dif'),
           CONCAT(@Thu, N'QLShop_LOG_',  @Nhan, N'_1.trn'),
           CONCAT(@Thu, N'QLShop_LOG_',  @Nhan, N'_2.trn'),
           @DonDuLieuDemo,
           (SELECT COUNT(*) FROM dbo.KhachHang),
           (SELECT COUNT(*) FROM dbo.LichSuGia),
           -- Đặt lại về MAX (như file 06): mã tiếp theo = MAX + 1
           (SELECT ISNULL(MAX(MaKH), 0) FROM dbo.KhachHang),
           (SELECT ISNULL(MAX(MaLS), 0) FROM dbo.LichSuGia);

    PRINT CONCAT(N'Thư mục sao lưu: ', @Thu);
END TRY
BEGIN CATCH
    SET @Loi = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (N'Lỗi ở bước 1 (điều kiện, thư mục)', N'Không lỗi', @Loi);
    RAISERROR(N'Bước 1 lỗi: %s. Bỏ qua các bước sao lưu và khôi phục.', 16, 1, @Loi);
    SET NOEXEC ON;
END CATCH;
GO

/* =====================================================================
   BƯỚC 2. FULL -> khách 1 -> DIFF -> khách 2 -> LOG1 -> khách 3 -> thời điểm an toàn
   BACKUP không chạy được trong transaction, nên mỗi lệnh tự commit.
   Lỗi sao lưu thường có hai thông báo (ví dụ 3201 không mở được file, rồi 3013);
   CATCH chỉ giữ được thông báo cuối, nên kèm gợi ý nguyên nhân hay gặp.
   ===================================================================== */
DECLARE @Full NVARCHAR(400), @Diff NVARCHAR(400), @Log1 NVARCHAR(400),
        @Buoc NVARCHAR(100), @Loi NVARCHAR(2048), @AnToan VARCHAR(23);
SELECT @Full = FileFull, @Diff = FileDiff, @Log1 = FileLog1 FROM #ThamSo;

BEGIN TRY
    SET @Buoc = N'Full';
    BACKUP DATABASE QLShopThoiTrang TO DISK = @Full
        WITH CHECKSUM, INIT, NAME = N'QLShopThoiTrang Full (demo file 10)';
    RESTORE VERIFYONLY FROM DISK = @Full WITH CHECKSUM;
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (N'Full backup + RESTORE VERIFYONLY', N'OK', N'OK');

    SET @Buoc = N'thêm khách demo 1';
    EXEC dbo.sp_ThemKhachHang @HoTen = N'Khách demo sao lưu 1 (sau Full)', @SoDienThoai = '0388000001';

    SET @Buoc = N'Differential';
    BACKUP DATABASE QLShopThoiTrang TO DISK = @Diff
        WITH DIFFERENTIAL, CHECKSUM, INIT, NAME = N'QLShopThoiTrang Diff (demo file 10)';
    RESTORE VERIFYONLY FROM DISK = @Diff WITH CHECKSUM;
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (N'Differential backup + RESTORE VERIFYONLY', N'OK', N'OK');

    SET @Buoc = N'thêm khách demo 2';
    EXEC dbo.sp_ThemKhachHang @HoTen = N'Khách demo sao lưu 2 (sau Diff)', @SoDienThoai = '0388000002';

    SET @Buoc = N'Log 1';
    BACKUP LOG QLShopThoiTrang TO DISK = @Log1
        WITH CHECKSUM, INIT, NAME = N'QLShopThoiTrang Log 1 (demo file 10)';
    RESTORE VERIFYONLY FROM DISK = @Log1 WITH CHECKSUM;
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (N'Log backup 1 + RESTORE VERIFYONLY', N'OK', N'OK');

    SET @Buoc = N'thêm khách demo 3';
    EXEC dbo.sp_ThemKhachHang @HoTen = N'Khách demo sao lưu 3 (sau Log 1)', @SoDienThoai = '0388000003';

    -- Cách thời điểm commit của khách 3 và thời điểm sự cố vài giây cho rõ ràng
    WAITFOR DELAY '00:00:01';
    UPDATE #ThamSo SET ThoiDiemAnToan = GETDATE();
    WAITFOR DELAY '00:00:02';

    -- PRINT không nhận truy vấn con, nên gán vào biến trước
    SELECT @AnToan = CONVERT(VARCHAR(23), ThoiDiemAnToan, 121) FROM #ThamSo;
    PRINT CONCAT(N'Thời điểm an toàn (trước sự cố): ', @AnToan);
END TRY
BEGIN CATCH
    SET @Loi = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE(),
                      N' Hay gặp: thư mục không tồn tại, hoặc tài khoản NT Service\MSSQL$SQLEXPRESS không có quyền ghi vào thư mục.');
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (CONCAT(N'Lỗi ở bước 2 (', @Buoc, N')'), N'Không lỗi', @Loi);
    RAISERROR(N'Bước 2 lỗi ở "%s". Chưa có sự cố nào xảy ra; bỏ qua các bước sau.', 16, 1, @Buoc);
    SET NOEXEC ON;
END CATCH;
GO

/* =====================================================================
   BƯỚC 3. SỰ CỐ rồi sao lưu LOG2
   Chụp giá ngay trước sự cố vào #GiaTruoc: dùng để kiểm tra bản khôi phục
   và làm lưới an toàn ở bước 6.
   ===================================================================== */
DECLARE @Log2 NVARCHAR(400), @Buoc NVARCHAR(100), @Loi NVARCHAR(2048);
SELECT @Log2 = FileLog2 FROM #ThamSo;

INSERT #GiaTruoc (MaBT, GiaBan) SELECT MaBT, GiaBan FROM dbo.BienThe;

BEGIN TRY
    SET @Buoc = N'sự cố';
    UPDATE dbo.BienThe SET GiaBan = 1000;   -- SỰ CỐ: quên WHERE (TR3 ghi LichSuGia cho từng biến thể)

    INSERT #KetQua (KiemTra, MongDoi, ThucTe)
    SELECT N'Sự cố: số biến thể bị đổi giá thành 1.000',
           CAST((SELECT COUNT(*) FROM #GiaTruoc) AS NVARCHAR(20)),
           CAST((SELECT COUNT(*) FROM dbo.BienThe WHERE GiaBan = 1000) AS NVARCHAR(20));

    SET @Buoc = N'Log 2';
    BACKUP LOG QLShopThoiTrang TO DISK = @Log2
        WITH CHECKSUM, INIT, NAME = N'QLShopThoiTrang Log 2, có sự cố (demo file 10)';
    RESTORE VERIFYONLY FROM DISK = @Log2 WITH CHECKSUM;
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (N'Log backup 2 (chứa sự cố) + RESTORE VERIFYONLY', N'OK', N'OK');
END TRY
BEGIN CATCH
    SET @Loi = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (CONCAT(N'Lỗi ở bước 3 (', @Buoc, N')'), N'Không lỗi', @Loi);
    RAISERROR(N'Bước 3 lỗi ở "%s". Bước 6 sẽ trả giá về từ bản chụp.', 16, 1, @Buoc);
    SET NOEXEC ON;
END CATCH;
GO

/* =====================================================================
   BƯỚC 4. RESTORE SANG CSDL MỚI QLShopThoiTrang_KhoiPhuc
   File dữ liệu và log đặt cạnh file của CSDL chính, đổi tên bằng MOVE.
   Diff đã chứa khách 1; Log1 thêm khách 2; Log2 dừng ở thời điểm an toàn:
   có khách 3, chưa có sự cố.
   ===================================================================== */
DECLARE @Full NVARCHAR(400), @Diff NVARCHAR(400), @Log1 NVARCHAR(400), @Log2 NVARCHAR(400),
        @ThoiDiem DATETIME, @TenData SYSNAME, @TenLog SYSNAME,
        @FileData NVARCHAR(400), @FileLog NVARCHAR(400), @Buoc NVARCHAR(100), @Loi NVARCHAR(2048);
SELECT @Full = FileFull, @Diff = FileDiff, @Log1 = FileLog1, @Log2 = FileLog2, @ThoiDiem = ThoiDiemAnToan
FROM #ThamSo;

-- Thư mục chứa file của CSDL chính = phần trước dấu \ cuối cùng
SELECT @TenData  = name,
       @FileData = LEFT(physical_name, LEN(physical_name) - CHARINDEX(N'\', REVERSE(physical_name)) + 1)
                   + N'QLShopThoiTrang_KhoiPhuc.mdf'
FROM sys.master_files
WHERE database_id = DB_ID(N'QLShopThoiTrang') AND type = 0;   -- ROWS

SELECT @TenLog   = name,
       @FileLog  = LEFT(physical_name, LEN(physical_name) - CHARINDEX(N'\', REVERSE(physical_name)) + 1)
                   + N'QLShopThoiTrang_KhoiPhuc_log.ldf'
FROM sys.master_files
WHERE database_id = DB_ID(N'QLShopThoiTrang') AND type = 1;   -- LOG

BEGIN TRY
    SET @Buoc = N'xóa bản khôi phục cũ';
    IF DB_ID(N'QLShopThoiTrang_KhoiPhuc') IS NOT NULL
    BEGIN
        ALTER DATABASE QLShopThoiTrang_KhoiPhuc SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
        DROP DATABASE QLShopThoiTrang_KhoiPhuc;
    END

    SET @Buoc = N'RESTORE FULL';
    RESTORE DATABASE QLShopThoiTrang_KhoiPhuc FROM DISK = @Full
        WITH NORECOVERY, CHECKSUM,
             REPLACE,   -- lần trước restore hỏng giữa chừng có thể còn sót file .mdf/.ldf
             MOVE @TenData TO @FileData,
             MOVE @TenLog  TO @FileLog;

    SET @Buoc = N'RESTORE DIFF';
    RESTORE DATABASE QLShopThoiTrang_KhoiPhuc FROM DISK = @Diff WITH NORECOVERY, CHECKSUM;

    SET @Buoc = N'RESTORE LOG 1';
    RESTORE LOG QLShopThoiTrang_KhoiPhuc FROM DISK = @Log1 WITH NORECOVERY, CHECKSUM;

    SET @Buoc = N'RESTORE LOG 2 STOPAT';
    RESTORE LOG QLShopThoiTrang_KhoiPhuc FROM DISK = @Log2 WITH STOPAT = @ThoiDiem, RECOVERY, CHECKSUM;

    INSERT #KetQua (KiemTra, MongDoi, ThucTe)
    VALUES (N'Restore Full -> Diff -> Log1 -> Log2 STOPAT sang QLShopThoiTrang_KhoiPhuc',
            N'ONLINE',
            (SELECT state_desc FROM sys.databases WHERE name = N'QLShopThoiTrang_KhoiPhuc'));
END TRY
BEGIN CATCH
    SET @Loi = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (CONCAT(N'Lỗi ở bước 4 (', @Buoc, N')'), N'Không lỗi', @Loi);
    RAISERROR(N'Bước 4 lỗi ở "%s". Bước 6 sẽ trả giá về từ bản chụp.', 16, 1, @Buoc);
    SET NOEXEC ON;
END CATCH;
GO

/* =====================================================================
   BƯỚC 5. KIỂM TRA BẢN KHÔI PHỤC, CHÉP GIÁ VỀ CSDL CHÍNH
   Đọc bản khôi phục bằng SQL động: nếu một bước trước lỗi (NOEXEC ON) thì batch
   này chỉ được biên dịch, không báo lỗi vì CSDL QLShopThoiTrang_KhoiPhuc chưa có.
   ===================================================================== */
DECLARE @Loi NVARCHAR(2048), @ConSai INT;

BEGIN TRY
    INSERT #GiaKhoiPhuc (MaBT, GiaBan)
    EXEC (N'SELECT MaBT, GiaBan FROM QLShopThoiTrang_KhoiPhuc.dbo.BienThe;');
    INSERT #KhachKhoiPhuc (MaKH, SoDienThoai)
    EXEC (N'SELECT MaKH, SoDienThoai FROM QLShopThoiTrang_KhoiPhuc.dbo.KhachHang;');

    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES
        (N'Bản khôi phục: số biến thể có giá 1.000 (sự cố)',
         N'0',
         CAST((SELECT COUNT(*) FROM #GiaKhoiPhuc WHERE GiaBan = 1000) AS NVARCHAR(20))),
        (N'Bản khôi phục: số biến thể khác giá ngay trước sự cố',
         N'0',
         CAST((SELECT COUNT(*) FROM #GiaTruoc AS g
               LEFT JOIN #GiaKhoiPhuc AS k ON k.MaBT = g.MaBT
               WHERE k.GiaBan IS NULL OR k.GiaBan <> g.GiaBan) AS NVARCHAR(20))),
        (N'Bản khôi phục: có đủ 3 khách demo (sau Full, sau Diff, sau Log1)',
         N'3',
         CAST((SELECT COUNT(*) FROM #KhachKhoiPhuc
               WHERE SoDienThoai IN ('0388000001', '0388000002', '0388000003')) AS NVARCHAR(20))),
        (N'Bản khôi phục: tổng số khách = trước demo + 3',
         CAST((SELECT SoKhachTruoc + 3 FROM #ThamSo) AS NVARCHAR(20)),
         CAST((SELECT COUNT(*) FROM #KhachKhoiPhuc) AS NVARCHAR(20)));

    -- Chép giá đúng từ bản khôi phục về CSDL chính (TR3 ghi LichSuGia cho lần sửa này)
    UPDATE bt
    SET GiaBan = k.GiaBan
    FROM dbo.BienThe AS bt
    JOIN #GiaKhoiPhuc AS k ON k.MaBT = bt.MaBT
    WHERE bt.GiaBan <> k.GiaBan;

    SELECT @ConSai = COUNT(*)
    FROM #GiaTruoc AS g
    JOIN dbo.BienThe AS bt ON bt.MaBT = g.MaBT
    WHERE bt.GiaBan <> g.GiaBan;

    INSERT #KetQua (KiemTra, MongDoi, ThucTe)
    VALUES (N'CSDL chính sau khi chép giá về: số biến thể còn sai giá', N'0', CAST(@ConSai AS NVARCHAR(20)));
    PRINT CONCAT(N'Số biến thể còn sai giá: ', @ConSai);
END TRY
BEGIN CATCH
    SET @Loi = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (N'Lỗi ở bước 5 (kiểm tra, chép giá)', N'Không lỗi', @Loi);
    RAISERROR(N'Bước 5 lỗi. Bước 6 sẽ trả giá về từ bản chụp.', 16, 1);
    SET NOEXEC ON;
END CATCH;
GO

/* =====================================================================
   BƯỚC 6. LƯỚI AN TOÀN, DỌN DỮ LIỆU DEMO, KẾT QUẢ
   Luôn chạy (tắt NOEXEC).
   ===================================================================== */
SET NOEXEC OFF;
GO

DECLARE @SuaTuBanChup INT, @SoSai INT, @IdentKH BIGINT, @IdentLS BIGINT, @Loi NVARCHAR(2048);

/* ---------- Lưới an toàn: giá trong CSDL chính phải bằng giá ngay trước sự cố ---------- */
SELECT @SuaTuBanChup = COUNT(*)
FROM #GiaTruoc AS g
JOIN dbo.BienThe AS bt ON bt.MaBT = g.MaBT
WHERE bt.GiaBan <> g.GiaBan;

IF @SuaTuBanChup > 0
BEGIN
    UPDATE bt
    SET GiaBan = g.GiaBan
    FROM dbo.BienThe AS bt
    JOIN #GiaTruoc AS g ON g.MaBT = bt.MaBT
    WHERE bt.GiaBan <> g.GiaBan;
    RAISERROR(N'Khôi phục không thành công: đã trả giá của %d biến thể về từ bản chụp trước sự cố.', 16, 1, @SuaTuBanChup);
END

INSERT #KetQua (KiemTra, MongDoi, ThucTe)
VALUES (N'Lưới an toàn: số biến thể phải sửa giá từ bản chụp (khác 0 = khôi phục thất bại)',
        N'0', CAST(ISNULL(@SuaTuBanChup, 0) AS NVARCHAR(20)));

/* ---------- Dọn dữ liệu demo để dữ liệu mẫu giữ nguyên ---------- */
IF EXISTS (SELECT 1 FROM #ThamSo WHERE DonDuLieuDemo = 1)
BEGIN
    BEGIN TRY
        SELECT @IdentKH = IdentKH, @IdentLS = IdentLS FROM #ThamSo;

        DELETE kh
        FROM dbo.KhachHang AS kh
        WHERE kh.SoDienThoai IN ('0388000001', '0388000002', '0388000003')
          AND NOT EXISTS (SELECT 1 FROM dbo.HoaDon  AS hd WHERE hd.MaKH = kh.MaKH)
          AND NOT EXISTS (SELECT 1 FROM dbo.GioHang AS gh WHERE gh.MaKH = kh.MaKH);

        -- Dòng LichSuGia của sự cố và của lần chép giá về
        DELETE dbo.LichSuGia WHERE MaLS > @IdentLS;

        DBCC CHECKIDENT (N'dbo.KhachHang', RESEED, @IdentKH) WITH NO_INFOMSGS;
        DBCC CHECKIDENT (N'dbo.LichSuGia', RESEED, @IdentLS) WITH NO_INFOMSGS;

        INSERT #KetQua (KiemTra, MongDoi, ThucTe)
        SELECT N'Dọn demo: số khách như trước demo',
               CAST(SoKhachTruoc AS NVARCHAR(20)),
               CAST((SELECT COUNT(*) FROM dbo.KhachHang) AS NVARCHAR(20))
        FROM #ThamSo
        UNION ALL
        SELECT N'Dọn demo: số dòng LichSuGia như trước demo',
               CAST(SoLSTruoc AS NVARCHAR(20)),
               CAST((SELECT COUNT(*) FROM dbo.LichSuGia) AS NVARCHAR(20))
        FROM #ThamSo;
    END TRY
    BEGIN CATCH
        SET @Loi = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
        INSERT #KetQua (KiemTra, MongDoi, ThucTe) VALUES (N'Lỗi khi dọn dữ liệu demo', N'Không lỗi', @Loi);
    END CATCH;
END

/* ---------- Kết quả ---------- */
SELECT STT,
       KiemTra                                                AS [Kiểm tra],
       MongDoi                                                AS [Mong đợi],
       ThucTe                                                 AS [Thực tế],
       IIF(ISNULL(ThucTe, N'') = MongDoi, N'Đạt', N'SAI')     AS [Đạt/SAI]
FROM #KetQua
ORDER BY STT;

-- Lịch sử sao lưu gần nhất: dùng để chọn đúng chuỗi file khi phải khôi phục thật
SELECT TOP (12)
       bs.backup_start_date                                    AS BatDau,
       CASE bs.type WHEN 'D' THEN 'FULL' WHEN 'I' THEN 'DIFF' WHEN 'L' THEN 'LOG' ELSE bs.type END AS Loai,
       bmf.physical_device_name                                AS TenFile,
       CAST(bs.backup_size / 1048576.0 AS DECIMAL(10,2))       AS DungLuongMB,
       bs.has_backup_checksums                                 AS CoChecksum,
       bs.first_lsn                                            AS FirstLSN,
       bs.last_lsn                                             AS LastLSN,
       bs.differential_base_lsn                                AS DiffBaseLSN
FROM msdb.dbo.backupset         AS bs
JOIN msdb.dbo.backupmediafamily AS bmf ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'QLShopThoiTrang'
ORDER BY bs.backup_start_date DESC, bs.backup_set_id DESC;

SELECT @SoSai = COUNT(*) FROM #KetQua WHERE ISNULL(ThucTe, N'') <> MongDoi;
IF @SoSai > 0 OR NOT EXISTS (SELECT 1 FROM #KetQua)
    THROW 50000, N'Demo sao lưu / khôi phục có bước SAI, xem bảng kết quả.', 1;
GO
