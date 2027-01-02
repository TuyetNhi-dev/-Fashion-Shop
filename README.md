# -Fashion-Shop
Đồ án môn học - CSDL Nâng Cao: **Quản lý bán hàng shop thời trang** (CSDL `QLShopThoiTrang` trên SQL Server) kèm website bán hàng và trang quản trị viết bằng ASP.NET Core.

## Cấu trúc thư mục

```
.
├── BaoCao_ThietKe_CSDL.md      Báo cáo thiết kế CSDL (các mục được nhắc trong file SQL)
├── hinh/                       Sơ đồ cho báo cáo (mỗi sơ đồ có .png và bản vẽ gốc .drawio)
│   ├── rd_qlshopthoitrang.*    Sơ đồ quan hệ (RD) toàn hệ thống: 36 bảng, 45 khóa ngoại
│   ├── dfd_*.*                 DFD mức ngữ cảnh và mức 1
│   ├── uc_usecase.*            Sơ đồ use case
│   ├── class_*.*               Sơ đồ lớp
│   ├── seq_*.*                 Sơ đồ tuần tự
│   └── act_*.*                 Sơ đồ hoạt động
├── QLShop.sln                  Solution gồm 2 project backend + frontend
├── sql/                        Script SQL, chạy theo thứ tự số
├── backend/
│   └── QLShopApi/              Thư viện C#: truy cập CSDL (tham số hóa), nghiệp vụ, băm mật khẩu
└── frontend/
    ├── design/                 Ghi chú thiết kế giao diện (tokens, bố cục trang sản phẩm)
    └── QLShopMvc/              Website ASP.NET Core MVC (.NET 10): cổng khách hàng và cổng nhân viên; chạy kèm backend
```

### `sql/`

| File | Nội dung |
|------|----------|
| `01_TaoCSDL_Bang.sql` | Tạo CSDL `QLShopThoiTrang` và 19 bảng |
| `02_Function_View.sql` | 4 function, 4 view |
| `03_StoredProcedure.sql` | Kiểu bảng (TVP) và 9 stored procedure |
| `04_Trigger.sql` | 11 trigger |
| `05_DuLieuMau.sql` | Dữ liệu mẫu |
| `06_KiemThu.sql` | 16 ca kiểm thử |
| `07_TranhChap/` | Kịch bản tranh chấp đồng thời (lost update, dirty read, phantom, giỏ hàng); mỗi kịch bản có file `_A` và `_B` chạy ở 2 cửa sổ SSMS, bắt đầu bằng `0_ChuanBi.sql`, kết thúc bằng `9_DonDep.sql` |
| `08_Index.sql` | Index và so sánh execution plan |
| `09_PhanQuyen.sql` | Phân quyền (role, user) |
| `10_BackupRestore.sql` | Sao lưu và phục hồi |
| `10_SaoLuu_TheoLich.sql`, `10_*.bat` | Sao lưu theo lịch bằng Task Scheduler (SQL Express không có Agent) |
| `11_Web.sql` | Procedure chỉ đọc cho website (chạy sau file 12) |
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
| `23_KiemThu_TongHop.sql` | Kiểm thử tổng hợp sau khi chạy hết 01 → 22: số đối tượng, toàn vẹn dữ liệu, các trigger và procedure chính |
| `24_RBTV.sql` | Kiểm chứng 31 ràng buộc toàn vẹn theo 7 loại (nội dung, bảng tầm ảnh hưởng: `design/RBTV.md`); chạy sau 23, không để lại dữ liệu |
| `25_DoThiQuanHe.sql` | Đồ thị quan hệ (15 bảng lõi): 11 con đường truy xuất, chỉ SELECT; cách dựng 7 bước ở `design/DoThiQuanHe.md`, hình `hinh/dothi_quanhe.png` |
| `26_AI_ChatTuVan.sql` | Chatbot tư vấn Quýt: procedure tìm sản phẩm theo điều kiện, nhật ký câu hỏi; chạy sau 22, chạy lại file 09 hoặc 11 thì phải chạy lại file này |

### `backend/QLShopApi/` (backend)

| Thư mục | Nội dung |
|---------|----------|
| `DuLieu/` | Truy cập CSDL (`Db.cs`), model, nghiệp vụ gọi procedure |
| `TienIch/` | Định dạng, băm mật khẩu, phiên đăng nhập |

### `frontend/QLShopMvc/` (frontend, project chạy)

| Thư mục / file | Nội dung |
|----------------|----------|
| `Program.cs` | Khởi tạo ứng dụng, đăng nhập Cookie, chuyển hướng về cổng đăng nhập phù hợp |
| `Controllers/` | Home, Account, Shop (khách hàng), Admin (nhân viên, phân quyền `[Authorize(Roles=...)]`) |
| `Views/` | Giao diện Bootstrap 5 tiếng Việt: layout cho khách, layout quản trị có menu theo vai trò, trang 403 |
| `appsettings.json` | Chuỗi kết nối `QLShop` (`Server=localhost\SQLEXPRESS`, Windows Authentication), model AI của Quýt (`Quyt:Model`) |

Frontend dùng lại lớp truy cập CSDL, băm mật khẩu của `backend/QLShopApi`.

## Cách chạy

1. Mở SSMS, chạy các file trong `sql/` theo thứ tự: 01 → 06, 09, 10, 08, 12, 11, rồi 13 → 26 (file 11 cần file 12 chạy trước; `07_TranhChap` là phần thử nghiệm, chạy riêng).
2. Sửa chuỗi kết nối trong `frontend/QLShopMvc/appsettings.json` nếu tên server khác.
3. (Tùy chọn) Đặt khóa Gemini cho chatbot Quýt ở biến môi trường `Quyt__ApiKey`, rồi mở lại terminal; không ghi khóa vào `appsettings.json`. Thiếu khóa thì Quýt vẫn tìm hàng theo từ khóa, chỉ không có lời tư vấn của AI.
4. Chạy website:
   ```
   cd frontend/QLShopMvc
   dotnet run --urls http://localhost:5090
   ```
   Mở http://localhost:5090 (khách hàng) và http://localhost:5090/Admin/Login (nhân viên).

### Trang quản trị `/Admin` (nhân viên)

Nhân viên làm mọi việc trên trang quản trị của website, không có ứng dụng desktop riêng. Menu hiện theo vai trò:

| Vai trò | Chức năng |
|---|---|
| Admin | Tất cả chức năng bên dưới, cộng nhân viên (cấp tài khoản, sửa vai trò, đặt lại mật khẩu, khóa / mở lại), vai trò, tài khoản |
| Quản lý | Báo cáo doanh thu theo khoảng ngày, sản phẩm (mỗi màu × size một mã), ảnh sản phẩm, đổi giá, khuyến mãi, coupon, hạng thành viên, hóa đơn, khách hàng, tồn kho |
| Thu ngân | Bán hàng tại quầy (tìm khách theo số điện thoại, nhập mã giao dịch thẻ / chuyển khoản / ví), đổi trả, thêm khách hàng, hóa đơn, khách hàng, tồn kho |
| Thủ kho | Nhập hàng, nhà cung cấp (thêm, sửa), kiểm kê, tồn kho |

Vai trò khác (Kế toán, CSKH, Marketing, ...) đăng nhập được nhưng chỉ thấy trang Tổng quan.

### Tài khoản nhân viên mẫu (file `sql/19_TaiKhoanNhanVien.sql`)

Mật khẩu = tên đăng nhập + `123`. Khách hàng không có tài khoản mẫu, tự bấm **Đăng ký** trên website.

| Tên đăng nhập | Mật khẩu | Vai trò |
|---|---|---|
| `Admin` | `Admin123` | Admin |
| `QuanLy1`, `QuanLy2` | `QuanLy1123`, `QuanLy2123` | Quản lý |
| `ThuNgan1` … `ThuNgan4` | `ThuNgan1123` … `ThuNgan4123` | Thu ngân |
| `ThuKho1`, `ThuKho2` | `ThuKho1123`, `ThuKho2123` | Thủ kho |
| `KeToan` | `KeToan123` | Kế toán |
| `CSKH` | `CSKH123` | Chăm sóc khách hàng |
| `Marketing` | `Marketing123` | Marketing |
