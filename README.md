# -Fashion-Shop
Đồ án môn học - CSDL Nâng Cao: **Quản lý bán hàng shop thời trang** (CSDL `QLShopThoiTrang` trên SQL Server) kèm website bán hàng và trang quản trị viết bằng ASP.NET Core.

## Cấu trúc thư mục

```
.
├── BaoCao_ThietKe_CSDL.md      Báo cáo thiết kế CSDL (các mục được nhắc trong file SQL)
├── ERD_QLShopThoiTrang.png     Sơ đồ ERD toàn bộ CSDL
├── hinh/                       Hình minh họa cho báo cáo
│   ├── erd_*.png               ERD theo từng nhóm nghiệp vụ
│   ├── class_*.png             Sơ đồ lớp
│   ├── act_*.png               Sơ đồ hoạt động
│   └── seq_*.png               Sơ đồ tuần tự
├── sql/                        Script SQL, chạy theo thứ tự số
└── web/
    ├── design/                 Ghi chú thiết kế giao diện (tokens, bố cục trang sản phẩm)
    └── QLShopWeb/              Website ASP.NET Core (.NET 10)
```

### `sql/`

| File | Nội dung |
|------|----------|
| `01_TaoCSDL_Bang.sql` | Tạo CSDL `QLShopThoiTrang` và 22 bảng |
| `02_Function_View.sql` | 4 function, 4 view |
| `03_StoredProcedure.sql` | Kiểu bảng (TVP) và 9 stored procedure |
| `04_Trigger.sql` | 8 trigger |
| `05_DuLieuMau.sql` | Dữ liệu mẫu |
| `06_KiemThu.sql` | 12 ca kiểm thử |
| `07_TranhChap/` | Kịch bản tranh chấp đồng thời (lost update, dirty read, phantom, giỏ hàng); mỗi kịch bản có file `_A` và `_B` chạy ở 2 cửa sổ SSMS, bắt đầu bằng `0_ChuanBi.sql`, kết thúc bằng `9_DonDep.sql` |
| `08_Index.sql` | Index và so sánh execution plan |
| `09_PhanQuyen.sql` | Phân quyền (role, user) |
| `10_BackupRestore.sql` | Sao lưu và phục hồi |
| `10_SaoLuu_TheoLich.sql`, `10_*.bat` | Sao lưu theo lịch bằng Task Scheduler (SQL Express không có Agent) |
| `11_Web.sql` | Procedure chỉ đọc cho website |
| `12_Sale_Coupon_HinhAnh.sql` | Bảng Sale, CT_Sale, Coupon, HinhAnh |
| `13_GiaoHang.sql` | Giao hàng và trạng thái đơn online |
| `14_KiemKe.sql` | Kiểm kê kho |
| `15_CongNoNCC.sql` | Công nợ nhà cung cấp |
| `16_ThuChi_Quy.sql` | Thu chi và quỹ |
| `17_TaiKhoanWeb.sql` | Tài khoản đăng nhập website của khách |
| `18_Web_BanChay.sql` | View bán chạy cho website |
| `19_TaiKhoanNhanVien.sql` | Tài khoản nhân viên cho trang quản trị |
| `20_DanhMuc.sql` | Quản lý danh mục sản phẩm |
| `21_Web_ChinhSach.sql` | Quyền đọc cho trang chính sách khách hàng |
| `22_AI_DuBao_GoiY.sql` | Dự báo số lượng bán (hồi quy tuyến tính) và gợi ý sản phẩm mua cùng (luật kết hợp) |

### Dataset ảnh sản phẩm

Dataset Kaggle Fashion Product Images (Small) nằm trong `dataset/fashion-product-images-small/`. Mapping 26 ảnh cho 13 sản phẩm mẫu và hướng dẫn nối vào SQL/web được ghi tại `dataset/README.md`; chạy thêm `sql/24_AnhDatasetKaggle.sql` sau khi tạo schema và dữ liệu mẫu.

### `web/QLShopWeb/`

| Thư mục / file | Nội dung |
|----------------|----------|
| `Program.cs` | Khởi tạo ứng dụng, đăng ký trang và API |
| `Api/` | REST API: `Api.cs` cho khách, `ApiQuanLy.cs` cho trang quản trị (kiểm tra quyền theo vai trò) |
| `DuLieu/` | Truy cập CSDL (`Db.cs`), model, nghiệp vụ gọi procedure |
| `Pages/` | Razor Pages: trang chủ, giỏ hàng, đơn hàng, đăng ký, đăng nhập, chính sách |
| `TienIch/` | Định dạng, băm mật khẩu, phiên đăng nhập |
| `wwwroot/` | CSS/JS của website, trang quản trị `quanly/`, tài liệu API `api.html` |
| `appsettings.json` | Chuỗi kết nối `QLShop` (mặc định `localhost\SQLEXPRESS`, Windows Authentication) |

## Cách chạy

1. Mở SSMS, chạy các file trong `sql/` theo thứ tự số (01 → 22; `07_TranhChap` là phần thử nghiệm, chạy riêng).
2. Sửa chuỗi kết nối trong `web/QLShopWeb/appsettings.json` nếu tên server khác.
3. Chạy website:
   ```
   cd web/QLShopWeb
   dotnet run
   ```
   Mở http://localhost:5080 (trang quản trị: `/quanly/`).
