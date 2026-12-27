using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>Chi tiết một sản phẩm (/sanpham/{maSP}): các màu/size cùng mẫu từ vw_Web_SanPham (MaSP trên đường dẫn = mã đại diện) và vài sản phẩm liên quan.</summary>
public class SanPhamModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int MaSP { get; set; }

    public List<SanPhamWeb> DsLuaChon { get; private set; } = [];
    /// <summary>Cùng danh mục trước, rồi bán chạy; tối đa 4.</summary>
    public List<IGrouping<int, SanPhamWeb>> LienQuan { get; private set; } = [];
    public bool BestSeller { get; private set; }
    public string? LoiTai { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        try
        {
            var tatCa = await db.LaySanPhamAsync();
            DsLuaChon = tatCa.Where(b => b.MaSPDaiDien == MaSP).ToList();
            if (DsLuaChon.Count == 0)  // mã của một màu/size (không phải mã đại diện) -> chuyển về trang của mẫu
                return tatCa.FirstOrDefault(b => b.MaSP == MaSP) is { } dong ? RedirectToPage(new { MaSP = dong.MaSPDaiDien }) : NotFound();

            var banChay = await db.LayBanChayAsync();
            BestSeller = NghiepVu.Top4(banChay).Contains(MaSP);
            var dm = DsLuaChon[0].TenDM;
            LienQuan = tatCa.Where(b => b.MaSPDaiDien != MaSP).GroupBy(b => b.MaSPDaiDien)
                .OrderByDescending(g => g.First().TenDM == dm)
                .ThenByDescending(g => banChay.GetValueOrDefault(g.Key))
                .Take(4).ToList();
        }
        catch (SqlException ex)
        {
            LoiTai = ThongBao(ex);
        }
        return Page();
    }

    /// <summary>Không có JavaScript thì form gửi về đây; có JavaScript thì site.js gọi POST /api/giohang.</summary>
    /// "Mua ngay" (muaNgay = true): thêm xong thì sang trang giỏ hàng để đặt hàng.
    public async Task<IActionResult> OnPostThemAsync(int maSPChon, int soLuong, bool muaNgay)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return Redirect("/Account/Login");
        if (soLuong < 1)
        {
            TempData["Loi"] = "Số lượng phải từ 1 trở lên.";
            return RedirectToPage(new { MaSP });
        }
        try
        {
            var moi = await db.ThemVaoGioAsync(HttpContext.Session, maKH, maSPChon, soLuong);
            TempData["ThongBao"] = $"Đã thêm vào giỏ (món này đang có {moi} cái trong giỏ).";
            if (muaNgay) return Redirect("/GioHang");
        }
        catch (SqlException ex)
        {
            TempData["Loi"] = ThongBao(ex);
        }
        return RedirectToPage(new { MaSP });
    }
}
