using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>Chi tiết một sản phẩm (/sanpham/{maSP}): các biến thể màu/size từ vw_Web_SanPham và vài sản phẩm liên quan.</summary>
public class SanPhamModel(Db db) : PageModel
{
    [BindProperty(SupportsGet = true)] public int MaSP { get; set; }

    public List<BienThe> DsBienThe { get; private set; } = [];
    /// <summary>Cùng danh mục trước, rồi bán chạy; tối đa 4.</summary>
    public List<IGrouping<int, BienThe>> LienQuan { get; private set; } = [];
    public bool BestSeller { get; private set; }
    public string? LoiTai { get; private set; }

    public async Task<IActionResult> OnGetAsync()
    {
        try
        {
            var tatCa = await db.LayBienTheAsync();
            DsBienThe = tatCa.Where(b => b.MaSP == MaSP).ToList();
            if (DsBienThe.Count == 0) return NotFound();

            var banChay = await db.LayBanChayAsync();
            BestSeller = NghiepVu.Top4(banChay).Contains(MaSP);
            var dm = DsBienThe[0].TenDM;
            LienQuan = tatCa.Where(b => b.MaSP != MaSP).GroupBy(b => b.MaSP)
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
    public async Task<IActionResult> OnPostThemAsync(int maBT, int soLuong)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return RedirectToPage("/DangNhap");
        if (soLuong < 1)
        {
            TempData["Loi"] = "Số lượng phải từ 1 trở lên.";
            return RedirectToPage(new { MaSP });
        }
        try
        {
            var moi = await db.ThemVaoGioAsync(HttpContext.Session, maKH, maBT, soLuong);
            TempData["ThongBao"] = $"Đã thêm vào giỏ (món này đang có {moi} cái trong giỏ).";
        }
        catch (SqlException ex)
        {
            TempData["Loi"] = ThongBao(ex);
        }
        return RedirectToPage(new { MaSP });
    }
}
