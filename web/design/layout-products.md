# Bố cục trang Products (Figma frame `2:270`, rộng 1440)

Token xem `tokens.md`. Toạ độ là px trong khung 1440.

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ ☰  Home  Collections  New              ◆ (logo)          (♡)  [Cart (🛍)]  (👤) │  y=50, cao 50
├──────────────────────────────────────────────────────────────────────────────┤
│                          Home / Products                                      │  y=158
│                          PRODUCTS                                             │  y=185
│ Filters                  [🔍          Search ] [NEW][SHIRTS][POLO][SHORTS][SUITS]│  y=223
│                                                 [BEST][T-SHIRTS][JEANS][JACKETS]..│  y=249
│ Size                     ┌──────┐   ┌──────┐   ┌──────┐                         │
│ [XS][S][M][L][XL][2X]    │ ảnh  │   │ ảnh  │   │ ảnh  │   y=313, 265×314        │
│ ─────────────            │      │   │      │   │      │                         │
│ Availability        ^    └──────┘   └──────┘   └──────┘                         │
│ ☐ Availability (450)     nhóm ■+5   nhóm ■+6   nhóm                             │
│ ☐ Out Of Stack (18)      Tên SP  $199  Tên SP  $199  Tên SP  $199                │
│ ─────────────                                                                   │
│ Category            >    ┌──────┐   ┌──────┐   ┌──────┐   y=711 (hàng 2)       │
│ Colors              >    ...                                                    │
│ Price Range         >                                                           │
│ Collections         >                                                           │
│ Tags                >                                                           │
│ Ratings             >                                                           │
└──────────────────────────────────────────────────────────────────────────────┘
   x=50..315              x=395 ............................................ 1350
```

## Vùng

1. **Header** (thuộc `_Layout`, ngoài phạm vi trang này): trái là icon menu + 3 link chữ; giữa là logo hình thoi;
   phải là nút tròn đen (yêu thích), pill đen "Cart" ghép icon túi trong vòng tròn viền, nút tròn đen tài khoản.
2. **Đầu nội dung** (canh theo cột sản phẩm, x=395): breadcrumb nhỏ, dưới là tiêu đề "PRODUCTS" in hoa.
3. **Cột bộ lọc** (trái, rộng 265, bắt đầu ngang hàng ô Search):
   - "Filters" (16 bold).
   - Nhóm mở: tiêu đề 14 bold + nội dung (ô size vuông / dòng checkbox kèm số đếm màu `#000e8a`), mũi tên `^`.
   - Nhóm đóng: một hàng tiêu đề + mũi tên `>` ở mép phải + đường kẻ ngang bên dưới.
4. **Thanh công cụ** (trên lưới): ô Search nền xám `#d9d9d9` 367×50 bo 2px, icon kính lúp trái, chữ "Search" phải;
   bên phải là lưới chip danh mục 2 hàng × 5 cột, chip 101×24 viền mảnh, chữ hoa 10px; chip đang chọn viền đậm hơn, chữ đen.
5. **Lưới sản phẩm**: 3 cột, khe 80. Mỗi thẻ:
   - Khung ảnh 265×314 viền 1px `#d9d9d9`, ảnh người mẫu nền trắng, `object-fit: cover`.
   - Hàng 1 (cách ảnh 10): tên nhóm 12px xám + ô màu 12×12 + "+N" 10px.
   - Hàng 2: tên SP 14px trái, giá "$ 199" 14px phải.
   - Không có nút trong thẻ (mua ở trang chi tiết).

## Ánh xạ sang web hiện có (`Pages/Index.cshtml`)

| Thiết kế              | Web                                                       |
|-----------------------|-----------------------------------------------------------|
| Home / Products       | Trang chủ / tên danh mục đang lọc (`Dm`) hoặc "Sản phẩm"   |
| PRODUCTS              | `Dm` hoặc "Sản phẩm", in hoa                               |
| Filters → Category    | Danh sách danh mục (`DsDanhMuc`), dạng dòng checkbox, link `?dm=` |
| Filters → Size, Availability, Colors, Price, Tags, Ratings | **Bỏ** — trang chưa có tham số lọc này (chỉ có `dm`, `tab`) |
| Chip NEW / BEST SELLERS | 3 tab có sẵn: Hàng mới / Bán chạy / Đang giảm giá (`?tab=`) |
| Ô Search              | **Bỏ** — chưa có tìm kiếm phía server                      |
| Thẻ SP                | Giữ dữ liệu + form chọn màu/size/số lượng (cần để thêm giỏ), đổi kiểu cho giống thẻ |
| Số đếm `#000e8a`      | Dùng màu này cho mã ưu đãi (`DsKhuyenMai`) đặt trong cột bộ lọc |
