/*
   24: Nối ảnh Kaggle vào bảng HinhAnh cho 13 sản phẩm mẫu.
   Chạy sau các file 01..12 và sau khi chép 26 file ảnh theo
   dataset/web-image-map.csv vào web/QLShopWeb/wwwroot/images/kaggle/.
   Chạy lại an toàn: chỉ cập nhật DuongDan của đúng (MaSP, MaMau).
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

USE QLShopThoiTrang;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @Map TABLE (
        MaSP INT NOT NULL,
        MaMau INT NOT NULL,
        DatasetId INT NOT NULL UNIQUE,
        PRIMARY KEY (MaSP, MaMau)
    );

    INSERT @Map (MaSP, MaMau, DatasetId) VALUES
        (1, 1, 43500), (1, 2, 15528),
        (2, 1, 9694),  (2, 4, 6041),
        (3, 1, 14052), (3, 7, 11712),
        (4, 1, 18898), (4, 6, 39223),
        (5, 2, 15322), (5, 8, 19744),
        (6, 6, 32388), (6, 10, 18628),
        (7, 2, 24194), (7, 12, 24202),
        (8, 2, 26994), (8, 12, 26993),
        (9, 4, 34251), (9, 6, 27623),
        (10, 1, 33209), (10, 9, 38837),
        (11, 2, 30925), (11, 6, 30924),
        (12, 2, 9003),  (12, 10, 24737),
        (13, 2, 10257), (13, 3, 26163);

    UPDATE ha
       SET DuongDan = CONCAT('/images/kaggle/', m.DatasetId, '.jpg')
    FROM dbo.HinhAnh AS ha
    JOIN @Map AS m ON m.MaSP = ha.MaSP AND m.MaMau = ha.MaMau;

    IF @@ROWCOUNT <> 26
        THROW 52401, N'24: Không tìm thấy đủ 26 ảnh/sản phẩm màu mẫu trong HinhAnh.', 1;

    COMMIT TRANSACTION;
    PRINT N'24_AnhDatasetKaggle: đã nối 26 ảnh vào HinhAnh.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
