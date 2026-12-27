using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>Đơn hàng của khách: sp_Web_DonHangCuaToi và sp_Web_ChiTietDonHang.</summary>
[Authorize(Roles = "KhachHang")]
public class DonHangModel(Db db) : PageModel
{
    public List<DonHang> DsDon { get; private set; } = [];
    public ILookup<int, DongDon> ChiTiet { get; private set; } = Array.Empty<DongDon>().ToLookup(d => d.MaHD);
    public string? LoiTai { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return Redirect("/Account/Login");
        try
        {
            DsDon = await db.ProcAsync("dbo.sp_Web_DonHangCuaToi", DonHang.Doc, P("@MaKH", maKH));
            ChiTiet = (await db.ProcAsync("dbo.sp_Web_ChiTietDonHang", DongDon.Doc, P("@MaKH", maKH)))
                      .ToLookup(d => d.MaHD);
        }
        catch (SqlException ex)
        {
            LoiTai = ThongBao(ex);
        }
        return Page();
    }
}
