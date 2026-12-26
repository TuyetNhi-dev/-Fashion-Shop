namespace QLShopWinForms;

/// <summary>Các bảng danh mục dùng lưới chung UcLuoi (thêm, sửa, ngừng bán bằng TrangThai).</summary>
public static class BangDanhMuc
{
    public static UcLuoi SanPham() => new(
        "Sản phẩm",
        """
        SELECT sp.MaSP, sp.TenSP, sp.MaDM, dm.TenDM, sp.MaTH, th.TenTH, sp.ChatLieu, sp.DoiTuong, sp.MoTa, sp.TrangThai
        FROM dbo.SanPham AS sp
        JOIN dbo.DanhMuc AS dm ON dm.MaDM = sp.MaDM
        JOIN dbo.ThuongHieu AS th ON th.MaTH = sp.MaTH
        ORDER BY sp.MaSP
        """,
        "dbo.SanPham", "MaSP",
        new[]
        {
            new Truong("TenSP", "Tên sản phẩm", LoaiTruong.Chu, true),
            new Truong("MaDM", "Danh mục", LoaiTruong.DanhSach, true,
                SqlNguon: "SELECT MaDM AS GiaTri, TenDM AS Hien FROM dbo.DanhMuc ORDER BY TenDM"),
            new Truong("MaTH", "Thương hiệu", LoaiTruong.DanhSach, true,
                SqlNguon: "SELECT MaTH AS GiaTri, TenTH AS Hien FROM dbo.ThuongHieu ORDER BY TenTH"),
            new Truong("ChatLieu", "Chất liệu", LoaiTruong.Chu),
            new Truong("DoiTuong", "Đối tượng", LoaiTruong.DanhSach, false,
                LuaChon: new[] { "Nam", "Nữ", "Unisex", "Trẻ em" }),
            new Truong("MoTa", "Mô tả", LoaiTruong.Chu),
            new Truong("TrangThai", "Đang kinh doanh", LoaiTruong.Dung),
        });

    public static UcLuoi BienThe() => new(
        "Biến thể (size, màu)",
        """
        SELECT bt.MaBT, bt.MaSP, sp.TenSP, bt.MaMau, ms.TenMau, bt.MaKichCo, kc.TenKichCo,
               bt.SKU, bt.GiaBan, bt.SoLuongTon, bt.TonToiThieu, bt.TrangThai
        FROM dbo.BienThe AS bt
        JOIN dbo.SanPham AS sp ON sp.MaSP = bt.MaSP
        JOIN dbo.MauSac AS ms ON ms.MaMau = bt.MaMau
        JOIN dbo.KichCo AS kc ON kc.MaKichCo = bt.MaKichCo
        ORDER BY sp.TenSP, kc.ThuTu
        """,
        "dbo.BienThe", "MaBT",
        new[]
        {
            new Truong("MaSP", "Sản phẩm", LoaiTruong.DanhSach, true,
                SqlNguon: "SELECT MaSP AS GiaTri, TenSP AS Hien FROM dbo.SanPham ORDER BY TenSP"),
            new Truong("MaMau", "Màu", LoaiTruong.DanhSach, true,
                SqlNguon: "SELECT MaMau AS GiaTri, TenMau AS Hien FROM dbo.MauSac ORDER BY TenMau"),
            new Truong("MaKichCo", "Kích cỡ", LoaiTruong.DanhSach, true,
                SqlNguon: "SELECT MaKichCo AS GiaTri, TenKichCo AS Hien FROM dbo.KichCo ORDER BY ThuTu"),
            new Truong("SKU", "Mã SKU", LoaiTruong.Chu, true),
            new Truong("GiaBan", "Giá bán (đ)", LoaiTruong.So, true),
            new Truong("TonToiThieu", "Tồn tối thiểu", LoaiTruong.So, true),
            new Truong("TrangThai", "Đang bán", LoaiTruong.Dung),
        });

    public static UcLuoi NhaCungCap() => new(
        "Nhà cung cấp",
        "SELECT MaNCC, TenNCC, SoDienThoai, Email, DiaChi, MaSoThue FROM dbo.NhaCungCap ORDER BY TenNCC",
        "dbo.NhaCungCap", "MaNCC",
        new[]
        {
            new Truong("TenNCC", "Tên nhà cung cấp", LoaiTruong.Chu, true),
            new Truong("SoDienThoai", "Số điện thoại", LoaiTruong.Chu),
            new Truong("Email", "Email", LoaiTruong.Chu),
            new Truong("DiaChi", "Địa chỉ", LoaiTruong.Chu),
            new Truong("MaSoThue", "Mã số thuế", LoaiTruong.Chu, true),
        });

    public static UcLuoi KhuyenMai() => new(
        "Khuyến mãi",
        "SELECT MaKM, MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa, NgayBatDau, NgayKetThuc, SoLuotToiDa, SoLuotDaDung, TrangThai FROM dbo.KhuyenMai ORDER BY MaKM DESC",
        "dbo.KhuyenMai", "MaKM",
        new[]
        {
            new Truong("MaCode", "Mã code", LoaiTruong.Chu, true),
            new Truong("TenKM", "Tên khuyến mãi", LoaiTruong.Chu, true),
            new Truong("LoaiGiam", "Loại giảm", LoaiTruong.DanhSach, true, LuaChon: new[] { "PHANTRAM", "SOTIEN" }),
            new Truong("GiaTriGiam", "Giá trị giảm", LoaiTruong.So, true),
            new Truong("DonToiThieu", "Đơn tối thiểu (đ)", LoaiTruong.So, true),
            new Truong("GiamToiDa", "Giảm tối đa (để trống = không giới hạn)", LoaiTruong.So),
            new Truong("NgayBatDau", "Ngày bắt đầu", LoaiTruong.Ngay, true),
            new Truong("NgayKetThuc", "Ngày kết thúc", LoaiTruong.NgayCuoi, true),
            new Truong("SoLuotToiDa", "Số lượt tối đa", LoaiTruong.So, true),
            new Truong("TrangThai", "Đang áp dụng", LoaiTruong.Dung),
        });

    public static UcLuoi HangThanhVien() => new(
        "Hạng thành viên",
        "SELECT MaHang, TenHang, ChiTieuToiThieu, TyLeGiam FROM dbo.HangThanhVien ORDER BY ChiTieuToiThieu",
        "dbo.HangThanhVien", "MaHang",
        new[]
        {
            new Truong("TenHang", "Tên hạng", LoaiTruong.Chu, true),
            new Truong("ChiTieuToiThieu", "Chi tiêu tối thiểu (đ)", LoaiTruong.So, true),
            new Truong("TyLeGiam", "Tỷ lệ giảm (%)", LoaiTruong.So, true),
        });

    /// <summary>Chỉ xem: thêm khách hàng dùng màn hình "Thêm khách hàng" (sp_ThemKhachHang).</summary>
    public static UcLuoi KhachHang() => new(
        "Khách hàng",
        """
        SELECT kh.MaKH, kh.HoTen, kh.SoDienThoai, kh.Email, kh.DiemTichLuy, kh.TongChiTieu, hv.TenHang
        FROM dbo.KhachHang AS kh
        JOIN dbo.HangThanhVien AS hv ON hv.MaHang = kh.MaHang
        ORDER BY kh.MaKH DESC
        """,
        "dbo.KhachHang", "MaKH",
        Array.Empty<Truong>(),
        choThem: false, choSua: false);
}
