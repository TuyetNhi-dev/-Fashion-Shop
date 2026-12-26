namespace QLShopWinForms;

/// <summary>Nhân viên đang đăng nhập.</summary>
public sealed record NguoiDung(int MaNV, string HoTen, string VaiTro);

/// <summary>Tên vai trò trong bảng VaiTro (file 05). Chỉ 4 vai trò có giao diện trên ứng dụng này.</summary>
public static class VaiTro
{
    public const string Admin = "Admin";
    public const string QuanLy = "Quản lý";
    public const string ThuNgan = "Thu ngân";
    public const string ThuKho = "Thủ kho";

    public static bool CoGiaoDien(string ten) => ten is Admin or QuanLy or ThuNgan or ThuKho;
}
