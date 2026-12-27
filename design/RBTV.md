# Ràng buộc toàn vẹn (RBTV) của CSDL QLShopThoiTrang

Tài liệu này mô tả các RBTV của thiết kế hiện tại:
- SanPham là một màu × một size (đã bỏ BienThe);
- hóa đơn lập từ giỏ, HoaDon.MaGH 1–1 GioHang (đã bỏ CT_HoaDon);
- giỏ có các trạng thái DANGMUA, DANGLAP, DADATHANG, DABO;
- phiếu đổi trả gắn với giỏ của hóa đơn.

Các RBTV chia theo 7 loại của môn CSDL nâng cao. Mỗi RBTV đều có ca kiểm chứng trong `sql/24_RBTV.sql`. Mỗi ca chạy câu lệnh vi phạm trong transaction rồi ROLLBACK, và phải bị chặn đúng mã lỗi. Loại (6) còn có thêm truy vấn đối chiếu, phải ra 0 dòng lệch.

**Ký hiệu**
- `∀`: với mọi; `∃`: tồn tại; `⇒`: suy ra; `⇔`: khi và chỉ khi; `∧`: và; `∨`: hoặc.
- `t.A`: thuộc tính A của bộ t.

**Bảng tầm ảnh hưởng**
- `+`: thao tác có thể làm vi phạm RBTV, nên phải kiểm tra.
- `−`: thao tác không thể làm vi phạm.
- Cột Sửa ghi rõ những cột mà khi sửa có thể gây vi phạm.
- `(*)`: khóa chính là IDENTITY, không sửa được.

**Phần bổ sung khi lập tài liệu này** (đánh dấu ★ bên dưới)

| Đối tượng | File | Nội dung bổ sung |
|---|---|---|
| `CK_CT_GioHang_SoLuong` | 01 | `SoLuong BETWEEN 1 AND 20` (trước đây chỉ `> 0`) |
| `sp_ThemVaoGioHang` | 03 | lỗi 50084 khi quá 20 cái |
| TR2 `trg_CTPhieuNhap_TonKho` | 04 | lỗi 50118: giá nhập ≥ giá bán |
| TR3 `trg_SanPham_LichSuGia` | 04 | thêm `AFTER INSERT`; lỗi 50122: sản phẩm mới có tồn khác 0 |
| TR7 `trg_HoaDon_Huy` | 04 | lỗi 50114 cho cả NgayLap, KenhBan, MaKM, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc |
| TR19 `trg_PhieuDoiTra_KiemTra` (mới) | 04 | lỗi 50108, 50119, 50120, 50121 |
| TR17 `trg_PhieuNhap_CongNo` | 15 | thêm `AFTER INSERT`; lỗi 50505: tổng tiền phiếu nhập khác tổng chi tiết |

---

## Bảng tổng hợp

| Mã | Loại | Nội dung | Bảng liên quan | Cài đặt bằng |
|---|---|---|---|---|
| R1.1 | (1) Miền giá trị | Giá bán > 0 | SanPham | CHECK `CK_SanPham_GiaBan` |
| R1.2 | (1) | Tồn kho ≥ 0 | SanPham | CHECK `CK_SanPham_SoLuongTon` |
| R1.3 | (1) | 1 ≤ số lượng dòng giỏ ≤ 20 | CT_GioHang | CHECK `CK_CT_GioHang_SoLuong` ★, sp_ThemVaoGioHang 50084 ★ |
| R1.4 | (1) | Ngày bắt đầu < ngày kết thúc | KhuyenMai, Sale | CHECK `CK_KhuyenMai_ThoiHan`, `CK_Sale_ThoiHan` |
| R1.5 | (1) | Trạng thái giỏ thuộc 4 giá trị | GioHang | CHECK `CK_GioHang_TrangThai` |
| R2.1 | (2) Liên bộ | SKU không trùng | SanPham | UNIQUE `UQ_SanPham_SKU` |
| R2.2 | (2) | (TenSP, MaTH, MaMau, MaKichCo) không trùng | SanPham | UNIQUE `UQ_SanPham_Ten_TH_Mau_KichCo` |
| R2.3 | (2) | Mỗi khách tối đa 1 giỏ DANGMUA | GioHang | Filtered unique index `UQ_GioHang_MaKH_DangMua` |
| R2.4 | (2) | HoaDon.MaGH không trùng | HoaDon | UNIQUE `UQ_HoaDon_MaGH` |
| R3.1 | (3) Liên thuộc tính 1 quan hệ | ThanhTien = TongTienHang − GiamGiaKM − GiamGiaTV − DiemSuDung×1000 ≥ 0 | HoaDon | Cột tính toán PERSISTED, CHECK `CK_HoaDon_ThanhTien` |
| R3.2 | (3) | Khác tiền mặt ⇔ có mã giao dịch | HoaDon | CHECK `CK_HoaDon_MaGiaoDich` |
| R3.3 | (3) | Tại quầy ⇒ có thu ngân | HoaDon | CHECK `CK_HoaDon_TaiQuayCoThuNgan` |
| R3.4 | (3) | Phiếu đổi ⇒ không hoàn tiền | PhieuDoiTra | CHECK `CK_PhieuDoiTra_DoiKhongHoan` |
| R4.1 | (4) Tồn tại | Dòng giỏ → sản phẩm | CT_GioHang, SanPham | FK `FK_CT_GioHang_SanPham` |
| R4.2 | (4) | Hóa đơn → giỏ | HoaDon, GioHang | FK `FK_HoaDon_GioHang` |
| R4.3 | (4) | Phiếu đổi trả → giỏ | PhieuDoiTra, GioHang | FK `FK_PhieuDoiTra_GioHang` |
| R4.4 | (4) | Không xóa giỏ còn dòng | CT_GioHang, GioHang | FK `FK_CT_GioHang_GioHang` (NO ACTION) |
| R5.1 | (5) Liên thuộc tính liên quan hệ | Giá nhập < giá bán | CT_PhieuNhap, SanPham | sp_NhapHang 50024, TR2 50118 ★ |
| R5.2 | (5) | Giá sale < giá bán | CT_Sale, SanPham | TR11 50201 |
| R5.3 | (5) | Đổi trả trong 30 ngày kể từ ngày lập hóa đơn | PhieuDoiTra, HoaDon | sp_DoiTraHang 50037, TR19 50119 ★, TR7 50114 ★ |
| R5.4 | (5) | Đơn ONLINE phải có khách | HoaDon, GioHang | TR1 50113, TR7 50114 ★, TR10 50117 |
| R5.5 | (5) | Khách lẻ không có điểm, không giảm giá thành viên | HoaDon, GioHang | TR1 50113, TR7 50114 ★, TR10 50117 |
| R6.1 | (6) Thuộc tính tổng hợp | TongTienHang = Σ dòng giỏ | HoaDon, CT_GioHang | TR1 50112, TR7 50114, TR9 50115 |
| R6.2 | (6) | PhieuNhap.TongTien = Σ chi tiết | PhieuNhap, CT_PhieuNhap | TR2 tính, TR17 50505 ★ |
| R6.3 | (6) | Tồn = nhập − bán + trả − đổi ra ± kiểm kê | SanPham + 6 bảng chứng từ | TR1, TR2, TR5, TR7, TR14; TR3 50122 ★ |
| R6.4 | (6) | TongChiTieu = Σ mua − Σ hoàn | KhachHang, HoaDon, GioHang, PhieuDoiTra | sp_BanHang, sp_DoiTraHang, TR7 50111 |
| R6.5 | (6) | TongTienHoan = Σ chi tiết | PhieuDoiTra, CT_DoiTra | TR5 tính, TR6 50109, TR19 50121 ★ |
| R7.1 | (7) Do chu trình | Coupon đúng khách của giỏ của hóa đơn | Coupon, HoaDon, GioHang, KhachHang | TR12 50203, TR7, TR10 |
| R7.2 | (7) | Hàng trả nằm trong giỏ của phiếu | CT_DoiTra, PhieuDoiTra, GioHang, CT_GioHang | TR5 50104, TR6, TR19 50120 ★, TR9 |
| R7.3 | (7) | Dòng giỏ đã chốt không sửa được | CT_GioHang, GioHang, HoaDon | TR9 50115, TR7 |
| R7.4 | (7) | Phiếu đổi trả chỉ cho giỏ đã có hóa đơn chưa hủy | PhieuDoiTra, GioHang, HoaDon | TR19 50108 ★, TR5, TR7 50111 |

Kết quả chạy `sql/24_RBTV.sql`: xem cuối file, bảng `Mã RBTV | Loại | Nội dung | Bảng liên quan | Cài đặt bằng | Kết quả`.

---

## (1) Ràng buộc miền giá trị

### R1.1 Giá bán lớn hơn 0
- **Nội dung:** mọi sản phẩm có giá bán lớn hơn 0.
- **Hình thức:** ∀sp ∈ SanPham: sp.GiaBan > 0
- **Bối cảnh:** SanPham

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| SanPham | + | − | + (GiaBan) |

- **Cài đặt:** CHECK `CK_SanPham_GiaBan` (file 01). `sp_CapNhatGiaBan` báo 50051 dễ hiểu hơn.
- **Ca kiểm:** `UPDATE SanPham SET GiaBan = 0` → lỗi 547 `CK_SanPham_GiaBan`.

### R1.2 Tồn kho không âm
- **Nội dung:** số lượng tồn của mọi sản phẩm không âm.
- **Hình thức:** ∀sp ∈ SanPham: sp.SoLuongTon ≥ 0
- **Bối cảnh:** SanPham

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| SanPham | + | − | + (SoLuongTon) |

- **Cài đặt:**
  - CHECK `CK_SanPham_SoLuongTon` (file 01).
  - Các trigger trừ tồn có điều kiện và báo lỗi trước khi CHECK chặn: TR1 50101 (bán), TR2 50103 (sửa hoặc xóa phiếu nhập), TR5 50106 (đổi hàng).
- **Ca kiểm:** `UPDATE SanPham SET SoLuongTon = -1` → 547 `CK_SanPham_SoLuongTon`.

### R1.3 Số lượng một dòng giỏ từ 1 đến 20
- **Nội dung:** mỗi dòng giỏ (cũng là dòng hóa đơn) có số lượng từ 1 đến 20.
  - Số lượng 0 có nghĩa là xóa dòng, do `sp_ThemVaoGioHang` xử lý.
- **Hình thức:** ∀ct ∈ CT_GioHang: 1 ≤ ct.SoLuong ≤ 20
- **Bối cảnh:** CT_GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| CT_GioHang | + | − | + (SoLuong) |

- **Cài đặt:**
  - CHECK `CK_CT_GioHang_SoLuong` = `SoLuong BETWEEN 1 AND 20` ★ (file 01).
  - `sp_ThemVaoGioHang` báo 50084 ★ trước khi ghi.
- **Ca kiểm:** tạo giỏ DANGMUA mới rồi `INSERT CT_GioHang SoLuong = 21` → 547 `CK_CT_GioHang_SoLuong`.

### R1.4 Thời hạn khuyến mãi, đợt sale hợp lệ
- **Nội dung:** khuyến mãi và đợt sale đều bắt đầu trước khi kết thúc.
- **Hình thức:**
  - ∀km ∈ KhuyenMai: km.NgayBatDau < km.NgayKetThuc
  - ∀s ∈ Sale: s.NgayBatDau < s.NgayKetThuc
- **Bối cảnh:** KhuyenMai, Sale

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| KhuyenMai | + | − | + (NgayBatDau, NgayKetThuc) |
| Sale | + | − | + (NgayBatDau, NgayKetThuc) |

- **Cài đặt:** CHECK `CK_KhuyenMai_ThoiHan` (file 01), `CK_Sale_ThoiHan` (file 12).
- **Ca kiểm:** `UPDATE KhuyenMai SET NgayKetThuc = NgayBatDau` → 547 `CK_KhuyenMai_ThoiHan`.

### R1.5 Trạng thái giỏ hàng
- **Nội dung:** trạng thái giỏ chỉ nhận một trong bốn giá trị:
  - DANGMUA: khách đang chọn hàng trên web;
  - DANGLAP: thu ngân đang lập đơn tại quầy;
  - DADATHANG: đã thành hóa đơn;
  - DABO: khách bỏ giỏ.
- **Hình thức:** ∀g ∈ GioHang: g.TrangThai ∈ {DANGMUA, DANGLAP, DADATHANG, DABO}
- **Bối cảnh:** GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| GioHang | + | − | + (TrangThai) |

- **Cài đặt:** CHECK `CK_GioHang_TrangThai` (file 01).
- **Ca kiểm:** tạo giỏ mới rồi `UPDATE GioHang SET TrangThai = 'DAXOA'` → 547 `CK_GioHang_TrangThai`.

---

## (2) Ràng buộc liên bộ

### R2.1 SKU không trùng
- **Nội dung:** hai sản phẩm khác nhau có SKU khác nhau.
- **Hình thức:** ∀sp1, sp2 ∈ SanPham: sp1.MaSP ≠ sp2.MaSP ⇒ sp1.SKU ≠ sp2.SKU
- **Bối cảnh:** SanPham

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| SanPham | + | − | + (SKU) |

- **Cài đặt:** UNIQUE `UQ_SanPham_SKU` (file 01).
- **Ca kiểm:** đặt SKU của sản phẩm này bằng SKU của sản phẩm khác → 2627 `UQ_SanPham_SKU`.

### R2.2 Không trùng mẫu, màu, size
- **Nội dung:** không có hai sản phẩm cùng tên, cùng thương hiệu, cùng màu và cùng size (một sản phẩm là một màu × một size của một mẫu).
- **Hình thức:** ∀sp1, sp2 ∈ SanPham: sp1.MaSP ≠ sp2.MaSP ⇒ (sp1.TenSP, sp1.MaTH, sp1.MaMau, sp1.MaKichCo) ≠ (sp2.TenSP, sp2.MaTH, sp2.MaMau, sp2.MaKichCo)
- **Bối cảnh:** SanPham

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| SanPham | + | − | + (TenSP, MaTH, MaMau, MaKichCo) |

- **Cài đặt:** UNIQUE `UQ_SanPham_Ten_TH_Mau_KichCo` (file 01).
- **Ca kiểm:** đổi size của một sản phẩm sang size của sản phẩm cùng mẫu, cùng màu → 2627 `UQ_SanPham_Ten_TH_Mau_KichCo`.

### R2.3 Mỗi khách tối đa một giỏ đang mua
- **Nội dung:** một khách có nhiều nhất một giỏ ở trạng thái DANGMUA.
- **Hình thức:** ∀g1, g2 ∈ GioHang: g1.MaGH ≠ g2.MaGH ∧ g1.TrangThai = g2.TrangThai = 'DANGMUA' ⇒ g1.MaKH ≠ g2.MaKH
- **Bối cảnh:** GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| GioHang | + | − | + (MaKH, TrangThai) |

- **Cài đặt:** filtered unique index `UQ_GioHang_MaKH_DangMua ON GioHang(MaKH) WHERE TrangThai = 'DANGMUA'` (file 01).
- **Ca kiểm:** thêm giỏ DANGMUA thứ hai cho một khách đã có giỏ → 2601 `UQ_GioHang_MaKH_DangMua`.

### R2.4 Mỗi giỏ một hóa đơn
- **Nội dung:** một giỏ sinh nhiều nhất một hóa đơn.
- **Hình thức:** ∀hd1, hd2 ∈ HoaDon: hd1.MaHD ≠ hd2.MaHD ⇒ hd1.MaGH ≠ hd2.MaGH
- **Bối cảnh:** HoaDon

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (MaGH) |

- **Cài đặt:** UNIQUE `UQ_HoaDon_MaGH` (file 01). TR7 cũng cấm đổi MaGH (50114).
- **Ca kiểm:** thêm hóa đơn chép MaGH của một hóa đơn có sẵn → 2627 `UQ_HoaDon_MaGH`.

---

## (3) Ràng buộc liên thuộc tính trên một quan hệ

### R3.1 Thành tiền hóa đơn
- **Nội dung:** thành tiền bằng tổng tiền hàng trừ giảm giá khuyến mãi, trừ giảm giá thành viên, trừ điểm sử dụng × 1.000đ, và không âm.
- **Hình thức:** ∀hd ∈ HoaDon:
  - hd.ThanhTien = hd.TongTienHang − hd.GiamGiaKM − hd.GiamGiaTV − hd.DiemSuDung × 1000
  - ∧ hd.ThanhTien ≥ 0
- **Bối cảnh:** HoaDon

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung) |

- **Cài đặt:**
  - `ThanhTien` là cột tính toán PERSISTED, nên không ghi tay được (file 01).
  - CHECK `CK_HoaDon_ThanhTien` (≥ 0).
  - TR7 cấm sửa các cột tiền sau khi lập (50114).
- **Ca kiểm:** `UPDATE HoaDon SET GiamGiaTV = TongTienHang + 1` → 547 `CK_HoaDon_ThanhTien`.

### R3.2 Mã giao dịch theo phương thức thanh toán
- **Nội dung:** thanh toán khác tiền mặt (thẻ, chuyển khoản, ví điện tử) phải có mã giao dịch; tiền mặt thì không có.
- **Hình thức:** ∀hd ∈ HoaDon: hd.PhuongThuc ≠ 'TIENMAT' ⇔ hd.MaGiaoDich ≠ NULL
- **Bối cảnh:** HoaDon

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (PhuongThuc, MaGiaoDich) |

- **Cài đặt:** CHECK `CK_HoaDon_MaGiaoDich` (file 01). `sp_BanHang` báo 50018.
- **Ca kiểm:** đổi một hóa đơn tiền mặt sang `THE` mà không có mã giao dịch → 547 `CK_HoaDon_MaGiaoDich`.

### R3.3 Hóa đơn tại quầy có thu ngân
- **Nội dung:** hóa đơn bán tại quầy phải ghi nhân viên thu ngân.
- **Hình thức:** ∀hd ∈ HoaDon: hd.KenhBan = 'TAIQUAY' ⇒ hd.MaNV ≠ NULL
- **Bối cảnh:** HoaDon

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (KenhBan, MaNV) |

- **Cài đặt:** CHECK `CK_HoaDon_TaiQuayCoThuNgan` (file 01). `sp_BanHang` báo 50011.
- **Ca kiểm:** `UPDATE HoaDon SET MaNV = NULL` trên một hóa đơn TAIQUAY → 547 `CK_HoaDon_TaiQuayCoThuNgan`.

### R3.4 Phiếu đổi không hoàn tiền
- **Nội dung:** phiếu loại DOI (đổi sang hàng khác cùng giá) không có tiền hoàn.
- **Hình thức:** ∀p ∈ PhieuDoiTra: p.LoaiPhieu = 'DOI' ⇒ p.TongTienHoan = 0
- **Bối cảnh:** PhieuDoiTra

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| PhieuDoiTra | + | − | + (LoaiPhieu, TongTienHoan) |

- **Cài đặt:** CHECK `CK_PhieuDoiTra_DoiKhongHoan` (file 01). TR19 cấm đổi LoaiPhieu (50120).
- **Ca kiểm:** `UPDATE PhieuDoiTra SET TongTienHoan = 1000` trên phiếu DOI → 547 `CK_PhieuDoiTra_DoiKhongHoan`.

---

## (4) Ràng buộc tồn tại (khóa ngoại)

### R4.1 Dòng giỏ tham chiếu sản phẩm
- **Nội dung:** mỗi dòng giỏ thuộc về một sản phẩm có trong bảng SanPham.
- **Hình thức:** ∀ct ∈ CT_GioHang, ∃sp ∈ SanPham: ct.MaSP = sp.MaSP
- **Bối cảnh:** CT_GioHang, SanPham

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| CT_GioHang | + | − | + (MaSP) |
| SanPham | − | + | − (*) |

- **Cài đặt:** FK `FK_CT_GioHang_SanPham` (NO ACTION, file 01). Sản phẩm ngừng bán chỉ chuyển `TrangThai = 0`, không xóa.
- **Ca kiểm:** `INSERT CT_GioHang MaSP = -1` → 547 `FK_CT_GioHang_SanPham`.

### R4.2 Hóa đơn tham chiếu giỏ
- **Nội dung:** mỗi hóa đơn được lập từ một giỏ có thật.
- **Hình thức:** ∀hd ∈ HoaDon, ∃g ∈ GioHang: hd.MaGH = g.MaGH
- **Bối cảnh:** HoaDon, GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (MaGH) |
| GioHang | − | + | − (*) |

- **Cài đặt:** FK `FK_HoaDon_GioHang` (file 01).
- **Ca kiểm:** `INSERT HoaDon MaGH = -1` → 547 `FK_HoaDon_GioHang`.

### R4.3 Phiếu đổi trả tham chiếu giỏ
- **Nội dung:** mỗi phiếu đổi trả ghi một giỏ có thật (giỏ của hóa đơn được đổi trả).
- **Hình thức:** ∀p ∈ PhieuDoiTra, ∃g ∈ GioHang: p.MaGH = g.MaGH
- **Bối cảnh:** PhieuDoiTra, GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| PhieuDoiTra | + | − | + (MaGH) |
| GioHang | − | + | − (*) |

- **Cài đặt:** FK `FK_PhieuDoiTra_GioHang` (file 01).
- **Ca kiểm:** `INSERT PhieuDoiTra MaGH = -1` → 547 `FK_PhieuDoiTra_GioHang`.

### R4.4 Không xóa giỏ còn dòng hàng
- **Nội dung:** mỗi dòng giỏ thuộc về một giỏ có thật, nên không xóa được giỏ khi còn dòng.
- **Hình thức:** ∀ct ∈ CT_GioHang, ∃g ∈ GioHang: ct.MaGH = g.MaGH
- **Bối cảnh:** CT_GioHang, GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| CT_GioHang | + | − | + (MaGH) |
| GioHang | − | + | − (*) |

- **Cài đặt:** FK `FK_CT_GioHang_GioHang` với NO ACTION (file 01). Không dùng CASCADE, để xóa nhầm giỏ đã đặt hàng không làm mất dòng hóa đơn.
- **Ca kiểm:** tạo giỏ có một dòng rồi `DELETE GioHang` → 547 `FK_CT_GioHang_GioHang`.

Các khóa ngoại khác (KhachHang, NhanVien, NhaCungCap, Coupon, CT_Sale…) cài đặt như trên. Riêng `FK_CT_PhieuNhap_PhieuNhap` và `FK_CT_Sale_Sale` dùng ON DELETE CASCADE.

---

## (5) Ràng buộc liên thuộc tính liên quan hệ

### R5.1 Giá nhập thấp hơn giá bán
- **Nội dung:** khi nhập hàng, giá nhập phải thấp hơn giá bán của sản phẩm tại thời điểm nhập.
- **Hình thức:** ∀ct ∈ CT_PhieuNhap, ∀sp ∈ SanPham: ct.MaSP = sp.MaSP ⇒ ct.DonGiaNhap < sp.GiaBan (giá bán lúc ghi dòng nhập)
- **Bối cảnh:** CT_PhieuNhap, SanPham

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| CT_PhieuNhap | + | − | + (DonGiaNhap) |
| SanPham | − | − | − (GiaBan) |

- Giá nhập là chứng từ lịch sử. Hạ giá bán về sau (xả hàng) không làm sai phiếu nhập cũ, nên sửa `SanPham.GiaBan` ghi `−`. Giá bán cũ vẫn tra được trong LichSuGia.
- **Cài đặt:**
  - `sp_NhapHang` báo 50024.
  - TR2 `trg_CTPhieuNhap_TonKho` báo 50118 ★ khi thêm dòng, hoặc khi sửa DonGiaNhap mà giá mới ≥ giá bán. Đây là chốt chặn cho trường hợp ghi thẳng vào bảng, không qua procedure.
- **Ca kiểm:** `INSERT CT_PhieuNhap DonGiaNhap = GiaBan` → 50118.

### R5.2 Giá sale thấp hơn giá bán
- **Nội dung:** khi đưa sản phẩm vào đợt sale, giá sale phải thấp hơn giá bán hiện tại.
- **Hình thức:** ∀c ∈ CT_Sale, ∀sp ∈ SanPham: c.MaSP = sp.MaSP ⇒ c.GiaSale < sp.GiaBan (lúc ghi dòng sale)
- **Bối cảnh:** CT_Sale, SanPham

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| CT_Sale | + | − | + (GiaSale, MaSP) |
| SanPham | − | − | − (GiaBan) |

- Hạ giá bán xuống dưới giá sale không gây sai, vì lúc bán `sp_BanHang` và `fn_GiaBanHienTai` chỉ áp giá sale khi `GiaSale < GiaBan`. Do đó sửa `SanPham.GiaBan` ghi `−`.
- **Cài đặt:** TR11 `trg_CTSale_KiemTra` báo 50201 (file 12).
- **Ca kiểm:** `INSERT CT_Sale GiaSale = GiaBan` → 50201.

### R5.3 Đổi trả trong 30 ngày
- **Nội dung:** ngày đổi trả không trước ngày lập hóa đơn của giỏ, và cách ngày lập tối đa 30 ngày lịch (quy định QT14).
- **Hình thức:** ∀p ∈ PhieuDoiTra, ∀hd ∈ HoaDon: p.MaGH = hd.MaGH ⇒ hd.NgayLap ≤ p.NgayDoiTra ∧ DATEDIFF(DAY, hd.NgayLap, p.NgayDoiTra) ≤ 30
- **Bối cảnh:** PhieuDoiTra, HoaDon

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| PhieuDoiTra | + | − | + (NgayDoiTra, MaGH) |
| HoaDon | − | − | + (NgayLap, MaGH) |

- Thêm HoaDon ghi `−`: phiếu đổi trả chỉ lập được sau khi có hóa đơn (R7.4).
- **Cài đặt:**
  - `sp_DoiTraHang` báo 50037 và 50039.
  - TR19 `trg_PhieuDoiTra_KiemTra` báo 50119 ★ khi thêm hoặc sửa phiếu, và 50120 ★ khi đổi MaGH.
  - TR7 cấm sửa NgayLap và MaGH của hóa đơn (50114 ★).
- **Ca kiểm:** `INSERT PhieuDoiTra NgayDoiTra = NgayLap + 31 ngày` → 50119.

### R5.4 Đơn online phải có khách
- **Nội dung:** hóa đơn kênh ONLINE phải lập từ giỏ có khách hàng. Khách của hóa đơn là `GioHang.MaKH`.
- **Hình thức:** ∀hd ∈ HoaDon, ∀g ∈ GioHang: hd.MaGH = g.MaGH ∧ hd.KenhBan = 'ONLINE' ⇒ g.MaKH ≠ NULL
- **Bối cảnh:** HoaDon, GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (KenhBan, MaGH) |
| GioHang | − | − | + (MaKH) |

- Thêm GioHang ghi `−`: giỏ mới chưa có hóa đơn.
- **Cài đặt:**
  - TR1 `trg_HoaDon_ChotGio` báo 50113.
  - TR7 cấm sửa KenhBan ★ và MaGH (50114).
  - TR10 `trg_GioHang_TrangThai` cấm đổi khách của giỏ DADATHANG (50117).
  - `sp_BanHang` báo 50011.
- **Ca kiểm:** giỏ DANGLAP khách lẻ, 1 dòng đã chốt giá, `INSERT HoaDon KenhBan = 'ONLINE'` → 50113.

### R5.5 Khách lẻ không có điểm
- **Nội dung:** hóa đơn lập từ giỏ không có khách (khách lẻ) không dùng điểm, không tích điểm và không có giảm giá thành viên.
- **Hình thức:** ∀hd ∈ HoaDon, ∀g ∈ GioHang: hd.MaGH = g.MaGH ∧ g.MaKH = NULL ⇒ hd.DiemSuDung = 0 ∧ hd.DiemTichDuoc = 0 ∧ hd.GiamGiaTV = 0
- **Bối cảnh:** HoaDon, GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (DiemSuDung, DiemTichDuoc, GiamGiaTV, MaGH) |
| GioHang | − | − | + (MaKH) |

- **Cài đặt:**
  - TR1 báo 50113.
  - TR7 cấm sửa DiemSuDung, DiemTichDuoc, GiamGiaTV ★ và MaGH (50114).
  - TR10 báo 50117.
  - `sp_BanHang` báo 50016.
- **Ca kiểm:** `UPDATE HoaDon SET DiemTichDuoc = 5` trên hóa đơn khách lẻ → 50114.

---

## (6) Ràng buộc thuộc tính tổng hợp

Mỗi RBTV loại này có một truy vấn đối chiếu trong file 24, chạy trên toàn bộ dữ liệu, và phải ra 0 dòng lệch.

### R6.1 Tổng tiền hàng của hóa đơn
- **Nội dung:** tổng tiền hàng của hóa đơn bằng tổng thành tiền các dòng của giỏ sinh ra hóa đơn đó.
- **Hình thức:** ∀hd ∈ HoaDon: hd.TongTienHang = Σ { ct.ThanhTien | ct ∈ CT_GioHang ∧ ct.MaGH = hd.MaGH }
- **Bối cảnh:** HoaDon, CT_GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| HoaDon | + | − | + (TongTienHang, MaGH) |
| CT_GioHang | + | + | + (SoLuong, DonGia, MaGH, MaSP) |

- **Cài đặt:**
  - TR1 kiểm khi lập hóa đơn (50112), kể cả dòng chưa chốt DonGia.
  - TR7 cấm sửa TongTienHang và MaGH (50114).
  - TR9 `trg_CTGioHang_KhoaGio` cấm thêm, sửa, xóa dòng của giỏ đã có hóa đơn (50115).
- **Ca kiểm:** giỏ DANGLAP 1 dòng, `INSERT HoaDon TongTienHang = tổng dòng + 1000` → 50112.
- **Đối chiếu:**
```sql
SELECT COUNT(*) FROM HoaDon hd
LEFT JOIN (SELECT MaGH, SUM(ThanhTien) Tong FROM CT_GioHang GROUP BY MaGH) s ON s.MaGH = hd.MaGH
WHERE hd.TongTienHang <> ISNULL(s.Tong, 0);   -- 0
```

### R6.2 Tổng tiền phiếu nhập
- **Nội dung:** tổng tiền phiếu nhập bằng tổng số lượng × đơn giá nhập của các dòng.
- **Hình thức:** ∀pn ∈ PhieuNhap: pn.TongTien = Σ { ct.SoLuong × ct.DonGiaNhap | ct ∈ CT_PhieuNhap ∧ ct.MaPN = pn.MaPN }
- **Bối cảnh:** PhieuNhap, CT_PhieuNhap

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| PhieuNhap | + | − | + (TongTien) |
| CT_PhieuNhap | + | + | + (SoLuong, DonGiaNhap, MaPN) |

- **Cài đặt:**
  - TR2 tính lại TongTien sau mỗi thêm, sửa, xóa dòng.
  - TR17 `trg_PhieuNhap_CongNo` (file 15) cấm ghi TongTien khác tổng chi tiết, kể cả khi thêm phiếu (50505 ★).
- **Ca kiểm:** `UPDATE PhieuNhap SET TongTien = TongTien + 1000` → 50505.
- **Đối chiếu:**
```sql
SELECT COUNT(*) FROM PhieuNhap pn
LEFT JOIN (SELECT MaPN, SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaNhap) Tong
           FROM CT_PhieuNhap GROUP BY MaPN) s ON s.MaPN = pn.MaPN
WHERE pn.TongTien <> ISNULL(s.Tong, 0);   -- 0
```

### R6.3 Tồn kho khớp chứng từ
- **Nội dung:** tồn kho của mỗi sản phẩm bằng tổng các biến động:
  - cộng số lượng nhập;
  - trừ số lượng bán (hóa đơn HOANTHANH);
  - cộng hàng khách trả về;
  - trừ hàng đổi ra;
  - cộng chênh lệch của các phiếu kiểm kê đã chốt.
- **Hình thức:** ∀sp ∈ SanPham:
  - sp.SoLuongTon = Σ CT_PhieuNhap.SoLuong
  - − Σ { ct.SoLuong | ct ∈ CT_GioHang, ∃hd ∈ HoaDon: hd.MaGH = ct.MaGH ∧ hd.TrangThai = 'HOANTHANH' }
  - + Σ CT_DoiTra.SoLuong (theo MaSP)
  - − Σ CT_DoiTra.SoLuong (theo MaSPDoi)
  - + Σ { ck.ChenhLech | ck ∈ CT_KiemKe, ∃p ∈ PhieuKiemKe: p.MaPKK = ck.MaPKK ∧ p.TrangThai = 'DACHOT' }
- **Bối cảnh:** SanPham, CT_PhieuNhap, CT_GioHang, HoaDon, CT_DoiTra, CT_KiemKe, PhieuKiemKe

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| SanPham | + | − | + (SoLuongTon) |
| CT_PhieuNhap | + | + | + (SoLuong, MaSP) |
| CT_GioHang | + | + | + (SoLuong, MaSP) |
| HoaDon | + | + | + (TrangThai, MaGH) |
| CT_DoiTra | + | + | + (SoLuong, MaSP, MaSPDoi) |
| CT_KiemKe | + | + | + (SoLuongThucTe, SoLuongHeThong) |
| PhieuKiemKe | − | + | + (TrangThai) |

- **Cài đặt:**
  - TR1 trừ tồn khi lập hóa đơn. TR7 hoàn tồn khi hủy và cấm xóa hóa đơn.
  - TR2 cộng hoặc trừ tồn theo dòng nhập.
  - TR5 `trg_CTDoiTra_XuLy` cộng hàng trả, trừ hàng đổi ra. TR6 cấm sửa, xóa chi tiết đổi trả.
  - TR9 khóa dòng giỏ đã có hóa đơn.
  - `trg_PhieuKiemKe_Chot` cộng chênh lệch khi chốt. `trg_CTKiemKe_KhoaPhieu` khóa chi tiết của phiếu đã chốt.
  - TR3 cấm thêm sản phẩm có tồn khác 0 (50122 ★): tồn chỉ tăng qua phiếu nhập.
  - Phân quyền (file 09): thủ kho chỉ được sửa (TonToiThieu, TrangThai) của SanPham, thu ngân bị DENY UPDATE SanPham.
- **Ca kiểm:** `INSERT SanPham SoLuongTon = 5` (không có phiếu nhập) → 50122.
- **Đối chiếu:** truy vấn B1 của file 23 (chép vào R6.3 của file 24), phải ra 0 dòng.

### R6.4 Tổng chi tiêu của khách
- **Nội dung:** tổng chi tiêu của khách bằng tổng thành tiền các hóa đơn HOANTHANH lập từ giỏ của khách, trừ tổng tiền hoàn của các phiếu TRA trên các giỏ đó.
- **Hình thức:** ∀kh ∈ KhachHang:
  - kh.TongChiTieu = Σ { hd.ThanhTien | hd ∈ HoaDon, g ∈ GioHang: hd.MaGH = g.MaGH ∧ g.MaKH = kh.MaKH ∧ hd.TrangThai = 'HOANTHANH' }
  - − Σ { p.TongTienHoan | p ∈ PhieuDoiTra, g ∈ GioHang: p.MaGH = g.MaGH ∧ g.MaKH = kh.MaKH ∧ p.LoaiPhieu = 'TRA' }
- **Bối cảnh:** KhachHang, HoaDon, GioHang, PhieuDoiTra

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| KhachHang | + | − | + (TongChiTieu) |
| HoaDon | + | + | + (TrangThai, MaGH) |
| GioHang | − | − | + (MaKH) |
| PhieuDoiTra | + | + | + (TongTienHoan, MaGH, LoaiPhieu) |

- **Cài đặt:**
  - `sp_BanHang` cộng ThanhTien.
  - `sp_DoiTraHang` trừ tiền hoàn.
  - TR7 trừ khi hủy hóa đơn, cấm xóa hóa đơn, và cấm hủy hóa đơn đã có phiếu đổi trả (50111). Nếu không cấm, phần đã hoàn sẽ bị trừ hai lần.
  - TR10 cấm đổi khách của giỏ đã đặt (50117).
  - TR19 cấm sửa tiền hoàn, giỏ và loại phiếu (50120, 50121 ★).
  - TR4 chỉ xét lại hạng theo TongChiTieu.
- **Ca kiểm:** `UPDATE HoaDon SET TrangThai = 'DAHUY'` trên hóa đơn đã có phiếu đổi trả → 50111.
- **Đối chiếu:**
```sql
SELECT COUNT(*) FROM KhachHang kh
OUTER APPLY (SELECT SUM(hd.ThanhTien) Mua FROM HoaDon hd JOIN GioHang g ON g.MaGH = hd.MaGH
             WHERE g.MaKH = kh.MaKH AND hd.TrangThai = 'HOANTHANH') m
OUTER APPLY (SELECT SUM(p.TongTienHoan) Hoan FROM PhieuDoiTra p JOIN GioHang g ON g.MaGH = p.MaGH
             WHERE g.MaKH = kh.MaKH AND p.LoaiPhieu = 'TRA') h
WHERE kh.TongChiTieu <> ISNULL(m.Mua, 0) - ISNULL(h.Hoan, 0);   -- 0
```

### R6.5 Tiền hoàn của phiếu đổi trả
- **Nội dung:** tiền hoàn của phiếu bằng tổng số lượng × đơn giá hoàn của các dòng.
- **Hình thức:** ∀p ∈ PhieuDoiTra: p.TongTienHoan = Σ { d.SoLuong × d.DonGiaHoan | d ∈ CT_DoiTra ∧ d.MaPDT = p.MaPDT }
- **Bối cảnh:** PhieuDoiTra, CT_DoiTra

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| PhieuDoiTra | + | − | + (TongTienHoan) |
| CT_DoiTra | + | + | + (SoLuong, DonGiaHoan, MaPDT) |

- **Cài đặt:**
  - TR5 tính TongTienHoan khi thêm chi tiết.
  - TR6 `trg_CTDoiTra_KhongSuaXoa` cấm sửa, xóa chi tiết (50109).
  - TR19 cấm ghi TongTienHoan khác tổng chi tiết, kể cả khi thêm phiếu (50121 ★).
- **Ca kiểm:** `UPDATE PhieuDoiTra SET TongTienHoan = TongTienHoan + 1000` trên phiếu TRA → 50121.
- **Đối chiếu:**
```sql
SELECT COUNT(*) FROM PhieuDoiTra p
LEFT JOIN (SELECT MaPDT, SUM(CAST(SoLuong AS DECIMAL(14,0)) * DonGiaHoan) Tong
           FROM CT_DoiTra GROUP BY MaPDT) s ON s.MaPDT = p.MaPDT
WHERE p.TongTienHoan <> ISNULL(s.Tong, 0);   -- 0
```

---

## (7) Ràng buộc do chu trình

### R7.1 Coupon đúng khách (chu trình KhachHang – Coupon – HoaDon – GioHang – KhachHang)
- **Nội dung:** coupon đã dùng cho một hóa đơn thì khách được cấp coupon phải chính là khách sở hữu giỏ của hóa đơn đó.
- **Hình thức:** ∀c ∈ Coupon: c.MaHD ≠ NULL ⇒ ∃hd ∈ HoaDon, ∃g ∈ GioHang: hd.MaHD = c.MaHD ∧ g.MaGH = hd.MaGH ∧ g.MaKH = c.MaKH
- **Bối cảnh:** Coupon, HoaDon, GioHang, KhachHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| Coupon | + | − | + (MaHD, MaKH) |
| HoaDon | − | − | + (MaGH) |
| GioHang | − | − | + (MaKH) |
| KhachHang | − | − | − (*) |

- **Cài đặt:**
  - TR12 `trg_Coupon_KiemTra` báo 50203 (file 12). Coupon còn phải đúng khuyến mãi (50204).
  - TR7 cấm đổi MaGH của hóa đơn (50114).
  - TR10 cấm đổi khách của giỏ đã đặt (50117).
- **Ca kiểm:** gắn coupon chưa dùng của khách A vào hóa đơn không phải của A → 50203.

### R7.2 Hàng trả nằm trong giỏ của phiếu (chu trình PhieuDoiTra – GioHang – CT_GioHang – CT_DoiTra – PhieuDoiTra)
- **Nội dung:** mỗi món trên phiếu đổi trả phải là một dòng của giỏ ghi trên phiếu. Số lượng trả không vượt số đã mua (50105).
- **Hình thức:** ∀d ∈ CT_DoiTra, ∀p ∈ PhieuDoiTra: d.MaPDT = p.MaPDT ⇒ ∃ct ∈ CT_GioHang: ct.MaGH = p.MaGH ∧ ct.MaSP = d.MaSP
- **Bối cảnh:** CT_DoiTra, PhieuDoiTra, GioHang, CT_GioHang

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| CT_DoiTra | + | − | + (MaSP, MaPDT) |
| PhieuDoiTra | − | − | + (MaGH) |
| CT_GioHang | − | + | + (MaSP, MaGH) |
| GioHang | − | − | − (*) |

- **Cài đặt:**
  - TR5 báo 50104 (không có trong giỏ) và 50105 (vượt số đã mua).
  - TR6 cấm sửa chi tiết.
  - TR19 cấm đổi MaGH của phiếu (50120 ★).
  - TR9 cấm sửa, xóa dòng giỏ đã có hóa đơn.
- **Ca kiểm:** lập phiếu TRA hợp lệ, rồi `INSERT CT_DoiTra` với MaSP không có trong giỏ → 50104.

### R7.3 Dòng giỏ đã chốt không đổi (chu trình GioHang – HoaDon – CT_GioHang – GioHang)
- **Nội dung:** khi giỏ đã thành hóa đơn thì các dòng của giỏ (cũng là dòng hóa đơn) không được thêm, sửa, xóa.
- **Hình thức:** ∀ct ∈ CT_GioHang: (∃hd ∈ HoaDon: hd.MaGH = ct.MaGH) ⇒ ct giữ nguyên như lúc lập hd
- **Bối cảnh:** CT_GioHang, GioHang, HoaDon

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| CT_GioHang | + | + | + (SoLuong, DonGia, MaSP, MaGH) |
| HoaDon | − | + | + (MaGH) |
| GioHang | − | − | − (*) |

- **Cài đặt:**
  - TR9 `trg_CTGioHang_KhoaGio` báo 50115.
  - TR7 cấm xóa hóa đơn và đổi MaGH (50114).
  - Phân quyền: thu ngân bị DENY trên GioHang và CT_GioHang.
- **Ca kiểm:** `UPDATE CT_GioHang SET SoLuong = SoLuong + 1` trên dòng của giỏ đã có hóa đơn → 50115.

### R7.4 Phiếu đổi trả chỉ cho giỏ đã có hóa đơn (chu trình PhieuDoiTra – GioHang – HoaDon – GioHang)
- **Nội dung:** phiếu đổi trả chỉ lập cho giỏ đã thành hóa đơn, và hóa đơn đó chưa hủy. Hóa đơn đã có phiếu thì không hủy được.
- **Hình thức:** ∀p ∈ PhieuDoiTra, ∃hd ∈ HoaDon: hd.MaGH = p.MaGH ∧ hd.TrangThai = 'HOANTHANH'
- **Bối cảnh:** PhieuDoiTra, GioHang, HoaDon

| Bảng | Thêm | Xóa | Sửa |
|---|---|---|---|
| PhieuDoiTra | + | − | + (MaGH) |
| HoaDon | − | + | + (TrangThai, MaGH) |
| GioHang | − | − | − (*) |

- **Cài đặt:**
  - TR19 báo 50108 ★ khi thêm phiếu, và 50120 ★ khi đổi MaGH.
  - TR5 cũng báo 50108 khi thêm chi tiết.
  - TR7 cấm xóa hóa đơn (50114) và cấm hủy hóa đơn đã có phiếu (50111).
  - `sp_DoiTraHang` báo 50032.
- **Ca kiểm:** tạo giỏ DANGMUA mới rồi `INSERT PhieuDoiTra` cho giỏ đó → 50108.

---

## Giới hạn có chủ ý

- Giá nhập (R5.1) và giá sale (R5.2) chỉ kiểm lúc ghi chứng từ. Sửa giá bán về sau không bị chặn (xem lý do ở từng RBTV).
- Tài khoản dbo / r_Admin vẫn sửa thẳng được `SanPham.SoLuongTon` và `KhachHang.TongChiTieu`. Lý do:
  - kịch bản tranh chấp `07_TranhChap` và file 08 (nạp 200.000 hóa đơn) cần quyền này;
  - các role nghiệp vụ (thu ngân, thủ kho, web) đều không có quyền này (file 09).
- Thêm KhachHang với TongChiTieu khác 0 chỉ làm được bằng quyền Admin. Truy vấn đối chiếu R6.4 sẽ phát hiện nếu có.
- Hóa đơn ghi thẳng bằng INSERT (không qua `sp_BanHang`) không tự cộng TongChiTieu và điểm. Thu ngân và web bị DENY INSERT HoaDon nên chỉ đi qua procedure.
