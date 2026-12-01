using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace QLShopWeb.Pages;

/// <summary>
/// Đăng ký tài khoản qua sp_Web_DangKy (file 17): kiểm tra độ mạnh mật khẩu, lưu chuỗi băm.
/// Không tự đăng nhập: xong thì chuyển sang trang Đăng nhập.
/// </summary>
public class DangKyModel(Db db) : PageModel
{
    [BindProperty] public string HoTen { get; set; } = "";
    [BindProperty] public string SoDienThoai { get; set; } = "";
    [BindProperty] public string? Email { get; set; }
    [BindProperty] public string MatKhau { get; set; } = "";
    [BindProperty] public string NhapLaiMatKhau { get; set; } = "";
    public string? Loi { get; private set; }

    public async Task<IActionResult> OnPostAsync()
    {
        HoTen = HoTen.Trim();
        SoDienThoai = SoDienThoai.Trim();
        Email = string.IsNullOrWhiteSpace(Email) ? null : Email.Trim();

        Loi = await db.DangKyAsync(HoTen, SoDienThoai, Email, MatKhau, NhapLaiMatKhau);
        if (Loi is not null) return Page();

        TempData["ThongBao"] = "Đăng ký thành công. Vui lòng đăng nhập để tiếp tục.";
        return RedirectToPage("/DangNhap", new { sdt = SoDienThoai });
    }
}
