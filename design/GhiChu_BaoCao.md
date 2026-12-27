# Ghi chú cập nhật báo cáo sau khi thiết kế lại CSDL (đợt 1 + 2)

File này liệt kê những chỗ trong `BaoCao_ThietKe_CSDL.md` phải sửa cho khớp script mới.
Phần lớn việc sửa làm ở đợt 4. Mỗi mục ghi file SQL làm nguồn để đối chiếu.

**Trạng thái (đợt 4):** đã áp dụng hết vào báo cáo và README; số liệu mục 3–9 lấy từ lần chạy sạch 01 → 23 sau đợt 3. Đã xóa `hinh/erd_0..erd_4`. Còn lại: vẽ lại sơ đồ lớp, tuần tự, hoạt động trong `hinh/`.

## 1. Bảng (mục 2): 19 bảng ở file 01, tổng 36 bảng

- **Bỏ** `BienThe` và `CT_HoaDon`. File 01 còn 19 bảng, trước đây là 21.
  Tổng cả 01..22 là 36 bảng, trước đây là 38.
- **SanPham** = một màu × một size, nghĩa là một dòng của BienThe cũ.
  - Có thêm các cột `SKU` (UNIQUE), `MaMau`, `MaKichCo`, `GiaBan`, `SoLuongTon`, `TonToiThieu`, `PhienBan` (ROWVERSION).
  - UNIQUE `(TenSP, MaTH, MaMau, MaKichCo)`.
  - MaSP mới = MaBT cũ, từ 1 đến 42.
- **Đổi MaBT thành MaSP** ở `LichSuGia`, `CT_PhieuNhap`, `CT_GioHang`, `CT_DoiTra`, `CT_Sale` (file 12) và `CT_KiemKe` (file 14).
  Trong `CT_DoiTra`, `MaBTDoi` đổi thành `MaSPDoi`.
- **HinhAnh** (file 12):
  - Bỏ cột `MaMau`. Mỗi ảnh thuộc một sản phẩm; các size cùng màu dùng chung file ảnh.
  - `UQ_HinhAnh_DuongDan` được thay bằng `UQ_HinhAnh_MaSP_DuongDan`.
  - Dữ liệu mẫu: 42 ảnh chính, 26 file khác nhau (`/images/sp005-m08.jpg`, ...).
- **HoaDon**:
  - Thêm `MaGH` (NOT NULL, FK tới GioHang, UNIQUE). Bỏ `MaKH`: khách lấy từ `GioHang.MaKH`.
  - Bỏ hai CHECK `CK_HoaDon_OnlineCoKhach` và `CK_HoaDon_KhachLe`, vì cần dữ liệu của bảng GioHang. Hai quy tắc này chuyển sang TR1, mã lỗi 50113.
- **GioHang**:
  - `MaKH` cho phép NULL (khách lẻ tại quầy). Bỏ `MaHD` và `UQ_GioHang_MaHD`.
  - CHECK mới `CK_GioHang_KhachLe`: `MaKH IS NOT NULL OR TrangThai IN ('DANGLAP','DADATHANG')`.
- **CT_GioHang**:
  - Thêm `DonGia` (NULL khi giỏ còn đang mua, được chốt lúc lập hóa đơn).
  - Thêm `ThanhTien AS SoLuong*DonGia PERSISTED`.
  - Thêm CHECK `DonGia > 0`.
  - Dòng hàng của hóa đơn chính là CT_GioHang của giỏ.
- **Mục 2.4, chuẩn hóa:** ghi rằng phụ thuộc TenSP → MaDM, MaTH, ChatLieu, DoiTuong, MoTa là phụ thuộc bắc cầu, nên bảng SanPham không đạt 3NF.
  - Nhóm chấp nhận điều này để theo yêu cầu "mỗi sản phẩm một mã" của thầy.
  - Cách sửa là tách thêm một bảng mẫu sản phẩm.
  - "Mẫu" = các dòng cùng `(TenSP, MaTH)`. Mã đại diện của mẫu = MaSP nhỏ nhất của nhóm.
    Cách tính này dùng chung ở F4, `vw_Web_SanPham.MaSPDaiDien`, `vw_Web_BanChay` và file 22.

## 2. Trạng thái giỏ: thêm DANGLAP

| Trạng thái | Nghĩa |
|---|---|
| DANGMUA | giỏ online đang mua (mỗi khách tối đa một giỏ, `UQ_GioHang_MaKH_DangMua`) |
| **DANGLAP** (mới) | giỏ tại quầy đang lập. Chỉ tồn tại trong transaction của `sp_BanHang`; COMMIT xong thì đã thành DADATHANG |
| DADATHANG | đã thành hóa đơn. Giỏ có hóa đơn ⇔ DADATHANG (TR1, TR10) |
| DABO | bỏ quá 7 ngày |

Quy tắc mới: mọi hóa đơn đều lập từ một giỏ.
- Bán tại quầy: `sp_BanHang` tạo giỏ DANGLAP → ghi dòng giỏ có DonGia → INSERT HoaDon → TR1 trừ tồn và chuyển giỏ sang DADATHANG. Tất cả trong một transaction.
- Đơn online: chốt DonGia trên các dòng của giỏ DANGMUA rồi lập hóa đơn.

## 3. Trigger (mục 4.3): 11 trigger ở file 04, tổng 19

| Số | Tên | Thay đổi |
|---|---|---|
| TR1 | `trg_HoaDon_ChotGio` (HoaDon AFTER INSERT) | **Mới**, thay `trg_CTHoaDon_TonKho`. Kiểm tra giỏ, DonGia, TongTienHang, khách lẻ/online; trừ tồn; chuyển giỏ sang DADATHANG |
| TR2 | `trg_CTPhieuNhap_TonKho` | Chỉ đổi cột MaBT thành MaSP |
| TR3 | `trg_SanPham_LichSuGia` | **Đổi tên** từ `trg_BienThe_LichSuGia`, trigger nằm trên SanPham |
| TR4 | `trg_KhachHang_XetHang` | Không đổi |
| TR5 | `trg_CTDoiTra_XuLy` | Hàng trả phải có trong CT_GioHang của giỏ; đổi hàng phải cùng TenSP + MaTH; không còn chặn "chỉ đơn online" |
| TR6 | `trg_CTDoiTra_KhongSuaXoa` | Không đổi |
| TR7 | `trg_HoaDon_Huy` (AFTER UPDATE, DELETE) | Hoàn tồn theo CT_GioHang; tìm khách qua GioHang; chặn đổi MaGH/TongTienHang; **DELETE bị chặn (50114) trừ khi phiên bật cờ** `EXEC sys.sp_set_session_context N'ChoPhepXoaHoaDon', 1` (chỉ dùng trong `07_TranhChap/9_DonDep.sql`; script tự tính lại tồn/điểm và tắt cờ) |
| TR8 | `trg_NhanVien_XoaMem` | Không đổi |
| TR9 | `trg_CTGioHang_KhoaGio` (CT_GioHang AFTER I/U/D) | **Mới**: giỏ đã thành hóa đơn thì không thêm, sửa, xóa dòng được |
| TR10 | `trg_GioHang_TrangThai` (GioHang AFTER I/U) | **Mới**: DADATHANG phải có hóa đơn, không rời DADATHANG, không đổi khách |
| TR11 | `trg_CTSale_KiemTra` (file 12) | **Đánh số lại** (cũ là TR9), dùng MaSP |
| TR12 | `trg_Coupon_KiemTra` (file 12) | **Đánh số lại** (cũ là TR10); khách của hóa đơn lấy qua GioHang |
| — | `trg_HinhAnh_KiemTra` (file 12) | **Bỏ** (HinhAnh không còn cột MaMau), mất mã lỗi 50206 |
| TR13 | `trg_GiaoHang_TrangThai` (file 13) | Đánh số lại (cũ TR12) |
| TR14, TR15 | `trg_PhieuKiemKe_Chot`, `trg_CTKiemKe_KhoaPhieu` (file 14) | Đánh số lại (cũ TR13, TR14) |
| TR16, TR17 | `trg_ThanhToanNCC_KiemTra`, `trg_PhieuNhap_CongNo` (file 15) | Đánh số lại (cũ TR15, TR16) |
| TR18 | `trg_PhieuThuChi_KiemTra` (file 16) | Đánh số lại (cũ TR17) |

## 4. Mã lỗi

**Mới (501xx, trigger file 04):**
- 50102: giỏ không ở DANGMUA/DANGLAP, giỏ trống, hoặc ngày lập trước ngày tạo giỏ (TR1)
- 50112: dòng giỏ chưa chốt DonGia, hoặc TongTienHang lệch SUM dòng giỏ (TR1)
- 50113: đơn online không có khách; khách lẻ có điểm hoặc giảm giá thành viên (TR1)
- 50114: xóa hóa đơn khi chưa bật cờ, đổi MaGH hoặc TongTienHang (TR7)
- 50115: thêm/sửa/xóa dòng của giỏ đã thành hóa đơn (TR9)
- 50116: giỏ rời DADATHANG, hoặc DADATHANG mà không có hóa đơn (TR10)
- 50117: đổi khách của giỏ đã thành hóa đơn (TR10)

**Đổi nghĩa:**
- 50010: thêm trường hợp truyền cả `@DanhSach` lẫn `@MaGH`, hoặc không truyền cái nào
- 50011: vế "online thiếu khách" đổi thành "online không có `@MaGH`". Khách lấy từ giỏ; giỏ online không có khách thì TR1 báo 50113.
- 50032: hóa đơn không tồn tại hoặc đã hủy. Bỏ vế "không có giỏ hàng (đơn tại quầy)", vì giờ mọi hóa đơn đều có giỏ.
- 50034: đổi sang sản phẩm khác TenSP hoặc khác thương hiệu. Trước đây là "khác sản phẩm", tức khác MaSP của mẫu cũ.
- 50090, 50091: giờ `sp_BanHang` cũng báo khi nhận `@MaGH` (giỏ không DANGMUA / không phải của khách; giỏ trống)
- 50107: thêm trường hợp phiếu DOI sang sản phẩm khác tên/thương hiệu
- 50108: giỏ của phiếu không có hóa đơn, hoặc hóa đơn đã hủy. Trước đây chỉ có "hóa đơn gốc đã hủy", tìm qua GioHang.MaHD.

**Bỏ:** 50206 (trigger ảnh theo màu).

## 5. Procedure (mục 4.2): tham số mới

- `sp_BanHang`:
  - Thêm tham số cuối `@MaGH INT = NULL`. Truyền `@DanhSach` khi bán tại quầy, truyền `@MaGH` khi đơn online. Truyền cả hai, hoặc không truyền cái nào, thì báo 50010.
  - Khi có `@MaGH`, khách lấy từ giỏ.
- `sp_CapNhatGiaBan(@MaSP, @GiaMoi = NULL, @PhanTram = NULL)`. Chỉ được truyền một trong hai giá trị:
  - `@GiaMoi`: đổi giá một sản phẩm.
  - `@PhanTram`: đổi giá cả mẫu (mọi dòng cùng TenSP + MaTH).
  - Mã lỗi 50050, 50051, 50052.
- `sp_ThemVaoGioHang(@MaKH, @MaSP, @SoLuong)`: trước đây là `@MaBT`.
- `sp_ThanhToanGioHang`: khóa giỏ rồi gọi `sp_BanHang @MaGH = ..., @KenhBan = 'ONLINE'`.
- Kiểu bảng:
  - `KieuDanhSachHang(MaSP, SoLuong)`
  - `KieuDanhSachNhap(MaSP, SoLuong, DonGiaNhap)`
  - `KieuDanhSachDoiTra(MaSP, SoLuong, MaSPDoi)`

## 6. View, hàm, web

- `vw_TonKho`: bỏ MaBT. Một dòng là một sản phẩm, có `MaSP, SKU, ..., DangKinhDoanh`.
- `vw_ChiTietHoaDon`: nối HoaDon → GioHang → CT_GioHang → SanPham, có thêm `MaGH`, `MaKH`.
- `fn_TongTonKhoSanPham(@MaSP)`: cộng tồn của cả mẫu.
- `fn_TopSanPhamBanChay`: gộp theo mẫu, MaSP = mã đại diện.
- `fn_GiaBanHienTai` (file 12): trả `MaSP`, trước đây là `MaBT`.
- `vw_Web_SanPham` (file 11): có cột mới `MaSPDaiDien` để web gom màu/size thành một thẻ; ảnh lấy theo MaSP.
- `sp_Web_DonHangCuaToi`, `sp_Web_ChiTietDonHang`: khách lấy qua GioHang.
- `vw_Web_BanChay` (file 18): `MaSP` = mã đại diện của mẫu.
- File 22 (AI): dự báo, luật mua cùng và gợi ý đều tính theo mẫu và lưu mã đại diện.
- `vw_SoQuy` (file 16): khoản hoàn tiền lấy số hóa đơn qua `HoaDon.MaGH`.

## 7. Phân quyền (file 09)

- r_ThuNgan:
  - SELECT SanPham.
  - DENY UPDATE SanPham.
  - DENY INSERT/UPDATE/DELETE trên HoaDon, GioHang, CT_GioHang (giỏ tại quầy chỉ do sp_BanHang tạo).
  - Thêm ca kiểm thử: thu ngân UPDATE thẳng CT_GioHang thì bị chặn.
- r_ThuKho:
  - SELECT, INSERT SanPham.
  - UPDATE mức cột (TonToiThieu, TrangThai).
  - DENY SELECT HoaDon, GioHang, CT_GioHang, KhachHang.

## 8. Index (mục 6, file 08)

- Đổi các index:
  - `IX_HoaDon_MaKH_NgayLap` → `IX_GioHang_MaKH` + `IX_HoaDon_MaGH_Phu (MaGH) INCLUDE (NgayLap, ThanhTien, TrangThai)`
  - `IX_CTHoaDon_MaBT` → `IX_CTGioHang_MaSP`
  - `IX_CTPhieuNhap_MaBT` → `IX_CTPhieuNhap_MaSP`
  - `IX_LichSuGia_MaBT_NgayThayDoi` → `IX_LichSuGia_MaSP_NgayThayDoi`
  - Bỏ `IX_BienThe_MaSP`.
- Số index file 23 kiểm: 8 IX_ + 8 filtered unique = 16 (bỏ `UQ_GioHang_MaHD`).
- Q1 (lịch sử mua của một khách) giờ phải nối GioHang → HoaDon.
  - Sau khi tạo index vẫn còn một toán tử Sort nhỏ (100 dòng), vì cột lọc (MaKH) và cột sắp xếp (NgayLap) nằm ở hai bảng.
  - Mỗi hóa đơn là một lần seek vào HoaDon. Logical reads chỉ giảm 2.032 → 333, khoảng 6 lần; Q2 và Q3 giảm hơn 10 lần.
  - Báo cáo nên ghi đây là cái giá của việc bỏ HoaDon.MaKH.
  - Tự kiểm tra của 08 không còn đòi "không Sort" cho Q1, và mốc của Q1 hạ xuống 5 lần (Q2, Q3 vẫn 10 lần).
- Sửa một lỗi có từ bản cũ: Q1 đo trên "khách thử tải đầu tiên" (MaKH 13).
  - Theo công thức sinh dữ liệu, mọi hóa đơn gán cho khách này đều là khách lẻ, nên khách có 0 hóa đơn. Vì vậy số đo Q1 trong báo cáo cũ đo một khách không có hóa đơn nào.
  - Giờ Q1 lấy khách thử tải đầu tiên có hóa đơn (MaKH 14, 100 hóa đơn).
- Số đo lần chạy đợt 2 (đọc lần 2, có cache):

  | Truy vấn | Trước | Sau |
  |---|---|---|
  | Q1 | 2.032 reads | 333 reads |
  | Q2 | 3.043 reads | 161 reads |
  | Q3 | 2.936 reads | 36 reads |
- Q3 = các dòng hàng đã bán của sản phẩm 19 (CT_GioHang).
- Dữ liệu thử tải: 200.000 hóa đơn, mỗi hóa đơn một giỏ DADATHANG.
  - Lúc nạp tắt TR1, TR2, TR10 rồi bật lại.
  - Kết quả: 200.028 giỏ, 400.053 dòng CT_GioHang.
- Đợt 4 chạy lại các truy vấn mục 6 để lấy số logical reads và plan mới.

## 9. Kiểm thử

- File 06 có 16 ca. Các ca mới hoặc đã đổi:
  - 6b: trả hàng của hóa đơn tại quầy HĐ23 thành công. Trước đây ca này bị chặn vì "chỉ đơn online".
  - 13: sửa dòng giỏ của HĐ22 → 50115.
  - 14: đưa giỏ về DANGMUA → 50116.
  - 15: DELETE HĐ22 khi chưa bật cờ → 50114.
  - 16: bật cờ thì xóa được (ROLLBACK); tắt cờ thì xóa HĐ21 bị chặn 50114.
- File 12 có thêm ca: một sản phẩm hai lần cùng đường dẫn ảnh → 2627.
- File 23 có thêm D18 (TR9, 50115) và D19 (TR7, 50114). B10 đổi thành "Giỏ có hóa đơn ⇔ DADATHANG, không còn giỏ DANGLAP"; B3 kiểm tra thêm "dòng giỏ đã chốt DonGia".
- `07_TranhChap/9_DonDep.sql` xóa theo thứ tự: bật cờ → xóa HoaDon → tắt cờ → xóa CT_GioHang → xóa GioHang. Giỏ demo là MaGH > 28.
- Số liệu mẫu sau file 05: 42 sản phẩm (13 mẫu), 28 giỏ, 53 dòng giỏ, 23 hóa đơn (3 của khách lẻ), 10 phiếu đổi trả.
  Hóa đơn tiếp theo là MaHD 24, giỏ tiếp theo là MaGH 29.

## 10. ERD

- Báo cáo dùng `ERD_QLShopThoiTrang_v3`. Xóa `hinh/erd_0..erd_4` ở đợt 4.
- **Chưa tìm thấy** `ERD_QLShopThoiTrang_v3.png` và `.drawio` ở thư mục gốc lúc làm đợt 2.
  Thư mục gốc chỉ có `ERD_QLShopThoiTrang.png` cũ (đã xóa ở đợt 4).

## 11. Ràng buộc toàn vẹn (file 24, `design/RBTV.md`)

- Thêm mục 2.5 (pointer sang `design/RBTV.md`) và dòng `24_RBTV.sql` trong danh sách file.
- Bổ sung để mọi RBTV đều có chốt chặn ở mức dữ liệu:
  - file 01: `CK_CT_GioHang_SoLuong` thành `SoLuong BETWEEN 1 AND 20`; file 03: `sp_ThemVaoGioHang` báo 50084.
  - TR2: 50118 giá nhập ≥ giá bán.
  - TR3: thêm AFTER INSERT, 50122 sản phẩm mới có tồn khác 0.
  - TR7: 50114 cho cả NgayLap, KenhBan, MaKM, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc.
  - TR19 `trg_PhieuDoiTra_KiemTra` (mới, file 04): 50108, 50119, 50120, 50121.
  - TR17 (file 15): thêm AFTER INSERT, 50505 TongTien khác tổng chi tiết.
- File 23: kiểm thêm TR19 (91 ca); ca D6 lập phiếu với ngày đổi trả = ngày mua để qua TR19.
- Mục 4.3 của báo cáo: 11 trigger, thêm dòng TR19 và mã lỗi 50118–50122; mục 4.9 thêm 50505.
- Kết quả chạy (dựng lại 01 → 24): 24 ra 31/31 Đạt; 23 ra 90 Đạt, 0 SAI, 1 Bỏ qua (D16, chưa có tài khoản web).
- Ca Q1 của file 08 đo 1.577 → 333 reads (mốc 5 lần) nên SAI; bản HEAD chưa sửa cũng ra đúng số này, không do thay đổi ở trên.
  Số 2.032 ở mục 8 trên đây là của lần đo trước.
