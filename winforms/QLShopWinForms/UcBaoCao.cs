using System.Data;
using System.Drawing;
using System.Windows.Forms;
using Microsoft.Data.SqlClient;

namespace QLShopWinForms;

/// <summary>Quản lý: báo cáo doanh thu qua sp_BaoCaoDoanhThu (ba bảng kết quả).</summary>
public sealed class UcBaoCao : UserControl
{
    private readonly DateTimePicker _dtpTu = new() { Format = DateTimePickerFormat.Short, Value = new DateTime(DateTime.Today.Year, DateTime.Today.Month, 1), Width = 130 };
    private readonly DateTimePicker _dtpDen = new() { Format = DateTimePickerFormat.Short, Value = DateTime.Today, Width = 130 };
    private readonly TabControl _tab = new() { Dock = DockStyle.Fill };
    private readonly DataGridView[] _luoi = new[] { UiHelper.LuoiDoc(), UiHelper.LuoiDoc(), UiHelper.LuoiDoc() };

    public UcBaoCao()
    {
        string[] ten = { "Theo ngày", "Top 5 sản phẩm bán chạy", "Theo thu ngân" };
        for (int i = 0; i < _luoi.Length; i++)
        {
            var trang = new TabPage(ten[i]);
            trang.Controls.Add(_luoi[i]);
            _tab.TabPages.Add(trang);
        }

        var hang = UiHelper.Hang();
        hang.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Từ ngày:"), _dtpTu,
            UiHelper.Nhan("Đến ngày:"), _dtpDen,
            UiHelper.Nut("Xem báo cáo", (_, _) => UiHelper.Thu(this, XemBaoCao)),
        });

        Controls.Add(_tab);
        Controls.Add(hang);
    }

    private void XemBaoCao()
    {
        var ds = new DataSet();
        using var cn = Db.Mo();
        using var cmd = new SqlCommand("dbo.sp_BaoCaoDoanhThu", cn) { CommandType = CommandType.StoredProcedure };
        cmd.Parameters.Add(Db.P("@Tu", _dtpTu.Value.Date));
        cmd.Parameters.Add(Db.P("@Den", _dtpDen.Value.Date));
        using (var da = new SqlDataAdapter(cmd)) da.Fill(ds);

        for (int i = 0; i < _luoi.Length; i++)
            _luoi[i].DataSource = ds.Tables.Count > i ? ds.Tables[i] : null;
    }
}
