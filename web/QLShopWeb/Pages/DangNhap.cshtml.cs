using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>
/// Một trang đăng nhập cho mọi tài khoản:
///   toàn chữ số  -> khách hàng (số điện thoại, file 17) -> về trang bán hàng
///   có chữ cái   -> nhân viên (NhanVien.TenDangNhap, file 19) -> vào trang quản trị /quanly/
/// </summary>
public class DangNhapModel(Db db, [FromKeyedServices("noibo")] Db dbNoiBo) : PageModel
{
    [BindProperty] public string TenDangNhap { get; set; } = "";
    [BindProperty] public string MatKhau { get; set; } = "";
    public string? Loi { get; private set; }

    public void OnGet(string? sdt) => TenDangNhap = sdt ?? "";

    public async Task<IActionResult> OnPostAsync()
    {
        TenDangNhap = TenDangNhap.Trim();
        try
        {
            if (TenDangNhap.Length > 0 && TenDangNhap.All(char.IsAsciiDigit))
            {
                if (await db.DangNhapAsync(HttpContext, TenDangNhap, MatKhau) is string hoTen)
                {
                    TempData["ThongBao"] = $"Xin chào {hoTen}!";
                    return RedirectToPage("/Index");
                }
            }
            else if (await dbNoiBo.DangNhapNhanVienAsync(HttpContext, TenDangNhap, MatKhau) is not null)
            {
                return Redirect("/quanly/");
            }
            Loi = "Tài khoản hoặc mật khẩu không đúng.";
            return Page();
        }
        catch (SqlException ex)
        {
            Loi = ThongBao(ex);
            return Page();
        }
    }

    public IActionResult OnPostDangXuat()
    {
        HttpContext.Session.Clear();
        TempData["ThongBao"] = "Đã đăng xuất.";
        return RedirectToPage("/Index");
    }
}
