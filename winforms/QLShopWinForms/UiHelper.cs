using System.Drawing;
using System.Windows.Forms;

namespace QLShopWinForms;

/// <summary>Hộp thoại thông báo và hàm dựng control dùng chung.</summary>
public static class UiHelper
{
    private const string TieuDe = "QLShop";

    public static void ThongBao(IWin32Window cs, string msg) =>
        MessageBox.Show(cs, msg, TieuDe, MessageBoxButtons.OK, MessageBoxIcon.Information);

    public static void CanhBao(IWin32Window cs, string msg) =>
        MessageBox.Show(cs, msg, TieuDe, MessageBoxButtons.OK, MessageBoxIcon.Warning);

    public static void Loi(IWin32Window cs, string msg) =>
        MessageBox.Show(cs, msg, TieuDe, MessageBoxButtons.OK, MessageBoxIcon.Error);

    /// <summary>Chạy một thao tác, lỗi CSDL (kể cả RAISERROR 50xxx của procedure) hiện thành thông báo.</summary>
    public static void Thu(IWin32Window cs, Action hanhDong)
    {
        try { hanhDong(); }
        catch (Exception ex) { Loi(cs, ex.Message); }
    }

    public static Label Nhan(string chu) =>
        new() { Text = chu, AutoSize = true, Margin = new Padding(0, 8, 6, 0) };

    public static Button Nut(string chu, EventHandler xuLy)
    {
        var b = new Button { Text = chu, AutoSize = true, Padding = new Padding(8, 2, 8, 2), Margin = new Padding(4) };
        b.Click += xuLy;
        return b;
    }

    public static DataGridView LuoiDoc() => new()
    {
        Dock = DockStyle.Fill,
        ReadOnly = true,
        AllowUserToAddRows = false,
        AllowUserToDeleteRows = false,
        AllowUserToResizeRows = false,
        SelectionMode = DataGridViewSelectionMode.FullRowSelect,
        MultiSelect = false,
        RowHeadersVisible = false,
        AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill,
        BackgroundColor = Color.White,
        BorderStyle = BorderStyle.None,
    };

    public static FlowLayoutPanel Hang() => new()
    {
        Dock = DockStyle.Top,
        AutoSize = true,
        WrapContents = true,
        Padding = new Padding(8, 4, 8, 4),
    };
}
