using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>Danh sách sản phẩm (vw_Web_SanPham: tồn, giá sale, ảnh) và mã khuyến mãi đang dùng được (KhuyenMai).</summary>
public class IndexModel(Db db, IWebHostEnvironment env) : PageModel
{
    /// <summary>Danh mục đang lọc (?dm=...); null = tất cả.</summary>
    [BindProperty(SupportsGet = true)] public string? Dm { get; set; }

    /// <summary>Tab: "moi" (hoặc null khi có ?dm) = hàng mới, "banchay" = bán chạy, "sale" = đang giảm giá.</summary>
    [BindProperty(SupportsGet = true)] public string? Tab { get; set; }

    /// <summary>Mẫu không trưng ở trang chủ (ảnh chưa đẹp): 1 = Áo thun cổ tròn Basic, 16 = Áo khoác Bomber. Vẫn bán ở trang Sản phẩm.</summary>
    // shortcut: ghi cứng mã đại diện, khi cần đổi thường xuyên thì thêm cột trong CSDL và ô chọn ở trang quản trị
    static readonly int[] KhongTrungBay = [1, 16];

    /// <summary>Không lọc gì: trang chủ chia khu (mỗi khu 4 sản phẩm + "Xem tất cả").</summary>
    public bool LaTrangChu => Dm is null && Tab is null;
    public List<(string TieuDe, string Tab, List<IGrouping<int, SanPhamWeb>> SanPham)> DsKhu { get; private set; } = [];

    /// <summary>Sản phẩm (các màu/size gom theo mẫu MaSPDaiDien) đã lọc và sắp theo tab.</summary>
    public List<IGrouping<int, SanPhamWeb>> DsSanPham { get; private set; } = [];
    /// <summary>MaSP của 4 sản phẩm bán chạy nhất, gắn nhãn Best Seller.</summary>
    public HashSet<int> TopBanChay { get; private set; } = [];
    public string? TenSaleDangChay { get; private set; }

    public List<string> DsDanhMuc { get; private set; } = [];
    public List<KhuyenMai> DsKhuyenMai { get; private set; } = [];
    public string? LoiTai { get; private set; }

    /// <summary>File ảnh có thật trong wwwroot (CSDL chỉ lưu đường dẫn, có thể chưa có file).</summary>
    public bool CoAnh(SanPhamWeb b) => b.DuongDanAnh is { } d && env.WebRootFileProvider.GetFileInfo(d).Exists;

    /// <summary>Mẫu có ảnh lên trước; trong mỗi nhóm giữ nguyên thứ tự của tab.</summary>
    IEnumerable<IGrouping<int, SanPhamWeb>> CoAnhTruoc(IEnumerable<IGrouping<int, SanPhamWeb>> ds) => ds.OrderBy(g => !g.Any(CoAnh));

    public async Task OnGetAsync()
    {
        try
        {
            var tatCa = await db.LaySanPhamAsync();
            DsDanhMuc = tatCa.Select(b => b.TenDM).Distinct().ToList();
            var loc = Dm is null ? tatCa : tatCa.Where(b => b.TenDM == Dm);
            TenSaleDangChay = tatCa.FirstOrDefault(b => b.DangSale)?.TenSale;

            var banChay = await db.LayBanChayAsync();
            TopBanChay = NghiepVu.Top4(banChay);
            DsSanPham = CoAnhTruoc(NghiepVu.NhomTheoTab(loc, Tab, banChay)).ToList();
            if (LaTrangChu)
                DsKhu = new[] { ("Sản phẩm mới", "moi"), ("Best Seller", "banchay"), ("On Sale", "sale") }
                    .Select(k => (k.Item1, k.Item2, CoAnhTruoc(NghiepVu.NhomTheoTab(tatCa.Where(b => !KhongTrungBay.Contains(b.MaSPDaiDien)), k.Item2, banChay)).Take(4).ToList()))
                    .Where(k => k.Item3.Count > 0)
                    .ToList();
            DsKhuyenMai = await db.LayKhuyenMaiAsync();
        }
        catch (SqlException ex)
        {
            LoiTai = ThongBao(ex);
        }
    }

    /// <summary>Thêm vào giỏ: sp_ThemVaoGioHang nhận số lượng MỚI, nên cộng với số đang có trong giỏ.</summary>
    /// "Mua ngay" (muaNgay = true): thêm xong thì sang trang giỏ hàng để đặt hàng.
    public async Task<IActionResult> OnPostThemAsync(int maSPChon, int soLuong, bool muaNgay)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return Redirect("/Account/Login");
        if (soLuong < 1)
        {
            TempData["Loi"] = "Số lượng phải từ 1 trở lên.";
            return RedirectToPage(new { Dm, Tab });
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
        return RedirectToPage(new { Dm, Tab });
    }
}
