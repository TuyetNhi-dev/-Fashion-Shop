using System.Drawing;
using System.Windows.Forms;

namespace QLShopWinForms;

/// <summary>Thu ngân và thủ kho: xem tồn kho (vw_TonKho), tìm theo tên hoặc SKU.</summary>
public sealed class UcTonKho : UserControl
{
    private readonly DataGridView _luoi = UiHelper.LuoiDoc();
    private readonly TextBox _txtTim = new() { Width = 220 };
    private readonly CheckBox _chkSapHet = new() { Text = "Chỉ hàng sắp hết hoặc hết", AutoSize = true, Margin = new Padding(12, 8, 0, 0) };

    public UcTonKho()
    {
        _txtTim.KeyDown += (_, e) => { if (e.KeyCode == Keys.Enter) UiHelper.Thu(this, TaiLai); };

        var hang = UiHelper.Hang();
        hang.Controls.AddRange(new Control[]
        {
            UiHelper.Nhan("Tìm theo tên hoặc SKU:"), _txtTim,
            _chkSapHet,
            UiHelper.Nut("Tìm / làm mới", (_, _) => UiHelper.Thu(this, TaiLai)),
        });

        Controls.Add(_luoi);
        Controls.Add(hang);
        Load += (_, _) => UiHelper.Thu(this, TaiLai);
    }

    private void TaiLai()
    {
        _luoi.DataSource = Db.Bang("""
            SELECT MaBT, SKU, TenSP, TenDM, TenTH, TenMau, TenKichCo, GiaBan, SoLuongTon, TonToiThieu, TinhTrang, DangKinhDoanh
            FROM dbo.vw_TonKho
            WHERE (TenSP LIKE @q OR SKU LIKE @q)
              AND (@sap = 0 OR SoLuongTon <= TonToiThieu)
            ORDER BY TenSP, ThuTuKichCo
            """,
            Db.P("@q", "%" + _txtTim.Text.Trim() + "%"),
            Db.P("@sap", _chkSapHet.Checked));
    }
}
