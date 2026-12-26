# QLShop WinForms (.NET 8)

Ứng dụng quản lý nội bộ cho CSDL `QLShopThoiTrang`. Chạy sau khi đã chạy các file `sql/` (đặc biệt `19_TaiKhoanNhanVien.sql`).

## Chạy

1. Cài .NET 8 Desktop Runtime (hoặc SDK 8+).
2. Sửa chuỗi kết nối trong `App.config` (mục `QLShop`) nếu tên server khác.
3. `dotnet run` trong thư mục này.

Đăng nhập bằng tên đăng nhập và mật khẩu của nhân viên mẫu (xem ghi chú trong `sql/19_TaiKhoanNhanVien.sql`).

## Phân quyền trên giao diện

| Vai trò (VaiTro) | Chức năng |
|---|---|
| Admin | Tất cả: nhân viên và tài khoản, sản phẩm, biến thể, nhà cung cấp, khuyến mãi, hạng thành viên, khách hàng (xem), bán hàng, đổi trả, thêm khách, tồn kho, nhập hàng, báo cáo |
| Quản lý | Báo cáo doanh thu, sản phẩm, khuyến mãi, hạng thành viên |
| Thu ngân | Bán hàng (`sp_BanHang`), đổi trả (`sp_DoiTraHang`), thêm khách (`sp_ThemKhachHang`), tồn kho |
| Thủ kho | Nhập hàng (`sp_NhapHang`), tồn kho, biến thể, nhà cung cấp |

Vai trò khác (Kế toán, CSKH, ...) đăng nhập sẽ bị từ chối vì chưa có giao diện.

## Ghi chú

- Mật khẩu băm theo PBKDF2-SHA256 đúng định dạng bảng `TaiKhoanNhanVien` (`PBKDF2$...`), không phải SHA2_256.
- Mọi câu lệnh dùng tham số (`SqlParameter`); không ghép chuỗi giá trị người dùng nhập vào SQL.
- Phân quyền chỉ ở mức giao diện. Muốn CSDL tự chặn theo từng người, cần kết nối bằng login riêng theo `sql/09_PhanQuyen.sql`.
- Nhân viên nghỉ việc: bỏ tích "Đang làm việc" ở màn hình nhân viên; không xóa cứng.
