namespace QLShopMvc;

public record MucMenu(string Nhom, string Ten, string Act, string[] Roles);

/// <summary>Menu trang quản trị; mỗi mục chỉ hiện với vai trò được phép (khớp [Authorize(Roles)] của action).</summary>
public static class AdminMenu
{
    static readonly string[] Tat = ["Admin", "QuanLy", "ThuNgan", "ThuKho", "KeToan", "CSKH", "Marketing", "TuVan", "BaoVe", "GiaoHang"];
    static readonly string[] A = ["Admin"], AQ = ["Admin", "QuanLy"], AT = ["Admin", "ThuNgan"], AK = ["Admin", "ThuKho"],
        AQT = ["Admin", "QuanLy", "ThuNgan"], AQTK = ["Admin", "QuanLy", "ThuNgan", "ThuKho"];

    public static readonly MucMenu[] Ds =
    [
        new("", "Tổng quan", "Index", Tat),
        new("", "Báo cáo doanh thu", "BaoCao", AQ),
        new("Bán hàng", "Bán hàng tại quầy", "BanHang", AT),
        new("Bán hàng", "Đổi / trả hàng", "DoiTra", AT),
        new("Bán hàng", "Thêm khách hàng", "ThemKhach", AT),
        new("Bán hàng", "Hóa đơn", "HoaDon", AQT),
        new("Bán hàng", "Khách hàng", "KhachHang", AQT),
        new("Kho", "Tồn kho", "TonKho", AQTK),
        new("Kho", "Nhập hàng", "NhapHang", AK),
        new("Kho", "Nhà cung cấp", "NhaCungCap", AK),
        new("Kho", "Kiểm kê", "KiemKe", AK),
        new("Danh mục", "Sản phẩm", "SanPham", AQ),
        new("Danh mục", "Biến thể", "BienThe", AQ),
        new("Danh mục", "Ảnh sản phẩm", "AnhSanPham", AQ),
        new("Danh mục", "Đổi giá", "DoiGia", AQ),
        new("Danh mục", "Khuyến mãi", "KhuyenMai", AQ),
        new("Danh mục", "Coupon", "Coupon", AQ),
        new("Danh mục", "Hạng thành viên", "HangThanhVien", AQ),
        new("Hệ thống", "Nhân viên", "NhanVien", A),
        new("Hệ thống", "Cấp tài khoản", "CapTaiKhoan", A),
        new("Hệ thống", "Vai trò", "VaiTroDs", A),
        new("Hệ thống", "Tài khoản", "TaiKhoan", A),
    ];
}
