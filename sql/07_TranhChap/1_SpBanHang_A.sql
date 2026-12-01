/* =====================================================================
   Kịch bản 5.1 - HAI THU NGÂN CÙNG GỌI sp_BanHang - THU NGÂN A (MaNV 4)
   Chạy 0_ChuanBi.sql, rồi file này, trong vòng 1-2 giây chạy 1_SpBanHang_B.sql.
   A bán 3 × MaBT 19 (3 × 890.000 = 2.670.000đ, khách lẻ) trong một transaction
   ngoài và giữ nguyên 5 giây (đang in hóa đơn). sp_BanHang đã khóa BienThe 19
   bằng UPDLOCK và TR1 đã trừ tồn (khóa X), nên B phải chờ; khi A COMMIT, B đọc
   tồn 2 và nhận lỗi 50012. Hóa đơn của A được giữ lại (kịch bản 3 đếm nó);
   9_DonDep.sql xóa đi.
   ===================================================================== */
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

USE QLShopThoiTrang;
GO

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DECLARE @KB VARCHAR(30) = '1_SpBanHang', @Msg NVARCHAR(400), @MaHD INT, @Cho INT = 0;
DECLARE @Ds dbo.KieuDanhSachHang;
DECLARE @Log TABLE (STT INT IDENTITY(1,1), SuKien VARCHAR(10), Vong INT, GiaTri INT, MoTa NVARCHAR(400),
                    LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());

IF OBJECT_ID(N'tempdb..##TC_NhatKy') IS NULL
    CREATE TABLE ##TC_NhatKy (STT INT IDENTITY(1,1) PRIMARY KEY, KichBan VARCHAR(30) NOT NULL, Phien CHAR(1) NOT NULL,
                              SuKien VARCHAR(10) NOT NULL, Vong INT NULL, GiaTri INT NULL, MoTa NVARCHAR(400) NULL,
                              LuuLuc DATETIME2(3) NOT NULL DEFAULT SYSDATETIME());
DELETE ##TC_NhatKy WHERE KichBan = @KB;

IF (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19) <> 5
BEGIN
    RAISERROR(N'Tồn MaBT 19 đang khác 5: chạy 0_ChuanBi.sql trước rồi chạy lại.', 16, 1);
    RETURN;
END

INSERT @Ds (MaBT, SoLuong) VALUES (19, 3);

BEGIN TRY
    BEGIN TRANSACTION;
        EXEC dbo.sp_BanHang @MaNV = 4, @DanhSach = @Ds, @MaHD = @MaHD OUTPUT;
        SET @Msg = CONCAT(N'A: sp_BanHang lập HĐ ', @MaHD, N' (tồn còn ', (SELECT SoLuongTon FROM dbo.BienThe WHERE MaBT = 19),
                          N'), đang in hóa đơn, giữ khóa 5 giây');
        INSERT @Log (SuKien, GiaTri, MoTa) VALUES ('BAN', @MaHD, @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;

        WAITFOR DELAY '00:00:05';
    COMMIT TRANSACTION;
    SET @Msg = N'A: COMMIT';
    INSERT @Log (SuKien, MoTa) VALUES ('COMMIT', @Msg); RAISERROR(N'%s', 0, 1, @Msg) WITH NOWAIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @Msg = CONCAT(N'A: lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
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
    RAISERROR(N'Không thấy phiên B: chạy 1_SpBanHang_B.sql trong vòng 1-2 giây sau A.', 16, 1);
    RETURN;
END

SELECT DATEDIFF(MILLISECOND, MIN(LuuLuc) OVER (), LuuLuc) AS [t (ms)], Phien AS [Phiên], MoTa AS [Sự kiện]
FROM ##TC_NhatKy WHERE KichBan = @KB AND MoTa IS NOT NULL
ORDER BY LuuLuc, STT;

DECLARE @KL TABLE (STT INT IDENTITY(1,1), KiemTra NVARCHAR(200), MongDoi NVARCHAR(100), ThucTe NVARCHAR(400), Dat BIT);
DECLARE @AMaHD INT, @BLoi INT, @BMoTa NVARCHAR(400), @BCho INT, @TonCuoi INT;
SELECT @AMaHD = MAX(IIF(Phien = 'A' AND SuKien = 'BAN', GiaTri, NULL)),
       @BLoi  = MAX(IIF(Phien = 'B' AND SuKien = 'LOI', GiaTri, NULL)),
       @BMoTa = MAX(IIF(Phien = 'B' AND SuKien = 'LOI', MoTa,   NULL)),
       @BCho  = MAX(IIF(Phien = 'B' AND SuKien = 'CHO', GiaTri, NULL))
FROM ##TC_NhatKy WHERE KichBan = @KB;
SELECT @TonCuoi = SoLuongTon FROM dbo.BienThe WHERE MaBT = 19;

INSERT @KL (KiemTra, MongDoi, ThucTe, Dat) VALUES
    (N'A lập được hóa đơn',                   N'Có',          IIF(@AMaHD IS NOT NULL, CONCAT(N'HĐ ', @AMaHD), N'Không'), IIF(@AMaHD IS NOT NULL, 1, 0)),
    (N'B phải chờ khóa của A',                N'>= 1000 ms',  CONCAT(@BCho, N' ms'), IIF(@BCho >= 1000, 1, 0)),
    (N'B bị từ chối',                         N'50012',       CAST(@BLoi AS NVARCHAR(20)), IIF(@BLoi = 50012, 1, 0)),
    (N'Thông báo lỗi của B',                  N'Không đủ hàng cho SP005-M08-L: tồn 2, cần 3', @BMoTa,
                                              IIF(@BMoTa LIKE N'%Không đủ hàng cho SP005-M08-L: tồn 2, cần 3%', 1, 0)),
    (N'Tồn cuối (không bán vượt)',            N'2',           CAST(@TonCuoi AS NVARCHAR(20)), IIF(@TonCuoi = 2, 1, 0));

SELECT STT, KiemTra AS [Kiểm tra], MongDoi AS [Mong đợi], ThucTe AS [Thực tế],
       IIF(Dat = 1, N'Đạt', N'SAI') AS [Đạt/SAI]
FROM @KL ORDER BY STT;
GO
