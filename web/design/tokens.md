# Design tokens — Products (Figma)

Nguồn: Figma "Cloth Store | Fashion Store | E-commerce UI Kit (Community) – Copy",
file `tShW6pfQGxH1DHo4HzfWcM`, frame **Products** `2:270`, lấy bằng 1 lần `get_design_context` ngày 2026-12-02.
Khung thiết kế rộng **1440px** (suy ra từ các vị trí `calc(%+px)`). Không lưu ảnh chụp; bố cục mô tả bằng chữ
trong `layout-products.md`.

## Màu

| Tên token          | Giá trị                | Dùng ở đâu |
|--------------------|------------------------|------------|
| `chu`              | `#000000`              | Chữ chính, tiêu đề, giá, nền nút tròn/pill ở header |
| `chu-phu`          | `rgba(0,0,0,0.66)`     | Breadcrumb "Home", tên nhóm SP ("Cotton T Shirt"), "+5", placeholder Search |
| `chu-chip`         | `#5e5e5e`              | Chữ chip danh mục chưa chọn; viền chip đang chọn ("NEW") |
| `vien`             | `#a3a3a3`              | Viền ô size (1px), viền chip danh mục (0.5px), ô checkbox, viền ô màu (0.5px) |
| `vien-the`         | `#d9d9d9`              | Viền khung ảnh sản phẩm (1px); cũng là **nền ô Search** |
| `nhan`             | `#000e8a`              | Số đếm in đậm trong bộ lọc ("450", "18") — màu nhấn duy nhất |
| `nen`              | `#ffffff` + vân giấy   | Nền trang trắng phủ ảnh "grain Texture" opacity 20%, `mix-blend-mode: luminosity` → nhìn ra xám rất nhạt ≈ `#f1f1ef` |
| `tren-nen-toi`     | `#ffffff`              | Chữ "Cart" trên pill đen |
| Màu SP (dữ liệu)   | `#ebe7db`, `#1d2122`   | Ô màu 12×12 cạnh tên nhóm — là dữ liệu sản phẩm, không phải token |

## Font

| Họ font (Figma)                 | Thay bằng trên web        | Ghi chú |
|---------------------------------|---------------------------|---------|
| Beatrice Deck Trial (Light 300 / Regular 400 / Medium 500 / Bold 700) | **Be Vietnam Pro** (đang dùng) | Beatrice là font thương mại bản dùng thử, không có trên Google Fonts và không có dấu tiếng Việt |
| Beatrice Trial Regular          | Be Vietnam Pro 400        | Chỉ dùng cho chữ trong chip danh mục |

`line-height: normal` ở mọi chữ trong thiết kế.

## Cỡ chữ (px · độ đậm · giãn chữ · kiểu)

| Vai trò                         | Cỡ | Đậm    | letter-spacing | Khác |
|---------------------------------|----|--------|----------------|------|
| Tiêu đề trang "PRODUCTS"        | 20 | Bold   | 1px            | UPPERCASE |
| Tiêu đề "Filters"               | 16 | Bold   | 2px            | |
| Tiêu đề nhóm lọc (Size, Category…) | 14 | Bold | 2px            | |
| Tên SP, giá "$ 199", chữ ô size | 14 | Medium | 0              | tên SP `capitalize` |
| Menu header (Home, Collections) | 13 | Medium | 2px            | |
| Breadcrumb "Home / Products"    | 12 | Medium | 1px            | "Home" màu `chu-phu` |
| Dòng lọc (Availability…), Search, "Cart" | 12 | Medium (Search: Regular) | 2px | |
| Tên nhóm SP ("Cotton T Shirt")  | 12 | Medium | 0              | màu `chu-phu` |
| Chip danh mục (NEW, SHIRTS…)    | 10 | Regular (chip chọn: Medium) | 0 | UPPERCASE |
| Số màu thêm "+5"                | 10 | Light  | 0              | màu `chu-phu` |

## Khoảng cách & kích thước (px, khung 1440)

- Lề trái trang: **50** (cột bộ lọc bắt đầu x=50, rộng **265**).
- Cột sản phẩm bắt đầu x=**395** → khe giữa bộ lọc và lưới **80**.
- Lưới SP: **3 cột**, thẻ ảnh **265 × 314**, khe cột **80**, bước hàng **398** (ảnh 314 + chữ ~45 + khe ~39).
- Trong thẻ: tên nhóm cách đáy ảnh **10**, tên SP cách đáy ảnh **31**; giá căn phải cùng hàng tên SP.
- Ô size: **38 × 39**, cách nhau **4**.
- Bộ lọc: tiêu đề "Filters" → "Size" 48; các hàng accordion cách nhau **~48–51**, đường kẻ dưới mỗi tiêu đề ở **+36**, mũi tên phải ở mép phải 265.
- Dòng checkbox: ô vuông ~15, chữ lệch vào **29** (79 − 50); hai dòng cách nhau **38**.
- Ô Search: **367 × 50**; chip danh mục **101 × 24**, khe ngang **27**, khe dọc **2**; Search → chip **93**.
- Header: cao từ y=50, nút tròn **50 × 50**, pill "Cart" **76 × 50**, menu chữ ở y=61.
- Breadcrumb y=158 → tiêu đề y=185 → Search/chip y=223 → lưới y=313.

## Bo góc

| Thành phần          | Bo |
|---------------------|----|
| Thẻ SP, ô size, chip, checkbox, ô màu | **0** (góc vuông) |
| Ô Search            | **2px** |
| Pill "Cart" header  | **22px** |
| Nút icon header     | tròn (50%) |

## Viền

- 1px `#d9d9d9` — khung ảnh SP.
- 1px `#a3a3a3` — ô size.
- 0.5px `#a3a3a3` — chip danh mục, ô màu; 0.5px `#5e5e5e` — chip đang chọn.
- Đường kẻ dưới hàng bộ lọc: 1px, nét đứt nhạt (ảnh SVG `Line 5`).

## Bóng đổ / hiệu ứng

- **Không có bóng đổ** (box-shadow) ở bất kỳ thành phần nào.
- Hiệu ứng duy nhất: ảnh vân giấy "grain Texture" phủ nền, opacity 20%, blend `luminosity`.
