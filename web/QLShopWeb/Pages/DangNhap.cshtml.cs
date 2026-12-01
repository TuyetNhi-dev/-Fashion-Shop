using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>
/// "Đăng nhập" bằng số điện thoại qua sp_Web_TimKhachHang.
/// shortcut: KhachHang chưa có mật khẩu nên ai biết SĐT là vào được; làm thật thì thêm mật khẩu băm hoặc OTP.
/// </summary>
public class DangNhapModel(Db db) : PageModel
{
    [BindProperty] public string SoDienThoai { get; set; } = "";
    public string? Loi { get; private set; }

    public async Task<IActionResult> OnPostAsync()
    {
        SoDienThoai = SoDienThoai.Trim();
        try
        {
            var kq = await db.ProcAsync("dbo.sp_Web_TimKhachHang", KhachHangWeb.Doc, P("@SoDienThoai", SoDienThoai));
            if (kq.Count == 0)
            {
                Loi = "Chưa có thành viên với số điện thoại này. Bạn có thể đăng ký mới.";
                return Page();
            }
            HttpContext.Session.DangNhap(kq[0].MaKH, SoDienThoai, kq[0].HoTen);
            var gio = await db.ProcAsync("dbo.sp_Web_XemGioHang", DongGio.Doc, P("@MaKH", kq[0].MaKH));
            HttpContext.Session.DatSoMonGio(gio.Sum(d => d.SoLuong));
            TempData["ThongBao"] = $"Xin chào {kq[0].HoTen}!";
            return RedirectToPage("/Index");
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
