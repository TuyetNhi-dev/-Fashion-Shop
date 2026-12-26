using System.Data;
using System.Drawing;
using System.Globalization;
using System.Windows.Forms;

namespace QLShopWinForms;

/// <summary>Hộp thoại nhập một bản ghi, dựng tự động từ danh sách Truong.</summary>
public sealed class FormNhapLieu : Form
{
    private readonly Truong[] _truong;
    private readonly Dictionary<string, Control> _dk = new();

    /// <summary>Giá trị đã nhập (khóa = Truong.Cot). Null nếu trường để trống và không bắt buộc.</summary>
    public IReadOnlyDictionary<string, object?> GiaTri { get; private set; } = new Dictionary<string, object?>();

    public FormNhapLieu(string tieuDe, Truong[] truong, IReadOnlyDictionary<string, object?>? banDau)
    {
        _truong = truong;
        Text = tieuDe;
        Font = new Font("Segoe UI", 10);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        MinimizeBox = false;
        StartPosition = FormStartPosition.CenterParent;
        AutoSize = true;
        AutoSizeMode = AutoSizeMode.GrowAndShrink;

        var bang = new TableLayoutPanel
        {
            Dock = DockStyle.Top,
            ColumnCount = 2,
            AutoSize = true,
            AutoSizeMode = AutoSizeMode.GrowAndShrink,
            Padding = new Padding(12),
        };
        bang.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        bang.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 320));

        foreach (var t in truong)
        {
            bang.Controls.Add(new Label
            {
                Text = t.Nhan + (t.BatBuoc ? " *" : ""),
                AutoSize = true,
                Anchor = AnchorStyles.Left,
                Margin = new Padding(0, 8, 12, 0),
            });

            var dk = TaoDieuKhien(t, banDau);
            dk.Anchor = AnchorStyles.Left | AnchorStyles.Right;
            dk.Margin = new Padding(0, 4, 0, 4);
            bang.Controls.Add(dk);
            _dk[t.Cot] = dk;
        }

        var nut = new FlowLayoutPanel
        {
            Dock = DockStyle.Bottom,
            AutoSize = true,
            FlowDirection = FlowDirection.RightToLeft,
            Padding = new Padding(12, 6, 12, 12),
        };
        var btnLuu = new Button { Text = "Lưu", AutoSize = true, Padding = new Padding(16, 3, 16, 3) };
        var btnHuy = new Button { Text = "Hủy", AutoSize = true, Padding = new Padding(16, 3, 16, 3), DialogResult = DialogResult.Cancel };
        btnLuu.Click += (_, _) => { if (Luu()) DialogResult = DialogResult.OK; };
        nut.Controls.Add(btnLuu);
        nut.Controls.Add(btnHuy);
        AcceptButton = btnLuu;
        CancelButton = btnHuy;

        Controls.Add(bang);
        Controls.Add(nut);
    }

    private static Control TaoDieuKhien(Truong t, IReadOnlyDictionary<string, object?>? ban)
    {
        object? v = null;
        if (ban is not null && ban.TryGetValue(t.Cot, out var x) && x is not DBNull) v = x;

        switch (t.Loai)
        {
            case LoaiTruong.MatKhau:
                return new TextBox { UseSystemPasswordChar = true, Width = 320 };

            case LoaiTruong.So:
                return new TextBox { Text = Convert.ToString(v, CultureInfo.CurrentCulture) ?? "", Width = 320 };

            case LoaiTruong.Ngay:
            case LoaiTruong.NgayCuoi:
                return new DateTimePicker
                {
                    Format = DateTimePickerFormat.Short,
                    Value = v is DateTime dt ? dt : DateTime.Today,
                    Width = 320,
                };

            case LoaiTruong.Dung:
                return new CheckBox { Text = "Có", Checked = v is true, AutoSize = true };

            case LoaiTruong.DanhSach:
                var cbo = new ComboBox
                {
                    DropDownStyle = ComboBoxStyle.DropDownList,
                    Width = 320,
                    DisplayMember = "Hien",
                    ValueMember = "GiaTri",
                    DataSource = NguonDanhSach(t),
                };
                if (v is not null) cbo.SelectedValue = v;
                return cbo;

            default: // Chu
                return new TextBox { Text = v?.ToString() ?? "", Width = 320 };
        }
    }

    private static DataTable NguonDanhSach(Truong t)
    {
        DataTable dt;
        if (t.SqlNguon is not null)
        {
            dt = Db.Bang(t.SqlNguon); // câu SQL trả về đúng hai cột: GiaTri, Hien
        }
        else
        {
            dt = new DataTable();
            dt.Columns.Add("GiaTri", typeof(string));
            dt.Columns.Add("Hien", typeof(string));
            foreach (var s in t.LuaChon ?? Array.Empty<string>()) dt.Rows.Add(s, s);
        }

        if (!t.BatBuoc)
        {
            var trong = dt.NewRow();
            trong["GiaTri"] = DBNull.Value;
            trong["Hien"] = "(để trống)";
            dt.Rows.InsertAt(trong, 0);
        }
        return dt;
    }

    private bool Luu()
    {
        var gt = new Dictionary<string, object?>();
        foreach (var t in _truong)
        {
            var dk = _dk[t.Cot];
            object? gia = null;

            switch (t.Loai)
            {
                case LoaiTruong.Chu:
                    var chu = ((TextBox)dk).Text.Trim();
                    if (chu.Length > 0) gia = chu;
                    break;

                case LoaiTruong.MatKhau:
                    var mk = ((TextBox)dk).Text;
                    if (mk.Length > 0) gia = mk;
                    break;

                case LoaiTruong.So:
                    var so = ((TextBox)dk).Text.Trim();
                    if (so.Length > 0)
                    {
                        if (!TryDecimal(so, out var d)) return Sai(dk, $"{t.Nhan} phải là số.");
                        gia = d;
                    }
                    break;

                case LoaiTruong.Ngay:
                    gia = ((DateTimePicker)dk).Value.Date;
                    break;

                case LoaiTruong.NgayCuoi:
                    // Ngày kết thúc lấy đến hết ngày đó (23:59:59), không phải 00:00.
                    gia = ((DateTimePicker)dk).Value.Date.AddDays(1).AddSeconds(-1);
                    break;

                case LoaiTruong.Dung:
                    gia = ((CheckBox)dk).Checked;
                    break;

                case LoaiTruong.DanhSach:
                    var v = ((ComboBox)dk).SelectedValue;
                    if (v is not null and not DBNull) gia = v;
                    break;
            }

            if (t.BatBuoc && gia is null) return Sai(dk, $"Vui lòng nhập {t.Nhan}.");
            gt[t.Cot] = gia;
        }

        GiaTri = gt;
        return true;
    }

    private bool Sai(Control dk, string msg)
    {
        UiHelper.CanhBao(this, msg);
        dk.Focus();
        return false;
    }

    private static bool TryDecimal(string s, out decimal d) =>
        decimal.TryParse(s, NumberStyles.Number, CultureInfo.CurrentCulture, out d)
        || decimal.TryParse(s, NumberStyles.Number, CultureInfo.InvariantCulture, out d);
}
