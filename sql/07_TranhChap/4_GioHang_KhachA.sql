/* =====================================================================
   Kịch bản 5.4 - KHÁCH A (MaKH 4) bấm "Thanh toán"
   Chạy 4_GioHang_ChuanBi.sql, rồi file này, trong vòng 2 giây chạy 4_GioHang_KhachB.sql.
   sp_ThanhToanGioHang -> sp_BanHang đọc SanPham 40 WITH (UPDLOCK): tồn 1 >= 1, tạo
   HĐ 24, TR1 trừ tồn còn 0 (khóa X), ghi phương thức thanh toán trên hóa đơn. Website đang chờ cổng thanh
   toán xác nhận (5 giây, vẫn trong transaction nên còn giữ khóa), rồi COMMIT.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '4_GioHang', @Msg NVARCHAR(400), @MaHD INT, @Cho INT = 0,
        @t0 DATETIME2(3) = SYSDATETIME(), @MaGD VARCHAR(50);
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());
DELETE ##TC_NhatKy WHERE KichBan = @KB;

IF (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = 40) <> 1
   OR NOT EXISTS (SELECT 1 FROM dbo.GioHang WHERE MaKH = 4 AND TrangThai = 'DANGMUA')
   OR NOT EXISTS (SELECT 1 FROM dbo.GioHang WHERE MaKH = 6 AND TrangThai = 'DANGMUA')
BEGIN
    RAISERROR(N'Chưa chuẩn bị: chạy 9_DonDep.sql rồi 4_GioHang_ChuanBi.sql trước.', 16, 1);
    RETURN;
END

SET @MaGD = CONCAT('MOMO-TC-A-', FORMAT(SYSDATETIME(), 'yyyyMMddHHmmssfff'));

BEGIN TRY
    BEGIN TRANSACTION;
        EXEC dbo.sp_ThanhToanGioHang @MaKH = 4, @PhuongThuc = 'VIDIENTU', @MaGiaoDich = @MaGD, @MaHD = @MaHD OUTPUT;
        SET @Msg = CONCAT(N'Khách A: sp_ThanhToanGioHang tạo HĐ ', @MaHD, N', tồn túi còn ',
                          (SELECT SoLuongTon FROM dbo.SanPham WHERE MaSP = 40),
                          N'; đang chờ cổng thanh toán (giữ khóa X)');
        INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', @MaHD, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

        WAITFOR DELAY '00:00:05';
    COMMIT TRANSACTION;
    SET @Msg = CONCAT(N'Khách A: THANH TOÁN THÀNH CÔNG sau ', DATEDIFF(MILLISECOND, @t0, SYSDATETIME()),
                      N' ms (COMMIT: hóa đơn, thanh toán, giỏ DADATHANG)');
    INSERT @Log (SuKien, MoTa) VALUES ('COMMIT', @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @Msg = CONCAT(N'Khách A: lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('LOI', ERROR_NUMBER(), @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
END CATCH;

INSERT ##TC_NhatKy (KichBan, Phien, SuKien, Vong, GiaTri, MoTa, LuuLuc)
SELECT @KB, 'A', SuKien, Vong, GiaTri, MoTa, LuuLuc FROM @Log ORDER BY STT;
INSERT ##TC_NhatKy (KichBan, Phien, SuKien) VALUES (@KB, 'A', 'XONG');

/* ---------- Chờ B xong rồi tổng kết ---------- */
WHILE NOT EXISTS (SELECT 1 FROM ##TC_NhatKy WHERE KichBan = @KB AND Phien = 'B' AND SuKien = 'XONG') AND @Cho < 20
BEGIN
    WAITFOR DELAY '00:00:01';
    SET @Cho += 1;
END
IF @Cho >= 20
BEGIN
    RAISERROR(N'Không thấy khách B: chạy 4_GioHang_KhachB.sql trong vòng 2 giây sau A.', 16, 1);
    RETURN;
END

SELECT DATEDIFF(MILLISECOND, MIN(LuuLuc) OVER (), LuuLuc) AS [t (ms)], Phien AS [Phiên], MoTa AS [Sự kiện]
FROM ##TC_NhatKy WHERE KichBan = @KB AND MoTa IS NOT NULL
ORDER BY LuuLuc, STT;

DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(100), ThucTe NVARCHAR(400), Dat BIT);
DECLARE @AMaHD INT, @ACommit INT, @BLoi INT, @BMoTa NVARCHAR(400), @BCho INT, @TonCuoi INT,
        @GioB VARCHAR(10), @HDKH6 INT, @TTA INT;
SELECT @AMaHD   = MAX(IIF(Phien = 'A' AND SuKien = 'BAN',    GiaTri, NULL)),
       @ACommit = SUM(IIF(Phien = 'A' AND SuKien = 'COMMIT', 1, 0)),
       @BLoi    = MAX(IIF(Phien = 'B' AND SuKien = 'LOI',    GiaTri, NULL)),
       @BMoTa   = MAX(IIF(Phien = 'B' AND SuKien = 'LOI',    MoTa,   NULL)),
       @BCho    = MAX(IIF(Phien = 'B' AND SuKien = 'CHO',    GiaTri, NULL))
FROM ##TC_NhatKy WHERE KichBan = @KB;
SELECT @TonCuoi = SoLuongTon FROM dbo.SanPham WHERE MaSP = 40;
SELECT @GioB  = MAX(TrangThai) FROM dbo.GioHang WHERE MaKH = 6 AND MaGH > 28;
SELECT @HDKH6 = COUNT(*) FROM dbo.HoaDon AS hd JOIN dbo.GioHang AS gh ON gh.MaGH = hd.MaGH WHERE gh.MaKH = 6 AND hd.MaHD > 23;
SELECT @TTA   = COUNT(*) FROM dbo.HoaDon WHERE MaHD = @AMaHD AND PhuongThuc = 'VIDIENTU' AND MaGiaoDich IS NOT NULL;

INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
    (N'Khách A thanh toán thành công',             N'HĐ 24',      IIF(@ACommit > 0, CONCAT(N'HĐ ', @AMaHD), N'Không'), IIF(@ACommit > 0 AND @AMaHD = 24, 1, 0)),
    (N'Hóa đơn của A ghi ví điện tử + mã giao dịch', N'1',          CAST(@TTA AS NVARCHAR(20)), IIF(@TTA = 1, 1, 0)),
    (N'Khách B phải chờ khóa của A',               N'>= 1000 ms', CONCAT(@BCho, N' ms'), IIF(@BCho >= 1000, 1, 0)),
    (N'Khách B bị từ chối',                        N'50012',      CAST(@BLoi AS NVARCHAR(20)), IIF(@BLoi = 50012, 1, 0)),
    (N'Thông báo lỗi của B',                       N'Không đủ hàng cho SP012-M02-FREE: tồn 0, cần 1', @BMoTa,
                                                   IIF(@BMoTa LIKE N'%Không đủ hàng cho SP012-M02-FREE: tồn 0, cần 1%', 1, 0)),
    (N'Giỏ của B vẫn còn để sửa (ROLLBACK toàn bộ)', N'DANGMUA',  @GioB, IIF(@GioB = 'DANGMUA', 1, 0)),
    (N'Số hóa đơn mới của B',                      N'0',          CAST(@HDKH6 AS NVARCHAR(20)), IIF(@HDKH6 = 0, 1, 0)),
    (N'Tồn túi cuối (không âm, không bán 2 cái)',  N'0',          CAST(@TonCuoi AS NVARCHAR(20)), IIF(@TonCuoi = 0, 1, 0));

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;
GO
