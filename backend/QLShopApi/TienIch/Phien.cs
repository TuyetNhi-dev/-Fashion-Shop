namespace QLShopWeb;

/// <summary>Người đang đăng nhập, lưu trong session: khách hàng (MaKH) HOẶC nhân viên (MaNV), không đồng thời.</summary>
public static class Phien
{
    // ---------- Khách hàng ----------
    public static int? MaKH(this ISession s) => s.GetInt32("MaKH");
    public static string? SoDienThoai(this ISession s) => s.GetString("SoDienThoai");
    public static string? HoTen(this ISession s) => s.GetString("HoTen");

    /// <summary>Tổng số món trong giỏ, hiện ở đầu trang; cập nhật mỗi khi đọc hoặc sửa giỏ.</summary>
    public static int SoMonGio(this ISession s) => s.GetInt32("SoMonGio") ?? 0;
    public static void DatSoMonGio(this ISession s, int soMon) => s.SetInt32("SoMonGio", soMon);

    public static void DangNhap(this ISession s, int maKH, string soDienThoai, string hoTen)
    {
        s.SetInt32("MaKH", maKH);
        s.SetString("SoDienThoai", soDienThoai);
        s.SetString("HoTen", hoTen);
    }

    // ---------- Nhân viên ----------
    public static int? MaNV(this ISession s) => s.GetInt32("MaNV");
    public static int MaVaiTro(this ISession s) => s.GetInt32("MaVaiTro") ?? 0;
    public static string? HoTenNV(this ISession s) => s.GetString("HoTenNV");
    public static string? TenVaiTro(this ISession s) => s.GetString("TenVaiTro");
    public static string? TenDangNhap(this ISession s) => s.GetString("TenDangNhap");

    public static void DangNhapNhanVien(this ISession s, int maNV, int maVaiTro, string hoTen, string tenVaiTro, string tenDangNhap)
    {
        s.SetInt32("MaNV", maNV);
        s.SetInt32("MaVaiTro", maVaiTro);
        s.SetString("HoTenNV", hoTen);
        s.SetString("TenVaiTro", tenVaiTro);
        s.SetString("TenDangNhap", tenDangNhap);
    }
}
