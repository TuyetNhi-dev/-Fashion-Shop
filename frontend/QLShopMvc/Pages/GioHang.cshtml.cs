using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>
/// Giỏ hàng: xem (sp_Web_XemGioHang), sửa số lượng / bỏ món (sp_ThemVaoGioHang),
/// thanh toán (sp_ThanhToanGioHang). Tồn kho chỉ bị trừ lúc thanh toán (QT-GH3).
/// </summary>
[Authorize(Roles = "KhachHang")]
public class GioHangModel(Db db) : PageModel
{
    public List<DongGio> Dong { get; private set; } = [];
    public KhachHangWeb? Khach { get; private set; }
    public string? LoiTai { get; private set; }
    public List<GoiY> GoiY { get; private set; } = [];

    public decimal TamTinh => Dong.Sum(d => d.ThanhTien);

    public async Task<IActionResult> OnGetAsync()
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return Redirect("/Account/Login");
        try
        {
            Dong = await db.ProcAsync("dbo.sp_Web_XemGioHang", DongGio.Doc, P("@MaKH", maKH));
            HttpContext.Session.DatSoMonGio(Dong.Sum(d => d.SoLuong));
            Khach = (await db.ProcAsync("dbo.sp_Web_TimKhachHang", KhachHangWeb.Doc,
                                        P("@SoDienThoai", HttpContext.Session.SoDienThoai()))).FirstOrDefault();
        }
        catch (SqlException ex)
        {
            LoiTai = ThongBao(ex);
        }
        // Gợi ý chỉ là phần phụ: chưa chạy file 22 (hoặc lỗi) thì ẩn khung gợi ý, giỏ hàng vẫn dùng được
        try { GoiY = await db.LayGoiYAsync(maKH); } catch (SqlException) { }
        return Page();
    }

    /// <summary>Sửa số lượng; 0 = bỏ món khỏi giỏ.</summary>
    public async Task<IActionResult> OnPostSuaAsync(int maBT, int soLuong)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return Redirect("/Account/Login");
        try
        {
            await db.ChayAsync("dbo.sp_ThemVaoGioHang", P("@MaKH", maKH), P("@MaBT", maBT), P("@SoLuong", soLuong));
            TempData["ThongBao"] = soLuong == 0 ? "Đã bỏ món khỏi giỏ." : "Đã cập nhật số lượng.";
        }
        catch (SqlException ex)
        {
            TempData["Loi"] = ThongBao(ex);
        }
        return RedirectToPage();
    }

    public async Task<IActionResult> OnPostThanhToanAsync(string phuongThuc, string? maCode, int diemSuDung)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return Redirect("/Account/Login");

        try
        {
            var maHD = await db.ThanhToanAsync(HttpContext.Session, maKH, phuongThuc, maCode, diemSuDung);
            TempData["ThongBao"] = $"Đặt hàng thành công. Mã hóa đơn: {maHD}.";
            return RedirectToPage("/DonHang");
        }
        catch (SqlException ex)
        {
            // QT-GH4: lỗi thì CSDL đã ROLLBACK toàn bộ, giỏ còn nguyên để khách sửa
            TempData["Loi"] = ThongBao(ex);
            return RedirectToPage();
        }
    }
}
