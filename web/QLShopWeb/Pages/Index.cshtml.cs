using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>Danh sách sản phẩm (vw_Web_SanPham: tồn, giá sale, ảnh) và mã khuyến mãi đang dùng được (KhuyenMai).</summary>
public class IndexModel(Db db) : PageModel
{
    /// <summary>Danh mục đang lọc (?dm=...); null = tất cả.</summary>
    [BindProperty(SupportsGet = true)] public string? Dm { get; set; }

    public List<BienThe> DsBienThe { get; private set; } = [];
    public List<string> DsDanhMuc { get; private set; } = [];
    public List<KhuyenMai> DsKhuyenMai { get; private set; } = [];
    public string? LoiTai { get; private set; }

    public async Task OnGetAsync()
    {
        try
        {
            var tatCa = await db.SelectAsync(
                """
                SELECT MaBT, SKU, MaSP, TenSP, TenDM, TenTH, TenMau, TenKichCo, GiaBan, GiaHienTai, TenSale,
                       SoLuongTon, TinhTrang, DuongDanAnh
                FROM dbo.vw_Web_SanPham
                WHERE DangKinhDoanh = 1
                ORDER BY TenDM, TenSP, TenMau, ThuTuKichCo
                """, BienThe.Doc);

            DsDanhMuc = tatCa.Select(b => b.TenDM).Distinct().ToList();
            DsBienThe = Dm is null ? tatCa : tatCa.Where(b => b.TenDM == Dm).ToList();

            DsKhuyenMai = await db.SelectAsync(
                """
                SELECT MaCode, TenKM, LoaiGiam, GiaTriGiam, DonToiThieu, GiamToiDa, NgayKetThuc
                FROM dbo.KhuyenMai
                WHERE TrangThai = 1 AND SYSDATETIME() BETWEEN NgayBatDau AND NgayKetThuc
                  AND SoLuotDaDung < SoLuotToiDa
                ORDER BY NgayKetThuc
                """, KhuyenMai.Doc);
        }
        catch (SqlException ex)
        {
            LoiTai = ThongBao(ex);
        }
    }

    /// <summary>Thêm vào giỏ: sp_ThemVaoGioHang nhận số lượng MỚI, nên cộng với số đang có trong giỏ.</summary>
    public async Task<IActionResult> OnPostThemAsync(int maBT, int soLuong)
    {
        if (HttpContext.Session.MaKH() is not int maKH)
            return RedirectToPage("/DangNhap");
        if (soLuong < 1)
        {
            TempData["Loi"] = "Số lượng phải từ 1 trở lên.";
            return RedirectToPage(new { Dm });
        }

        try
        {
            var gio = await db.ProcAsync("dbo.sp_Web_XemGioHang", DongGio.Doc, P("@MaKH", maKH));
            var dangCo = gio.FirstOrDefault(d => d.MaBT == maBT)?.SoLuong ?? 0;

            await db.ChayAsync("dbo.sp_ThemVaoGioHang",
                P("@MaKH", maKH), P("@MaBT", maBT), P("@SoLuong", dangCo + soLuong));
            HttpContext.Session.DatSoMonGio(gio.Sum(d => d.SoLuong) + soLuong);
            TempData["ThongBao"] = $"Đã thêm vào giỏ (món này đang có {dangCo + soLuong} cái trong giỏ).";
        }
        catch (SqlException ex)
        {
            TempData["Loi"] = ThongBao(ex);
        }
        return RedirectToPage(new { Dm });
    }
}
