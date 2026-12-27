# ĐỒ ÁN CƠ SỞ DỮ LIỆU NÂNG CAO
## Hệ thống Quản lý bán hàng tại shop thời trang (SQL Server)

**CSDL:** `QLShopThoiTrang` · **Collation:** `Vietnamese_CI_AS` · **Đã chạy thử trên:** SQL Server 2022 Express (bản này không có SQL Agent và không hỗ trợ nén bản sao lưu)

### Danh sách file script

| File | Nội dung | Mục |
|---|---|---|
| `01_TaoCSDL_Bang.sql` | Tạo CSDL, 19 bảng, đầy đủ PK, FK, CHECK, UNIQUE, DEFAULT | 2, 3 |
| `02_Function_View.sql` | 4 function, 4 view | 4 |
| `03_StoredProcedure.sql` | 3 kiểu bảng (TVP) và 9 stored procedure (bán hàng qua giỏ, thêm vào giỏ, thanh toán giỏ) | 4 |
| `04_Trigger.sql` | 11 trigger | 4 |
| `05_DuLieuMau.sql` | Dữ liệu mẫu (mỗi bảng từ 10 dòng), nạp qua procedure | 3 |
| `06_KiemThu.sql` | 16 ca kiểm thử, gồm các lỗi nghiệp vụ mong đợi | 4 |
| `07_TranhChap/*.sql` | 17 file: chuẩn bị; kịch bản 2 thu ngân (lost update và 4 cách khắc phục, hai phiên cùng gọi `sp_BanHang`, dirty read, phantom); kịch bản 2 khách online cùng thanh toán món cuối cùng, kể cả 15 lần chạy đồng thời thật sự; `9_DonDep.sql` trả về dữ liệu mẫu | 5 |
| `08_Index.sql` | Sinh 200.000 hóa đơn, so sánh plan trước và sau khi tạo index | 6 |
| `09_PhanQuyen.sql` | Login, user, role, GRANT/DENY/REVOKE, kiểm thử bằng `EXECUTE AS` | 7 |
| `10_BackupRestore.sql` | Demo Full/Diff/Log, khôi phục về một thời điểm (point-in-time) | 7 |
| `10_SaoLuu_TheoLich.sql`, `10_SaoLuu_TheoLich.bat`, `10_DangKyLich.bat` | Sao lưu theo lịch bằng Task Scheduler, thay cho job SQL Agent | 7 |
| `12_Sale_Coupon_HinhAnh.sql` | Thêm 4 bảng Sale, CT_Sale, Coupon, HinhAnh, 2 trigger, function F7 giá có tính sale, dữ liệu mẫu và tự kiểm tra | 2, 3, 4 |
| `13_GiaoHang.sql` | Thêm 3 bảng DonViVanChuyen, GiaoHang, LichSuGiaoHang, 1 trigger trạng thái giao, dữ liệu mẫu và tự kiểm tra | 1, 2, 3, 4 |
| `14_KiemKe.sql` | Thêm 2 bảng PhieuKiemKe, CT_KiemKe, 2 trigger (khóa phiếu, chốt điều chỉnh tồn), dữ liệu mẫu và tự kiểm tra | 1, 2, 3, 4 |
| `15_CongNoNCC.sql` | Thêm bảng ThanhToanNCC (phiếu chi trả nhà cung cấp), 2 trigger, function F5 công nợ tại một ngày, dữ liệu mẫu và tự kiểm tra | 1, 2, 3, 4 |
| `16_ThuChi_Quy.sql` | Thêm 3 bảng QuyTien, DanhMucThuChi, PhieuThuChi, 1 trigger, view V5 sổ quỹ (gộp 4 nguồn tiền), function F6 số dư quỹ tại một ngày, dữ liệu mẫu và tự kiểm tra | 1, 2, 3, 4 |
| `11_Web.sql` | Procedure chỉ đọc và view `vw_Web_SanPham` cho website (mỗi procedure chỉ trả dữ liệu của một khách) | 7, 8 |
| `17_TaiKhoanWeb.sql` | Bảng TaiKhoanWeb (mật khẩu băm PBKDF2, 1–1 với KhachHang), procedure đăng ký và lấy chuỗi băm | 2, 8 |
| `18_Web_BanChay.sql` | View `vw_Web_BanChay` cho tab "Bán chạy" của website | 8 |
| `19_TaiKhoanNhanVien.sql` | Bảng TaiKhoanNhanVien (mật khẩu băm, 1–1 với NhanVien) cho trang quản trị | 2, 8 |
| `20_DanhMuc.sql` | Thêm danh mục bằng tay hoặc nhập từ file CSV (tất cả hoặc không) | 8 |
| `21_Web_ChinhSach.sql` | Quyền đọc mức cột cho trang "Chính sách khách hàng" | 7 |
| `22_AI_DuBao_GoiY.sql` | **AI:** 2 bảng AI_LanHuanLuyen, AI_LuatMuaCung; function F8 dự báo số lượng bán (hồi quy tuyến tính); procedure đề xuất nhập hàng, huấn luyện và gợi ý "thường được mua cùng" (luật kết hợp); tự kiểm tra và đánh giá mô hình | 9 |
| `23_KiemThu_TongHop.sql` | Kiểm thử tổng hợp sau khi chạy hết: số đối tượng (36 bảng, 19 trigger, 16 index), toàn vẹn dữ liệu, các trigger và procedure chính; 91 dòng Đạt/SAI | 4 |
| `24_RBTV.sql` | Kiểm chứng 31 ràng buộc toàn vẹn theo 7 loại; mỗi ca vi phạm chạy trong transaction rồi ROLLBACK và phải bị chặn đúng mã lỗi (mục 2.5, chi tiết ở `design/RBTV.md`) | 2, 4 |
| `hinh/rd_qlshopthoitrang.png` | Sơ đồ quan hệ (RD) toàn hệ thống (mục 2.1) | 2 |
| `hinh/*.png` | 10 sơ đồ UML: 3 sơ đồ lớp, 4 sơ đồ tuần tự, 3 sơ đồ hoạt động (vẽ theo thiết kế cũ, xem mục 8) | 8 |

**Thứ tự chạy:** 01 → 02 → 03 → 04 → 05 → 06 → 09 → 10 → 07 → 08 → 12 → 13 → 14 → 15 → 16 → 11 → 17 → 18 → 19 → 20 → 21 → 22 → 23. Các file từ 02 đến 23 đều có phần tự kiểm tra, in bảng Đạt/SAI. Lần chạy sạch gần nhất (01 → 23 trên SQL Server 2022 Express): mọi dòng đều Đạt, 0 SAI.
- File 22 chạy sau file 18 (dùng `vw_Web_BanChay`) và sau file 09 (cấp quyền cho `r_WebApp`, `r_ThuKho`). Mỗi lần chạy file 22 thêm một lần huấn luyện mới; website luôn dùng lần mới nhất. Chạy lại file 09 thì phải chạy lại 11, 17, 18, 21, 22 để cấp lại quyền.
- File 12 đến 15 chỉ cần dữ liệu mẫu của file 05, nên chạy được ở bất kỳ lúc nào sau file 05 (kể cả sau file 08). File 16 chạy sau file 15, vì sổ quỹ đọc bảng `ThanhToanNCC`; chạy lại file 15 thì phải chạy lại file 16. Chạy lại file 01 (xóa CSDL) thì phải chạy lại từ 12 đến 16.
- Thư mục 07 chạy theo thứ tự ghi ở đầu `0_ChuanBi.sql` và kết thúc bằng `9_DonDep.sql`, để file 08 chạy trên đúng dữ liệu mẫu. Hóa đơn là chứng từ nên trigger TR7 chặn DELETE; chỉ `9_DonDep.sql` được xóa hóa đơn demo, bằng cách bật cờ phiên `EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', 1` rồi tắt ngay sau khi xóa.
- File 08 sinh dữ liệu lớn nên chạy sau cùng. Muốn quay về dữ liệu mẫu thì chạy lại từ 01 đến 05. Sau file 08 thì `9_DonDep.sql` từ chối chạy, vì nó không xóa được phiếu nhập bù và khách thử tải.
- Chạy lại riêng file 03 thì phải chạy lại cả file 09. Lý do: `CREATE TYPE` không có `OR ALTER`, nên file 03 xóa rồi tạo lại 3 kiểu bảng cùng 4 procedure dùng chúng, làm mất các quyền EXECUTE đã cấp ở file 09.
- File 10 sao lưu vào `D:\Backup\QLShop\` (biến `@Thu`). Tài khoản dịch vụ `NT Service\MSSQL$SQLEXPRESS` phải có quyền ghi vào thư mục này.

---

## 1. Phân tích nghiệp vụ

### 1.1. Tác nhân

| Vai trò | Công việc chính |
|---|---|
| **Admin** | Quản trị hệ thống, tài khoản, phân quyền, sao lưu |
| **Quản lý** | Quản lý sản phẩm, giá và khuyến mãi; duyệt hủy hóa đơn; xem báo cáo |
| **Thu ngân** | Lập hóa đơn, áp mã khuyến mãi, tích và trừ điểm, đổi trả, đăng ký thành viên |
| **Thủ kho** | Lập phiếu nhập, quản lý nhà cung cấp, theo dõi tồn kho |
| **Khách hàng** | Mua tại quầy (khách lẻ hoặc thành viên) hoặc mua online qua giỏ hàng (phải có tài khoản thành viên) |
| **Website** | Tài khoản ứng dụng gọi thủ tục giỏ hàng và thanh toán thay cho khách online |

Admin, Quản lý, Thu ngân và Thủ kho làm việc trên trang quản trị `/Admin` của website (mục 8), menu hiện theo vai trò; hệ thống không có ứng dụng desktop riêng. Khách hàng dùng trang bán hàng của cùng website.

### 1.2. Các quy trình và quy tắc nghiệp vụ

**a) Sản phẩm.** Theo yêu cầu "mỗi sản phẩm một mã", một *sản phẩm* là một món hàng cụ thể gồm **tên, thương hiệu, màu và size**, ví dụ "Áo thun cổ tròn Basic, Mộc Basic, Đen, M" (SKU `SP001-M02-M`). Sản phẩm là đơn vị bán, đơn vị tính tồn kho và đơn vị mang giá. Sản phẩm thuộc một *danh mục* (danh mục có phân cấp cha con, như Áo → Áo thun) và một *thương hiệu*. Các sản phẩm cùng tên và cùng thương hiệu, chỉ khác màu hoặc size, gọi là một **mẫu**; website hiển thị một mẫu thành một thẻ sản phẩm, có các ô chọn màu và size.
- QT1: Mỗi bộ (tên, thương hiệu, màu, size) chỉ có đúng một sản phẩm, và mỗi sản phẩm có một mã SKU riêng.
- QT2: Giá bán phải lớn hơn 0, tồn kho không được âm. Mọi lần đổi giá đều được ghi vào lịch sử giá.
- QT3: Khi tồn kho xuống bằng hoặc dưới `TonToiThieu`, hệ thống cảnh báo "Sắp hết".

**b) Nhập hàng.** Thủ kho lập phiếu nhập từ một nhà cung cấp. Mỗi dòng của phiếu ghi sản phẩm, số lượng và đơn giá nhập.
- QT4: Lập phiếu nhập thì tồn kho tự tăng. Phiếu nhập chỉ được giảm hoặc xóa khi hàng của phiếu chưa bị bán (tồn không được âm).
- QT5: Giá nhập phải nhỏ hơn giá bán.
- QT5b (file 14): Định kỳ thủ kho lập phiếu kiểm kê. Mỗi dòng ghi số tồn trên máy lúc đếm và số đếm thực tế; có chênh lệch thì phải ghi lý do. Chốt phiếu thì tồn kho được điều chỉnh bằng phần chênh lệch, hủy phiếu thì tồn không đổi. Phiếu đã chốt hoặc đã hủy không được sửa.
- QT5c (file 15): Kế toán trả tiền nhà cung cấp theo từng phiếu nhập, trả một lần hoặc nhiều lần; tổng đã trả không vượt tổng tiền phiếu. Hạn trả là 30 ngày kể từ ngày nhập. Phiếu chi không sửa, không xóa; chi nhầm thì hủy phiếu rồi lập phiếu mới. Phiếu nhập đã trả tiền thì không được giảm xuống dưới số đã trả.

**c) Bán hàng.** **Mọi hóa đơn đều lập từ một giỏ hàng**: các dòng hàng của hóa đơn chính là các dòng `CT_GioHang` của giỏ đó, hệ thống không có bảng chi tiết hóa đơn riêng.
- Bán tại quầy: thu ngân chọn hàng; `sp_BanHang` tạo một giỏ trạng thái `DANGLAP` (khách lẻ thì giỏ không có khách), ghi các dòng giỏ kèm đơn giá, rồi lập hóa đơn. Cả ba bước nằm trong một transaction, nên giỏ `DANGLAP` không bao giờ còn lại sau khi COMMIT hoặc ROLLBACK.
- Bán online: hóa đơn lập từ giỏ `DANGMUA` của khách (mục c').
- QT6: Không bán vượt tồn kho, kể cả khi hai thu ngân cùng bán một sản phẩm một lúc (xem mục 5).
- QT7: Đơn giá được chốt vào dòng giỏ (`CT_GioHang.DonGia`) tại thời điểm lập hóa đơn, nên đổi giá sau đó không làm sai hóa đơn cũ. Giỏ đã thành hóa đơn thì không thêm, sửa hay xóa dòng được nữa.
- QT8: Thứ tự tính tiền: Tổng tiền hàng → trừ giảm giá khuyến mãi → trừ giảm giá theo hạng thành viên (% trên phần còn lại) → trừ điểm (1 điểm = 1.000đ) → **Thành tiền**.
- QT9: Chỉ Quản lý hoặc Admin được hủy hóa đơn. Khi hủy, hệ thống hoàn lại tồn kho, điểm, tổng chi tiêu và lượt dùng khuyến mãi. Hóa đơn đã có phiếu đổi trả thì không hủy được.

**c') Bán online: giỏ hàng → thanh toán.**
- QT-GH1: Mỗi khách có tối đa **một** giỏ đang mua (`TrangThai = 'DANGMUA'`). Giỏ có các dòng `CT_GioHang` (sản phẩm, số lượng); đơn giá còn trống cho tới lúc thanh toán.
- QT-GH2: **Bỏ vào giỏ không trừ tồn kho và không giữ hàng.** Lúc thêm vào giỏ, hệ thống chỉ kiểm tra xem số lượng có vượt tồn hiện tại hay không. Vì vậy hai khách có thể cùng bỏ món cuối cùng vào giỏ.
- QT-GH3: **Tồn kho chỉ bị trừ khi thanh toán**, trong một transaction duy nhất. Bước 1: khóa giỏ. Bước 2: khóa các dòng `SanPham` bằng `UPDLOCK` rồi kiểm tra tồn. Bước 3: chốt đơn giá vào các dòng giỏ. Bước 4: tạo `HoaDon` (kênh ONLINE, `MaGH` của giỏ, phương thức thanh toán và mã giao dịch); trigger TR1 trừ tồn và chuyển giỏ sang `DADATHANG` ngay trong câu INSERT này.
- QT-GH4: Nếu có món không đủ hàng, **toàn bộ** giao dịch thanh toán bị ROLLBACK. Khi đó không có hóa đơn và giỏ vẫn còn nguyên để khách sửa số lượng. Khi hai khách cùng thanh toán món cuối cùng, chỉ một người thành công (xem mục 5.4).
- QT-GH5: Giỏ không cập nhật quá 7 ngày được chuyển sang `DABO`. Việc chuyển diễn ra khi khách thêm vào giỏ hoặc bấm thanh toán lại, không cần tác vụ quét định kỳ. Giỏ đã chuyển `DABO` thì không thanh toán được nữa (lỗi 50090).
- QT-GH6 (file 13): Mỗi đơn online có một phiếu giao hàng ghi người nhận, SĐT, địa chỉ nhận (có thể khác chủ tài khoản), phí ship, đơn vị vận chuyển và mã vận đơn. Trạng thái giao chỉ đi tới: Chờ xác nhận → Đã xác nhận → Đang giao → Đã giao; đang giao có thể Giao thất bại, rồi giao lại hoặc hủy. Hủy giao thì hóa đơn bị hủy theo (hoàn tồn, điểm, chi tiêu, lượt khuyến mãi). Mỗi lần đổi trạng thái được ghi vào lịch sử giao hàng.

**Thanh toán lưu ở đâu?** Thông tin thanh toán nằm ngay trên bảng **`HoaDon`** qua hai cột `PhuongThuc` (`TIENMAT` | `THE` | `CHUYENKHOAN` | `VIDIENTU`, mặc định `TIENMAT`) và `MaGiaoDich` (mã của ngân hàng hoặc ví, duy nhất qua filtered unique index `UQ_HoaDon_MaGiaoDich`). Số tiền thu bằng `ThanhTien`, thời điểm thu là `NgayLap`. Thẻ, chuyển khoản và ví điện tử bắt buộc có mã giao dịch; tiền mặt thì không có (`CK_HoaDon_MaGiaoDich`, lỗi 50018). Khi hóa đơn chuyển sang `DAHUY`, khoản thanh toán của hóa đơn đó coi như đã hoàn.

Mỗi hóa đơn chỉ trả bằng một phương thức (`sp_BanHang` nhận một `@PhuongThuc`); nếu sau này cần chia nhiều phương thức cho một hóa đơn (ví dụ một phần tiền mặt, một phần thẻ) thì tách lại bảng thanh toán riêng.

**d) Khách hàng thành viên.**
- QT10: Thành viên được định danh bằng số điện thoại (duy nhất). Cứ 10.000đ thành tiền khách được 1 điểm.
- QT11: Hạng thành viên (10 hạng, từ Thường đến VIP) tự xét lại theo **tổng chi tiêu tích lũy**. Mỗi hạng có tỷ lệ giảm giá riêng.
- QT12: Khách lẻ (giỏ có `MaKH = NULL`, chỉ có ở hóa đơn tại quầy) không tích điểm, không dùng điểm và không được giảm giá thành viên.

**e) Khuyến mãi.** Có hai loại: giảm theo % (có trần `GiamToiDa`) và giảm một số tiền cố định.
- QT13: Mã chỉ áp dụng khi đang bật, đang trong thời hạn, đơn đạt `DonToiThieu` và mã còn lượt dùng. Mỗi hóa đơn dùng tối đa một mã.

**f) Đổi trả.**
- QT14: Chỉ đổi trả trong vòng 30 ngày kể từ ngày mua, và chỉ với hàng có trong giỏ của hóa đơn gốc. Tổng số lượng đổi trả không vượt số lượng đã mua. Phiếu đổi trả gắn với giỏ của hóa đơn (`PhieuDoiTra.MaGH`). Vì mọi hóa đơn đều có giỏ, cả đơn tại quầy lẫn đơn online đều đổi trả được.
- QT15: *Đổi* là đổi sang sản phẩm **cùng tên, cùng thương hiệu** nhưng khác màu hoặc khác size, không hoàn tiền. Hàng khách trả được nhập lại kho, hàng đổi sang được xuất kho.
- QT16: *Trả* là hoàn tiền theo giá khách đã thực trả (đơn giá × ThanhTien/TongTienHang). Tổng chi tiêu và điểm của khách bị trừ tương ứng.

**g) Nhân viên.** Mỗi nhân viên có một vai trò. Nhân viên nghỉ việc không bị xóa cứng mà chuyển sang `TrangThai = 0`, để giữ lịch sử hóa đơn.

**g') Thu chi và quỹ (file 16).**
- QT17: Tiền của shop nằm trong các **quỹ**: quỹ tiền mặt và tài khoản ngân hàng, mỗi quỹ có số dư đầu kỳ. Mỗi loại quỹ có đúng một quỹ chính. Tiền khách trả bằng tiền mặt vào quỹ tiền mặt chính; thẻ, chuyển khoản và ví điện tử vào tài khoản ngân hàng chính. Tiền trả nhà cung cấp ra khỏi quỹ chính theo phương thức của phiếu chi; tiền hoàn cho khách trả hàng ra khỏi quỹ tiền mặt chính.
- QT18: Các khoản thu chi khác (thuê mặt bằng, lương, điện nước, quảng cáo, thanh lý, chuyển tiền giữa các quỹ…) được ghi bằng phiếu thu chi theo danh mục. Phiếu không sửa, không xóa; lập nhầm thì hủy rồi lập phiếu mới. Không được lập hoặc hủy phiếu làm quỹ âm.

**h) Báo cáo.** Có các báo cáo: doanh thu theo ngày và theo tháng (đã trừ tiền hoàn), top sản phẩm bán chạy, doanh thu theo thu ngân, tồn kho và cảnh báo, danh sách khách thành viên theo hạng.

---

## 2. ERD và lược đồ quan hệ

### 2.1. ERD

Sơ đồ quan hệ (RD) toàn hệ thống: [hinh/rd_qlshopthoitrang.png](hinh/rd_qlshopthoitrang.png). Bản vẽ gốc là `hinh/rd_qlshopthoitrang.drawio`.

![Sơ đồ quan hệ toàn hệ thống](hinh/rd_qlshopthoitrang.png)

**Thay đổi so với bản trước** (theo góp ý của giảng viên):
1. **Bỏ bảng `BienThe`.** Mỗi sản phẩm (một màu × một size) có một mã riêng, nên `SanPham` mang luôn SKU, màu, size, giá bán và tồn kho. MaSP mới chính là MaBT cũ (1 đến 42).
2. **Bỏ bảng `CT_HoaDon`.** Mọi hóa đơn đều lập từ một giỏ hàng (bán tại quầy cũng tạo giỏ). Dòng hàng của hóa đơn là `CT_GioHang` của giỏ đó, nên `CT_GioHang` có thêm `DonGia` (chốt lúc lập hóa đơn) và `ThanhTien`.
3. **`HoaDon` không còn `MaKH`.** Hóa đơn trỏ tới giỏ qua `MaGH` (NOT NULL, UNIQUE); khách của hóa đơn là `GioHang.MaKH` (NULL là khách lẻ). `GioHang` bỏ cột `MaHD`.

**Các quan hệ chính** (bản số ghi theo (min,max) của bên được nhắc trước):
- SanPham (1,1) thuộc DanhMuc, ThuongHieu, MauSac, KichCo; mỗi bên kia có (0,N) sản phẩm. DanhMuc tự tham chiếu thành cây cha – con.
- GioHang (0,1) sinh ra HoaDon; HoaDon (1,1) lập từ GioHang. Giỏ có (0,1) khách; khách có (0,N) giỏ.
- GioHang N–N SanPham qua quan hệ "Chứa" (SoLuong, DonGia, ThanhTien), tức bảng `CT_GioHang`.
- PhieuDoiTra (1,1) thuộc một giỏ. "Trả / đổi" là quan hệ **3 ngôi** giữa phiếu đổi trả, sản phẩm khách trả và sản phẩm đổi sang.
- PhieuNhap, PhieuKiemKe, Sale đều N–N với SanPham (CT_PhieuNhap, CT_KiemKe, CT_Sale). Mỗi lần đổi giá sản phẩm sinh một dòng LichSuGia.
- GiaoHang, TaiKhoanWeb, TaiKhoanNhanVien là thực thể yếu, 1–(0,1) với HoaDon, KhachHang, NhanVien.
- "Luật mua cùng" là quan hệ 3 ngôi giữa một lần huấn luyện và hai vai của SanPham (vế trái A, vế phải B), mục 9.

**Quy tắc chuyển ERD sang lược đồ quan hệ (mục 2.2):**

| Trường hợp trong ERD | Cách chuyển | Ví dụ |
|---|---|---|
| Thực thể | Một bảng; khóa thành khóa chính | SanPham, HoaDon |
| Quan hệ 1–N: bên (1,1) hoặc (0,1) | Khóa ngoại đặt ở bảng phía (x,1). Nếu là (0,1) thì khóa ngoại cho phép NULL | `SanPham.MaDM`; `GioHang.MaKH` NULL = khách lẻ |
| Quan hệ (0,1)–(1,1) | Khóa ngoại NOT NULL + UNIQUE ở bảng phía (1,1) | `HoaDon.MaGH`: mỗi hóa đơn đúng một giỏ, mỗi giỏ tối đa một hóa đơn |
| Quan hệ N–N: hai bên đều max = N | Bảng riêng, khóa chính ghép từ hai khóa ngoại, thuộc tính của quan hệ thành cột | Chứa → CT_GioHang (cũng là dòng hàng của hóa đơn); Nhập → CT_PhieuNhap; Kiểm đếm → CT_KiemKe; Giảm giá → CT_Sale |
| Quan hệ 3 ngôi | Bảng riêng nhận khóa của các thực thể tham gia | Trả / đổi → CT_DoiTra (MaSPDoi là khóa ngoại thứ hai tới SanPham); Luật mua cùng → AI_LuatMuaCung(MaLan, MaSPA, MaSPB) |
| Thực thể yếu, quan hệ xác định 1–(0,1) | Khóa chính đồng thời là khóa ngoại tới thực thể chủ | GiaoHang(MaHD), TaiKhoanWeb(MaKH), TaiKhoanNhanVien(MaNV) |
| Quan hệ (0,1)–(0,1) | Khóa ngoại cho phép NULL + filtered unique index | Coupon.MaHD |
| Quan hệ đệ quy | Khóa ngoại tự tham chiếu | DanhMuc.MaDMCha |

### 2.2. Lược đồ quan hệ

Ký hiệu: **in đậm** là khóa chính, *in nghiêng* là khóa ngoại (→ bảng được tham chiếu).

19 bảng ở file 01:
- VaiTro(**MaVaiTro**, TenVaiTro, MoTa)
- NhanVien(**MaNV**, HoTen, NgaySinh, GioiTinh, SoDienThoai, Email, TenDangNhap, NgayVaoLam, LuongCoBan, *MaVaiTro*→VaiTro, TrangThai)
- HangThanhVien(**MaHang**, TenHang, ChiTieuToiThieu, TyLeGiam)
- KhachHang(**MaKH**, HoTen, SoDienThoai, Email, NgaySinh, GioiTinh, DiaChi, DiemTichLuy, TongChiTieu, *MaHang*→HangThanhVien, NgayDangKy)
- DanhMuc(**MaDM**, TenDM, *MaDMCha*→DanhMuc)
- ThuongHieu(**MaTH**, TenTH, QuocGia)
- MauSac(**MaMau**, TenMau, MaHex)
- KichCo(**MaKichCo**, TenKichCo, ThuTu)
- SanPham(**MaSP**, SKU, TenSP, *MaDM*→DanhMuc, *MaTH*→ThuongHieu, *MaMau*→MauSac, *MaKichCo*→KichCo, ChatLieu, DoiTuong, MoTa, GiaBan, SoLuongTon, TonToiThieu, TrangThai, NgayTao, PhienBan)
- LichSuGia(**MaLS**, *MaSP*→SanPham, GiaCu, GiaMoi, NgayThayDoi, NguoiThayDoi)
- NhaCungCap(**MaNCC**, TenNCC, SoDienThoai, Email, DiaChi, MaSoThue)
- PhieuNhap(**MaPN**, *MaNCC*→NhaCungCap, *MaNV*→NhanVien, NgayNhap, TongTien, GhiChu)
- CT_PhieuNhap(***MaPN***→PhieuNhap, ***MaSP***→SanPham, SoLuong, DonGiaNhap)
- KhuyenMai(**MaKM**, MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa, NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai)
- GioHang(**MaGH**, *MaKH*→KhachHang, NgayTao, NgayCapNhat, TrangThai)
- CT_GioHang(***MaGH***→GioHang, ***MaSP***→SanPham, SoLuong, DonGia, ThanhTien, NgayThem)
- HoaDon(**MaHD**, NgayLap, *MaGH*→GioHang, *MaNV*→NhanVien, KenhBan, *MaKM*→KhuyenMai, TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc, ThanhTien, TrangThai, PhuongThuc, MaGiaoDich)
- PhieuDoiTra(**MaPDT**, *MaGH*→GioHang, *MaNV*→NhanVien, NgayDoiTra, LoaiPhieu, LyDo, TongTienHoan)
- CT_DoiTra(***MaPDT***→PhieuDoiTra, ***MaSP***→SanPham, SoLuong, DonGiaHoan, *MaSPDoi*→SanPham)

Bảng bổ sung ở file 12:
- Sale(**MaSale**, TenSale, NgayBatDau, NgayKetThuc, TrangThai)
- CT_Sale(***MaSale***→Sale, ***MaSP***→SanPham, GiaSale)
- Coupon(**MaCoupon**, MaCode, *MaKM*→KhuyenMai, *MaKH*→KhachHang, NgayPhat, *MaHD*→HoaDon, NgaySuDung)
- HinhAnh(**MaHA**, *MaSP*→SanPham, DuongDan, ThuTu, LaAnhChinh)

Bảng bổ sung ở file 13:
- DonViVanChuyen(**MaDVVC**, TenDVVC, SoDienThoai, TrangThai)
- GiaoHang(***MaHD***→HoaDon, TenNguoiNhan, SoDienThoaiNhan, DiaChiNhan, PhiShip, *MaDVVC*→DonViVanChuyen, MaVanDon, TrangThai, GhiChu)
- LichSuGiaoHang(**MaLSGH**, *MaHD*→GiaoHang, TrangThaiCu, TrangThaiMoi, ThoiGian, NguoiCapNhat, GhiChu)

Bảng bổ sung ở file 14:
- PhieuKiemKe(**MaPKK**, *MaNV*→NhanVien, NgayKiemKe, TrangThai, NgayChot, GhiChu)
- CT_KiemKe(***MaPKK***→PhieuKiemKe, ***MaSP***→SanPham, SoLuongHeThong, SoLuongThucTe, ChenhLech, LyDo)

Bảng bổ sung ở file 15:
- ThanhToanNCC(**MaTTNCC**, *MaPN*→PhieuNhap, *MaNV*→NhanVien, NgayChi, SoTien, PhuongThuc, MaGiaoDich, TrangThai, GhiChu)

Bảng bổ sung ở file 16:
- QuyTien(**MaQuy**, TenQuy, LoaiQuy, SoTaiKhoan, SoDuDauKy, NgayMo, LaQuyChinh, TrangThai)
- DanhMucThuChi(**MaDMTC**, TenDMTC, Loai)
- PhieuThuChi(**MaPTC**, *MaQuy*→QuyTien, *MaDMTC*→DanhMucThuChi, *MaNV*→NhanVien, NgayLap, SoTien, NoiDung, TrangThai)

Bảng bổ sung ở file 17, 19 (tài khoản đăng nhập) và file 22 (AI):
- TaiKhoanWeb(***MaKH***→KhachHang, MatKhauHash, NgayTao)
- TaiKhoanNhanVien(***MaNV***→NhanVien, MatKhauHash, NgayDoiMK)
- AI_LanHuanLuyen(**MaLan**, NgayHuanLuyen, TuNgay, DenNgay, SoHoaDon, SoHDToiThieu)
- AI_LuatMuaCung(***MaLan***→AI_LanHuanLuyen, ***MaSPA***→SanPham, ***MaSPB***→SanPham, SoHDCung, DoTinCay, DoNang)

Tổng cộng 36 bảng (file 23 kiểm tra con số này).

### 2.3. Giải thích khóa chính và khóa ngoại

- **Khóa chính thay thế (surrogate key)** `INT IDENTITY` được dùng cho các bảng thực thể. Lý do: khóa ngắn, không đổi theo thời gian và JOIN nhanh. Các **khóa tự nhiên** vẫn được giữ bằng `UNIQUE`, gồm SKU, bộ (TenSP, MaTH, MaMau, MaKichCo), MaCode, số điện thoại khách, tên đăng nhập và mã số thuế. Nhờ vậy dữ liệu không bị trùng dù đã có khóa thay thế.
- **Khóa chính ghép** được dùng cho bảng chi tiết, ví dụ `CT_GioHang(MaGH, MaSP)`. Khóa này đảm bảo một sản phẩm chỉ xuất hiện một dòng trong một giỏ, tức trong một hóa đơn.
- **Khóa ngoại** đảm bảo toàn vẹn tham chiếu:
  - `HoaDon.MaGH` là NOT NULL và UNIQUE: mỗi hóa đơn lập từ đúng một giỏ, mỗi giỏ sinh ra tối đa một hóa đơn. Khách của hóa đơn lấy qua `GioHang.MaKH`, nên thông tin khách không bị lưu hai nơi.
  - `GioHang.MaKH` cho phép NULL để biểu diễn khách lẻ mua tại quầy. CHECK `CK_GioHang_KhachLe` chỉ cho giỏ không có khách ở trạng thái `DANGLAP` hoặc `DADATHANG`, tức giỏ tại quầy. Filtered unique index `GioHang(MaKH) WHERE TrangThai = 'DANGMUA'` bảo đảm mỗi khách chỉ có một giỏ đang mua.
  - `HoaDon.MaNV` cho phép NULL với đơn online; CHECK `CK_HoaDon_TaiQuayCoThuNgan` buộc đơn tại quầy phải có thu ngân. Hai điều kiện "đơn online phải có khách" và "khách lẻ không có điểm, không giảm giá thành viên" cần dữ liệu của bảng `GioHang`, nên CHECK không kiểm được; trigger TR1 kiểm tra (lỗi 50113).
  - `DanhMuc.MaDMCha` là khóa ngoại tự tham chiếu, dùng để tạo cây danh mục.
  - `PhieuDoiTra.MaGH` nối phiếu đổi trả với giỏ của hóa đơn gốc. `CT_DoiTra` có **hai** khóa ngoại tới `SanPham`: hàng khách trả (`MaSP`) và hàng đổi sang (`MaSPDoi`).
  - Chỉ `CT_PhieuNhap` và `CT_Sale` (file 12) dùng `ON DELETE CASCADE`, vì chi tiết không tồn tại được khi không có phiếu hoặc đợt sale. Hóa đơn, giỏ đã thành hóa đơn và đổi trả là chứng từ nên không cascade; hủy hóa đơn bằng cách đổi trạng thái, và TR7 chặn DELETE hóa đơn. `HinhAnh` không cascade theo `SanPham` vì sản phẩm chỉ xóa mềm.
  - `GiaoHang.MaHD` vừa là khóa chính vừa là khóa ngoại tới `HoaDon`, nên mỗi hóa đơn có tối đa một phiếu giao (quan hệ 1–0..1). Chỉ đơn ONLINE mới có phiếu giao; điều kiện này nằm ở bảng `HoaDon` nên CHECK không kiểm được, trigger TR13 kiểm tra. `MaDVVC` và `MaVanDon` cho phép NULL khi đơn chưa bàn giao; CHECK `CK_GiaoHang_CoVanDon` buộc có cả hai khi đơn đang giao, đã giao hoặc giao thất bại. Filtered unique index `(MaDVVC, MaVanDon) WHERE MaVanDon IS NOT NULL` chặn trùng mã vận đơn trong cùng một đơn vị.
  - `CT_KiemKe(MaPKK, MaSP)` là khóa ghép: một sản phẩm chỉ có một dòng trong một phiếu kiểm kê. Phiếu kiểm kê là chứng từ nên không cascade, và phiếu đã chốt không xóa dòng được (trigger TR15).
  - `ThanhToanNCC.MaPN` nối phiếu chi với phiếu nhập (1–n): một phiếu nhập trả được nhiều lần. Không cascade vì phiếu chi là chứng từ. `MaGiaoDich` (số ủy nhiệm chi) cho phép NULL với tiền mặt và có filtered unique index, giống `HoaDon.MaGiaoDich` bên bán hàng.
  - `QuyTien`: filtered unique index `(LoaiQuy) WHERE LaQuyChinh = 1` bảo đảm mỗi loại quỹ có tối đa một quỹ chính, nên mỗi khoản tiền bán hàng được gán vào đúng một quỹ. CHECK `CK_QuyTien_SoTaiKhoan` buộc quỹ ngân hàng có số tài khoản, quỹ tiền mặt thì không; `CK_QuyTien_QuyChinhDangDung` không cho quỹ chính ở trạng thái ngừng dùng.
  - `Coupon.MaHD` cho phép NULL (coupon chưa dùng) và có filtered unique index, nên một hóa đơn dùng tối đa một coupon, và vì chỉ có một cột MaHD nên mỗi coupon chỉ dùng một lần. CHECK `CK_Coupon_DaDung` buộc `MaHD` và `NgaySuDung` cùng NULL hoặc cùng có giá trị.
  - `HinhAnh.MaSP`: mỗi sản phẩm đã là một màu nên ảnh không cần cột màu. Các size cùng màu dùng chung một file ảnh (cùng `DuongDan`), nên `UQ_HinhAnh_MaSP_DuongDan` chỉ chặn trùng đường dẫn trong cùng một sản phẩm. Filtered unique index `HinhAnh(MaSP) WHERE LaAnhChinh = 1` cho mỗi sản phẩm tối đa một ảnh chính.

### 2.4. Chuẩn hóa và xác định dạng chuẩn

**Kết luận: mọi bảng đạt dạng chuẩn Boyce–Codd (BCNF), trừ bảng `SanPham`: bảng này chỉ đạt 2NF, không đạt 3NF.** Phần phân tích riêng cho `SanPham` ở cuối mục này. Ngoài ra có một số thuộc tính phi chuẩn có chủ đích (giá trị tổng hoặc giá trị tính được), liệt kê ở bảng cuối mục, đều có cơ chế giữ đúng.

**Nhắc lại định nghĩa** (với R là một quan hệ, F là tập phụ thuộc hàm của R):
- **1NF:** mọi thuộc tính đều nguyên tố (không có nhóm lặp, không có thuộc tính đa trị).
- **2NF:** đạt 1NF và mọi thuộc tính không khóa phụ thuộc **đầy đủ** vào mọi khóa (không phụ thuộc vào một phần của khóa ghép).
- **3NF:** đạt 2NF và không có thuộc tính không khóa phụ thuộc **bắc cầu** vào khóa. Tương đương: với mọi X → A trong F (A ∉ X), hoặc X là siêu khóa, hoặc A là thuộc tính khóa.
- **BCNF:** với mọi X → A trong F (A ∉ X), X là siêu khóa.

**Xác định dạng chuẩn theo nhóm bảng:**

| Nhóm bảng | Khóa (chính và ứng viên) | Phụ thuộc hàm | Dạng chuẩn |
|---|---|---|---|
| Danh mục khóa đơn: VaiTro, HangThanhVien, ThuongHieu, MauSac, KichCo, DanhMuc, NhaCungCap, DonViVanChuyen, DanhMucThuChi, QuyTien, Sale, KhuyenMai, AI_LanHuanLuyen | Mã (IDENTITY); khóa tự nhiên UNIQUE cũng là khóa ứng viên: TenDM, TenMau, MaSoThue, MaCode, TenQuy, … | Mã → các thuộc tính; TenX → Mã | **BCNF**: vế trái mọi PTH là khóa ứng viên |
| **SanPham** | MaSP; SKU; (TenSP, MaTH, MaMau, MaKichCo) | MaSP → mọi thuộc tính; **TenSP → MaDM, MaTH, ChatLieu, DoiTuong, MoTa** | **2NF**, không đạt 3NF (phân tích ở dưới) |
| Thực thể khóa đơn có khóa ngoại: NhanVien, KhachHang, LichSuGia, PhieuNhap, GioHang, HoaDon, PhieuDoiTra, Coupon, HinhAnh, LichSuGiaoHang, PhieuKiemKe, ThanhToanNCC, PhieuThuChi | Mã; thêm khóa ứng viên: SoDienThoai (KhachHang), TenDangNhap (NhanVien), MaGH (HoaDon), MaCode (Coupon), (MaSP, DuongDan) (HinhAnh) | Mã → thuộc tính của chính thực thể + khóa ngoại. Thuộc tính mô tả của bảng được tham chiếu (TenSP, TyLeGiam, TenVaiTro, MaKH của giỏ, …) **không** chép sang | Khóa đơn nên không có phụ thuộc bộ phận (2NF). Không có phụ thuộc bắc cầu (3NF). Vế trái đều là khóa ứng viên: **BCNF** |
| Thực thể yếu 1–1: GiaoHang, TaiKhoanWeb, TaiKhoanNhanVien | MaHD / MaKH / MaNV (vừa là khóa chính vừa là khóa ngoại) | Khóa → các thuộc tính | **BCNF** |
| Quan hệ N–N và 3 ngôi: CT_GioHang, CT_PhieuNhap, CT_DoiTra, CT_Sale, CT_KiemKe | Khóa ghép (Mã phiếu hoặc mã giỏ, MaSP) | (Mã phiếu, MaSP) → SoLuong, DonGia, …; không thuộc tính nào chỉ phụ thuộc một phần khóa | **BCNF** |
| AI_LuatMuaCung | (MaLan, MaSPA, MaSPB) | Khóa → SoHDCung, DoTinCay, DoNang | **BCNF** nếu chỉ lưu SoHDCung; DoTinCay, DoNang là kết quả mô hình được lưu lại (xem bảng phi chuẩn) |

Phần dưới phân tích chi tiết từng dạng chuẩn.

**1NF.** Mọi thuộc tính đều nguyên tố. Một thiết kế dễ mắc lỗi là lưu "size: S,M,L" hoặc "màu: đỏ, đen" thành chuỗi trong một dòng sản phẩm. Thiết kế này tách mỗi tổ hợp màu × size thành một dòng `SanPham`, và tách nhiều mặt hàng trong một hóa đơn thành các dòng `CT_GioHang` của giỏ.

Thông tin thanh toán (`PhuongThuc`, `MaGiaoDich`) nằm ngay trên `HoaDon` dưới dạng thuộc tính đơn trị vì mỗi hóa đơn chỉ thanh toán bằng một phương thức, nên `HoaDon` vẫn đạt 1NF (nếu sau này cần chia nhiều phương thức cho một hóa đơn thì phải tách thành bảng thanh toán riêng để không tạo nhóm lặp).

**2NF.** Chỉ các bảng có khóa ghép mới có thể vi phạm 2NF:
- `CT_GioHang(MaGH, MaSP)`: SoLuong và DonGia phụ thuộc vào **cả** hai thành phần khóa. Nếu đặt TenSP hay GiaBan hiện hành vào đây thì chúng chỉ phụ thuộc MaSP, tức là phụ thuộc bộ phận. Vì vậy TenSP và GiaBan chỉ nằm ở `SanPham`. `DonGia` khác `GiaBan`: đó là giá tại lúc lập hóa đơn của riêng giỏ này.
- `CT_PhieuNhap` và `CT_DoiTra` được phân tích tương tự. Riêng `MaSPDoi` phụ thuộc vào cả (MaPDT, MaSP), vì nó là hàng đổi sang cho đúng dòng trả đó.
- `SanPham` có khóa chính đơn (MaSP) nên đạt 2NF dù không đạt 3NF.

**3NF.** Không có phụ thuộc bắc cầu từ khóa qua một thuộc tính không khóa, trừ `SanPham`:
- `HoaDon` không lưu `MaKH`. Nếu lưu thì có MaHD → MaGH → MaKH, tức phụ thuộc bắc cầu qua giỏ, và hai cột có thể lệch nhau (hóa đơn ghi khách A mà giỏ của khách B). Bản trước có cả `HoaDon.MaKH` lẫn `GioHang.MaHD`; bản này chỉ giữ một khóa ngoại `HoaDon.MaGH`.
- `SanPham → MaTH → QuocGia`: QuocGia nằm ở `ThuongHieu`. `SanPham → MaMau → (TenMau, MaHex)`: nằm ở `MauSac`.
- `KhachHang → MaHang → TyLeGiam`: TyLeGiam nằm ở `HangThanhVien`.
- `NhanVien → MaVaiTro → TenVaiTro`: đã tách thành bảng riêng.
- `Coupon → MaKM → (LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa, NgayKetThuc)` (file 12): luật giảm và hạn dùng nằm ở `KhuyenMai`, Coupon không chép lại. Hạn dùng của đợt sale cũng chỉ nằm ở `Sale`, không chép xuống từng dòng `CT_Sale`.
- `GiaoHang` (file 13) không chép tên, SĐT, địa chỉ từ `KhachHang`: đây là người nhận của **riêng đơn đó**, có thể khác chủ tài khoản và không đổi khi khách sửa hồ sơ, nên không phải dư thừa. `GiaoHang.TrangThai` là trạng thái mới nhất của `LichSuGiaoHang`; giữ lại để tra cứu nhanh, và trigger TR13 ghi lịch sử ngay trong cùng câu lệnh đổi trạng thái nên hai nơi luôn khớp.
- `CT_KiemKe.SoLuongHeThong` (file 14) trông như chép từ `SanPham.SoLuongTon`, nhưng đó là tồn **tại lúc đếm**, còn tồn hiện tại thay đổi liên tục, nên không phải dư thừa (giống `CT_GioHang.DonGia`).
- **Công nợ nhà cung cấp (file 15) không lưu thành cột.** Nếu `PhieuNhap` có cột `ConNo` thì `MaPN → (TongTien, các phiếu chi) → ConNo` là phụ thuộc suy ra được, phải dùng trigger giữ cho khớp mỗi lần chi, hủy phiếu chi hoặc sửa phiếu nhập. Thay vào đó, function F5 `fn_CongNoPhieuNhap(@Ngay)` tính còn nợ = `TongTien` − tổng phiếu chi hợp lệ, nên luôn đúng và xem được công nợ tại một ngày bất kỳ trong quá khứ.
- **Thu chi và quỹ (file 16):**
  - `PhieuThuChi` không có cột "thu hay chi": điều này phụ thuộc vào danh mục (`MaDMTC → Loai`). Nếu lưu thêm trong phiếu thì thành phụ thuộc bắc cầu, và có thể lệch (danh mục "Lương" mà phiếu lại ghi THU).
  - Số dư quỹ không lưu thành cột, mà F6 `fn_SoDuQuy(@Ngay)` tính bằng số dư đầu kỳ + thu − chi.
  - Tiền bán hàng, tiền hoàn và tiền trả nhà cung cấp **không** được chép thành phiếu thu chi. Chúng đã nằm ở `HoaDon`, `PhieuDoiTra` và `ThanhToanNCC`; chép lại sẽ thành dữ liệu lặp và dễ lệch khi hủy hóa đơn hay hủy phiếu chi. View `vw_SoQuy` gộp các nguồn này khi cần xem.

- **Tài khoản đăng nhập (file 17, 19)** tách thành bảng riêng quan hệ 1–(0,1) chứ không thêm cột MatKhauHash vào KhachHang, NhanVien. Khách mua tại quầy không có tài khoản web, nên nếu đặt cột trong KhachHang thì sẽ có nhiều giá trị NULL. Bảng riêng cũng cho phép cấp quyền chặt hơn: `r_WebApp` chỉ đọc chuỗi băm của **một** khách qua `sp_Web_LayMatKhau`. Về chuẩn hóa thì cả hai cách đều BCNF, vì MaKH → MatKhauHash.
- **AI (file 22)** tách thông tin của **lần huấn luyện** (khung dữ liệu, tổng số hóa đơn, ngưỡng) ra bảng `AI_LanHuanLuyen`. Nếu chép các cột này xuống từng dòng luật thì có phụ thuộc MaLan → (TuNgay, DenNgay, SoHoaDon), tức phụ thuộc vào một phần khóa (MaLan, MaSPA, MaSPB), vi phạm 2NF. Support của luật không lưu, vì nó bằng SoHDCung / AI_LanHuanLuyen.SoHoaDon.

**Bảng `SanPham` không đạt 3NF.**
- Khóa: MaSP. Khóa ứng viên: SKU và (TenSP, MaTH, MaMau, MaKichCo).
- Phụ thuộc hàm: MaSP → (SKU, TenSP, MaDM, MaTH, MaMau, MaKichCo, ChatLieu, DoiTuong, MoTa, GiaBan, SoLuongTon, …). Ngoài ra **TenSP → MaDM, MaTH, ChatLieu, DoiTuong, MoTa**: mọi màu và size của một mẫu áo có cùng danh mục, thương hiệu, chất liệu, đối tượng và mô tả. (Nếu cho phép hai thương hiệu dùng chung một tên thì vế trái là (TenSP, MaTH); kết luận không đổi.)
- TenSP không phải siêu khóa: một tên có nhiều dòng, ví dụ "Áo thun cổ tròn Basic" có 2 màu × 3 size = 6 dòng. MaDM, ChatLieu, DoiTuong, MoTa không phải thuộc tính khóa. Vậy MaSP → TenSP → MaDM, … là **phụ thuộc bắc cầu**, và bảng vi phạm 3NF. Bảng vẫn đạt 2NF vì khóa chính là khóa đơn.
- Dị thường có thể xảy ra:
  - Cập nhật: sửa mô tả hay danh mục của một mẫu phải sửa mọi dòng cùng tên (dữ liệu mẫu có 13 mẫu trên 42 dòng). Sửa thiếu thì các size của cùng một mẫu mang thông tin khác nhau.
  - Thêm: không thêm được một mẫu áo mới khi chưa có ít nhất một màu × size.
  - Xóa: bỏ dòng cuối cùng của một mẫu thì mất luôn thông tin chung của mẫu đó (sản phẩm chỉ xóa mềm nên ít gặp).
- **Vì sao chấp nhận:** đây là yêu cầu "mỗi sản phẩm một mã" của giảng viên. Mỗi dòng bán, nhập, tồn, đổi trả, kiểm kê đều tham chiếu đúng một `MaSP`, không qua bảng trung gian.
- **Cách kiểm soát trong hệ thống:**
  - Trang quản trị chỉ cho nhập tên, thương hiệu, màu, size và SKU lúc thêm sản phẩm, không cho sửa sau đó.
  - Đổi giá theo phần trăm cho cả mẫu (`sp_CapNhatGiaBan @PhanTram`) cập nhật mọi dòng cùng TenSP + MaTH trong một câu lệnh.
  - Mẫu được xác định bằng (TenSP, MaTH). **Mã đại diện** của mẫu là MaSP nhỏ nhất của nhóm. Cách tính này dùng chung ở F4 `fn_TopSanPhamBanChay`, `vw_Web_SanPham.MaSPDaiDien` (website gom màu/size thành một thẻ), `vw_Web_BanChay` và file 22.
- **Cách sửa để đạt 3NF (và BCNF):** tách thêm một bảng mẫu sản phẩm, ví dụ `MauSanPham(MaMauSP, TenSP, MaDM, MaTH, ChatLieu, DoiTuong, MoTa)`. `SanPham` khi đó chỉ còn (MaSP, *MaMauSP*, MaMau, MaKichCo, SKU, GiaBan, SoLuongTon, TonToiThieu, TrangThai, PhienBan), với UNIQUE (MaMauSP, MaMau, MaKichCo). Mỗi sản phẩm vẫn có một mã riêng, nên yêu cầu của giảng viên vẫn được giữ.

Các phụ thuộc hàm chính: MaSP → (SKU, TenSP, MaMau, MaKichCo, GiaBan, SoLuongTon, …); SKU → MaSP; (TenSP, MaTH, MaMau, MaKichCo) → MaSP; TenSP → (MaDM, MaTH, ChatLieu, DoiTuong, MoTa); MaGH → (MaKH, TrangThai, …); MaHD → (NgayLap, MaGH, MaNV, MaKM, …); MaGH → MaHD (qua UNIQUE `HoaDon.MaGH`); (MaGH, MaSP) → (SoLuong, DonGia). Trừ TenSP → … ở bảng SanPham, mọi vế trái đều là siêu khóa của bảng chứa nó.

**Các điểm phi chuẩn có chủ đích (controlled denormalization) và cách kiểm soát:**

| Thuộc tính | Có thể suy ra từ | Lý do giữ lại | Cách giữ đúng |
|---|---|---|---|
| `SanPham.MaDM`, `ChatLieu`, `DoiTuong`, `MoTa` lặp theo mẫu | Tên sản phẩm (TenSP → …) | Yêu cầu "mỗi sản phẩm một mã" (phân tích ở trên) | Chỉ nhập lúc thêm; đổi giá cả mẫu bằng một câu lệnh |
| `CT_GioHang.DonGia` | `SanPham.GiaBan` | Đây **không** phải dư thừa: đơn giá là giá *tại thời điểm bán* (có tính sale), còn GiaBan thì thay đổi theo thời gian | `sp_BanHang` chốt giá khi lập hóa đơn; TR9 không cho sửa dòng của giỏ đã thành hóa đơn |
| `CT_Sale.GiaSale` (file 12) | Không suy ra được | Cũng **không** dư thừa: giá do người lập đợt sale quyết định, chỉ bị giới hạn bởi GiaBan | Trigger TR11 chặn giá sale ≥ giá bán |
| `HoaDon.TongTienHang`, `PhieuNhap.TongTien`, `PhieuDoiTra.TongTienHoan` | SUM của bảng chi tiết | Báo cáo nhanh, không phải JOIN và SUM mỗi lần | TR1 kiểm tra `TongTienHang` = SUM dòng giỏ (lỗi 50112); TR2, TR5 tự tính hai cột còn lại |
| `HoaDon.ThanhTien`, `CT_GioHang.ThanhTien` | Công thức trên cùng dòng | Tiện truy vấn và có thể đánh index | Cột tính toán `PERSISTED`, không thể ghi sai |
| `SanPham.SoLuongTon` | Nhập − bán + trả − đổi ra (+ chênh lệch các phiếu kiểm kê đã chốt, file 14) | Kiểm tra tồn khi bán phải tức thời và khóa được theo dòng (mục 5) | Trigger TR1, TR2, TR5, TR7, TR14. Truy vấn đối chiếu trong quá trình kiểm thử cho 0 dòng lệch |
| `CT_KiemKe.ChenhLech` (file 14) | SoLuongThucTe − SoLuongHeThong | Tra cứu nhanh hàng thiếu/thừa | Cột tính toán `PERSISTED` |
| `KhachHang.DiemTichLuy`, `TongChiTieu`, `MaHang` | Lịch sử hóa đơn | Thu ngân cần biết ngay tại quầy | Thủ tục sp_BanHang, sp_DoiTraHang và trigger TR4, TR7 |
| `AI_LuatMuaCung.DoTinCay`, `DoNang` (file 22) | SoHDCung và số hóa đơn có A, có B **tại lúc huấn luyện**. Có phụ thuộc (MaLan, MaSPA, SoHDCung) → DoTinCay mà vế trái không phải siêu khóa | Website đọc luật mỗi lần mở giỏ hàng, cần nhanh; số hóa đơn có A, có B lúc huấn luyện không tính lại được từ dữ liệu hiện tại | Luật chỉ được INSERT một lần trong cùng transaction với lần huấn luyện và không bao giờ UPDATE, nên không có dị thường cập nhật. Muốn đạt BCNF thì thêm bảng AI_SoHDSanPham(MaLan, MaSP, SoHD) và tính hai cột này bằng view |

### 2.5. Ràng buộc toàn vẹn

Có 31 RBTV, chia theo 7 loại: miền giá trị, liên bộ, liên thuộc tính trên một quan hệ, tồn tại (khóa ngoại), liên thuộc tính liên quan hệ, thuộc tính tổng hợp, và do chu trình. Với từng RBTV, `design/RBTV.md` ghi nội dung, ký hiệu hình thức, bối cảnh, bảng tầm ảnh hưởng (Thêm/Xóa/Sửa) và đối tượng cài đặt (CHECK, UNIQUE, FK, trigger, procedure). `24_RBTV.sql` kiểm chứng cả 31 RBTV: kết quả 31/31 Đạt, các truy vấn đối chiếu của loại thuộc tính tổng hợp đều ra 0 dòng lệch, và dữ liệu không đổi sau khi chạy.

---

## 3. Script CREATE TABLE và dữ liệu mẫu

Xem `01_TaoCSDL_Bang.sql` và `05_DuLieuMau.sql`. Tất cả ràng buộc đều được đặt tên (`PK_`, `FK_`, `CK_`, `UQ_`, `DF_`) để thông báo lỗi dễ đọc. Một số ràng buộc tiêu biểu:

| Loại | Ví dụ |
|---|---|
| CHECK một cột | `GiaBan > 0`, `SoLuongTon >= 0`, `GioiTinh IN (N'Nam', N'Nữ')`, `MaHex LIKE '#[0-9A-F]…'`, SĐT chỉ gồm chữ số và dài 10–11 ký tự |
| CHECK nhiều cột | `NgayKetThuc > NgayBatDau`; `LoaiGiam <> 'PHANTRAM' OR GiaTriGiam <= 100`; `SoLuotDaDung <= SoLuotToiDa`; thành tiền hóa đơn không âm; giỏ không có khách chỉ ở trạng thái `DANGLAP` hoặc `DADATHANG` (`CK_GioHang_KhachLe`); nhân viên đủ 18 tuổi lúc vào làm; `MaSPDoi <> MaSP` |
| UNIQUE | SKU; (TenSP, MaTH, MaMau, MaKichCo); `HoaDon.MaGH`; MaCode; SĐT khách. Email nhân viên dùng **filtered unique index** (`WHERE Email IS NOT NULL`) để cho phép nhiều giá trị NULL |
| DEFAULT | `NgayLap = SYSDATETIME()`, `TrangThai = 'HOANTHANH'`, `MaHang = 1` (Thường), `DiemTichLuy = 0`, `NguoiThayDoi = SUSER_SNAME()` |
| Kiểu đặc biệt | `ROWVERSION` cho khóa lạc quan; cột tính toán `PERSISTED` |

**Dữ liệu mẫu (đã chạy thật):**

| Bảng | Số dòng | Bảng | Số dòng |
|---|---|---|---|
| VaiTro | 10 | SanPham | 42 (13 mẫu) |
| NhanVien | 12 | LichSuGia | 11 |
| HangThanhVien | 10 | NhaCungCap | 10 |
| KhachHang | 12 | PhieuNhap / CT_PhieuNhap | 13 / 42 |
| DanhMuc | 14 | KhuyenMai | 10 |
| ThuongHieu | 10 | HoaDon | 23 (10 tại quầy, trong đó 3 của khách lẻ; 13 online) |
| MauSac | 12 | GioHang / CT_GioHang | 28 / 53 (23 DADATHANG, 3 DANGMUA, 2 DABO) |
| KichCo | 12 | PhieuDoiTra / CT_DoiTra | 10 / 10 |
| Sale / CT_Sale *(file 12)* | 3 / 11 | Coupon *(file 12)* | 6 |
| HinhAnh *(file 12)* | 42 (26 file ảnh) | DonViVanChuyen *(file 13)* | 3 |
| GiaoHang *(file 13)* | 5 | LichSuGiaoHang *(file 13)* | 21 |
| PhieuKiemKe *(file 14)* | 2 | CT_KiemKe *(file 14)* | 9 |
| ThanhToanNCC *(file 15)* | 14 (13 hợp lệ, 1 đã hủy) | QuyTien *(file 16)* | 3 |
| DanhMucThuChi *(file 16)* | 9 | PhieuThuChi *(file 16)* | 13 (12 hợp lệ, 1 đã hủy) |

Các bảng danh mục được INSERT trực tiếp. Phiếu nhập, hóa đơn, đổi trả, hủy hóa đơn và đổi giá được nạp **qua stored procedure**, nên tồn kho, điểm, hạng thành viên và lịch sử giá đều do trigger tự tính. Sau khi nạp, truy vấn đối chiếu *tồn kho = nhập − bán + trả − đổi ra* cho kết quả 0 dòng lệch. Một số chi tiết của cách nạp:
- **Bảng danh mục ghi kèm khóa** bằng `SET IDENTITY_INSERT … ON` (VaiTro, NhanVien, HangThanhVien, DanhMuc, ThuongHieu, MauSac, KichCo, SanPham, NhaCungCap, KhuyenMai). Nhờ vậy các mã mà báo cáo và các file kiểm thử dùng luôn cố định, ví dụ MaSP 19 = SP005-M08-L, MaSP 40 = SP012-M02-FREE. Khách hàng vẫn nạp qua `sp_ThemKhachHang`.
- **10 đơn tại quầy** được nạp bằng `sp_BanHang @DanhSach = …`: procedure tự tạo giỏ `DANGLAP`, ghi dòng giỏ kèm đơn giá rồi lập hóa đơn, đúng như khi thu ngân bán thật.
- **13 đơn online cũ**: file ghi giỏ `DANGMUA` và các dòng giỏ với ngày trong quá khứ, rồi gọi `sp_BanHang @MaGH = …, @KenhBan = 'ONLINE'`, vì `sp_ThanhToanGioHang` luôn lấy giờ hiện tại. `sp_BanHang @MaGH` chính là phần mà `sp_ThanhToanGioHang` gọi sau khi khóa giỏ. Hai giỏ bỏ (`DABO`) được ghi trực tiếp, và ba giỏ đang mua (KH1, KH3, KH10) tạo bằng `sp_ThemVaoGioHang` lúc chạy file.
- Các phiếu đổi trả mẫu đều thuộc đơn online (HĐ3, 5, 8, 9, 10, 13, 16, 17, 20, 21). Đổi trả đơn tại quầy được thử ở ca 6b của file 06.
- **`LichSuGia.NgayThayDoi` được sửa lại sau mỗi lần đổi giá:** TR3 ghi `SYSDATETIME()`, nên file 05 đặt lại cột này về đúng ngày đổi giá trong dòng thời gian mẫu (01/09, 15/10, 01/11, 20/11/2026).

Dữ liệu của 4 bảng file 12 cũng INSERT trực tiếp, trong một transaction, và lấy số liệu từ dữ liệu mẫu nên không phải ghi tay:
- **Sale:** Black Friday 2026 (27–30/11, đã hết), Sale cuối năm 2026 (01–31/12, đang chạy), Sale Tết 2027 (20/01–10/02/2027, chưa bắt đầu).
- **CT_Sale:** giá sale bằng `GiaBan` hiện tại nhân tỷ lệ, làm tròn nghìn đồng. Black Friday giảm 30% áo polo (MaSP 7, 8). Cuối năm giảm 20% áo thun (MaSP 1–6) và 15% áo polo. Tết giảm 10% đầm hoa nhí (MaSP 33). MaSP 7, 8 có trong hai đợt nhưng hai đợt không trùng ngày.
- **Coupon:** `NOEL26-KH0001`…`NOEL26-KH0005` theo luật NOEL2026 cho KH1–KH5, và `SHIP-KH0003` theo luật FREESHIP30 cho KH3. Cả 6 coupon đều chưa dùng, nên không ảnh hưởng hóa đơn nào.
- **HinhAnh:** mỗi sản phẩm có một ảnh chính. Đường dẫn lấy từ SKU bỏ phần size, ví dụ `SP001-M01-S` → `/images/sp001-m01.jpg`, nên các size cùng màu dùng chung một file: 42 dòng ảnh, 26 file khác nhau.

Dữ liệu file 13 cho 5 đơn online mẫu:
- **DonViVanChuyen:** Giao Hàng Nhanh, Giao Hàng Tiết Kiệm, Viettel Post.
- **GiaoHang:** người nhận lấy từ hồ sơ khách, riêng HĐ18 (KH4 mua tặng) giao cho người khác ở Đà Nẵng, phí ship 45.000đ; các đơn khác 30.000đ. Mỗi dòng được tạo ở trạng thái Chờ xác nhận rồi đi từng bước bằng `UPDATE`, để TR13 tự ghi lịch sử. Kết quả: HĐ6, 9, 18 đã giao; HĐ13 giao thất bại một lần ("Khách không nghe máy") rồi giao lại thành công; HĐ22 đang giao.
- **LichSuGiaoHang:** 21 dòng (4 dòng cho mỗi đơn HĐ6, 9, 18; 6 dòng cho HĐ13; 3 dòng cho HĐ22). Trigger ghi giờ chạy file, nên file 13 đặt lại `ThoiGian` cách nhau 12 giờ tính từ lúc lập hóa đơn, giống cách file 05 sửa `LichSuGia.NgayThayDoi`.

Dữ liệu file 14:
- **Phiếu 1** (thủ kho Nam, 31/10/2026): kiểm 6 sản phẩm áo thun (MaSP 1–6), tất cả khớp, đã chốt.
- **Phiếu 2** (thủ kho Chi, 30/11/2026): kiểm MaSP 33–35, đang kiểm. MaSP 33 thiếu 1 ("nghi thất lạc khi trưng bày"), MaSP 34 thừa 1 ("hàng khách thử để nhầm kệ"), MaSP 35 khớp.
- `SoLuongHeThong` lấy tồn lúc chạy file, đúng quy tắc của TR15. Phiếu có chênh lệch được cố ý để ở trạng thái đang kiểm: nếu chốt thì công thức đối chiếu *tồn = nhập − bán + trả − đổi ra* ở file 05, 06 và `07/9_DonDep` sẽ lệch, vì các file đó chưa cộng phần điều chỉnh kiểm kê.

Dữ liệu file 15 (kế toán Đỗ Thùy Dung, MaNV 10, lập mọi phiếu chi; số tiền lấy từ `PhieuNhap.TongTien` do TR2 tính, không ghi tay):
- **PN1–PN11** (nhập tháng 4–5/2026): trả đủ sau 14 ngày. PN9, PN10 trả tiền mặt, các phiếu còn lại chuyển khoản.
  - PN3: lần đầu chi nhầm số tiền, phiếu đó bị hủy rồi chi lại đúng.
  - PN6: trả 2 lần, 50% sau 7 ngày và phần còn lại sau 30 ngày.
- **PN12** (nhập 20/09): trả 50% ngày 20/10, phần còn lại chưa trả, nên quá hạn từ 20/10.
- **PN13** (nhập 05/10): chưa trả đồng nào, quá hạn từ 04/11.

Dữ liệu file 16 (kế toán MaNV 10 lập mọi phiếu):
- **QuyTien:** Quỹ tiền mặt tại quầy, 50 triệu (quỹ chính); Tài khoản Vietcombank, 500 triệu (quỹ chính); Két dự phòng, 10 triệu. Số dư đầu kỳ tính từ 01/04/2026, trước phiếu nhập đầu tiên (25/04).
- **DanhMucThuChi:** 6 danh mục chi (thuê mặt bằng, lương, điện nước internet, quảng cáo, chuyển quỹ đi, chi khác) và 3 danh mục thu (nhận chuyển quỹ, thanh lý tài sản, thu khác).
- **PhieuThuChi:**
  - Tiền thuê tháng 9–11 (15 triệu mỗi tháng) và lương tháng 9, 10 trả qua ngân hàng. Lương tháng bằng tổng `LuongCoBan` của nhân viên đang làm, không ghi tay.
  - Điện nước 3 tháng trả tiền mặt.
  - Thanh lý ma-nơ-canh (thu 1,5 triệu) và quảng cáo Black Friday (8 triệu).
  - Một cặp phiếu chuyển quỹ: nộp 20 triệu tiền mặt vào tài khoản (phiếu chi ở quỹ tiền mặt, phiếu thu ở tài khoản).
  - Một phiếu lập nhầm quỹ, đã hủy.

Bảng số dòng ở trên là sau file 05 (và file 12 đến 16 cho các bảng bổ sung). Các file 06, 07, 09, 10 đều ROLLBACK hoặc tự dọn phần dữ liệu chúng ghi, nên số dòng không đổi. Sau file 08 thì HoaDon có 200.023 dòng, GioHang 200.028, CT_GioHang 400.053 và KhachHang 2.012.

---

## 4. Stored procedure, trigger, function, view

### 4.1. Mẫu xử lý lỗi và transaction dùng chung

```sql
SET XACT_ABORT ON;              -- lỗi bất kỳ (kể cả lỗi trong trigger) đều hủy toàn bộ giao dịch
BEGIN TRY
    -- kiểm tra tham số -> THROW 500xx, N'thông báo tiếng Việt', 1;
    BEGIN TRANSACTION;
        -- khóa dữ liệu cần thiết (UPDLOCK) rồi kiểm tra điều kiện
        -- ghi dữ liệu (trigger tự cập nhật dữ liệu dẫn xuất)
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;                      -- ném lại lỗi gốc (số lỗi, dòng lỗi) cho ứng dụng
END CATCH
```

Mã lỗi tự định nghĩa: 500xx cho procedure, 501xx cho trigger. Danh sách hàng được truyền vào procedure qua **Table-Valued Parameter** (`KieuDanhSachHang`, `KieuDanhSachNhap`, `KieuDanhSachDoiTra`), nên một hóa đơn nhiều dòng chỉ cần **một** lần gọi và **một** transaction.

### 4.2. Stored procedure (9)

| Tên | Chức năng | Điểm kỹ thuật |
|---|---|---|
| `sp_BanHang` | Lập hóa đơn hoàn chỉnh. Tại quầy: truyền `@DanhSach`, procedure tạo giỏ `DANGLAP` (khách lẻ thì giỏ không có khách) và ghi các dòng giỏ. Online: truyền `@MaGH` của giỏ `DANGMUA`, khách lấy từ giỏ. Sau đó chốt `DonGia` từng dòng (có tính giá sale), áp khuyến mãi, giảm giá hạng, trừ và cộng điểm, cộng chi tiêu, rồi INSERT `HoaDon` có `MaGH`, `PhuongThuc`, `MaGiaoDich` | `UPDLOCK, ROWLOCK` trên SanPham và KhachHang, chống bán vượt tồn khi có tranh chấp; TVP; tham số OUTPUT `@MaHD`. Truyền cả `@DanhSach` lẫn `@MaGH`, hoặc không truyền cái nào, thì báo 50010 |
| `sp_NhapHang` | Lập phiếu nhập nhiều dòng | Kiểm tra NCC, nhân viên, giá nhập < giá bán |
| `sp_DoiTraHang` | Đổi màu/size hoặc trả hàng hoàn tiền, cho cả đơn tại quầy và đơn online | Khóa hóa đơn gốc bằng UPDLOCK, kiểm tra hạn 30 ngày, hàng trả có trong giỏ của hóa đơn, hàng đổi sang cùng tên và thương hiệu; hoàn tiền theo tỷ lệ đã giảm, trừ điểm |
| `sp_HuyHoaDon` | Hủy hóa đơn | Kiểm tra vai trò Quản lý/Admin của nhân viên `@MaNV` được truyền vào; chặn khi đã có phiếu đổi trả. Chặn chính là quyền DENY EXECUTE ở mục 7.1 |
| `sp_CapNhatGiaBan(@MaSP, @GiaMoi, @PhanTram)` | Truyền một trong hai: `@GiaMoi` đổi giá đúng một sản phẩm; `@PhanTram` tăng/giảm % cho mọi màu, size cùng mẫu với `@MaSP` (cùng TenSP, cùng thương hiệu), làm tròn nghìn đồng | Trigger TR3 ghi lịch sử giá; lỗi 50050–50052 |
| `sp_ThemKhachHang` | Đăng ký thành viên | `UPDLOCK, HOLDLOCK` khi kiểm tra trùng SĐT (tránh hai thu ngân đăng ký trùng cùng lúc) |
| `sp_BaoCaoDoanhThu` | Báo cáo theo khoảng ngày: trả về 3 bảng (theo ngày, top 5 sản phẩm, theo thu ngân) | Dùng lại các function F3, F4 |
| `sp_ThemVaoGioHang(@MaKH, @MaSP, @SoLuong)` | Thêm, sửa số lượng, hoặc bỏ một món khỏi giỏ (số lượng 0); tự tạo giỏ nếu chưa có | Chỉ kiểm tra tồn, **không** trừ tồn; tối đa 20 cái một mặt hàng (50084, CHECK `CK_CT_GioHang_SoLuong`); `UPDLOCK, HOLDLOCK` khi tìm giỏ để không sinh 2 giỏ |
| `sp_ThanhToanGioHang` | Biến giỏ thành hóa đơn ONLINE và thanh toán | Khóa giỏ rồi gọi `sp_BanHang @MaGH` (transaction lồng); hết hàng thì rollback toàn bộ, giỏ giữ nguyên |

Kiểu bảng (TVP): `KieuDanhSachHang(MaSP, SoLuong)`, `KieuDanhSachNhap(MaSP, SoLuong, DonGiaNhap)`, `KieuDanhSachDoiTra(MaSP, SoLuong, MaSPDoi)`.

### 4.3. Trigger (11)

| Tên | Bảng / sự kiện | Chức năng |
|---|---|---|
| TR1 `trg_HoaDon_ChotGio` | HoaDon AFTER INSERT | Kiểm tra giỏ của hóa đơn: đang `DANGMUA` hoặc `DANGLAP`, có ít nhất một dòng, mọi dòng đã chốt `DonGia`, `TongTienHang` bằng tổng dòng giỏ; đơn online phải có khách, khách lẻ không có điểm và giảm giá thành viên. Trừ tồn theo dòng giỏ (chặn bán vượt tồn) rồi chuyển giỏ sang `DADATHANG` |
| TR2 `trg_CTPhieuNhap_TonKho` | CT_PhieuNhap AFTER I/U/D | Chặn giá nhập ≥ giá bán khi ghi thẳng vào bảng; cộng tồn, tính `TongTien`, chặn giảm phiếu nhập nếu làm tồn âm |
| TR3 `trg_SanPham_LichSuGia` | SanPham AFTER INSERT, UPDATE | Sản phẩm mới phải có tồn 0 (tồn chỉ tăng qua phiếu nhập); ghi `LichSuGia` khi `GiaBan` đổi |
| TR4 `trg_KhachHang_XetHang` | KhachHang AFTER I/U | Xét lại hạng theo `TongChiTieu`, cả hai chiều: tăng khi mua, hạ khi trả hàng hoặc hủy hóa đơn |
| TR5 `trg_CTDoiTra_XuLy` | CT_DoiTra AFTER INSERT | Kiểm tra hóa đơn gốc chưa hủy, hàng trả có trong giỏ của hóa đơn, đúng loại phiếu (phiếu đổi phải sang sản phẩm cùng tên và thương hiệu), tổng số lượng đổi trả qua mọi phiếu không vượt số đã mua; nhập lại hàng trả; xuất hàng đổi sang; tính `TongTienHoan` |
| TR6 `trg_CTDoiTra_KhongSuaXoa` | CT_DoiTra AFTER U/D | Chứng từ đã lập không được sửa hoặc xóa |
| TR7 `trg_HoaDon_Huy` | HoaDon AFTER UPDATE, DELETE | Khi chuyển trạng thái sang DAHUY: hoàn tồn theo dòng giỏ, hoàn điểm, hoàn chi tiêu, hoàn lượt khuyến mãi (khoản thanh toán trên hóa đơn coi như đã hoàn); chặn khôi phục hóa đơn đã hủy; không cho đổi `MaGH`, `NgayLap`, `KenhBan`, `MaKM`, tiền hàng, tiền giảm và điểm (chỉ còn sửa được trạng thái, phương thức thanh toán, mã giao dịch, thu ngân). **Chặn DELETE**, trừ khi phiên đã bật cờ `EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', 1` (chỉ `07_TranhChap/9_DonDep.sql` dùng, để xóa hóa đơn demo) |
| TR8 `trg_NhanVien_XoaMem` | NhanVien **INSTEAD OF** DELETE | Xóa mềm: chuyển `TrangThai = 0` |
| TR9 `trg_CTGioHang_KhoaGio` | CT_GioHang AFTER I/U/D | Giỏ đã thành hóa đơn thì không thêm, sửa, xóa dòng được (dòng giỏ là chứng từ của hóa đơn) |
| TR10 `trg_GioHang_TrangThai` | GioHang AFTER I/U | Giỏ `DADATHANG` phải có hóa đơn và không rời trạng thái đó; không đổi khách của giỏ đã thành hóa đơn |
| TR19 `trg_PhieuDoiTra_KiemTra` | PhieuDoiTra AFTER I/U | Phiếu mới phải ghi giỏ đã thành hóa đơn chưa hủy; ngày đổi trả trong 30 ngày kể từ ngày lập hóa đơn; không đổi giỏ, loại phiếu; `TongTienHoan` phải bằng tổng chi tiết. Là chốt chặn khi ghi thẳng vào bảng, không qua `sp_DoiTraHang` |

Mọi trigger đều xử lý theo **tập hợp** (JOIN với `inserted`/`deleted`, GROUP BY theo MaSP), nên vẫn đúng khi một câu lệnh tác động nhiều dòng.

**Trạng thái giỏ hàng:**

| Trạng thái | Nghĩa |
|---|---|
| `DANGMUA` | Giỏ online đang mua; mỗi khách tối đa một giỏ |
| `DANGLAP` | Giỏ tại quầy đang lập. Chỉ tồn tại bên trong transaction của `sp_BanHang`; COMMIT xong thì đã là `DADATHANG` |
| `DADATHANG` | Đã thành hóa đơn. Giỏ có hóa đơn khi và chỉ khi ở trạng thái này (TR1, TR10) |
| `DABO` | Giỏ online không cập nhật quá 7 ngày |

**Mã lỗi của trigger:**

| Mã | Trigger | Ý nghĩa |
|---|---|---|
| 50101 | TR1 | Không đủ tồn |
| 50102 | TR1 | Giỏ không ở `DANGMUA`/`DANGLAP`, giỏ trống, hoặc ngày lập trước ngày tạo giỏ |
| 50103 | TR2 | Giảm hoặc xóa phiếu nhập làm tồn âm |
| 50104 | TR5 | Hàng trả không có trong giỏ của hóa đơn gốc |
| 50105 | TR5 | Tổng số lượng đổi trả vượt số đã mua (ca 4) |
| 50106 | TR5 | Hàng đổi sang không đủ tồn |
| 50107 | TR5 | Sai loại phiếu, hoặc đổi sang sản phẩm khác tên/thương hiệu |
| 50108 | TR5, TR19 | Hóa đơn gốc không tồn tại hoặc đã hủy |
| 50109 | TR6 | Sửa hoặc xóa chi tiết đổi trả |
| 50110 | TR7 | Khôi phục hóa đơn đã hủy |
| 50111 | TR7 | Hủy hóa đơn đã có phiếu đổi trả (khi UPDATE trực tiếp) |
| 50112 | TR1 | Dòng giỏ chưa chốt đơn giá, hoặc `TongTienHang` lệch tổng dòng giỏ |
| 50113 | TR1 | Đơn online không có khách; khách lẻ có điểm hoặc giảm giá thành viên |
| 50114 | TR7 | Xóa hóa đơn khi chưa bật cờ; đổi `MaGH`, `NgayLap`, `KenhBan`, `MaKM`, `TongTienHang`, tiền giảm hoặc điểm |
| 50115 | TR9 | Thêm, sửa, xóa dòng của giỏ đã thành hóa đơn |
| 50116 | TR10 | Giỏ rời `DADATHANG`, hoặc `DADATHANG` mà không có hóa đơn |
| 50117 | TR10 | Đổi khách của giỏ đã thành hóa đơn |
| 50118 | TR2 | Giá nhập không thấp hơn giá bán hiện tại |
| 50119 | TR19 | Ngày đổi trả trước ngày lập hóa đơn hoặc quá 30 ngày |
| 50120 | TR19 | Đổi giỏ hoặc loại phiếu của phiếu đổi trả đã lập |
| 50121 | TR19 | `TongTienHoan` khác tổng chi tiết |
| 50122 | TR3 | Thêm sản phẩm có tồn khác 0 |
| 50201–50205 | TR11, TR12 | Các bảng bổ sung ở file 12, xem mục 4.6 |
| 50301–50304 | TR13 | Giao hàng ở file 13, xem mục 4.7 |
| 50401–50404 | TR14, TR15 | Kiểm kê ở file 14, xem mục 4.8 |
| 50501–50505 | TR16, TR17 | Công nợ nhà cung cấp ở file 15, xem mục 4.9 |
| 50601–50604 | TR18 | Thu chi và quỹ ở file 16, xem mục 4.10 |

**Một số quy ước:**
- TR7 và `sp_DoiTraHang` không để điểm và tổng chi tiêu của khách bị âm. Nếu khách đã tiêu số điểm được tích từ hóa đơn bị hủy hoặc bị trả, hệ thống chỉ trừ về 0.
- Giới hạn: hàng khách nhận được qua phiếu đổi (`MaSPDoi`) không nằm trong giỏ của hóa đơn, nên không trả hay đổi tiếp được (lỗi 50036/50104).

### 4.4. Function (4) và View (4)

File 12 có thêm function F7 `fn_GiaBanHienTai`, xem mục 4.6. File 15 có thêm function F5 `fn_CongNoPhieuNhap(@Ngay)`, xem mục 4.9. File 16 có thêm view V5 `vw_SoQuy` và function F6 `fn_SoDuQuy(@Ngay)`, xem mục 4.10.

| Đối tượng | Mô tả |
|---|---|
| F1 `fn_TinhGiamGiaKM(@MaKM, @TongTien, @Ngay)` | Hàm vô hướng (scalar): tính số tiền giảm, có xét thời hạn, đơn tối thiểu, số lượt và trần % |
| F2 `fn_TongTonKhoSanPham(@MaSP)` | Hàm vô hướng: tổng tồn của mọi màu, size cùng mẫu với `@MaSP` |
| F3 `fn_DoanhThuTheoNgay(@Tu, @Den)` | Inline TVF: doanh thu và giảm giá theo ngày |
| F4 `fn_TopSanPhamBanChay(@Top, @Tu, @Den)` | Inline TVF: top N mẫu theo số lượng bán; MaSP trả về là mã đại diện của mẫu |
| V1 `vw_TonKho` | Tồn kho theo sản phẩm, có tên, màu, size và tình trạng (Còn hàng / Sắp hết / Hết hàng) |
| V2 `vw_ChiTietHoaDon` | Dữ liệu để in hoặc tra cứu hóa đơn: HoaDon → GioHang → CT_GioHang → SanPham, có `MaGH`, `MaKH` |
| V3 `vw_DoanhThuThang` | Doanh thu bán, tiền hoàn và doanh thu thuần theo tháng |
| V4 `vw_KhachHangThanhVien` | Khách, hạng, điểm, số lần mua, lần mua gần nhất |

### 4.5. Kết quả kiểm thử (`06_KiemThu.sql`, đã chạy)

| Ca | Thao tác | Kết quả |
|---|---|---|
| 1 | Bán 100 cái SP010-M09-S (tồn 6) | `50012: Không đủ hàng cho SP010-M09-S: tồn 6, cần 100`; tồn vẫn là 6 (đã rollback) |
| 2 | Dùng mã HE2026 đã hết hạn | `50017` |
| 3 | KH3 dùng 9999 điểm | `50015: Khách chỉ có 63 điểm.` |
| 4 | Trả 5 cái trong khi chỉ mua 1 (HĐ22) | `50105` (trigger TR5) |
| 5 | Trả hàng HĐ3 sau 42 ngày | `50037` |
| 6 | Đổi đầm sang túi (HĐ22) | `50034`: chỉ được đổi sang màu hoặc size khác của cùng sản phẩm |
| 6b | Trả 1 đầm của HĐ23 (đơn tại quầy) | Thành công: hoàn 577.000đ; trong giao dịch tồn lên 7 và KH1 bị trừ 57 điểm; sau ROLLBACK tồn 6, không còn phiếu |
| 7 | Thu ngân hủy HĐ22; quản lý hủy lại HĐ14 đã hủy | `50040`; `50042` |
| 8 | Đăng ký trùng SĐT | `50060` |
| 9 | `UPDATE SanPham SET GiaBan = -1` | Lỗi 547, vi phạm `CK_SanPham_GiaBan` |
| 10 | `DELETE NhanVien` | Trigger INSTEAD OF chuyển sang `TrangThai = 0` |
| 11 | Bán hợp lệ trong một transaction ngoài rồi ROLLBACK | Hóa đơn tính đúng; sau ROLLBACK điểm khách trở lại như cũ |
| 12 | Thanh toán khi không có giỏ; thêm 15 cái vào giỏ khi kho còn 6 | `50090: Khách không có giỏ hàng đang mua.`; `50083: Chỉ còn 6 sản phẩm trong kho.` |
| 13 | Sửa dòng giỏ của HĐ22 (giỏ đã thành hóa đơn) | `50115` (trigger TR9) |
| 14 | Đưa giỏ của HĐ22 về `DANGMUA` | `50116` (trigger TR10) |
| 15 | `DELETE` HĐ22 khi chưa bật cờ `ChoPhepXoaHoaDon` | `50114` (trigger TR7) |
| 16 | Bật cờ thì xóa được HĐ22; tắt cờ thì xóa HĐ21 bị chặn | Xóa 1 dòng, sau đó `50114`; sau ROLLBACK còn đủ 2 hóa đơn |

Dữ liệu các ca dùng (ngày lập hóa đơn và ngày đổi trả trong file đều cố định, nên kết quả không phụ thuộc ngày chạy):
- Ca 1: MaSP 33 = SP010-M09-S, tồn 6.
- Ca 2: HE2026 hết hạn 31/08/2026, hóa đơn lập ngày 25/11/2026; đơn đạt mức tối thiểu và mã còn lượt, chỉ sai thời hạn.
- Ca 3: KH3 (63 điểm).
- Ca 4: HĐ22, MaSP 12 (SP003-M07-M), mua 1 trả 5.
- Ca 5: HĐ3, ngày trả 15/06/2026, tức sau 42 ngày.
- Ca 6: HĐ22, đổi MaSP 33 (đầm) sang MaSP 40 (túi), khác tên sản phẩm → `50034`. Ca 6b: HĐ23 là đơn tại quầy của KH1; bản trước ca này bị chặn vì "chỉ đơn online mới đổi trả được", bản này chạy được vì mọi hóa đơn đều có giỏ.
- Ca 7: thu ngân MaNV 4 hủy HĐ22, sau đó Quản lý MaNV 2 hủy lại HĐ14.
- Ca 10: MaNV 12 (Marketing, đang làm).
- Ca 11: KH3 mua 1 đầm (MaSP 33, 649.000đ), dùng 10 điểm; hóa đơn 639.000đ, được 63 điểm. Trong giao dịch KH3 có 116 điểm và tồn đầm còn 5; sau ROLLBACK quay về 63 điểm, tồn 6, không còn hóa đơn.
- Ca 12: KH12 (không có giỏ nào), MaSP 33 tồn 6.
- Ca 13–16: HĐ22 (giỏ 24) và HĐ21.

Mọi ca chạy trong transaction rồi ROLLBACK. Trước và sau khi chạy, file chụp "vân tay" của 19 bảng (số dòng, `CHECKSUM_AGG(BINARY_CHECKSUM(*))`, `IDENT_CURRENT`) rồi so sánh. ROLLBACK không trả lại số IDENTITY đã cấp, nên trước khi chụp lần 2, file đặt lại IDENTITY của từng bảng về giá trị trước khi chạy (không thấp hơn MAX hiện có). Chạy file 06 bao nhiêu lần thì hóa đơn tiếp theo vẫn là **MaHD 24** và giỏ tiếp theo là **MaGH 29** (mục 5).

Bảng kết quả có **20 dòng, tất cả đều Đạt**: 19 dòng cho các ca (ca 7 và ca 12 mỗi ca có hai thao tác) và 1 dòng "Dữ liệu mẫu không đổi sau 16 ca".

Ví dụ số liệu hóa đơn HĐ5 trong dữ liệu mẫu: tiền hàng 658.000 − mã FREESHIP30 30.000 − hạng Thân thiết 0,5% × 628.000 (3.140, làm tròn xuống 3.000) = **625.000đ**, khách được 62 điểm. Phần tự kiểm tra cuối file 03 và file 05 đều so đúng con số này.

### 4.6. Sale, coupon và hình ảnh (`12_Sale_Coupon_HinhAnh.sql`, đã chạy)

File 12 thêm 4 bảng, 2 trigger và function F7 `fn_GiaBanHienTai(@Ngay)`, không sửa bảng của file 01. F7 trả về giá khách phải trả của từng sản phẩm tại một thời điểm: giá sale thấp nhất của các đợt đang chạy, không có thì là `GiaBan`. Giá sale được dùng ở:
- `sp_BanHang` (file 03): đơn giá chốt vào `CT_GioHang.DonGia` khi lập hóa đơn, theo cùng quy tắc với F7.
- Website (file 11): danh sách sản phẩm, trang chi tiết và giỏ hàng hiện giá sale và giá gốc.

Coupon thì `sp_BanHang` chưa nhận; bán hàng vẫn chỉ nhận mã trong `KhuyenMai`.

**Phân biệt với `KhuyenMai`:**

| Bảng | Giảm trên | Cách dùng |
|---|---|---|
| `KhuyenMai` | Cả hóa đơn | Ai biết mã cũng dùng được, giới hạn tổng số lượt |
| `Sale` + `CT_Sale` | Từng sản phẩm (một màu, một size) | Tự áp theo thời gian, không cần mã; giá sale ghi riêng cho từng sản phẩm |
| `Coupon` | Cả hóa đơn, theo luật của một dòng `KhuyenMai` | Mã cấp riêng cho **một** khách, dùng **một** lần; khi dùng thì gắn `MaHD`, `NgaySuDung` |
| `HinhAnh` | — | Ảnh của từng sản phẩm; các size cùng màu dùng chung một file ảnh |

**Trigger.** Đây là các ràng buộc liên quan đến nhiều bảng, CHECK không làm được:

| Tên | Bảng / sự kiện | Mã lỗi | Chặn |
|---|---|---|---|
| TR11 `trg_CTSale_KiemTra` | CT_Sale AFTER I/U | 50201 | Giá sale không thấp hơn giá bán hiện tại |
| | | 50202 | Một sản phẩm nằm trong hai đợt sale trùng thời gian (hai khoảng giao nhau khi `a1 < b2 AND b1 < a2`) |
| TR12 `trg_Coupon_KiemTra` | Coupon AFTER I/U | 50203 | Coupon dùng cho hóa đơn của khách khác hoặc của khách lẻ (khách của hóa đơn lấy qua `GioHang`) |
| | | 50204 | Hóa đơn không dùng đúng khuyến mãi của coupon |
| | | 50205 | Mã coupon trùng mã trong `KhuyenMai` (vì `sp_BanHang` tìm mã trong `KhuyenMai`) |

Bản trước có thêm trigger kiểm tra "sản phẩm có biến thể mang màu của ảnh" (lỗi 50206). Bản này bỏ trigger đó, vì `HinhAnh` gắn thẳng với một sản phẩm, mà sản phẩm đã có màu.

**Giới hạn:** các trigger chỉ kiểm tra khi thêm hoặc sửa chính bảng mới. Những thay đổi sau đó không bị kiểm tra lại: giảm `GiaBan` xuống dưới giá sale, đổi ngày của một đợt sale cho trùng với đợt khác, thêm `KhuyenMai` có mã trùng một coupon, sửa `MaKM` của hóa đơn đã gắn coupon. Muốn chặt hơn thì thêm kiểm tra tương tự vào trigger của các bảng đó.

**Kết quả tự kiểm tra:** bảng kết quả có **18 dòng, tất cả đều Đạt**. Mỗi ca chạy trong một transaction rồi ROLLBACK, nên không để lại dữ liệu.

| # | Ca | Mong đợi |
|---|---|---|
| 1 | Giá sale bằng giá bán | 50201 |
| 2 | Sản phẩm trong hai đợt sale trùng ngày | 50202 |
| 3 | Cùng sản phẩm ở hai đợt không trùng ngày | Chạy được |
| 4 | Coupon mã `NOEL2026` (trùng mã KhuyenMai) | 50205 |
| 5 | Có `MaHD` mà thiếu `NgaySuDung` | 547 (`CK_Coupon_DaDung`) |
| 6 | Coupon dùng cho hóa đơn của khách khác | 50203 |
| 7 | Hóa đơn dùng khuyến mãi khác với coupon | 50204 |
| 8 | Coupon đúng khách, đúng khuyến mãi | Chạy được |
| 9 | Sản phẩm có hai ảnh chính | 2601 (`UQ_HinhAnh_MaSP_AnhChinh`) |
| 10 | Một sản phẩm hai lần cùng đường dẫn ảnh | 2627 (`UQ_HinhAnh_MaSP_DuongDan`) |
| 11 | `sp_BanHang`: MaSP 1 bán ngày 01/12/2026 theo giá sale, ngày 26/11/2026 theo giá gốc | Chạy được |
| 12 | Số dòng Sale / CT_Sale / Coupon | 3 / 11 / 6 |
| 13 | Số ảnh = số sản phẩm; số file ảnh khác nhau = số cặp (mẫu, màu) | 42 / 26 |
| 14 | Mỗi sản phẩm có đúng một ảnh chính | 42 |
| 15 | Số sản phẩm đang sale lúc 15/12/2026 | 8 |
| 16 | F7: lúc 15/12/2026 có 8 sản phẩm giá hiện tại thấp hơn giá gốc | 8 |
| 17 | F7: MaSP 7 lúc 28/11/2026 theo Black Friday (giảm 30%) | 196.000đ |
| 18 | F7: lúc 15/01/2027 (giữa hai đợt) không sản phẩm nào được giảm | 0 |

Các ca 6–8 lấy hóa đơn có mã khuyến mãi đầu tiên trong dữ liệu, nên vẫn chạy đúng sau file 08.

### 4.7. Giao hàng và trạng thái đơn online (`13_GiaoHang.sql`, đã chạy)

File 13 thêm 3 bảng mà không sửa file 01–12. `HoaDon.TrangThai` giữ nguyên nghĩa cũ (đã bán / đã hủy), còn tiến trình giao nằm ở `GiaoHang.TrangThai`. Nhờ vậy số liệu hóa đơn ở các mục trước không đổi.

**Các bước chuyển trạng thái được phép** (chỉ đi tới, không quay lui):

| Từ | Sang |
|---|---|
| CHOXACNHAN | DAXACNHAN, DAHUY |
| DAXACNHAN | DANGGIAO, DAHUY |
| DANGGIAO | DAGIAO, GIAOTHATBAI |
| GIAOTHATBAI | DANGGIAO (giao lại), DAHUY |
| DAGIAO, DAHUY | Trạng thái cuối, không đổi được nữa |

**Trigger TR13 `trg_GiaoHang_TrangThai`** (GiaoHang AFTER INSERT, UPDATE):

| Mã lỗi | Chặn |
|---|---|
| 50301 | Phiếu giao cho hóa đơn không phải ONLINE |
| 50302 | Phiếu giao mới không bắt đầu từ CHOXACNHAN |
| 50303 | Bước chuyển không có trong bảng trên |
| 50304 | Hóa đơn đã hủy mà giao hàng chuyển sang trạng thái khác DAHUY |

Ngoài việc chặn lỗi, TR13 làm thêm hai việc:
- **Hủy giao thì hủy hóa đơn:** khi giao hàng chuyển sang DAHUY, TR13 đổi `HoaDon.TrangThai` sang DAHUY. Trigger TR7 có sẵn (mục 4.3) sẽ hoàn tồn kho, điểm, tổng chi tiêu và lượt khuyến mãi. Đây là trigger lồng nhau (nested trigger).
- **Ghi lịch sử:** mỗi lần tạo phiếu hoặc đổi trạng thái, TR13 ghi một dòng `LichSuGiaoHang` (trạng thái cũ, mới, thời gian, người cập nhật, ghi chú). Đổi cột khác mà không đổi trạng thái thì không ghi.

`PhiShip` là tiền shop trả cho đơn vị vận chuyển, không cộng vào `HoaDon.ThanhTien`.

**Giới hạn:**
- `sp_ThanhToanGioHang` và website chưa tự tạo phiếu giao cho đơn online mới; hiện phải INSERT `GiaoHang` sau khi thanh toán.
- Hủy hóa đơn bằng `sp_HuyHoaDon` không tự chuyển phiếu giao sang DAHUY, vì TR7 ở file 04 không biết bảng này. Sau khi hủy phải cập nhật phiếu giao, và TR13 chỉ cho phép chuyển sang DAHUY.
- Khi đơn đang giao (DANGGIAO) thì không hủy thẳng được, phải qua bước GIAOTHATBAI trước.

**Kết quả tự kiểm tra:** bảng kết quả có **13 dòng, tất cả đều Đạt**. Mỗi ca chạy trong một transaction rồi ROLLBACK, nên không để lại dữ liệu.

| # | Ca | Mong đợi |
|---|---|---|
| 1 | Phiếu giao cho hóa đơn tại quầy (HĐ1) | 50301 |
| 2 | Phiếu giao mới ở trạng thái DAXACNHAN | 50302 |
| 3 | Lùi trạng thái HĐ6: DAGIAO → DANGGIAO | 50303 |
| 4 | Hủy đơn đã giao HĐ6: DAGIAO → DAHUY | 50303 |
| 5 | HĐ22: DANGGIAO → DAGIAO, lịch sử có thêm đúng 1 dòng | Chạy được |
| 6 | Đơn đang giao mà xóa mã vận đơn | 547 (`CK_GiaoHang_CoVanDon`) |
| 7 | HĐ22 dùng lại mã vận đơn của HĐ6 cùng đơn vị | 2601 (`UQ_GiaoHang_DVVC_MaVanDon`) |
| 8 | HĐ22 giao thất bại rồi hủy: hóa đơn DAHUY, tồn MaSP 12 tăng 1 | Chạy được |
| 9 | Hủy HĐ22 trực tiếp, rồi chuyển giao hàng sang GIAOTHATBAI | 50304 |
| 10 | Số dòng DonViVanChuyen / GiaoHang / LichSuGiaoHang | 3 / 5 / 21 |
| 11 | Số đơn đã giao / đang giao | 4 / 1 |
| 12 | Trạng thái hiện tại khớp dòng lịch sử mới nhất | 5 |
| 13 | HĐ6, 9, 13, 18, 22 vẫn HOANTHANH sau các ca | 5 |

### 4.8. Kiểm kê kho (`14_KiemKe.sql`, đã chạy)

File 14 thêm 2 bảng mà không sửa file 01–13. Đây là chứng từ thứ tư làm thay đổi tồn kho, bên cạnh phiếu nhập, hóa đơn và phiếu đổi trả.

**Quy trình:**
1. Thủ kho lập phiếu, trạng thái `DANGKIEM`.
2. Thêm từng dòng: `SoLuongHeThong` là tồn trên máy lúc đếm, `SoLuongThucTe` là số đếm được. `ChenhLech` là cột tính toán (âm là thiếu, dương là thừa). Có chênh lệch thì phải ghi lý do.
3. Chốt phiếu (`DACHOT`, ghi `NgayChot`) hoặc hủy phiếu (`DAHUY`). Sau đó phiếu không đổi được nữa.

**Chốt phiếu cộng chênh lệch, không ghi đè tồn.** Giả sử lúc đếm máy ghi 6, đếm được 5, nhưng trước khi chốt có khách mua 1 cái (máy còn 5). Nếu ghi đè tồn bằng số đếm thì tồn thành 5, sai, vì chiếc vừa bán đã rời kho. Cộng chênh lệch (−1) thì tồn thành 4, đúng. Đây cũng là lý do `SoLuongHeThong` phải đúng bằng tồn tại lúc ghi dòng (TR15 kiểm tra).

**Trigger:**

| Tên | Bảng / sự kiện | Mã lỗi | Chặn / làm gì |
|---|---|---|---|
| TR14 `trg_PhieuKiemKe_Chot` | PhieuKiemKe AFTER I/U | 50403 | Phiếu mới không ở `DANGKIEM`; đổi trạng thái khác `DANGKIEM → DACHOT/DAHUY` |
| | | 50404 | Chốt mà làm tồn âm |
| | | — | Khi chốt: gộp chênh lệch theo MaSP rồi cộng vào `SanPham.SoLuongTon` (xử lý theo tập hợp như TR1) |
| TR15 `trg_CTKiemKe_KhoaPhieu` | CT_KiemKe AFTER I/U/D | 50401 | Thêm, sửa, xóa dòng của phiếu đã chốt hoặc đã hủy |
| | | 50402 | `SoLuongHeThong` khác tồn hiện tại (khi thêm dòng hoặc sửa cột này) |

CHECK trên bảng: `CK_PhieuKiemKe_NgayChot` (đã chốt thì phải có ngày chốt, chưa chốt thì không có), `CK_PhieuKiemKe_ThuTuNgay` (ngày chốt không trước ngày kiểm), `CK_CT_KiemKe_LyDo` (có chênh lệch thì phải có lý do).

**Giới hạn:**
- Các file 05, 06 và `07/9_DonDep` chưa cộng chênh lệch kiểm kê vào công thức đối chiếu tồn (xem mục 3).
- TR14 kiểm tra tồn âm rồi mới UPDATE. Nếu có giao dịch bán chen vào giữa hai bước, `CK_SanPham_SoLuongTon` vẫn chặn, nhưng lỗi trả về là 547 thay vì 50404.
- Chưa có procedure lập phiếu và chưa cấp quyền cho `r_ThuKho` (mục 7.1).

**Kết quả tự kiểm tra:** bảng kết quả có **16 dòng, tất cả đều Đạt**. Mỗi ca chạy trong một transaction rồi ROLLBACK, nên không để lại dữ liệu.

| # | Ca | Mong đợi |
|---|---|---|
| 1 | Chốt phiếu 2: tồn MaSP 33 giảm 1, MaSP 34 tăng 1, MaSP 35 giữ nguyên | Chạy được |
| 2 | Bán 1 cái MaSP 33 sau lúc đếm rồi mới chốt: tồn = số đếm − 1 | Chạy được |
| 3 | Hủy phiếu 2: tổng tồn không đổi | Chạy được |
| 4 | MaSP 33 đã bán hết sau lúc đếm, chốt phiếu 2 | 50404 |
| 5 | Mở lại phiếu 1 đã chốt | 50403 |
| 6 | Tạo phiếu mới ở trạng thái `DACHOT` | 50403 |
| 7 | Chốt mà không ghi ngày chốt | 547 (`CK_PhieuKiemKe_NgayChot`) |
| 8 | Sửa số đếm của phiếu đã chốt | 50401 |
| 9 | Xóa dòng của phiếu đã chốt | 50401 |
| 10 | Thêm dòng với số hệ thống khác tồn hiện tại | 50402 |
| 11 | Thêm dòng đúng tồn hiện tại vào phiếu đang kiểm | Chạy được |
| 12 | Có chênh lệch mà xóa lý do | 547 (`CK_CT_KiemKe_LyDo`) |
| 13 | Số dòng PhieuKiemKe / CT_KiemKe | 2 / 9 |
| 14 | Phiếu 1 đã chốt, 6 dòng đều khớp | DACHOT / 6 |
| 15 | Phiếu 2 đang kiểm: số dòng thiếu / thừa | DANGKIEM: 1 / 1 |
| 16 | Số hệ thống của phiếu 2 bằng tồn hiện tại (tồn chưa bị đổi) | 3 |

### 4.9. Công nợ nhà cung cấp (`15_CongNoNCC.sql`, đã chạy)

File 15 thêm bảng `ThanhToanNCC`, hai trigger và một function, không sửa file 01–14. Mỗi dòng của `ThanhToanNCC` là một phiếu chi trả tiền cho một phiếu nhập.

**Công nợ tính bằng function, không lưu thành cột** (lý do ở mục 2.4). F5 `fn_CongNoPhieuNhap(@Ngay)` là inline TVF, trả về từng phiếu nhập lập trước `@Ngay` với các cột:

| Cột | Cách tính |
|---|---|
| `DaTra` | Tổng `SoTien` các phiếu chi `HOPLE` có `NgayChi <= @Ngay` |
| `ConNo` | `TongTien − DaTra` |
| `HanTra` | `NgayNhap + 30 ngày` |
| `SoNgayQuaHan` | Số ngày từ `HanTra` đến `@Ngay` nếu còn nợ, ngược lại là 0 |

Muốn xem công nợ theo nhà cung cấp thì `GROUP BY MaNCC` trên kết quả của F5; cuối file 15 có sẵn câu truy vấn này.

**Trigger:**

| Tên | Bảng / sự kiện | Mã lỗi | Chặn |
|---|---|---|---|
| TR16 `trg_ThanhToanNCC_KiemTra` | ThanhToanNCC AFTER I/U/D | 50501 | Tổng đã trả của một phiếu nhập vượt `TongTien` |
| | | 50502 | Xóa phiếu chi; sửa bất kỳ cột nào trừ ghi chú; khôi phục phiếu đã hủy; lập phiếu mới ở trạng thái `DAHUY`. Chỉ được chuyển `HOPLE → DAHUY` |
| | | 50503 | Ngày chi trước ngày nhập |
| TR17 `trg_PhieuNhap_CongNo` | PhieuNhap AFTER INSERT, UPDATE | 50504 | `TongTien` thấp hơn số đã trả |
| | | 50505 | `TongTien` khác tổng chi tiết (sửa tay thay vì để TR2 tính) |

TR17 là trigger **thứ hai** trên `PhieuNhap`, TR2 của file 04 giữ nguyên. Khi sửa `CT_PhieuNhap`, TR2 tính lại `PhieuNhap.TongTien`; câu UPDATE đó kích hoạt TR17 (trigger lồng nhau), nên việc giảm phiếu nhập xuống dưới số đã trả bị rollback cùng câu lệnh sửa chi tiết.

CHECK trên bảng: số tiền > 0, phương thức `TIENMAT` hoặc `CHUYENKHOAN`, chuyển khoản phải có số ủy nhiệm chi.

**Giới hạn:**
- Hạn trả cố định 30 ngày cho mọi nhà cung cấp. Muốn mỗi nhà cung cấp một hạn thì thêm bảng điều khoản thanh toán.
- Bảng không lưu thời điểm hủy phiếu chi, nên khi xem công nợ tại một ngày trong quá khứ, phiếu chi đã hủy coi như chưa từng chi.
- Hai phiếu chi cho cùng một phiếu nhập lập đúng cùng lúc có thể cùng lọt qua kiểm tra tổng tiền. Shop chỉ có một kế toán nên tạm chấp nhận; làm chặt hơn thì trả tiền qua một procedure khóa dòng `PhieuNhap` bằng `UPDLOCK` trước khi ghi.
- Chưa cấp quyền cho vai trò kế toán (mục 7.1).

**Kết quả tự kiểm tra:** bảng kết quả có **17 dòng, tất cả đều Đạt**. Mỗi ca chạy trong một transaction rồi ROLLBACK. Các dòng số liệu dùng ngày cố định, nên kết quả không phụ thuộc ngày chạy.

| # | Ca | Mong đợi |
|---|---|---|
| 1 | Trả PN13 nhiều hơn tổng tiền phiếu | 50501 |
| 2 | Trả nốt phần còn nợ của PN12: công nợ PN12 về 0 | Chạy được |
| 3 | Trả thêm 1.000đ cho PN1 đã trả đủ | 50501 |
| 4 | Sửa số tiền phiếu chi | 50502 |
| 5 | Xóa phiếu chi | 50502 |
| 6 | Hủy phiếu chi của PN1: PN1 lại nợ đủ tổng tiền | Chạy được |
| 7 | Khôi phục phiếu chi đã hủy của PN3 | 50502 |
| 8 | Lập phiếu chi ở trạng thái `DAHUY` | 50502 |
| 9 | Ngày chi trước ngày nhập | 50503 |
| 10 | Chuyển khoản không có số ủy nhiệm chi | 547 (`CK_ThanhToanNCC_ChuyenKhoanCoMa`) |
| 11 | Giảm số lượng nhập của PN1 (đã trả đủ) | 50504 |
| 12 | Số phiếu chi hợp lệ / đã hủy | 13 / 1 |
| 13 | PN1–PN11 đã trả hết (kể cả PN3 có phiếu hủy, PN6 trả 2 lần) | 11 |
| 14 | Tổng còn nợ lúc 01/12/2026 = 50% PN12 + toàn bộ PN13 | Khớp |
| 15 | Phiếu quá hạn lúc 01/12/2026 | PN12 quá 42 ngày, PN13 quá 27 ngày |
| 16 | Phiếu quá hạn lúc 25/10/2026 (PN13 hạn 04/11, chưa tới) | Chỉ PN12 |
| 17 | Lúc 10/05/2026 PN6 mới trả lần 1 nên còn nợ | 1 |

### 4.10. Thu chi và quỹ (`16_ThuChi_Quy.sql`, đã chạy)

File 16 thêm 3 bảng, một trigger, một view và một function, không sửa file 01–15. `PhieuThuChi` chỉ ghi các khoản **ngoài** bán hàng và nhập hàng. Mọi dòng tiền vào và ra của shop được xem chung qua sổ quỹ.

**V5 `vw_SoQuy`: sổ quỹ gộp 4 nguồn.** Mỗi dòng có quỹ, ngày ghi sổ, nguồn, mã chứng từ, diễn giải, tiền thu và tiền chi.

| Nguồn | Lấy từ | Vào / ra quỹ nào |
|---|---|---|
| `THUCHI` | `PhieuThuChi` hợp lệ; thu hay chi theo `DanhMucThuChi.Loai` | Quỹ ghi trên phiếu |
| `BANHANG` | `HoaDon` trạng thái `HOANTHANH` (`ThanhTien > 0`) | Tiền mặt vào quỹ tiền mặt chính; thẻ, chuyển khoản, ví điện tử vào tài khoản ngân hàng chính |
| `HOANTIEN` | `PhieuDoiTra` có `TongTienHoan > 0` | Chi từ quỹ tiền mặt chính |
| `TRANCC` | `ThanhToanNCC` hợp lệ (file 15) | Chi từ quỹ chính theo phương thức của phiếu chi |

**F6 `fn_SoDuQuy(@Ngay)`** là inline TVF trả về số dư đầu kỳ, tổng thu, tổng chi và số dư của từng quỹ tại ngày `@Ngay`.

**Trigger TR18 `trg_PhieuThuChi_KiemTra`** (PhieuThuChi AFTER I/U/D):

| Mã lỗi | Chặn |
|---|---|
| 50601 | Xóa phiếu; sửa cột khác ngoài nội dung; khôi phục phiếu đã hủy; lập phiếu mới ở trạng thái `DAHUY`. Chỉ được chuyển `HOPLE → DAHUY` |
| 50602 | Lập phiếu chi hoặc hủy phiếu thu làm số dư cuối sổ của quỹ bị âm |
| 50603 | Ngày lập trước ngày mở quỹ |
| 50604 | Lập phiếu vào quỹ đã ngừng dùng |

**Chuyển tiền giữa hai quỹ** được ghi bằng hai phiếu: một phiếu "Chuyển quỹ đi" ở quỹ nguồn và một phiếu "Nhận chuyển quỹ" ở quỹ đích. Tổng tiền của shop không đổi (ca 17 bên dưới).

**Giới hạn:**
- Hóa đơn đã hủy (`HoaDon.TrangThai = 'DAHUY'`) không tính vào sổ quỹ, vì bảng không lưu thời điểm hoàn tiền; coi như tiền chưa từng vào quỹ.
- `PhieuDoiTra` không ghi cách hoàn tiền, nên mọi khoản hoàn đều tính là chi từ quỹ tiền mặt chính.
- TR18 chỉ kiểm tra số dư **cuối sổ**, và chỉ khi lập hoặc hủy phiếu thu chi. Tiền bán hàng, tiền hoàn và tiền trả nhà cung cấp không đi qua trigger này. Lập phiếu lùi ngày có thể làm một ngày trong quá khứ bị âm trong khi cuối sổ vẫn dương.
- Hai phiếu chuyển quỹ không được nối với nhau bằng khóa; hủy một phiếu thì phải tự hủy phiếu còn lại.
- Chưa có báo cáo lãi lỗ, vì chưa tính giá vốn hàng bán.

**Kết quả tự kiểm tra:** bảng kết quả có **19 dòng, tất cả đều Đạt**. Mỗi ca chạy trong một transaction rồi ROLLBACK, nên không để lại dữ liệu.

| # | Ca | Mong đợi |
|---|---|---|
| 1 | Chi 11 triệu từ két dự phòng (có 10 triệu) | 50602 |
| 2 | Chi 4 triệu từ két dự phòng: số dư còn 6 triệu | Chạy được |
| 3 | Thu 5 triệu, chi 14 triệu, rồi hủy phiếu thu (làm âm quỹ) | 50602 |
| 4 | Sửa số tiền phiếu | 50601 |
| 5 | Xóa phiếu | 50601 |
| 6 | Hủy phiếu thu thanh lý: quỹ tiền mặt giảm 1,5 triệu | Chạy được |
| 7 | Khôi phục phiếu đã hủy | 50601 |
| 8 | Lập phiếu ở trạng thái `DAHUY` | 50601 |
| 9 | Ngày lập trước ngày mở quỹ | 50603 |
| 10 | Lập phiếu vào quỹ đã ngừng dùng | 50604 |
| 11 | Hai tài khoản ngân hàng cùng là quỹ chính | 2601 (`UQ_QuyTien_LoaiQuy_QuyChinh`) |
| 12 | Quỹ ngân hàng không có số tài khoản | 547 (`CK_QuyTien_SoTaiKhoan`) |
| 13 | Thêm một khoản khách trả bằng chuyển khoản: tiền tự vào tài khoản ngân hàng chính | Chạy được |
| 14 | Số dòng QuyTien / DanhMucThuChi / PhieuThuChi | 3 / 9 / 12 hợp lệ + 1 đã hủy |
| 15 | Số dòng sổ quỹ bằng tổng số dòng của 4 nguồn (không mất, không nhân đôi) | Khớp |
| 16 | Tổng thu bán hàng trong sổ quỹ bằng tổng `ThanhTien` hóa đơn hoàn thành | Khớp |
| 17 | Tổng số dư các quỹ = đầu kỳ + thu − chi, tính thẳng từ các bảng nguồn | Khớp |
| 18 | Chuyển quỹ không làm đổi tổng tiền của shop | 0 |
| 19 | Không quỹ nào âm lúc 01/12/2026 và ở cuối sổ | 3 / 3 |

Sau bảng Đạt/SAI, file in thêm hai bảng tham khảo: số dư từng quỹ lúc 01/12/2026, và chi phí theo tháng, theo danh mục (không tính chuyển quỹ).

---

## 5. Tranh chấp đồng thời: hai thu ngân (hoặc hai khách) mua cùng sản phẩm

**Chuẩn bị:** chạy `07_TranhChap/0_ChuanBi.sql`. File này làm ba việc:
- Bật `ALLOW_SNAPSHOT_ISOLATION ON`, cần cho mục 5.2 và 5.3.
- Tắt `READ_COMMITTED_SNAPSHOT`. Nếu RCSI đang bật thì READ COMMITTED đọc theo phiên bản và không bị khóa X chặn, nên mục 5.2 sẽ không còn đúng như mô tả.
- Đặt tồn sản phẩm 19 (Bomber Xanh rêu L, 890.000đ) = 5.

**Cách chạy:** mở 2 cửa sổ query trong SSMS, chạy file `_A` trước, rồi trong vòng 1–2 giây chạy file `_B` (riêng kịch bản 3 thì chạy `_B` trước; `4_GioHang_15Lan_B` chạy trong vòng 10 giây sau `_A`). Thứ tự chạy đầy đủ ghi ở đầu `0_ChuanBi.sql`. Kịch bản nào có nhiều cách chạy thì chọn bằng biến `@Cach` (cách khắc phục ở 5.1, mức cô lập ở 5.2 và 5.3).

**Kết quả:** hai phiên ghi nhật ký vào bảng tạm toàn cục `##TC_NhatKy`. Nhờ vậy, phiên chạy trước in được dòng thời gian của cả hai phiên kèm bảng Đạt/SAI. Thời gian dưới đây là khoảng ước lượng theo cách dựng kịch bản: phiên giữ khóa chờ 5 giây, phiên kia chạy sau 1–2 giây. Bảng Đạt/SAI kiểm tra "bị chặn ≥ 1 giây" hay "không bị chặn".

**Trả lại dữ liệu mẫu:** để dựng tình huống, một số file ghi thẳng tồn kho (MaSP 19 = 5, MaSP 40 = 1) và tạo hóa đơn thật. `9_DonDep.sql` làm các việc sau:
- Xóa hóa đơn và giỏ của các kịch bản (MaHD > 23, MaGH > 28). TR7 chặn xóa hóa đơn, nên file bật cờ phiên `ChoPhepXoaHoaDon` ngay trước câu DELETE hóa đơn và tắt ngay sau đó (khối CATCH cũng tắt cờ); dòng giỏ và giỏ được xóa sau hóa đơn.
- Trả lại điểm, chi tiêu và lượt khuyến mãi mà các hóa đơn đó đã cộng.
- Tính lại tồn mọi sản phẩm theo *nhập − bán + trả về − đổi ra*.
- Đặt lại IDENTITY, rồi tự kiểm tra: còn 23 hóa đơn, 28 giỏ, 53 dòng giỏ, hóa đơn tiếp theo là 24, giỏ tiếp theo là 29, cờ đã tắt, 0 sản phẩm lệch tồn.

Chạy file này trước mục 5.4 (để khách A tạo đúng HĐ 24) và trước file 08.

### 5.1. Lost update (mất cập nhật)

Hai thu ngân cùng đọc tồn, cùng bán 3 cái, rồi cùng ghi `tồn = giá trị đã đọc − 3`.

| t | Thu ngân A (READ COMMITTED) | Thu ngân B (READ COMMITTED) |
|---|---|---|
| 0 | BEGIN; đọc tồn = **5** (khóa S được nhả ngay) | |
| 1 | đang thao tác… | BEGIN; đọc tồn = **5** |
| 4 | | UPDATE tồn = 2; COMMIT |
| 5 | UPDATE tồn = 2; COMMIT | |

**Kết quả:** đã bán **6** cái trong khi chỉ có 5, nhưng tồn vẫn ghi là **2**. Cập nhật của B bị A ghi đè.

**Khắc phục** (`1_LostUpdate_FIX_*.sql` với `@Cach` = 1 đến 4; `1_SpBanHang_*.sql`). Cả 4 cách đều cho kết quả đúng: chỉ bán được 3, tồn cuối = 2.
1. **Khóa bi quan với `UPDLOCK`**: `SELECT … FROM SanPham WITH (UPDLOCK, ROWLOCK)`. Hai khóa U không tương thích với nhau, nên B phải **chờ** A COMMIT rồi mới đọc. Kết quả: A bán, tồn còn 2; B chờ khoảng 3–4 giây, đọc được tồn = 2 và nhận *"không đủ hàng, từ chối bán"*. Đây là cách `sp_BanHang` đang dùng. Khi hai phiên cùng gọi `sp_BanHang` (A bán 3 cái, hóa đơn 2.670.000đ, rồi giữ transaction 5 giây), B cũng bị từ chối sau khoảng 3–4 giây chờ khóa, với thông báo `Không đủ hàng cho SP005-M08-L: tồn 2, cần 3`.
2. **Cập nhật nguyên tử**: `UPDATE SanPham SET SoLuongTon = SoLuongTon - 3 WHERE MaSP = 19 AND SoLuongTon >= 3`, rồi đếm số dòng đã cập nhật (0 dòng nghĩa là không đủ hàng). Số dòng được đếm bằng `OUTPUT inserted.MaSP INTO` một biến bảng, không dùng `@@ROWCOUNT`, vì UPDATE SanPham còn kích hoạt TR3 và `@@ROWCOUNT` có thể bị trigger làm thay đổi. Đọc và ghi diễn ra trong một câu lệnh. Trigger TR1 cũng dùng nguyên tắc này. Trong demo, A trừ tồn còn 2 và giữ khóa X 5 giây; B bị chặn, sau khi A COMMIT thì điều kiện `SoLuongTon >= 3` không còn đúng, B cập nhật 0 dòng và từ chối bán.
3. **Khóa lạc quan với `ROWVERSION`**: `UPDATE … WHERE MaSP = 19 AND PhienBan = @PhienBanDaDoc`. Nếu 0 dòng bị ảnh hưởng thì dữ liệu đã bị người khác đổi; khi đó đọc lại và thử lại. Trong demo, không phiên nào giữ khóa khi đọc: B bán trước mà không phải chờ; A thấy `PhienBan` đã đổi, đọc lại được tồn 2 và từ chối bán. Cách này hợp với hệ thống ít xung đột.
4. **REPEATABLE READ**: cả hai phiên giữ khóa S tới cuối giao dịch, rồi cùng xin khóa X, dẫn tới **deadlock**. SQL Server hủy một phiên (lỗi 1205). Cách này tránh được lost update nhưng gây deadlock, nên không khuyến nghị.

### 5.2. Dirty read (đọc dữ liệu chưa commit)

| t | Thu ngân A | Thu ngân B |
|---|---|---|
| 0 | BEGIN; UPDATE tồn = 5 − 5 = **0** (chưa COMMIT) | |
| 1 | | `READ UNCOMMITTED`: đọc tồn = **0**, báo khách "hết hàng" |
| 5 | Khách đổi ý, **ROLLBACK** (tồn quay lại 5) | |

**Kết quả** (`@Cach = 1` ở file B): B đọc được 0 ngay lập tức, trong khi tồn thực tế là 5. B đã ra quyết định dựa trên dữ liệu không bao giờ tồn tại.

**Khắc phục:**
- **READ COMMITTED** (mặc định, `@Cach = 2`): B bị chặn bởi khóa X của A, chờ khoảng 3–4 giây tới khi A ROLLBACK rồi đọc được 5. Đúng nhưng phải chờ.
- **SNAPSHOT** (`@Cach = 3`, cần `ALTER DATABASE … SET ALLOW_SNAPSHOT_ISOLATION ON`): B đọc được **5 ngay lập tức**, lấy phiên bản đã commit gần nhất trong version store của tempdb. Đúng và không phải chờ.
- Có thể bật `READ_COMMITTED_SNAPSHOT ON` để mọi truy vấn READ COMMITTED đều đọc theo phiên bản mà không cần sửa code. Demo để tắt, để thấy được hành vi mặc định ở dòng trên.
- Không dùng `NOLOCK` / `READ UNCOMMITTED` cho dữ liệu tồn kho và tiền.

### 5.3. Phantom read (bóng ma)

Quản lý (phiên B) chốt doanh thu hôm nay bằng hai lần đọc trong cùng một giao dịch. Giữa hai lần đọc, thu ngân A lập thêm một hóa đơn.

| t | Quản lý B | Thu ngân A |
|---|---|---|
| 0 | BEGIN (`REPEATABLE READ`); đếm: **1 HĐ, 2.670.000đ** | |
| 1 | | `sp_BanHang` thêm 1 hóa đơn 219.000đ, xong ngay (không bị chặn) |
| 5 | đếm lại: **2 HĐ, 2.889.000đ**, xuất hiện dòng ma | |

REPEATABLE READ chỉ khóa **các dòng đã đọc**, không khóa **khoảng** giá trị, nên dòng mới vẫn chen vào được.

**Khắc phục:**
- **SERIALIZABLE**: đặt key-range lock trên khoảng `NgayLap >= hôm nay`. Kết quả: hai lần đọc đều là *2 HĐ, 2.889.000đ (nhất quán)*, và INSERT của A phải **chờ khoảng 3–4 giây** tới khi B COMMIT. Nhược điểm là chặn việc bán hàng. Thư mục 07 chạy trước file 08, nên lúc này chưa có index trên `NgayLap` và khóa khoảng nằm trên khóa chính, tức gần như cả bảng. Có index ở mục 6 thì chỉ khóa đúng khoảng ngày cần đọc.
- **SNAPSHOT**: B đọc ảnh chụp tại lúc bắt đầu giao dịch, hai lần đọc đều cho *3 HĐ, 3.108.000đ*. A **không bị chặn**. Đây là lựa chọn tốt nhất cho báo cáo chạy song song với bán hàng.

Các con số trên tính theo thứ tự chạy đề nghị, vào một ngày không có hóa đơn nào khác. Hóa đơn đầu tiên trong ngày là hóa đơn 3 × 890.000 = 2.670.000đ của kịch bản `1_SpBanHang`. Mỗi lần chạy, phiên A thêm 1 hóa đơn 219.000đ (1 áo thun MaSP 5).

### 5.4. Giỏ hàng: hai khách cùng thanh toán món cuối cùng

Tình huống: Túi tote da Đen (MaSP 40) chỉ còn **1** cái. Khách A (MaKH 4) và khách B (MaKH 6) đều đã bỏ túi vào giỏ. Cả hai lần thêm đều thành công, vì giỏ không giữ hàng. Sau đó hai khách bấm "Thanh toán" gần như cùng lúc.

Cách chạy: `9_DonDep.sql` (để hóa đơn tiếp theo là HĐ 24), `4_GioHang_ChuanBi.sql` (đặt tồn túi = 1, hai khách bỏ túi vào giỏ), sau đó `4_GioHang_KhachA.sql`, rồi trong vòng 2 giây chạy `4_GioHang_KhachB.sql`.

| t | Khách A | Khách B |
|---|---|---|
| 0 | `sp_ThanhToanGioHang` → `sp_BanHang` đọc SanPham 40 **WITH (UPDLOCK)**: tồn = 1 ≥ 1. Tạo HĐ 24, trigger trừ tồn còn 0, ghi phương thức thanh toán trên hóa đơn. Đang chờ cổng thanh toán (giữ khóa X) | |
| 1 | | `sp_BanHang` xin khóa U trên **cùng dòng** SanPham 40 và bị **chặn, phải chờ** |
| 5 | **COMMIT**: hóa đơn và giỏ DADATHANG được ghi | được cấp khóa, đọc tồn = **0** < 1, nên `THROW 50012` |
| 5 | | **ROLLBACK toàn bộ**: không hóa đơn, giỏ B vẫn `DANGMUA` |

**Kết quả:** *Khách A: THANH TOÁN THÀNH CÔNG* sau khoảng 5 giây (thời gian chờ cổng thanh toán). *Khách B: bị từ chối sau khoảng 3–4 giây chờ khóa: Không đủ hàng cho SP012-M02-FREE: tồn 0, cần 1*. Tồn cuối bằng 0, không âm. Giỏ của B vẫn `DANGMUA`, và B không có hóa đơn mới.

**Chạy đồng thời thật sự (không có WAITFOR giữ khóa)**, file `4_GioHang_15Lan_A/_B.sql`:
- Hai phiên gọi `sp_ThanhToanGioHang` **cùng một lúc**, 15 vòng liên tiếp.
- Hai phiên hẹn giờ theo cùng một mốc: vòng thứ i bắt đầu ở mốc 0 cộng 3 giây × (i − 1).
- Trước mỗi vòng, phiên A dựng lại tình huống: tồn túi = 1, giỏ của cả hai khách đều có túi.
- Thanh toán bằng tiền mặt khi nhận hàng, để không cần mã giao dịch riêng cho từng vòng.

Lần nào cũng đúng **1 người thành công, 1 người nhận lỗi 50012**. Ai thắng tùy phiên nào lấy được khóa trước; trong lần chạy được ghi lại, A thắng **8** lần, B thắng **7** lần. Không lần nào bán ra 2 cái, và tồn sau mỗi vòng luôn bằng 0.

**Vì sao không bao giờ bán vượt?** Có ba lớp bảo vệ:
1. `UPDLOCK, ROWLOCK` trong `sp_BanHang`. Hai phiên không thể cùng "đọc để ghi" một dòng tồn kho, nên phiên sau luôn đọc được giá trị phiên trước đã trừ.
2. Trigger TR1 kiểm tra lại `SoLuongTon < số lượng bán` trước khi trừ.
3. Ràng buộc `CHECK (SoLuongTon >= 0)` là chốt chặn cuối ở mức bảng.

Nếu không có lớp 1, tình huống sẽ giống lost update ở mục 5.1: cả hai cùng đọc tồn = 1 và cùng bán.

**Tại sao không trừ tồn lúc bỏ vào giỏ?** Nếu giỏ giữ hàng, khách bỏ giỏ sẽ "khóa" hàng mà không mua, và phải có job nhả hàng theo thời gian hết hạn. Shop nhỏ nên chọn cách đơn giản: kiểm tra lúc thêm, **chốt lúc thanh toán**. Nếu cần giữ hàng, ví dụ trong 15 phút khi khách đang ở trang thanh toán, có thể thêm cột `SoLuongGiu` vào SanPham và `HetHanGiu` vào GioHang, rồi trừ/nhả bằng cùng cơ chế UPDLOCK.

### 5.5. Tóm tắt

| Mức cô lập | Dirty read | Lost update* | Non-repeatable | Phantom | Ghi chú |
|---|---|---|---|---|---|
| READ UNCOMMITTED | Có | Có | Có | Có | Không dùng cho tiền và tồn kho |
| READ COMMITTED (mặc định) | Không | Có | Có | Có | Kết hợp `UPDLOCK` khi đọc để ghi, như `sp_BanHang` |
| REPEATABLE READ | Không | Không (nhưng gây deadlock) | Không | Có | |
| SERIALIZABLE | Không | Không | Không | Không | Chặn nhiều nhất |
| SNAPSHOT | Không | Phát hiện được (lỗi 3960, ghi đè) | Không | Không | Đọc không chặn ghi; tốn tempdb |

\* Lost update kiểu "đọc vào biến rồi ghi lại".

**Lựa chọn của hệ thống:** giao dịch bán hàng dùng READ COMMITTED + `UPDLOCK, ROWLOCK` trên đúng các dòng sản phẩm và khách hàng (khóa hẹp, giữ trong thời gian ngắn). Báo cáo dùng SNAPSHOT: `sp_BaoCaoDoanhThu` tự chuyển sang SNAPSHOT khi CSDL đã bật snapshot isolation.

Để giảm nguy cơ deadlock, các procedure luôn khóa theo cùng một thứ tự: (GioHang) → SanPham → KhachHang → HoaDon có sẵn → KhuyenMai.

| Procedure | Thứ tự khóa |
|---|---|
| `sp_BanHang` | SanPham → KhachHang → KhuyenMai, rồi mới ghi giỏ tại quầy (GioHang, CT_GioHang) và INSERT HoaDon |
| `sp_ThanhToanGioHang` | GioHang → (gọi `sp_BanHang`) |
| `sp_DoiTraHang` | SanPham (hàng trả và hàng đổi sang) → KhachHang → HoaDon gốc |
| `sp_HuyHoaDon` | SanPham (các dòng giỏ của hóa đơn) → KhachHang → HoaDon; TR7 sửa tiếp KhuyenMai |

`sp_BanHang` khóa KhuyenMai trước khi INSERT HoaDon, vì cần biết số tiền giảm để ghi vào đầu hóa đơn. Dòng HoaDon mới, cũng như giỏ `DANGLAP` và các dòng của nó, chưa phiên nào khác thấy được, nên không có tranh chấp và không gây deadlock.

---

## 6. Index và so sánh execution plan

`08_Index.sql` sinh thêm dữ liệu thử tải, sau đó chạy 3 truy vấn trước và sau khi tạo index.

**Dữ liệu thử tải** (một transaction, chỉ sinh một lần):
- 2.000 khách thử tải.
- **200.000 hóa đơn** từ 02/05 đến 24/11/2026: 30% khách lẻ, 10% đơn online (trả `TIENMAT`). MaHD tăng theo NgayLap, bắt đầu từ 24.
- Mỗi hóa đơn một giỏ `DADATHANG` (MaGH từ 29), mỗi giỏ 2 dòng `CT_GioHang` có đơn giá: tổng **200.028 giỏ** và **400.053 dòng giỏ** (kể cả dữ liệu mẫu).
- 1 phiếu nhập bù đúng bằng số hàng đã bán ra trong dữ liệu thử.

Dữ liệu được ghi thẳng vào bảng. Trong lúc nạp, file tắt TR1 (vì tồn đã được bù sẵn và giỏ được ghi thẳng ở trạng thái `DADATHANG`), TR2 và TR10, rồi bật lại. Sau khi nạp, file tự kiểm tra: số hóa đơn, số giỏ, số dòng giỏ đúng như trên; mọi hóa đơn có `TongTienHang` bằng tổng dòng giỏ; mọi giỏ có hóa đơn đều ở `DADATHANG`; tổng chi tiêu của khách thử tải khớp lịch sử mua; 0 sản phẩm lệch tồn; ba trigger đã bật lại. Dữ liệu thử bỏ qua giảm giá khuyến mãi và giảm giá hạng. Các giá trị "ngẫu nhiên" tính bằng công thức theo số thứ tự, nên lần chạy nào cũng ra cùng một bộ dữ liệu.

**Cách đo:** mỗi truy vấn chạy 2 lần với `SET STATISTICS IO, TIME ON` và lấy số của lần thứ 2. Logical reads, thời gian và các toán tử của plan được đọc từ plan cache (`sys.dm_exec_query_stats`, `sys.dm_exec_query_plan`), nên file tự in được bảng so sánh trước/sau kèm bảng Đạt/SAI. Muốn xem plan dạng đồ họa thì bật Ctrl+M trong SSMS. Trước khi tạo index, file in danh sách index mà SQL Server tự gợi ý là còn thiếu (`sys.dm_db_missing_index_*`); lần chạy này SQL Server gợi ý một index trên `HoaDon(TrangThai, NgayLap) INCLUDE (ThanhTien)` cho Q2, ước tính giảm 79,8% chi phí.

**Ba truy vấn:**
- Q1: lịch sử mua của một khách (khách thử tải đầu tiên có hóa đơn, 100 hóa đơn), mới nhất trước. Khách nằm ở `GioHang`, ngày lập nằm ở `HoaDon`, nên phải nối hai bảng.
- Q2: doanh thu từng ngày trong tháng 10/2026.
- Q3: các dòng hàng đã bán của sản phẩm 19 (MaHD, SoLuong, DonGia), đọc từ `CT_GioHang`.

**Index đề xuất:**

```sql
CREATE INDEX IX_GioHang_MaKH    ON GioHang (MaKH);
CREATE INDEX IX_HoaDon_MaGH_Phu ON HoaDon (MaGH) INCLUDE (NgayLap, ThanhTien, TrangThai);
CREATE INDEX IX_HoaDon_NgayLap  ON HoaDon (NgayLap) INCLUDE (TrangThai, ThanhTien, MaNV);
CREATE INDEX IX_CTGioHang_MaSP  ON CT_GioHang (MaSP) INCLUDE (SoLuong, DonGia);
-- và index cho các khóa ngoại hay JOIN: SanPham(MaDM), CT_PhieuNhap(MaSP),
-- PhieuDoiTra(MaGH), LichSuGia(MaSP, NgayThayDoi DESC)
```

**Kết quả đo** (lần chạy sạch 01 → 23 gần nhất):

| Truy vấn | Plan TRƯỚC | Logical reads | Plan SAU | Logical reads | Thời gian |
|---|---|---|---|---|---|
| Q1: lịch sử mua của 1 khách (100 hóa đơn), mới nhất trước | Clustered Index **Scan** PK_GioHang (tìm giỏ của khách) → Index Seek UQ_HoaDon_MaGH → Clustered Index Seek PK_HoaDon → **Sort** | 2.032 | Index **Seek** IX_GioHang_MaKH → Index **Seek** IX_HoaDon_MaGH_Phu → **Sort** | **333** | 10,4 → 0,4 ms |
| Q2: doanh thu từng ngày trong tháng 10/2026 | Clustered Index **Scan** PK_HoaDon (đọc cả 200k dòng) rồi gom nhóm (Hash Match) | 3.043 | Index **Seek** IX_HoaDon_NgayLap theo khoảng NgayLap rồi gom nhóm (Hash Match) | **161** | 25,5 → 15,2 ms |
| Q3: các dòng hàng đã bán của sản phẩm 19 | Clustered Index **Scan** PK_CT_GioHang (MaSP là cột thứ 2 của khóa nên không seek được) | 2.936 | Index **Seek** IX_CTGioHang_MaSP | **36** | 20,3 → 3,6 ms |

Logical reads giảm khoảng 6 lần với Q1, 19 lần với Q2 và 82 lần với Q3. Thời gian là thời gian trôi qua (`last_elapsed_time`) của lần chạy thứ 2 và thay đổi một chút giữa các lần chạy. Logical reads không phụ thuộc máy nên là số dùng để so sánh chính.

**Vì sao Q1 chỉ giảm khoảng 6 lần và vẫn còn Sort.** Đây là cái giá của việc bỏ `HoaDon.MaKH` (mục 2.4). Cột lọc (`GioHang.MaKH`) và cột sắp xếp (`HoaDon.NgayLap`) nằm ở hai bảng, nên không index nào vừa lọc vừa sắp sẵn được. Plan phải seek giỏ của khách, rồi với mỗi giỏ seek một lần vào `HoaDon` (khoảng 3 trang mỗi lần, 100 hóa đơn tốn khoảng 300 trang), rồi sắp 100 dòng. Sort trên 100 dòng là rẻ; phần tốn kém lúc trước là quét cả bảng `GioHang` (1.396 trang), và index đã bỏ được phần đó. Nếu cần nhanh hơn nữa thì có thể chép `MaKH` sang `HoaDon` làm cột phi chuẩn có trigger giữ đúng, nhưng đồ án không làm vì muốn giữ một nguồn duy nhất cho khách của hóa đơn.

Bảng tự kiểm tra của file 08 có 10 dòng sau khi đo, cả 10 đều Đạt:
- Plan trước: Q1 quét `PK_GioHang`, Q2 quét `PK_HoaDon`, Q3 quét `PK_CT_GioHang`.
- Plan sau: Q1 seek `IX_GioHang_MaKH` rồi `IX_HoaDon_MaGH_Phu`, Q2 seek `IX_HoaDon_NgayLap`, Q3 seek `IX_CTGioHang_MaSP`.
- Logical reads giảm ít nhất 5 lần với Q1, ít nhất 10 lần với Q2 và Q3. Mốc của Q1 thấp hơn vì lý do ở đoạn trên.
- Sau khi có index không còn Key Lookup.

Bản trước của báo cáo đo Q1 trên khách thử tải đầu tiên (MaKH 13). Theo công thức sinh dữ liệu, mọi hóa đơn gán cho khách này đều là khách lẻ, nên khách đó có 0 hóa đơn và số đo Q1 cũ không phản ánh truy vấn thật. Bản này chọn khách thử tải đầu tiên **có** hóa đơn (MaKH 14, 100 hóa đơn).

**Giải thích:**
- **INCLUDE** đưa các cột cần SELECT vào lá của index (covering index), nên không cần **Key Lookup** về bảng gốc. Ví dụ Q3 chỉ đọc MaGH, SoLuong, DonGia: MaGH là cột của khóa chính nên có sẵn trong mọi index, còn SoLuong và DonGia nằm trong INCLUDE. Q1 lấy MaHD từ `HoaDon`; `IX_HoaDon_MaGH_Phu` có sẵn NgayLap, ThanhTien, TrangThai nên cũng không phải lookup.
- SQL Server **không tự tạo index cho khóa ngoại**. Index trên cột FK (`GioHang.MaKH`, `CT_GioHang.MaSP`, …) tăng tốc JOIN và kiểm tra ràng buộc khi xóa dòng cha.
- Đánh đổi: mỗi index làm INSERT/UPDATE chậm hơn một chút và tốn dung lượng. Vì vậy chỉ tạo index cho truy vấn thường xuyên. Mục cuối của file 08 có truy vấn `sys.dm_db_missing_index_*` và `sys.dm_db_index_usage_stats` để theo dõi index thiếu và index không dùng; sau lần chạy, 4 index phụ cho khóa ngoại vẫn "chưa được đọc lần nào" vì 3 truy vấn đo không dùng tới chúng.
- Q2 truyền `@Tu`, `@Den` đúng kiểu `DATETIME2(0)` của cột NgayLap, nên plan seek thẳng theo khoảng. Nếu so với tham số khác kiểu (ví dụ `datetime`), plan phải thêm bước đổi kiểu (`GetRangeWithMismatchedTypes`). Vì vậy trong ứng dụng nên truyền tham số đúng kiểu cột.
- File 08 in thêm dung lượng của từng index để thấy cái giá phải trả. Ví dụ `IX_CTGioHang_MaSP` tốn 1.343 trang (10,5 MB), bằng gần một nửa bảng `CT_GioHang` (2.936 trang, 22,9 MB); `IX_HoaDon_MaGH_Phu` và `IX_HoaDon_NgayLap` mỗi index 1.047 trang (8,2 MB).

---

## 7. Phân quyền và sao lưu, phục hồi

### 7.1. Ma trận quyền (`09_PhanQuyen.sql`)

Mô hình: **Login** (server) → **User** (CSDL) → **Role** (`r_Admin`, `r_QuanLy`, `r_ThuNgan`, `r_ThuKho`, và `r_WebApp` cho website bán online). Quyền được cấp cho role, không cấp cho từng user.

Mỗi role có một user SQL mẫu (khác với `NhanVien.TenDangNhap` dùng để đăng nhập trang quản trị như `Admin`, `QuanLy1`, `ThuNgan1`, `ThuKho1`):

| User | Role | Ghi chú |
|---|---|---|
| `admin.quan` | r_Admin | r_Admin là thành viên của `db_owner` |
| `quanly.ha` | r_QuanLy | |
| `thungan.anh` | r_ThuNgan | |
| `thukho.nam` | r_ThuKho | |
| `web.shop` | r_WebApp | Tài khoản của website |

SQL Server Express thường chỉ bật Windows Authentication. Khi đó login SQL vẫn tạo được nhưng không đăng nhập được (lỗi 18456). Vì vậy phần kiểm thử dùng `EXECUTE AS USER`, không cần đăng nhập. Cách bật Mixed Mode để thử đăng nhập thật ghi ở đầu file 09.

| Đối tượng | Admin | Quản lý | Thu ngân | Thủ kho |
|---|---|---|---|---|
| Mọi đối tượng | db_owner | SELECT + EXECUTE toàn schema; **DENY DELETE** | | |
| sp_BanHang, sp_DoiTraHang, sp_ThemKhachHang | ✔ | ✔ | **EXECUTE** | ✘ |
| sp_NhapHang | ✔ | ✔ | ✘ | **EXECUTE** |
| sp_HuyHoaDon | ✔ | ✔ | **DENY EXECUTE** (procedure còn kiểm tra vai trò, xem dưới) | ✘ |
| Kiểu bảng (TVP) | ✔ | ✔ (EXECUTE toàn schema) | EXECUTE `KieuDanhSachHang`, `KieuDanhSachDoiTra` | EXECUTE `KieuDanhSachNhap` |
| HoaDon, GioHang, CT_GioHang (dòng giỏ là dòng hàng của hóa đơn) | ✔ | SELECT | **DENY** INSERT/UPDATE/DELETE trực tiếp (giỏ tại quầy chỉ do `sp_BanHang` tạo) | **DENY SELECT** |
| PhieuNhap, CT_PhieuNhap (giá nhập) | ✔ | SELECT | **DENY SELECT** | SELECT |
| SanPham | ✔ | SELECT | SELECT; **DENY UPDATE** | SELECT, INSERT; UPDATE chỉ (TonToiThieu, TrangThai) |
| KhachHang | ✔ | SELECT | SELECT **mức cột** (MaKH, HoTen, SĐT, Điểm, Hạng) | **DENY SELECT** |
| KhuyenMai | ✔ | INSERT, UPDATE | SELECT | ✘ |
| Sale, CT_Sale, Coupon, HinhAnh (file 12); DonViVanChuyen, GiaoHang, LichSuGiaoHang (file 13); PhieuKiemKe, CT_KiemKe (file 14); ThanhToanNCC, F5 (file 15); QuyTien, DanhMucThuChi, PhieuThuChi, V5, F6 (file 16) | ✔ | SELECT (theo quyền toàn schema) | ✘ | ✘ |
| NhanVien | ✔ | UPDATE bảng; **DENY UPDATE** cột LuongCoBan | DENY SELECT bảng (có cột lương) | ✘ |
| Tra cứu khác | ✔ | ✔ | SELECT `vw_TonKho`, `vw_ChiTietHoaDon` (tra cứu hóa đơn khi đổi trả), `HangThanhVien` | SELECT `vw_TonKho`, `MauSac`, `KichCo`; SELECT, INSERT, UPDATE `NhaCungCap` |

Ở dòng NhanVien, quản lý được GRANT UPDATE cả bảng để sửa thông tin nhân viên. DENY ở mức cột LuongCoBan thắng GRANT ở mức bảng, nên quản lý sửa được mọi cột trừ lương. Nếu không có GRANT UPDATE bảng thì DENY cột lương không có tác dụng gì.

File 12 đến 16 chưa cấp quyền nào cho các bảng bổ sung. Vì vậy quản lý chỉ xem được (chưa thêm được đợt sale, phát coupon, cập nhật trạng thái giao, lập phiếu kiểm kê, phiếu chi hay phiếu thu chi), còn thu ngân, thủ kho và website không đọc được. Khi nối các bảng này vào bán hàng và website thì cấp quyền thêm, theo cách đang làm với `KhuyenMai`.

Role **`r_WebApp`** (tài khoản website) chỉ có EXECUTE trên `sp_ThemVaoGioHang`, `sp_ThanhToanGioHang`, `sp_ThemKhachHang` và trên kiểu `KieuDanhSachHang`, cùng SELECT trên `vw_TonKho`, `KhuyenMai`. Role này bị **DENY** ghi trực tiếp vào `GioHang`, `CT_GioHang` và DENY đọc cột `HoaDon.MaGiaoDich`.

**Ý tưởng chính:**
- Thu ngân **không có quyền ghi** vào bảng nào. Họ chỉ ghi được thông qua procedure. Nhờ **ownership chaining** (procedure và bảng cùng chủ `dbo`), quyền EXECUTE là đủ, và mọi quy tắc nghiệp vụ trong procedure luôn được áp dụng.
- Ownership chaining cũng áp dụng cho view: cấp SELECT trên một view nghĩa là cho xem dữ liệu của mọi bảng mà view đọc, kể cả bảng người đó bị DENY. Ví dụ trong file 09: sau khi được cấp SELECT `vw_DoanhThuThang`, thủ kho xem được doanh thu dù bị DENY SELECT `HoaDon`.
- `sp_HuyHoaDon` kiểm tra vai trò của nhân viên `@MaNV` **do người gọi truyền vào**: phải là Quản lý hoặc Admin đang làm việc. Thu ngân có thể truyền mã của một quản lý, nên chặn thật sự là quyền **DENY EXECUTE** cho `r_ThuNgan`; kiểm tra trong procedure chỉ là lớp thứ hai. Cách chặt hơn (chưa làm) là so `NhanVien.TenDangNhap` với `ORIGINAL_LOGIN()`.
- Lưu ý: muốn khai báo biến TVP thì phải có `GRANT EXECUTE ON TYPE::dbo.KieuDanhSachHang`.
- **Giới hạn:** thủ kho có quyền INSERT trên `SanPham` để thêm màu, size mới. SQL Server không có quyền INSERT theo cột, nên khi thêm sản phẩm thủ kho có thể tự ghi `SoLuongTon` và `GiaBan`, hai cột lẽ ra chỉ được đổi qua phiếu nhập và qua quản lý. Cách khắc phục (chưa làm): thêm sản phẩm qua một procedure, hoặc thêm trigger INSTEAD OF INSERT ép `SoLuongTon = 0`.
- **GRANT** là cho phép. **DENY** là cấm, và DENY thắng mọi GRANT đến từ role khác. **REVOKE** xóa một GRANT hoặc DENY đã cấp. File 09 có 4 ví dụ, và chạy xong thì quyền quay về đúng ma trận trên:
  1. `GRANT SELECT ON HoaDon TO r_ThuNgan`: thu ngân đọc được; sau `REVOKE` thì bị chặn lại.
  2. `GRANT SELECT ON CT_PhieuNhap TO public`: thu ngân vẫn bị chặn vì DENY của `r_ThuNgan` thắng, còn website đọc được.
  3. `REVOKE` một DENY chỉ gỡ lệnh cấm, không tự sinh ra quyền: thu ngân vẫn không UPDATE được `SanPham`.
  4. `GRANT … WITH GRANT OPTION` cho quản lý; quản lý cấp lại cho thủ kho bằng `AS r_QuanLy`; sau đó `REVOKE GRANT OPTION FOR … CASCADE` thu hồi luôn quyền đã cấp lại, còn quản lý vẫn giữ quyền SELECT.

**Kiểm thử bằng `EXECUTE AS USER`:** 53 ca, tất cả đều Đạt. Gồm 34 ca theo ma trận và 19 bước của các ví dụ GRANT/DENY/REVOKE. Một số ca tiêu biểu:
- Thu ngân: bị chặn khi SELECT CT_PhieuNhap, UPDATE SanPham, SELECT cột Email, UPDATE trực tiếp HoaDon, UPDATE trực tiếp CT_GioHang (sửa dòng hàng của hóa đơn), và khi gọi `sp_HuyHoaDon` với mã của quản lý. Được xem vw_TonKho và vw_ChiTietHoaDon; `sp_BanHang` và `sp_ThemKhachHang` chạy được.
- Thủ kho: bị chặn khi UPDATE cột GiaBan, SELECT HoaDon, SELECT KhachHang. Được cập nhật TonToiThieu; `sp_NhapHang` chạy được.
- Quản lý: xem được báo cáo, hủy được hóa đơn, sửa được thông tin nhân viên. Bị chặn khi DELETE KhuyenMai và khi UPDATE cột LuongCoBan.
- Website: thêm vào giỏ và thanh toán được. Bị chặn khi xóa trực tiếp CT_GioHang và khi đọc `HoaDon.MaGiaoDich`, `KhachHang`.

Các ca có ghi dữ liệu đều ROLLBACK, rồi IDENTITY được đặt lại như trước khi kiểm thử.

### 7.2. Kế hoạch sao lưu và phục hồi (`10_BackupRestore.sql`)

| Loại | Lịch | Lưu giữ | Mục đích |
|---|---|---|---|
| **Full** | Chủ nhật 23:00 | 4 tuần | Điểm gốc để phục hồi |
| **Differential** | Thứ 2 – Thứ 7, 23:00 | 2 tuần | Rút ngắn chuỗi phục hồi: Full + 1 Diff |
| **Transaction log** | Mỗi 15 phút | 2 tuần | Phục hồi về một thời điểm; RPO ≤ 15 phút |
| Bản sao ra ngoài máy chủ | Hằng ngày | 1 tháng | Phòng hỏng ổ cứng hoặc mất máy (nguyên tắc 3-2-1) |
| Thử restore | Hằng tháng | | Đảm bảo bản sao lưu dùng được |

- Recovery model đặt là **FULL** (file 01). Mọi bản sao lưu dùng `CHECKSUM`, sau đó kiểm tra bằng `RESTORE VERIFYONLY`. Bản Express không hỗ trợ `COMPRESSION` nên không dùng.
- **Mục tiêu:** RPO ≤ 15 phút, RTO < 1 giờ. Với CSDL cỡ shop, restore Full + Diff + vài file Log mất vài phút.
- **Thư mục sao lưu:** `D:\Backup\QLShop\` (biến `@Thu` ở file 10). File 10 tự tạo thư mục bằng `xp_create_subdir`. Tài khoản dịch vụ `NT Service\MSSQL$SQLEXPRESS` phải có quyền ghi vào thư mục này.
- **Sao lưu theo lịch:** bản Express không có SQL Agent, nên dùng ba tác vụ **Task Scheduler** (đăng ký bằng `10_DangKyLich.bat`). Mỗi tác vụ gọi `10_SaoLuu_TheoLich.bat FULL | DIFF | LOG`. File .bat gọi `sqlcmd` chạy `10_SaoLuu_TheoLich.sql` (BACKUP rồi RESTORE VERIFYONLY), ghi nhật ký vào `SaoLuu.log` và xóa file cũ bằng `forfiles`.
- **Đuôi file và thời hạn lưu:** mỗi loại có đuôi riêng để xóa đúng thời hạn. FULL `.bak` giữ **28 ngày** (4 tuần), DIFF `.dif` và LOG `.trn` giữ **14 ngày**. Tên file có ngày giờ, ví dụ `QLShop_LOG_20261126_231500.trn`.
- **Tài khoản chạy tác vụ:** tác vụ chạy dưới tài khoản Windows đang đăng nhập (tùy chọn `/IT`; tài khoản này phải là sysadmin của SQL Server), nên chỉ chạy khi tài khoản đó đang đăng nhập. Muốn chạy cả khi không ai đăng nhập thì dùng `/RU SYSTEM` và cấp quyền sao lưu cho login `NT AUTHORITY\SYSTEM`.

**Demo khôi phục về một thời điểm (đã chạy thật):**
1. Full → thêm khách → Diff → thêm khách → Log1 → thêm khách → ghi lại `@ThoiDiemAnToan`.
2. **Sự cố:** `UPDATE SanPham SET GiaBan = 1000` quên WHERE, làm hỏng giá của cả 42 sản phẩm.
3. Backup Log2, trong đó có chứa sự cố.
4. Restore sang CSDL mới `QLShopThoiTrang_KhoiPhuc`: `FULL (NORECOVERY)` → `DIFF (NORECOVERY)` → `LOG1 (NORECOVERY)` → `LOG2 WITH STOPAT = @ThoiDiemAnToan, RECOVERY`.
5. Kết quả: CSDL phục hồi có giá đúng (ví dụ áo thun 219.000 thay vì 1.000) và có đủ cả 3 khách thêm trước sự cố. Script chép giá ngược về CSDL chính và báo *"Số sản phẩm còn sai giá: 0"*. Bảng Đạt/SAI của file 10 đều Đạt.
6. Dọn dữ liệu demo: xóa 3 khách demo và các dòng `LichSuGia` do sự cố và do lần chép giá về sinh ra, rồi đặt lại IDENTITY. Sau file 10, dữ liệu mẫu vẫn như bảng mục 3 (KhachHang 12, LichSuGia 11). CSDL `QLShopThoiTrang_KhoiPhuc` được giữ lại để xem. Các bản sao lưu của demo là bản sao lưu thật, nằm trong chuỗi sao lưu.

**Lưới an toàn:** bước nào lỗi thì các bước sau được bỏ qua. Nếu lỗi xảy ra sau khi sự cố đã chạy (ví dụ restore thất bại), script trả giá về từ bản chụp lấy ngay trước sự cố và báo SAI. Nhờ vậy CSDL chính không bao giờ bị để lại với giá 1.000đ.

Khi CSDL chính hỏng hẳn: backup **tail-log** trước (`BACKUP LOG … WITH NO_TRUNCATE, NORECOVERY`), sau đó restore đè bằng `REPLACE` theo cùng chuỗi Full → Diff → các Log → tail-log `WITH RECOVERY`. Lệnh mẫu nằm trong phần chú thích của file 10.

---

## 8. Mô hình hóa UML

Website (`frontend/QLShopMvc` + `backend/QLShopApi`, ASP.NET Core MVC .NET 10) gồm trang bán hàng cho khách và trang quản trị `/Admin` cho nhân viên, đăng nhập bằng Cookie và phân quyền theo vai trò. Mọi quy tắc nghiệp vụ vẫn nằm trong CSDL: website chỉ gọi procedure, view và function, rồi hiển thị kết quả hoặc lỗi 50xxx. Vì vậy trong các sơ đồ dưới đây, phương thức của lớp và các bước xử lý đều ghi rõ procedure hoặc trigger hiện thực chúng.

### 8.1. Sơ đồ lớp (Class)

Mỗi lớp ứng với một thực thể của ERD. Thuộc tính là cột của bảng (bỏ khóa ngoại, vì đã thể hiện bằng liên kết). Phương thức là thao tác nghiệp vụ, kèm tên đối tượng CSDL hiện thực nó trong dấu «…». Quan hệ **hợp thành** (◆) dùng khi phần không tồn tại được nếu thiếu toàn thể: GioHang ◆ DongGioHang; HoaDon ◆ GiaoHang; PhieuNhap ◆ DongPhieuNhap; SanPham ◆ HinhAnh; LanHuanLuyen ◆ LuatMuaCung. Các bảng `CT_*` thành lớp "Dòng…" (DongGioHang, DongPhieuNhap, …). HoaDon liên kết 1–1 với GioHang. Bản vẽ gốc của mọi sơ đồ (file `.drawio`) nằm cạnh ảnh trong `hinh/`.

![Class 1 – Bán hàng](hinh/class_1_banhang.png)

![Class 2 – Sản phẩm và kho](hinh/class_2_sanpham_kho.png)

![Class 3 – Tài chính và AI](hinh/class_3_taichinh_ai.png)

Trong Class 3, `BoDuBaoBanHang` mang khuôn mẫu «service»: lớp này không có bảng mà là dịch vụ đọc HoaDon (phụ thuộc, nét đứt) để dự báo cho SanPham. `LuatMuaCung` có hai liên kết tới SanPham, ứng với hai vai vế trái A và vế phải B của luật.

### 8.2. Sơ đồ tuần tự (Sequence)

![Sequence 1 – Đặt hàng online](hinh/seq_1_dathang_online.png)

Sequence 1: toàn bộ thanh toán chạy trong **một transaction**. `sp_ThanhToanGioHang` khóa giỏ, rồi gọi `sp_BanHang @MaGH` (transaction lồng) để khóa SanPham, kiểm tra tồn, chốt đơn giá các dòng giỏ và tạo hóa đơn. Trigger TR1 trừ tồn và chuyển giỏ sang DADATHANG ngay trong transaction đó. Nhánh `alt` thứ hai cho thấy QT-GH4: lỗi ở bất kỳ bước nào thì ROLLBACK toàn bộ, giỏ vẫn DANGMUA, website hiện lỗi tại chỗ.

![Sequence 2 – Nhập hàng](hinh/seq_2_nhaphang.png)

Sequence 2: danh sách dòng nhập truyền một lần bằng tham số bảng (TVP `KieuDanhSachNhap`). Trigger TR2 cộng tồn và tính tổng tiền phiếu. Giá nhập phải thấp hơn giá bán (QT5); giá bán được đọc trong lúc đang khóa SanPham.

![Sequence 3 – AI gợi ý mua cùng](hinh/seq_3_ai_goiy.png)

Sequence 3: gồm hai phần độc lập. Phần huấn luyện (khung `opt`) do quản lý chạy định kỳ, ghi kết quả vào bảng. Phần gợi ý chạy mỗi khi khách mở giỏ hàng và chỉ **đọc** bảng luật, nên nhanh. Nếu chưa có luật phù hợp thì gợi ý sản phẩm bán chạy.

![Sequence 4 – AI dự báo và đề xuất nhập hàng](hinh/seq_4_ai_dubao.png)

### 8.3. Sơ đồ hoạt động (Activity)

![Activity 1 – Mua hàng online](hinh/act_1_dathang_online.png)

![Activity 2 – Đổi trả hàng](hinh/act_2_doitra.png)

![Activity 3 – AI dự báo và đề xuất nhập hàng](hinh/act_3_ai_dubao.png)

Mỗi sơ đồ hoạt động chia **làn** theo nơi thực hiện: người dùng, website, CSDL. Các ô màu xanh là bước chạy trong CSDL (procedure hoặc trigger). Activity 1 có ba điểm quay lại: sai mật khẩu, không đủ tồn khi thêm vào giỏ, và đặt hàng lỗi (giỏ giữ nguyên). Activity 2 tách hai nhánh ĐỔI / TRẢ sau khi kiểm tra QT14 rồi gộp lại ở COMMIT. Activity 3 có vòng lặp: người dùng xem sai số MAPE của các tháng đã qua, chưa tin dự báo thì đổi số tháng học hoặc hệ số an toàn rồi chạy lại.

---

## 9. Nhúng AI: dự báo số liệu và gợi ý sản phẩm (`22_AI_DuBao_GoiY.sql`)

### 9.1. Bài toán

1. **Dự báo số lượng bán tháng tới của từng mẫu sản phẩm** (cùng tên và thương hiệu, gộp mọi màu, size; 13 mẫu), từ đó **đề xuất số lượng cần nhập**. Nhập thiếu thì hết hàng, mất doanh thu; nhập thừa thì tồn kho, đọng vốn.
2. **Gợi ý sản phẩm "thường được mua cùng"** cho khách khi xem giỏ hàng, để tăng giá trị đơn (bán chéo).

Cả hai mô hình đều chạy **ngay trong CSDL** bằng T-SQL: không cần thư viện hay máy chủ AI riêng, dữ liệu không phải chép ra ngoài, và dùng được cơ chế phân quyền sẵn có (mục 9.5).

### 9.2. Dữ liệu đầu vào

- Chỉ dùng hóa đơn `HOANTHANH` (hóa đơn đã hủy không tính). Dòng hàng lấy từ `CT_GioHang` của giỏ gắn với hóa đơn, nối `SanPham` để gom các màu, size thành mẫu; mỗi mẫu được đại diện bằng MaSP nhỏ nhất.
- Sau file 08 có 200.000 hóa đơn thử tải từ 02/05 đến 24/11/2026, khoảng 29.000 hóa đơn mỗi tháng, mỗi hóa đơn 2 sản phẩm. Tháng 11 chỉ có dữ liệu đến ngày 24.
- File 08 ghép sản phẩm theo công thức cố định: sản phẩm MaSP x luôn đi cùng sản phẩm x ± 11 (theo modulo 42). Đây là một "mẫu mua cùng" có sẵn và biết trước, nên dùng được để **kiểm chứng** rằng thuật toán gợi ý tìm ra đúng các cặp đó.

### 9.3. Mô hình dự báo: hồi quy tuyến tính theo tháng

Với mỗi sản phẩm, lập chuỗi y₁, y₂, …, yₙ là số lượng bán trong từng tháng (t = 1..n), rồi khớp đường thẳng y = a + b·t bằng phương pháp bình phương nhỏ nhất:

```
b = (n·Σty − Σt·Σy) / (n·Σt² − (Σt)²)        a = (Σy − b·Σt) / n
Dự báo tháng tới   = max(0, a + b·(N + 1))
Đề xuất nhập       = max(0, ⌈Dự báo × hệ số an toàn⌉ − tồn hiện tại)
```

- **Khung học:** `@SoThang` tháng liền trước tháng dự báo (mặc định 6, từ 2 đến 36), nhưng không lùi quá tháng đầu tiên có dữ liệu.
- **Tháng không bán được thì y = 0**. Chuỗi của mỗi sản phẩm bắt đầu từ **tháng đầu tiên nó bán được**: sản phẩm mới ra mắt không bị các tháng 0 trước đó kéo thành "xu hướng tăng" giả.
- Sản phẩm mới bán được một tháng (n = 1) thì mẫu số bằng 0. Khi đó không có xu hướng, và dự báo bằng trung bình.
- Kết quả còn có trung bình tháng, trung bình 3 tháng gần nhất (đường cơ sở để so sánh) và hệ số b ("xu hướng/tháng": mỗi tháng tăng hoặc giảm bao nhiêu sản phẩm).
- **Vì sao chọn hồi quy tuyến tính:** mới có 7 tháng dữ liệu, chưa đủ để học tính mùa vụ (cần ít nhất 2 năm). Mô hình đơn giản, giải thích được cho người quản lý, và tính được bằng một câu SQL (inline function F8).
- **Đánh giá (backtest):** chọn một tháng đã kết thúc làm tháng dự báo, mô hình chỉ học từ các tháng trước đó, rồi so với số bán thật (cột `ThucTe`) bằng sai số phần trăm tuyệt đối trung bình MAPE = trung bình |dự báo − thực tế| / thực tế. File 22 in MAPE của tháng 10 và tháng 11/2026; trang quản trị cũng tính MAPE khi chọn một tháng đã qua.

| Tháng dự báo (học 6 tháng trước) | Số mẫu | Tổng dự báo | Tổng thực tế | MAPE |
|---|---|---|---|---|
| 10/2026 (học 5 tháng 5–9, vì dữ liệu bắt đầu từ tháng 5) | 13 | 104.109 | 104.830 | **0,76%** |
| 11/2026 (học tháng 5–10) | 13 | 105.022 | 81.170 | 29,35% |

- Tháng 10 dự báo rất sát (sai số dưới 1%), vì dữ liệu thử bán đều qua các tháng.
- Tháng 11 thực tế thấp hơn dự báo khoảng 23%, vì dữ liệu thử chỉ có đến ngày 24/11 (24/30 ngày ≈ 80%). Sai số đến từ dữ liệu, không phải từ mô hình.
- Cũng vì vậy, dự báo **tháng 12/2026** (học tháng 6–11) có xu hướng âm, ví dụ áo thun Basic (MaSP 1) giảm khoảng 419 cái mỗi tháng, và tổng dự báo chỉ còn 89.472. Tháng 11 thiếu 6 ngày làm đường hồi quy chúc xuống.
- Bài học: trước khi tin vào dự báo cần kiểm tra chất lượng dữ liệu (tháng cuối có đủ ngày không). Cách sửa nằm ở mục 10: chuẩn hóa theo số ngày có dữ liệu, hoặc chỉ học các tháng đã đủ ngày.

### 9.4. Mô hình gợi ý: luật kết hợp (market basket analysis)

Mỗi hóa đơn là một "giỏ" gồm các **sản phẩm** (hai size của cùng một áo tính là một sản phẩm). Với hai sản phẩm A, B:

```
support(A→B)    = số HĐ có cả A và B / tổng số HĐ
confidence(A→B) = số HĐ có cả A và B / số HĐ có A          = P(B | A)
lift(A→B)       = confidence(A→B) / P(B)
```

Lift > 1 nghĩa là mua A làm **tăng** khả năng mua B so với ngẫu nhiên. Lift = 1 nghĩa là hai sản phẩm độc lập.

- **Huấn luyện** (`sp_AI_HuanLuyenGoiY @SoNgay, @SoHDToiThieu`): lấy hóa đơn trong `@SoNgay` ngày tính lùi từ hóa đơn mới nhất, đếm số hóa đơn của từng sản phẩm và của từng cặp (tự nối bảng tạm theo MaHD), chỉ giữ cặp xuất hiện trong ít nhất `@SoHDToiThieu` hóa đơn (lọc nhiễu). Mỗi lần huấn luyện ghi 1 dòng `AI_LanHuanLuyen` và các dòng `AI_LuatMuaCung` trong **một transaction**. Lịch sử các lần huấn luyện được giữ lại để so sánh.
- **Dùng** (`sp_Web_GoiYMuaCung @MaKH, @Top`): giỏ của khách là giỏ DANGMUA; giỏ trống thì lấy 5 hóa đơn gần nhất. Chỉ dùng luật có lift > 1 của lần huấn luyện mới nhất. Bỏ sản phẩm đã có trong giỏ, ngừng bán hoặc hết hàng. Mỗi sản phẩm gợi ý lấy luật mạnh nhất (độ tin cậy, rồi đến lift) và trả kèm lý do "Thường được mua cùng …". Thiếu thì bù bằng sản phẩm bán chạy (khách mới chưa mua gì cũng có gợi ý).
- **Tách huấn luyện và dùng:** quét 400.000 dòng chi tiết mất thời gian, còn đọc vài chục dòng luật thì gần như tức thì. Đây là cách làm thường gặp của hệ gợi ý: học định kỳ (offline), trả lời theo yêu cầu (online).

### 9.5. Nhúng vào hệ thống

| Thành phần | Vai trò | Quyền |
|---|---|---|
| Bảng `AI_LanHuanLuyen`, `AI_LuatMuaCung` | Lưu mô hình gợi ý đã học | Chỉ ghi qua procedure |
| F8 `fn_AI_DuBaoBanHang(@ThangDuBao, @SoThang)` | Inline function: chuỗi theo tháng + hồi quy, một dòng mỗi sản phẩm | Dùng bên trong procedure |
| `sp_AI_DuBaoNhapHang` | Dự báo + tồn + đề xuất nhập + số bán thật để đánh giá | `r_ThuKho`; `r_QuanLy` (quyền cả schema) |
| `sp_AI_HuanLuyenGoiY` | Huấn luyện luật mua cùng | `r_QuanLy` |
| `sp_Web_GoiYMuaCung` | Gợi ý cho một khách | `r_WebApp` |
| Trang giỏ hàng, `GET /api/goiy` | Khung "Có thể bạn cũng thích" | Khách đã đăng nhập |
| Tab "Dự báo & gợi ý (AI)", `GET /api/admin/ai/dubao`, `GET /api/admin/ai/luat`, `POST /api/admin/ai/huanluyen` | Bảng dự báo, MAPE, đề xuất nhập; xem và huấn luyện lại luật | Dự báo: quyền BAOCAO hoặc NHAPHANG. Luật: BAOCAO |

- **Ownership chaining:** file 09 `DENY SELECT` bảng HoaDon, GioHang, CT_GioHang với thủ kho, nhưng thủ kho vẫn chạy được `sp_AI_DuBaoNhapHang`, vì procedure, function và bảng cùng chủ `dbo`. Thủ kho chỉ thấy **số lượng** dự báo, không thấy doanh thu hay hóa đơn. Tương tự, website chỉ được EXECUTE `sp_Web_GoiYMuaCung` và không đọc được lịch sử mua của khách khác.
- Trang giỏ hàng coi gợi ý là phần phụ: nếu chưa chạy file 22 thì ẩn khung gợi ý, giỏ hàng và thanh toán vẫn hoạt động bình thường.

### 9.6. Kiểm thử (phần tự kiểm tra của file 22)

| STT | Kiểm tra | Kết quả |
|---|---|---|
| 1 | F8: tổng `TongBan` của mọi sản phẩm = tổng số lượng bán tính thẳng từ hóa đơn trong khung | Đạt |
| 2 | F8: tính lại hệ số b bằng công thức thứ hai b = Σ(t − t̄)(y − ȳ) / Σ(t − t̄)²; dự báo khớp F8 (lệch ≤ 1) với mọi sản phẩm | Đạt |
| 3 | F8: dự báo ≥ 0, số tháng học trong 1..6 | Đạt |
| 4 | `sp_AI_DuBaoNhapHang @SoThang = 1` bị chặn (lỗi 50804) | Đạt |
| 5 | `sp_AI_HuanLuyenGoiY @SoNgay = 3` bị chặn (lỗi 50801) | Đạt |
| 6 | Luật đối xứng: SoHDCung(A,B) = SoHDCung(B,A) và lift(A,B) = lift(B,A) | Đạt |
| 7 | Gợi ý cho KH3 (giỏ có áo thun Basic): 1–4 sản phẩm, không trùng món đã có trong giỏ | Đạt |
| 8 | Khách chưa mua gì: chỉ gợi ý sản phẩm bán chạy | Đạt |

**Kết quả huấn luyện lần 1** (365 ngày, luật có từ 20 HĐ): học từ 200.021 hóa đơn, được 46 luật, trong đó 36 luật có lift > 1. Các luật mạnh nhất:

| Nếu mua | Thì thường mua | Số HĐ chung | Độ tin cậy | Lift |
|---|---|---|---|---|
| Quần tây âu | Áo sơ mi Oxford | 9.525 | 50,0% | 3,50 |
| Áo sơ mi Oxford | Quần tây âu | 9.525 | 33,3% | 3,50 |
| Túi tote da | Quần jeans ống rộng | 9.524 | 49,9% | 3,50 |
| Quần jeans ống rộng | Túi tote da | 9.524 | 33,3% | 3,50 |
| Túi tote da | Áo polo Pique | 9.524 | 49,9% | 3,50 |

Các cặp này đúng là các mẫu chứa cặp sản phẩm x và x ± 11 mà file 08 ghép cố định (mục 9.2), nghĩa là thuật toán đã **tìm lại đúng mẫu mua cùng có sẵn** trong dữ liệu. Lift 3,5 nghĩa là khách mua quần tây âu có khả năng mua thêm áo sơ mi Oxford cao gấp 3,5 lần khách bất kỳ. Độ tin cậy hai chiều khác nhau (50% và 33%) vì số hóa đơn có quần tây âu ít hơn số hóa đơn có áo sơ mi Oxford, còn lift thì đối xứng.

Trên website, khách vừa mua quần tây âu (giỏ trống) được gợi ý Áo sơ mi Oxford và Quần short kaki ("Thường được mua cùng Quần tây âu"), cộng thêm 2 sản phẩm bán chạy cho đủ 4. Đo trên máy chạy thử: API gợi ý trả lời trong khoảng 0,2 giây; bảng dự báo khoảng 1,1–1,4 giây, vì phải quét 400.000 dòng chi tiết hóa đơn.

### 9.7. Hạn chế

- Hồi quy tuyến tính không bắt được mùa vụ (Tết, mùa hè, áo len mùa đông) và không biết tác động của khuyến mãi hay sale.
- Dự báo theo **mẫu** (cùng tên, thương hiệu), chưa chia theo màu/size. Đề xuất nhập là tổng của mẫu; thủ kho tự chia theo tỉ lệ bán của từng màu, size.
- Luật kết hợp chỉ xét **cặp** sản phẩm và gợi ý giống nhau cho mọi khách có cùng giỏ (chưa cá nhân hóa).
- Dữ liệu thử của file 08 sinh theo công thức, nên sai số và luật tìm được chỉ để minh họa, chưa phản ánh hành vi mua thật.

---

## 10. Hướng phát triển

**Phần AI**
- **Xử lý tháng thiếu dữ liệu:** quy số bán của mỗi tháng về theo số ngày có bán (hoặc bỏ tháng chưa đủ ngày) trước khi hồi quy, để tháng cuối bị cắt dở không kéo dự báo xuống như tháng 12/2026 ở mục 9.3.
- **Dự báo có mùa vụ** khi đủ dữ liệu từ 2 năm trở lên: Holt-Winters, SARIMA hoặc Prophet; thêm biến giải thích như khuyến mãi, đợt sale, ngày lễ, thời tiết; dự báo đến từng sản phẩm (màu/size).
- **Chạy mô hình phức tạp ngay trong SQL Server** bằng Machine Learning Services (`sp_execute_external_script` với Python/R), hoặc huấn luyện bằng ML.NET / Azure Machine Learning rồi chỉ ghi kết quả vào CSDL như cách làm hiện tại.
- **Gợi ý cá nhân hóa:** lọc cộng tác (collaborative filtering, matrix factorization) theo lịch sử từng khách; gợi ý theo nội dung (cùng danh mục, chất liệu, màu); dùng kiểu dữ liệu `VECTOR` của SQL Server 2025 để tìm sản phẩm tương tự bằng `VECTOR_DISTANCE`; FP-Growth để tìm bộ từ 3 sản phẩm trở lên.
- **Đo hiệu quả thật:** ghi lại lượt xem/bấm/mua từ khung gợi ý, so sánh A/B có và không có gợi ý (tỉ lệ chuyển đổi, giá trị đơn trung bình).
- **Tự động huấn luyện** hằng đêm (SQL Agent ở bản Standard, hoặc Task Scheduler như sao lưu ở file 10), và cảnh báo khi MAPE vượt ngưỡng.
- **Trợ lý tư vấn** bằng mô hình ngôn ngữ lớn: trả lời câu hỏi về size, chính sách đổi trả, tồn kho, lấy dữ liệu từ CSDL qua procedure chỉ đọc (RAG).

**Phần hệ thống**
- Thanh toán trực tuyến thật (VNPay, MoMo) với webhook xác nhận, thay cho mã giao dịch giả lập.
- Nhiều chi nhánh và nhiều kho: thêm bảng Kho, tồn theo (sản phẩm, kho), phiếu chuyển kho.
- Mỗi vai trò kết nối bằng login riêng của file 09 để CSDL tự chặn theo người dùng (hiện website dùng một kết nối và tự kiểm quyền).
- Kho dữ liệu (data warehouse, lược đồ hình sao) và báo cáo Power BI cho phân tích doanh thu, khách hàng.
- Sẵn sàng cao: Always On Availability Groups hoặc log shipping; sao lưu ra đám mây.
- Bảo mật: xác thực hai lớp, khóa tài khoản sau nhiều lần đăng nhập sai, SQL Server Audit, mã hóa dữ liệu cá nhân bằng TDE hoặc Always Encrypted.
- Ứng dụng di động dùng chung REST API hiện có.

---

## 11. Tài liệu tham khảo

1. Elmasri, R., & Navathe, S. B. (2016). *Fundamentals of Database Systems* (7th ed.). Pearson.
2. Silberschatz, A., Korth, H. F., & Sudarshan, S. (2019). *Database System Concepts* (7th ed.). McGraw-Hill.
3. Chen, P. P. (1976). The Entity-Relationship Model – Toward a Unified View of Data. *ACM Transactions on Database Systems, 1*(1), 9–36.
4. Codd, E. F. (1970). A Relational Model of Data for Large Shared Data Banks. *Communications of the ACM, 13*(6), 377–387.
5. Object Management Group. (2017). *OMG Unified Modeling Language (UML), Version 2.5.1*. https://www.omg.org/spec/UML/2.5.1
6. Fowler, M. (2003). *UML Distilled: A Brief Guide to the Standard Object Modeling Language* (3rd ed.). Addison-Wesley.
7. Agrawal, R., Imieliński, T., & Swami, A. (1993). Mining Association Rules between Sets of Items in Large Databases. *Proceedings of the ACM SIGMOD International Conference on Management of Data*, 207–216.
8. Agrawal, R., & Srikant, R. (1994). Fast Algorithms for Mining Association Rules. *Proceedings of the 20th International Conference on Very Large Data Bases (VLDB)*, 487–499.
9. Tan, P.-N., Steinbach, M., Karpatne, A., & Kumar, V. (2019). *Introduction to Data Mining* (2nd ed.). Pearson.
10. Hyndman, R. J., & Athanasopoulos, G. (2021). *Forecasting: Principles and Practice* (3rd ed.). OTexts. https://otexts.com/fpp3/
11. Turan, M. S., Barker, E., Burr, W., & Chen, L. (2010). *Recommendation for Password-Based Key Derivation, Part 1: Storage Applications* (NIST SP 800-132). National Institute of Standards and Technology.
12. Microsoft. *SQL Server technical documentation* (Transact-SQL, transaction isolation levels, ownership chains, backup and restore). https://learn.microsoft.com/sql/
13. Microsoft. *ASP.NET Core documentation*. https://learn.microsoft.com/aspnet/core/
14. Mã nguồn đồ án: https://github.com/TuyetNhi-dev/-Fashion-Shop
