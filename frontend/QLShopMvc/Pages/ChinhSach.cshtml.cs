using Microsoft.AspNetCore.Mvc.RazorPages;
using Microsoft.Data.SqlClient;
using static QLShopWeb.Db;

namespace QLShopWeb.Pages;

/// <summary>Chính sách khách hàng: nội dung theo quy tắc trong CSDL (QT10, QT14-16); hạng thành viên và
/// đơn vị vận chuyển đọc thẳng từ CSDL (quyền mức cột, file 21) nên luôn khớp dữ liệu.</summary>
public class ChinhSachModel(Db db) : PageModel
{
    public List<Dictionary<string, object?>> DsHang { get; private set; } = [];
    public List<string> DsVanChuyen { get; private set; } = [];
    public string? LoiTai { get; private set; }

    public async Task OnGetAsync()
    {
        try
        {
            DsHang = await db.BangAsync("SELECT TenHang, ChiTieuToiThieu, TyLeGiam FROM dbo.HangThanhVien ORDER BY ChiTieuToiThieu");
            DsVanChuyen = (await db.BangAsync("SELECT TenDVVC FROM dbo.DonViVanChuyen WHERE TrangThai = 1 ORDER BY TenDVVC"))
                          .Select(d => (string)d["TenDVVC"]!).ToList();
        }
        catch (SqlException ex)
        {
            LoiTai = ThongBao(ex);
        }
    }
}
