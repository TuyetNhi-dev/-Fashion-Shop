using System.Globalization;

namespace QLShopWeb;

/// <summary>Định dạng hiển thị.</summary>
public static class Dinh
{
    private static readonly CultureInfo Vi = CultureInfo.GetCultureInfo("vi-VN");
    public static string Tien(decimal soTien) => soTien.ToString("#,0", Vi) + "đ";
    public static string Ngay(DateTime ngay) => ngay.ToString("dd/MM/yyyy HH:mm", Vi);
}
