# Đồ thị quan hệ của CSDL QLShopThoiTrang

Tài liệu này dựng đồ thị quan hệ theo 7 bước trong hướng dẫn tiểu luận môn CSDL nâng cao (ví dụ thời khóa biểu), trên thiết kế hiện tại:
- SanPham là một màu × một size;
- hóa đơn lập từ giỏ, HoaDon.MaGH 1–1 GioHang;
- phiếu đổi trả gắn với giỏ.

Đồ thị dùng **15 bảng lõi** của nghiệp vụ bán hàng, nhập hàng và đổi trả: SanPham, DanhMuc, MauSac, KichCo, KhachHang, GioHang, CT_GioHang, HoaDon, KhuyenMai, NhanVien, PhieuNhap, CT_PhieuNhap, NhaCungCap, PhieuDoiTra, CT_DoiTra.

Các bảng phụ trợ (ThuongHieu, HangThanhVien, VaiTro, Sale, Coupon, GiaoHang, kiểm kê, thu chi, AI…) nằm ngoài đồ thị.

- Hình: `hinh/dothi_quanhe.png` (bản vẽ gốc `hinh/dothi_quanhe.drawio`).
- SQL các con đường: `sql/25_DoThiQuanHe.sql`. File chỉ có SELECT; kết quả mẫu bên dưới chạy trên dữ liệu của file 05.

**Quy ước**
- Khóa chính được gạch chân (<u>Ma…</u>).
- Thuộc tính bị xóa ở bước mịn hóa được gạch ngang (~~Ma…~~).
- "a → b" là cung có hướng từ nút có khóa ngoại a đến nút được tham chiếu b.
- **Thuộc tính trùng tên nhưng khác nghĩa được xem là khác nhau.** Ví dụ: HoTen, SoDienThoai, Email, DiaChi, NgaySinh, GioiTinh của khách và của nhân viên; TrangThai, NgayTao, SoLuong ở nhiều bảng. Như vậy mỗi tên thuộc tính chỉ có một nghĩa trong cả lược đồ.

![Đồ thị quan hệ](../hinh/dothi_quanhe.png)

---

## B1. Phân rã đồng nhất

Trong ví dụ của thầy, MONHOC(<u>MMON</u>, …) và NHOM_HOC_PHAN(<u>MMON</u>, MA_NHOM_HP, HK) có **cùng khóa** MMON, nên được gom thành một quan hệ. Ta xét các cặp có khóa tương đương (quan hệ 1–1) trong 15 bảng:

| Cặp | Liên hệ | Gộp? | Lý do |
|---|---|---|---|
| GioHang – HoaDon | HoaDon.MaGH là khóa ứng viên (UNIQUE), nên mỗi hóa đơn ứng với đúng một giỏ | **Giữ riêng** | Thực chất là 1 – 0..1, không phải 1–1. Giỏ DANGMUA, DABO (và DANGLAP trong lúc lập) chưa có hóa đơn. Nếu gộp, 13 thuộc tính của hóa đơn (NgayLap, MaNV, KenhBan, tiền, điểm, thanh toán…) sẽ NULL cho mọi giỏ chưa đặt, và vòng đời giỏ (thêm, sửa dòng) lẫn với chứng từ hóa đơn (không được sửa, xóa). Khóa chính của hai bảng cũng khác nhau (MaHD và MaGH) |
| KhachHang – GioHang | Một khách có nhiều giỏ (mỗi lần mua một giỏ, tối đa 1 giỏ DANGMUA) | Không xét | Quan hệ 1–n |
| GioHang – PhieuDoiTra | Một giỏ (hóa đơn) có thể có nhiều phiếu đổi trả | Không xét | Quan hệ 1–n |
| Các cặp còn lại | Không có hai quan hệ nào cùng khóa | — | — |

**Kết quả:** Cd = C, gồm 15 quan hệ, không gộp quan hệ nào.

---

## B2. Tạo nút

| Nút | Lược đồ quan hệ |
|---|---|
| 1 | SanPham(<u>MaSP</u>, SKU, TenSP, MaDM, MaTH, MaMau, MaKichCo, ChatLieu, DoiTuong, MoTa, GiaBan, SoLuongTon, TonToiThieu, TrangThai, NgayTao, PhienBan) |
| 2 | DanhMuc(<u>MaDM</u>, TenDM, MaDMCha) |
| 3 | MauSac(<u>MaMau</u>, TenMau, MaHex) |
| 4 | KichCo(<u>MaKichCo</u>, TenKichCo, ThuTu) |
| 5 | KhachHang(<u>MaKH</u>, HoTen, SoDienThoai, Email, NgaySinh, GioiTinh, DiaChi, DiemTichLuy, TongChiTieu, MaHang, NgayDangKy) |
| 6 | GioHang(<u>MaGH</u>, MaKH, NgayTao, NgayCapNhat, TrangThai) |
| 7 | CT_GioHang(<u>MaGH</u>, <u>MaSP</u>, SoLuong, DonGia, ThanhTien, NgayThem) |
| 8 | HoaDon(<u>MaHD</u>, NgayLap, MaGH, MaNV, KenhBan, MaKM, TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc, ThanhTien, TrangThai, PhuongThuc, MaGiaoDich) |
| 9 | KhuyenMai(<u>MaKM</u>, MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa, NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai) |
| 10 | NhanVien(<u>MaNV</u>, HoTen, NgaySinh, GioiTinh, SoDienThoai, Email, TenDangNhap, NgayVaoLam, LuongCoBan, MaVaiTro, TrangThai) |
| 11 | PhieuNhap(<u>MaPN</u>, MaNCC, MaNV, NgayNhap, TongTien, GhiChu) |
| 12 | CT_PhieuNhap(<u>MaPN</u>, <u>MaSP</u>, SoLuong, DonGiaNhap) |
| 13 | NhaCungCap(<u>MaNCC</u>, TenNCC, SoDienThoai, Email, DiaChi, MaSoThue) |
| 14 | PhieuDoiTra(<u>MaPDT</u>, MaGH, MaNV, NgayDoiTra, LoaiPhieu, LyDo, TongTienHoan) |
| 15 | CT_DoiTra(<u>MaPDT</u>, <u>MaSP</u>, SoLuong, DonGiaHoan, MaSPDoi) |

---

## B3. Nút bản lề

Qij là tập thuộc tính chung của nút i và nút j. Các Qij khác rỗng:

| Qij | Thuộc tính chung | Là khóa của nút |
|---|---|---|
| Q1,2 | {MaDM} | 2 |
| Q1,3 | {MaMau} | 3 |
| Q1,4 | {MaKichCo} | 4 |
| Q1,7; Q1,12; Q1,15; Q7,12; Q7,15; Q12,15 | {MaSP} | 1 |
| Q5,6 | {MaKH} | 5 |
| Q6,7; Q6,8; Q6,14; Q7,8; Q7,14 | {MaGH} | 6 |
| Q8,9 | {MaKM} | 9 |
| Q8,10; Q8,11; Q10,11; Q10,14; Q11,14 | {MaNV} | 10 |
| Q8,14 | {MaGH, MaNV} | khóa nút 6 ∪ khóa nút 10 |
| Q11,12 | {MaPN} | 11 |
| Q11,13 | {MaNCC} | 13 |
| Q14,15 | {MaPDT} | 14 |
| Q2,2 (tự tham chiếu) | MaDMCha cùng miền với MaDM | 2 |

- Mọi Qij đều là khóa của một nút trong đồ thị, nên **không phát sinh nút bản lề từ Qij**.
- Riêng Q8,14 = {MaGH, MaNV} là hợp của khóa hai nút 6 và 10. Liên hệ giữa 8 và 14 đã đi qua các cung 8 → 6, 14 → 6 và 8 → 10, 14 → 10, nên không cần nút bản lề riêng.
- Nhờ có các bảng danh mục DanhMuc, MauSac, KichCo trong đồ thị, các khóa ngoại của SanPham đều có nút đích.

Ba khóa ngoại trỏ tới bảng nằm ngoài 15 bảng lõi (ThuongHieu, HangThanhVien, VaiTro) **không phải khóa của nút nào trong đồ thị**. Theo hướng dẫn, ta tạo nút bản lề cho chúng:

| Nút bản lề | Thuộc tính | Nút có thuộc tính này |
|---|---|---|
| 16 | (MaTH) | 1 SanPham |
| 17 | (MaHang) | 5 KhachHang |
| 18 | (MaVaiTro) | 10 NhanVien |

---

## B4. Tạo cung có hướng

Cung đi từ nút có khóa ngoại đến nút được tham chiếu (hoặc đến nút bản lề):

| Cung | Thuộc tính | Ý nghĩa |
|---|---|---|
| 1 → 2 | MaDM | sản phẩm thuộc danh mục |
| 1 → 3 | MaMau | sản phẩm có màu |
| 1 → 4 | MaKichCo | sản phẩm có size |
| 1 → 16 | MaTH | sản phẩm thuộc thương hiệu (nút bản lề) |
| 2 → 2 | MaDMCha | danh mục con thuộc danh mục cha (cung khuyên) |
| 5 → 17 | MaHang | khách thuộc hạng thành viên (nút bản lề) |
| 6 → 5 | MaKH | giỏ của khách (NULL với khách lẻ tại quầy) |
| 7 → 6 | MaGH | dòng thuộc giỏ |
| 7 → 1 | MaSP | dòng là sản phẩm |
| 8 → 6 | MaGH | hóa đơn lập từ giỏ (1 – 0..1) |
| 8 → 9 | MaKM | hóa đơn dùng khuyến mãi |
| 8 → 10 | MaNV | thu ngân lập hóa đơn (NULL với đơn online) |
| 10 → 18 | MaVaiTro | nhân viên có vai trò (nút bản lề) |
| 11 → 13 | MaNCC | phiếu nhập của nhà cung cấp |
| 11 → 10 | MaNV | thủ kho lập phiếu nhập |
| 12 → 11 | MaPN | dòng thuộc phiếu nhập |
| 12 → 1 | MaSP | dòng nhập sản phẩm |
| 14 → 6 | MaGH | phiếu đổi trả của giỏ (của hóa đơn) |
| 14 → 10 | MaNV | nhân viên xử lý đổi trả |
| 15 → 14 | MaPDT | dòng thuộc phiếu đổi trả |
| 15 → 1 | MaSP, MaSPDoi | hàng khách mang lại; hàng đổi sang |

---

## B5. Hủy nút bản lề thừa

Nút bản lề chỉ giữ lại khi có từ 2 nút đến trở lên. Trong ví dụ của thầy, nút 10 (MLOP) có nút 1 và 5 cùng đến, nút 11 (MA_NHOM_HP) có nút 3 và 9 cùng đến.

| Nút bản lề | Nút đến | Quyết định |
|---|---|---|
| 16 (MaTH) | chỉ 1 | **Hủy** cùng cung 1 → 16 |
| 17 (MaHang) | chỉ 5 | **Hủy** cùng cung 5 → 17 |
| 18 (MaVaiTro) | chỉ 10 | **Hủy** cùng cung 10 → 18 |

Sau khi hủy, MaTH, MaHang, MaVaiTro trở lại là thuộc tính thường của nút 1, 5, 10. Trên hình, ba nút và ba cung này tô vàng.

---

## B6. Mịn hóa các quan hệ nút

Ở mỗi nút i, xóa các thuộc tính khóa ngoại **không tham gia khóa** mà là khóa của nút j, khi cung i → j đã thể hiện liên hệ đó.

| Nút | Lược đồ sau mịn hóa | Đã xóa |
|---|---|---|
| 1 | SanPham(<u>MaSP</u>, SKU, TenSP, ~~MaDM~~, MaTH, ~~MaMau~~, ~~MaKichCo~~, ChatLieu, DoiTuong, MoTa, GiaBan, SoLuongTon, TonToiThieu, TrangThai, NgayTao, PhienBan) | MaDM, MaMau, MaKichCo |
| 6 | GioHang(<u>MaGH</u>, ~~MaKH~~, NgayTao, NgayCapNhat, TrangThai) | MaKH |
| 8 | HoaDon(<u>MaHD</u>, NgayLap, ~~MaGH~~, ~~MaNV~~, KenhBan, ~~MaKM~~, TongTienHang, GiamGiaKM, GiamGiaTV, DiemSuDung, DiemTichDuoc, ThanhTien, TrangThai, PhuongThuc, MaGiaoDich) | MaGH, MaNV, MaKM |
| 11 | PhieuNhap(<u>MaPN</u>, ~~MaNCC~~, ~~MaNV~~, NgayNhap, TongTien, GhiChu) | MaNCC, MaNV |
| 14 | PhieuDoiTra(<u>MaPDT</u>, ~~MaGH~~, ~~MaNV~~, NgayDoiTra, LoaiPhieu, LyDo, TongTienHoan) | MaGH, MaNV |

**Giữ lại**
- Ở nút 7, 12, 15, các khóa ngoại MaGH, MaSP, MaPN, MaPDT **tham gia khóa chính** nên giữ lại.
- MaTH (nút 1), MaHang (nút 5), MaVaiTro (nút 10) giữ lại, vì nút bản lề của chúng đã bị hủy ở B5.
- MaDMCha (nút 2) và MaSPDoi (nút 15) là khóa ngoại **mang tên vai trò**: tên khác với khóa của nút đích (MaDM, MaSP). Xóa đi thì mất thông tin "danh mục cha là danh mục nào" và "đổi sang sản phẩm nào", nên vẫn giữ. Cung 2 → 2 và 15 → 1 chỉ cho biết miền giá trị của chúng.

Nút 2, 3, 4, 5, 7, 9, 10, 12, 13, 15 không thay đổi.

---

## B7. Cung vô hướng

Trong ví dụ của thầy, GHEP_LOP(<u>MA_NHOM_MHOC</u>, <u>MLOP</u>) và CTDANGKY(<u>SOPH</u>, <u>MMON</u>) **chỉ gồm khóa**, và khóa ghép từ hai khóa ngoại, không có thuộc tính riêng. Hai nút đó được thay bằng cung vô hướng (4,10) và (3,6).

Ba nút kết hợp của đồ thị này đều có thuộc tính riêng nên **giữ nguyên là nút**:

| Nút | Thuộc tính riêng |
|---|---|
| 7 CT_GioHang | SoLuong, DonGia (giá chốt lúc lập hóa đơn), ThanhTien, NgayThem |
| 12 CT_PhieuNhap | SoLuong, DonGiaNhap |
| 15 CT_DoiTra | SoLuong, DonGiaHoan, MaSPDoi |

**Kết quả:** không có cung vô hướng. Đồ thị cuối có 15 nút và 18 cung có hướng (gồm cung khuyên 2 → 2). Các nút và cung tô vàng đã bị hủy (hình ở đầu tài liệu).

---

## Các con đường truy xuất

Nút vào là nút không có cung đến: **7, 8, 12, 15**. Con đường đi theo chiều cung, kết thúc ở nút không còn cung đi (3, 4, 5, 9, 10, 13; nút 2 có cung khuyên).

**Nút vào 7** (CT_GioHang)
- 7—6—5
- 7—1—2(—2)
- 7—1—3
- 7—1—4

**Nút vào 8** (HoaDon)
- 8—6—5
- 8—9
- 8—10

**Nút vào 12** (CT_PhieuNhap)
- 12—11—13
- 12—11—10
- 12—1… đi tiếp như nút vào 1

**Nút vào 15** (CT_DoiTra)
- 15—14—6—5
- 15—14—10
- 15—1… đi tiếp như nút vào 1 (theo cả MaSP và MaSPDoi)

**Các nút trung gian** (con đường con của các nút vào)
- Nút 1: 1—2(—2), 1—3, 1—4. Là con của 7, 12, 15.
- Nút 6: 6—5. Là con của 7, 8, 14.
- Nút 11: 11—13, 11—10. Là con của 12.
- Nút 14: 14—6—5, 14—10. Là con của 15.
- Nút 2: 2—2. Đi từ danh mục con lên danh mục cha.

Như ví dụ của thầy, nhiều con đường **gặp nhau ở cùng một nút** và được nối lại để có đủ thông tin:
- nút 6: con đường của hóa đơn (8), dòng giỏ (7) và phiếu đổi trả (14);
- nút 1: dòng giỏ (7), dòng nhập (12) và dòng đổi trả (15);
- nút 10: hóa đơn (8), phiếu nhập (11) và phiếu đổi trả (14).

Ký hiệu "+" dưới đây là nối các con đường tại nút chung.

### Con đường đầy đủ thông tin nhất

| CĐ | Con đường | Ý nghĩa, nghiệp vụ |
|---|---|---|
| 1 | 7—6—5 + 7—1—2 | Khách X đã mua và đang để trong giỏ những sản phẩm nào, danh mục gì (chăm sóc khách, gợi ý) |
| 2 | 8—6 + 7—6 + 7—1—2, 7—1—3, 7—1—4 | Hóa đơn X gồm sản phẩm nào, danh mục, màu, size, số lượng, đơn giá (in lại hóa đơn, tra cứu khi đổi trả) |
| 3 | 8—9 + 8—10 + 8—6—5 | Các hóa đơn dùng một mã khuyến mãi: khách nào, thu ngân nào, giảm bao nhiêu (đối soát khuyến mãi) |
| 4 | 8—9 | Hiệu quả từng khuyến mãi: số hóa đơn, tổng giảm, doanh thu (đánh giá chương trình) |
| 5 | 12—11—13 + 12—1—2—2 | Mỗi nhà cung cấp đã cung cấp bao nhiêu hàng của nhóm danh mục nào (chọn nhà cung cấp) |
| 6 | 12—11—13 + 12—11—10 + 12—1 | Lịch sử nhập của một mẫu: phiếu, ngày, nhà cung cấp, thủ kho, giá nhập, lãi gộp (giá vốn, truy vết lô) |
| 7 | 15—14—6—5 + 15—14—10 + 15—1 | Phiếu trả hàng: khách nào trả món gì, ai xử lý, hoàn bao nhiêu (chất lượng sản phẩm) |
| 8 | 15—1—3, 15—1—4 (MaSP) + 15—1—3, 15—1—4 (MaSPDoi) + 15—14—6—5 | Phiếu đổi hàng: đổi từ màu/size nào sang màu/size nào (điều chỉnh bảng size, nhập hàng) |
| 9 | 14—6 + 8—6 | Phiếu đổi trả của hóa đơn nào, sau mấy ngày, còn trong hạn 30 ngày không (quy định QT14) |
| 10 | 12—1 + 7—1 (+ 7—6 + 8—6) + 15—1 | Thẻ kho: nhập, bán, trả về, đổi ra, tồn theo chứng từ so với tồn hiện tại (kiểm tra RBTV R6.3) |
| 11 | 8—10 + 11—10 + 14—10 | Khối lượng công việc từng nhân viên: hóa đơn, doanh thu, phiếu nhập, phiếu đổi trả (đánh giá, thưởng) |

Con đường đầy đủ nhất là **CĐ2** kết hợp **CĐ7/CĐ8**. Đi từ hóa đơn đến giỏ, dòng giỏ, sản phẩm, rồi danh mục, màu, size, cho biết khách đã mua gì. Nối thêm 15—14—6 thì biết món nào trong hóa đơn đó đã bị đổi hoặc trả, và đổi sang màu, size nào.

---

## SQL và kết quả mẫu

Mỗi câu nằm trong `sql/25_DoThiQuanHe.sql`. Mỗi phép JOIN có chú thích là cung nào của con đường. Kết quả dưới đây chạy trên dữ liệu mẫu của file 05; nhiều dòng thì chỉ trích vài dòng đầu.

### CĐ1. 7—6—5 + 7—1—2: khách hàng X mua những sản phẩm nào, danh mục gì

```sql
SELECT kh.HoTen, g.MaGH, g.TrangThai AS TrangThaiGio, sp.SKU, sp.TenSP, dm.TenDM, ct.SoLuong, ct.DonGia
FROM dbo.CT_GioHang AS ct
JOIN dbo.GioHang    AS g  ON g.MaGH  = ct.MaGH     -- 7—6
JOIN dbo.KhachHang  AS kh ON kh.MaKH = g.MaKH      -- 6—5
JOIN dbo.SanPham    AS sp ON sp.MaSP = ct.MaSP     -- 7—1
JOIN dbo.DanhMuc    AS dm ON dm.MaDM = sp.MaDM     -- 1—2
WHERE kh.MaKH = 1
ORDER BY g.MaGH, sp.SKU;
```

| HoTen | MaGH | TrangThaiGio | SKU | TenSP | TenDM | SoLuong | DonGia |
|---|---|---|---|---|---|---|---|
| Nguyễn Thị Mai | 2 | DADATHANG | SP004-M01-S | Áo sơ mi lụa tay phồng | Áo sơ mi | 1 | 529000 |
| Nguyễn Thị Mai | 5 | DADATHANG | SP002-M04-M | Áo polo Pique | Áo thun | 2 | 329000 |
| Nguyễn Thị Mai | 25 | DADATHANG | SP010-M09-S | Đầm hoa nhí | Đầm liền | 2 | 649000 |
| Nguyễn Thị Mai | 26 | DANGMUA | SP006-M10-M | Áo len cổ lọ | Áo len | 1 | NULL |
| Nguyễn Thị Mai | 26 | DANGMUA | SP008-M02-28 | Quần jeans ống rộng | Quần jeans | 1 | NULL |

Tổng 10 dòng. Giỏ 26 đang mua nên chưa chốt đơn giá (NULL).

### CĐ2. 8—6 + 7—6 + 7—1—2/3/4: hóa đơn X mua những sản phẩm nào

```sql
SELECT hd.MaHD, hd.NgayLap, sp.SKU, sp.TenSP, dm.TenDM, ms.TenMau, kc.TenKichCo, ct.SoLuong, ct.DonGia, ct.ThanhTien
FROM dbo.HoaDon     AS hd
JOIN dbo.GioHang    AS g  ON g.MaGH      = hd.MaGH      -- 8—6
JOIN dbo.CT_GioHang AS ct ON ct.MaGH     = g.MaGH       -- 7—6
JOIN dbo.SanPham    AS sp ON sp.MaSP     = ct.MaSP      -- 7—1
JOIN dbo.DanhMuc    AS dm ON dm.MaDM     = sp.MaDM      -- 1—2
JOIN dbo.MauSac     AS ms ON ms.MaMau    = sp.MaMau     -- 1—3
JOIN dbo.KichCo     AS kc ON kc.MaKichCo = sp.MaKichCo  -- 1—4
WHERE hd.MaHD = 23
ORDER BY sp.SKU;
```

| MaHD | NgayLap | SKU | TenSP | TenDM | TenMau | TenKichCo | SoLuong | DonGia | ThanhTien |
|---|---|---|---|---|---|---|---|---|---|
| 23 | 2026-11-24 19:00 | SP001-M02-M | Áo thun cổ tròn Basic | Áo thun | Đen | M | 1 | 219000 | 219000 |
| 23 | 2026-11-24 19:00 | SP010-M09-S | Đầm hoa nhí | Đầm liền | Hồng pastel | S | 2 | 649000 | 1298000 |
| 23 | 2026-11-24 19:00 | SP012-M02-FREE | Túi tote da | Túi xách | Đen | FREE | 1 | 750000 | 750000 |

### CĐ3. 8—9 + 8—10 + 8—6—5: hóa đơn dùng mã HE2026

```sql
SELECT hd.MaHD, hd.NgayLap, hd.KenhBan, km.MaCode,
       ISNULL(kh.HoTen, N'(khách lẻ)') AS KhachHang, ISNULL(nv.HoTen, N'(đơn online)') AS ThuNgan,
       hd.TongTienHang, hd.GiamGiaKM, hd.ThanhTien, hd.TrangThai
FROM dbo.HoaDon         AS hd
JOIN dbo.KhuyenMai      AS km ON km.MaKM = hd.MaKM     -- 8—9
LEFT JOIN dbo.NhanVien  AS nv ON nv.MaNV = hd.MaNV     -- 8—10
JOIN dbo.GioHang        AS g  ON g.MaGH  = hd.MaGH     -- 8—6
LEFT JOIN dbo.KhachHang AS kh ON kh.MaKH = g.MaKH      -- 6—5
WHERE km.MaCode = 'HE2026'
ORDER BY hd.NgayLap;
```

| MaHD | KenhBan | KhachHang | ThuNgan | TongTienHang | GiamGiaKM | ThanhTien | TrangThai |
|---|---|---|---|---|---|---|---|
| 7 | TAIQUAY | (khách lẻ) | Bùi Quốc Bảo | 777000 | 100000 | 677000 | HOANTHANH |
| 8 | ONLINE | Hoàng Minh Châu | (đơn online) | 888000 | 100000 | 788000 | HOANTHANH |
| 9 | ONLINE | Vũ Ngọc Lan | (đơn online) | 649000 | 97000 | 552000 | HOANTHANH |
| 14 | TAIQUAY | Ngô Thanh Tâm | Phạm Ngọc Ánh | 768000 | 100000 | 668000 | DAHUY |

Tổng 6 dòng.

### CĐ4. 8—9: hiệu quả từng khuyến mãi

```sql
SELECT km.MaCode, km.TenKM, COUNT(hd.MaHD) AS SoHoaDon,
       ISNULL(SUM(hd.GiamGiaKM), 0) AS TongGiam, ISNULL(SUM(hd.ThanhTien), 0) AS DoanhThu
FROM dbo.KhuyenMai   AS km
LEFT JOIN dbo.HoaDon AS hd ON hd.MaKM = km.MaKM AND hd.TrangThai = 'HOANTHANH'   -- 8—9
GROUP BY km.MaKM, km.MaCode, km.TenKM
ORDER BY SoHoaDon DESC, km.MaKM;
```

| MaCode | TenKM | SoHoaDon | TongGiam | DoanhThu |
|---|---|---|---|---|
| HE2026 | Hè 2026 giảm 15%, tối đa 100.000đ | 5 | 497000 | 4172000 |
| FREESHIP30 | Giảm 30.000đ (bù phí ship) | 3 | 90000 | 3688000 |
| THU2026 | Thu 2026 giảm 12%, tối đa 120.000đ | 3 | 359000 | 2822000 |
| FLASH1111 | Flash sale 11/11 giảm 25% (2 suất) | 2 | 300000 | 2123000 |
| BLACKFRIDAY | Black Friday giảm 20%, tối đa 200.000đ | 0 | 0 | 0 |

Tổng 10 dòng. HE2026 có 6 hóa đơn, nhưng HĐ14 đã hủy nên không tính.

### CĐ5. 12—11—13 + 12—1—2—2: nhà cung cấp cung cấp nhóm hàng nào

```sql
SELECT ncc.TenNCC, ISNULL(cha.TenDM, dm.TenDM) AS NhomDanhMuc,
       SUM(ct.SoLuong) AS SoLuongNhap, SUM(CAST(ct.SoLuong AS DECIMAL(14,0)) * ct.DonGiaNhap) AS TienNhap
FROM dbo.CT_PhieuNhap AS ct
JOIN dbo.PhieuNhap    AS pn  ON pn.MaPN   = ct.MaPN      -- 12—11
JOIN dbo.NhaCungCap   AS ncc ON ncc.MaNCC = pn.MaNCC     -- 11—13
JOIN dbo.SanPham      AS sp  ON sp.MaSP   = ct.MaSP      -- 12—1
JOIN dbo.DanhMuc      AS dm  ON dm.MaDM   = sp.MaDM      -- 1—2
LEFT JOIN dbo.DanhMuc AS cha ON cha.MaDM  = dm.MaDMCha   -- 2—2 (cung khuyên)
GROUP BY ncc.TenNCC, ISNULL(cha.TenDM, dm.TenDM)
ORDER BY ncc.TenNCC, NhomDanhMuc;
```

| TenNCC | NhomDanhMuc | SoLuongNhap | TienNhap |
|---|---|---|---|
| Công ty CP Denim Sài Gòn | Quần | 68 | 17800000 |
| Công ty TNHH Dệt may Phương Nam | Áo | 172 | 18650000 |
| Công ty TNHH Lụa Bảo Lộc | Áo | 14 | 3360000 |
| Công ty TNHH Lụa Bảo Lộc | Đầm váy | 25 | 4000000 |
| Công ty TNHH Đồ da Mây | Phụ kiện | 9 | 3420000 |

Tổng 11 dòng.

### CĐ6. 12—11—13 + 12—11—10 + 12—1: lịch sử nhập của một mẫu sản phẩm

```sql
SELECT pn.MaPN, pn.NgayNhap, ncc.TenNCC, nv.HoTen AS ThuKho, sp.SKU,
       ct.SoLuong, ct.DonGiaNhap, sp.GiaBan, sp.GiaBan - ct.DonGiaNhap AS LaiGopMoiCai
FROM dbo.CT_PhieuNhap AS ct
JOIN dbo.PhieuNhap    AS pn  ON pn.MaPN   = ct.MaPN      -- 12—11
JOIN dbo.NhaCungCap   AS ncc ON ncc.MaNCC = pn.MaNCC     -- 11—13
JOIN dbo.NhanVien     AS nv  ON nv.MaNV   = pn.MaNV      -- 11—10
JOIN dbo.SanPham      AS sp  ON sp.MaSP   = ct.MaSP      -- 12—1
WHERE sp.TenSP = N'Áo thun cổ tròn Basic'
ORDER BY pn.NgayNhap, sp.SKU;
```

| MaPN | NgayNhap | TenNCC | ThuKho | SKU | SoLuong | DonGiaNhap | GiaBan | LaiGopMoiCai |
|---|---|---|---|---|---|---|---|---|
| 1 | 2026-04-25 09:00 | Công ty TNHH Dệt may Phương Nam | Hoàng Văn Nam | SP001-M01-L | 20 | 95000 | 219000 | 124000 |
| 1 | 2026-04-25 09:00 | Công ty TNHH Dệt may Phương Nam | Hoàng Văn Nam | SP001-M01-M | 25 | 95000 | 219000 | 124000 |
| 1 | 2026-04-25 09:00 | Công ty TNHH Dệt may Phương Nam | Hoàng Văn Nam | SP001-M02-S | 20 | 95000 | 219000 | 124000 |

Tổng 6 dòng (2 màu × 3 size).

### CĐ7. 15—14—6—5 + 15—14—10 + 15—1: ai trả món gì

```sql
SELECT p.MaPDT, p.NgayDoiTra, ISNULL(kh.HoTen, N'(khách lẻ)') AS KhachHang,
       nv.HoTen AS NhanVienXuLy, sp.SKU, sp.TenSP, d.SoLuong, d.DonGiaHoan, p.LyDo
FROM dbo.CT_DoiTra      AS d
JOIN dbo.PhieuDoiTra    AS p  ON p.MaPDT = d.MaPDT     -- 15—14
JOIN dbo.GioHang        AS g  ON g.MaGH  = p.MaGH      -- 14—6
LEFT JOIN dbo.KhachHang AS kh ON kh.MaKH = g.MaKH      -- 6—5
JOIN dbo.NhanVien       AS nv ON nv.MaNV = p.MaNV      -- 14—10
JOIN dbo.SanPham        AS sp ON sp.MaSP = d.MaSP      -- 15—1
WHERE p.LoaiPhieu = 'TRA'
ORDER BY p.MaPDT;
```

| MaPDT | NgayDoiTra | KhachHang | NhanVienXuLy | SKU | TenSP | SoLuong | DonGiaHoan | LyDo |
|---|---|---|---|---|---|---|---|---|
| 3 | 2026-06-20 | Hoàng Minh Châu | Phạm Ngọc Ánh | SP011-M02-M | Chân váy chữ A | 1 | 319000 | Không vừa, khách không muốn đổi |
| 5 | 2026-07-02 | Trần Văn Hùng | Đặng Mỹ Linh | SP009-M06-L | Quần short kaki | 1 | 279000 | Mua trùng |
| 8 | 2026-10-01 | Đặng Hải Yến | Phạm Ngọc Ánh | SP002-M01-M | Áo polo Pique | 1 | 251000 | Màu trắng dễ bẩn, khách trả |
| 10 | 2026-11-18 | Lý Bảo Ngọc | Đặng Mỹ Linh | SP006-M06-M | Áo len cổ lọ | 1 | 389000 | Len gây ngứa |

### CĐ8. 15—1—3/4 (MaSP và MaSPDoi) + 15—14—6—5: đổi từ màu, size nào sang màu, size nào

```sql
SELECT p.MaPDT, ISNULL(kh.HoTen, N'(khách lẻ)') AS KhachHang, sp.TenSP,
       m1.TenMau AS MauCu, k1.TenKichCo AS SizeCu, m2.TenMau AS MauMoi, k2.TenKichCo AS SizeMoi, d.SoLuong
FROM dbo.CT_DoiTra      AS d
JOIN dbo.PhieuDoiTra    AS p   ON p.MaPDT     = d.MaPDT      -- 15—14
JOIN dbo.GioHang        AS g   ON g.MaGH      = p.MaGH       -- 14—6
LEFT JOIN dbo.KhachHang AS kh  ON kh.MaKH     = g.MaKH       -- 6—5
JOIN dbo.SanPham        AS sp  ON sp.MaSP     = d.MaSP       -- 15—1 (hàng khách mang lại)
JOIN dbo.MauSac         AS m1  ON m1.MaMau    = sp.MaMau     -- 1—3
JOIN dbo.KichCo         AS k1  ON k1.MaKichCo = sp.MaKichCo  -- 1—4
JOIN dbo.SanPham        AS sp2 ON sp2.MaSP    = d.MaSPDoi    -- 15—1 (hàng đổi sang)
JOIN dbo.MauSac         AS m2  ON m2.MaMau    = sp2.MaMau    -- 1—3
JOIN dbo.KichCo         AS k2  ON k2.MaKichCo = sp2.MaKichCo -- 1—4
WHERE p.LoaiPhieu = 'DOI'
ORDER BY p.MaPDT;
```

| MaPDT | KhachHang | TenSP | MauCu | SizeCu | MauMoi | SizeMoi | SoLuong |
|---|---|---|---|---|---|---|---|
| 1 | Trần Văn Hùng | Áo thun cổ tròn Basic | Trắng | M | Trắng | L | 1 |
| 4 | Vũ Ngọc Lan | Đầm hoa nhí | Hồng pastel | M | Hồng pastel | S | 1 |
| 6 | Bùi Khánh Linh | Đầm hoa nhí | Trắng | M | Hồng pastel | M | 1 |
| 9 | Trần Văn Hùng | Quần jeans Slim fit | Đen | 30 | Xanh jean | 30 | 1 |

Tổng 6 dòng.

### CĐ9. 14—6 + 8—6: phiếu đổi trả lập sau mấy ngày kể từ ngày mua

```sql
SELECT p.MaPDT, p.LoaiPhieu, hd.MaHD, hd.KenhBan, hd.NgayLap, p.NgayDoiTra,
       DATEDIFF(DAY, hd.NgayLap, p.NgayDoiTra) AS SoNgaySauKhiMua,
       IIF(DATEDIFF(DAY, hd.NgayLap, p.NgayDoiTra) <= 30, N'Trong hạn', N'Quá hạn') AS HanDoiTra
FROM dbo.PhieuDoiTra AS p
JOIN dbo.GioHang     AS g  ON g.MaGH  = p.MaGH    -- 14—6
JOIN dbo.HoaDon      AS hd ON hd.MaGH = g.MaGH    -- 8—6
ORDER BY p.MaPDT;
```

| MaPDT | LoaiPhieu | MaHD | KenhBan | NgayLap | NgayDoiTra | SoNgaySauKhiMua | HanDoiTra |
|---|---|---|---|---|---|---|---|
| 1 | DOI | 3 | ONLINE | 2026-05-04 | 2026-05-07 | 3 | Trong hạn |
| 3 | TRA | 8 | ONLINE | 2026-06-12 | 2026-06-20 | 8 | Trong hạn |
| 10 | TRA | 21 | ONLINE | 2026-11-11 | 2026-11-18 | 7 | Trong hạn |

Tổng 10 dòng, tất cả trong hạn (RBTV R5.3).

### CĐ10. 12—1 + 7—1 (+ 7—6 + 8—6) + 15—1: thẻ kho

```sql
WITH Nhap AS (SELECT MaSP, SUM(SoLuong) AS SL FROM dbo.CT_PhieuNhap GROUP BY MaSP),        -- 12—1
Ban AS (SELECT ct.MaSP, SUM(ct.SoLuong) AS SL
        FROM dbo.CT_GioHang AS ct
        JOIN dbo.GioHang    AS g  ON g.MaGH  = ct.MaGH                                      -- 7—6
        JOIN dbo.HoaDon     AS hd ON hd.MaGH = g.MaGH AND hd.TrangThai = 'HOANTHANH'        -- 8—6
        GROUP BY ct.MaSP),                                                                  -- 7—1
Tra AS (SELECT MaSP, SUM(SoLuong) AS SL FROM dbo.CT_DoiTra GROUP BY MaSP),                 -- 15—1
DoiRa AS (SELECT MaSPDoi AS MaSP, SUM(SoLuong) AS SL FROM dbo.CT_DoiTra
          WHERE MaSPDoi IS NOT NULL GROUP BY MaSPDoi)                                       -- 15—1 (MaSPDoi)
SELECT sp.SKU, sp.TenSP, ISNULL(n.SL,0) AS Nhap, ISNULL(b.SL,0) AS Ban, ISNULL(t.SL,0) AS TraVe, ISNULL(d.SL,0) AS DoiRa,
       ISNULL(n.SL,0) - ISNULL(b.SL,0) + ISNULL(t.SL,0) - ISNULL(d.SL,0) AS TonTheoChungTu, sp.SoLuongTon AS TonHienTai
FROM dbo.SanPham AS sp
LEFT JOIN Nhap AS n ON n.MaSP = sp.MaSP  LEFT JOIN Ban AS b ON b.MaSP = sp.MaSP
LEFT JOIN Tra  AS t ON t.MaSP = sp.MaSP  LEFT JOIN DoiRa AS d ON d.MaSP = sp.MaSP
WHERE t.MaSP IS NOT NULL OR d.MaSP IS NOT NULL
ORDER BY sp.SKU;
```

| SKU | TenSP | Nhap | Ban | TraVe | DoiRa | TonTheoChungTu | TonHienTai |
|---|---|---|---|---|---|---|---|
| SP001-M01-L | Áo thun cổ tròn Basic | 20 | 1 | 0 | 1 | 18 | 18 |
| SP001-M01-M | Áo thun cổ tròn Basic | 25 | 2 | 1 | 0 | 24 | 24 |
| SP010-M09-M | Đầm hoa nhí | 10 | 1 | 1 | 1 | 9 | 9 |
| SP010-M09-S | Đầm hoa nhí | 11 | 4 | 0 | 1 | 6 | 6 |

Tổng 15 dòng; tồn theo chứng từ khớp tồn hiện tại ở cả 15 dòng.

Chênh lệch kiểm kê (bảng CT_KiemKe, file 14) nằm ngoài 15 bảng lõi nên không tính ở đây. Sau file 14, sản phẩm có phiếu kiểm kê đã chốt sẽ lệch đúng bằng phần chênh lệch đó.

### CĐ11. 8—10 + 11—10 + 14—10: khối lượng công việc của nhân viên

```sql
SELECT nv.MaNV, nv.HoTen, ISNULL(h.SoHD, 0) AS SoHoaDon, ISNULL(h.DoanhThu, 0) AS DoanhThu,
       ISNULL(n.SoPN, 0) AS SoPhieuNhap, ISNULL(d.SoPDT, 0) AS SoPhieuDoiTra
FROM dbo.NhanVien AS nv
LEFT JOIN (SELECT MaNV, COUNT(*) AS SoHD, SUM(ThanhTien) AS DoanhThu
           FROM dbo.HoaDon WHERE TrangThai = 'HOANTHANH' GROUP BY MaNV) AS h ON h.MaNV = nv.MaNV      -- 8—10
LEFT JOIN (SELECT MaNV, COUNT(*) AS SoPN FROM dbo.PhieuNhap GROUP BY MaNV) AS n ON n.MaNV = nv.MaNV    -- 11—10
LEFT JOIN (SELECT MaNV, COUNT(*) AS SoPDT FROM dbo.PhieuDoiTra GROUP BY MaNV) AS d ON d.MaNV = nv.MaNV -- 14—10
WHERE h.MaNV IS NOT NULL OR n.MaNV IS NOT NULL OR d.MaNV IS NOT NULL
ORDER BY nv.MaNV;
```

| MaNV | HoTen | SoHoaDon | DoanhThu | SoPhieuNhap | SoPhieuDoiTra |
|---|---|---|---|---|---|
| 4 | Phạm Ngọc Ánh | 2 | 2403000 | 0 | 2 |
| 5 | Võ Thanh Tùng | 2 | 2205000 | 0 | 4 |
| 6 | Đặng Mỹ Linh | 2 | 1186000 | 0 | 2 |
| 7 | Bùi Quốc Bảo | 2 | 1940000 | 0 | 0 |
| 8 | Hoàng Văn Nam | 0 | 0 | 7 | 0 |
| 9 | Ngô Thị Kim Chi | 0 | 0 | 6 | 0 |
| 11 | Huỳnh Gia Hân | 0 | 0 | 0 | 2 |

Đơn online không có thu ngân (MaNV NULL) nên không tính vào nhân viên nào.
