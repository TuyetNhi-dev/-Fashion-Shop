using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>Đăng ký thành viên qua sp_ThemKhachHang (kiểm tra trùng SĐT, lỗi 50060), rồi đăng nhập luôn.</summary>
public class DangKyModel(Db db) : PageModel
{
    [BindProperty] public string HoTen { get; set; } = "";
    [BindProperty] public string SoDienThoai { get; set; } = "";
    [BindProperty] public string? Email { get; set; }
    public string? Loi { get; private set; }

    public async Task<IActionResult> OnPostAsync()
    {
        HoTen = HoTen.Trim();
        SoDienThoai = SoDienThoai.Trim();
        Email = string.IsNullOrWhiteSpace(Email) ? null : Email.Trim();

        var maKH = PRa("@MaKH");
        try
        {
            await db.ChayAsync("dbo.sp_ThemKhachHang",
                P("@HoTen", HoTen), P("@SoDienThoai", SoDienThoai), P("@Email", Email), maKH);
            HttpContext.Session.DangNhap((int)maKH.Value, SoDienThoai, HoTen);
            HttpContext.Session.DatSoMonGio(0);
            TempData["ThongBao"] = $"Đăng ký thành công. Chào mừng {HoTen}!";
            return RedirectToPage("/Index");
        }
        catch (SqlException ex)
        {
            Loi = ThongBao(ex);
            return Page();
        }
    }
}
